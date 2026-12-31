# Survival Heroes 3D — Ruins of Avalon (Godot 4.7.2 Mono / C# / Jolt Physics)

## Khởi chạy nhanh
- **Vào thẳng Map 720m Dark Avalon:** nhấp đúp [`CHAY_VAO_THANG_MAP720.bat`](CHAY_VAO_THANG_MAP720.bat)
- **Chạy đầy đủ từ màn hình Đăng nhập → Sảnh → Ghép trận → Tải map:** nhấp đúp [`launchers/Chay_Game_Full.bat`](launchers/Chay_Game_Full.bat)
- Trong trận bấm **`F8`** để xoay vòng 3 mức đồ họa (**Dark Avalon Chuẩn** → **Cao có Glow** → **Siêu nhẹ**).

## Cấu trúc thư mục
- `assets/maps/map720/` — Dữ liệu bản đồ 720×720m (`heightmap`, `road_mask`, `region_mask`, `ground_layout_mask`)
- `assets/models/` — Mô hình 3D chia nhóm (`buildings/`, `walls/`, `props/`, `characters/`, `scatter/`)
- `assets/textures/terrain720/` — Bộ PBR địa hình Dark Avalon (đất sỏi ẩm, cỏ đêm, đá vách bazan, cụm cỏ 3D)
- `assets/ui/` — Khung viền 9-slice, hình nền sảnh/đăng nhập và bộ biểu tượng HUD
- `scenes/` — `ui/` (`Login`, `Lobby`, `HeroSelect`, `LoadingScreen`), `world/Map720.tscn`, `playtest/PlaytestMap720.tscn`
- `scripts/` — `core/`, `gameplay/Hybrid/`, `gameplay/World/` (`Map720RuntimeOptimizer`, `DarkAvalonAtmosphere`), `ui/`, `services/`, `playtest/`
- `shaders/` — `terrain/terrain_720.gdshader`, `buildings/`
- `launchers/` — Script `.bat` chạy game và mở Godot Editor
- `docs/` — Tài liệu kiến trúc & danh mục tài nguyên dự án
