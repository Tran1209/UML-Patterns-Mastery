namespace SurvivalHeroes.Gameplay.World
{
    using System;
    using System.Collections.Generic;
    using Godot;

    public enum GraphicsQualityPreset
    {
        LowIntelUhd = 0,
        Medium = 1,
        High = 2,
        UltraLowPotato = 3
    }

    /// <summary>
    /// Applies runtime-only performance optimizations to an instanced Map720 scene without
    /// modifying Map720.tscn on disk: 10x10 spatial chunking (72x72m) for Rocks/TreeVariants,
    /// directional shadow tuning, aggressive shadow caster culling, visibility range budgets,
    /// POILabels hiding, and terrain_720.gdshader low_spec_fast_pbr toggling.
    /// </summary>
    public partial class Map720RuntimeOptimizer : Node
    {
        private const float MapHalfExtent = 360.0f;
        private const int GridCount = 10;
        private const float CellSize = 72.0f;

        private static readonly string[] LargePropBatchNames =
        {
            "RocksAndPillarsMultiMesh",
            "RunicAltarsMultiMesh",
            "KnightStatuesMultiMesh",
            "CliffSpiresMultiMesh",
            "StreetLampsMultiMesh"
        };

        public static Map720RuntimeOptimizer Instance { get; private set; }

        public GraphicsQualityPreset CurrentPreset { get; private set; } = GraphicsQualityPreset.LowIntelUhd;
        public float RecommendedCameraFar { get; private set; } = 115.0f;

        private Node _map720Root;
        private Node3D _chunkedScatterRoot;
        private Node3D _chunkedPropsAndWallsRoot;
        private readonly List<MultiMeshInstance3D> _rockChunks = new();
        private readonly List<MultiMeshInstance3D> _treeChunks = new();
        private readonly List<GeometryInstance3D> _interactableGeoms = new();
        private readonly List<(GeometryInstance3D Geom, bool IsLargeProp)> _mapPropGeoms = new();
        private readonly List<(GeometryInstance3D Geom, bool IsCourtyardWall)> _dividerWallGeoms = new();
        private readonly List<(MultiMeshInstance3D Chunk, bool IsLargeProp)> _mapPropChunks = new();
        private readonly List<(MultiMeshInstance3D Chunk, bool IsCourtyardWall)> _dividerWallChunks = new();
        private readonly List<Node> _buildingControllers = new();
        private readonly List<ShaderMaterial> _terrainShaderMaterials = new();
        private DirectionalLight3D _directionalLight;
        private float _origShadowBias = 0.1f;
        private bool _origShadowEnabled = true;
        private bool _hasSavedShadowBias;
        private WorldEnvironment _worldEnvironment;
        private Viewport.Msaa _origMsaa3D = Viewport.Msaa.Disabled;
        private float _origScaling3DScale = 1.0f;
        private Viewport.Scaling3DModeEnum _origScaling3DMode = Viewport.Scaling3DModeEnum.Bilinear;
        private bool _hasSavedMsaa3D;
        private bool _origGlowEnabled;
        private bool _origSsaoEnabled;
        private bool _origSsilEnabled;
        private bool _origSdfgiEnabled;
        private bool _origVolumetricFogEnabled;
        private bool _origFogEnabled;
        private Godot.Environment.FogModeEnum _origFogMode;
        private float _origFogDepthBegin;
        private float _origFogDepthEnd;
        private Color _origFogLightColor;
        private float _origFogDensity;
        private float _origAmbientLightEnergy = 0.72f;
        private bool _hasSavedWorldEnvFlags;
        private CanvasLayer _vignetteLayer;
        private TextureRect _vignetteRect;
        private StandardMaterial3D _blobShadowMat;
        private QuadMesh _blobShadowMesh;
        private readonly List<MeshInstance3D> _managedBlobShadows = new();
        private DarkAvalonAtmosphere _darkAvalonAtmosphere;
        private bool _initialized;

        public override void _EnterTree()
        {
            Instance = this;
        }

        public override void _ExitTree()
        {
            if (Instance == this)
            {
                Instance = null;
            }
        }

        public void InitializeAndOptimize(Node map720Root, GraphicsQualityPreset preset = GraphicsQualityPreset.LowIntelUhd)
        {
            Instance = this;
            if (map720Root == null || !IsInstanceValid(map720Root))
            {
                return;
            }

            if (_map720Root != map720Root || !_initialized)
            {
                _map720Root = map720Root;
                ResetCachedReferences();
                CacheSceneTargets();
                BuildChunkedScatterIfNeeded();
                BuildChunkedPropsAndWallsIfNeeded();
                ApplyStaticShadowCulling();
                HidePoiLabels();
                EnsureDarkAvalonAtmosphere();
                _initialized = true;
            }

            SetQualityPreset(preset);
        }

        private void EnsureDarkAvalonAtmosphere()
        {
            if (_darkAvalonAtmosphere == null || !IsInstanceValid(_darkAvalonAtmosphere))
            {
                _darkAvalonAtmosphere = new DarkAvalonAtmosphere { Name = "DarkAvalonAtmosphere" };
                AddChild(_darkAvalonAtmosphere);
            }
            _darkAvalonAtmosphere.Initialize(_map720Root);
        }

        public void ApplyPreset(GraphicsQualityPreset preset)
        {
            SetQualityPreset(preset);
        }

        public void SetQualityPreset(GraphicsQualityPreset preset)
        {
            CurrentPreset = preset;
            bool isPotato = preset == GraphicsQualityPreset.UltraLowPotato;
            bool isLowOrPotato = isPotato || preset == GraphicsQualityPreset.LowIntelUhd;

            RecommendedCameraFar = preset switch
            {
                GraphicsQualityPreset.UltraLowPotato => 68.0f,
                GraphicsQualityPreset.LowIntelUhd => 84.0f,
                GraphicsQualityPreset.Medium => 125.0f,
                _ => 165.0f
            };

            if (!_initialized || _map720Root == null || !IsInstanceValid(_map720Root))
            {
                return;
            }

            float chunkVisRange = preset switch
            {
                GraphicsQualityPreset.UltraLowPotato => 56.0f,
                GraphicsQualityPreset.LowIntelUhd => 76.0f,
                GraphicsQualityPreset.Medium => 120.0f,
                _ => 160.0f
            };

            float buildingVisRange = RecommendedCameraFar;

            float interactableVisRange = preset switch
            {
                GraphicsQualityPreset.UltraLowPotato => 42.0f,
                GraphicsQualityPreset.LowIntelUhd => 54.0f,
                GraphicsQualityPreset.Medium => 70.0f,
                _ => 95.0f
            };

            float mapPropVisRange = preset switch
            {
                GraphicsQualityPreset.UltraLowPotato => 46.0f,
                GraphicsQualityPreset.LowIntelUhd => 58.0f,
                GraphicsQualityPreset.Medium => 88.0f,
                _ => 115.0f
            };

            float dividerVisRange = preset switch
            {
                GraphicsQualityPreset.UltraLowPotato => 62.0f,
                GraphicsQualityPreset.LowIntelUhd => 84.0f,
                GraphicsQualityPreset.Medium => 125.0f,
                _ => 165.0f
            };

            // 1. Update existing chunked MultiMesh nodes without re-splitting
            for (int i = 0; i < _rockChunks.Count; i++)
            {
                MultiMeshInstance3D chunk = _rockChunks[i];
                if (!IsInstanceValid(chunk)) continue;
                chunk.VisibilityRangeEnd = chunkVisRange;
                chunk.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            }

            var treeShadowMode = isLowOrPotato
                ? GeometryInstance3D.ShadowCastingSetting.Off
                : GeometryInstance3D.ShadowCastingSetting.On;

            for (int i = 0; i < _treeChunks.Count; i++)
            {
                MultiMeshInstance3D chunk = _treeChunks[i];
                if (!IsInstanceValid(chunk)) continue;
                chunk.VisibilityRangeEnd = chunkVisRange;
                chunk.CastShadow = treeShadowMode;
            }

            // 2. Tune DirectionalLight3D shadow budget (Trick #2: Shadow Off in UltraLowPotato + Blob Shadows)
            if (_directionalLight != null && IsInstanceValid(_directionalLight))
            {
                _directionalLight.ShadowEnabled = isPotato ? false : (_hasSavedShadowBias ? _origShadowEnabled : true);

                _directionalLight.DirectionalShadowMode = preset == GraphicsQualityPreset.High
                    ? DirectionalLight3D.ShadowMode.Parallel4Splits
                    : DirectionalLight3D.ShadowMode.Orthogonal;

                _directionalLight.DirectionalShadowMaxDistance = preset switch
                {
                    GraphicsQualityPreset.UltraLowPotato => 24.0f,
                    GraphicsQualityPreset.LowIntelUhd => 38.0f,
                    GraphicsQualityPreset.Medium => 72.0f,
                    _ => 95.0f
                };

                _directionalLight.ShadowBias = isLowOrPotato
                    ? 0.08f
                    : (_hasSavedShadowBias ? _origShadowBias : 0.1f);

                _directionalLight.ShadowBlur = preset switch
                {
                    GraphicsQualityPreset.UltraLowPotato => 0.0f,
                    GraphicsQualityPreset.LowIntelUhd => 0.0f,
                    GraphicsQualityPreset.Medium => 0.5f,
                    _ => 1.0f
                };
            }

            // 2a. Enforce IsoCamera Far plane, MSAA & Trick #3 (3D Render Scale 78% while 2D UI stays 100% crisp)
            Viewport vp = IsInsideTree() ? GetViewport() : null;
            if (vp != null && IsInstanceValid(vp))
            {
                if (isLowOrPotato)
                {
                    vp.Msaa3D = Viewport.Msaa.Disabled;
                }
                else if (_hasSavedMsaa3D)
                {
                    vp.Msaa3D = _origMsaa3D;
                }

                if (isPotato)
                {
                    vp.Scaling3DMode = Viewport.Scaling3DModeEnum.Bilinear;
                    vp.Scaling3DScale = 0.78f;
                }
                else if (_hasSavedMsaa3D)
                {
                    vp.Scaling3DMode = _origScaling3DMode;
                    vp.Scaling3DScale = _origScaling3DScale;
                }

                // GL Compatibility ignores Scaling3DScale on OpenGL 3.3, so cap 1080p+ fill-rate via Root Window Viewport stretch!
                Window rootWin = GetTree()?.Root;
                if (rootWin != null && IsInstanceValid(rootWin))
                {
                    if (isPotato)
                    {
                        rootWin.ContentScaleSize = new Vector2I(1024, 576);
                        rootWin.ContentScaleMode = Window.ContentScaleModeEnum.Viewport;
                    }
                    else if (preset == GraphicsQualityPreset.LowIntelUhd)
                    {
                        rootWin.ContentScaleSize = new Vector2I(1280, 720);
                        rootWin.ContentScaleMode = Window.ContentScaleModeEnum.Viewport;
                    }
                    else
                    {
                        rootWin.ContentScaleSize = new Vector2I(1366, 768);
                        rootWin.ContentScaleMode = Window.ContentScaleModeEnum.CanvasItems;
                    }
                }

                Camera3D activeCam = vp.GetCamera3D();
                if (activeCam != null && IsInstanceValid(activeCam))
                {
                    activeCam.Far = RecommendedCameraFar;
                }
            }
            if (_map720Root.GetNodeOrNull<Camera3D>("Environment/Camera3D") is Camera3D mapCam && IsInstanceValid(mapCam))
            {
                mapCam.Far = RecommendedCameraFar;
            }

            // 2b. WorldEnvironment: Trick #1 (Distance Fog 46..74m) + Trick #5 (Stylized Ambient Lift) + PostFX off
            if (_worldEnvironment != null && IsInstanceValid(_worldEnvironment) && _worldEnvironment.Environment != null)
            {
                Godot.Environment env = _worldEnvironment.Environment;
                if (isLowOrPotato)
                {
                    env.GlowEnabled = false;
                    env.SsaoEnabled = false;
                    env.SsilEnabled = false;
                    env.SdfgiEnabled = false;
                    env.VolumetricFogEnabled = false;
                }
                else if (_hasSavedWorldEnvFlags)
                {
                    env.GlowEnabled = _origGlowEnabled;
                    env.SsaoEnabled = _origSsaoEnabled;
                    env.SsilEnabled = _origSsilEnabled;
                    env.SdfgiEnabled = _origSdfgiEnabled;
                    env.VolumetricFogEnabled = _origVolumetricFogEnabled;
                }

                if (isPotato)
                {
                    env.FogEnabled = true;
                    env.FogMode = Godot.Environment.FogModeEnum.Depth;
                    env.FogDepthBegin = 46.0f;
                    env.FogDepthEnd = 74.0f;
                    env.FogLightColor = new Color(0.11f, 0.16f, 0.25f, 1.0f);
                    env.FogLightEnergy = 1.0f;
                    env.FogDensity = 0.72f;
                    env.FogSkyAffect = 0.35f;
                    env.AmbientLightEnergy = Mathf.Max(_origAmbientLightEnergy, 0.88f);
                }
                else if (_hasSavedWorldEnvFlags)
                {
                    env.FogEnabled = _origFogEnabled;
                    env.FogMode = _origFogMode;
                    env.FogDepthBegin = _origFogDepthBegin;
                    env.FogDepthEnd = _origFogDepthEnd;
                    env.FogLightColor = _origFogLightColor;
                    env.FogDensity = _origFogDensity;
                    env.AmbientLightEnergy = _origAmbientLightEnergy;
                }
            }

            // 2c. Trick #4 (4-corner Atmospheric Vignette), Trick #2 (Blob Shadows) & Dark Avalon Atmosphere
            ApplyVignetteOverlay(true);
            RefreshBlobShadows(isPotato);
            _darkAvalonAtmosphere?.ApplyQuality(preset, _directionalLight, _worldEnvironment);

            // 3. Building visibility range & low-spec roof/wall shadow budget
            bool buildingLowSpec = isLowOrPotato;
            bool buildingCastShadow = !isLowOrPotato;
            for (int i = 0; i < _buildingControllers.Count; i++)
            {
                Node ctrl = _buildingControllers[i];
                if (!IsInstanceValid(ctrl)) continue;
                ctrl.Call("set_low_spec_mode", buildingLowSpec, buildingVisRange, buildingCastShadow);
            }

            // 4. Interactables720 visibility range
            for (int i = 0; i < _interactableGeoms.Count; i++)
            {
                GeometryInstance3D geom = _interactableGeoms[i];
                if (!IsInstanceValid(geom)) continue;
                geom.VisibilityRangeEnd = interactableVisRange;
            }

            // 5. MapProps720 spatial chunks + keep hidden unchunked sources CastShadow = Off (PERF-04)
            for (int i = 0; i < _mapPropGeoms.Count; i++)
            {
                var (geom, _) = _mapPropGeoms[i];
                if (!IsInstanceValid(geom)) continue;
                geom.VisibilityRangeEnd = 0.0f;
                geom.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            }
            for (int i = 0; i < _mapPropChunks.Count; i++)
            {
                var (chunk, isLargeProp) = _mapPropChunks[i];
                if (!IsInstanceValid(chunk)) continue;
                chunk.VisibilityRangeEnd = mapPropVisRange;
                chunk.CastShadow = (preset == GraphicsQualityPreset.High && isLargeProp)
                    ? GeometryInstance3D.ShadowCastingSetting.On
                    : GeometryInstance3D.ShadowCastingSetting.Off;
            }

            // 5b. DividerWallsVisuals spatial chunks + keep CourtyardWallsMultiMesh CastShadow = Off always (PERF-04)
            var dividerWallShadow = isLowOrPotato
                ? GeometryInstance3D.ShadowCastingSetting.Off
                : GeometryInstance3D.ShadowCastingSetting.On;
            for (int i = 0; i < _dividerWallGeoms.Count; i++)
            {
                var (geom, isCourtyardWall) = _dividerWallGeoms[i];
                if (!IsInstanceValid(geom)) continue;
                geom.VisibilityRangeEnd = 0.0f;
                geom.CastShadow = isCourtyardWall
                    ? GeometryInstance3D.ShadowCastingSetting.Off
                    : dividerWallShadow;
            }
            for (int i = 0; i < _dividerWallChunks.Count; i++)
            {
                var (chunk, isCourtyardWall) = _dividerWallChunks[i];
                if (!IsInstanceValid(chunk)) continue;
                chunk.VisibilityRangeEnd = dividerVisRange;
                chunk.CastShadow = isCourtyardWall
                    ? GeometryInstance3D.ShadowCastingSetting.Off
                    : dividerWallShadow;
            }

            // 6. Toggle terrain_720.gdshader low_spec_fast_pbr uniform (true in Low & Medium, false in High)
            bool fastPbr = preset != GraphicsQualityPreset.High;
            for (int i = 0; i < _terrainShaderMaterials.Count; i++)
            {
                ShaderMaterial sm = _terrainShaderMaterials[i];
                if (!IsInstanceValid(sm)) continue;
                sm.SetShaderParameter("low_spec_fast_pbr", fastPbr);
            }
        }

        public void RefreshBlobShadows(bool enabled)
        {
            if (enabled)
            {
                EnsureBlobShadowResources();
                SceneTree tree = IsInsideTree() ? GetTree() : null;
                if (tree != null)
                {
                    foreach (Node n in tree.GetNodesInGroup("player"))
                    {
                        if (n is Node3D n3) EnsureBlobShadowChild(n3, 1.45f);
                    }
                    Node parentRoot = _map720Root?.GetParent();
                    Node combatantsRoot = parentRoot?.GetNodeOrNull("HybridMatchDirector/HybridCombatants");
                    if (combatantsRoot != null)
                    {
                        foreach (Node child in combatantsRoot.GetChildren())
                        {
                            if (child is Node3D c3) EnsureBlobShadowChild(c3, 1.55f);
                        }
                    }
                }
            }

            for (int i = _managedBlobShadows.Count - 1; i >= 0; i--)
            {
                MeshInstance3D m = _managedBlobShadows[i];
                if (!IsInstanceValid(m))
                {
                    _managedBlobShadows.RemoveAt(i);
                    continue;
                }
                m.Visible = enabled;
            }
        }

        private void EnsureBlobShadowResources()
        {
            if (_blobShadowMat != null && _blobShadowMesh != null) return;

            const int sz = 64;
            var img = Image.CreateEmpty(sz, sz, false, Image.Format.Rgba8);
            float half = (sz - 1) * 0.5f;
            for (int y = 0; y < sz; y++)
            {
                for (int x = 0; x < sz; x++)
                {
                    float dx = (x - half) / half;
                    float dy = (y - half) / half;
                    float r = Mathf.Sqrt(dx * dx + dy * dy);
                    float a = Mathf.Clamp(1.0f - r, 0.0f, 1.0f);
                    a = a * a * 0.58f;
                    img.SetPixel(x, y, new Color(0.03f, 0.05f, 0.09f, a));
                }
            }
            var tex = ImageTexture.CreateFromImage(img);
            _blobShadowMat = new StandardMaterial3D
            {
                AlbedoTexture = tex,
                Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
                CullMode = BaseMaterial3D.CullModeEnum.Disabled,
                NoDepthTest = false,
                RenderPriority = 1
            };
            _blobShadowMesh = new QuadMesh { Size = new Vector2(1.0f, 1.0f) };
        }

        private void EnsureBlobShadowChild(Node3D host, float diameter)
        {
            if (host == null || !IsInstanceValid(host)) return;
            MeshInstance3D existing = host.GetNodeOrNull<MeshInstance3D>("PotatoBlobShadow");
            if (existing != null)
            {
                existing.Visible = true;
                if (!_managedBlobShadows.Contains(existing)) _managedBlobShadows.Add(existing);
                return;
            }

            var quad = new MeshInstance3D
            {
                Name = "PotatoBlobShadow",
                Mesh = _blobShadowMesh,
                MaterialOverride = _blobShadowMat,
                CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                Position = new Vector3(0.0f, 0.055f, 0.0f),
                RotationDegrees = new Vector3(-90.0f, 0.0f, 0.0f),
                Scale = new Vector3(diameter, diameter, 1.0f)
            };
            host.AddChild(quad);
            _managedBlobShadows.Add(quad);
        }

        private void ApplyVignetteOverlay(bool enabled)
        {
            if (enabled && (_vignetteLayer == null || !IsInstanceValid(_vignetteLayer)))
            {
                const int sz = 128;
                var img = Image.CreateEmpty(sz, sz, false, Image.Format.Rgba8);
                float half = (sz - 1) * 0.5f;
                for (int y = 0; y < sz; y++)
                {
                    for (int x = 0; x < sz; x++)
                    {
                        float dx = (x - half) / half;
                        float dy = (y - half) / half;
                        float dist = Mathf.Sqrt(dx * dx + dy * dy);
                        float edge = Mathf.Clamp((dist - 0.58f) / 0.82f, 0.0f, 1.0f);
                        float alpha = edge * edge * 0.42f;
                        img.SetPixel(x, y, new Color(0.02f, 0.04f, 0.09f, alpha));
                    }
                }
                var tex = ImageTexture.CreateFromImage(img);
                _vignetteLayer = new CanvasLayer { Name = "PotatoVignetteLayer", Layer = 1 };
                _vignetteRect = new TextureRect
                {
                    Name = "VignetteOverlay",
                    Texture = tex,
                    ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
                    StretchMode = TextureRect.StretchModeEnum.Scale,
                    MouseFilter = Control.MouseFilterEnum.Ignore
                };
                _vignetteLayer.AddChild(_vignetteRect);
                AddChild(_vignetteLayer);
                _vignetteRect.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
            }

            if (_vignetteLayer != null && IsInstanceValid(_vignetteLayer))
            {
                _vignetteLayer.Visible = enabled;
            }
        }

        private void ResetCachedReferences()
        {
            _chunkedScatterRoot = null;
            _chunkedPropsAndWallsRoot = null;
            _rockChunks.Clear();
            _treeChunks.Clear();
            _interactableGeoms.Clear();
            _mapPropGeoms.Clear();
            _dividerWallGeoms.Clear();
            _mapPropChunks.Clear();
            _dividerWallChunks.Clear();
            _buildingControllers.Clear();
            _terrainShaderMaterials.Clear();
            _directionalLight = null;
            _hasSavedShadowBias = false;
            _worldEnvironment = null;
            _hasSavedWorldEnvFlags = false;
            _hasSavedMsaa3D = false;
        }

        private void CacheSceneTargets()
        {
            _directionalLight = _map720Root.GetNodeOrNull<DirectionalLight3D>("Environment/DirectionalLight3D");
            if (_directionalLight != null)
            {
                _origShadowBias = _directionalLight.ShadowBias;
                _origShadowEnabled = _directionalLight.ShadowEnabled;
                _hasSavedShadowBias = true;
            }

            Viewport vp = IsInsideTree() ? GetViewport() : null;
            if (vp != null && IsInstanceValid(vp))
            {
                _origMsaa3D = vp.Msaa3D;
                _origScaling3DScale = vp.Scaling3DScale;
                _origScaling3DMode = vp.Scaling3DMode;
                _hasSavedMsaa3D = true;
            }
            _worldEnvironment = _map720Root.GetNodeOrNull<WorldEnvironment>("Environment/WorldEnvironment");
            if (_worldEnvironment != null && _worldEnvironment.Environment != null)
            {
                Godot.Environment env = _worldEnvironment.Environment;
                _origGlowEnabled = env.GlowEnabled;
                _origSsaoEnabled = env.SsaoEnabled;
                _origSsilEnabled = env.SsilEnabled;
                _origSdfgiEnabled = env.SdfgiEnabled;
                _origVolumetricFogEnabled = env.VolumetricFogEnabled;
                _origFogEnabled = env.FogEnabled;
                _origFogMode = env.FogMode;
                _origFogDepthBegin = env.FogDepthBegin;
                _origFogDepthEnd = env.FogDepthEnd;
                _origFogLightColor = env.FogLightColor;
                _origFogDensity = env.FogDensity;
                _origAmbientLightEnergy = env.AmbientLightEnergy;
                _hasSavedWorldEnvFlags = true;
            }

            // Terrain shader materials
            Node terrainChunks = _map720Root.GetNodeOrNull("Terrain720/TerrainChunks");
            if (terrainChunks != null)
            {
                var seenMats = new HashSet<ShaderMaterial>();
                foreach (Node child in terrainChunks.GetChildren())
                {
                    if (child is MeshInstance3D mi)
                    {
                        if (mi.MaterialOverride is ShaderMaterial overrideSm && seenMats.Add(overrideSm))
                        {
                            _terrainShaderMaterials.Add(overrideSm);
                        }
                        if (mi.Mesh != null)
                        {
                            int surfCount = mi.Mesh.GetSurfaceCount();
                            for (int s = 0; s < surfCount; s++)
                            {
                                Material activeMat = mi.GetActiveMaterial(s);
                                if (activeMat is ShaderMaterial sm && seenMats.Add(sm))
                                {
                                    _terrainShaderMaterials.Add(sm);
                                }
                            }
                        }
                    }
                }
            }

            // BuildingPrefabControllers under POIs
            Node poisRoot = _map720Root.GetNodeOrNull("POIs");
            if (poisRoot != null)
            {
                CollectBuildingControllersRecursive(poisRoot);
            }

            // MapProps720 batches
            Node mapProps = _map720Root.GetNodeOrNull("MapProps720");
            if (mapProps != null)
            {
                foreach (Node child in mapProps.GetChildren())
                {
                    if (child is GeometryInstance3D geom)
                    {
                        bool isLarge = IsLargePropBatch(child.Name);
                        _mapPropGeoms.Add((geom, isLarge));
                    }
                }
            }

            // Interactables720 geometry (NormalChests, GoldenChests, SupplyClusters, Barricades)
            Node interactables = _map720Root.GetNodeOrNull("Interactables720");
            if (interactables != null)
            {
                CollectGeometryInstancesRecursive(interactables, _interactableGeoms);
            }

            // DividerWallsVisuals MultiMeshes (WallDividerA/B, WallGateClosed/Open, WallCorner, CourtyardWalls)
            Node dividerWallsVisuals = _map720Root.GetNodeOrNull("DividerWallsVisuals");
            if (dividerWallsVisuals != null)
            {
                foreach (Node child in dividerWallsVisuals.GetChildren())
                {
                    if (child is GeometryInstance3D geom)
                    {
                        bool isCourtyard = string.Equals(child.Name, "CourtyardWallsMultiMesh", StringComparison.Ordinal);
                        _dividerWallGeoms.Add((geom, isCourtyard));
                    }
                }
            }
        }

        private void CollectBuildingControllersRecursive(Node node)
        {
            if (node.HasMethod("set_low_spec_mode"))
            {
                _buildingControllers.Add(node);
            }

            foreach (Node child in node.GetChildren())
            {
                CollectBuildingControllersRecursive(child);
            }
        }

        private void BuildChunkedScatterIfNeeded()
        {
            Node existing = _map720Root.GetNodeOrNull("ChunkedScatter720");
            if (existing is Node3D existingRoot)
            {
                _chunkedScatterRoot = existingRoot;
                foreach (Node child in existingRoot.GetChildren())
                {
                    if (child is MultiMeshInstance3D mmi)
                    {
                        if (mmi.Name.ToString().StartsWith("Rocks_", StringComparison.Ordinal))
                        {
                            _rockChunks.Add(mmi);
                        }
                        else
                        {
                            _treeChunks.Add(mmi);
                        }
                    }
                }
                return;
            }

            _chunkedScatterRoot = new Node3D
            {
                Name = "ChunkedScatter720"
            };
            _map720Root.AddChild(_chunkedScatterRoot);

            MultiMeshInstance3D rocksSource = _map720Root.GetNodeOrNull<MultiMeshInstance3D>("StaticScatter/RocksMultiMesh");
            if (rocksSource != null)
            {
                ChunkMultiMeshSource(rocksSource, "Rocks", _chunkedScatterRoot, _rockChunks);
            }

            MultiMeshInstance3D bushesSource = _map720Root.GetNodeOrNull<MultiMeshInstance3D>("StaticScatter/StealthBushesMultiMesh");
            if (bushesSource != null)
            {
                ChunkMultiMeshSource(bushesSource, "Bushes", _chunkedScatterRoot, _rockChunks);
            }

            MultiMeshInstance3D barriersSource = _map720Root.GetNodeOrNull<MultiMeshInstance3D>("StaticScatter/NegZBarriersMultiMesh");
            if (barriersSource != null)
            {
                ChunkMultiMeshSource(barriersSource, "Barriers", _chunkedScatterRoot, _rockChunks);
            }

            Node treeVariants = _map720Root.GetNodeOrNull("StaticScatter/TreeVariants");
            if (treeVariants != null)
            {
                foreach (Node child in treeVariants.GetChildren())
                {
                    if (child is MultiMeshInstance3D treeSource)
                    {
                        ChunkMultiMeshSource(treeSource, child.Name.ToString(), _chunkedScatterRoot, _treeChunks);
                    }
                }
            }
        }

        private void BuildChunkedPropsAndWallsIfNeeded()
        {
            Node existing = _map720Root.GetNodeOrNull("ChunkedPropsAndWalls720");
            if (existing is Node3D existingRoot)
            {
                _chunkedPropsAndWallsRoot = existingRoot;
                foreach (Node child in existingRoot.GetChildren())
                {
                    if (child is MultiMeshInstance3D mmi)
                    {
                        string nameStr = mmi.Name.ToString();
                        int chunkMarker = nameStr.IndexOf("_Chunk_", StringComparison.Ordinal);
                        string baseName = chunkMarker > 0 ? nameStr.Substring(0, chunkMarker) : nameStr;
                        if (baseName.StartsWith("Prop_", StringComparison.Ordinal))
                        {
                            string origName = baseName.Substring("Prop_".Length);
                            _mapPropChunks.Add((mmi, IsLargePropBatch(origName)));
                        }
                        else if (baseName.StartsWith("DivWall_", StringComparison.Ordinal))
                        {
                            string origName = baseName.Substring("DivWall_".Length);
                            bool isCourtyard = string.Equals(origName, "CourtyardWallsMultiMesh", StringComparison.Ordinal);
                            _dividerWallChunks.Add((mmi, isCourtyard));
                        }
                    }
                }
                return;
            }

            _chunkedPropsAndWallsRoot = new Node3D
            {
                Name = "ChunkedPropsAndWalls720"
            };
            _map720Root.AddChild(_chunkedPropsAndWallsRoot);

            var tempChunks = new List<MultiMeshInstance3D>();

            Node mapProps = _map720Root.GetNodeOrNull("MapProps720");
            if (mapProps != null)
            {
                foreach (Node child in mapProps.GetChildren())
                {
                    if (child is MultiMeshInstance3D propSource)
                    {
                        tempChunks.Clear();
                        string propName = child.Name.ToString();
                        bool isLarge = IsLargePropBatch(propName);
                        ChunkMultiMeshSource(propSource, $"Prop_{propName}", _chunkedPropsAndWallsRoot, tempChunks);
                        for (int i = 0; i < tempChunks.Count; i++)
                        {
                            _mapPropChunks.Add((tempChunks[i], isLarge));
                        }
                    }
                }
            }

            Node dividerWallsVisuals = _map720Root.GetNodeOrNull("DividerWallsVisuals");
            if (dividerWallsVisuals != null)
            {
                foreach (Node child in dividerWallsVisuals.GetChildren())
                {
                    if (child is MultiMeshInstance3D wallSource)
                    {
                        tempChunks.Clear();
                        string wallName = child.Name.ToString();
                        bool isCourtyard = string.Equals(wallName, "CourtyardWallsMultiMesh", StringComparison.Ordinal);
                        ChunkMultiMeshSource(wallSource, $"DivWall_{wallName}", _chunkedPropsAndWallsRoot, tempChunks);
                        for (int i = 0; i < tempChunks.Count; i++)
                        {
                            _dividerWallChunks.Add((tempChunks[i], isCourtyard));
                        }
                    }
                }
            }
        }

        private void ChunkMultiMeshSource(
            MultiMeshInstance3D source,
            string prefix,
            Node3D targetParent,
            List<MultiMeshInstance3D> targetList)
        {
            MultiMesh srcMm = source.Multimesh;
            if (srcMm == null || srcMm.Mesh == null)
            {
                return;
            }

            int totalInstances = srcMm.VisibleInstanceCount >= 0
                ? Mathf.Min(srcMm.VisibleInstanceCount, srcMm.InstanceCount)
                : srcMm.InstanceCount;

            if (totalInstances <= 0)
            {
                source.Visible = false;
                return;
            }

            bool useColors = srcMm.UseColors;
            bool useCustomData = srcMm.UseCustomData;
            bool is3D = srcMm.TransformFormat == MultiMesh.TransformFormatEnum.Transform3D;
            int stride = (is3D ? 12 : 8) + (useColors ? 4 : 0) + (useCustomData ? 4 : 0);
            float[] srcBuf = is3D ? srcMm.Buffer : null;
            bool hasBuffer = is3D && srcBuf != null && srcBuf.Length >= totalInstances * stride;
            Aabb meshAabb = srcMm.Mesh.GetAabb();

            var buckets = new List<int>[GridCount * GridCount];
            for (int i = 0; i < totalInstances; i++)
            {
                Vector3 origin;
                if (hasBuffer)
                {
                    int b = i * stride;
                    origin = new Vector3(srcBuf[b + 3], srcBuf[b + 7], srcBuf[b + 11]);
                }
                else
                {
                    origin = srcMm.GetInstanceTransform(i).Origin;
                }

                int gx = Mathf.Clamp((int)Mathf.Floor((origin.X + MapHalfExtent) / CellSize), 0, GridCount - 1);
                int gz = Mathf.Clamp((int)Mathf.Floor((origin.Z + MapHalfExtent) / CellSize), 0, GridCount - 1);
                int cellIdx = gz * GridCount + gx;
                buckets[cellIdx] ??= new List<int>();
                buckets[cellIdx].Add(i);
            }

            for (int gz = 0; gz < GridCount; gz++)
            {
                for (int gx = 0; gx < GridCount; gx++)
                {
                    List<int> indices = buckets[gz * GridCount + gx];
                    if (indices == null || indices.Count == 0)
                    {
                        continue;
                    }

                    Vector3 chunkCenter = new Vector3(
                        -MapHalfExtent + (gx + 0.5f) * CellSize,
                        0.0f,
                        -MapHalfExtent + (gz + 0.5f) * CellSize
                    );

                    var chunkMm = new MultiMesh
                    {
                        TransformFormat = srcMm.TransformFormat,
                        UseColors = useColors,
                        UseCustomData = useCustomData,
                        Mesh = srcMm.Mesh,
                        InstanceCount = indices.Count
                    };

                    float[] chunkBuf = hasBuffer ? new float[indices.Count * stride] : null;
                    Aabb localBounds = default;
                    bool hasBounds = false;

                    for (int k = 0; k < indices.Count; k++)
                    {
                        int srcIdx = indices[k];
                        Transform3D worldXf;
                        if (hasBuffer)
                        {
                            int sb = srcIdx * stride;
                            int db = k * stride;
                            Array.Copy(srcBuf, sb, chunkBuf, db, stride);
                            chunkBuf[db + 3] -= chunkCenter.X;
                            chunkBuf[db + 7] -= chunkCenter.Y;
                            chunkBuf[db + 11] -= chunkCenter.Z;

                            Basis basis = new Basis(
                                new Vector3(srcBuf[sb + 0], srcBuf[sb + 4], srcBuf[sb + 8]),
                                new Vector3(srcBuf[sb + 1], srcBuf[sb + 5], srcBuf[sb + 9]),
                                new Vector3(srcBuf[sb + 2], srcBuf[sb + 6], srcBuf[sb + 10])
                            );
                            Vector3 origin = new Vector3(chunkBuf[db + 3], chunkBuf[db + 7], chunkBuf[db + 11]);
                            worldXf = new Transform3D(basis, origin);
                        }
                        else
                        {
                            Transform3D xf = srcMm.GetInstanceTransform(srcIdx);
                            Transform3D localXf = new Transform3D(xf.Basis, xf.Origin - chunkCenter);
                            chunkMm.SetInstanceTransform(k, localXf);
                            if (useColors)
                            {
                                chunkMm.SetInstanceColor(k, srcMm.GetInstanceColor(srcIdx));
                            }
                            if (useCustomData)
                            {
                                chunkMm.SetInstanceCustomData(k, srcMm.GetInstanceCustomData(srcIdx));
                            }
                            worldXf = localXf;
                        }

                        Aabb instAabb = TransformAabb(worldXf, meshAabb);
                        if (!hasBounds)
                        {
                            localBounds = instAabb;
                            hasBounds = true;
                        }
                        else
                        {
                            localBounds = localBounds.Merge(instAabb);
                        }
                    }

                    if (hasBuffer)
                    {
                        chunkMm.Buffer = chunkBuf;
                    }

                    var chunkNode = new MultiMeshInstance3D
                    {
                        Name = $"{prefix}_Chunk_{gx}_{gz}",
                        Position = chunkCenter,
                        Multimesh = chunkMm,
                        MaterialOverride = source.MaterialOverride,
                        MaterialOverlay = source.MaterialOverlay,
                        Layers = source.Layers,
                        GIMode = source.GIMode,
                        IgnoreOcclusionCulling = source.IgnoreOcclusionCulling,
                        CustomAabb = hasBounds ? localBounds : new Aabb(new Vector3(-CellSize * 0.5f, -5f, -CellSize * 0.5f), new Vector3(CellSize, 30f, CellSize))
                    };

                    targetParent.AddChild(chunkNode);
                    targetList.Add(chunkNode);
                }
            }

            source.Visible = false;
        }

        private void ApplyStaticShadowCulling()
        {
            // Terrain chunks never need to cast shadows
            Node terrainChunks = _map720Root.GetNodeOrNull("Terrain720/TerrainChunks");
            SetShadowCastingRecursive(terrainChunks, GeometryInstance3D.ShadowCastingSetting.Off);

            // POIs Floor & Foundation meshes
            Node poisRoot = _map720Root.GetNodeOrNull("POIs");
            if (poisRoot != null)
            {
                foreach (Node region in poisRoot.GetChildren())
                {
                    foreach (Node building in region.GetChildren())
                    {
                        if (building.GetNodeOrNull("Floor") is GeometryInstance3D floorGeom)
                        {
                            floorGeom.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
                        }
                        if (building.GetNodeOrNull("Foundation") is GeometryInstance3D foundationGeom)
                        {
                            foundationGeom.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
                        }
                    }
                }
            }

            // StaticScatter foliage/barriers
            if (_map720Root.GetNodeOrNull("StaticScatter/StealthBushesMultiMesh") is GeometryInstance3D bushes)
            {
                bushes.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            }
            if (_map720Root.GetNodeOrNull("StaticScatter/NegZBarriersMultiMesh") is GeometryInstance3D negZ)
            {
                negZ.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            }

            // DividerWallsVisuals/CourtyardWallsMultiMesh
            if (_map720Root.GetNodeOrNull("DividerWallsVisuals/CourtyardWallsMultiMesh") is GeometryInstance3D courtyardWalls)
            {
                courtyardWalls.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
            }

            // MapProps720 hidden source MultiMeshes stay CastShadow = Off (PERF-04)
            SetShadowCastingRecursive(_map720Root.GetNodeOrNull("MapProps720"), GeometryInstance3D.ShadowCastingSetting.Off);

            // Interactables720: disable shadows on NormalChests, SupplyClusters, Barricades; keep GoldenChests On
            SetShadowCastingRecursive(_map720Root.GetNodeOrNull("Interactables720/NormalChests"), GeometryInstance3D.ShadowCastingSetting.Off);
            SetShadowCastingRecursive(_map720Root.GetNodeOrNull("Interactables720/SupplyClusters"), GeometryInstance3D.ShadowCastingSetting.Off);
            SetShadowCastingRecursive(_map720Root.GetNodeOrNull("Interactables720/Barricades"), GeometryInstance3D.ShadowCastingSetting.Off);
            SetShadowCastingRecursive(_map720Root.GetNodeOrNull("Interactables720/GoldenChests"), GeometryInstance3D.ShadowCastingSetting.On);
        }

        private void HidePoiLabels()
        {
            if (_map720Root.GetNodeOrNull("POILabels") is Node3D poiLabels)
            {
                poiLabels.Visible = false;
            }
        }

        private static bool IsLargePropBatch(string name)
        {
            for (int i = 0; i < LargePropBatchNames.Length; i++)
            {
                if (string.Equals(name, LargePropBatchNames[i], StringComparison.Ordinal))
                {
                    return true;
                }
            }
            return false;
        }

        private static void CollectGeometryInstancesRecursive(Node node, List<GeometryInstance3D> results)
        {
            if (node is GeometryInstance3D geom)
            {
                results.Add(geom);
            }

            foreach (Node child in node.GetChildren())
            {
                CollectGeometryInstancesRecursive(child, results);
            }
        }

        private static void SetShadowCastingRecursive(Node root, GeometryInstance3D.ShadowCastingSetting setting)
        {
            if (root == null) return;
            if (root is GeometryInstance3D geom)
            {
                geom.CastShadow = setting;
            }

            foreach (Node child in root.GetChildren())
            {
                SetShadowCastingRecursive(child, setting);
            }
        }

        private static Aabb TransformAabb(Transform3D xf, Aabb aabb)
        {
            Vector3 p = aabb.Position;
            Vector3 s = aabb.Size;
            Vector3 min = new Vector3(float.PositiveInfinity, float.PositiveInfinity, float.PositiveInfinity);
            Vector3 max = new Vector3(float.NegativeInfinity, float.NegativeInfinity, float.NegativeInfinity);

            for (int iz = 0; iz <= 1; iz++)
            {
                for (int iy = 0; iy <= 1; iy++)
                {
                    for (int ix = 0; ix <= 1; ix++)
                    {
                        Vector3 corner = new Vector3(p.X + ix * s.X, p.Y + iy * s.Y, p.Z + iz * s.Z);
                        Vector3 wc = xf * corner;
                        min = new Vector3(Mathf.Min(min.X, wc.X), Mathf.Min(min.Y, wc.Y), Mathf.Min(min.Z, wc.Z));
                        max = new Vector3(Mathf.Max(max.X, wc.X), Mathf.Max(max.Y, wc.Y), Mathf.Max(max.Z, wc.Z));
                    }
                }
            }

            return new Aabb(min, max - min);
        }
    }
}
