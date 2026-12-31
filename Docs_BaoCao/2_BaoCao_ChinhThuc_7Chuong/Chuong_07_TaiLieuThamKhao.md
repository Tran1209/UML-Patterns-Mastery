# CHƯƠNG 7: TÀI LIỆU THAM KHẢO

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Đối chiếu đề cương học phần**: Mục *"Tài liệu tham khảo"*  
> **Chuẩn trích dẫn**: Kết hợp chuẩn **IEEE / APA** tiếng Việt, phân loại thành 3 nhóm: *(1) Sách giáo khoa & Kinh điển OOP/UML/Patterns*, *(2) Tài liệu Kỹ thuật Engine, Mạng & Dịch vụ Cloud*, và *(3) Kho mã nguồn & Tài liệu nội bộ của Nhóm*.

---

## 7.1. NHÓM 1: SÁCH GIÁO KHOA & KINH ĐIỂN VỀ OOP, UML & DESIGN PATTERNS

**[1]** Craig Larman (2004). *Applying UML and Patterns: An Introduction to Object-Oriented Analysis and Design and Iterative Development* (3rd Edition). Upper Saddle River, NJ: Prentice Hall PTR. ISBN: `0-13-148906-2`.
- *Vai trò trong đồ án*: Khung phương pháp luận cốt lõi xuyên suốt Chương 1–3 — Quy trình phát triển lặp **Unified Process (UP)**, đặc tả `FURPS+`, Use Case ở mức *Fully Dressed*, System Sequence Diagrams (SSD), Operation Contracts, quy tắc phân tách tuyệt đối **Domain Model** (không phương thức) và **Design Class Diagram (DCD)**, cùng **9 nguyên lý phân bổ trách nhiệm GRASP**.

