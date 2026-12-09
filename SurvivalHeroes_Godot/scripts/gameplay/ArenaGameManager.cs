// ----------------------------------------------------------------------------
// ArenaGameManager.cs
// Quản lý toàn bộ Thế giới & Đấu trường Survival Heroes 2.5D (170x170m):
//   - Tái hiện đầy đủ 22 Địa Danh Tiếng Việt từ bản đồ gốc (Quảng Trường Trung Tâm,
//     Tàng Kim Trấn, Giáo Đường Huyết Sắc, Thần Điện Hắc Ám, Nhà Giam, Địa Lao...)
//   - Giao diện Bản Đồ Từ Trên Nhìn Xuống [Phím M] giống hệt ảnh chụp:
//       + Click chuột lên bản đồ: "ViiShiin | Đánh dấu tọa độ"
//       + Đường bay Khinh Khí Cầu + Nút tròn xanh "🪂 NHẢY" dù chọn điểm rơi
//       + Bảng phải: "Xem vị trí Rồng" + "Xem vị trí Cửa hàng thần bí (Lều 1, 2, 3)"
//   - 3 Cửa Hàng Thần Bí 3D (MysteryShopTent3D : ISwitchable)
//   - Thùng Thuốc Nổ (IDamageable + IExplodable), Trụ Hồi Máu (ISwitchable)
//   - Object Pool cho Đạn, Vòng nổ AOE & Số sát thương nảy 3D (Floating Text)
// ----------------------------------------------------------------------------

namespace SurvivalHeroes.Gameplay
{
    using System;
    using System.Collections.Generic;
    using Godot;
    using Photon.Pun;
    using Photon.Pun.GodotBridge;
    using Photon.Realtime;
    using SurvivalHeroes.Core.Events;
    using SurvivalHeroes.Core.ObjectPool;
    using SurvivalHeroes.Core.Physics;
    using SurvivalHeroes.Gameplay.Entities;
    using SurvivalHeroes.Gameplay.Items;
    using SurvivalHeroes.Gameplay.World;

    public partial class ArenaGameManager : Node3D
    {
        public static ArenaGameManager Instance { get; private set; }

        public const byte EventRequestWeaponLoot = 10; // Client -> MasterClient (Yêu cầu nhặt hộp)
        public const byte EventGrantWeaponLoot = 11;   // MasterClient -> All (Xác nhận trao vũ khí, chống nhân bản!)

        public readonly List<HeroCharacter> AllHeroes = new();
        public readonly List<WeaponLootPickup3D> WeaponCrates = new();
        public readonly List<StealthBushZone3D> Bushes = new();
        public readonly List<ExplosiveBarrel3D> ExplosiveBarrels = new();
        public readonly List<HealingShrineSwitch3D> HealingShrines = new();
        public readonly List<MysteryShopTent3D> MysteryShops = new();
        public readonly List<JungleMonster3D> JungleMonsters = new();
        public readonly List<ScoutWard3D> ScoutWards = new();
        public FogOfWarSystem FogOfWar { get; } = new();

        public HeroCharacter LocalHero { get; private set; }
        public float MapHalfExtent { get; private set; } = 82.5f;
        public bool IsMap720Active { get; private set; }

        private readonly List<PooledProjectile3D> _projectilePool = new();
        private readonly List<PooledAoeRing3D> _aoeRingPool = new();
        private GodotNodePool<PooledFloatingText3D> _floatingTextPool;

        private GodotCullArea _cullArea;
        private SafeZoneController _safeZoneTimer;
        private Camera3D _isoCamera;
        private MeshInstance3D _safeZoneRingMesh;
        private MeshInstance3D _aimReticleMesh;

        // UI & Tactical Map Overlay Elements
        private Label _photonStatusLabel;
        private Label _zoneTimerLabel;
        private Label _cullAreaInfoLabel;
        private Label _currentPoiLabel;
        private Label _heroStatsLabel;
        private Label _skillBarLabel;
        private Label _killFeedLabel;
        private Label _dragonStatusLabel;
        private Label _roomRosterLabel;
        private LineEdit _appIdInput;
        private LineEdit _roomCodeInput;
        private LineEdit _nickNameInput;
        private Button _teamSelectBtn;
        private int _selectedTeamId = 1;
        private readonly Dictionary<int, HeroCharacter> _remoteHumanHeroes = new();

        private Control _fullMapModalRoot;
        private TacticalMapCanvas _bigMapCanvas;
        private TacticalMapCanvas _miniMapCanvas;
        private Button _jumpParachuteBtn;
        private bool _mKeyWasPressed;
        private float _airshipFlightTimer;
        private float _dragonSpawnCountdown = 90f;
        private bool _dragonSpawned;
        private readonly Queue<string> _killFeedMessages = new();

        public override void _EnterTree()
        {
            Instance = this;
            // Quét và cache tĩnh toàn bộ [PunRPC] ngay lúc khởi động game (0 byte GC Spike khi đang giao tranh!)
            GodotPhotonView.PrewarmRpcCacheForTypes(typeof(HeroCharacter));
        }

        public override void _Ready()
        {
            IsMap720Active = DetectMap720();
            MapHalfExtent = IsMap720Active ? 358.0f : 82.5f;

            if (GodotPhotonService.Instance != null)
            {
                GodotPhotonService.Instance.OnCustomNetworkEvent += OnCustomPhotonEventReceived;
                GodotPhotonService.Instance.OnJoinedRoomSuccess += OnPhotonRoomJoined;
                GodotPhotonService.Instance.OnRemotePlayerJoined += SpawnOrUpdateRemoteHumanHero;
                GodotPhotonService.Instance.OnRemotePlayerLeft += RemoveRemoteHumanHero;
            }
            ArenaEventBus.OnFloatingTextRequested += SpawnFloatingTextFromPool;
            ArenaEventBus.OnArenaAnnouncement += AddKillFeed;

            BuildEnvironmentAndLighting();
            BuildArenaFloorAndCullGrid();
            BuildSurvivalHeroes22TownsAndRoads();
            BuildObstaclesAndBushes();
            BuildWeaponLootCrates();
            BuildObjectPools();
            BuildSafeZoneVisualAndCamera();
            SpawnHeroes();
            BuildMobaHudAndTacticalMap();

            AddKillFeed("⚡ SURVIVAL HEROES 2.5D (22 Địa Danh + Hệ thống Mã Phòng & Mời Bạn Bè) sẵn sàng!");
            AddKillFeed("🤝 Bấm [📋 COPY MỜI] để gửi mã phòng cho bạn bè, hoặc [📥 DÁN & VÀO] để chơi chung!");
        }

        public override void _ExitTree()
        {
            if (GodotPhotonService.Instance != null)
            {
                GodotPhotonService.Instance.OnCustomNetworkEvent -= OnCustomPhotonEventReceived;
                GodotPhotonService.Instance.OnJoinedRoomSuccess -= OnPhotonRoomJoined;
                GodotPhotonService.Instance.OnRemotePlayerJoined -= SpawnOrUpdateRemoteHumanHero;
                GodotPhotonService.Instance.OnRemotePlayerLeft -= RemoveRemoteHumanHero;
            }
            ArenaEventBus.OnFloatingTextRequested -= SpawnFloatingTextFromPool;
            ArenaEventBus.OnArenaAnnouncement -= AddKillFeed;
        }

        private bool DetectMap720()
        {
            if (GetNodeOrNull("Map720") != null) return true;
            SceneTree tree = GetTree();
            if (tree != null)
            {
                if (tree.GetFirstNodeInGroup("stealth_bush_zone") != null) return true;
                if (tree.CurrentScene?.Name == "Map720") return true;
            }
            if (GetParent()?.Name == "Map720") return true;
            return false;
        }

        private void BuildEnvironmentAndLighting()
        {
            if (IsMap720Active && (GetNodeOrNull("Environment") != null || GetTree()?.CurrentScene?.GetNodeOrNull("Environment") != null))
            {
                return;
            }
            DirectionalLight3D sun = new()
            {
                RotationDegrees = new Vector3(-54f, -35f, 0f),
                LightEnergy = 1.25f,
                ShadowEnabled = false // Tắt đổ bóng toàn bản đồ 170x170m để giữ tốc độ khung hình 120+ FPS mượt mà!
            };
            AddChild(sun);

            WorldEnvironment worldEnv = new();
            Godot.Environment env = new()
            {
                BackgroundMode = Godot.Environment.BGMode.Color,
                BackgroundColor = new Color(0.07f, 0.10f, 0.16f),
                AmbientLightSource = Godot.Environment.AmbientSource.Color,
                AmbientLightColor = new Color(0.42f, 0.48f, 0.60f),
                AmbientLightEnergy = 0.95f,
                GlowEnabled = false
            };
            worldEnv.Environment = env;
            AddChild(worldEnv);
        }

