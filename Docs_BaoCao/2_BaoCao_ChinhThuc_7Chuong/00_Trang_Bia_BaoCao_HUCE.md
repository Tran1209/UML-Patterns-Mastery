# BỘ GIÁO DỤC VÀ ĐÀO TẠO
## TRƯỜNG ĐẠI HỌC XÂY DỰNG HÀ NỘI (HUCE)
### KHOA CÔNG NGHỆ THÔNG TIN

---

<p align="center">
  <img src="../images/Bia_BaoCao_OOP_Architecture.jpg" alt="OOP Architecture 3D Monograph" width="450"/>
</p>

---

# BÁO CÁO ĐỒ ÁN MÔN HỌC: LẬP TRÌNH HƯỚNG ĐỐI TƯỢNG (OOP)

> **ĐỀ TÀI**:  
> **THIẾT KẾ VÀ XÂY DỰNG HỆ THỐNG TRÒ CHƠI ĐẤU TRƯỜNG TRỰC TUYẾN NHIỀU NGƯỜI CHƠI (MULTIPLAYER ACTION RPG / BATTLE ROYALE): SỰ GIAO THOA GIỮA NỀN TẢNG OOAD (CRAIG LARMAN) VÀ BỘ TỨ KỸ NGHỆ PHẦN MỀM HIỆN ĐẠI (NYSTROM, GLAZER & MADHAV, FOWLER, VERNON)**  
> *Giai đoạn 1 (Pure OOP): **2.5D Action RPG Arena — Aethelgard Engine** (`Java SE` + `Android Multi-Touch`)*  
> *Giai đoạn 2 (Mở rộng 3D Studio): **Survival Heroes 3D — Map 720×720m** (`Godot 4.7.2 Mono` + `C# .NET 8` + `Jolt Physics` + `Photon Cloud`)*

---

### THÔNG TIN HƯỚNG DẪN & NHÓM 1 THỰC HIỆN