**[2]** Erich Gamma, Richard Helm, Ralph Johnson, & John Vlissides — Gang of Four (1994). *Design Patterns: Elements of Reusable Object-Oriented Software*. Reading, MA: Addison-Wesley Professional. ISBN: `0-201-63361-2`.
- *Vai trò trong đồ án*: Nền tảng trực tiếp cho các mẫu thiết kế được cài đặt và kiểm thử trong cả Giai đoạn 1 (Java) và Giai đoạn 2 (Godot C#): *Strategy* (`IDamageStrategy`, `ISkillAction`), *State* (`IPlayerState`, `HeroStateMachine`, `MatchmakingOverlay`), *Observer* (`IEntityEventListener`, `ArenaEventBus`, `MatchTelemetryState`), *Template Method* (`GameEngineLoop`, `LivingEntity`, `BaseUiScreenController`), *Command* (`InputBufferQueue`), *Flyweight* (`LpcSpriteSheet`), *Composite* (`CompositeCharacterVisual`), *Builder* (`LpcCharacterBuilder`), *Adapter & Facade* (`TaloService`, `GodotPhotonService`).

**[3]** Robert C. Martin (2017). *Clean Architecture: A Craftsman's Guide to Software Structure and Design*. Boston, MA: Prentice Hall. ISBN: `978-0-13-449416-6`. *(Tham khảo bổ trợ: Robert C. Martin, 2002, Agile Software Development, Principles, Patterns, and Practices).*
- *Vai trò trong đồ án*: 5 nguyên lý **SOLID** (*SRP, OCP, LSP, ISP, DIP*), đặc biệt là quy tắc đảo ngược phụ thuộc (`IMatchRepository`, `ITaloBackendService`, `IHybridCombatTarget`), tách bạch tầng nghiệp vụ thuần (`Src_Game/Core/`, `scripts/core/Meta/`, `scripts/core/Hybrid/`) khỏi tầng hiển thị và cơ sở hạ tầng.

**[4]** Robert Nystrom (2014). *Game Programming Patterns*. Genever Bench. ISBN: `978-0-9905829-0-8`.
- *Vai trò trong đồ án*: Cung cấp các mẫu thiết kế chuyên biệt cho hiệu năng trò chơi thời gian thực: *Game Loop* (Fixed Timestep trong `GameEngineLoop`), *Component Pattern* (ưu tiên hợp thành thay cho kế thừa sâu), *Spatial Partition* (`SpatialGridAoI`, `GodotCullArea`, chia lưới `10×10` trong `Map720RuntimeOptimizer`), *Object Pool* (`GodotNodePool<T>`), *Double Buffer* và *State/Command* cho phản hồi đầu vào mượt mà.

**[5]** Martin Fowler (2002). *Patterns of Enterprise Application Architecture (PoEAA)*. Boston, MA: Addison-Wesley Professional. ISBN: `0-321-12742-0`. *(Kết hợp: Martin Fowler, 2018, Refactoring: Improving the Design of Existing Code, 2nd Edition, Addison-Wesley, ISBN: `978-0-13-475759-9`).*
- *Vai trò trong đồ án*: Mẫu **Repository Pattern**, **Data Mapper** và **Data Transfer Object (DTO)** cho tầng lưu trữ (`IMatchRepository`, `JsonFileMatchRepository`, `MatchSummary`, `LocalJsonStorage`, `CloudSaveCoordinator`, `SceneLoadingRequest`) cùng kỹ thuật tái cấu trúc tách lớp `CombatEngine` từ `528` xuống `275` dòng.

**[6]** Vaughn Vernon (2013). *Implementing Domain-Driven Design* (The Red Book). Upper Saddle River, NJ: Addison-Wesley Professional. ISBN: `978-0-321-83457-7`.
- *Vai trò trong đồ án*: Mô hình **Value Object** bất biến (`Vector2D`), **Aggregate & Aggregate Root** bảo vệ bất biến nghiệp vụ (`Player`, `LivingEntity`, `AetherCircuitState`, `HybridInventory`, `HybridLootContainer3D`) và phân ranh giới **Bounded Contexts** (Meta/Cloud vs Combat/Arena vs World/Map720).

**[7]** Grady Booch, James Rumbaugh, & Ivar Jacobson (2005). *The Unified Modeling Language User Guide* (2nd Edition). Addison-Wesley Professional. *(Chuẩn đặc tả chính thức: Object Management Group — OMG, 2017, OMG Unified Modeling Language (OMG UML) Version 2.5.1, Document `formal/2017-12-05`).*
- *Vai trò trong đồ án*: Quy chuẩn ký pháp thống nhất cho toàn bộ hệ thống sơ đồ Use Case, Sequence, Activity, State Machine, Class, Component và Deployment trong Chương 2 và Chương 3.

**[8]** Kent Beck (2002). *Test-Driven Development: By Example*. Boston, MA: Addison-Wesley Professional. ISBN: `0-321-14653-0`. *(Tham khảo bổ trợ: Glenford J. Myers, Corey Sandler, & Tom Badgett, 2011, The Art of Software Testing, 3rd Edition, Wiley).*
- *Vai trò trong đồ án*: Cơ sở lý thuyết cho Kim tự tháp kiểm thử 4 tầng, kỹ thuật *Equivalence Partitioning* và *Boundary Value Analysis* xây dựng 5 bộ dữ liệu `DS-01..DS-05` và bộ kiểm thử đơn vị `Tests/GameUnitTestSuite.java` trong Chương 5.

---

## 7.2. NHÓM 2: TÀI LIỆU KỸ THUẬT ENGINE, MẠNG & DỊCH VỤ CLOUD THỰC TẾ TRONG DỰ ÁN

**[9]** Joshua Glazer & Sanjay Madhav (2015). *Multiplayer Game Programming: Architecting Networked Games*. Upper Saddle River, NJ: Addison-Wesley Professional. ISBN: `978-0-13-403430-0`.
- *Vai trò trong đồ án*: Kiến trúc **Dedicated Authoritative Server** (`DedicatedGameServer.java`), mô hình phân tích độ trễ & biến thiên độ trễ (*Latency & Jitter*), thuật toán nội suy phía máy khách **Client-Side Interpolation (LERP)** (`SnapshotInterpolator.java`), tuần tự hóa gói tin và kiểm định đầu vào chống gian lận.

**[10]** Godot Engine Contributors (2026). *Godot Engine 4.7 Official Documentation — C#/.NET 8 Integration, GL Compatibility (OpenGL 3.3) Renderer, MultiMeshInstance3D Frustum Culling & Threaded Resource Loading*. Truy cập từ: https://docs.godotengine.org/
- *Vai trò trong đồ án*: Tài liệu chuẩn vận hành dự án `SurvivalHeroes_Godot` (Godot `4.7.2-stable Mono`), cấu hình `project.godot`, tối ưu `Map720RuntimeOptimizer.cs` (`Scaling3DScale`, `CustomAabb`, `VisibilityRangeEnd`) và nạp bất đồng bộ trong `LoadingScreenController.cs`.

**[11]** Microsoft Corporation (2024–2026). *.NET 8 & C# Language Specification — `System.Text.Json`, Async/Await `TaskCompletionSource` & Reflection Metadata Caching*. Microsoft Learn. Truy cập từ: https://learn.microsoft.com/dotnet/
- *Vai trò trong đồ án*: Đặc tả biên dịch `SurvivalHeroesFresh.csproj` (`net8.0`), tuần tự hóa dữ liệu lưu trữ `AetherCircuitState`/`InventoryState`/`HybridItemDatabase`, cầu nối bất đồng bộ `TaloService` và bộ nhớ đệm Reflection tĩnh `StaticTypeRpcCache` trong `GodotPhotonView`.

**[12]** Jorrit Rouwe (2024–2026). *Jolt Physics: Multi-core Rigid Body Physics and Collision Detection Engine*. GitHub Repository & Documentation. Truy cập từ: https://github.com/jrouwe/JoltPhysics
- *Vai trò trong đồ án*: Engine vật lý 3D mặc định của `SurvivalHeroes_Godot` (`3d/physics_engine="Jolt Physics"`), xử lý va chạm thời gian thực cho `1,542` colliders của bản đồ `Map720` cùng vùng cảm biến `InteriorTrigger` và `StealthBushZone3D`.

**[13]** Talo Game Services (2025–2026). *Talo Open-Source Game Backend & Godot Plugin Documentation (v1.3.0) — Player Authentication, Player Props, Cloud Saves & Event Tracking*. Truy cập từ: https://docs.trytalo.com/
- *Vai trò trong đồ án*: Tài liệu tích hợp plugin `addons/talo/` (`55` tệp, `5,757` dòng) cùng hai cầu nối GDScript `talo_auth_bridge.gd` và `talo_saves_bridge.gd` phục vụ đăng nhập/đăng ký, đồng bộ `7` thuộc tính người chơi và lưu trữ đám mây `"aether_circuit"`, `"inventory_data"`.

**[14]** Exit Games GmbH (2025–2026). *Photon Realtime & PUN2 Networking Documentation — `LoadBalancingClient`, Custom Type Serialization, Interest Groups & MasterClient Authority*. Truy cập từ: https://doc.photonengine.com/
- *Vai trò trong đồ án*: Tài liệu thiết kế tầng `scripts/network/PhotonBridge/` (`GodotPhotonService.cs`, `GodotPhotonView.cs`, `GodotCustomTypes.cs`, `GodotCullArea`) bọc thư viện `Photon3Unity3D.dll` cho chế độ chơi mạng Photon Cloud và Local Loopback.

**[15]** Oracle Corporation (2024–2026). *Java Platform, Standard Edition (Java SE) Language & Virtual Machine Specifications (`java.util.concurrent`, Java 2D/Swing)*. Truy cập từ: https://docs.oracle.com/en/java/javase/
- *Vai trò trong đồ án*: Môi trường thực thi và biên dịch Giai đoạn 1 (`Src_Game/`, `Tests/GameUnitTestSuite.java` xác minh trên `JDK 26.0.2.1`), cấu trúc đa luồng an toàn `CopyOnWriteArrayList` và giao diện Swing `GameCanvas`/`LobbyPanel`.

**[16]** OASIS Standard (2014). *MQTT Version 3.1.1 Specification*. Truy cập từ: https://docs.oasis-open.org/mqtt/mqtt/v3.1.1/ *(Kết hợp: Khronos Group, 2022, glTF 2.0 Specification — Binary 3D Asset Delivery Format `.glb`, https://registry.khronos.org/glTF/specs/2.0/).*
- *Vai trò trong đồ án*: Đặc tả giao thức để tự cài đặt `MiniMqttClient.java` (vượt tường lửa NAT mạng 4G trong GĐ1) và chuẩn định dạng mô hình 3D `.glb` tách bộ phận (`106` công trình, `9` mẫu cây, `MaleRoverMage`) trong GĐ2.

---

## 7.3. NHÓM 3: KHO MÃ NGUỒN & TÀI LIỆU NỘI BỘ CỦA NHÓM 1 (HUCE OOP 2026)

**[17]** Nhóm 1 — Khoa CNTT, Trường Đại học Xây dựng Hà Nội (2026). *Kho mã nguồn chính thức `UML-Patterns-Mastery` — Survival Heroes 3D (Ruins of Avalon)* (`branch main`, commit `c5e2223`). GitHub: https://github.com/Tran1209/UML-Patterns-Mastery
- *Thành phần mã nguồn đã kiểm chứng*: `Src_Game/` (`49` tệp `.java`, `7,103` dòng), `Android_Game/` (`6` tệp `.java`, `2,878` dòng), `Tests/GameUnitTestSuite.java` (`1` tệp, `229` dòng), `SurvivalHeroes_Godot/scripts/` (`89` tệp `.cs`/`.gd`, `32,836` dòng), `SurvivalHeroes_Godot/addons/talo/` (`55` tệp `.gd`, `5,757` dòng), `SurvivalHeroes_Godot/assets/data/hybrid_items.json` (`74` vật phẩm) và `SurvivalHeroes_Godot/tools/` (`15` kịch bản kiểm định & chấp nhận).

**[18]** Nhóm 1 — HUCE OOP (2026). *Hồ sơ Quản lý Nhóm, Nhật ký Tiến độ & Kiểm toán Kiến trúc (`Docs_BaoCao/1_QuanLy_Nhom_Va_NhatKy/`)*.
- Bao gồm: `01_NhatKy_TienDo_Va_SuaLoi.md` (nhật ký 5 cột mốc `M1–M5` và bảng xác nhận đóng góp 5 thành viên), `02_CamNang_SuaCode_Cho_Nhom.md`, `03_HuongDan_Git_Nhom.md`, `04_KeHoach_4_Ngay_KhoKienThuc_va_ThietKe.md`, và biên bản *Static Architecture Audit* ngày `21/12/2026`.

**[19]** Nhóm 1 — HUCE OOP (2026). *Kho Tri thức Trích xuất 5 Giáo trình Kinh điển & Tài liệu Kiến trúc 2.5D/3D (`Docs_BaoCao/3_PhuLuc_UML_Va_LyThuyet/`, `Docs_BaoCao/4_KhoKienThuc/`, `Docs_BaoCao/5_KienTruc_25D_Unity_Photon_Godot/`)*.
- Bao gồm: Bộ ghi chú trích xuất sách *Larman*, *Nystrom*, *Glazer & Madhav*, *Fowler*, **10 đợt trích xuất *Vaughn Vernon IDDD*** (`Vernon_IDDD_10Dot/`), báo cáo thiết kế nhân vật `BaoCao_ThietKe_NhanVat_OOP_LPC.md` và 4 tài liệu phân tích chuyển đổi kiến trúc 2.5D/3D Photon sang Godot 4.

---

## 7.4. BẢNG ÁNH XẠ TÀI LIỆU THAM KHẢO VỚI CÁC CHƯƠNG BÁO CÁO

| Mã trích dẫn | Tác giả / Nguồn | Chương áp dụng chính | Lớp / Phân hệ minh chứng trực tiếp |
|:---:|:---|:---:|:---|
| `[1], [7]` | Craig Larman; Booch/Rumbaugh/Jacobson (OMG UML 2.5.1) | Chương 1, 2, 3, 6 | Use Case, SSD, Operation Contracts, Domain Model, DCD, 9 GRASP |
| `[2], [3]` | Gang of Four (GoF); Robert C. Martin (SOLID) | Chương 3, 4, 6 | `ISkillAction`, `BaseUiScreenController`, `ITaloBackendService`, `IHybridCombatTarget` |
| `[4]` | Robert Nystrom (*Game Programming Patterns*) | Chương 3, 4, 5 | `GameEngineLoop`, `SpatialGridAoI`, `GodotNodePool<T>`, `Map720RuntimeOptimizer` |
| `[5], [6]` | Martin Fowler (PoEAA/Refactoring); Vaughn Vernon (IDDD) | Chương 2, 3, 4, 6 | `Vector2D`, `IMatchRepository`, `JsonFileMatchRepository`, `CloudSaveCoordinator`, `HybridInventory` |
| `[8]` | Kent Beck; Myers, Sandler & Badgett | Chương 5 | `Tests/GameUnitTestSuite.java` (`15/15`), 5 bộ dữ liệu `DS-01..DS-05`, ma trận E2E |
| `[9], [14], [16]` | Glazer & Madhav; Exit Games Photon; OASIS MQTT / glTF 2.0 | Chương 3, 4, 5, 6 | `DedicatedGameServer`, `SnapshotInterpolator`, `MiniMqttClient`, `GodotPhotonService`, `GodotCullArea` |
| `[10]–[13], [15]` | Godot 4.7, .NET 8, Jolt Physics, Talo v1.3.0, Oracle Java SE | Chương 4, 5, 6 | `SurvivalHeroesFresh.csproj`, `TaloService`, `PlaytestMap720.tscn`, `MapBuilder720.gd` |
| `[17]–[19]` | Kho mã nguồn `UML-Patterns-Mastery` & Hồ sơ Nhóm 1 | Chương 1 – 7 | Toàn bộ sản phẩm GĐ1 + GĐ2, nhật ký 5 thành viên & Static Audit `21/12/2026` |

---

*Hết Phần VII — Danh mục Tài liệu Tham khảo.*
