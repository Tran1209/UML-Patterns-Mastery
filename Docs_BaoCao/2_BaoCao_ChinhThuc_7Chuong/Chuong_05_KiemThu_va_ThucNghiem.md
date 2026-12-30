# PHẦN V: KIỂM THỬ PHẦN MỀM & THỰC NGHIỆM HIỆU NĂNG (JAVA + GODOT 4 INTEL UHD)

> **Môn học**: Lập trình Hướng đối tượng (OOP)  
> **Trường**: Đại học Xây dựng Hà Nội (HUCE) — Khoa Công nghệ Thông tin  
> **Nhóm sinh viên thực hiện**: Nhóm 1 (Trung Kiên · Duy Nam · Nguyễn Đức Huy · Đức Anh · Huy Hoàng)  
> **Môi trường kiểm thử thực tế**:  
> - **Giai đoạn 1 (Java Pure OOP)**: `JDK 26.0.2.1` (`javac` / `java`), thực thi trực tiếp [`Tests/GameUnitTestSuite.java`](../../Tests/GameUnitTestSuite.java).  
> - **Giai đoạn 2 (`SurvivalHeroes_Godot`)**: `Godot 4.7.2-stable Mono`, `.NET 8`, `Python 3.14.7` (`NumPy`/`SciPy`/`PIL`/`skimage`), GPU **`Intel(R) UHD Graphics` (`GL Compatibility`, OpenGL 3.3)**.

---

## 5.1. CHIẾN LƯỢC KIỂM THỬ (TEST PYRAMID 3 TẦNG)

```mermaid
flowchart TD
    subgraph PYRAMID["KIM TỰ THÁP KIỂM THỬ ĐA TẦNG (JAVA + GODOT 4)"]
        T3["TẦNG 3: THỰC NGHIỆM HIỆU NĂNG & ĐỒNG BỘ MẠNG (Đo FPS thật trên Intel UHD, LERP, 2-phase Photon, LAN 4 máy)"]
        T2["TẦNG 2: KIỂM THỬ TÍCH HỢP HỘP ĐEN (Map720 57/57, Assets 15/15, Battle Royale 23/23, Photon 11/11, Playtest)"]
        T1["TẦNG 1: UNIT TESTS & DATA VALIDATION (Java GameUnitTestSuite 15/15, Python Semantic 43/43, dotnet build 0E)"]
    end

    T1 --> T2 --> T3
```

---

## 5.2. KẾT QUẢ CHẠY THẬT BỘ UNIT TEST JAVA (`Tests/GameUnitTestSuite.java`)

Nhóm đã biên dịch và chạy trực tiếp [`Tests/GameUnitTestSuite.java`](../../Tests/GameUnitTestSuite.java) (gồm `11` phương thức kiểm thử, tổng cộng **`15` câu khẳng định `assertTrue`**):

* **Lệnh xác minh**: `javac -encoding UTF-8 ... && java tests.GameUnitTestSuite`
* **Kết quả đo trực tiếp (29/12/2026)**: **`15/15 TEST CASES PASSED (100.0%)`**, thời gian thực thi **`168 ms`** (trên `JDK 26.0.2.1`).

| STT | Assertion trong `GameUnitTestSuite.java` | Module | Kết quả |
|:---:|:---|:---:|:---:|
| 1 | `Vector2D Immutability` (v1 không bị biến đổi khi cộng) | `Core` | ✅ **PASS** |
| 2 | `LivingEntity takeDamage` tính đúng sát thương trừ giáp (`30 - 10/2 = 25`, HP `100 → 75`) | `Core` | ✅ **PASS** |
| 3 | `LivingEntity` tử vong khi `HP` về `0` và chuyển sang trạng thái `DEAD` | `Core` | ✅ **PASS** |
| 4 | `Hitbox AABB` phát hiện giao cắt chính xác khi chồng lấn | `Combat` | ✅ **PASS** |
| 5 | `Hitbox AABB` phát hiện không va chạm khi ở xa | `Combat` | ✅ **PASS** |
| 6 | Trạng thái khởi tạo của nhân vật phải là `IDLE` | `Core` | ✅ **PASS** |
| 7 | Khi `ATTACKING`, nhân vật tạm thời bị khóa di chuyển | `Core` | ✅ **PASS** |
| 8 | Khi `DEAD`, nhân vật bị khóa cả di chuyển lẫn tấn công | `Core` | ✅ **PASS** |
| 9 | `SpatialGridAoI` lọc đúng thực thể lân cận (`128px`) và loại bỏ thực thể xa | `Combat` | ✅ **PASS** |
| 10 | `SnapshotInterpolator LERP` nội suy chính xác tại trung điểm (`x = 50.0` tại `t = 50 ms`) | `Network` | ✅ **PASS** |
| 11 | `JsonFileMatchRepository` lưu thành công bản ghi trận đấu JSON | `Persistence` | ✅ **PASS** |
| 12 | `LpcSpriteSheet` Flyweight tính đúng ma trận cắt frame `64×64` (`WALK/DOWN/3`, `SLASH/UP/0`) | `Render` | ✅ **PASS** |
| 13 | `CompositeCharacterVisual` sắp xếp Z-Index chuẩn (`Body → Hair → Weapon`) | `Render` | ✅ **PASS** |
| 14 | `LpcCharacterBuilder` kiểm soát toàn vẹn (`IllegalStateException` thiếu `BODY`) & Fluent API | `Render` | ✅ **PASS** |
| 15 | `CharacterRenderer` đồng bộ mượt State Pattern FSM sang hoạt họa LPC | `Render` | ✅ **PASS** |