        private void BuildArenaFloorAndCullGrid()
        {
            // 1. Truyền cấu hình kích thước lưới từ Tầng 5 (Gameplay) xuống Tầng 3 (GodotCullArea)
            _cullArea = new GodotCullArea { Name = "GodotCullArea" };
            if (IsMap720Active)
                _cullArea.ConfigureGrid(new Vector2(720f, 720f), 6, 6);
            else
                _cullArea.ConfigureGrid(new Vector2(180f, 180f), 3, 3);
            AddChild(_cullArea);

            _safeZoneTimer = new SafeZoneController { Name = "SafeZoneController" };
            if (IsMap720Active)
            {
                _safeZoneTimer.ConfigureWorldScale(358.0f);
            }
            AddChild(_safeZoneTimer);

            if (!IsMap720Active)
            {
                // 2. Bảo đảm node @tool MapGenerator3D (GDScript) đã sinh bản đồ 3D từ buildings.json + 4 ảnh mask
                Node mapGen = GetNodeOrNull("MapGenerator3D");
                if (mapGen != null && mapGen.GetChildCount() == 0 && mapGen.HasMethod("rebuild_map"))
                {
                    mapGen.Call("rebuild_map");
                }
            }
        }

        /// <summary>
        /// Đọc trực tiếp file res://assets/maps/legacy_180/buildings.json (hoặc res://assets/maps/map720/poi_manifest.json ở Map720)
        /// để đăng ký toàn bộ tòa nhà vào hệ thống Sương mù chiến tranh (FogOfWarSystem)
        /// và khởi tạo 3 Lều Cửa Hàng Thần Bí (#1 Nghĩa Địa, #2 Tàng Kim Trấn, #3 Nhà Giam).
        /// </summary>
        private void BuildSurvivalHeroes22TownsAndRoads()
        {
            if (IsMap720Active)
            {
                const string manifestResPath = "res://assets/maps/map720/poi_manifest.json";
                if (Godot.FileAccess.FileExists(manifestResPath))
                {
                    string rawJson = Godot.FileAccess.GetFileAsString(manifestResPath);
                    using var doc = System.Text.Json.JsonDocument.Parse(rawJson);
                    if (doc.RootElement.TryGetProperty("buildings", out var buildingsArr))
                    {
                        int registered = 0;
                        foreach (var b in buildingsArr.EnumerateArray())
                        {
                            float bx = b.GetProperty("x").GetSingle();
                            float bz = b.GetProperty("z").GetSingle();
                            float bw = b.GetProperty("width_m").GetSingle();
                            float bd = b.GetProperty("depth_m").GetSingle();
                            float bh = b.GetProperty("height_m").GetSingle();
                            FogOfWar.RegisterWallBlocker(new Vector3(bx, 0f, bz), new Vector3(bw, bh, bd));
                            registered++;
                        }
                        GD.Print($"[ArenaGameManager] Map720: Đã nạp {registered} tòa nhà từ poi_manifest.json vào FogOfWarSystem!");
                    }

                    if (doc.RootElement.TryGetProperty("pois_22", out var poisArr))
                    {
                        foreach (var p in poisArr.EnumerateArray())
                        {
                            int shopIdx = p.TryGetProperty("mystery_shop", out var shopProp) ? shopProp.GetInt32() : 0;
                            if (shopIdx > 0)
                            {
                                string poiName = p.TryGetProperty("name", out var nameProp) ? nameProp.GetString() : $"POI #{shopIdx}";
                                float px = p.GetProperty("x").GetSingle();
                                float pz = p.GetProperty("z").GetSingle();
                                MysteryShopTent3D shop = new();
                                AddChild(shop);
                                shop.Initialize(shopIdx, poiName, new Vector3(px + 2.8f, 0f, pz));
                                MysteryShops.Add(shop);
                            }
                        }
                    }
                }
                return;
            }

            const string jsonResPath = "res://assets/maps/legacy_180/buildings.json";
            if (Godot.FileAccess.FileExists(jsonResPath))
            {
                string rawJson = Godot.FileAccess.GetFileAsString(jsonResPath);
                using var doc = System.Text.Json.JsonDocument.Parse(rawJson);
                if (doc.RootElement.TryGetProperty("buildings", out var buildingsArr))
                {
                    int registered = 0;
                    foreach (var b in buildingsArr.EnumerateArray())
                    {
                        float bx = b.GetProperty("x").GetSingle();
                        float bz = b.GetProperty("z").GetSingle();
                        float bw = b.GetProperty("w").GetSingle();
                        float bd = b.GetProperty("d").GetSingle();
                        float bh = b.GetProperty("h").GetSingle();
                        FogOfWar.RegisterWallBlocker(new Vector3(bx, 0f, bz), new Vector3(bw, bh, bd));
                        registered++;
                    }
                    GD.Print($"[ArenaGameManager] Đã nạp {registered} tòa nhà từ buildings.json vào FogOfWarSystem!");
                }
            }

            foreach (MapPoiDefinition poi in SurvivalHeroesWorldBuilder.AllPois)
            {
                if (poi.MysteryShopIndex > 0)
                {
                    MysteryShopTent3D shop = new();
                    AddChild(shop);
                    shop.Initialize(poi.MysteryShopIndex, poi.Name, poi.Center3D + new Vector3(2.8f, 0f, 0f));
                    MysteryShops.Add(shop);
                }
            }
        }

        private void BuildObstaclesAndBushes()
        {
            if (IsMap720Active)
            {
                int bushCount = RegisterSceneStealthBushes(GetTree()?.CurrentScene ?? GetParent() ?? (Node)this);
                GD.Print($"[ArenaGameManager] Map720: Đã đăng ký {bushCount} bụi cỏ ẩn thân từ scene!");
            }
            else
            {
                // Bụi cỏ tàng hình MOBA phân bố tại các địa danh chiến lược
                Vector3[] bushCoords =
                {
                    new(-8f, 0f, -2f),   new(6f, 0f, -2f),     // Quảng Trường Trung Tâm
                    new(-44f, 0f, 24f),  new(-52f, 0f, 32f),   // Tàng Kim Trấn
                    new(-38f, 0f, -42f), new(14f, 0f, -44f),   // Nhà Giam & Di Tích Thất Lạc
                    new(-2f, 0f, 34f),   new(16f, 0f, 54f),    // Địa Lao & Nghĩa Địa
                    new(42f, 0f, 64f),   new(-58f, 0f, -12f),  // Thần Điện Hắc Ám & Giáo Đường Huyết Sắc
                    new(-24f, 0f, -10f), new(14f, 0f, 8f)      // Khu Xưởng & Khu Nhà Ở
                };

                foreach (Vector3 bp in bushCoords)
                {
                    StealthBushZone3D bush = new();
                    AddChild(bush);
                    bush.Initialize(bp, 3.2f);
                    Bushes.Add(bush);
                }
            }

            // Thùng Thuốc Nổ 2.5D (IDamageable + IExplodable) tại các ngã tư giao tranh
            Vector3[] barrelCoords =
            {
                new(-9f, 0f, -8f),   new(5f, 0f, -8f),     // Quảng Trường Trung Tâm
                new(-45f, 0f, 28f),  new(-51f, 0f, 25f),   // Tàng Kim Trấn
                new(-14f, 0f, 16f),  new(14f, 0f, 2f),     // Khu Chợ & Khu Nhà Ở
                new(-40f, 0f, -48f), new(10f, 0f, 56f)     // Nhà Giam & Nghĩa Địa
            };
            foreach (Vector3 brPos in barrelCoords)
            {
                ExplosiveBarrel3D barrel = new();
                AddChild(barrel);
                barrel.Initialize(brPos);
                ExplosiveBarrels.Add(barrel);
            }

            // Trụ Hồi Phục Cổ Đại (ISwitchable) tại Vườn Hoa, Quảng Trường, Địa Lao, Phế Thôn
            Vector3[] shrineCoords =
            {
                new(0f, 0f, -11f),
                new(-18f, 0f, -36f),
                new(-6f, 0f, 35f),
                new(22f, 0f, 32f)
            };
            foreach (Vector3 shPos in shrineCoords)
            {
                HealingShrineSwitch3D shrine = new();
                AddChild(shrine);
                shrine.Initialize(shPos);
                HealingShrines.Add(shrine);
            }

            // Quái Rừng & Boss Rồng Cổ Đại (JungleMonster3D : IDamageable)
            (string title, Vector3 pos, bool isDragon)[] monsterSpawns =
            {
                ("Hắc Long Cổ Đại [Di Tích Thất Lạc]", new Vector3(24f, 0f, -52f), true),
                ("Sói Tinh Rừng Rậm [Vườn Hoa]",      new Vector3(-22f, 0f, -34f), false),
                ("Golem Đá Cổ [Tàng Kim Trấn]",       new Vector3(-42f, 0f, 22f),  false),
                ("Ác Quỷ Hầm Ngục [Địa Lao]",         new Vector3(-2f,  0f, 42f),  false),
                ("Oan Hồn Cổ Mộ [Nghĩa Địa]",         new Vector3(16f,  0f, 62f),  false),
                ("Chiến Binh Xương [Mê Cung Hài Cốt]",new Vector3(-12f, 0f, 68f),  false),
                ("Thủ Vệ Hắc Ám [Thần Điện Hắc Ám]",  new Vector3(42f,  0f, 62f),  false)
            };
            foreach (var ms in monsterSpawns)
            {
                JungleMonster3D monster = new();
                AddChild(monster);
                monster.Initialize(ms.title, ms.pos, ms.isDragon);
                JungleMonsters.Add(monster);
            }
        }

