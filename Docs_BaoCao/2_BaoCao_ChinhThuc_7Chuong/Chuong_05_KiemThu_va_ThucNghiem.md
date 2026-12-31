# CHƯƠNG 5: MÔ TẢ KIỂM THỬ, THỬ NGHIỆM ỨNG DỤNG VỚI CÁC BỘ DỮ LIỆU & THỰC NGHIỆM HIỆU NĂNG

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Đối chiếu đề cương học phần**: Mục *"Mô tả kiểm thử, thử nghiệm ứng dụng với các bộ dữ liệu"*  
> **Ngày xác minh trực tiếp trên nhánh `main` (`c5e2223`)**: `30/12/2026`

---

## 5.1. CHIẾN LƯỢC & MÔI TRƯỜNG KIỂM THỬ (TEST PYRAMID 4 TẦNG)

Để đảm bảo cả hai giai đoạn phát triển — **Giai đoạn 1 (`Java Pure OOP` + `Android`)** và **Giai đoạn 2 (`SurvivalHeroes_Godot` — Godot 4.7.2 Mono + C# `.NET 8` + Jolt Physics + Photon Cloud + Talo Cloud)** — đều đạt độ tin cậy cao về mặt thuật toán, toàn vẹn dữ liệu bản đồ 3D lẫn hiệu năng thực chiến trên phần cứng phổ thông, nhóm xây dựng **Kim tự tháp Kiểm thử 4 tầng (4-Tier Test Pyramid)**:

```mermaid
flowchart TD
    subgraph PYRAMID["KIM TU THAP KIEM THU 4 TANG — SURVIVAL HEROES 3D (HUCE 2026)"]
        T4["TANG 4: THUC NGHIEM HIEU NANG GPU & E2E LUONG UI<br/>Benchmark 4 POI Intel UHD (480 frames/preset, LowIntelUhd vs F8 UltraLowPotato)<br/>18 kich ban E2E: Login -> Lobby -> Hero -> Aether -> Shop -> Matchmaking -> Map720"]
        T3["TANG 3: KIEM DINH BAN DO 3D & CHAP NHAN HOP DEN (PYTHON / GODOT)<br/>validate_semantic_map_720.py (22 POIs, 106 nha, 1.542 colliders, 160 bui co)<br/>test_acceptance_720.py (43/43 PASS), verify/acceptance/asset/playtest Godot"]
        T2["TANG 2: BIEN DICH C# .NET 8 & KIEM TOAN KIEN TRUC TINH (STATIC AUDIT)<br/>dotnet build SurvivalHeroesFresh.csproj (0 Warning, 0 Error, 2.49 s)<br/>Static Architecture Audit 21/12/2026 (thread-safety, authority, memory)"]
        T1["TANG 1: KIEM THU DON VI LOI OOP JAVA (UNIT TESTS)<br/>Tests/GameUnitTestSuite.java — 11 phuong thuc / 15 assertions PASS (262 ms)<br/>Value Object, Encapsulation, State FSM, SpatialGridAoI, LERP, Flyweight, Builder"]
    end

    T1 --> T2 --> T3 --> T4
```

### 5.1.1. Nguyên tắc thiết kế kiểm thử
1. **Kiểm thử phân tầng từ lõi thuần OOP ra ngoài biên Engine**: Các logic tính toán cốt lõi (như `Vector2D`, `LivingEntity`, `SpatialGridAoI`, `SnapshotInterpolator` ở Java và `HybridInventory`, `AetherCircuitState`, `MatchTelemetryState` ở C#) được tách khỏi cây giao diện để kiểm thử độc lập, nhanh và xác định (*deterministic*).
2. **Phân vùng tương đương & Phân tích giá trị biên (*Equivalence Partitioning & Boundary Value Analysis*)**: Thiết kế **5 bộ dữ liệu kiểm thử thực tế (`DS-01` đến `DS-05`)** trích xuất trực tiếp từ mã nguồn và tệp cấu hình JSON, bao phủ đủ miền hợp lệ, miền không hợp lệ và các điểm biên khắc nghiệt (`HP <= 0`, `effDef < 0`, `CDR = 45%`, `MP < 18`, thiếu `AccessKey` Talo, khóa rửa đồ `DeathBox`).
3. **Đo đạc thực nghiệm lặp lại được (*Reproducible Benchmarking*)**: Hiệu năng đồ họa được đo tự động bằng kịch bản Godot độc lập có giai đoạn làm nóng (*warmup*) `30` khung hình và lấy mẫu `120` khung hình liên tiếp tại từng khu vực trọng điểm (POI), tắt `VSync`, ghi nhận đủ `Avg FPS`, `Avg ms`, `P50`, `P95`, `Max Spike`, `Draw Calls` và `Primitives`.

### 5.1.2. Cấu hình môi trường phần cứng & phần mềm kiểm thử thực tế

| Thành phần môi trường | Thông số đo thực tế ngày `30/12/2026` | Vai trò trong kiểm thử |
|:---|:---|:---|
| **Hệ điều hành** | Windows 10/11 64-bit (PowerShell 5.1) | Môi trường chạy biên dịch, kiểm thử tự động & game có cửa sổ |
| **Bộ xử lý (CPU)** | `Intel(R) Core(TM) i7-10850H CPU @ 2.70GHz` | Chạy JVM, MSBuild, Jolt Physics & 12 tác nhân AI/Quái rừng |
| **Đồ họa tích hợp (GPU)** | `Intel(R) UHD Graphics` (`OpenGL API 3.3.0 - Build 31.0.101.2145`) | Phần cứng mục tiêu kiểm chứng tối ưu `GL Compatibility` (`1280×720`) |
| **Java SDK (Giai đoạn 1)** | `JDK 26.0.2.1` (`Java HotSpot(TM) 64-Bit Server VM 26.0.2.1+1-7`) | Biên dịch `49` file `Src_Game/` và thực thi `Tests/GameUnitTestSuite.java` |
| **Game Engine & .NET (GĐ2)** | `Godot Engine v4.7.2-stable Mono` + `.NET SDK 10.0.302` (mục tiêu `net8.0`) | Biên dịch `SurvivalHeroesFresh.csproj` và chạy `PlaytestMap720.tscn` |
| **Engine Vật lý & Mạng** | `Jolt Physics` + `Photon3Unity3D.dll` (`GodotPhotonService`) + `Talo v1.3.0` | Kiểm thử va chạm `1,542` colliders, đồng bộ phòng & lưu trữ đám mây |
| **Pipeline & Kiểm định dữ liệu** | `Python 3.14` (`NumPy`, `SciPy`, `PIL`, `skimage`) | Chạy `validate_semantic_map_720.py` & `test_acceptance_720.py` (`43/43`) |

---

## 5.2. ĐẶC TẢ 5 BỘ DỮ LIỆU KIỂM THỬ THỰC TẾ (TEST DATASETS)

Toàn bộ 5 bộ dữ liệu dưới đây được trích xuất **100% từ mã nguồn thật và tệp cấu hình thực tế** trong kho lưu trữ `UML-Patterns-Mastery` (`c5e2223`), không sử dụng dữ liệu giả định.

### 5.2.1. Bộ dữ liệu 1 (`DS-01`): Xác thực, Đăng ký tài khoản & Cơ chế Fallback Offline
*Nguồn mã thực tế*: `scripts/ui/LoginController.cs` (dòng 191–277) và `scripts/services/TaloService.cs` (dòng 217–333, 479–503).

Bộ dữ liệu kiểm tra toàn bộ nhánh rẽ kiểm định đầu vào phía Client, ánh xạ mã lỗi đám mây Talo (`LocalizeAuthError`) và khả năng tự hạ cánh an toàn (*Graceful Degradation*) sang chế độ Offline khi môi trường đánh giá chưa cấu hình `AccessKey` trong `addons/talo/settings.cfg`.

| Mã mẫu thử | Chế độ thao tác | Dữ liệu đầu vào (`username`, `password`, `confirmPassword`, `email`, `HasAccessKey`) | Điều kiện rẽ nhánh trong mã nguồn | Kết quả kỳ vọng & Phản hồi hệ thống |
|:---:|:---|:---|:---|:---|
| `DS1-01` | Đăng nhập | `username = ""`, `password = "123456"` | `string.IsNullOrWhiteSpace(username)` (`LoginController.cs:198`) | Chặn gọi dịch vụ mạng, hiển thị lỗi đỏ `"Vui lòng nhập tên đăng nhập hoặc Email."` và đặt trỏ chuột vào `UsernameInput`. |
| `DS1-02` | Đăng nhập | `username = "trung_kien_01"`, `password = ""` | `string.IsNullOrWhiteSpace(password)` (`LoginController.cs:205`) | Chặn gọi dịch vụ mạng, hiển thị `"Vui lòng nhập mật khẩu."` và đặt trỏ chuột vào `PasswordInput`. |
| `DS1-03` | Đăng ký | `username = "nam_huce"`, `password = "12345"`, `confirm = "12345"` | `password.Length < 6` (`LoginController.cs:215`, `TaloService.cs:265`) | Từ chối tạo tài khoản do vi phạm độ dài biên dưới (`5 < 6`), hiện `"Mật khẩu đăng ký cần tối thiểu 6 ký tự."`. |
| `DS1-04` | Đăng ký | `username = "nam_huce"`, `password = "avalon2026"`, `confirm = "avalon2025"` | `!string.Equals(password, confirmPassword, Ordinal)` (`LoginController.cs:222`) | Từ chối đăng ký, hiện lỗi `"Mật khẩu nhập lại không khớp."`. |
| `DS1-05` | Quên mật khẩu | `email = "khong_co_a_cong"` | `!cleanEmail.Contains('@')` (`TaloService.cs:305`) | Từ chối gửi yêu cầu khôi phục, trả về `"Vui lòng nhập địa chỉ Email hợp lệ vào ô tài khoản để khôi phục."`. |
| `DS1-06` | Đăng nhập / Đăng ký (Talo Online lỗi) | `Talo errorCode ∈ {1, 4, 11, 14, 15}` | `TaloService.LocalizeAuthError()` (`TaloService.cs:490–503`) | Chuyển ngữ chính xác mã lỗi JSON từ Talo Cloud: `1` = *"Sai tên đăng nhập hoặc mật khẩu."*, `4` = *"Tên đăng nhập đã tồn tại..."*, `11` = *"Địa chỉ Email không hợp lệ."*, `14` = *"Email này đã được sử dụng..."*, `15` = *"Tên đăng nhập chứa từ ngữ không hợp lệ."*. |
| `DS1-07` | Đăng nhập Offline Fallback | `username = "trung_kien_01"`, `password = "123456"`, `HasAccessKey = false` | `!TryBindTaloPlugin() \|\| !HasAccessKey` (`TaloService.cs:225–230, 479–488`) | Kích hoạt `ApplyLocalOfflineLogin`, ánh xạ `"trung_kien_01"` → tên hiển thị `"Trung Kiên"`, ghi `user://login_prefs.cfg`, trả về `Success = true` (`"Đăng nhập Offline thành công (trung_kien_01)."`), chuyển sang `res://scenes/ui/Lobby.tscn`. |
| `DS1-08` | Đăng ký Offline Fallback | `username = "duy_nam_02"`, `password = "huce2026"`, `HasAccessKey = false` | `TaloService.RegisterAsync` (`TaloService.cs:270–276`) | Gọi `ResetLevelProgress()` đặt về Cấp 1 (`0% EXP`), khởi tạo phiên Offline cho `"duy_nam_02"`, trả về `Success = true` (`"Đăng ký Offline thành công (duy_nam_02)."`). |

---

### 5.2.2. Bộ dữ liệu 2 (`DS-02`): 4 Hệ phái Nhân vật, Chỉ số gốc & Tham số Kỹ năng
*Nguồn mã thực tế*: `scripts/core/Meta/HeroSelectState.cs` (dòng 93–179), `scripts/core/Hybrid/HybridInventory.cs` (`GetBaseStatsForClass`, dòng 408–440), `scripts/core/Hybrid/HybridItemDatabase.cs` (`ClassToRoleCode`, dòng 261–270) và `scripts/gameplay/Hybrid/HybridMatchDirector.cs` (dòng 353–426).

| Lớp nhân vật (`HeroClassType`) | Vai trò (`RoleCode`) & Kiểu ST | Điểm Radar Lobby (`ATK/DEF/SPD/DIF/MAG`, thang 5) | Chỉ số gốc trong trận (`HybridInventory`) | Tầm đánh & CD đánh thường | Bộ 4 kỹ năng (`Q`, `W/E`, `Nội tại`, `R`) |
|:---|:---:|:---:|:---|:---:|:---|
| **CHIẾN BINH** (`Warrior`) | `TOP` · Vật lý (`×1.0` Adaptive) | `4 / 5 / 2 / 2 / 1` | `MAX_HP=740`, `ATK=58`, `MP=0`, `ARM=34`, `MR=28`, `SPD=335`, `CRIT=4%`, `CDR=0%`, `LS=4%` | `4.5 m` · `0.66 s` | **Q** Trảm Xung Kích *(lướt 4.8 m + AoE 3.3 m)* · **W/E** Khiên Aether *(hồi 150+0.6×ATK, khiên 240+0.8×ATK)* · **Nội tại** Huyết Chiến · **R** Chấn Địa Trảm *(AoE 4.8 m, làm chậm 40%)* |
| **PHÁP SƯ** (`Mage`, `Has3DModel=true`) | `MID` · Phép (`×1.75` Adaptive) | `5 / 2 / 3 / 3 / 5` | `MAX_HP=580`, `ATK=46`, `MP=28`, `ARM=20`, `MR=26`, `SPD=330`, `CRIT=2%`, `CDR=5%`, `LS=0%` | `10.2 m` · `0.74 s` | **Q** Lướt Chém Aether *(lướt 2.8 m + tia 15 m)* · **W/E** Lốc Lửa Cổ Ngữ *(AoE 4.2 m, chậm 30%)* · **Nội tại** Mạch Năng Lượng · **R** Thiên Thạch Hủy Diệt *(AoE 4.8 m tầm 7.2 m, chậm 35%)* |
| **SÁT THỦ** (`Assassin`) | `JG` · Vật lý (`×1.0` Adaptive) | `5 / 2 / 5 / 4 / 2` | `MAX_HP=620`, `ATK=62`, `MP=0`, `ARM=26`, `MR=24`, `SPD=345`, `CRIT=8%`, `CDR=5%`, `LS=0%` | `4.3 m` · `0.56 s` | **Q** Ảnh Đao *(phi đao tầm 14 m, tốc 28 m/s)* · **W/E** Bước Ảo Ảnh *(tàng hình 3 s, lướt 5.2 m, +30% SPD)* · **Nội tại** Đoạt Mệnh · **R** Vũ Điệu Tử Thần *(lướt 3.5 m + AoE 4.2 m)* |
| **XẠ THỦ** (`Archer`) | `AD` · Vật lý (`×1.0` Adaptive) | `4 / 2 / 4 / 3 / 2` | `MAX_HP=590`, `ATK=58`, `MP=0`, `ARM=22`, `MR=20`, `SPD=330`, `CRIT=8%`, `CDR=0%`, `LS=0%` | `11.2 m` · `0.60 s` | **Q** Mũi Tên Xuyên Phá *(bắn xuyên tầm 16 m)* · **W/E** Nhảy Lùi Né Đòn *(lùi 4.2 m + +28% SPD + AoE chậm 35%)* · **Nội tại** Ưng Nhãn · **R** Mưa Tên Aether *(AoE 4.6 m tầm 7.5 m)* |

*Tham số vận hành chung của nhân vật người chơi (`HybridMatchDirector.cs` & `Map720PlaytestController.gd`)*:
- **Bể năng lượng & Tiêu hao kỹ năng**: `MaxMp = 100.0`; tiêu hao `Q = 18 MP`, `E/W = 22 MP`, `R = 35 MP`.
- **Hồi chiêu gốc & Trần giảm hồi chiêu**: `Q = 4.5 s`, `E/W = 7.5 s`, `R = 14.0 s`; sau khi áp dụng `CDR` (kẹp trần `0.45`): $\text{finalCd} = \max(1.2,\; \text{baseCd} \times (1 - \text{CDR}))$.
- **Công thức sát thương đánh thường & kỹ năng**:
  - Đánh thường: Hệ Phép (`Mage`) = $0.55 \times \text{ATK} + 0.75 \times \text{MAGIC\_POWER}$; Hệ Vật lý = $\text{ATK}$; hệ số chí mạng **`1.75×`**.
  - Kỹ năng chủ động: `Q` = $90 + 1.35 \times \text{scale}$; `E/W` = $85 + 1.15 \times \text{scale}$; `R` = $195 + 2.15 \times \text{scale}$ *(với `scale = MAGIC_POWER` cho Pháp Sư và `ATTACK` cho 3 hệ phái còn lại)*.
- **Vận tốc di chuyển & Kỹ năng Lướt (`Space`)**: `WALK = 5.4 m/s`, `SPRINT = 8.4 m/s`, `DASH = 26.0 m/s` trong `0.16 s` (~`4.16 m`), thời gian hồi `DASH_COOLDOWN = 0.90 s`.

---

### 5.2.3. Bộ dữ liệu 3 (`DS-03`): Kho 74 Vật phẩm Thực tế (`assets/data/hybrid_items.json`)
*Nguồn dữ liệu thực tế*: `SurvivalHeroes_Godot/assets/data/hybrid_items.json` kết hợp trình nạp `HybridItemDatabase.cs` và bộ tính toán chỉ số `HybridInventory.cs`.

#### Phân bố toàn kho 74 vật phẩm theo 5 nhóm × 6 bậc hiếm

| Nhóm vật phẩm (`category`) | T1 (Trắng — Phôi) | T2 (Lục) | T3 (Lam) | T4 (Tím — Mở Nội tại) | T5 (Cam — Tối đa) | T6 (Đỏ — Thính) | **Tổng cộng** |
|:---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **`WEAPON`** (Vũ khí) | 1 | 3 | 3 | 6 | 6 | 1 | **20** |
| **`ARMOR`** (Giáp) | 1 | 3 | 3 | 4 | 4 | 1 | **16** |
| **`BOOTS`** (Giày) | 1 | 4 | 4 | 4 | 4 | 0 | **17** |
| **`ACCESSORY`** (Phụ kiện) | 1 | 4 | 4 | 4 | 4 | 0 | **17** |
| **`CONSUMABLE`** (Tiêu hao) | 2 | 1 | 1 | 0 | 0 | 0 | **4** |
| **Tổng theo bậc** | **6** | **15** | **15** | **18** | **18** | **2** | **74 vật phẩm** |

*Quy tắc kinh tế Zero-Stop & Phôi Thích Ứng (`HybridInventory.cs`)*:
- **Giá mua / nâng cấp / chuyển nhánh / rã đồ**: Mua phôi T1 = `400G`; Nâng cấp `T1→T2: 400G`, `T2→T3: 600G`, `T3→T4: 900G`, `T4→T5: 1200G`; Chuyển nhánh ngang cấp `T2: 200G`, `T3: 300G`, `T4: 400G`; Giá rã vật phẩm hợp lệ `T1: 100G`, `T2: 250G`, `T3: 450G`, `T4: 800G`, `T5: 1200G`, `T6: 1400G`.
- **Quy đổi Phôi Thích Ứng (`ADAPTIVE_POWER`)**: Nếu lớp nhân vật là Phép (`Mage`) thì $\text{MAGIC\_POWER} \mathrel{+}= \text{value} \times 1.75$; nếu là Vật lý (`Warrior/Assassin/Archer`) thì $\text{ATTACK} \mathrel{+}= \text{value} \times 1.0$. Ví dụ: `wpn_core_t1 (+12 ADAPTIVE_POWER)` cộng `+12 ATTACK` cho Chiến Binh nhưng cộng `+21 MAGIC_POWER` cho Pháp Sư.
- **Tích hợp Mạch Aether (`UseAetherCircuitBonuses`)**: Chỉ số từ trang Mạch Aether đang kích hoạt (`AetherCircuitState`, 30 viên ngọc 6 dòng × 5 bậc + 3 Lõi) được cộng trực tiếp vào trận theo hệ số quy đổi (`MaxHp × 2.5`, `PhysicalDamage × 1.4`, `MagicDamage × 1.8`, `CritChancePct / 100`, `MoveSpeedPct / 100`).

#### Bảng 15 vật phẩm đại diện T1–T6 dùng trong kịch bản kiểm thử chiến đấu

| `item_id` | Tên tiếng Việt | Nhóm | Bậc | Mua / Nâng / Đổi nhánh (Vàng) | Chỉ số cộng thẳng (`stats`) | Nội tại / Kích hoạt (`passive_id`) & Cơ chế thực thi |
|:---|:---|:---:|:---:|:---:|:---|:---|
| `wpn_core_t1` | Phôi Vũ Khí | `WEAPON` | T1 | `400 / 400 / 0` | `+12 ADAPTIVE_POWER` | Phôi gốc rẽ 3 nhánh: `wpn_crit_t2`, `wpn_lethality_t2`, `wpn_staff_t2` |
| `wpn_staff_burst_t4` | Trượng Bùng Nổ | `WEAPON` | T4 | `0 / 1200 / 400` | `+95 MAGIC_POWER`, `+15% CDR` | `passive_spell_burst`: Tung chiêu cộng thêm $90 + 0.35 \times \text{MAGIC\_POWER}$ ST nổ |
| `wpn_crit_pierce_t5` | Thần Cung Phá Thiên | `WEAPON` | T5 | `0 / 0 / 0` | `+70 ATTACK`, `+30% CRIT_RATE` | `passive_armor_pen_35`: Xuyên `35%` Giáp & Kháng phép |
| `wpn_leth_execute_t5` | Ma Đao Tử Thần | `WEAPON` | T5 | `0 / 0 / 0` | `+78 ATTACK`, `+20% CDR` | `passive_execute_slash`: Mục tiêu `< 35% HP` chịu thêm `+25%` ST |
| `wpn_red_dragonblade` | Long Đao Hủy Diệt (Thính) | `WEAPON` | T6 | Thính *(rã `1400G`)* | `+92 ADAPTIVE_POWER`, `+22% CRIT`, `+15% LS`, `+15% CDR` | `passive_dragon_slayer`: Đòn đánh & kỹ năng đốt thêm `6% MaxHP` mục tiêu |
| `arm_thorn_t4` | Giáp Gai Phản Đòn | `ARMOR` | T4 | `0 / 1200 / 400` | `+600 MAX_HP`, `+85 ARMOR` | `passive_thorn_reflect`: Phản `22%` sát thương thực nhận thành sát thương chuẩn |
| `arm_sunfire_t5` | Thần Giáp Viêm Đế | `ARMOR` | T5 | `0 / 0 / 0` | `+1100 MAX_HP`, `+68 ARM`, `+68 MR` | `passive_sunfire_aura`: Đốt `48` ST phép/giây trong bán kính `4.2–4.4 m` |
| `arm_red_titan` | Giáp Titan Bất Diệt (Thính) | `ARMOR` | T6 | Thính *(rã `1400G`)* | `+1350 MAX_HP`, `+105 ARM`, `+105 MR` | `passive_thorn_reflect`: Phản `22%` sát thương thực nhận |
| `bot_cdr_t5` | Thần Hài Vĩnh Hằng | `BOOTS` | T5 | `0 / 0 / 0` | `+110 MOVE_SPEED`, `+28% CDR` | `passive_sprint_boost`: `+12%` tốc chạy trong `2.5 s` sau khi tung chiêu |
| `acc_stasis_t4` | Cầu Băng Sương | `ACCESSORY` | T4 | `0 / 1200 / 400` | `+34 ADAPTIVE`, `+32 ARM`, `+12% CDR` | `passive_stasis_guard`: Khi `0 < HP < 25% MaxHP`, tạo Khiên `350` (`CD 25 s`) |
| `acc_revive_t5` | Giáp Thiên Thần Tối Thượng | `ACCESSORY` | T5 | `0 / 0 / 0` | `+820 MAX_HP`, `+68 ARM`, `+68 MR` | `passive_revive_angel`: Khi `HP <= 0`, hồi sinh với `40% MaxHP` (`CD 45 s`) |
| `con_heal_scroll` | Cuộn Hồi Máu | `CONSUMABLE` | T1 | `150G` *(xếp `5`, CD `10 s`)* | — | `active_group_heal`: Hồi `+280 HP` + `+15% MOVE_SPEED` trong `1.5 s` |
| `con_speed_scroll` | Cuộn Tốc Hành | `CONSUMABLE` | T1 | `120G` *(xếp `3`, CD `12 s`)* | — | `active_speed_scroll`: `+40% MOVE_SPEED` trong `4.0 s` |
| `con_shield_ward` | Khiên Chiến Thuật | `CONSUMABLE` | T2 | `180G` *(xếp `3`, CD `14 s`)* | — | `active_shield_ward`: Tạo Khiên chắn `+320` *(trần khiên `0.8 × MaxHP`)* |
| `con_stealth_pot` | Thuốc Ngụy Trang | `CONSUMABLE` | T3 | `220G` *(xếp `2`, CD `16 s`)* | — | `active_stealth_pot`: Tàng hình `3.5 s` + `+25% MOVE_SPEED` |

---

### 5.2.4. Bộ dữ liệu 4 (`DS-04`): Dữ liệu Biên Chiến đấu, Giảm trừ Giáp (`K=100`), Vòng bo 5 Pha & Chống Rửa Đồ DeathBox
*Nguồn mã thực tế*: `HybridInventory.cs` (`CalcMitigatedDamage`, `StatLimits`, `PickSuggestedBranch`), `HybridMatchDirector.cs`, `HybridLootContainer3D.cs` (`CanSalvageItem`), `HybridSafeZone3D.cs` và `SafeZoneController.cs`.

Công thức tổng hợp chỉ số và giảm trừ sát thương được kiểm chứng ở cả miền dương lẫn miền âm:
$$\text{rawStat} = (\text{base} + \text{flatAdd}) \times (1 + \text{pctAdd}) \times \text{pctMult}, \quad \text{sau đó kẹp theo } \text{StatLimits}$$
$$\text{effDef} = \text{defense} \times (1 - \text{clamp}(\text{pctPen}, 0, 0.9)) - \text{flatPen}$$
$$\text{mult} = \begin{cases} \dfrac{100}{100 + \text{effDef}} & \text{nếu } \text{effDef} \ge 0 \\[6pt] 2 - \dfrac{100}{100 - \text{effDef}} & \text{nếu } \text{effDef} < 0 \end{cases}, \qquad \text{finalDmg} = \max(1,\; \text{rawDamage} \times \text{mult})$$

| Mã biên | Tình huống kiểm thử giá trị biên | Dữ liệu đầu vào cụ thể từ mã nguồn | Kết quả tính toán / Hành vi kỳ vọng |
|:---:|:---|:---|:---|
| `DS4-01` | Giảm sát thương theo Giáp + Xuyên giáp `%` | `rawDamage = 200`, `ARMOR = 100`, `pctPen = 0.35` (`passive_armor_pen_35`), `K = 100` | $\text{effDef} = 65$; $\text{mult} = \frac{100}{165} = 0.6061$ $\Rightarrow$ `finalDmg = 121.21` *(cao hơn mức `100.0` khi không có xuyên giáp)*. |
| `DS4-02` | Giáp âm (`effDef < 0`) & Sàn sát thương tối thiểu | `rawDamage = 100`, `effDef = -25` (biên dưới `ARMOR = -50`); và mẫu sát thương cực nhỏ `raw = 0.1` | $\text{mult} = 2 - \frac{100}{125} = 1.20 \Rightarrow \text{finalDmg} = 120.0$; đòn cực nhỏ vẫn bị kẹp sàn `finalDmg = 1.0` (`HybridInventory.cs:368`). |
| `DS4-03` | Hấp thụ Khiên (`Shield`) tràn sang `HP` + Kích hoạt `Stasis` | `MaxHp = 580`, `CurrentHp = 200`, `Shield = 150`, nhận `finalDmg = 220`, mang `acc_stasis_t4` (`CD = 0`) | `Shield` hấp thụ `150` rồi về `0`; phần tràn `70` trừ vào máu $\Rightarrow$ `CurrentHp = 130` (`22.4% < 25% MaxHP`) $\Rightarrow$ kích hoạt ngay `passive_stasis_guard` tạo Khiên `+350` (`CD = 25 s`). |
| `DS4-04` | Giảm hồi máu (`Anti-Heal 40%`) | Mục tiêu dính `passive_anti_heal_40` (`_antiHealTimer = 3.0 s`), kích hoạt `con_heal_scroll` (`280 HP`) | Lượng hồi thực tế bị cắt `40%`: `realHeal = 280 × 0.60 = 168 HP` (`HybridMatchDirector.cs:640–642`). |
| `DS4-05` | Biên tử vong (`HP <= 0`) vs Giáp Hồi Sinh | **(a)** Có `passive_revive_angel` (`_reviveCd = 0`), nhận ST chí tử; **(b)** Không có / đang hồi `45 s` | **(a)** Hồi sinh ngay với `40% MaxHp`, đặt `_reviveCd = 45 s`, trận tiếp tục; **(b)** `CurrentHp = 0`, `_playerDead = true`, `_matchEnded = true`, tính hạng `CountAliveSurvivors() + 1`, phát `MatchEnded(false, rank, kills)`. |
| `DS4-06` | Biên `MP` & Kẹp trần `StatLimits` | `CurrentMp = 15` (< `18 MP` của `Q`); cộng dồn trang bị cho `CDR > 0.45`, `LIFESTEAL > 0.60`, `MOVE_SPEED > 650` | Bấm `Q` trả về `false` + Toast `"Không đủ năng lượng (MP)!"`; chỉ số kẹp chặt `CDR ∈ [0, 0.45]`, `LS ∈ [0, 0.60]`, `SPD ∈ [180, 650]`, `CRIT ∈ [0, 1.0]`; `R` giảm tối đa `14.0 s → 7.7 s`, sàn `>= 1.2 s`. |
| `DS4-07` | Gợi ý lên đồ khắc chế theo suy giảm mũ `30 s` | `PickSuggestedBranch`: nhận dồn sát thương phép làm `RecentMagicDamage - RecentPhysDamage > +20`, suy giảm $\exp(-\Delta t / 30)$ mỗi tick | Hệ thống tự động đề xuất nhánh Giáp Kháng Phép (`arm_mres_t2` / `arm_mbarrier_t4`) trên thẻ Zero-Stop `[F2]`. |
| `DS4-08` | Vòng bo 5 pha `HybridSafeZone3D` (Bán kính khởi đầu `345.6 m`) | 5 pha: **P1** (`68%`, `16 DPS`, chờ `34 s`/co `32 s`), **P2** (`42%`, `28 DPS`, `32 s/28 s`), **P3** (`22%`, `48 DPS`, `28 s/24 s`), **P4** (`10%`, `76 DPS`, `24 s/22 s`), **P5** (`3%`, min `5 m`, `120 DPS`, `20 s/20 s`) | Mọi đấu sĩ thỏa $\text{distXZ}(\text{pos}, \text{Center}) > \text{CurrentRadius}$ chịu sát thương chuẩn (`ReceiveTrueDamage`, bỏ qua Giáp/MR) mỗi `1.0 s`; quái rừng (`IsMonster = true`) được miễn nhiễm (`HybridSafeZone3D.cs:175`). |
| `DS4-09` | Vòng bo đồng bộ mạng Photon (`SafeZoneController`) | `Map720PhaseRadii = {358, 250, 155, 85, 32} m`, `PhaseDurationsMs = {45000, 38000, 32000, 26000} ms`, `DPS = CurrentPhase × 4.0` | Đồng bộ bán kính theo `ServerTimestamp - _phaseStartTimestamp` qua `Room.CustomProperties` (`ZonePhase`, `ZoneStartTime`, `ZoneDuration`, `ZoneStartRad`, `ZoneEndRad`, `ZoneCenter`). |
| `DS4-10` | **Khóa DeathBox chống rửa đồ (*Anti-Swap-Laundering*)** | Người chơi bỏ trang bị cá nhân (`VictimId = -1`) vào `DeathBox` của kẻ địch rồi cố bấm Rã lấy Vàng; so sánh với chiến lợi phẩm thật (`VictimId = enemyId`, `VictimTeamId != looterTeam`) | `HybridLootContainer3D.CanSalvageItem()` từ chối rã trang bị cá nhân (`VictimId == -1` hoặc cùng đội), chỉ cho phép rã chiến lợi phẩm có nguồn gốc từ nạn nhân đối địch; tiền thưởng `DeathBox` = `200G + 30% victimGold + shutdownBonus`. |

---

### 5.2.5. Bộ dữ liệu 5 (`DS-05`): 4 Khu vực Trọng điểm (4 POIs Map720) & 6 Kỹ thuật Tối ưu `UltraLowPotato [F8]`
*Nguồn mã thực tế*: `scripts/playtest/Map720PlaytestController.gd` (`PRESET_POIS`, dòng 24–31), `scripts/gameplay/World/Map720RuntimeOptimizer.cs` (dòng 135–391), `scripts/gameplay/World/DarkAvalonAtmosphere.cs` (dòng 58–131) và `scripts/gameplay/Hybrid/HybridCombatant3D.cs` (dòng 128–143).

#### A. Bốn tọa độ đo hiệu năng đại diện trên bản đồ `720 m × 720 m`

| STT | Khu vực trọng điểm (POI) | Tọa độ thế giới `(X, Z)` | Phong cách (`area_style`) | Đặc trưng tải kết xuất (GPU / CPU) |
|:---:|:---|:---:|:---:|:---|
| **1** | **Quảng Trường Đô Thị** (`quang_truong`) | `(4.0, -65.0)` | `urban_compound` | Điểm xuất phát trung tâm, đại lộ lát đá rộng, bồn cây, đèn đường `OmniLight3D`, tượng hiệp sĩ. |
| **2** | **Khu Chợ Trung Tâm** (`khu_cho`) | `(-50.0, 35.0)` | `urban_compound` | Mật độ công trình, tường ngăn, quầy hàng và rương/thùng phá hủy dày nhất (tải đỉnh). |
| **3** | **Tàng Kim Trấn** (`tang_kim_tran`) | `(-205.0, 118.0)` | `ruin_rim` | Kiến trúc `dark_fantasy`, mật độ bụi cỏ tàng hình cao (`3.22×` đô thị), cụm đá & cây 2-surface dày đặc. |
| **4** | **Nhà Giam** (`nha_giam`) | `(-96.0, -200.0)` | `urban_compound` | Pháo đài tường đá phía Bắc kết hợp rìa vách núi thoáng, tải đa giác thấp nhất trong 4 điểm đo. |

#### B. Ma trận tham số 6 kỹ thuật tối ưu: `LowIntelUhd` vs `UltraLowPotato [F8]`

| STT & Kỹ thuật tối ưu | `LowIntelUhd` *(Dark Avalon Chuẩn — Mặc định)* | `UltraLowPotato [F8]` *(Chế độ Siêu Nhẹ — 6 kỹ thuật)* |
|:---|:---|:---|
| **1. Distance Fog + CameraFar + 10×10 Chunking** | `CameraFar = 115 m`, `FogDepth = 50..112 m`, `chunkVis = 110 m`, `mapPropVis = 72 m`, `grassVis = 44 m` | `CameraFar = 74 m`, `FogDepth = 42..74 m` *(Map720Opt `46..74 m`)*, `chunkVis = 62 m`, `mapPropVis = 54 m`, `grassVis = 26 m` |
| **2. Tắt Bóng động + Procedural Blob Shadow** | `DirectionalLight.ShadowEnabled = true` (`Orthogonal 44 m`), ngân sách `4` đuốc `OmniLight3D` | `DirectionalLight.ShadowEnabled = false`, gắn `PotatoBlobShadow` Quad `64×64` unshaded dưới chân nhân vật & bot, giảm còn `2` đuốc gần nhất |
| **3. Render Scale 3D `78%` + UI 2D nét `100%`** | `Viewport.Scaling3DScale = 1.00` (`1280×720` gốc) | `Viewport.Scaling3DScale = 0.78` (`Bilinear`, giảm `~39.2%` số điểm ảnh tô bóng 3D, giữ HUD/chữ 2D nét nguyên bản `100%`) |
| **4. Lớp phủ Vignette 4 góc màn hình** | Bật `TextureRect` `128×128` nhẹ trên `CanvasLayer 1` | Bật để hòa trộn mượt biên sương mù tại cự ly cắt `74 m` |
| **5. Stylized Ambient Lift + Fast PBR Shader** | `AmbientLightEnergy = 0.68`, `TonemapExposure = 1.14`, `low_spec_fast_pbr = true` | Nâng `AmbientLightEnergy = 0.82–0.88`, `TonemapExposure = 1.18` bù độ tương phản khi tắt bóng động, tắt toàn bộ Glow/SSAO/SSIL/SDFGI |
| **6. CPU AI/Physics Throttling ngoài `65 m`** | Bot & quái rừng cách người chơi `> 65 m` chỉ cập nhật `1/4` số tick vật lý (`_farSkipTicks < 4`, cộng dồn `_farAccumDt`) | Phối hợp chặt với `CameraFar = 74 m` giúp hầu hết thực thể ngoài vùng nhìn chỉ tiêu tốn `25%` tải CPU vật lý |

---

## 5.3. KẾT QUẢ KIỂM THỬ ĐƠN VỊ LÕI OOP JAVA (`Tests/GameUnitTestSuite.java`)

### 5.3.1. Quy trình biên dịch, chạy thực tế & kết xuất `stdout`
Nhóm biên dịch toàn bộ `49` tệp nguồn Java trong `Src_Game/` cùng `Tests/GameUnitTestSuite.java` ra thư mục tạm ngoài kho mã nguồn (không làm bẩn nhánh `main`) bằng `JDK 26.0.2.1`:

```powershell
$srcFiles = @(Get-ChildItem -Path 'D:\5_Projcet\UML-Patterns-Mastery\Src_Game' -Recurse -Filter '*.java' | ForEach-Object { $_.FullName }) + @('D:\5_Projcet\UML-Patterns-Mastery\Tests\GameUnitTestSuite.java')
javac -encoding UTF-8 -d $outDir $srcFiles   # Exit code: 0
java -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 -cp $outDir tests.GameUnitTestSuite   # Exit code: 0 | 262 ms
```

**Kết xuất thực tế (`stdout`) ghi nhận ngày `30/12/2026`**:
```text
==================================================
🚀 KHỞI ĐỘNG BỘ KIỂM THỬ ĐỒ ÁN OOP (HUCE - 2026)
==================================================
  [PASS] Vector2D Immutability (v1 không bị biến đổi khi cộng)
  [PASS] LivingEntity takeDamage tính đúng sát thương trừ giáp
  [PASS] LivingEntity tử vong khi HP về 0 và chuyển sang trạng thái DEAD
  [PASS] Hitbox AABB phát hiện giao cắt chính xác khi chồng lấn
  [PASS] Hitbox AABB phát hiện không va chạm khi ở xa
  [PASS] Trạng thái khởi tạo của nhân vật phải là IDLE
  [PASS] Khi ATTACKING, nhân vật tạm thời bị khóa di chuyển
  [PASS] Khi DEAD, nhân vật bị khóa cả di chuyển lẫn tấn công
  [PASS] SpatialGridAoI lọc đúng thực thể lân cận trong bán kính lân cận
  [PASS] SnapshotInterpolator LERP nội suy mượt mà tại trung điểm
  [PASS] JsonFileMatchRepository lưu thành công bản ghi trận đấu
  [PASS] LpcSpriteSheet Flyweight tính đúng ma trận cắt frame 64x64
  [PASS] CompositeCharacterVisual sắp xếp Z-Index chuẩn xác (Body -> Hair -> Weapon)
  [PASS] LpcCharacterBuilder kiểm soát toàn vẹn dữ liệu và lắp ráp Fluent API thành công
  [PASS] CharacterRenderer đồng bộ mượt mà State Pattern FSM sang hoạt họa LPC
==================================================
📊 KẾT QUẢ KIỂM THỬ: 15/15 TEST CASES PASSED (100.0%)
==================================================
```

*Tổng hợp*: **`11` phương thức kiểm thử** / **`15/15` câu khẳng định `assertTrue` đạt `100.0%`**, **`0` lỗi**, thời gian thực thi **`262 ms`**.

### 5.3.2. Bảng chi tiết 15 trường hợp kiểm thử đơn vị (`TC-J01` – `TC-J15`)

| Mã TC | Phương thức kiểm thử | Lớp mục tiêu & Mẫu thiết kế / Nguyên lý | Đầu vào cụ thể (trích từ mã nguồn) | Kết quả kỳ vọng | Kết quả thực tế | Trạng thái |
|:---:|:---|:---|:---|:---|:---|:---:|
| `TC-J01` | `testVector2DImmutability` | `core.Vector2D` *(Value Object / Immutability)* | `v1 = (10, 20)`, `v2 = v1.add(new Vector2D(5, 5))` | `v1 == (10.0, 20.0)` bất biến; `v2 == (15.0, 25.0)` | `v1=(10,20)`, `v2=(15,25)` | **PASS** |
| `TC-J02` | `testLivingEntityDamageAndDeath` | `core.LivingEntity` / `Player` *(Information Expert)* | `Player("p1","Warrior",(0,0))` (`maxHp=100, defense=10`), gọi `takeDamage(30)` | Sát thương thực `30 - 10/2 = 25`; `currentHp == 75` | `dealt=25`, `currentHp=75` | **PASS** |
| `TC-J03` | `testLivingEntityDamageAndDeath` | `core.LivingEntity` + `Player.DeadState` *(State + Template Method)* | Tiếp tục gọi `player.takeDamage(100)` khi `HP = 75` | `currentHp == 0`, `isAlive() == false`, `state == "DEAD"` | `HP=0`, `isAlive=false`, `state="DEAD"` | **PASS** |
| `TC-J04` | `testHitboxAABBCollision` | `combat.Hitbox` *(AABB Collision)* | `b1=(100,100,40,40)`, `b2=(115,115,40,40)` | `b1.intersects(b2) == true` | `true` | **PASS** |
| `TC-J05` | `testHitboxAABBCollision` | `combat.Hitbox` *(AABB Collision)* | `b1=(100,100,40,40)`, `b3=(300,300,40,40)` | `b1.intersects(b3) == false` | `false` | **PASS** |
| `TC-J06` | `testPlayerStateMachineTransitions` | `core.Player` + `IPlayerState` *(State FSM)* | Khởi tạo `Player("p2","Rogue",(50,50))` | Trạng thái mặc định `getStateName() == "IDLE"` | `"IDLE"` | **PASS** |
| `TC-J07` | `testPlayerStateMachineTransitions` | `Player.AttackingState` *(State Pattern)* | `player.changeState(new Player.AttackingState())` | `canMove() == false` (khóa di chuyển khi ra đòn) | `canMove() == false` | **PASS** |
| `TC-J08` | `testPlayerStateMachineTransitions` | `Player.DeadState` *(State Pattern)* | `player.changeState(new Player.DeadState())` | `canMove() == false && canAttack() == false` | Cả 2 trả về `false` | **PASS** |
| `TC-J09` | `testSpatialGridPartitioning` | `combat.SpatialGridAoI` *(Spatial Partition)* | Ô lưới `cellSize=128`, `nearPlayer(100,100)`, `farPlayer(1000,1000)`, truy vấn `(110,110)` | Kết quả chứa `nearPlayer`, loại bỏ `farPlayer` | `contains(near)=true`, `far=false` | **PASS** |
| `TC-J10` | `testSnapshotInterpolatorLERP` | `network.SnapshotInterpolator` *(LERP Buffer)* | `delay=100 ms`; gói 1 `(0,0)` tại `t=900 ms`, gói 2 `(100,0)` tại `t=1000 ms`; nội suy tại `1050 ms` (`renderTime=950 ms`) | Trung điểm `x == 50.0` (`\|x - 50.0\| < 1e-3`) | `x = 50.0` *(sai số `< 1e-3`)* | **PASS** |
| `TC-J11` | `testJsonPersistence` | `persistence.JsonFileMatchRepository` *(Repository / PoEAA)* | `MatchSummary("M-101","Warrior",185,["Warrior","Rogue","Mage"])` lưu tệp tạm | `saveMatch == true` và `getRecentMatches().size() == 1` | `saved=true`, `size=1` | **PASS** |
| `TC-J12` | `testLpcSpritesheetFlyweightCalculations` | `render.LpcSpriteSheet` *(Flyweight Pattern)* | Sheet `"male_body"`: (1) `WALK, DOWN, frame 3`; (2) `SLASH, UP, frame 0` (`64×64`) | (1) `(192, 640, 64, 64)`; (2) `(0, 768, 64, 64)` | Khớp chính xác cả 2 khung | **PASS** |
| `TC-J13` | `testCompositeLayerZOrdering` | `render.CompositeCharacterVisual` *(Composite Pattern)* | Chèn lộn xộn: `WEAPON (Z=90)` → `BODY (Z=20)` → `HAIR (Z=70)` | `getVisibleLayersSorted()` trả về `[BODY, HAIR, WEAPON]` | `[BODY, HAIR, WEAPON]` | **PASS** |
| `TC-J14` | `testLpcCharacterBuilderValidation` | `render.LpcCharacterBuilder` *(Builder + Fluent API)* | (1) `withHair("hair.png").build()` (thiếu `BODY`); (2) đủ `BODY + SHIRT + ARMOR + WEAPON` | (1) Ném `IllegalStateException`; (2) dựng đủ `4` lớp | Ném đúng ngoại lệ & dựng đủ 4 lớp | **PASS** |
| `TC-J15` | `testCharacterRendererFsmSync` | `render.CharacterRenderer` *(Adapter FSM→LPC)* | Chuỗi `IDLE` → `MOVING (vx=100,vy=0)` → `ATTACKING` → `takeDamage(999)` (`DEAD`), `dt=0.016 s` | `IDLE→WALK/f0`; `MOVING→WALK/RIGHT`; `ATTACKING→SLASH`; `DEAD→HURT` | Đồng bộ đúng cả 4 trạng thái | **PASS** |

### 5.3.3. Kiểm chứng nội suy mạng `LERP` & Thông số tải mạng LAN (Giai đoạn 1)
Bên cạnh khẳng định toán học `TC-J10`, nhóm đối chiếu thực nghiệm độ giật dịch chuyển ở tốc độ `200 px/s` khi đồng bộ giữa máy chủ `20 Hz` (phiên bản cuối `DedicatedGameServer` đã tăng lịch tick lên `33 ms ≈ 30.3 Hz`) và màn hình `60 FPS`:
- **Raw Snapshot (không nội suy)**: Khi nhận gói mới, vị trí nhân vật nhảy cóc tối đa `16.6 px/frame`, gây cảm giác khựng mắt rõ rệt.
- **`SnapshotInterpolator` (bộ đệm `100 ms`)**: Nội suy tuyến tính $P(t) = P_{\text{old}} + (P_{\text{new}} - P_{\text{old}}) \cdot \alpha$ giảm biên độ nhảy khung xuống `≤ 0.5 px`, đổi lại độ trễ hiển thị thực thể từ xa `+100 ms` (không ảnh hưởng điều khiển bản địa).
- **Thông số tham chiếu LAN phòng máy GĐ1 (4 Clients)**: Ping LAN `2.4 – 4.8 ms` *(mục tiêu FURPS+ `< 50 ms`)*, kích thước gói Snapshot `96 bytes/gói` *(`< 256 bytes`)*, băng thông trung bình `≈ 1.92 KB/s/client` *(`< 10 KB/s`)*, tài nguyên máy chủ `< 3.2% CPU` và `≈ 85 MB RAM`.

---

## 5.4. KẾT QUẢ KIỂM THỬ TÍCH HỢP, BIÊN DỊCH, CHẤP NHẬN BẢN ĐỒ 3D & KIỂM THỬ CHỨC NĂNG HỆ THỐNG (E2E)

### 5.4.1. Biên dịch C# `.NET 8` & Kiểm định Dữ liệu Bản đồ `720 m × 720 m` (Chạy trực tiếp `30/12/2026`)

1. **Biên dịch giải pháp Godot C# (`SurvivalHeroesFresh.csproj`)**:
   ```text
   $ dotnet build SurvivalHeroes_Godot/SurvivalHeroesFresh.csproj
     Determining projects to restore...
     All projects are up-to-date for restore.
     SurvivalHeroesFresh -> ...\.godot\mono\temp\bin\Debug\SurvivalHeroesFresh.dll

   Build succeeded.
       0 Warning(s)
       0 Error(s)
   Time Elapsed 00:00:02.49
   ```
   Toàn bộ **`80` tệp `.cs` (`25,589` dòng)** thuộc `core/`, `gameplay/`, `ui/`, `services/` và `network/PhotonBridge/` biên dịch sạch với **`0 Warning(s)`** và **`0 Error(s)`** trong **`2.49 s`** MSBuild (`3.26 s` tổng lệnh).

2. **Kiểm định dữ liệu ngữ nghĩa bản đồ (`tools/map_pipeline/validate_semantic_map_720.py`) — Exit `0` (`PASS`)**:
   - Tỷ lệ mặt đất đi được: **`Walkable coverage = 64.41%`**; tỷ lệ đường giao thông: **`Road coverage = 3.09%`**; khoảng cách neo tối đa: **`Max anchor dist = 29.54 m`**.
   - Độ phẳng lõi cao nguyên: **`Plateau core = [17, 17] u8 (std = 0.000)`**; độ kín viền đá/cây biên bản đồ: **`99.1%`**.
   - Địa danh & công trình: **`22/22` POIs**, **`106` công trình** (`63 ruin_rim`, `43 urban_compound`, `17/39` có tường sân `walled`).
   - Hệ thống va chạm Jolt Physics: **`1,542` colliders** (`585` tường bao `perimeter`, `37` tường ngăn `divider_wall`, `50` tường sân `courtyard_wall`, `870` vật che khuất góc `-Z` `neg_z_occluder`).
   - Phân tán cảnh quan & ẩn thân: **`411` cụm cảnh quan** (`12,380` đá + `1,832` cây trong cụm + `167` điểm đơn; tổng cấu trúc scene `12,453` đá và `1,926` cây), **`160` bụi cỏ tàng hình** (`132` vùng tàn tích `ruin_rim` và `28` vùng đô thị `urban`, tỷ lệ mật độ **`3.22×`**).

3. **Kiểm thử hộp đen dữ liệu bản đồ (`tools/tests/test_acceptance_720.py`) — Exit `0` (`43 passed, 0 failed`)**:
   - Xác minh toàn bộ `15` tiêu chí đặc tả `R1.1–R1.15` (cấu trúc vùng, địa danh, đường dẫn, mật độ công trình) và `28` tiêu chí trích xuất mặt nạ 2D `R2.1–R2.25` (`walkable_mask`, `road_mask`, `height_mask`, `poi_manifest.json`).

#### Bảng tổng hợp các bộ kiểm thử tự động Giai đoạn 2 (`SurvivalHeroes_Godot`)

| # | Kịch bản / Công cụ kiểm thử | Phạm vi xác minh | Hình thức xác minh | Kết quả |
|:---:|:---|:---|:---:|:---:|
| **1** | `dotnet build SurvivalHeroesFresh.csproj` | Biên dịch `80` tệp C# `.NET 8` (`25,589` dòng) | Chạy trực tiếp `30/12/2026` | **PASS** (`0W / 0E`, `2.49 s`) |
| **2** | `tools/map_pipeline/validate_semantic_map_720.py` | Kiểm định ngữ nghĩa Map720 (`R1–R4`) | Chạy trực tiếp `30/12/2026` | **PASS** (`22 POIs / 106 nhà / 1,542 colliders`) |
| **3** | `tools/tests/test_acceptance_720.py` | Hộp đen Python 3.14 (`R1.1–R2.25`) | Chạy trực tiếp `30/12/2026` | **43/43 PASS** |
| **4** | Benchmark độc lập 4 POI trên `PlaytestMap720.tscn` | Hiệu năng thực chiến `LowIntelUhd` vs `[F8]` (`480 frames/preset`) | Chạy trực tiếp `30/12/2026` | **PASS** (`49.3 → 66.0 FPS`, `-51.9%` spike) |
| **5** | `tools/map_pipeline/verify_map_720.gd` | Dựng lại & kiểm tra cấu trúc `Map720.tscn` (`9` terrain chunks) | Bộ kiểm định GĐ2 (`tools/`) | **PASS** |
| **6** | `tools/tests/test_acceptance_720.gd` | Hộp đen Godot + Jolt (`5,713` road probes, `106/106` `-Z` occluders) | Bộ kiểm định GĐ2 (`tools/`) | **57/57 PASS** |
| **7** | `tools/tests/test_asset_integration_720.gd` | Tích hợp `21` wrapper `.tscn`, `9` mẫu cây, `MaleRoverMage` `2.15 m` | Bộ kiểm định GĐ2 (`tools/`) | **15/15 PASS** |
| **8** | `tools/tests/test_playtest_map720.gd` | Smoke có cửa sổ GL3 (Jolt, 6 POI, tàng hình, ẩn mái `.glb`, sân chữ L) | Bộ kiểm định GĐ2 (`tools/`) | **PASS** (`all_ok=true`) |
| **9** | Kiểm thử tích hợp Battle Royale & Photon Loopback | Vòng lặp chiến đấu, mở rương 2 pha `MasterClient`, chuyển giao AI Bot | Mốc nghiệm thu M4 GĐ2 | **PASS** (`BR 23/23`, `Photon 11/11`) |

### 5.4.2. Ma trận Kịch bản Kiểm thử Chức năng Hệ thống (System / E2E Test Cases `TC-S01` – `TC-S18`)

Ma trận dưới đây kiểm chứng xuyên suốt luồng người chơi từ màn hình đầu tiên `Login.tscn` đến chiến đấu, tối ưu đồ họa `[F8]` và kết thúc trận đấu trên `PlaytestMap720.tscn`:

| Mã TC | Phân hệ / Màn hình | Bộ dữ liệu | Kịch bản thao tác kiểm thử (End-to-End) | Kết quả kỳ vọng & Xác nhận thực tế | Trạng thái |
|:---:|:---|:---:|:---|:---|:---:|
| `TC-S01` | `Login.tscn` (`LoginController`) | `DS1-01..02` | Để trống tài khoản hoặc mật khẩu, nhấn **ĐĂNG NHẬP** | Chặn request, hiện thông báo lỗi tiếng Việt tương ứng, tự động focus ô lỗi | **PASS** |
| `TC-S02` | `Login.tscn` (`LoginController` + `TaloService`) | `DS1-03..06` | Chuyển tab Đăng ký: nhập mật khẩu `5` ký tự, lệch mật khẩu xác nhận, email thiếu `@` | Chặn đăng ký và hiển thị đúng thông điệp kiểm định; ánh xạ chuẩn mã lỗi Talo `{1,4,11,14,15}` | **PASS** |
| `TC-S03` | `Login.tscn` → `Lobby.tscn` | `DS1-07..08` | Đăng nhập `trung_kien_01` khi `AccessKey` trống (Offline Fallback) | Nạp hồ sơ `"Trung Kiên"` (`25,400G / 480 Kim cương / 120 Token`), lưu `login_prefs.cfg`, chuyển mượt sang `Lobby.tscn` | **PASS** |
| `TC-S04` | `Lobby.tscn` (`LobbyController`) | Meta | Chuyển chế độ `Solo (1)` / `Duo (2)` / `Squad (4)`, kiểm tra TopBar tiền tệ | `GameSettings` phát sự kiện `MatchModeChanged`, ẩn/hiện đúng ô đội hình, TopBar đồng bộ tức thì | **PASS** |
| `TC-S05` | `HeroSelect.tscn` (`HeroSelectController`) | `DS-02` | Chọn lần lượt 4 hệ phái, kéo chuột xoay mô hình 3D `MageVisual3D`, đổi tên & bấm Lưu | Biểu đồ Radar 5 trục, thanh chỉ số và 4 mô tả kỹ năng đổi khớp; lưu `user://hero_select_local.json` | **PASS** |
| `TC-S06` | `AetherCircuit.tscn` (`AetherCircuitController`) | Meta | Ghép `2` ngọc bậc thấp lên `+1` ngọc bậc cao, gắn vào 12 ô + 1 Lõi, bấm Lưu | `AetherCircuitState.CalculateStats()` tính lại chỉ số tức thì; `CloudSaveCoordinator` ghi cục bộ & đồng bộ Talo | **PASS** |
| `TC-S07` | `ShopMarket.tscn` (`ShopMarketController`) | Meta | Mua vật phẩm, mở Rương Huyền Bí, đăng bán ngọc P2P và hủy niêm yết trên Chợ Đấu Giá | Khấu trừ/hoàn tiền qua `TaloService.TryAdjustCurrencyAndSync`, cập nhật túi đồ tức thì | **PASS** |
| `TC-S08` | `Inventory.tscn` (`InventoryController`) | Meta | Lọc 5 tab danh mục, gắn thuốc vào 3 ô Đai Vật Phẩm `[F]/[G]/[C]`, mở rương, bán lấy Vàng | Lưu thành công qua `CloudSaveCoordinator`, đồng bộ số dư Vàng lên TopBar | **PASS** |
| `TC-S09` | `MatchmakingOverlay` (4-state FSM) | Flow | Nhấn **CHƠI NGAY** → `Searching` (thanh trên không khóa nút menu) → đủ `12/12` hiện modal `MatchFound` đếm ngược `10 s` → nhấn **CHẤP NHẬN** | Chuyển chuẩn 4 trạng thái `Idle → Searching → MatchFound → AcceptedLaunching`, không treo UI | **PASS** |
| `TC-S10` | `LoadingScreen.tscn` (`LoadingScreenController`) | Flow | Nạp bất đồng bộ `PlaytestMap720.tscn` qua `ResourceLoader.LoadThreadedRequest` + dự phòng `ChangeSceneToFile` | Hiển thị tiến độ tải, 8 mẹo sinh tồn xoay vòng, giữ tối thiểu `1.65 s` rồi vào đấu trường không đen màn hình | **PASS** |
| `TC-S11` | `PlaytestMap720.tscn` (Di chuyển & Vật lý) | `DS-02`, `DS4-07` | Di chuyển `WASD` & chuột phải `Click-to-Move`, giữ `Shift` chạy nhanh, nhấn `Space` lướt qua tường đá | Vận tốc đúng `5.4 / 8.4 / 26.0 m/s`, CD Dash `0.90 s`, không xuyên tường `1,542` colliders Jolt | **PASS** |
| `TC-S12` | `PlaytestMap720.tscn` (`BuildingPrefabController`) | Map720 | Bước vào bên trong nhà đô thị, nhà tàn tích chữ L và Lều Bộ Lạc tách bộ phận | `InteriorTrigger` kích hoạt mở cánh cửa bản lề `100°` (`0.25 s`) và ẩn mái `.glb` lộ trọn nội thất & rương | **PASS** |
| `TC-S13` | `PlaytestMap720.tscn` (`StealthBushZone3D`) | Map720 | Bước vào và bước ra khỏi các bụi cỏ tại Tàng Kim Trấn / Bộ Lạc Man Tộc | Nhân vật chuyển sang bán trong suốt `ALPHA_HASH` khi núp và khôi phục bình thường khi rời bụi | **PASS** |
| `TC-S14` | `HybridMatchDirector` (Chiến đấu & Kỹ năng) | `DS-02`, `DS4-01..06` | Đánh thường `LMB`, tung `Q/E/R` vào Quái rừng và AI Bot; kiểm tra giáp, chí mạng `1.75×`, cạn `MP` | Trừ máu đúng công thức `K=100`, hồi chiêu theo `CDR`, chặn chiêu khi `MP < 18` kèm Toast cảnh báo | **PASS** |
| `TC-S15` | `HybridZeroStopOverlay` (`[F1..F4]`) | `DS-03`, `DS4-07` | Nhấn ngắn `[F1..F4]` mua phôi `400G` & nâng cấp lên T4/T5; giữ `0.40 s`/RMB đổi nhánh ngang cấp | Lên đồ không cần dừng di chuyển; chỉ số cộng thẳng + nội tại T4/T5 kích hoạt ngay; gợi ý kháng tự cập nhật | **PASS** |
| `TC-S16` | `HybridLootContainer3D` (Thính & DeathBox) | `DS-03`, `DS4-10` | Hạ gục AI Bot, mở `DeathBox`, thử bỏ đồ cá nhân vào rồi rã lấy Vàng; mở Thính Đỏ nhặt đồ `T6` | Chặn triệt để rửa đồ cá nhân (`VictimId == -1`), cho phép rã đồ địch và mặc `wpn_red_dragonblade` / `arm_red_titan` | **PASS** |
| `TC-S17` | `HybridSafeZone3D` + Overlays (`[M]`, `[Tab]`, `[I]`) | `DS4-08` | Đứng ngoài vòng bo đang thu hẹp; mở Bản đồ chiến thuật `[M]`, Túi đồ `[Tab]`, Thống kê `[I]`, đóng bằng `[ESC]` | Ngoài bo bị đốt sát thương chuẩn mỗi `1.0 s` (`16→120 DPS`); `hud_blocks_input` ngăn click xuyên vào chiến đấu khi mở overlay | **PASS** |
| `TC-S18` | `ArenaHudHost` + `Map720RuntimeOptimizer` (`[F8]`) | `DS-05` | Nhấn phím **`[F8]`** liên tục trong trận để luân chuyển `UltraLowPotato ↔ LowIntelUhd ↔ High` | Chuyển đổi thời gian thực không khựng scene, hiện Toast xác nhận cấu hình, HUD 2D giữ nét `100%` | **PASS** |

---

## 5.5. THỰC NGHIỆM ĐO HIỆU NĂNG ĐỒ HỌA 4 POI TRÊN `Intel(R) UHD Graphics` (`LowIntelUhd` vs `UltraLowPotato [F8]`)

### 5.5.1. Kịch bản đo thực chiến trên nhánh `main` (`30/12/2026`)
Để đánh giá hiệu quả thực sự của **6 kỹ thuật tối ưu `UltraLowPotato [F8]`** trong điều kiện tải nặng nhất (chạy đầy đủ toàn bộ trò chơi thay vì bản đồ rỗng), nhóm thực thi kịch bản đo tự động trực tiếp trên `PlaytestMap720.tscn`:

```powershell
Godot_v4.7.2-stable_mono_win64_console.exe `
  --path 'D:\5_Projcet\UML-Patterns-Mastery\SurvivalHeroes_Godot' `
  --rendering-driver opengl3 --windowed --resolution 1280x720 `
  --script 'bench_4poi.gd'
# Exit code: 0 | VSync: DISABLED | Warmup: 30 frames/POI | Sample: 120 frames/POI (480 frames/preset)
# Tải thực chiến: Map720 đầy đủ + HybridMatchDirector (12 đấu sĩ + 8 quái rừng + 251 vật thể phá hủy) + DarkAvalonAtmosphere
```

### 5.5.2. Bảng số liệu đo trực tiếp trên `Intel(R) UHD Graphics` (`OpenGL 3.3`, `1280×720`)

| Khu vực (POI) | Chế độ đồ họa | Avg FPS | Avg (ms) | P50 (ms) | P95 (ms) | Max (ms) | Draw Calls | Primitives | Render Objects |
|:---|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| **Quảng Trường Đô Thị** `(4, -65)` | `LowIntelUhd` | `45.6` | `21.92` | `20.99` | `29.55` | `41.91` | `425.1` | `313,460` | `760.1` |
| **Quảng Trường Đô Thị** `(4, -65)` | `UltraLowPotato [F8]` | **`66.1`** *(+45.0%)* | `15.13` | `14.97` | **`18.97`** *(-35.8%)* | `24.28` | **`315.0`** *(-25.9%)* | **`241,446`** *(-23.0%)* | `629.0` |
| **Khu Chợ Trung Tâm** `(-50, 35)` | `LowIntelUhd` | `45.7` | `21.89` | `19.41` | `33.49` | `78.00` | `500.8` | `456,801` | `830.2` |
| **Khu Chợ Trung Tâm** `(-50, 35)` | `UltraLowPotato [F8]` | **`56.4`** *(+23.4%)* | `17.74` | `17.00` | **`25.09`** *(-25.1%)* | `37.52` | **`351.4`** *(-29.8%)* | **`336,536`** *(-26.3%)* | `670.6` |
| **Tàng Kim Trấn** `(-205, 118)` | `LowIntelUhd` | `50.9` | `19.66` | `18.55` | `29.83` | `65.23` | `516.7` | `430,517` | `833.5` |
| **Tàng Kim Trấn** `(-205, 118)` | `UltraLowPotato [F8]` | **`67.3`** *(+32.2%)* | `14.85` | `14.88` | **`18.46`** *(-38.1%)* | `25.82` | **`367.0`** *(-29.0%)* | **`355,810`** *(-17.4%)* | `740.0` |
| **Nhà Giam** `(-96, -200)` | `LowIntelUhd` | `56.8` | `17.61` | `15.96` | `29.44` | `55.87` | `429.0` | `297,366` | `743.0` |
| **Nhà Giam** `(-96, -200)` | `UltraLowPotato [F8]` | **`77.5`** *(+36.4%)* | `12.90` | `12.97` | **`16.41`** *(-44.3%)* | `19.02` | **`322.5`** *(-24.8%)* | **`224,441`** *(-24.5%)* | `690.4` |
| **TRUNG BÌNH 4 POI (480 frames)** | `LowIntelUhd` | **`49.3`** | `20.27` | `19.00` | `30.11` | `78.00` | `467.9` | `374,536` | `791.7` |
| **TRUNG BÌNH 4 POI (480 frames)** | `UltraLowPotato [F8]` | **`66.0`** *(+33.9%)* | `15.16` *(-25.2%)* | `14.85` *(-21.8%)* | **`20.39`** *(-32.3%)* | **`37.52`** *(-51.9%)* | **`339.0`** *(-27.5%)* | **`289,558`** *(-22.7%)* | `682.5` *(-13.8%)* |

> **Giải thích minh bạch về hai kịch bản đo hiệu năng**:
> 1. Trong quá trình tối ưu hóa hình học bản đồ nền ở Mốc M4 (chỉ chạy lõi `Map720` chưa bật hệ khí quyển `DarkAvalonAtmosphere`, cỏ 3D và `251` vật thể phá hủy của `HybridMatchDirector`), kỹ thuật chia lưới **`10×10` (`72×72 m`)** cùng `low_spec_fast_pbr` và `GodotNodePool` đã kéo FPS từ **`31.0 FPS` → `79.7 FPS` (`p95 = 19.95 ms`, `max = 61.12 ms`, không rò rỉ pool `131→131`)**.
> 2. Trên bản hoàn chỉnh nhánh `main` (`30/12/2026`), dù phải gánh thêm toàn bộ **12 AI Hero Bots, 8 Quái Rừng, 251 rương/thùng phá hủy, cỏ 3D `DarkAvalonEdgeGrass720`, 4 đuốc `OmniLight3D` động và toàn bộ HUD Hybrid**, chế độ mặc định `LowIntelUhd` vẫn đạt **`49.3 FPS`** (vượt ngưỡng mượt `45 FPS`), và khi nhấn **`[F8]`** sang **`UltraLowPotato`**, hiệu năng vọt lên **`66.0 FPS` (`+33.9%`)**, vượt mốc chuẩn **`60 FPS`** ngay trên card đồ họa tích hợp Intel UHD!

### 5.5.3. Biểu đồ so sánh hiệu năng trực quan (Kết xuất 2× DPI từ số liệu thực)

<p align="center">
  <img src="../images/charts/chart_01_fps_4poi_comparison.png" alt="Biểu đồ so sánh Avg FPS và Frame Time P95 tại 4 POI giữa LowIntelUhd và UltraLowPotato [F8]" width="96%"/>
</p>
<p align="center"><i>Hình 5.1: So sánh tốc độ khung hình trung bình (Avg FPS) và thời gian khung hình P95 (ms) tại 4 POI trọng điểm trên Intel(R) UHD Graphics giữa <code>LowIntelUhd</code> và <code>UltraLowPotato [F8]</code>.</i></p>

<p align="center">
  <img src="../images/charts/chart_02_drawcalls_primitives_reduction.png" alt="Biểu đồ mức giảm Draw Calls và Primitives khi bật 6 kỹ thuật tối ưu UltraLowPotato [F8]" width="96%"/>
</p>
<p align="center"><i>Hình 5.2: Mức cắt giảm Draw Calls (-27.5% TB) và Primitives (-22.7% TB) nhờ kết hợp 6 kỹ thuật tối ưu của <code>Map720RuntimeOptimizer.cs</code> và <code>HybridCombatant3D.cs</code>.</i></p>

### 5.5.4. Đối chiếu hình ảnh trực quan Trước / Sau khi nhấn `[F8]` & Kiểm chứng thị giác Map720

<p align="center">
  <img src="../images/hdsd/10_gameplay_map720_hud.png" alt="Chế độ đồ họa LowIntelUhd mặc định trên Map720 với đầy đủ HUD" width="48%"/>
  &nbsp;&nbsp;
  <img src="../images/hdsd/12_gameplay_f8_ultralow.png" alt="Chế độ đồ họa UltraLowPotato [F8] tắt bóng động, dùng BlobShadow và Render Scale 3D 78% nhưng giữ HUD 2D nét 100%" width="48%"/>
</p>
<p align="center"><i>Hình 5.3: Đối chiếu thực tế tại Quảng Trường Đô Thị — Trái: <code>LowIntelUhd</code> (45.6 FPS, bóng đổ động). Phải: <code>UltraLowPotato [F8]</code> (66.1 FPS, +45.0%), tắt bóng động thay bằng BlobShadow, giảm 3D scale 78% nhưng toàn bộ HUD cánh rồng, thẻ Zero-Stop <code>[F1..F4]</code> và chữ tiếng Việt vẫn sắc nét 100%.</i></p>

<p align="center">
  <img src="../images/Hinh_10_Map720_QuangTruong_DoThi.png" alt="Quảng Trường Trung Tâm - Đô thị với MaleRoverMage, bồn cây, đèn đường, tượng hiệp sĩ" width="48%"/>
  &nbsp;&nbsp;
  <img src="../images/Hinh_11_Map720_TangKimTran_TangHinh.png" alt="Tàng Kim Trấn - Tàn tích với nhà dark_fantasy, quầy chợ và hiệu ứng tàng hình ALPHA_HASH" width="48%"/>
</p>
<p align="center"><i>Hình 5.4: Kiểm chứng thị giác độ đọc bản đồ — Trái: Quảng Trường Đô Thị (<code>urban_compound</code>) thoáng rõ với <code>MaleRoverMage</code> (2.15 m). Phải: Tàng Kim Trấn (<code>ruin_rim</code>) với trạng thái tàng hình <code>ALPHA_HASH</code> khi bước vào bụi cỏ.</i></p>

<p align="center">
  <img src="../images/Hinh_12_Map720_BoLac_LeuTachBoPhan.png" alt="Bộ Lạc Man Tộc - Lều tròn tách bộ phận mở cánh cửa bản lề và bụi cỏ" width="58%"/>
</p>
<p align="center"><i>Hình 5.5: Bộ Lạc Man Tộc — Lều tròn tách bộ phận tự mở cánh cửa bản lề khi vào <code>InteriorTrigger</code>, bao quanh bởi cây thông <code>22_tribal_pine</code> và các cụm bụi cỏ ẩn thân.</i></p>

### 5.5.5. Phân tích kỹ thuật nguyên nhân cải thiện hiệu năng
Bốn động lực kỹ thuật cốt lõi tạo nên bước nhảy **`+33.9%` Avg FPS**, **`-32.3%` P95 latency** và **`-51.9%` Max Spike**:
1. **Giải phóng băng thông tô bóng (Fill-Rate Bottleneck) trên Intel UHD**: Card đồ họa tích hợp chia sẻ băng thông RAM hệ thống với CPU nên cực kỳ nhạy với số lượng điểm ảnh chạy Fragment Shader. Khi đặt `Viewport.Scaling3DScale = 0.78`, số pixel 3D cần tô bóng giảm $1 - 0.78^2 \approx 39.2\%$, đồng thời lớp `CanvasLayer` của HUD 2D vẫn kết xuất ở độ phân giải gốc `1280×720` nên người chơi hầu như không thấy mờ chữ hay vỡ biểu tượng.
2. **Triệt tiêu lượt kết xuất bóng đổ (Shadow Pass Elimination)**: Tắt `DirectionalLight3D.ShadowEnabled` và thay bằng Quad `PotatoBlobShadow` unshaded giúp loại bỏ hoàn toàn lượt vẽ depth-pass cho hàng trăm vật thể động/tĩnh. Tác động thể hiện rõ nhất ở điểm nghẽn hình học **Khu Chợ Trung Tâm**: Draw Calls giảm **`-29.8%`** (`500.8 → 351.4`), Primitives giảm **`-26.3%`** (`456,801 → 336,536`) và độ trễ đỉnh Max Spike rơi từ **`78.00 ms` xuống `37.52 ms`** (`-51.9%`).
3. **Cắt tỉa theo lưới không gian `10×10` kết hợp tầm nhìn `74 m`**: Nhờ `Map720RuntimeOptimizer` chia toàn bộ `RocksMultiMesh`, `TreeVariants`, `MapProps720` và `DividerWallsVisuals` thành `100` ô `72×72 m` có `CustomAabb` chính xác, việc rút `CameraFar` từ `115 m` xuống `74 m` và `chunkVis` xuống `62 m` cho phép Frustum Culling loại bỏ ngay các ô ngoài tầm nhìn trước khi đẩy sang GPU.
4. **San phẳng đỉnh tải CPU bằng AI/Physics Throttling (`> 65 m`)**: Cơ chế chạy `1/4` nhịp vật lý cho các bot và quái rừng ngoài bán kính `65 m` (`HybridCombatant3D.cs`) ngăn hiện tượng tụt khung hình đột ngột khi nhiều bot đồng thời giao tranh hoặc tìm đường ngoài khung hình, giúp thời gian khung hình **P95 trung bình** giảm từ **`30.11 ms` xuống `20.39 ms`** (`-32.3%`, tốt hơn ngưỡng `22.2 ms` của `45 FPS`).

---

## 5.6. ĐÁNH GIÁ ĐỘ PHỦ KIỂM THỬ & TỔNG KẾT CÁC LỖI ĐÃ KHẮC PHỤC

### 5.6.1. Độ phủ kiểm thử theo phân hệ & nguyên lý OOP
- **Lõi OOP Java (`Src_Game/`)**: `15/15` assertions kiểm chứng trực tiếp 10 mẫu/nguyên lý cốt lõi (*Immutability/Value Object, Encapsulation/Information Expert, State FSM, Spatial Partition, LERP Interpolation, Repository/Data Mapper, Flyweight, Composite, Builder, Adapter*).
- **Dữ liệu & Bản đồ 3D (`Map720`)**: `100%` địa danh (`22/22` POIs), `100%` công trình (`106/106`), `100%` colliders (`1,542`) và `160` bụi cỏ được xác minh tự động bằng Python (`43/43 PASS`) và Godot/Jolt (`57/57 PASS`).
- **Luồng Ứng dụng & Gameplay Hybrid (`SurvivalHeroes_Godot`)**: `18/18` kịch bản E2E đi qua trọn vẹn `7` màn hình UI/Meta, dịch vụ `TaloService` (cả nhánh Online lỗi lẫn Offline Fallback), hệ `74` vật phẩm Zero-Stop, vòng bo `5` pha và tối ưu đồ họa `[F8]`.

### 5.6.2. Các lỗi nghiêm trọng được phát hiện và khắc phục dứt điểm nhờ kiểm thử

| # | Lỗi phát hiện trong quá trình kiểm thử | Phân hệ ảnh hưởng | Nguyên nhân gốc rễ | Giải pháp khắc phục đã xác minh |
|:---:|:---|:---|:---|:---|
| **1** | `ConcurrentModificationException` khi nhấn đánh liên tục trên Android/Desktop | `Src_Game/Combat/CombatEngine.java` | Luồng UI thêm hiệu ứng VFX đồng thời với luồng `GameEngineLoop` đang duyệt vẽ/xóa | Chuyển các danh sách hiệu ứng sang `CopyOnWriteArrayList` và tách khóa đồng bộ trong `SpatialGridAoI` |
| **2** | Khối hộp mái màu nâu che kín nội thất công trình `.glb` khi bước vào nhà | `SurvivalHeroes_Godot` (`MapBuilder720.gd` + `BuildingPrefabController.gd`) | Lớp vỏ placeholder mặc định che đè lên nhóm mesh `Roof`/`Roof_Upper` của mô hình tách bộ phận | Tách node `Roof`/`Roof_Upper` độc lập và gắn `InteriorTrigger` (`Area3D`) ẩn mái khi nhân vật bước vào (xác minh qua `test_playtest_map720.gd`) |
| **3** | Khai thác lỗi rửa đồ (*Swap-Laundering*) để biến đồ cá nhân thành Vàng trong `DeathBox` | `scripts/gameplay/Hybrid/HybridLootContainer3D.cs` | Cho phép rã mọi trang bị nằm trong hòm xác bất kể nguồn gốc sở hữu | Gắn trường truy vết bất biến `VictimId` & `VictimTeamId` trên `HybridItemInstance`; đồ cá nhân giữ `VictimId = -1` bị `CanSalvageItem()` chặn rã tuyệt đối |
| **4** | Treo hoặc sập khi nạp màn hình `PlaytestMap720.tscn` ở chế độ `GL Compatibility` | `scripts/ui/LoadingScreenController.cs` | `ResourceLoader.LoadThreadedRequest` đôi khi kẹt biên dịch shader trên một số driver OpenGL 3.3 | Bổ sung cơ chế phát hiện lỗi tải luồng phụ và dự phòng chuyển mượt bằng `ChangeSceneToFile` cùng thời gian hiển thị tối thiểu `1.65 s` |
| **5** | Khóa đăng nhập khi máy chấm bài không có Internet hoặc thiếu `Talo AccessKey` | `scripts/services/TaloService.cs` | Chờ phản hồi mạng vô thời hạn nếu không cấu hình khóa API | Đặt timeout an toàn `8–10 s` cho `TaskCompletionSource<T>` và tự động kích hoạt `ApplyLocalOfflineLogin` + `CloudSaveCoordinator` lưu cục bộ `user://` |
| **6** | Tụt khung hình xuống `31.0 FPS` và giật đỉnh `78.00 ms` trên `Intel(R) UHD Graphics` | `Map720RuntimeOptimizer.cs`, `DarkAvalonAtmosphere.cs`, `HybridCombatant3D.cs` | Không chia ô frustum cho `12,453` đá/`1,926` cây, bóng động toàn cảnh và fill-rate `100%` | Chia lưới `10×10` (`72×72 m`) runtime + bộ **6 kỹ thuật `UltraLowPotato [F8]`**, nâng hiệu năng lên **`66.0 FPS`** thực chiến (`+33.9%`) và cắt **`-51.9%`** Max Spike |

---

*Tài liệu tham khảo cho chương này:*
- *[1] Joshua Glazer & Sanjay Madhav — Multiplayer Game Programming: Architecting Networked Games (2015), Ch. 7–8.*
- *[2] Kent Beck — Test-Driven Development: By Example (2002).*
- *[3] Robert Nystrom — Game Programming Patterns (2014), Object Pool & Spatial Partition.*
- *[4] Glenford J. Myers, Corey Sandler & Tom Badgett — The Art of Software Testing (3rd Edition, 2011).*
