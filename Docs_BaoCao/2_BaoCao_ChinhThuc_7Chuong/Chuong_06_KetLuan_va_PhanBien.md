# PHẦN VI: KẾT LUẬN, PHẢN BIỆN HỌC THUẬT & NGÂN HÀNG CÂU HỎI VẤN ĐÁP

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Tư tưởng chủ đạo**: Đánh giá khách quan, tôn vinh nền tảng kinh điển nhưng phản biện sắc bén bằng tư duy kỹ nghệ thực chiến và **nhìn nhận trung thực** các điểm còn hạn chế từ Static Audit `21/12/2026`.

---

## 6.1. TỔNG KẾT KẾT QUẢ ĐẠT ĐƯỢC SAU 2 GIAI ĐOẠN

1. **Về mặt Học thuật & Phương pháp luận**:
   * Hoàn thành trọn bộ báo cáo kỹ thuật **7 chương** bám sát khung UP của Craig Larman (*Use Case → SSD → Operation Contracts → Domain Model không method → 9 GRASP & GoF → DCD → Component & Deployment*).
   * Xây dựng kho tri thức tham khảo chuyên sâu từ các đầu sách kinh điển (*Nystrom*, *Larman 38 chương*, *Vernon IDDD 14 chương*) trong [`3_PhuLuc_UML_Va_LyThuyet/`](../3_PhuLuc_UML_Va_LyThuyet/).
2. **Về mặt Sản phẩm Giai đoạn 1 (`Java Pure OOP` + `Android Multi-Touch`)**:
   * **56 file `.java` (`10,210` dòng)** chia sạch theo 7 package `Src_Game/` + `Android_Game/` + `Tests/`, không phụ thuộc game engine ngoài.
   * Hỗ trợ **Hybrid LAN (UDP Discovery + TCP Low-Delay) + 4G Cloud MQTT Relay**, phép chiếu **2.5D Dimetric**, 3 kỹ năng AOV (`ISkillAction`), bộ **Flyweight + Builder + Composite** cho LPC Character, và **`15/15` Unit Test Assertions PASS (`168 ms`)**.