        private void BuildWeaponLootCrates()
        {
            // Rải Hộp Vũ Khí & Hòm Hoàng Kim khắp 22 Địa Danh trên bản đồ
            int lootId = 1;
            WeaponType[] cycle = { WeaponType.Greatsword, WeaponType.RangerBow, WeaponType.FireStaff };

            // 3 vũ khí sát bên Quảng Trường Trung Tâm để người chơi test ngay lập tức
            (Vector3 pos, WeaponType w)[] starterCrates =
            {
                (new Vector3(-5.5f, 0f, -3.5f), WeaponType.Greatsword),
                (new Vector3(3.5f, 0f, -3.5f),  WeaponType.RangerBow),
                (new Vector3(-1.0f, 0f, 3.5f),  WeaponType.FireStaff)
            };
            foreach (var sc in starterCrates)
            {
                WeaponLootPickup3D pickup = new();
                AddChild(pickup);
                pickup.Initialize(lootId++, sc.w, sc.pos);
                WeaponCrates.Add(pickup);
            }

            // Mỗi Địa Danh trong 22 POI đều có Hộp Vũ khí cho người nhảy dù xuống nhặt!
            for (int i = 0; i < SurvivalHeroesWorldBuilder.AllPois.Count; i++)
            {
                MapPoiDefinition poi = SurvivalHeroesWorldBuilder.AllPois[i];
                WeaponType wt = cycle[i % cycle.Length];
                WeaponLootPickup3D pickup = new();
                AddChild(pickup);
                pickup.Initialize(lootId++, wt, poi.Center3D + new Vector3(-2.2f, 0f, 1.8f));
                WeaponCrates.Add(pickup);
            }
        }

        private void BuildObjectPools()
        {
            Node3D poolContainer = new() { Name = "CombatObjectPool" };
            AddChild(poolContainer);

            for (int i = 0; i < 50; i++)
            {
                PooledProjectile3D proj = new();
                poolContainer.AddChild(proj);
                _projectilePool.Add(proj);
            }

            for (int i = 0; i < 28; i++)
            {
                PooledAoeRing3D ring = new();
                poolContainer.AddChild(ring);
                _aoeRingPool.Add(ring);
            }

            _floatingTextPool = new GodotNodePool<PooledFloatingText3D>(
                createFunc: () =>
                {
                    var ft = new PooledFloatingText3D();
                    poolContainer.AddChild(ft);
                    return ft;
                },
                onGet: ft => ft.Visible = true,
                onRelease: ft => ft.Visible = false,
                prewarmCount: 35
            );
        }

        private void SpawnFloatingTextFromPool(Vector3 worldPos, string text, Color color)
        {
            if (_floatingTextPool == null) return;
            PooledFloatingText3D popup = _floatingTextPool.Get();
            popup.SpawnPopup(worldPos, text, color, item => _floatingTextPool.Release(item));
        }

        private void BuildSafeZoneVisualAndCamera()
        {
            _safeZoneRingMesh = new MeshInstance3D();
            CylinderMesh zoneCyl = new() { TopRadius = 1.0f, BottomRadius = 1.0f, Height = 0.06f, RadialSegments = 64 };
            StandardMaterial3D zoneMat = new()
            {
                AlbedoColor = new Color(0.15f, 0.85f, 1.0f, 0.14f),
                Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded
            };
            _safeZoneRingMesh.Mesh = zoneCyl;
            _safeZoneRingMesh.MaterialOverride = zoneMat;
            _safeZoneRingMesh.Position = new Vector3(0f, 0.03f, 0f);
            AddChild(_safeZoneRingMesh);

            _aimReticleMesh = new MeshInstance3D();
            CylinderMesh aimCyl = new() { TopRadius = 0.55f, BottomRadius = 0.55f, Height = 0.08f, RadialSegments = 20 };
            StandardMaterial3D aimMat = new()
            {
                AlbedoColor = new Color(1.0f, 0.9f, 0.2f, 0.7f),
                Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
                ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded
            };
            _aimReticleMesh.Mesh = aimCyl;
            _aimReticleMesh.MaterialOverride = aimMat;
            AddChild(_aimReticleMesh);

            _isoCamera = new Camera3D
            {
                Position = new Vector3(-4f, 22f, 9f),
                RotationDegrees = new Vector3(-55f, 0f, 0f),
                Fov = 50f,
                Current = true
            };
            AddChild(_isoCamera);
        }

        private void SpawnHeroes()
        {
            // Khởi tạo Tướng người chơi chính tại Quảng Trường Trung Tâm (hoặc nhảy dù tới bất kỳ đâu!)
            LocalHero = new HeroCharacter { Name = "Hero_Player" };
            AddChild(LocalHero);
            LocalHero.SetupHero(
                viewId: 1001,
                heroName: "ViiShiin (BẠN)",
                isLocalHuman: true,
                isAiBot: false,
                teamId: 1,
                spawnPos: new Vector3(-4f, 0f, -6f),
                bodyColor: new Color(0.18f, 0.65f, 1.0f)
            );
            AllHeroes.Add(LocalHero);

            // Khởi tạo 7 AI Survivors phân bố tại các địa danh nổi tiếng trên bản đồ
            (string name, Vector3 pos, Color col, int team)[] botConfigs =
            {
                ("Bot_Arthur [Tàng Kim Trấn]",     new Vector3(-48f, 0f, 28f),  new Color(0.95f, 0.3f, 0.25f), 2),
                ("Bot_Sylvanas [Quảng Trường]",    new Vector3(8f, 0f, -8f),    new Color(0.95f, 0.55f, 0.2f), 3),
                ("Bot_Ignis [Khu Xưởng]",          new Vector3(-28f, 0f, -12f), new Color(0.85f, 0.25f, 0.85f), 4),
                ("Bot_Valkyrie [Khu Chợ]",         new Vector3(-14f, 0f, 18f),  new Color(0.95f, 0.8f, 0.2f),  5),
                ("Bot_Kael [Nhà Giam]",            new Vector3(-42f, 0f, -46f), new Color(1.0f, 0.35f, 0.55f), 6),
                ("Bot_zephyr [Địa Lao]",           new Vector3(-6f, 0f, 38f),   new Color(0.35f, 0.95f, 0.75f), 7),
                ("Bot_Malakor [Thần Điện Hắc Ám]", new Vector3(46f, 0f, 68f),   new Color(0.9f, 0.2f, 0.45f),  8)
            };

            for (int i = 0; i < botConfigs.Length; i++)
            {
                HeroCharacter bot = new() { Name = $"Bot_{i + 1}" };
                AddChild(bot);
                bot.SetupHero(
                    viewId: 9001 + i, // Dải 9001..9007 dành riêng cho AI Bot (để 1001, 2001, 3001... dành cho Người chơi thật!)
                    heroName: botConfigs[i].name,
                    isLocalHuman: false,
                    isAiBot: true,
                    teamId: botConfigs[i].team,
                    spawnPos: botConfigs[i].pos,
                    bodyColor: botConfigs[i].col
                );
                AllHeroes.Add(bot);
            }
        }

        private void OnPhotonRoomJoined()
        {
            if (GodotPhotonService.Instance == null || LocalHero == null) return;

            int myActorNr = (GodotPhotonService.Instance.LocalPlayer != null && GodotPhotonService.Instance.LocalPlayer.ActorNumber > 0)
                ? GodotPhotonService.Instance.LocalPlayer.ActorNumber
                : 1;
            int myViewId = myActorNr * 1000 + 1;

            GodotPhotonService.Instance.RebindPhotonView(LocalHero.PhotonView, myViewId, myActorNr);
            LocalHero.TeamId = _selectedTeamId;
            if (_nickNameInput != null && !string.IsNullOrWhiteSpace(_nickNameInput.Text))
            {
                LocalHero.HeroName = _nickNameInput.Text.Trim();
            }

            // Tạo nhân vật cho toàn bộ những người chơi thật đang có mặt sẵn trong phòng
            if (!GodotPhotonService.Instance.IsLocalSimulationMode && GodotPhotonService.Instance.CurrentRoom != null)
            {
                foreach (var kvp in GodotPhotonService.Instance.CurrentRoom.Players)
                {
                    if (kvp.Key != myActorNr)
                    {
                        SpawnOrUpdateRemoteHumanHero(kvp.Value);
                    }
                }
            }

            AddKillFeed($"🟢 Đã vào Phòng [{GodotPhotonService.Instance.RequestedRoomCode}] (Actor #{myActorNr}, ViewID {myViewId}, Đội {_selectedTeamId})!");
        }

        private void SpawnOrUpdateRemoteHumanHero(Player remotePlayer)
        {
            if (remotePlayer == null) return;
            int actorNr = remotePlayer.ActorNumber;
            int remoteViewId = actorNr * 1000 + 1;

            int remoteTeam = 2;
            if (remotePlayer.CustomProperties != null && remotePlayer.CustomProperties.ContainsKey("TeamId"))
            {
                remoteTeam = (int)remotePlayer.CustomProperties["TeamId"];
            }

            if (_remoteHumanHeroes.TryGetValue(actorNr, out HeroCharacter existing) && GodotObject.IsInstanceValid(existing))
            {
                existing.HeroName = string.IsNullOrWhiteSpace(remotePlayer.NickName) ? $"Player_{actorNr}" : remotePlayer.NickName;
                existing.TeamId = remoteTeam;
                return;
            }

            HeroCharacter remoteHero = new() { Name = $"RemotePlayer_{actorNr}" };
            AddChild(remoteHero);
            Vector3 spawnOffset = new(-4f + (actorNr % 4) * 3.0f, 0f, -6f + (actorNr / 4) * 3.0f);
            remoteHero.SetupHero(
                viewId: remoteViewId,
                heroName: string.IsNullOrWhiteSpace(remotePlayer.NickName) ? $"Player_{actorNr}" : remotePlayer.NickName,
                isLocalHuman: false,
                isAiBot: false,
                teamId: remoteTeam,
                spawnPos: spawnOffset,
                bodyColor: new Color(0.25f, 0.95f, 0.65f)
            );
            GodotPhotonService.Instance?.RebindPhotonView(remoteHero.PhotonView, remoteViewId, actorNr);
            _remoteHumanHeroes[actorNr] = remoteHero;
            AllHeroes.Add(remoteHero);

            AddKillFeed($"🤝 Người chơi thật [{remoteHero.HeroName}] (Actor #{actorNr}) đã tham gia đấu trường!");
        }