> *(Ghi chú đính chính minh bạch: ở các bản nháp cũ có sự lệch con số giữa `7/7`, `11/11` và `20/20`. Con số chuẩn xác trên nhánh `main` hiện tại là **`11` phương thức test / `15` assertions PASS** trong `GameUnitTestSuite.java`, cộng thêm **`10` bộ kiểm thử tự động** của Giai đoạn 2 dưới đây.)*

---

## 5.3. PHÂN TÍCH GIẢM GIẬT HÌNH MẠNG (`LERP`) & TẢI MẠNG LAN

### 5.3.1. Mô phỏng độ lệch dịch chuyển vị trí (Raw Snapshot vs `SnapshotInterpolator` LERP)
Ở tần số `20 Hz` (`50 ms/gói`), vận tốc nhân vật `200 px/s` tương ứng `10 px` mỗi tick server (~`16.6 px` khi vẽ `60 FPS` ở trường hợp nhảy gói). Khi bật bộ đệm LERP trễ `100 ms` (`2` tick `20 Hz`), vị trí kết xuất biến thiên mượt qua từng khung hình (`16.6 ms`):

```mermaid
xychart-beta
    title "So sanh do lech vi tri (px) giua Raw Snapshot va LERP Snapshot"
    x-axis ["F1", "F2", "F3", "F4 (Nhan goi)", "F5", "F6", "F7 (Nhan goi)"]
    y-axis "Do giat lech (px)" 0 --> 20
    bar [0.0, 0.0, 0.0, 16.6, 0.0, 0.0, 16.6]
    line [0.3, 0.4, 0.3, 0.5, 0.4, 0.3, 0.4]
```

| Tiêu chí | Raw Snapshot (không LERP) | `SnapshotInterpolator` (đệm `100 ms`) |
|:---|:---:|:---:|
| Độ lệch tối đa giữa các frame | `16.6 px` (nhảy cóc) | `≤ 0.5 px` (trơn tru) |
| Cảm giác mắt nhìn ở `60 FPS` | Thấy khựng rõ rệt | Mượt liên tục |
| Đánh đổi | `0 ms` trễ hiển thị | `+100 ms` trễ nội suy (bù được bằng Prediction cho bản thân) |

### 5.3.2. Ngưỡng mục tiêu & kết quả đo tải mạng LAN (Giai đoạn 1 — 4 máy trạm)

| Chỉ số hệ thống | Mục tiêu FURPS+ | Kết quả tham chiếu GĐ1 (4 Clients LAN) |
|:---|:---:|:---:|
| Tần số cập nhật Server | `20.0 Hz` | `20.0 ± 0.1 Hz` *(bản mới nâng lên lịch `33 ms ≈ 30.3 Hz`)* |
| Độ trễ truyền nhận LAN (Ping) | `< 50 ms` | `2.4 – 4.8 ms` |
| Kích thước gói tin Snapshot | `< 256 bytes` | `96 bytes / gói` |
| Băng thông / Client | `< 10 KB/s` | `≈ 1.92 KB/s` |
| CPU / RAM Server | `< 15%` / `< 200 MB` | `< 3.2%` / `≈ 85 MB` |

---

## 5.4. KIỂM THỬ TỰ ĐỘNG TOÀN DIỆN GIAI ĐOẠN 2 (`SurvivalHeroes_Godot` — `10/10` SUITES PASS)

