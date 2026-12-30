# PHẦN I: PHÁT BIỂU VÀ MÔ TẢ BÀI TOÁN

> **Môn học**: Lập trình Hướng đối tượng (OOP)
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin
> **Nhóm thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)
> **Ngôn ngữ & Nền tảng cài đặt**:  
> - **Giai đoạn 1 (Pure OOP)**: Java SE 17/21+ (Clean Architecture, 2.5D Dimetric, Socket TCP/UDP + MQTT 4G Relay) & Android Multi-Touch  
> - **Giai đoạn 2 (Mở rộng 3D Studio)**: Godot 4.7.2 Mono, C# `.NET 8`, Jolt Physics 3D, `GL Compatibility` & Photon Cloud (`SurvivalHeroes_Godot/`)

---

## 1.0. CÂU CHUYỆN KHỞI NGUỒN: BẢN ĐỒ TIẾN HÓA 4 ĐỜI SẢN PHẨM CỦA NHÓM 1

Nếu nhìn vào báo cáo này như một bản đặc tả khô khan, bạn sẽ thấy đủ Use Case, Domain Model, GRASP, GoF. Nhưng đằng sau những trang sơ đồ đó là **hành trình hơn 2,5 tháng "vừa làm, vừa đập đi xây lại, vừa trưởng thành"** rất thật của 5 sinh viên Khoa CNTT — Đại học Xây dựng Hà Nội (HUCE).

Thay vì chọn một ứng dụng CRUD an toàn (quản lý thư viện/bán hàng), Nhóm 1 cố tình lao vào một bài toán **"khó nhằn nhất của OOP"**: xây dựng một tựa game Đấu trường Hành động trực tuyến nhiều người chơi. Và thực tế đã "dạy" chúng tôi những bài học không sách vở nào thay thế được, tạo nên **4 đời tiến hóa rõ rệt**:

```mermaid
flowchart LR
    G1["DOI 1 (10/2026) - Java 2D Thuan & Android: Va vap Crash da luong, Camera lech tam, tuong lua 4G NAT -> Tu viet MiniMqttClient"]
    G2["DOI 2 (31/10 - 05/11) - Lot xac 2.5D & Dong bang 4 ngay doc 5 sach: Chuyen Dimetric 55 do, tach ISkillAction, 15/15 Java Tests"]
    G3["DOI 3 (11 - 12/2026) - Studio 3D Map720 (Godot 4.7.2 + C# .NET 8): Boc 2D->3D 720m, 106 nha tach bo phan, don nha sang o D:"]
    G4["DOI 4 (21 - 28/12/2026) - Bung no lam viec nhom song song: Nam (BR + Intel UHD 79.7 FPS) + Kien (UI/UX + Talo) + Anh (24 Boss 3D)"]

    G1 --> G2 --> G3 --> G4
```