        private void RemoveRemoteHumanHero(Player leftPlayer)
        {
            if (leftPlayer == null) return;
            if (_remoteHumanHeroes.TryGetValue(leftPlayer.ActorNumber, out HeroCharacter hero))
            {
                _remoteHumanHeroes.Remove(leftPlayer.ActorNumber);
                AllHeroes.Remove(hero);
                if (GodotObject.IsInstanceValid(hero))
                {
                    GodotPhotonService.Instance?.UnregisterPhotonView(hero.PhotonView);
                    hero.QueueFree();
                }
                AddKillFeed($"👋 Người chơi [{leftPlayer.NickName}] đã rời phòng.");
            }
        }

        /// <summary>
        /// Dựng cả HUD Chiến đấu + Minimap góc trái + Bảng Bản Đồ Từ Trên Nhìn Xuống (Full Tactical Map [M])
        /// tái hiện 100% bố cục trong ảnh chụp màn hình Survival Heroes của bạn!
        /// </summary>
        private void BuildMobaHudAndTacticalMap()
        {
            CanvasLayer hud = new() { Name = "MobaHudLayer" };
            AddChild(hud);

            // ================================================================
            // A. MINIMAP TỪ TRÊN NHÌN XUỐNG Ở GÓC TRÊN BÊN TRÁI + NÚT MỞ BẢN ĐỒ LỚN [M]
            // ================================================================
            PanelContainer miniMapHolder = new()
            {
                Position = new Vector2(12, 10),
                Size = new Vector2(215, 242)
            };
            VBoxContainer miniMapVBox = new();
            miniMapHolder.AddChild(miniMapVBox);

            _miniMapCanvas = new TacticalMapCanvas
            {
                ShowDetailedLabels = false,
                CustomMinimumSize = new Vector2(205, 200),
                Size = new Vector2(205, 200)
            };
            if (IsMap720Active)
            {
                _miniMapCanvas.ConfigureForMap720(true);
            }
            _miniMapCanvas.OnMapLocationClicked += (worldPos, poiName) =>
            {
                ParachuteDropHeroTo(worldPos, poiName);
            };
            miniMapVBox.AddChild(_miniMapCanvas);

            Button openBigMapBtn = new()
            {
                Text = "🗺️ BẢN ĐỒ LỚN & NHẢY DÙ [Phím M]",
                CustomMinimumSize = new Vector2(205, 30),
                FocusMode = Control.FocusModeEnum.None
            };
            openBigMapBtn.Pressed += () => ToggleFullTacticalMap();
            miniMapVBox.AddChild(openBigMapBtn);
            hud.AddChild(miniMapHolder);

            // ================================================================
            // B. BẢNG THÔNG TIN TRẠNG THÁI MẠNG PHOTON & ĐỊA DANH HIỆN TẠI
            // ================================================================
            PanelContainer topPanel = new()
            {
                Position = new Vector2(236, 10),
                Size = new Vector2(575, 118)
            };
            VBoxContainer topBox = new();
            topPanel.AddChild(topBox);

            _currentPoiLabel = new Label { Modulate = new Color(1.0f, 0.92f, 0.35f) };
            _photonStatusLabel = new Label { Modulate = new Color(0.45f, 1.0f, 0.65f) };
            _cullAreaInfoLabel = new Label { Modulate = new Color(0.6f, 0.88f, 1.0f) };
            _zoneTimerLabel = new Label { Modulate = new Color(1.0f, 0.80f, 0.35f) };

            topBox.AddChild(_currentPoiLabel);
            topBox.AddChild(_photonStatusLabel);
            topBox.AddChild(_cullAreaInfoLabel);
            topBox.AddChild(_zoneTimerLabel);
            hud.AddChild(topPanel);

            // ================================================================
            // C. SẢNH MỜI BẠN BÈ, MÃ PHÒNG & CHỌN ĐỘI (KẾ THỪA KINH NGHIỆM BẢN DEMO CŨ)
            // ================================================================
            PanelContainer cloudPanel = new()
            {
                Position = new Vector2(818, 8),
                Size = new Vector2(538, 148)
            };
            VBoxContainer cloudBox = new();
            cloudPanel.AddChild(cloudBox);

            // Hàng 1: Tên Nhân Vật + Mã Phòng + Nút Đổi Mã + Chọn Đội (Team 1..4)
            HBoxContainer roomRow = new();
            roomRow.AddChild(new Label { Text = "👤Tên:" });
            _nickNameInput = new LineEdit
            {
                Text = "ViiShiin",
                CustomMinimumSize = new Vector2(95, 28)
            };
            roomRow.AddChild(_nickNameInput);

            roomRow.AddChild(new Label { Text = " 🔑Mã Phòng:" });
            _roomCodeInput = new LineEdit
            {
                Text = "SH-8899",
                CustomMinimumSize = new Vector2(88, 28)
            };
            roomRow.AddChild(_roomCodeInput);

            Button randCodeBtn = new() { Text = "🎲Mã Mới", FocusMode = Control.FocusModeEnum.None };
            randCodeBtn.Pressed += () =>
            {
                _roomCodeInput.Text = GodotPhotonService.GenerateRandomRoomCode();
                AddKillFeed($"🎲 Đã tạo Mã Phòng mới: [{_roomCodeInput.Text}] — Bấm [📋 COPY MỜI] để gửi bạn bè!");
            };
            roomRow.AddChild(randCodeBtn);

            _teamSelectBtn = new Button { Text = "🛡️ Đội 1", FocusMode = Control.FocusModeEnum.None };
            _teamSelectBtn.Pressed += () =>
            {
                _selectedTeamId = (_selectedTeamId % 4) + 1;
                _teamSelectBtn.Text = $"🛡️ Đội {_selectedTeamId}";
                if (LocalHero != null) LocalHero.TeamId = _selectedTeamId;
                AddKillFeed($"🛡️ Bạn đã chuyển sang [Đội {_selectedTeamId}] (Cùng Đội sẽ không gây sát thương lên nhau!).");
            };
            roomRow.AddChild(_teamSelectBtn);
            cloudBox.AddChild(roomRow);

            // Hàng 2: Photon AppId + Vào Phòng + Copy Lời Mời + Dán Mã Mời 1-Click
            HBoxContainer inputRow = new();
            _appIdInput = new LineEdit
            {
                PlaceholderText = "Dán Photon Realtime AppId...",
                CustomMinimumSize = new Vector2(185, 28)
            };
            Button connectBtn = new() { Text = "🚀 Vào Phòng", FocusMode = Control.FocusModeEnum.None };
            connectBtn.Pressed += () =>
            {
                GodotPhotonService.Instance?.ConnectToPhotonCloud(
                    _appIdInput.Text,
                    "asia",
                    _roomCodeInput.Text,
                    _nickNameInput.Text,
                    _selectedTeamId);
                AddKillFeed($"🚀 Đang kết nối vào Phòng [{_roomCodeInput.Text}] dưới tên [{_nickNameInput.Text}] (Đội {_selectedTeamId})...");
            };

            Button copyInviteBtn = new() { Text = "📋 COPY MỜI", FocusMode = Control.FocusModeEnum.None };
            copyInviteBtn.Pressed += () =>
            {
                if (GodotPhotonService.Instance != null)
                {
                    GodotPhotonService.Instance.RequestedRoomCode = _roomCodeInput.Text.Trim().ToUpperInvariant();
                    string token = GodotPhotonService.Instance.BuildClipboardInviteToken(_appIdInput.Text);
                    DisplayServer.ClipboardSet(token);
                    AddKillFeed($"📋 Đã COPY Mã Mời [{_roomCodeInput.Text}] vào Clipboard! Hãy gửi cho bạn bè qua Discord/Zalo.");
                }
            };

            Button pasteInviteBtn = new() { Text = "📥 DÁN & VÀO", FocusMode = Control.FocusModeEnum.None };
            pasteInviteBtn.Pressed += () =>
            {
                string clip = DisplayServer.ClipboardGet();
                if (GodotPhotonService.TryParseClipboardInviteToken(clip, out string parsedAppId, out string parsedRegion, out string parsedRoom))
                {
                    if (!string.IsNullOrEmpty(parsedAppId)) _appIdInput.Text = parsedAppId;
                    _roomCodeInput.Text = parsedRoom;
                    GodotPhotonService.Instance?.ConnectToPhotonCloud(
                        _appIdInput.Text,
                        parsedRegion,
                        _roomCodeInput.Text,
                        _nickNameInput.Text,
                        _selectedTeamId);
                    AddKillFeed($"📥 Đã đọc Mã Mời từ Clipboard -> Vào ngay Phòng [{parsedRoom}]!");
                }
                else
                {
                    AddKillFeed("⚠️ Clipboard chưa có Mã Mời hợp lệ (Dạng: SH-INVITE|AppId|asia|SH-8899 hoặc mã phòng).");
                }
            };

            Button simBtn = new() { Text = "Local", FocusMode = Control.FocusModeEnum.None };
            simBtn.Pressed += () =>
            {
                GodotPhotonService.Instance?.SwitchToLocalSimulationMode();
                AddKillFeed($"🔄 Chuyển về chế độ Local Sim — Phòng [{_roomCodeInput.Text}].");
            };

            inputRow.AddChild(_appIdInput);
            inputRow.AddChild(connectBtn);
            inputRow.AddChild(copyInviteBtn);
            inputRow.AddChild(pasteInviteBtn);
            inputRow.AddChild(simBtn);
            cloudBox.AddChild(inputRow);

            // Hàng 3: Danh sách Thành viên đang có mặt trong Phòng
            _roomRosterLabel = new Label
            {
                Text = "👥 Phòng [SH-8899]: 👑 ViiShiin (Đội 1) + 7 AI Bots | Bấm [📋 COPY MỜI] để rủ bạn bè vào chung phòng!",
                Modulate = new Color(0.55f, 0.95f, 1.0f)
            };
            cloudBox.AddChild(_roomRosterLabel);
            hud.AddChild(cloudPanel);

            PanelContainer feedPanel = new()
            {
                Position = new Vector2(818, 160),
                Size = new Vector2(538, 110)
            };
            _killFeedLabel = new Label { Modulate = new Color(0.95f, 0.92f, 0.85f) };
            feedPanel.AddChild(_killFeedLabel);
            hud.AddChild(feedPanel);

            // ================================================================
            // D. THANH KỸ NĂNG MOBA DƯỚI ĐÁY MÀN HÌNH
            // ================================================================
            PanelContainer bottomPanel = new()
            {
                Position = new Vector2(210, 628),
                Size = new Vector2(950, 128)
            };
            VBoxContainer bottomBox = new();
            bottomPanel.AddChild(bottomBox);

            _heroStatsLabel = new Label { Modulate = new Color(0.35f, 1.0f, 0.55f) };
            _skillBarLabel = new Label { Modulate = Colors.White };
            Label helpLabel = new()
            {
                Text = "🎮 [M] Mở Bản Đồ Nhảy Dù | [WASD] Di chuyển | [LMB / Q / W / E] Tung chiêu | [F] Nhặt Vũ khí | [1/2/3] Đổi Kiếm/Cung/Trượng",
                Modulate = new Color(0.75f, 0.85f, 1.0f)
            };

            bottomBox.AddChild(_heroStatsLabel);
            bottomBox.AddChild(_skillBarLabel);
            bottomBox.AddChild(helpLabel);
            hud.AddChild(bottomPanel);

            // ================================================================
            // E. GIAO DIỆN BẢN ĐỒ CHIẾN THUẬT TỪ TRÊN NHÌN XUỐNG (GIỐNG ẢNH GỐC 100%)
            // ================================================================
            _fullMapModalRoot = new PanelContainer
            {
                Position = new Vector2(65, 22),
                Size = new Vector2(1235, 595),
                Visible = false // Mặc định đóng lúc khởi đầu để vào trận mượt ngay; bấm [Phím M] để mở Bản đồ Nhảy Dù bất cứ lúc nào!
            };
            hud.AddChild(_fullMapModalRoot);

            HBoxContainer modalSplit = new() { CustomMinimumSize = new Vector2(1220, 580) };
            _fullMapModalRoot.AddChild(modalSplit);

            // 1. Cột bên trái: Thanh Zoom (+/-) + Logo SURVIVAL HEROES
            VBoxContainer leftZoomCol = new() { CustomMinimumSize = new Vector2(54, 560) };
            Label zoomMinus = new() { Text = "  ⊝\n  |\n  |\n  |\n  ⊕", Modulate = new Color(0.8f, 0.88f, 1.0f) };
            leftZoomCol.AddChild(zoomMinus);
            modalSplit.AddChild(leftZoomCol);

            // 2. Cột chính giữa: Bản đồ vuông từ trên nhìn xuống (565x565)
            _bigMapCanvas = new TacticalMapCanvas
            {
                CustomMinimumSize = new Vector2(565, 565),
                Size = new Vector2(565, 565)
            };
            if (IsMap720Active)
            {
                _bigMapCanvas.ConfigureForMap720(true);
            }
            _bigMapCanvas.OnMapLocationClicked += (worldPos, poiName) =>
            {
                if (_jumpParachuteBtn != null)
                {
                    _jumpParachuteBtn.Text = $"🪂 NHẢY XUỐNG\n[{poiName}]";
                }
                AddKillFeed($"📍 ViiShiin đã đánh dấu tọa độ: [{poiName}] ({worldPos.X:F0}, {worldPos.Z:F0})");
            };
            modalSplit.AddChild(_bigMapCanvas);

            // 3. Cột giữa-phải: Nút Tròn Xanh "🪂 NHẢY" giống hệt ảnh chụp!
            VBoxContainer jumpBtnCol = new()
            {
                CustomMinimumSize = new Vector2(145, 560),
                Alignment = BoxContainer.AlignmentMode.Center
            };
            _jumpParachuteBtn = new Button
            {
                Text = "🪂 NHẢY\n[TÀNG KIM TRẤN]",
                CustomMinimumSize = new Vector2(138, 92),
                Modulate = new Color(0.35f, 0.85f, 1.0f)
            };
            _jumpParachuteBtn.Pressed += () =>
            {
                Vector2 targetXZ = _bigMapCanvas.MarkedPingWorldPos ?? new Vector2(-48f, 28f); // Mặc định Tàng Kim Trấn
                string locName = _bigMapCanvas.MarkedPingLocationName;
                ParachuteDropHeroTo(new Vector3(targetXZ.X, 0f, targetXZ.Y), locName);
                _fullMapModalRoot.Visible = false;
            };
            jumpBtnCol.AddChild(_jumpParachuteBtn);

            Label clickHint = new()
            {
                Text = "👆 Click chuột lên\nBản đồ để chọn\n1 trong 22 Khu vực\nrồi bấm [NHẢY]!",
                HorizontalAlignment = HorizontalAlignment.Center,
                Modulate = new Color(0.95f, 0.90f, 0.55f)
            };
            jumpBtnCol.AddChild(clickHint);
            modalSplit.AddChild(jumpBtnCol);

            // 4. Cột bên phải: "Xem vị trí Rồng" + "Xem vị trí Cửa hàng thần bí (Lều 1, 2, 3)" + Nút [X]
            VBoxContainer rightInfoCol = new() { CustomMinimumSize = new Vector2(430, 565) };
            modalSplit.AddChild(rightInfoCol);

            HBoxContainer headerRow = new();
            Label mapHeaderTitle = new()
            {
                Text = "🗺️ BẢN ĐỒ CHIẾN THUẬT SURVIVAL HEROES   ",
                Modulate = new Color(1.0f, 0.88f, 0.45f)
            };
            Button closeXBtn = new()
            {
                Text = " ✕ ĐÓNG [M] ",
                CustomMinimumSize = new Vector2(110, 34)
            };
            closeXBtn.Pressed += () => _fullMapModalRoot.Visible = false;
            headerRow.AddChild(mapHeaderTitle);
            headerRow.AddChild(closeXBtn);
            rightInfoCol.AddChild(headerRow);

            // Hộp 1: Xem vị trí Rồng
            PanelContainer dragonBox = new() { CustomMinimumSize = new Vector2(420, 68) };
            VBoxContainer dragonVBox = new();
            dragonBox.AddChild(dragonVBox);
            dragonVBox.AddChild(new Label
            {
                Text = "🐉 Xem vị trí Rồng",
                Modulate = new Color(0.85f, 0.92f, 1.0f)
            });
            _dragonStatusLabel = new Label
            {
                Text = "   Chưa làm mới Rồng (Sắp xuất hiện tại Sông Đông Bắc)",
                Modulate = new Color(0.72f, 0.78f, 0.86f)
            };
            dragonVBox.AddChild(_dragonStatusLabel);
            rightInfoCol.AddChild(dragonBox);

            // Hộp 2: Xem vị trí Cửa hàng thần bí (Lều 1, 2, 3 kèm trang bị Hoàng Kim)
            PanelContainer shopBox = new() { CustomMinimumSize = new Vector2(420, 395) };
            VBoxContainer shopVBox = new();
            shopBox.AddChild(shopVBox);

            shopVBox.AddChild(new Label
            {
                Text = "🎪 Xem vị trí Cửa hàng thần bí                          ▲",
                Modulate = new Color(0.45f, 0.95f, 1.0f)
            });

            (int num, string town, Vector3 pos, string items)[] mysteryConfigs =
            {
                (1, "NGHĨA ĐỊA (Đông Nam)",     new Vector3(12f, 0f, 58f),  "⚔️ Đại Kiếm Hoàng Kim | 🛡️ Giáp Chiến Thần | 👢 Giày Tốc Hành"),
                (2, "TÀNG KIM TRẤN (Tây Nam)",  new Vector3(-48f, 0f, 28f), "🔮 Trượng Hỏa Long    | 🛡️ Áo Choàng Hư Không | 💍 Nhẫn Ma Thuật"),
                (3, "NHÀ GIAM (Tây Bắc)",       new Vector3(-42f, 0f, -46f),"🏹 Cung Tuyệt Mệnh    | 🛡️ Giáp Ánh Sáng      | ⚡ Huy Hiệu Cuồng Nộ")
            };

            foreach (var mc in mysteryConfigs)
            {
                PanelContainer rowPanel = new() { CustomMinimumSize = new Vector2(405, 96) };
                VBoxContainer rowVBox = new();
                rowPanel.AddChild(rowVBox);

                rowVBox.AddChild(new Label
                {
                    Text = $"🎪 Lều #{mc.num} — Tại [{mc.town}]",
                    Modulate = new Color(1.0f, 0.88f, 0.35f)
                });
                rowVBox.AddChild(new Label
                {
                    Text = $"   Trang bị bán: {mc.items}",
                    Modulate = new Color(0.90f, 0.94f, 1.0f)
                });

                Button jumpToShopBtn = new()
                {
                    Text = $"🪂 Nhảy Dù thẳng tới Cửa Hàng Thần Bí #{mc.num} ({mc.town})"
                };
                Vector3 targetPos = mc.pos;
                string targetTown = mc.town;
                jumpToShopBtn.Pressed += () =>
                {
                    ParachuteDropHeroTo(targetPos, targetTown);
                    _fullMapModalRoot.Visible = false;
                };
                rowVBox.AddChild(jumpToShopBtn);
                shopVBox.AddChild(rowPanel);
            }

            rightInfoCol.AddChild(shopBox);

            // Thẻ tên người chơi góc dưới phải giống ảnh ("ViiShiin 📍")
            rightInfoCol.AddChild(new Label
            {
                Text = "👤 Người chơi: ViiShiin  📍 (Bấm phím [M] bất kỳ lúc nào để Bật/Tắt Bản Đồ)",
                Modulate = new Color(0.45f, 0.92f, 1.0f)
            });
        }