Tất cả các bộ kiểm thử Giai đoạn 2 đã được chạy trực tiếp trên `D:\5_Projcet\SurvivalHeroes_Godot` (và kiểm tra đồng bộ lại trên bản clone `UML-Patterns-Mastery\SurvivalHeroes_Godot`):

| # | Bộ kiểm thử | Loại kiểm thử | Kết quả | Chi tiết xác minh |
|:---:|:---|:---:|:---:|:---|
| 1 | `dotnet build SurvivalHeroesFresh.csproj` | Biên dịch C# `.NET 8` | ✅ **PASS** | `0 warnings, 0 errors` |
| 2 | `tools/map_pipeline/validate_semantic_map_720.py` | Kiểm định dữ liệu Python | ✅ **PASS** | Đạt chuẩn `R1–R4` (`walkable = 64.41%`, `road = 3.09%`, `max_anchor = 29.54m`) |
| 3 | `tools/tests/test_acceptance_720.py` | Hộp đen Python 3.14 | ✅ **43/43 PASS** | `22` POI, `106` nhà (`63 ruin_rim`, `43 urban`), `1,542` colliders, `160` bụi cỏ |
| 4 | `tools/map_pipeline/verify_map_720.gd` | Dựng lại `Map720.tscn` | ✅ **PASS** | `9` terrain chunks, `12,453` đá, `1,926` cây, `106` nhà |
| 5 | `tools/tests/test_acceptance_720.gd` | Hộp đen Godot + Jolt | ✅ **57/57 PASS** | `106/106` che góc khuất `-Z`, `5,713` road probe `0` va chạm, `MainArena` vẫn chạy (`AC-9.4`) |
| 6 | `tools/tests/test_asset_integration_720.gd` | Tích hợp 3D Model | ✅ **15/15 PASS** | `21` wrapper `.tscn`, `9` mẫu cây, `4` rương vàng, `MaleRoverMage` `2.15m`, `56` preview |
| 7 | `tools/tests/test_playtest_map720.gd` | Smoke GL3 có cửa sổ | ✅ **PASS** | `all_ok=true`, di chuyển, núp bụi, ẩn/hiện mái `.glb` & sân chữ L |
| 8 | `tools/tests/test_battle_royale_720.gd` | Vòng lặp chiến đấu BR | ✅ **23/23 PASS** | Đánh/chiêu, rương/thùng/rào, quái, vòng bo, Lều Thần Bí, kiểm tra `manual_team/` |
| 9 | `tools/tests/test_photon_sync_720.gd` | Đồng bộ Photon / Loopback | ✅ **11/11 PASS** | Lobby, RPC, mở rương 2 pha, chuyển giao `MasterClient` & AI bot |
| 10 | `tools/tests/test_perf_intel_uhd_720.gd` | FPS thật trên `Intel UHD` | ✅ **11/11 PASS** | **`avg = 79.7 FPS`**, `p50 = 12.18 ms`, `p95 = 19.95 ms`, `max = 61.12 ms`, `pool = 131→131` |

*Kiểm tra chéo bản clone Git `UML-Patterns-Mastery\SurvivalHeroes_Godot`:* `dotnet build` **PASS**, `test_acceptance_720.gd` **`57/57 PASS`**, `test_battle_royale_720.gd` **`23/23 PASS`**, `test_photon_sync_720.gd` **`11/11 PASS`**.

---

## 5.5. THỰC NGHIỆM TỐI ƯU HIỆU NĂNG TRÊN `Intel(R) UHD Graphics` (`GL Compatibility`)

Một đóng góp kỹ nghệ thực tế rất lớn ở Giai đoạn 2 là hành trình tối ưu hóa bản đồ 3D `720×720m` (hơn `12,453` đá, `1,926` cây 2-surface và `106` công trình tách bộ phận) trên card đồ họa tích hợp **`Intel(R) UHD Graphics`** qua nhiều vòng đo chuẩn `test_perf_intel_uhd_720.gd`:

```mermaid
xychart-beta
    title "Tien trinh toi uu FPS trung binh tren Intel(R) UHD Graphics (GL3)"
    x-axis ["Ban dau", "Dot 1", "Dot 2", "Dot 3", "Dot 4 (10x10)", "Chot cuoi"]
    y-axis "FPS trung binh" 0 --> 90
    bar [31.0, 40.9, 54.8, 63.1, 76.6, 79.7]
    line [45.0, 45.0, 45.0, 45.0, 45.0, 45.0]
```