3. **Về mặt Sản phẩm Giai đoạn 2 (`SurvivalHeroes_Godot` — Godot 4.7.2 + C# `.NET 8`)**:
   * Tái sử dụng trọn vẹn tư duy OOP/Design Patterns (`State`, `Command`, `Observer`, `Object Pool`, `Strategy`, `SpatialHashGrid2D`) sang thế giới 3D `720×720m` với **106 công trình tách bộ phận tự ẩn mái**, **160 bụi cỏ ẩn thân**, **9 mẫu cây `.glb`**, vòng lặp **Battle Royale đầy đủ** (`11 AI Bot`, quái rừng & Boss Hắc Long, `158+4` rương, `3` Lều Thần Bí, vòng bo, sương mù `FogOfWarSystem`), và đồng bộ **Photon (`Local Loopback` + `Cloud`)**.
   * Đạt **`10/10` bộ kiểm thử tự động PASS**, tối ưu **`Intel(R) UHD Graphics`** từ **`31.0 → 79.7 FPS` (`p95 = 19.95 ms`, `pool = 131→131`)**.

---

## 6.2. PHẢN BIỆN HỌC THUẬT: CRAIG LARMAN (2004) ↔ KỸ NGHỆ PHẦN MỀM 2026

```mermaid
flowchart TD
    subgraph COMPARISON["DOI THOAI HOC THUAT: LARMAN 2004 vs KY NGHE 2026"]
        C1["1. Quy trinh: Heavyweight UP Docs vs TDD va Living Docs"]
        C2["2. Yeu cau: FURPS+ tinh vs Telemetry, FPS p95 va SLO/SLI"]
        C3["3. Kien truc: Ke thua sau vs Composition / Component"]
        C4["4. Mien nghiep vu: Anemic Model vs DDD Rich Aggregates"]
        C5["5. Mang phan tan: Request-Response vs Authoritative Netcode va LERP"]
    end
```

1. **Heavyweight UP ↔ Living Documentation & Automated Tests**: Thay vì chỉ vẽ biểu đồ Word dễ mục rỗng (*Document Rot*), nhóm nhúng sơ đồ Mermaid ngay trong Markdown/Git và giữ `15/15` test Java + `10/10` suite Godot/Python như "hợp đồng sống" kiểm tra mỗi thay đổi.
2. **FURPS+ định tính ↔ SLO/SLI định lượng**: Thay vì nói *"game chạy mượt"*, nhóm đặt ngưỡng đo thật: `avg_fps ≥ 45 FPS`, `p95 ≤ 22.2 ms`, `max ≤ 100 ms`, `0` rò rỉ pool — và đo đạt **`79.7 FPS` / `19.95 ms` / `61.12 ms`**.
3. **Kế thừa sâu ↔ Composition over Inheritance**: Tránh *Gorilla-Banana Problem* bằng cách tách `Hitbox`, `HeroStateMachine`, `InputBufferQueue`, `BuildingPrefabController` thành các thành phần cắm ghép thay vì nhồi hết vào một cây kế thừa khổng lồ.
4. **Anemic Domain Model ↔ DDD Rich Aggregates**: `LivingEntity`/`Player` (Java) và `HeroCharacter`/`Map720InteractablesManager` (C#) tự đóng gói và bảo vệ bất biến (`HP >= 0`, `Claim` rương tối đa 1 lần).
5. **Ứng dụng POS tuần tự ↔ Đồng bộ trạng thái thời gian thực**: Giáo trình Larman tập trung vào NextGen POS không đòi hỏi tick `20–30 Hz`, nên nhóm bổ sung *Glazer & Madhav* (`SnapshotInterpolator` LERP, `MasterClient` 2 pha, `GodotCullArea 6×6`) để giải bài toán phân tán thực chiến.

---

## 6.3. NGÂN HÀNG 10 CÂU HỎI PHẢN BIỆN & GỢI Ý TRẢ LỜI KHI BẢO VỆ ĐỒ ÁN

| # | Câu hỏi Hội đồng hay hỏi | Ý trả lời ngắn gọn, trúng điểm |
|:---:|:---|:---|
| **1** | *Domain Model ở OOA khác gì DCD ở OOD?* | Domain Model chỉ mô tả khái niệm thế giới thực & quan hệ (**không method**); DCD mới là bản vẽ lớp phần mềm (có method, kiểu dữ liệu, interface, GRASP/GoF). |
| **2** | *Vì sao không viết thẳng `if (skillId == 1)` trong `CombatEngine`?* | Vi phạm **OCP** và **SRP**. Tách `ISkillAction` (`DashStrikeSkill`, `FireWhirlwindSkill`, `MeteorUltimateSkill`) giúp thêm chiêu mới chỉ cần tạo 1 lớp mới và `registerSkill()`, `CombatEngine` rút từ `528` → `275` dòng. |
| **3** | *`LivingEntity.takeDamage()` thể hiện nguyên lý gì?* | **Information Expert** (tự giữ `currentHp`/`defense` nên tự tính trừ giáp) + **Template Method** (gọi hook trừu tượng `onDeath()`) + bảo vệ bất biến Aggregate `HP >= 0`. |
| **4** | *Vì sao `Vector2D` phải khai báo `final` (bất biến)?* | Áp dụng **Value Object (DDD)**: mọi phép cộng/nhân trả về instance mới nên không bao giờ bị race condition khi luồng mạng, vật lý và vẽ cùng đọc tọa độ. |
| **5** | *Tại sao lại dùng `CopyOnWriteArrayList` trong `CombatEngine`?* | Sửa lỗi `ConcurrentModificationException` khi UI Thread (spam đánh thường trên Android/PC) ghi thêm hiệu ứng cùng lúc `GameLoopThread` đang duyệt vẽ/xóa. |
| **6** | *`LERP Snapshot Interpolation` khác gì chỉ nhận gói tin thô?* | Gói tin thô từ Server (`20–30 Hz`) gây nhảy cóc vị trí tới `16.6 px` khi vẽ `60 FPS` (*micro-stutter*). Đệm `100 ms` và nội suy `P = P_old + (P_new - P_old) * α` giúp độ lệch còn `≤ 0.5 px`. |
| **7** | *Tại sao dùng `SpatialGridAoI` / `SpatialHashGrid2D`?* | Giảm kiểm tra va chạm / Line-of-Sight từ $O(N^2)$ xuống gần $O(1)$ cục bộ. Bản C# `SpatialHashGrid2D` dùng flat array + stamp deduplication nên **zero heap allocation** ở steady-state. |
| **8** | *Chống gian lận (nhặt 1 rương 2 lần) trong `Map720` làm thế nào?* | Áp dụng **2-phase `MasterClient`-authoritative claim** (`EventRequestInteractable = 12` / `EventGrantInteractable = 13`) kèm `rewardSeed` xác định và tập `_rewardsGrantedIds` khử trùng lặp. |
| **9** | *Làm sao kéo FPS `Map720` trên `Intel UHD` từ `31.0` lên `79.7 FPS`?* | Kết hợp 4 kỹ thuật: chia lưới runtime `10×10` (`72×72m`), `low_spec_fast_pbr` trong `terrain_720.gdshader`, `GodotNodePool` tắt `_Process` cho `131` node rảnh, và giới hạn `ShadowMaxDistance = 38m`, `CameraFar = 115m`. |
| **10** | *Nếu làm tiếp 1 tháng nữa, nhóm sẽ sửa gì đầu tiên?* | Nêu thẳng 4 mục từ **Static Audit `21/12/2026`** ở Mục 6.5 (gom authority sát thương về `MasterClient`, khóa thread-safety `SendAcksOnly`, sửa `TransformView2D`/Random tâm bo, thêm SFX & animation Mixamo). |
| **11** | *Nhánh `Kien` (UI/UX + Talo) và nhánh `Anh` (24 Boss 3D) làm song song thì ghép vào `BattleRoyaleMap720` kiểu gì không vỡ?* | Áp dụng **Adapter Pattern** + **Model-View Separation**: giữ `ArenaGameManager`/`JungleMonster3D` (C# + Photon) làm tầng Model/Network; viết Adapter cắm `ArenaHud`/`Login/Lobby` (`Godot3DArena.UI`) của Kiên và `MonsterVisualBuilder.gd` (24 rig xương) của Anh vào làm tầng View, sau đó đo lại `test_perf_intel_uhd_720.gd`. |

---

## 6.4. CHÂN DUNG & DẤU ẤN SÁNG TẠO CỦA 5 THÀNH VIÊN NHÓM 1

Mỗi thành viên không chỉ "làm cho xong phần được giao" mà đều để lại một dấu ấn kỹ nghệ rất riêng trên kho mã nguồn:

| Thành viên | Dấu ấn sáng tạo nổi bật trong dự án | Bài học đắt giá nhất |
|:---|:---|:---|
| **Trung Kiên** *(Trưởng nhóm)* | GĐ1: Tách `ISkillAction` 3 kỹ năng AOV kéo thả & Click-to-Move. GĐ2 (`c10685e`): Tự tay dựng nguyên hệ **UI/UX + HUD + Meta + Talo Cloud** (`381` file, `+26,636` dòng, `7` scene hoàn chỉnh, `~90` art UI, tự ẩn squad slot khi chơi Solo). | Tư duy **Strategy/Command** và tách State Meta (`scripts/core/Meta/`) giúp giao diện đẹp mà không làm bẩn lõi chiến đấu. |
| **Duy Nam** *(Lead Architect)* | Kiến trúc xương sống cả 2 giai đoạn: Core Java, Android Multi-Touch, pipeline Python bóc map `720×720m` (106 nhà tách bộ phận), tích hợp trọn bộ Battle Royale C# + Photon, kéo `Intel UHD` từ **`31.0 → 79.7 FPS`** & viết `DEVELOPER_HANDBOOK.md`. | Kiến trúc tốt là thứ sống sót qua 4 đời lột xác (từ Java 2D sang Godot 3D C#); đo đạc thực tế quan trọng hơn phỏng đoán. |
| **Nguyễn Đức Huy** | Xây dựng `DedicatedGameServer`, `SnapshotInterpolator` (LERP), tự viết `MiniMqttClient` + `CloudServerBridge` vượt tường lửa NAT 4G không cần mở port, và đặt nền tảng đồng bộ `Photon`. | Luôn thiết kế cho mạng có trễ & mất gói; nắm chắc ranh giới `Authoritative Server` / `MasterClient`. |
| **Đức Anh** | GĐ1: Phép chiếu 2.5D Dimetric + LPC Flyweight/Builder/Composite + cày trọn **10 đợt trích xuất sách Vaughn Vernon IDDD** (`365 KB`). GĐ2 (`4f84d90`): Dựng **24 model quái & Boss 3D có xương + hoạt ảnh mượt** & 6 concept art theo 6 vùng (`+4,341` dòng). | **Model-View Separation** cho phép nâng cấp hình ảnh từ 2D Sprite lên 24 Boss 3D có xương mà không đụng logic gốc. |
| **Huy Hoàng** | Tầng lưu trữ `IMatchRepository` / `JsonFileMatchRepository` (Fowler PoEAA) và xây dựng lưới an toàn kiểm thử (`15/15` Java Unit Tests + phối hợp kiểm định hồi quy). | Có bộ kiểm thử tự động trong tay thì cả nhóm mới dám tái cấu trúc mạnh tay mà không sợ vỡ tính năng cũ. |

---

## 6.5. ĐÁNH GIÁ HẠN CHẾ HIỆN TẠI & LỘ TRÌNH NÂNG CẤP (TRUNG THỰC TỪ STATIC AUDIT `21/12/2026`)

Qua quá trình **Static Architecture Audit ngày 21/12/2026**, nhóm nghiêm túc ghi nhận các giới hạn kỹ thuật còn tồn tại để làm lộ trình phát triển tiếp (`v2.2` → `v3.0`):

* **Giai đoạn 1 (`Java Pure OOP`)**:
  1. Đang dùng TCP Socket (dễ gặp *Head-of-Line Blocking* khi mất gói nặng) → hướng nâng cấp: `Reliable UDP` / `ENet`.
  2. Lớp `DedicatedGameServer.java` hiện chạy lịch `33 ms (~30.3 Hz)` nhưng log cũ vẫn ghi `20 Hz` → cần đồng bộ tên hàm và log.
* **Giai đoạn 2 (`SurvivalHeroes_Godot` — C# `.NET 8` + `Photon`)**:
  1. **`[P0]` Thẩm quyền chiến đấu trên mạng WAN (`HeroCharacter.cs`)**: Hiện mở rương/quái rừng đã là `MasterClient`-authoritative, nhưng đòn đánh kỹ năng vẫn được mô phỏng cục bộ trên từng client và `OnPhotonSerializeView` ghi đè trực tiếp `Health`/`Shield`/`Kills` → dễ lệch hit khi ping cao. Cần gom toàn bộ phán quyết sát thương/hạ gục về `MasterClient`.
  2. **`[P0]` An toàn đa luồng & vi sai đồng bộ (`GodotPhotonService.cs`, `GodotPhotonTransformViews.cs`)**: `SendAcksOnly()` gọi từ `System.Threading.Timer` cần khóa `lock` đồng bộ với `_PhysicsProcess`; sửa phép trừ phần dư `_serializeAccumulator -= serializeInterval` và hệ số `* rate` ở `TransformView2D`; đồng bộ group RPC với `GodotCullArea`.
  3. **`[P0]` Vòng bo cố định tâm `(0, 0, 0)` (`SafeZoneController.cs`)**: Cần random tâm vòng bo cuối từ `matchSeed` trong vùng `walkable_mask` và kiểm tra kiểu an toàn khi đọc `SharedRoomProperties`.
  4. **`[P1]` Dung lượng tài nguyên, God-files & Tìm đường AI Bot**: Thư mục `assets/models/buildings/` còn chứa bản lưu `classic/` và `dark_fantasy/` làm `.godot/` nặng (`458.5 MB`); `ArenaGameManager.cs` (`2,695L`) còn nhiều `.Instance.` (`168` điểm gọi); **11 AI Bot** đang né vật cản bằng raycast `2.6m` cục bộ nên dễ kẹt tường chữ L → cần lưới **A\*** thô từ `walkable_mask.png`.
  5. **`[P2]` Âm thanh & Hoạt ảnh nhân vật**: Dự án hiện chưa có file SFX/BGM (`0` file âm thanh) và `MaleRoverMage` chưa có xương/animation Mixamo (`Idle/Run/Attack/Dash/Die`). Đồng thời vẫn thiếu một số asset phụ (`hero_mystery_shop_full_.glb`, `stealth_bush.glb`, ray mỏ, 6/15 màu cây) và cần test thực tế **2–4 máy qua Photon Cloud WAN**.

---

*Tài liệu tham khảo cho chương này:*
- *[1] Craig Larman — Applying UML and Patterns, 3rd ed. (2004).*
- *[2] Martin Fowler — Refactoring, 2nd ed. (2018).*
- *[3] Báo cáo kiểm toán kiến trúc nội bộ `PROJECT_BRIEF_FOR_AI.txt` & `DEVELOPER_HANDBOOK.md` (2026-12-21).*