        public void ToggleFullTacticalMap()
        {
            if (_fullMapModalRoot == null) return;
            _fullMapModalRoot.Visible = !_fullMapModalRoot.Visible;
            _bigMapCanvas?.QueueRedraw();
        }

        public void ParachuteDropHeroTo(Vector3 targetWorldPos, string locationName)
        {
            if (LocalHero == null) return;
            Vector3 clamped = new(
                Mathf.Clamp(targetWorldPos.X, -MapHalfExtent, MapHalfExtent),
                0f,
                Mathf.Clamp(targetWorldPos.Z, -MapHalfExtent, MapHalfExtent)
            );

            if (LocalHero.PhotonView != null)
            {
                LocalHero.PhotonView.RPC(nameof(HeroCharacter.RpcStartParachuteDrop), RpcTarget.All, clamped);
            }
            else
            {
                LocalHero.StartParachuteDrop(clamped);
            }
            SpawnAoeRingEffect(clamped, 4.5f, new Color(0.25f, 0.9f, 1.0f), 0.75f);
            ArenaEventBus.RaiseFloatingText(clamped, $"🪂 ĐANG BAY DÙ XUỐNG: {locationName}!", new Color(0.35f, 0.95f, 1.0f));
            AddKillFeed($"🪂 ViiShiin đang bung dù lượn xuống [{locationName}] ({clamped.X:F0}, {clamped.Z:F0}) — Dùng WASD lái dù!");
        }

