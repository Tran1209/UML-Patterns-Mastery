namespace SurvivalHeroes.Gameplay.World
{
    using System;
    using System.Collections.Generic;
    using Godot;
    using Godot3DArena.Core;

    /// <summary>
    /// Dark Avalon Atmospheric Upgrade (runtime-only, zero edits to Map720.tscn):
    /// 1. Moonlight blue-slate directional lighting & long shadows + deep twilight ambient & distance fog.
    /// 2. Pooled 8 warm amber OmniLight3D torches + flickering flame billboards placed on both sides of
    ///    wall gates (14/16_wall_gate) and street lamps closest to the active camera.
    /// 3. 10x10 spatially chunked 3D alpha-cutout wild grass tufts sampled from ground_layout_mask.png
    ///    along wall bases & grass rims (culled outside 26..56m, zero shadow cost).
    /// </summary>
    public partial class DarkAvalonAtmosphere : Node
    {
        private const float MapHalfExtent = 360.0f;
        private const int GridCount = 10;
        private const float CellSize = 72.0f;
        private const int TorchPoolSize = 8;

        private const string GrassTuftTexPath = "res://assets/textures/terrain720/grass_tuft_alpha.png";
        private const string LayoutMaskPath = "res://assets/maps/map720/ground_layout_mask.png";
        private const string HeightmapPath = "res://assets/maps/map720/heightmap.png";

        private Node _map720Root;
        private Node3D _grassRoot;
        private Node3D _torchRoot;
        private readonly List<MultiMeshInstance3D> _grassChunks = new();
        private readonly List<Vector3> _torchAnchors = new();
        private readonly List<OmniLight3D> _torchLights = new();
        private readonly List<MeshInstance3D> _torchFlames = new();
        private readonly List<int> _activeTorchIndices = new();

        private float _retargetTimer;
        private float _flickerTime;
        private int _activeTorchBudget = TorchPoolSize;
        private int _activeLightBudget = 2;
        private bool _initialized;

        public void Initialize(Node map720Root)
        {
            if (map720Root == null || !IsInstanceValid(map720Root)) return;
            if (_initialized && _map720Root == map720Root) return;

            _map720Root = map720Root;
            _initialized = true;

            CollectTorchAnchors();
            BuildTorchPool();
            BuildChunked3DEdgeGrass();
            BuildAbyssMistSkirt();
            ToneRocksAndTreesForMoonlight();
        }

        public void ApplyQuality(GraphicsQualityPreset preset, DirectionalLight3D dirLight, WorldEnvironment worldEnv)
        {
            bool isLow = preset == GraphicsQualityPreset.Low;
            bool isHigh = preset == GraphicsQualityPreset.High;

            // 1. Silver-Blue Moonlight DirectionalLight (ton trong preset Low/Medium/High cua GameSettings)
            if (dirLight != null && IsInstanceValid(dirLight))
            {
                dirLight.LightColor = new Color(0.84f, 0.90f, 1.0f, 1.0f);
                dirLight.LightEnergy = isLow ? 1.32f : 1.48f;
                dirLight.RotationDegrees = new Vector3(-36.0f, 42.0f, 0.0f);
                dirLight.ShadowEnabled = !isLow;
                if (!isLow)
                {
                    dirLight.DirectionalShadowMode = DirectionalLight3D.ShadowMode.Orthogonal;
                    dirLight.DirectionalShadowBlendSplits = false;
                    dirLight.ShadowBlur = 0f;
                    dirLight.DirectionalShadowMaxDistance = isHigh ? 58.0f : 42.0f;
                    dirLight.ShadowOpacity = 0.72f;
                }
            }

            // 2. Balanced Twilight WorldEnvironment (Glow chi bat o muc High de giu muot FPS)
            if (worldEnv != null && IsInstanceValid(worldEnv) && worldEnv.Environment != null)
            {
                Godot.Environment env = worldEnv.Environment;
                env.BackgroundMode = Godot.Environment.BGMode.Color;
                env.BackgroundColor = new Color(0.075f, 0.105f, 0.155f, 1.0f);
                env.AmbientLightSource = Godot.Environment.AmbientSource.Color;
                env.AmbientLightColor = new Color(0.34f, 0.40f, 0.49f, 1.0f);
                env.AmbientLightEnergy = isLow ? 0.80f : 0.68f;
                env.TonemapMode = Godot.Environment.ToneMapper.Aces;
                env.TonemapExposure = isLow ? 1.18f : 1.14f;

                env.FogEnabled = true;
                env.FogMode = Godot.Environment.FogModeEnum.Depth;
                env.FogLightColor = new Color(0.13f, 0.18f, 0.26f, 1.0f);
                env.FogLightEnergy = 1.0f;
                env.FogDensity = isLow ? 0.56f : 0.42f;
                env.FogDepthBegin = isLow ? 44.0f : (isHigh ? 64.0f : 50.0f);
                env.FogDepthEnd = isLow ? 78.0f : (isHigh ? 140.0f : 110.0f);

                env.GlowEnabled = isHigh;
                if (isHigh)
                {
                    env.GlowIntensity = 0.45f;
                    env.GlowStrength = 0.82f;
                    env.GlowBloom = 0.12f;
                    env.GlowHdrThreshold = 1.08f;
                }
            }

            // 3. Torch budget: giu lua den duong dep nhung gioi han so OmniLight3D de tranh nhan draw-call OpenGL
            _activeTorchBudget = preset switch
            {
                GraphicsQualityPreset.Low => 3,
                GraphicsQualityPreset.Medium => 4,
                _ => 6
            };
            _activeLightBudget = preset switch
            {
                GraphicsQualityPreset.Low => 1,
                GraphicsQualityPreset.Medium => 2,
                _ => 4
            };
            float omniRange = preset switch
            {
                GraphicsQualityPreset.Low => 8.5f,
                GraphicsQualityPreset.Medium => 9.8f,
                _ => 11.2f
            };
            for (int i = 0; i < _torchLights.Count; i++)
            {
                if (IsInstanceValid(_torchLights[i])) _torchLights[i].OmniRange = omniRange;
            }
            UpdateNearestTorches(force: true);

            // 4. 3D Edge Grass chunk visibility range (tat o muc Low de uu tien FPS cao nhat)
            bool showEdgeGrass = preset != GraphicsQualityPreset.Low;
            float grassVisRange = preset switch
            {
                GraphicsQualityPreset.Medium => 30.0f,
                GraphicsQualityPreset.High => 46.0f,
                _ => 0.0f
            };
            for (int i = 0; i < _grassChunks.Count; i++)
            {
                MultiMeshInstance3D chunk = _grassChunks[i];
                if (!IsInstanceValid(chunk)) continue;
                chunk.VisibilityRangeEnd = grassVisRange;
                chunk.Visible = showEdgeGrass;
            }
        }

        public override void _Process(double delta)
        {
            if (!_initialized || _torchLights.Count == 0) return;

            float dt = (float)delta;
            _flickerTime += dt;
            _retargetTimer += dt;

            if (_retargetTimer >= 0.25f)
            {
                _retargetTimer = 0f;
                UpdateNearestTorches(force: false);
            }

            // Subtle organic torch flame flicker
            for (int i = 0; i < _torchLights.Count; i++)
            {
                OmniLight3D light = _torchLights[i];
                if (!IsInstanceValid(light) || !light.Visible) continue;

                float phase = _flickerTime * (6.2f + (i % 3) * 1.1f) + i * 1.9f;
                float wave = 0.90f + 0.10f * Mathf.Sin(phase) + 0.04f * Mathf.Sin(phase * 2.3f);
                light.LightEnergy = 3.65f * wave;
                if (i < _torchFlames.Count && IsInstanceValid(_torchFlames[i]))
                {
                    float s = 0.52f + 0.07f * wave;
                    _torchFlames[i].Scale = new Vector3(s, s * 1.25f, s);
                }
            }
        }

        private void CollectTorchAnchors()
        {
            _torchAnchors.Clear();
            if (_map720Root == null || !IsInstanceValid(_map720Root)) return;

            // 1. Place twin warm torches flanking every stone wall gate (ho tro ca node da chunk *_Chunks)
            void CollectGateTorches(Node node, bool underGate)
            {
                if (node == null) return;
                string n = node.Name.ToString();
                bool isGate = underGate || n.Contains("Gate", StringComparison.OrdinalIgnoreCase);
                if (isGate && node is MultiMeshInstance3D mmi && mmi.Multimesh != null)
                {
                    MultiMesh mm = mmi.Multimesh;
                    int count = mm.InstanceCount;
                    for (int i = 0; i < count; i++)
                    {
                        Transform3D xf = mmi.GlobalTransform * mm.GetInstanceTransform(i);
                        Vector3 right = xf.Basis.X.Normalized();
                        Vector3 fwd = xf.Basis.Z.Normalized();
                        Vector3 leftTorch = xf.Origin - right * 1.38f + fwd * 0.72f + new Vector3(0f, 2.35f, 0f);
                        Vector3 rightTorch = xf.Origin + right * 1.38f + fwd * 0.72f + new Vector3(0f, 2.35f, 0f);
                        _torchAnchors.Add(leftTorch);
                        _torchAnchors.Add(rightTorch);
                    }
                }
                foreach (Node child in node.GetChildren())
                {
                    CollectGateTorches(child, isGate);
                }
            }
            CollectGateTorches(_map720Root.GetNodeOrNull("DividerWallsVisuals"), false);

            // 2. Also collect StreetLampsMultiMesh lantern tips (ho tro ca StreetLampsMultiMesh_Chunks cua Kien)
            void CollectLampNode(Node lampRoot)
            {
                if (lampRoot == null) return;
                if (lampRoot is MultiMeshInstance3D mmi && mmi.Multimesh != null)
                {
                    MultiMesh mm = mmi.Multimesh;
                    int count = mm.InstanceCount;
                    for (int i = 0; i < count; i++)
                    {
                        Transform3D xf = mmi.GlobalTransform * mm.GetInstanceTransform(i);
                        _torchAnchors.Add(xf.Origin + new Vector3(0f, 3.15f, 0f));
                    }
                }
                foreach (Node ch in lampRoot.GetChildren()) CollectLampNode(ch);
            }
            Node mapProps = _map720Root.GetNodeOrNull("MapProps720");
            if (mapProps != null)
            {
                Node lampsChunked = mapProps.GetNodeOrNull("StreetLampsMultiMesh_Chunks");
                if (lampsChunked != null) CollectLampNode(lampsChunked);
                else CollectLampNode(mapProps.GetNodeOrNull("StreetLampsMultiMesh"));
            }

            // 3. Place warm interior portal torches inside major landmarks (Circular Temple r09_c08, Cathedrals, Citadels)
            Node poisRoot = _map720Root.GetNodeOrNull("POIs");
            if (poisRoot != null)
            {
                foreach (Node region in poisRoot.GetChildren())
                {
                    foreach (Node b in region.GetChildren())
                    {
                        if (b is not Node3D b3) continue;
                        string bn = b.Name.ToString();
                        Vector3 o = b3.GlobalPosition;
                        if (bn.Contains("circular_temple", StringComparison.OrdinalIgnoreCase))
                        {
                            // Warm amber torches right inside the outer arched temple portals spilling onto the stone steps
                            float rPortal = 21.5f;
                            float[] anglesDeg = { 130f, 165f, 200f, 235f, 45f, 315f };
                            for (int a = 0; a < anglesDeg.Length; a++)
                            {
                                float rad = Mathf.DegToRad(anglesDeg[a]);
                                _torchAnchors.Add(o + new Vector3(Mathf.Cos(rad) * rPortal, 4.2f, Mathf.Sin(rad) * rPortal));
                            }
                        }
                        else if (bn.Contains("citadel", StringComparison.OrdinalIgnoreCase) ||
                                 bn.Contains("cathedral", StringComparison.OrdinalIgnoreCase) ||
                                 bn.Contains("prison_keep", StringComparison.OrdinalIgnoreCase) ||
                                 bn.Contains("crypt_keep", StringComparison.OrdinalIgnoreCase))
                        {
                            _torchAnchors.Add(o + new Vector3(-3.2f, 3.0f, 7.5f));
                            _torchAnchors.Add(o + new Vector3(3.2f, 3.0f, 7.5f));
                        }
                    }
                }
            }
        }

        private void BuildTorchPool()
        {
            if (_torchRoot != null && IsInstanceValid(_torchRoot)) return;
            _torchRoot = new Node3D { Name = "DarkAvalonTorches" };
            _map720Root.AddChild(_torchRoot);

            StandardMaterial3D flameMat = CreateFlameBillboardMaterial();
            var flameMesh = new QuadMesh { Size = new Vector2(1.0f, 1.0f) };

            _torchLights.Clear();
            _torchFlames.Clear();

            for (int i = 0; i < TorchPoolSize; i++)
            {
                var omni = new OmniLight3D
                {
                    Name = $"TorchLight_{i}",
                    LightColor = new Color(1.0f, 0.64f, 0.24f, 1.0f),
                    LightEnergy = 3.65f,
                    OmniRange = 11.5f,
                    OmniAttenuation = 1.30f,
                    ShadowEnabled = false,
                    Visible = false
                };
                _torchRoot.AddChild(omni);
                _torchLights.Add(omni);

                var flame = new MeshInstance3D
                {
                    Name = $"TorchFlame_{i}",
                    Mesh = flameMesh,
                    MaterialOverride = flameMat,
                    CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                    Visible = false
                };
                _torchRoot.AddChild(flame);
                _torchFlames.Add(flame);
            }
        }

        private static StandardMaterial3D CreateFlameBillboardMaterial()
        {
            const int sz = 48;
            var img = Image.CreateEmpty(sz, sz, false, Image.Format.Rgba8);
            float half = (sz - 1) * 0.5f;
            for (int y = 0; y < sz; y++)
            {
                for (int x = 0; x < sz; x++)
                {
                    float dx = (x - half) / half;
                    float dy = (y - half) / half;
                    float r = Mathf.Sqrt(dx * dx + dy * dy);
                    float core = Mathf.Clamp(1.0f - r * 1.15f, 0f, 1f);
                    float glow = Mathf.Clamp(1.0f - r, 0f, 1f);
                    float a = glow * glow;
                    float cr = Mathf.Lerp(1.0f, 1.0f, core);
                    float cg = Mathf.Lerp(0.45f, 0.96f, core * core);
                    float cb = Mathf.Lerp(0.08f, 0.72f, core * core * core);
                    img.SetPixel(x, y, new Color(cr, cg, cb, a));
                }
            }
            var tex = ImageTexture.CreateFromImage(img);
            return new StandardMaterial3D
            {
                AlbedoTexture = tex,
                EmissionEnabled = true,
                Emission = new Color(1.0f, 0.68f, 0.25f, 1.0f),
                EmissionEnergyMultiplier = 2.6f,
                Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
                BlendMode = BaseMaterial3D.BlendModeEnum.Add,
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
                BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
                NoDepthTest = false
            };
        }

        private void UpdateNearestTorches(bool force)
        {
            if (_torchAnchors.Count == 0 || _torchLights.Count == 0) return;

            // Project camera focus onto hero/viewport center
            Viewport vp = IsInsideTree() ? GetViewport() : null;
            Vector3 focus = new Vector3(4f, 0f, -65f);
            SceneTree tree = IsInsideTree() ? GetTree() : null;
            if (tree != null)
            {
                foreach (Node n in tree.GetNodesInGroup("player"))
                {
                    if (n is Node3D p3 && IsInstanceValid(p3))
                    {
                        focus = p3.GlobalPosition;
                        break;
                    }
                }
            }
            else if (vp?.GetCamera3D() is Camera3D cam && IsInstanceValid(cam))
            {
                focus = cam.GlobalPosition + -cam.GlobalTransform.Basis.Z * 14.0f;
            }
            focus.Y = 0f;

            // Find up to _activeTorchBudget closest torch anchors within 42m
            const float maxDistSq = 44.0f * 44.0f;
            int budget = Math.Min(_activeTorchBudget, _torchLights.Count);
            _activeTorchIndices.Clear();

            for (int slot = 0; slot < budget; slot++)
            {
                int bestIdx = -1;
                float bestDistSq = maxDistSq;
                for (int i = 0; i < _torchAnchors.Count; i++)
                {
                    if (_activeTorchIndices.Contains(i)) continue;
                    Vector3 p = _torchAnchors[i];
                    float dx = p.X - focus.X;
                    float dz = p.Z - focus.Z;
                    float d2 = dx * dx + dz * dz;
                    if (d2 < bestDistSq)
                    {
                        bestDistSq = d2;
                        bestIdx = i;
                    }
                }
                if (bestIdx >= 0) _activeTorchIndices.Add(bestIdx);
                else break;
            }

            for (int i = 0; i < _torchLights.Count; i++)
            {
                bool on = i < _activeTorchIndices.Count;
                bool lightOn = on && i < _activeLightBudget;
                _torchLights[i].Visible = lightOn;
                _torchFlames[i].Visible = on;
                if (on)
                {
                    Vector3 anchor = _torchAnchors[_activeTorchIndices[i]];
                    if (lightOn) _torchLights[i].GlobalPosition = anchor;
                    _torchFlames[i].GlobalPosition = anchor;
                }
            }
        }

        private void BuildChunked3DEdgeGrass()
        {
            Node existing = _map720Root.GetNodeOrNull("DarkAvalonEdgeGrass720");
            if (existing is Node3D existingRoot)
            {
                _grassRoot = existingRoot;
                _grassChunks.Clear();
                foreach (Node ch in existingRoot.GetChildren())
                {
                    if (ch is MultiMeshInstance3D mmi) _grassChunks.Add(mmi);
                }
                return;
            }

            if (!ResourceLoader.Exists(GrassTuftTexPath)) return;
            Texture2D grassTex = GD.Load<Texture2D>(GrassTuftTexPath);
            if (grassTex == null) return;

            Image layoutImg = LoadMaskImage(LayoutMaskPath);
            Image heightImg = LoadMaskImage(HeightmapPath);
            if (layoutImg == null) return;

            _grassRoot = new Node3D { Name = "DarkAvalonEdgeGrass720" };
            _map720Root.AddChild(_grassRoot);

            ArrayMesh tuftMesh = BuildCrossedGrassTuftMesh();
            var tuftMat = new StandardMaterial3D
            {
                AlbedoTexture = grassTex,
                AlbedoColor = new Color(1.22f, 1.38f, 1.18f, 1.0f),
                Transparency = BaseMaterial3D.TransparencyEnum.AlphaScissor,
                AlphaScissorThreshold = 0.36f,
                CullMode = BaseMaterial3D.CullModeEnum.Disabled,
                Roughness = 0.88f,
                Metallic = 0.0f
            };

            // Bucket grass transforms into 10x10 spatial chunks (72x72m each)
            var buckets = new List<Transform3D>[GridCount * GridCount];
            for (int i = 0; i < buckets.Length; i++) buckets[i] = new List<Transform3D>(80);

            int lw = layoutImg.GetWidth();
            int lh = layoutImg.GetHeight();
            int hw = heightImg != null ? heightImg.GetWidth() : 0;
            int hh = heightImg != null ? heightImg.GetHeight() : 0;

            var rng = new Random(72099);
            // Dense wild grass tufts (1.95m jittered grid) hugging tree bases, rocks, cliff rims, and walls
            const float step = 1.95f;
            for (float gz = -348f; gz <= 348f; gz += step)
            {
                for (float gx = -348f; gx <= 348f; gx += step)
                {
                    float x = gx + (float)(rng.NextDouble() - 0.5) * step * 0.88f;
                    float z = gz + (float)(rng.NextDouble() - 0.5) * step * 0.88f;
                    float u = (x + MapHalfExtent) / (MapHalfExtent * 2.0f);
                    float v = (z + MapHalfExtent) / (MapHalfExtent * 2.0f);
                    if (u < 0.01f || u > 0.99f || v < 0.01f || v > 0.99f) continue;

                    int px = Math.Clamp((int)(u * (lw - 1)), 0, lw - 1);
                    int py = Math.Clamp((int)(v * (lh - 1)), 0, lh - 1);
                    Color mask = layoutImg.GetPixel(px, py);

                    // Channel R = intentional grass border along walls/trees/rocks/ruins
                    if (mask.R < 0.44f) continue;

                    float y = 0.0f;
                    if (heightImg != null)
                    {
                        int hpx = Math.Clamp((int)(u * (hw - 1)), 0, hw - 1);
                        int hpy = Math.Clamp((int)(v * (hh - 1)), 0, hh - 1);
                        float hn = heightImg.GetPixel(hpx, hpy).R;
                        if (hn > 0.09f) continue;
                        y = hn * 16.0f;
                    }

                    // Feather density cleanly along the dirt transition edge
                    if (mask.R < 0.72f && rng.NextDouble() > 0.52) continue;

                    int cx = Math.Clamp((int)((x + MapHalfExtent) / CellSize), 0, GridCount - 1);
                    int cz = Math.Clamp((int)((z + MapHalfExtent) / CellSize), 0, GridCount - 1);

                    float yaw = (float)(rng.NextDouble() * Math.PI * 2.0);
                    float scaleXZ = 1.18f + (float)rng.NextDouble() * 0.95f;
                    float scaleY = 0.65f + (float)rng.NextDouble() * 0.58f;
                    var basis = Basis.FromEuler(new Vector3(0f, yaw, 0f)).Scaled(new Vector3(scaleXZ, scaleY, scaleXZ));
                    buckets[cz * GridCount + cx].Add(new Transform3D(basis, new Vector3(x, y - 0.05f, z)));
                }
            }

            _grassChunks.Clear();
            for (int cz = 0; cz < GridCount; cz++)
            {
                for (int cx = 0; cx < GridCount; cx++)
                {
                    List<Transform3D> list = buckets[cz * GridCount + cx];
                    if (list.Count == 0) continue;

                    var mm = new MultiMesh
                    {
                        TransformFormat = MultiMesh.TransformFormatEnum.Transform3D,
                        Mesh = tuftMesh,
                        InstanceCount = list.Count
                    };
                    for (int i = 0; i < list.Count; i++)
                    {
                        mm.SetInstanceTransform(i, list[i]);
                    }

                    var mmi = new MultiMeshInstance3D
                    {
                        Name = $"EdgeGrass_{cx}_{cz}",
                        Multimesh = mm,
                        MaterialOverride = tuftMat,
                        CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                        VisibilityRangeEnd = 44.0f,
                        VisibilityRangeEndMargin = 4.0f
                    };
                    _grassRoot.AddChild(mmi);
                    _grassChunks.Add(mmi);
                }
            }
        }

        private static Image LoadMaskImage(string resPath)
        {
            if (!ResourceLoader.Exists(resPath)) return null;
            Texture2D tex = GD.Load<Texture2D>(resPath);
            if (tex != null)
            {
                Image img = tex.GetImage();
                if (img != null && !img.IsEmpty()) return img;
            }
            string abs = ProjectSettings.GlobalizePath(resPath);
            return FileAccess.FileExists(abs) ? Image.LoadFromFile(abs) : null;
        }

        /// <summary>
        /// Builds a crisp 3-plane crossed wild grass tuft mesh (6 triangles, upward normals for soft shading).
        /// </summary>
        private static ArrayMesh BuildCrossedGrassTuftMesh()
        {
            var st = new SurfaceTool();
            st.Begin(Mesh.PrimitiveType.Triangles);

            const float hw = 0.58f;
            const float h = 0.72f;
            float[] angles = { 0f, Mathf.Pi / 3f, 2f * Mathf.Pi / 3f };

            for (int i = 0; i < angles.Length; i++)
            {
                float c = Mathf.Cos(angles[i]) * hw;
                float s = Mathf.Sin(angles[i]) * hw;

                Vector3 p0 = new(-c, 0f, -s);
                Vector3 p1 = new(c, 0f, s);
                Vector3 p2 = new(c, h, s);
                Vector3 p3 = new(-c, h, -s);
                Vector3 upN = Vector3.Up;

                st.SetNormal(upN); st.SetUV(new Vector2(0f, 1f)); st.AddVertex(p0);
                st.SetNormal(upN); st.SetUV(new Vector2(1f, 1f)); st.AddVertex(p1);
                st.SetNormal(upN); st.SetUV(new Vector2(1f, 0f)); st.AddVertex(p2);

                st.SetNormal(upN); st.SetUV(new Vector2(0f, 1f)); st.AddVertex(p0);
                st.SetNormal(upN); st.SetUV(new Vector2(1f, 0f)); st.AddVertex(p2);
                st.SetNormal(upN); st.SetUV(new Vector2(0f, 0f)); st.AddVertex(p3);
            }

            return st.Commit();
        }

        /// <summary>
        /// Adds a drifting blue-silver twilight mist plane around the island cliff base so the void
        /// below outer cliffs looks deep & atmospheric instead of flat black (like the r09_c03 reference).
        /// </summary>
        private void BuildAbyssMistSkirt()
        {
            if (_map720Root == null || !IsInstanceValid(_map720Root)) return;
            if (_map720Root.GetNodeOrNull("DarkAvalonAbyssMist") != null) return;

            var mistShader = new Shader
            {
                Code = @"
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

varying vec3 v_wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge_dist = max(abs(v_wpos.x), abs(v_wpos.z));
	float rim_mask = smoothstep(336.0, 366.0, edge_dist);
	vec2 uv1 = v_wpos.xz * 0.032 + vec2(TIME * 0.025, -TIME * 0.015);
	vec2 uv2 = v_wpos.xz * 0.075 + vec2(-TIME * 0.018, TIME * 0.022);
	float cloud = noise(uv1) * 0.62 + noise(uv2) * 0.38;
	vec3 mist_col = mix(vec3(0.11, 0.16, 0.24), vec3(0.32, 0.42, 0.54), cloud);
	ALBEDO = mist_col;
	ALPHA = rim_mask * clamp(0.28 + cloud * 0.46, 0.0, 0.72);
}
"
            };
            var mistMat = new ShaderMaterial { Shader = mistShader };
            // Chi dat 4 dai suong mu doc mep vuc ngoai ban do (khong phu qua tam map -> khong ton fillrate khi choi!)
            var mistRoot = new Node3D { Name = "DarkAvalonAbyssMist" };
            (string Name, Vector2 Size, Vector3 Pos)[] strips =
            {
                ("MistNorth", new Vector2(960f, 150f), new Vector3(0f, -0.85f, -410f)),
                ("MistSouth", new Vector2(960f, 150f), new Vector3(0f, -0.85f,  410f)),
                ("MistWest",  new Vector2(150f, 670f), new Vector3(-410f, -0.85f, 0f)),
                ("MistEast",  new Vector2(150f, 670f), new Vector3( 410f, -0.85f, 0f)),
            };
            foreach (var s in strips)
            {
                var plane = new MeshInstance3D
                {
                    Name = s.Name,
                    Mesh = new PlaneMesh { Size = s.Size, SubdivideWidth = 1, SubdivideDepth = 1 },
                    MaterialOverride = mistMat,
                    CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                    Position = s.Pos
                };
                mistRoot.AddChild(plane);
            }
            _map720Root.AddChild(mistRoot);
        }

        /// <summary>
        /// Grounds bright plastic-looking rocks & slightly mutes vivid autumn trees at runtime so they
        /// blend seamlessly into the moonlit Dark Avalon palette (zero edits to .glb/.tscn files).
        /// </summary>
        private void ToneRocksAndTreesForMoonlight()
        {
            if (_map720Root == null || !IsInstanceValid(_map720Root)) return;
            var touchedMats = new HashSet<ulong>();

            void ToneSubtree(Node root, bool isRock, bool isTree)
            {
                if (root == null) return;
                if (root is MultiMeshInstance3D mmi)
                {
                    ToneMaterial(mmi.MaterialOverride, isRock, isTree, touchedMats);
                    if (mmi.Multimesh != null)
                    {
                        if (isRock && mmi.Multimesh.UseColors)
                        {
                            // Desaturate lavender/tan per-instance rock colors into deep weathered moonlight slate
                            int count = mmi.Multimesh.InstanceCount;
                            for (int i = 0; i < count; i++)
                            {
                                Color ic = mmi.Multimesh.GetInstanceColor(i);
                                float lum = ic.R * 0.30f + ic.G * 0.58f + ic.B * 0.12f;
                                Color slate = new Color(
                                    Mathf.Lerp(lum, ic.R, 0.25f) * 0.62f,
                                    Mathf.Lerp(lum, ic.G, 0.25f) * 0.67f,
                                    Mathf.Lerp(lum, ic.B, 0.30f) * 0.75f,
                                    ic.A);
                                mmi.Multimesh.SetInstanceColor(i, slate);
                            }
                        }
                        if (mmi.Multimesh.Mesh != null)
                        {
                            Mesh mesh = mmi.Multimesh.Mesh;
                            for (int s = 0; s < mesh.GetSurfaceCount(); s++)
                            {
                                ToneMaterial(mesh.SurfaceGetMaterial(s), isRock, isTree, touchedMats);
                            }
                        }
                    }
                }
                foreach (Node ch in root.GetChildren())
                {
                    string n = ch.Name.ToString();
                    bool childRock = isRock || n.StartsWith("Rocks", StringComparison.OrdinalIgnoreCase);
                    bool childTree = isTree || n.StartsWith("Tree", StringComparison.OrdinalIgnoreCase);
                    ToneSubtree(ch, childRock, childTree);
                }
            }

            ToneSubtree(_map720Root.GetNodeOrNull("StaticScatter"), false, false);
            ToneSubtree(_map720Root.GetNodeOrNull("MapProps720"), false, false);
            ToneSubtree(_map720Root.GetNodeOrNull("ChunkedScatter720"), false, false);
            ToneSubtree(_map720Root.GetNodeOrNull("ChunkedPropsAndWalls720"), false, false);
            ToneLandmarkStonework(touchedMats);
        }

        /// <summary>
        /// Tile r09_c08 layout refinement: removes the jarring white rock-pillar row cluttering the open
        /// courtyard west of the Circular Temple (x: 233..252, z: 314..332) — both visuals and colliders.
        /// </summary>
        private void CleanUpTileR09C08Clutter()
        {
            if (_map720Root == null || !IsInstanceValid(_map720Root)) return;

            // 1. Disable the 4 pillar colliders in the r09_c08 clearing
            Node propColliders = _map720Root.GetNodeOrNull("MapProps720/PropColliders");
            if (propColliders != null)
            {
                foreach (Node ch in propColliders.GetChildren())
                {
                    if (ch is CollisionShape3D col && col.Name.ToString().Contains("rocks_pillar", StringComparison.OrdinalIgnoreCase))
                    {
                        Vector3 p = col.GlobalPosition;
                        if (p.X >= 233f && p.X <= 252f && p.Z >= 314f && p.Z <= 332f)
                        {
                            col.Disabled = true;
                        }
                    }
                }
            }

            // 2. Hide corresponding RocksAndPillars MultiMesh instances in both chunked & source nodes
            void ZeroOutPillarsIn(Node root)
            {
                if (root == null) return;
                foreach (Node ch in root.GetChildren())
                {
                    if (ch is MultiMeshInstance3D mmi && mmi.Multimesh != null &&
                        ch.Name.ToString().Contains("RocksAndPillars", StringComparison.OrdinalIgnoreCase))
                    {
                        MultiMesh mm = mmi.Multimesh;
                        int count = mm.InstanceCount;
                        for (int i = 0; i < count; i++)
                        {
                            Transform3D xf = mmi.GlobalTransform * mm.GetInstanceTransform(i);
                            Vector3 o = xf.Origin;
                            if (o.X >= 233f && o.X <= 252f && o.Z >= 314f && o.Z <= 332f)
                            {
                                mm.SetInstanceTransform(i, new Transform3D(Basis.Identity.Scaled(Vector3.Zero), new Vector3(0f, -200f, 0f)));
                            }
                        }
                    }
                }
            }

            ZeroOutPillarsIn(_map720Root.GetNodeOrNull("ChunkedPropsAndWalls720"));
            ZeroOutPillarsIn(_map720Root.GetNodeOrNull("MapProps720"));
        }

        /// <summary>
        /// Tile r09_c04 layout refinement (x: -72..0, z: 288..360): clears ~70% of loose scattered rocks
        /// obstructing the open grass & Y-shaped trail while keeping ~4-5 grounded accent rocks near tree bases.
        /// </summary>
        private void CleanUpTileR09C04Clutter()
        {
            if (_map720Root == null || !IsInstanceValid(_map720Root)) return;

            // Keep only a few compact accent rocks matching the r09_c04 reference composition
            Vector2[] keepAnchors =
            {
                new(-64f, 300f), // top-left tree base
                new(-51f, 302f), // upper-left red tree base
                new(-63f, 336f), // bottom-left lone cypress base
                new(-45f, 320f), // center-left grass edge boulder
                new(-18f, 315f), // near twin red trees
            };

            bool ShouldClearRockAt(float x, float z)
            {
                if (x < -72f || x > 0f || z < 288f || z > 356f) return false;
                for (int k = 0; k < keepAnchors.Length; k++)
                {
                    float dx = x - keepAnchors[k].X;
                    float dz = z - keepAnchors[k].Y;
                    if (dx * dx + dz * dz < 5.5f * 5.5f) return false;
                }
                return true;
            }

            // 1. Disable colliders of cleared rock clusters inside r09_c04
            Node clusterCols = _map720Root.GetNodeOrNull("StaticScatter/LargeClusterColliders");
            if (clusterCols != null)
            {
                foreach (Node ch in clusterCols.GetChildren())
                {
                    if (ch is CollisionShape3D col && ShouldClearRockAt(col.GlobalPosition.X, col.GlobalPosition.Z))
                    {
                        // Keep tree trunks intact; rock clusters sit near ground and aren't aligned with tree trunks
                        col.Disabled = true;
                    }
                }
            }

            // 2. Zero out scattered Rocks_* MultiMesh instances inside r09_c04 (keep keepAnchors)
            void ThinRocksIn(Node root)
            {
                if (root == null) return;
                foreach (Node ch in root.GetChildren())
                {
                    if (ch is MultiMeshInstance3D mmi && mmi.Multimesh != null &&
                        ch.Name.ToString().StartsWith("Rocks", StringComparison.OrdinalIgnoreCase))
                    {
                        MultiMesh mm = mmi.Multimesh;
                        int count = mm.InstanceCount;
                        for (int i = 0; i < count; i++)
                        {
                            Transform3D xf = mmi.GlobalTransform * mm.GetInstanceTransform(i);
                            if (ShouldClearRockAt(xf.Origin.X, xf.Origin.Z))
                            {
                                mm.SetInstanceTransform(i, new Transform3D(Basis.Identity.Scaled(Vector3.Zero), new Vector3(0f, -200f, 0f)));
                            }
                        }
                    }
                }
            }

            ThinRocksIn(_map720Root.GetNodeOrNull("ChunkedScatter720"));
            ThinRocksIn(_map720Root.GetNodeOrNull("StaticScatter"));
        }

        /// <summary>
        /// Weathers bright white stonework on the Circular Temple (r09_c08) & major monuments into aged
        /// moonlight limestone so warm portal torchlight contrasts dramatically against cool exterior stone.
        /// </summary>
        private void ToneLandmarkStonework(HashSet<ulong> touched)
        {
            Node poisRoot = _map720Root.GetNodeOrNull("POIs");
            if (poisRoot == null) return;

            void WalkTempleMeshes(Node n)
            {
                if (n is MeshInstance3D mi && mi.Mesh != null)
                {
                    if (mi.MaterialOverride is BaseMaterial3D ov && touched.Add(ov.GetInstanceId()))
                    {
                        WeatherStoneMaterial(ov);
                    }
                    int sc = mi.Mesh.GetSurfaceCount();
                    for (int s = 0; s < sc; s++)
                    {
                        Material mat = mi.GetActiveMaterial(s);
                        if (mat is BaseMaterial3D bm && touched.Add(bm.GetInstanceId()))
                        {
                            WeatherStoneMaterial(bm);
                        }
                    }
                }
                foreach (Node ch in n.GetChildren()) WalkTempleMeshes(ch);
            }

            foreach (Node region in poisRoot.GetChildren())
            {
                foreach (Node b in region.GetChildren())
                {
                    string bn = b.Name.ToString();
                    if (bn.Contains("circular_temple", StringComparison.OrdinalIgnoreCase) ||
                        bn.Contains("monument", StringComparison.OrdinalIgnoreCase))
                    {
                        WalkTempleMeshes(b);
                    }
                }
            }
        }

        private static void WeatherStoneMaterial(BaseMaterial3D bm)
        {
            Color c = bm.AlbedoColor;
            // Detect bright yellow/gold trim vs pale white stone
            bool isGoldTrim = c.R > 0.7f && c.G > 0.55f && c.B < 0.45f;
            if (isGoldTrim)
            {
                bm.AlbedoColor = new Color(c.R * 0.78f, c.G * 0.72f, c.B * 0.58f, c.A);
                bm.Metallic = Mathf.Max(bm.Metallic, 0.45f);
                bm.Roughness = Mathf.Clamp(bm.Roughness * 0.75f, 0.28f, 0.55f);
            }
            else
            {
                bm.AlbedoColor = new Color(c.R * 0.74f, c.G * 0.77f, c.B * 0.83f, c.A);
                bm.Roughness = Mathf.Clamp(bm.Roughness, 0.65f, 0.92f);
            }
        }

        private static void ToneMaterial(Material mat, bool isRock, bool isTree, HashSet<ulong> touched)
        {
            if (mat is not BaseMaterial3D bm) return;
            if (!touched.Add(bm.GetInstanceId())) return;

            if (isRock)
            {
                // Shift pale lavender/tan rocks into deep weathered slate stone that catches cool moonlight
                Color c = bm.AlbedoColor;
                bm.AlbedoColor = new Color(c.R * 0.56f, c.G * 0.62f, c.B * 0.72f, c.A);
                bm.Roughness = Mathf.Clamp(bm.Roughness * 0.92f, 0.52f, 0.84f);
                bm.Metallic = Mathf.Max(bm.Metallic, 0.06f);
            }
            else if (isTree)
            {
                Color c = bm.AlbedoColor;
                string mname = bm.ResourceName ?? "";
                bool isPaleTrunk = (c.R > 0.72f && c.G > 0.72f && c.B > 0.72f && bm.AlbedoTexture == null)
                    || mname.Contains("trunk", StringComparison.OrdinalIgnoreCase)
                    || mname.Contains("bark", StringComparison.OrdinalIgnoreCase)
                    || mname.Contains("wood", StringComparison.OrdinalIgnoreCase);
                if (isPaleTrunk)
                {
                    // Fix pale/white tree roots & trunks across the entire 720m map into deep dark bark
                    bm.AlbedoColor = new Color(0.20f, 0.14f, 0.10f, c.A);
                    bm.Roughness = 0.92f;
                }
                else
                {
                    // Keep rich warm autumn gold & crimson foliage while softening harsh bright highlights
                    bm.AlbedoColor = new Color(c.R * 0.84f, c.G * 0.83f, c.B * 0.85f, c.A);
                    bm.Roughness = Mathf.Clamp(bm.Roughness, 0.72f, 0.95f);
                }
            }
        }
    }
}