* **Đời 1 — Vỡ mộng code cảm tính (`17/10 – 29/10/2026`)**: Bản Java 2D đầu tiên chạy được nhưng liên tục gặp sự cố thực chiến: bấm spam đánh thường trên điện thoại Android là văng `ConcurrentModificationException`; màn hình điện thoại rộng `2400×1080` làm `Camera2D` kẹp biên đảo ngược; mang ra quán cafe 1 máy Wi-Fi + 1 máy 4G thì bị tường lửa NAT chặn kết nối. Chính những cú vấp đó buộc nhóm tự viết `MiniMqttClient` + `CloudServerBridge`, chuyển danh sách hiệu ứng sang `CopyOnWriteArrayList`, và tách `CombatEngine` (`528` dòng đầy `if-else`) thành `ISkillAction`.
* **Đời 2 — Cú phanh gấp "4 ngày không code để học lại từ gốc" (`31/10 – 05/11/2026`)**: Sau đêm `31/10` chuyển sang **2.5D Dimetric `55°`** (giải bài toán méo hình *Perspective Swimming*), cả nhóm thống nhất **đóng băng code 4 ngày** để bóc tách 5 đầu sách kinh điển (*Larman 38 chương*, *Nystrom 10 đợt*, *Vernon IDDD 14 chương*), chốt kiến trúc OOA/OOD và nộp Báo cáo Giai đoạn 1.
* **Đời 3 — Bước nhảy vọt sang Studio 3D `SurvivalHeroes_Godot` (`17/11 – 14/12/2026`)**: Mang toàn bộ tư duy OOP/Design Patterns sang **Godot 4.7.2 Mono + C# `.NET 8` + Jolt Physics + Photon Cloud**. Tự viết pipeline Python bóc ảnh 2D thành bản đồ `720×720m` (22 địa danh Việt, 106 công trình), áp dụng Level Design MOBA (*Outdoor Rooms*, *Edge Dressing*, *Grayscale Readability*), giải ca lỗi ẩn mái `.glb` nhà chữ L, dọn dự án chuẩn studio sang ổ `D:` và tách khu xếp tay độc lập cho 3 người (`manual_team/`).
* **Đời 4 — Tăng tốc song song đa nhánh (`19/12 – 28/12/2026`)**:
  * **Duy Nam** hoàn thiện trọn bộ vòng lặp chiến đấu Battle Royale + đồng bộ Photon trên `BattleRoyaleMap720.tscn` và thực hiện cuộc chiến tối ưu **`Intel(R) UHD Graphics`** từ **`31.0 → 79.7 FPS`** (`10/10` bộ kiểm thử PASS).
  * **Trung Kiên** (`origin/Kien`, commit `c10685e`) xây dựng nguyên bộ **UI/UX + HUD + Meta Game + Talo Cloud** (`381` file, `+26,636` dòng, `7` scene `Login → Lobby → HeroSelect → Inventory → ShopMarket → AetherCircuit`, `~90` art UI).
  * **Đức Anh** (`origin/Anh`, commit `4f84d90`) xây dựng **24 model quái/Boss 3D có xương & hoạt ảnh mượt**, đấu trường Boss, combat VFX và 6 bức concept art theo 6 vùng (`+4,341` dòng).

### Tại sao báo cáo này giữ khung Larman nhưng kể chuyện bằng "vết sẹo kỹ thuật thật"?