| Vòng đo | Kỹ thuật áp dụng chính | FPS TB *(mục tiêu `≥ 45`)* | `p95` ms *(mục tiêu `≤ 22.2`)* | `max` ms *(mục tiêu `≤ 100`)* |
|:---|:---|:---:|:---:|:---:|
| **Ban đầu** | Chưa chia ô culling, MSAA/Shadow cao, quét VFX nhàn rỗi | `31.0 FPS` | `53.95 ms` | — |
| **Đợt 1** | Tối ưu vòng lặp thực thể & culling bóng đổ | `40.9 FPS` | `35.57 ms` | `65.29 ms` |
| **Đợt 2** | `Map720RuntimeOptimizer` + `low_spec_fast_pbr` | `54.8 FPS` | `28.60 ms` | `92.63 ms` |
| **Đợt 3** | Gating `_Process` / `_PhysicsProcess` trên pool VFX | `63.1 FPS` | `23.14 ms` | `68.76 ms` |
| **Đợt 4** | Chia lưới cục bộ **`10×10` (`72×72m`)** cho đá/cây/prop/tường | `76.6 FPS` | `19.13 ms` | `64.16 ms` |
| **Chốt cuối** | Cân chỉnh `ShadowMaxDistance = 38m` & `CameraFar = 115m` | **`79.7 FPS` (+157%)** | **`19.95 ms`** | **`61.12 ms`** |

---

## 5.6. MINH CHỨNG HÌNH ẢNH THỰC TẾ TRÊN `Map720` (VISUAL VERIFICATION SHOWCASE)

Bên cạnh con số từ `10/10` bộ kiểm thử tự động, nhóm thực hiện kiểm chứng thị giác trực tiếp trên góc máy MOBA `-55°` để đảm bảo **độ đọc (Readability)**, sự tách bạch phong cách **`urban_compound` vs `ruin_rim`**, cơ chế ẩn thân bụi cỏ và mở cửa/ẩn mái công trình:

<p align="center">
  <img src="../images/Hinh_10_Map720_QuangTruong_DoThi.png" alt="Quảng Trường Trung Tâm - Đô thị với MaleRoverMage, bồn cây, đèn đường, tượng hiệp sĩ" width="48%"/>
  &nbsp;&nbsp;
  <img src="../images/Hinh_11_Map720_TangKimTran_TangHinh.png" alt="Tàng Kim Trấn - Tàn tích/Rìa với quầy chợ, nhà dark_fantasy và hiệu ứng tàng hình ALPHA_HASH trong bụi cỏ" width="48%"/>
</p>
<p align="center"><i>Trái: Quảng Trường Trung Tâm (Đô thị) — đường lát đá sạch thoáng, đèn đường, bồn cây đá, tượng hiệp sĩ và MaleRoverMage (2.15m). Phải: Tàng Kim Trấn (Tàn tích) — nhà dark_fantasy, quầy chợ và trạng thái tàng hình <code>ALPHA_HASH</code> khi bước vào bụi cỏ.</i></p>

<p align="center">
  <img src="../images/Hinh_12_Map720_BoLac_LeuTachBoPhan.png" alt="Bộ Lạc Man Tộc - Lều tròn tách bộ phận mở cánh cửa bản lề, cây thông tribal_pine và bụi cỏ" width="60%"/>
</p>
<p align="center"><i>Bộ Lạc Man Tộc (Tàn tích) — lều tròn tách bộ phận mở cửa bản lề, bao quanh bởi cây thông <code>22_tribal_pine</code> và các cụm bụi cỏ ẩn thân đúng luật MOBA.</i></p>

---

## 5.7. TỔNG KẾT CHƯƠNG KIỂM THỬ

1. **Giai đoạn 1 (`Java Pure OOP`)**: Đạt **`15/15` assertions PASS** (`168 ms`), chứng minh toàn bộ nguyên lý OOP, Value Object, FSM, Strategy, Flyweight, Builder, Composite, LERP và Data Mapper.
2. **Giai đoạn 2 (`Godot 4.7.2 + C# .NET 8`)**: Đạt **`10/10` bộ kiểm thử tự động PASS**, nâng FPS trên `Intel(R) UHD Graphics` từ **`31.0` → `79.7 FPS`** (tăng **2.57×**), không rò rỉ pool (`131→131`), không làm hồi quy scene cũ (`MainArena.tscn`, `PlaytestMap720.tscn`, `manual_team/`).

---

*Tài liệu tham khảo cho chương này:*
- *[1] Joshua Glazer & Sanjay Madhav — Multiplayer Game Programming (2015), Ch. 7.*
- *[2] Kent Beck — Test-Driven Development: By Example (2002).*
- *[3] Robert Nystrom — Game Programming Patterns (2014), Object Pool & Spatial Partition.*