        private float _hudRefreshAccumulator;

        public override void _Process(double delta)
        {
            float dt = (float)delta;

            // Phím tắt [M] để Bật / Tắt Bản Đồ Chiến Thuật từ trên nhìn xuống
            bool mPressed = Input.IsKeyPressed(Key.M);
            if (mPressed && !_mKeyWasPressed)
            {
                ToggleFullTacticalMap();
            }
            _mKeyWasPressed = mPressed;

            // Cập nhật tiến trình đường bay Khinh Khí Cầu trên Bản đồ
            _airshipFlightTimer = (_airshipFlightTimer + dt * 0.045f) % 1.0f;

            // Đếm ngược làm mới Rồng Cổ Đại
            if (!_dragonSpawned)
            {
                _dragonSpawnCountdown -= dt;
                if (_dragonSpawnCountdown <= 0f)
                {
                    _dragonSpawned = true;
                    if (_dragonStatusLabel != null)
                        _dragonStatusLabel.Text = "   🔥 RỒNG HẮC ÁM ĐÃ XUẤT HIỆN TẠI DI TÍCH THẤT LẠC!";
                    AddKillFeed("🐉 RỒNG CỔ ĐẠI đã xuất hiện tại khu vực [DI TÍCH THẤT LẠC]!");
                }
            }

            // Camera Isometric bám mượt theo Tướng của người chơi ở tốc độ khung hình tối đa
            if (LocalHero != null && _isoCamera != null)
            {
                Vector3 desiredCamPos = LocalHero.GlobalPosition + new Vector3(0f, 22f, 15f);
                _isoCamera.GlobalPosition = _isoCamera.GlobalPosition.Lerp(desiredCamPos, dt * 7.5f);

                Vector3 mouseGround = GetMouseGroundPosition(LocalHero.GlobalPosition);
                if (_aimReticleMesh != null)
                {
                    _aimReticleMesh.GlobalPosition = new Vector3(mouseGround.X, 0.06f, mouseGround.Z);
                }
            }

            // Cập nhật bán kính Vòng Bo Sinh Tồn trên mặt đất
            if (_safeZoneTimer != null && _safeZoneRingMesh != null)
            {
                float r = MathF.Max(1.0f, _safeZoneTimer.CurrentRadius);
                _safeZoneRingMesh.Scale = new Vector3(r, 1f, r);
                _safeZoneRingMesh.GlobalPosition = new Vector3(_safeZoneTimer.ZoneCenter.X, 0.03f, _safeZoneTimer.ZoneCenter.Z);
            }

            // Giới hạn tần suất vẽ lại UI, Fog of War & Minimap ở 6.5 Hz (0.15s/lần)
            _hudRefreshAccumulator += dt;
            if (_hudRefreshAccumulator >= 0.15f)
            {
                _hudRefreshAccumulator = 0f;
                UpdateFogOfWarForAllHeroes();
                if (_bigMapCanvas != null)
                {
                    _bigMapCanvas.FlightProgress01 = _airshipFlightTimer;
                    if (_fullMapModalRoot != null && _fullMapModalRoot.Visible)
                    {
                        _bigMapCanvas.QueueRedraw();
                    }
                }
                if (_miniMapCanvas != null)
                {
                    _miniMapCanvas.FlightProgress01 = _airshipFlightTimer;
                    _miniMapCanvas.QueueRedraw();
                }
                if (!_dragonSpawned && _dragonStatusLabel != null)
                {
                    _dragonStatusLabel.Text = $"   Chưa làm mới Rồng (Làm mới tại Di Tích Thất Lạc sau {_dragonSpawnCountdown:F0}s)";
                }
                UpdateHudTexts();
            }
        }