Ứng dụng CRUD đơn giản khó bộc lộ giá trị của OOP: bạn có thể viết bừa vào 1 file vẫn chạy. Ngược lại, trong một game thời gian thực 5 người cùng làm qua 2 nền tảng (Java + Godot C#), **mọi vi phạm SOLID/GRASP đều trả giá ngay lập tức** bằng giật hình (`31 FPS`), crash đa luồng, lệch vị trí mạng hay xung đột nhánh Git. Vì vậy, xuyên suốt 7 chương báo cáo này, mỗi nguyên lý lý thuyết đều gắn liền với một bài toán thật mà nhóm đã đối mặt và giải quyết.

---

## 1.1. BỐI CẢNH VÀ LÝ DO CHỌN ĐỀ TÀI

### 1.1.1. Vấn đề thực tiễn — Khi thiếu phương pháp luận



| Lỗi kiến trúc            | Biểu hiện cụ thể                                                                                  | Hậu quả kỹ thuật                                                                |
| :----------------------- | :------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------------------ |
| **God Object**           | Nhét toàn bộ logic — vẽ màn hình, xử lý phím, tính sát thương, gửi gói tin — vào một lớp duy nhất | Không thể kiểm thử, không thể bảo trì; thêm 1 tính năng làm vỡ 5 tính năng khác |
| **Client-Authoritative** | Để Client tự tính toán vị trí và kết quả chiến đấu, rồi gửi lên Server                            | Dễ bị hack tốc độ, hack sát thương; người chơi dịch chuyển tức thời             |
| **Tight Coupling**       | Lớp vẽ đồ họa đọc trực tiếp từ Socket mạng                                                        | Không viết Unit Test được; sửa mạng là vỡ giao diện và ngược lại                |
| **Micro-stutter**        | Server gửi trạng thái 20 lần/giây, Client vẽ 60 khung/giây nhưng thiếu bộ đệm nội suy             | Nhân vật đối thủ nhảy cóc giật cục; trải nghiệm chơi game rất tệ                |

Mỗi lỗi trên đều có một giải pháp tương ứng trong bộ công cụ OOAD + Modern Engineering mà nhóm áp dụng.

### 1.1.2. Nền tảng lý thuyết — Chiến lược "Ngoại Larman, Nội Hiện Đại"

Nhóm áp dụng chiến lược kết hợp hai lớp kiến thức bổ sung cho nhau:

**Lớp ngoài — Khung phương pháp luận (Larman 2004):**
Craig Larman trong *Applying UML and Patterns* (3rd ed.) cung cấp một khung phân tích và thiết kế có hệ thống: từ Use Case Diagram, Domain Model (OOA), Design Class Diagram (OOD), đến 9 nguyên lý GRASP phân bổ trách nhiệm. 

> **Giới hạn được thừa nhận**: Larman viết năm 2004, trước khi kiến trúc microservice, reactive programming và distributed systems trở thành tiêu chuẩn ngành. Một số phần như UP Process nặng-tài-liệu đã được thực tế thay thế bằng Agile/Scrum. Nhóm ghi nhận điều này và trình bày phần phản biện ở Chương 6.

**Lớp trong — Kỹ thuật hiện đại (2015–2024):**

|  #  | Sách                                              | Tác giả         | Áp dụng vào                                     | Thành viên phụ trách |
| :-: | :------------------------------------------------ | :-------------- | :---------------------------------------------- | :------------------: |
|  1  | *Applying UML and Patterns* (3rd ed.)             | Craig Larman    | Khung OOAD, 9 GRASP, báo cáo học thuật          |         Nam          |
|  2  | *Game Programming Patterns*                       | Robert Nystrom  | Game Loop, Component/ECS, Spatial Partition     |      Anh + Huy       |
|  3  | *Multiplayer Game Programming*                    | Glazer & Madhav | LERP, Snapshot Interpolation, Client Prediction |      Kiên, Nam       |
|  4  | *Patterns of Enterprise Application Architecture* | Martin Fowler   | Data Mapper, Repository, Persistence Layer      |        Hoàng         |
|  5  | *Implementing Domain-Driven Design*               | Vaughn Vernon   | Aggregate Root, Value Objects, Domain Events    |         Nam          |
|     |                                                   |                 |                                                 |                      |

### 1.1.3. Lý do chọn đề tài

Nhóm chọn đề tài game multiplayer vì ba lý do:

1. **Bao phủ toàn bộ kiến thức OOP**: Kế thừa, đa hình, đóng gói, các mẫu thiết kế GoF và nguyên lý GRASP — tất cả đều hiện diện trong một bài toán duy nhất.
2. **Sản phẩm chạy được để minh chứng**: Kết quả cuối cùng là một game thực sự chạy được trên mạng LAN, 2–4 người cùng chơi — không chỉ là lý thuyết trên giấy.
3. **Cầu nối học thuật ↔ thực tế**: Dùng Larman làm nền tảng phân tích, nhưng triển khai kỹ thuật theo tiêu chuẩn ngành hiện đại.

---

## 1.2. MÔ TẢ SẢN PHẨM VÀ KỊCH BẢN TRÒ CHƠI

*(Tham chiếu: Chương 7 — Vision Document, Craig Larman)*

### 1.2.1. Thông tin nhận dạng sản phẩm

| Thuộc tính                | Nội dung                                                                    |
| :------------------------ | :-------------------------------------------------------------------------- |
| **Tên dự án**             | **Aethelgard Engine (2.5D Action RPG Arena)** & Bản mở rộng **Survival Heroes 3D (`Map720`)** |
| **Nền tảng mã nguồn**     | GĐ1: `Src_Game/` (Java thuần) + `Android_Game/` · GĐ2: `SurvivalHeroes_Godot/` (Godot 4.7.2 C# `.NET 8`) |
| **Thể loại**              | Đấu trường đối kháng & Sinh tồn Battle Royale nhiều người chơi (PvP + AI Bot) |
| **Góc nhìn**              | 2.5D Dimetric MOBA (`55°`, phím `[V]` đổi 3 góc) & 3D MOBA cố định (`-55°`, ẩn mái nhà) |
| **Ngôn ngữ cài đặt**      | **Java SE 17/21 (Pure OOP)** (GĐ1) · **C# `.NET 8` + GDScript** (GĐ2) |
| **Giao tiếp mạng**        | GĐ1: `java.net.Socket` / `ServerSocket` + `LanDiscovery` UDP + `MiniMqttClient` 4G Relay · GĐ2: `Photon3Unity3D.dll` (`Local Loopback` + `Photon Cloud`) |
| **Kiến trúc Server**      | Dedicated Authoritative Server (GĐ1, chu kỳ tick thực tế `33 ms` / `~30 Hz`) & `MasterClient`-authoritative 2-phase claim (GĐ2) |

### 1.2.2. Tầm nhìn sản phẩm (Product Vision)

> *"Cung cấp một đấu trường chiến đấu công bằng, độ trễ thấp, nơi mọi phán quyết — di chuyển, va chạm, sát thương — đều do Server trung tâm quyết định và không thể bị gian lận từ phía Client."*

### 1.2.3. Kịch bản trò chơi (Gameplay Scenario)

**Giai đoạn 1 — Chuẩn bị (Pre-game):**
- Người chơi khởi động ứng dụng Client, nhập địa chỉ IP/cổng của Server và chọn tên nhân vật.
- Người chơi tạo phòng mới hoặc tham gia phòng đang chờ. Phòng chứa tối đa 4 người.
- Khi tất cả bấm **"Sẵn sàng"**, Server đếm ngược 3 giây rồi bắt đầu trận.

**Giai đoạn 2 — Trong trận (In-game):**

```mermaid
sequenceDiagram
    participant P as Người chơi (Client)
    participant S as Dedicated Server
    participant O as Các Client khác

    P->>S: InputCommandPacket {dx,dy,action,seq}
    Note over S: Server kiểm tra hợp lệ,<br/>tính toán va chạm AABB,<br/>cập nhật trạng thái thế giới
    S-->>P: WorldSnapshotPacket (20Hz)
    S-->>O: WorldSnapshotPacket (20Hz)
    Note over P,O: Client dùng LERP nội suy<br/>vẽ mượt 60 FPS
```

- Người chơi điều khiển nhân vật bằng **WASD** (di chuyển) và **Space / Chuột** (tấn công).
- Client **chỉ gửi ý định** (`InputCommandPacket`). Server tự tính toán tất cả.
- Server phát sóng ảnh chụp trạng thái (`WorldSnapshotPacket`) ở tần số **20Hz**.
- Client dùng giải thuật **nội suy tuyến tính (LERP)** để vẽ mượt mà ở **60 FPS** dù chỉ nhận dữ liệu 20 lần/giây:

$$P_{render}(t) = P_{old} + \bigl(P_{new} - P_{old}\bigr) \times \alpha, \quad \alpha = \frac{t - t_{old}}{t_{new} - t_{old}}$$

**Giai đoạn 3 — Kết thúc (Post-game):**
- Trận kết thúc khi chỉ còn 1 người sống (Last Man Standing) hoặc hết giờ.
- Server ghi kết quả xuống file JSON qua **Data Mapper Pattern** (Martin Fowler).
- Bảng thành tích hiển thị, tất cả trở về phòng chờ.

**Giai đoạn 2 mở rộng (Battle Royale 3D — `SurvivalHeroes_Godot`):**
Ngoài bản Java/Android thuần ở Giai đoạn 1, nhóm triển khai phiên bản mở rộng quy mô lớn trên **Godot 4.7.2 Mono (`C# .NET 8` + `Jolt Physics`)** nhằm chứng minh cùng một nền tảng kiến trúc OOP/Design Patterns có thể chuyển giao sang Engine 3D thực tế:
- Bản đồ **`720×720m`** bóc tách tự động từ ảnh 2D bằng Python (`NumPy`, `SciPy`, `scikit-image`): 6 vùng sinh thái, 22 địa danh Việt, **106 công trình** chia 2 phong cách (`63` tàn tích `ruin_rim` nhiều bụi ẩn thân vs `43` đô thị `urban_compound` có tường sân chọn lọc).
- Đầy đủ vòng lặp Battle Royale: `Lobby` → `AirshipDrop` (nhảy dù từ khinh khí cầu) → `ActiveCombat` (11 AI Bot, quái rừng & Boss Hắc Long, `158` rương thường, `4` rương vàng, `29` cụm thùng/bình, `21` rào chắn, `3` Lều Thần Bí, vòng bo co dần, sương mù tầm nhìn `FogOfWarSystem` Ray-AABB, `160` bụi cỏ ẩn thân, mắt soi `ScoutWard3D`) → `MatchEnded`.
- Giữ vững hiệu năng **`79.7 FPS`** trung bình trên card onboard **`Intel(R) UHD Graphics`** (`GL Compatibility`) nhờ phân mảnh `10×10` (`72×72m`), `SpatialHashGrid2D` và `GodotNodePool` (`131` node VFX/text).

---

## 1.3. ĐẶC TẢ YÊU CẦU HỆ THỐNG THEO CHUẨN FURPS+

*(Tham chiếu: Chương 5 — Evolutionary Requirements, Craig Larman)*

FURPS+ là mô hình phân loại yêu cầu phần mềm do Grady Booch và cộng sự đề xuất, được Craig Larman tích hợp vào khung Unified Process. Mô hình bao gồm 5 chiều chất lượng chính (**F**unctionality, **U**sability, **R**eliability, **P**erformance, **S**upportability) và phần mở rộng (**+**) cho các ràng buộc kỹ thuật. Đây là công cụ giúp nhóm đảm bảo không bỏ sót bất kỳ chiều chất lượng nào của hệ thống khi đặc tả yêu cầu.

```mermaid
mindmap
  root((YÊU CẦU FURPS+))
    F - Chức năng
      Tạo và tham gia phòng đấu
      Đồng bộ di chuyển và hành động
      Tính toán va chạm và sát thương
      Hệ thống vật phẩm và bùa chú
      Bảng điểm và kết thúc ván đấu
    U - Khả năng sử dụng
      HUD hiển thị máu và ping trực quan
      Thông báo rõ ràng khi mất kết nối
    R - Độ tin cậy
      Authoritative Server chống gian lận
      Xử lý ngắt kết nối không làm sập phòng
    P - Hiệu năng
      Client đạt 60 FPS mượt mà
      Server Tick Rate 20Hz - 30Hz
      Độ trễ mạng nội bộ dưới 50ms
      Kích thước gói tin dưới 256 bytes
    S - Khả năng bảo trì
      9 nguyên lý GRASP phân bổ trách nhiệm
      Mẫu thiết kế GoF tách ghép nối
      Module hóa theo 5 phân vùng nhóm
    + Ràng buộc kỹ thuật
      Ngôn ngữ Java JDK 17 21
      Socket TCP thuần java.net
      Không dùng engine thương mại
```

### Bảng đặc tả chi tiết FURPS+

**F — Chức năng (Functionality):**

| Mã yêu cầu | Mô tả | Người thực hiện |
|:---:|:---|:---:|
| `FR-01` | Quản lý phiên kết nối: Connect, Handshake, Disconnect | Kiên |
| `FR-02` | Quản lý phòng chờ: tạo phòng, vào phòng, toggle Ready | Kiên |
| `FR-03` | Đồng bộ vị trí nhân vật theo chu kỳ 20Hz (Position Sync) | Kiên + Huy |
| `FR-04` | Hệ thống chiến đấu: Hitbox AABB, tính sát thương, trừ máu | Anh |
| `FR-05` | Hệ thống vật phẩm và bùa chú (Composite Buff Pattern) | Anh |
| `FR-06` | Lưu lịch sử trận đấu xuống file JSON (Data Mapper) | Hoàng |

**U — Khả năng sử dụng (Usability):**
- Giao diện HUD tách biệt hoàn toàn khỏi logic game theo mô hình **Model-View Separation** — thay đổi giao diện không ảnh hưởng đến nghiệp vụ.
- Hiển thị Ping (ms) và FPS trực tiếp trên màn hình chơi game.
- Thông báo rõ ràng khi người chơi mất kết nối hoặc phòng bị giải tán.

**R — Độ tin cậy (Reliability):**
- Khi 1 người chơi thoát đột ngột, Server tự hủy thực thể và thông báo các Client còn lại mà không làm sập trận đấu (*Graceful Disconnection*).
- Server là nguồn duy nhất phán quyết mọi kết quả — không có Client nào có thể can thiệp vào logic trận đấu.
- Thiết kế theo nguyên tắc **Fail-Safe Defaults**: khi không nhận được Input từ người chơi quá 200ms, nhân vật tự động đứng yên thay vì tiếp tục hành động cũ.

**P — Hiệu năng (Performance):**
- Client duy trì tốc độ render tối thiểu **60 FPS** nhờ tách rời chu kỳ vật lý (Fixed Timestep) và chu kỳ vẽ — theo *Game Loop Pattern* của Robert Nystrom.
- Mỗi gói tin `WorldSnapshotPacket` không vượt quá **256 bytes** sau khi tối ưu hóa delta-encoding.
- Thuật toán **Snapshot Interpolation (LERP)** loại bỏ hoàn toàn hiện tượng giật hình (Micro-stutter) giữa Server 20Hz và Canvas 60fps — theo Glazer & Madhav, Ch.7.

**S — Khả năng bảo trì (Supportability):**
- Áp dụng 9 nguyên lý **GRASP** của Craig Larman để phân bổ trách nhiệm vào đúng lớp (Low Coupling, High Cohesion, Controller, Creator, Information Expert...).
- Áp dụng các mẫu GoF: **Strategy** (sát thương), **Observer** (HUD), **State** (FSM nhân vật), **Composite** (bùa chú), **Command** (input).
- Mã nguồn phân vùng thành 5 module độc lập — thêm loại vũ khí mới chỉ cần thêm 1 class, không sửa code cũ (*Open-Closed Principle*).

**+ — Ràng buộc kỹ thuật (Technical Constraints):**
- **Ngôn ngữ**: Java (JDK 17 / 21) — ngôn ngữ OOP thuần, khớp 100% với giáo trình Craig Larman và mã nguồn mẫu `com.aethelgard.*` đã phân tích.
- **Mạng**: Socket TCP thuần (`java.net.Socket`, `ServerSocket`) — không dùng framework mạng bậc cao để giữ nguyên bản chất học thuật và có thể kiểm tra từng lớp giao thức.
- **Không dùng engine thương mại**: Toàn bộ Game Loop, Canvas rendering và Physics tự cài đặt để thể hiện hiểu biết OOP thực chất — không phải gọi API có sẵn.

---

## 1.4. PHẠM VI VÀ KẾ HOẠCH PHÁT TRIỂN LẶP

*(Tham chiếu: Chương 2 & 4 — Craig Larman)*

### 1.4.1. Phạm vi pha Inception

Theo phương pháp luận Unified Process, pha Inception **không đặc tả 100% chi tiết** mà tập trung vào hai mục tiêu: xác định tính khả thi (*Feasibility*) và nhận diện, dập tắt các rủi ro kỹ thuật nền tảng (*Risk Mitigation*). Nhóm nhận diện bốn rủi ro chính sau:

| Rủi ro                                       |    Mức độ     | Phương án giảm thiểu                                            |
| :------------------------------------------- | :-----------: | :-------------------------------------------------------------- |
| Giật hình khi đồng bộ mạng (Micro-stutter)   |    🔴 Cao     | Cài đặt LERP Snapshot Buffer ngay từ Iteration 1                |
| Gian lận từ Client (hack vị trí, sát thương) |    🔴 Cao     | Dùng Dedicated Authoritative Server ngay từ đầu                 |
| Xung đột khi 5 người code chung một codebase | 🟡 Trung bình | Phân vùng thư mục Git riêng biệt theo nhánh tính năng           |
| Độ trễ mạng vượt ngưỡng 50ms trên LAN        | 🟡 Trung bình | Tối ưu kích thước gói tin; đo đạc và kiểm thử trong Iteration 2 |

**Use Case được chọn viết đầy đủ trong Inception (~10% theo Larman):**
- `UC-01`: Người chơi tham gia phòng đấu và di chuyển nhân vật.
- `UC-02`: Người chơi thực hiện tấn công và nhận sát thương.

**Tính năng hoãn lại (Deferred to Future Release):** Hệ thống tài khoản đăng nhập, cửa hàng trang phục, chat thoại, bảng xếp hạng toàn cầu.

### 1.4.2. Kế hoạch vòng lặp phát triển (7 tuần)

```mermaid
gantt
    title KẾ HOẠCH PHÁT TRIỂN LẶP — GAME MULTIPLAYER 2D (7 TUẦN)
    dateFormat  YYYY-MM-DD
    axisFormat %d/%m

    section Inception (Tuần 1)
    Thiết lập Git · Phân vai · Viết Chương 1        :done, inc1, 2026-10-18, 7d
    Khảo sát Arcane-Engine-2D · Phát hiện lỗi Jitter :done, inc2, 2026-10-18, 7d

    section Iteration 1 — Baseline (Tuần 2-3)
    Use Case chi tiết + Domain Model (OOA)           :active, it1_1, 2026-10-25, 14d
    Dedicated Server Java + Socket 2 Client          :active, it1_2, 2026-10-25, 14d
    GameLoop + PlayerStateMachine + LERP             :active, it1_3, 2026-10-25, 14d
    Viết Chương 2 Báo cáo (OOA)                     :active, it1_4, 2026-10-25, 14d

    section Iteration 2 — Combat (Tuần 4-5)
    Combat Engine · Hitbox AABB · Strategy Damage   :it2_1, 2026-11-08, 14d
    Composite Buff · HUD Observer · Input Command   :it2_2, 2026-11-08, 14d
    Viết Chương 3 + 4 (DCD, GRASP, GoF + Code)     :it2_3, 2026-11-08, 14d

    section Iteration 3 — Polish & Báo cáo GĐ1 (Tuần 6-7)
    Data Mapper JSON · 15/15 Java Unit Tests           :done, fin_1, 2026-11-01, 5d
    Báo cáo GĐ1 (.docx/.html) · Kho 5 sách lý thuyết   :done, fin_2, 2026-11-01, 5d

    section Giai đoạn 2 — Mở rộng 3D & Song song 3 nhánh (Tháng 11-12)
    Godot 4.7.2 C# + Photon Cloud + Map720 22 POI      :done, ph2_1, 2026-11-17, 15d
    Tích hợp 106 nhà tách bộ phận + 9 cây + MaleRover  :done, ph2_2, 2026-12-08, 7d
    Nam: Chiến đấu BR + Intel UHD 79.7 FPS (10/10)     :done, ph2_3, 2026-12-19, 4d
    Kiên (UI/UX+Talo) & Anh (24 Boss 3D có xương)      :done, ph2_4, 2026-12-22, 7d
    Static Audit & Hoàn thiện Báo cáo 7 Chương         :done, ph2_5, 2026-12-28, 2d
```

---

*Chú thích tài liệu tham khảo chương này:*
- *[1] Craig Larman — Applying UML and Patterns, 3rd ed. (2004), Ch. 5, 7*
- *[2] Robert Nystrom — Game Programming Patterns (2014), Ch. 9 (Game Loop)*
- *[3] Glazer & Madhav — Multiplayer Game Programming (2015), Ch. 7*
- *[4] Martin Fowler — PoEAA (2002), Ch. 10 (Data Mapper)*
- *[5] Vaughn Vernon — Implementing DDD (2013), Ch. 10 (Aggregates)*