* **Học phần**: Lập trình Hướng đối tượng (Object-Oriented Programming — OOP)
* **Giảng viên hướng dẫn**: `[Điền Họ và tên Giảng viên]`
* **Lớp sinh hoạt**: `[Điền Mã lớp, ví dụ: 67CNTT...]` — **Khóa**: `[Điền Khóa, ví dụ: K67 / K68]`
* **Học kỳ / Năm học**: Học kỳ 1 — Năm học 2026–2027
* **Kho lưu trữ mã nguồn (GitHub)**: [`https://github.com/Tran1209/UML-Patterns-Mastery.git`](https://github.com/Tran1209/UML-Patterns-Mastery.git)
* **Kết quả kiểm thử xác thực**:
  * **Java Pure OOP (`Tests/GameUnitTestSuite.java`)**: **`15/15` Assertions PASS (`100%`, `168 ms`)**
  * **Godot 4.7.2 + C# `Map720` (`SurvivalHeroes_Godot/`)**: **`10/10` Bộ kiểm thử tự động PASS (`avg = 79.7 FPS` trên `Intel(R) UHD Graphics`)**

#### BẢNG DANH SÁCH 5 THÀNH VIÊN VÀ PHÂN VAI TRÁCH NHIỆM (NHÓM 1)

| STT | Họ và Tên Sinh Viên | Mã Sinh Viên | GitHub | Vai trò Kỹ thuật & Module Phụ trách | Trụ cột Học thuật Nghiên cứu | Tỷ lệ Đóng góp |
|:---:|:---|:---:|:---:|:---|:---|:---:|
| **1** | **Trung Kiên** *(Trưởng nhóm)* | `[Điền MSSV]` | [`KienEsto`](https://github.com/KienEsto) | **Team Leader & Combat Systems Architect**<br>Quản trị tiến độ, `Src_Game/Combat/` (`CombatEngine`, `ISkillAction`, 3 kỹ năng AOV, `Hitbox`, `SpatialGridAoI`), điều hướng Click-to-Move | **Craig Larman** (*Applying UML & Patterns*) & **Robert Nystrom** (*Game Programming Patterns*) | **100%** |
| **2** | **Duy Nam** | `[Điền MSSV]` | [`Tran1209`](https://github.com/Tran1209) | **Lead Software Architect & Core/3D/Mobile Engineer**<br>Kiến trúc Clean Architecture, `Src_Game/Core/`, `Android_Game/`, mở rộng Giai đoạn 2 `SurvivalHeroes_Godot/` (`Map720`, C# `.NET 8`, `Jolt`, tối ưu `Intel UHD`) | **Craig Larman** (*OOAD UP*) & **Vaughn Vernon** (*Implementing DDD*) | **100%** |
| **3** | **Nguyễn Đức Huy** | `[Điền MSSV]` | [`nguyenduchuy20070406-oss`](https://github.com/nguyenduchuy20070406-oss) | **Network & Distributed Systems Engineer**<br>`Src_Game/Server/` (`DedicatedGameServer`), `Src_Game/Network/` (`Hybrid LAN + MQTT 4G Relay`, `SnapshotInterpolator` LERP), đồng bộ Photon | **Joshua Glazer & Sanjay Madhav** (*Multiplayer Game Programming*) | **100%** |
| **4** | **Đức Anh** | `[Điền MSSV]` | [`Alonee-code`](https://github.com/Alonee-code) | **Client Graphics, Camera & UX Engineer**<br>`Src_Game/Render/` (`Camera2D` 2.5D Dimetric, `Arena3DSceneRenderer`, `LpcSpriteSheet` Flyweight, `CompositeCharacterVisual`), `Src_Game/UI/`, trích xuất 10 đợt sách IDDD | **Robert Nystrom** (*Double Buffer, Flyweight*) & **GoF** | **100%** |
| **5** | **Huy Hoàng** | `[Điền MSSV]` | [`KienFake`](https://github.com/KienFake) | **Data Persistence, Mobs & QA/QC Engineer**<br>`Src_Game/Persistence/` (`IMatchRepository`, `JsonFileMatchRepository`), `Tests/GameUnitTestSuite.java` (`15/15 PASS`), kiểm thử hồi quy | **Martin Fowler** (*PoEAA*) & **SOLID Principles** | **100%** |

---

### BẢNG TỔNG QUAN CÁC MỐC ĐỒ ÁN (MILESTONES)

| Mốc | Thời gian | Nội dung chính | Tài liệu minh chứng | Trạng thái |
|:---:|:---:|:---|:---|:---:|
| **M1 — Inception** | 17/10 – 20/10/2026 | Chọn đề tài, thiết lập Git đa nhánh, đặc tả `FURPS+` | [`Chuong_01_PhatBieu_BaiToan.md`](Chuong_01_PhatBieu_BaiToan.md) | ✅ Hoàn thành |
| **M2 — Giai đoạn 1 (Java + Android)** | 21/10 – 05/11/2026 | 7 package Java thuần (`49` file), Android (`6` file), 2.5D Dimetric, Hybrid LAN/MQTT, `15/15` Unit Tests, báo cáo GĐ1 Word/HTML | [`BaoCao_GiaiDoan_1_Nhom1_HUCE.docx`](../BaoCao_GiaiDoan_1_Nhom1_HUCE.docx), [`Chuong_02_PhanTich_OOA.md`](Chuong_02_PhanTich_OOA.md), [`Chuong_03_ThietKe_OOD.md`](Chuong_03_ThietKe_OOD.md) | ✅ Hoàn thành |
| **M3 — Kho Lý thuyết 5 Sách** | 01/11 – 04/11/2026 | Trích xuất chuyên sâu *Nystrom*, *Larman (38 chương)*, *Vernon IDDD (14 chương)*, tài liệu kiến trúc 2.5D Unity/Photon | [`3_PhuLuc_UML_Va_LyThuyet/`](../3_PhuLuc_UML_Va_LyThuyet/), [`5_KienTruc_25D_Unity_Photon_Godot/`](../5_KienTruc_25D_Unity_Photon_Godot/) | ✅ Hoàn thành |
| **M4 — Giai đoạn 2 (`SurvivalHeroes_Godot` 3D)** | 17/11 – 21/12/2026 | Map `720×720m` (106 nhà tách bộ phận, 160 bụi cỏ), chiến đấu Battle Royale C# + Photon Cloud, tối ưu `Intel UHD` (`31.0 → 79.7 FPS`), `10/10` test suites PASS, audit tĩnh kiến trúc | [`Chuong_04_CaiDat_OOP.md`](Chuong_04_CaiDat_OOP.md), [`Chuong_05_KiemThu_va_ThucNghiem.md`](Chuong_05_KiemThu_va_ThucNghiem.md), [`Chuong_06_KetLuan_va_PhanBien.md`](Chuong_06_KetLuan_va_PhanBien.md) | ✅ Hoàn thành |
| **M5 — Hoàn thiện Hồ sơ Bảo vệ** | 29/12/2026 | Đồng bộ toàn bộ 7 chương báo cáo chính thức, đối chiếu số liệu thực nghiệm thật, bổ sung ngân hàng phản biện | [`00_MUC_LUC_VA_CHECKLIST_NOP_BAI.md`](00_MUC_LUC_VA_CHECKLIST_NOP_BAI.md) | ✅ Hoàn thành *(chờ điền MSSV/GVHD/Lớp)* |

---

<p align="center">
  <b>HÀ NỘI — 2026</b>
</p>