        private void UpdateHudTexts()
        {
            if (LocalHero != null && _currentPoiLabel != null)
            {
                string currentTown = SurvivalHeroesWorldBuilder.FindClosestPoiName(LocalHero.GlobalPosition);
                _currentPoiLabel.Text = $"🏛️ KHU VỰC HIỆN TẠI: [{currentTown}] (Tọa độ: {LocalHero.GlobalPosition.X:F0}, {LocalHero.GlobalPosition.Z:F0}) | Bấm [M] mở Bản Đồ Nhảy Dù";
            }

            if (GodotPhotonService.Instance != null && _photonStatusLabel != null)
            {
                _photonStatusLabel.Text = $"📡 PHOTON: {GodotPhotonService.Instance.StatusMessage} | ServerTime: {GodotPhotonService.Instance.Time:F1}s | Views: {GodotPhotonService.Instance.GetAllViews().Count}";
            }

            if (GodotPhotonService.Instance != null && _roomRosterLabel != null)
            {
                if (!GodotPhotonService.Instance.IsLocalSimulationMode && GodotPhotonService.Instance.CurrentRoom != null)
                {
                    List<string> names = new();
                    foreach (var kvp in GodotPhotonService.Instance.CurrentRoom.Players)
                    {
                        Player pl = kvp.Value;
                        string crown = pl.IsMasterClient ? "👑" : "👤";
                        int tId = (pl.CustomProperties != null && pl.CustomProperties.ContainsKey("TeamId")) ? (int)pl.CustomProperties["TeamId"] : 1;
                        names.Add($"{crown}{pl.NickName}(Đội {tId})");
                    }
                    _roomRosterLabel.Text = $"👥 Phòng Cloud [{GodotPhotonService.Instance.CurrentRoom.Name}] ({names.Count} Người): {string.Join(", ", names)}";
                }
                else
                {
                    string code = _roomCodeInput != null ? _roomCodeInput.Text : "SH-8899";
                    string myName = LocalHero != null ? LocalHero.HeroName : "ViiShiin";
                    _roomRosterLabel.Text = $"👥 Phòng [{code}]: 👑 {myName} (Đội {_selectedTeamId}) + 7 AI Bots | Dán AppId & bấm [📋 COPY MỜI] để chơi Online!";
                }
            }

            if (_cullArea != null && _cullAreaInfoLabel != null)
            {
                string groups = string.Join(", ", _cullArea.ActiveInterestGroups);
                string gridDesc = IsMap720Active ? "6x6 Grid 720x720m" : "3x3 Grid 170x170m";
                _cullAreaInfoLabel.Text = $"🗺️ CULL AREA ({gridDesc}): Đang ở Ô #{_cullArea.LocalPlayerCellId} | Nhận gói tin từ Ô: [{groups}]";
            }

            if (_safeZoneTimer != null && _zoneTimerLabel != null && LocalHero != null)
            {
                bool outside = _safeZoneTimer.IsOutsideSafeZone(LocalHero.GlobalPosition);
                string warn = outside ? " ⚠️ [NGOÀI VÒNG BO - MẤT MÁU!]" : " ✅ [TRONG VÒNG AN TOÀN]";
                _zoneTimerLabel.Text = $"🌪️ VÒNG BO Phase {_safeZoneTimer.CurrentPhase}/4 | Bán kính: {_safeZoneTimer.CurrentRadius:F0}m -> {_safeZoneTimer.TargetRadius:F0}m ({_safeZoneTimer.RemainingPhaseSeconds:F0}s){warn}";
            }

            if (LocalHero != null && _heroStatsLabel != null && _skillBarLabel != null)
            {
                var w = LocalHero.CurrentLoadout;
                var p = LocalHero.Progression;
                string subW = WeaponLoadout.Get(p.SecondaryWeapon).Title;
                string stateName = LocalHero.StateMachine.CurrentState?.StateDisplayName ?? "Sẵn Sàng";
                _heroStatsLabel.Text =
                    $"⭐ Lv.{p.Level} | 💰 {p.Gold} Vàng | ⚔️ Chính: [{w.Title}] <-> [Tab] Phụ: [{subW}] | ❤️ {(int)LocalHero.Health}/{(int)LocalHero.MaxHealth} (+🛡️{(int)LocalHero.Shield}) | 🏆 {LocalHero.Kills} Kills | {stateName}\n" +
                    $"🎒 6 Ô GIÁP: {p.FormatArmorSummaryBar()}";

                string cd0 = LocalHero.CooldownBasic > 0f ? $"({LocalHero.CooldownBasic:F1}s)" : "[SẴN SÀNG]";
                string cdQ = LocalHero.CooldownQ > 0f ? $"({LocalHero.CooldownQ:F1}s)" : "[SẴN SÀNG]";
                string cdW = LocalHero.CooldownW > 0f ? $"({LocalHero.CooldownW:F1}s)" : "[SẴN SÀNG]";
                string cdE = LocalHero.CooldownE > 0f ? $"({LocalHero.CooldownE:F1}s)" : "[SẴN SÀNG]";
                string cdFlash = LocalHero.CooldownFlash > 0f ? $"({LocalHero.CooldownFlash:F0}s)" : "[SẴN SÀNG]";

                _skillBarLabel.Text =
                    $"[LMB] {w.BasicAttack.Name} {cd0} | [Q] {w.SkillQ.Name} {cdQ} | [W] {w.SkillW.Name} {cdW} | [E] {w.SkillE.Name} {cdE} | [Space] Tốc Biến {cdFlash} | [4] Bình Máu({p.HealthPotions}) | [5] Cắm Mắt({p.ScoutWards})";
            }
        }

        public Vector3 GetMouseGroundPosition(Vector3 fallbackPos)
        {
            if (_isoCamera == null) return fallbackPos;
            Vector2 mousePos = GetViewport().GetMousePosition();
            Vector3 rayOrigin = _isoCamera.ProjectRayOrigin(mousePos);
            Vector3 rayDir = _isoCamera.ProjectRayNormal(mousePos);

            Plane groundPlane = new(Vector3.Up, 0f);
            Vector3? hit = groundPlane.IntersectsRay(rayOrigin, rayDir);
            return hit ?? fallbackPos;
        }

        public void SpawnProjectile(int ownerViewId, Vector3 startPos, Vector3 dir, float speed, float maxDist, float damage, float explosionRadius, Color color, float lagSeconds)
        {
            foreach (PooledProjectile3D p in _projectilePool)
            {
                if (!p.IsActive)
                {
                    p.Activate(ownerViewId, startPos, dir, speed, maxDist, damage, explosionRadius, color, lagSeconds);
                    return;
                }
            }
        }

        public void SpawnAoeRingEffect(Vector3 pos, float radius, Color color, float duration)
        {
            foreach (PooledAoeRing3D ring in _aoeRingPool)
            {
                if (!ring.IsActive)
                {
                    ring.ShowEffect(pos, radius, color, duration);
                    return;
                }
            }
        }

        public bool AreSameTeam(int attackerViewId, HeroCharacter targetHero)
        {
            if (targetHero == null || attackerViewId == 0) return false;
            GodotPhotonView pv = GodotPhotonService.Instance?.GetPhotonView(attackerViewId);
            if (pv != null && pv.GetParent() is HeroCharacter attacker)
            {
                return attacker.TeamId == targetHero.TeamId;
            }
            return false;
        }

        public void ApplyAoeDamage(int attackerViewId, Vector3 center, float radius, float damage)
        {
            foreach (HeroCharacter hero in AllHeroes)
            {
                if (hero == null || !GodotObject.IsInstanceValid(hero) || hero.IsDead) continue;
                if (hero.PhotonView != null && hero.PhotonView.ViewID == attackerViewId) continue;
                if (AreSameTeam(attackerViewId, hero)) continue;

                float dist = new Vector2(hero.GlobalPosition.X - center.X, hero.GlobalPosition.Z - center.Z).Length();
                if (dist <= radius + 0.55f)
                {
                    hero.TakeDamage(damage, attackerViewId);
                }
            }

            for (int i = 0; i < ExplosiveBarrels.Count; i++)
            {
                ExplosiveBarrel3D barrel = ExplosiveBarrels[i];
                if (barrel == null || barrel.IsDestroyed) continue;
                float dist = new Vector2(barrel.WorldPositionXZ.X - center.X, barrel.WorldPositionXZ.Z - center.Z).Length();
                if (dist <= radius + 0.6f)
                {
                    barrel.TakeDamage(damage, attackerViewId);
                }
            }

            for (int i = 0; i < JungleMonsters.Count; i++)
            {
                JungleMonster3D monster = JungleMonsters[i];
                if (monster == null || monster.IsDestroyed) continue;
                float dist = new Vector2(monster.WorldPositionXZ.X - center.X, monster.WorldPositionXZ.Z - center.Z).Length();
                if (dist <= radius + (monster.IsDragonBoss ? 1.8f : 0.9f))
                {
                    monster.TakeDamage(damage, attackerViewId);
                }
            }
        }

        public void UpdateFogOfWarForAllHeroes()
        {
            int viewerTeam = LocalHero?.TeamId ?? 1;
            ScoutWards.RemoveAll(w => w == null || !GodotObject.IsInstanceValid(w) || w.IsExpired);

            for (int i = 0; i < AllHeroes.Count; i++)
            {
                HeroCharacter h = AllHeroes[i];
                if (h == null || !GodotObject.IsInstanceValid(h)) continue;
                bool visible = FogOfWar.IsTargetVisibleToTeam(h, viewerTeam, AllHeroes, ScoutWards);
                h.SetFogOfWarVisibility(visible);
            }
        }

        public void PlaceScoutWard(int teamId, Vector3 worldPos)
        {
            ScoutWard3D ward = new();
            AddChild(ward);
            ward.Initialize(teamId, worldPos);
            ScoutWards.Add(ward);
            UpdateFogOfWarForAllHeroes();
            AddKillFeed("👁️ Đã cắm Mắt Kiểm Soát (Soi xuyên tường & Bụi cỏ bán kính 12m trong 25s)!");
        }

        public bool IsRevealedByEnemyWard(Vector3 pos, int heroTeamId)
        {
            ScoutWards.RemoveAll(w => w == null || !GodotObject.IsInstanceValid(w) || w.IsExpired);
            foreach (ScoutWard3D ward in ScoutWards)
            {
                if (ward.OwnerTeamId == heroTeamId) continue;
                if (PlanarConstraintXZ.DistanceXZ(pos, ward.GlobalPosition) <= ward.VisionRadius)
                    return true;
            }
            return false;
        }

        public void NotifyMonsterSlain(JungleMonster3D monster, int killerViewId, int goldReward, float expReward)
        {
            GodotPhotonView killerPv = GodotPhotonService.Instance?.GetPhotonView(killerViewId);
            HeroCharacter killer = (killerPv != null && killerPv.GetParent() is HeroCharacter h) ? h : LocalHero;
            if (killer == null) return;

            killer.Progression.Gold += goldReward;
            bool lvUp = killer.Progression.GainExp(expReward);

            if (monster.IsDragonBoss)
            {
                killer.Progression.HasDragonBuff = true;
                killer.Progression.EquipFullSet(ItemRarity.Legendary);
                killer.MaxHealth = 220f + killer.Progression.TotalBonusHp;
                killer.Health = killer.MaxHealth;
                killer.Shield = 150f;
                ArenaEventBus.RaiseFloatingText(killer.GlobalPosition, "🐉 BÙA RỒNG + FULL GIÁP THẦN BÍ!", Colors.Gold);
                AddKillFeed($"🐉 {killer.HeroName} đã hạ gục [{monster.MonsterTitle}] -> Nhận BÙA RỒNG + Full 6 Ô Giáp Thần Bí!");
            }
            else
            {
                Array slots = Enum.GetValues(typeof(ArmorSlot));
                ArmorSlot randomSlot = (ArmorSlot)slots.GetValue((int)(GD.Randi() % (uint)slots.Length));
                ItemRarity rarity = (GD.Randi() % 100) < 35 ? ItemRarity.Epic : ItemRarity.Rare;
                EquipmentPiece piece = EquipmentPiece.Generate(randomSlot, rarity);
                killer.Progression.TryEquipBetterPiece(piece);
                killer.MaxHealth = 220f + killer.Progression.TotalBonusHp;
                killer.Health = MathF.Min(killer.MaxHealth, killer.Health + 35f);

                string lvTag = lvUp ? $" -> LÊN CẤP Lv.{killer.Progression.Level}!" : "";
                ArenaEventBus.RaiseFloatingText(killer.GlobalPosition, $"+{goldReward}💰 | Nhặt [{piece.Name}]{lvTag}", EquipmentPiece.GetRarityColor(rarity));
                AddKillFeed($"🐺 {killer.HeroName} tiêu diệt [{monster.MonsterTitle}] (+{goldReward}💰, nhặt {piece.Name}){lvTag}");
            }
        }

        /// <summary>
        /// Cơ chế Nhặt Đồ 2 Bước (MasterClient-Authoritative Loot Claim):
        /// Bước 1: Client gửi yêu cầu nhặt (EventRequestWeaponLoot) lên duy nhất MasterClient.
        /// Bước 2: MasterClient kiểm tra hộp còn nguyên vẹn mới khóa hộp và phát lệnh EventGrantWeaponLoot cho cả phòng -> Chống 100% lỗi nhân bản vũ khí!
        /// </summary>
        public void RequestPickupNearbyWeapon(HeroCharacter hero, bool manualPress)
        {
            if (hero?.PhotonView == null) return;
            float pickupRadius = manualPress ? 2.8f : 1.55f;
            foreach (WeaponLootPickup3D crate in WeaponCrates)
            {
                if (!crate.IsAvailable) continue;
                if (PlanarConstraintXZ.DistanceXZ(hero.GlobalPosition, crate.GlobalPosition) <= pickupRadius)
                {
                    int[] requestPayload = { crate.LootId, hero.PhotonView.ViewID };
                    GodotPhotonService.Instance?.RaiseCustomEvent(EventRequestWeaponLoot, requestPayload, ReceiverGroup.MasterClient, true);
                    break;
                }
            }
        }

        private void OnCustomPhotonEventReceived(byte eventCode, object data, int senderActor)
        {
            // Bước 1 (Chỉ xử lý trên MasterClient): Kiểm tra tranh chấp (Race Condition) và duyệt quyền nhặt
            if (eventCode == EventRequestWeaponLoot && data is int[] req && req.Length == 2)
            {
                if (GodotPhotonService.Instance != null && !GodotPhotonService.Instance.IsMasterClient) return;

                int lootId = req[0];
                int heroViewId = req[1];
                WeaponLootPickup3D crate = WeaponCrates.Find(c => c.LootId == lootId);

                if (crate != null && crate.IsAvailable)
                {
                    // Khóa hộp ngay lập tức trên MasterClient để người thứ 2 chạm vào cùng lúc bị từ chối!
                    crate.ConsumePickup();
                    int[] grantPayload = { lootId, heroViewId, (int)crate.WeaponKind };
                    GodotPhotonService.Instance?.RaiseCustomEvent(EventGrantWeaponLoot, grantPayload, ReceiverGroup.All, true);
                }
            }
            // Bước 2 (Thực thi trên toàn bộ máy khách sau khi MasterClient đã duyệt):
            else if (eventCode == EventGrantWeaponLoot && data is int[] grant && grant.Length == 3)
            {
                int lootId = grant[0];
                int heroViewId = grant[1];
                WeaponType weaponKind = (WeaponType)grant[2];

                WeaponLootPickup3D crate = WeaponCrates.Find(c => c.LootId == lootId);
                if (crate != null && crate.IsAvailable)
                {
                    crate.ConsumePickup();
                }

                GodotPhotonView pv = GodotPhotonService.Instance?.GetPhotonView(heroViewId);
                if (pv != null && pv.GetParent() is HeroCharacter hero)
                {
                    pv.RPC(nameof(HeroCharacter.RpcEquipWeapon), RpcTarget.All, (int)weaponKind);
                    AddKillFeed($"🗡️ [MasterClient Duyệt] {hero.HeroName} đã nhặt [{WeaponLoadout.Get(weaponKind).Title}]!");
                }
            }
        }

        public int RegisterSceneStealthBushes(Node searchRoot = null)
        {
            for (int i = Bushes.Count - 1; i >= 0; i--)
            {
                StealthBushZone3D oldBush = Bushes[i];
                if (GodotObject.IsInstanceValid(oldBush) && oldBush.HasMeta("_scene_bush_proxy") && oldBush.GetParent() == this)
                {
                    RemoveChild(oldBush);
                    if (oldBush.IsInsideTree())
                        oldBush.QueueFree();
                    else
                        oldBush.Free();
                }
            }
            Bushes.Clear();

            Node rootNode = searchRoot ?? GetTree()?.CurrentScene ?? (Node)this;
            if (rootNode == null) return 0;

            List<Node> foundNodes = new();
            CollectGroupNodesRecursive(rootNode, "stealth_bush_zone", foundNodes);

            foreach (Node node in foundNodes)
            {
                if (node is not Node3D bushNode) continue;

                float radius = 2.6f;
                if (bushNode.HasMeta("bush_radius"))
                {
                    Variant metaVal = bushNode.GetMeta("bush_radius");
                    float parsed = metaVal.VariantType switch
                    {
                        Variant.Type.Float => (float)metaVal.AsDouble(),
                        Variant.Type.Int => metaVal.AsInt64(),
                        _ => 2.6f
                    };
                    if (parsed > 0.05f) radius = parsed;
                }

                Vector3 worldPos = bushNode.IsInsideTree() ? bushNode.GlobalPosition : bushNode.Position;

                if (bushNode is StealthBushZone3D existingZone)
                {
                    existingZone.Initialize(worldPos, radius, spawnVisualMesh: false);
                    Bushes.Add(existingZone);
                }
                else
                {
                    StealthBushZone3D zone = new();
                    zone.SetMeta("_scene_bush_proxy", true);
                    AddChild(zone);
                    zone.Initialize(worldPos, radius, spawnVisualMesh: false);
                    Bushes.Add(zone);
                }
            }

            return Bushes.Count;
        }

        public int GetBushCount() => Bushes.Count;

        private static void CollectGroupNodesRecursive(Node root, string groupName, List<Node> results)
        {
            Stack<Node> stack = new();
            stack.Push(root);
            while (stack.Count > 0)
            {
                Node current = stack.Pop();
                if (current.IsInGroup(groupName))
                {
                    results.Add(current);
                }
                int childCount = current.GetChildCount();
                for (int i = childCount - 1; i >= 0; i--)
                {
                    stack.Push(current.GetChild(i));
                }
            }
        }

        public bool IsInsideAnyBush(Vector3 pos)
        {
            foreach (StealthBushZone3D bush in Bushes)
            {
                if (bush.ContainsPoint(pos)) return true;
            }
            return false;
        }

        public WeaponLootPickup3D FindNearestAvailableWeaponCrate(Vector3 fromPos)
        {
            WeaponLootPickup3D best = null;
            float bestDist = float.MaxValue;
            foreach (WeaponLootPickup3D crate in WeaponCrates)
            {
                if (!crate.IsAvailable) continue;
                float d = fromPos.DistanceSquaredTo(crate.GlobalPosition);
                if (d < bestDist)
                {
                    bestDist = d;
                    best = crate;
                }
            }
            return best;
        }

        public HeroCharacter FindNearestVisibleEnemy(HeroCharacter seeker, float maxRange)
        {
            HeroCharacter best = null;
            float bestDist = maxRange;
            foreach (HeroCharacter candidate in AllHeroes)
            {
                if (candidate == null || candidate == seeker || candidate.IsDead) continue;
                if (seeker != null && candidate.TeamId == seeker.TeamId) continue;

                float dist = PlanarConstraintXZ.DistanceXZ(candidate.GlobalPosition, seeker.GlobalPosition);
                if (candidate.InStealthBush && dist > 3.2f) continue;
                if (dist >= bestDist) continue;
                if (FogOfWar.IsLineOfSightBlockedByWall(seeker.GlobalPosition, candidate.GlobalPosition)) continue;

                bestDist = dist;
                best = candidate;
            }
            return best;
        }

        public void NotifyHeroKilled(int killerViewId, HeroCharacter victim)
        {
            GodotPhotonView killerPv = GodotPhotonService.Instance?.GetPhotonView(killerViewId);
            if (killerPv != null && killerPv.GetParent() is HeroCharacter killer)
            {
                killer.Kills++;
                AddKillFeed($"🔥 {killer.HeroName} đã hạ gục {victim.HeroName} bằng [{killer.CurrentLoadout.Title}]! ({killer.Kills} Kills)");
            }
            else
            {
                AddKillFeed($"☠️ {victim.HeroName} đã bị Vòng Bo Độc nuốt chửng!");
            }
        }

        public void AddKillFeed(string message)
        {
            _killFeedMessages.Enqueue(message);
            while (_killFeedMessages.Count > 5)
            {
                _killFeedMessages.Dequeue();
            }
            if (_killFeedLabel != null)
            {
                _killFeedLabel.Text = string.Join("\n", _killFeedMessages);
            }
        }
    }
}
