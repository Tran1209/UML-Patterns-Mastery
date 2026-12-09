# Survival Heroes 3D (Godot 4.7.2 Mono + C# + Jolt Physics)

## Cấu trúc dự án
- `assets/maps/map720/` — Dữ liệu bản đồ 720×720m + ảnh 2D gốc (`source/map_2d_source.jpg`)
- `assets/maps/legacy_180/` — Dữ liệu bản đồ 180m cũ
- `assets/models/` — Mô hình 3D chia theo nhóm: `buildings/`, `walls/`, `props/environment/`, `props/interactables/`, `scatter/`, `staging/`
- `assets/textures/terrain720/` — 5 bộ PBR địa hình & sàn nhà
- `scenes/` — `world/Map720.tscn`, `playtest/PlaytestMap720.tscn`, `tools/ModelPreviewStage.tscn`, `legacy/MainArena.tscn`
- `scripts/` — `core/`, `gameplay/`, `network/`, `map_builder/`, `playtest/`, `legacy/`
- `shaders/` — `terrain/`, `buildings/`
- `tools/` — `map_pipeline/`, `tests/`, `preview/`, `legacy/`
- `launchers/` — File `.bat` khởi chạy nhanh (tự nhận diện thư mục dự án, không phụ thuộc ổ đĩa)
- `docs/` — Tài liệu kiến trúc, hướng dẫn drop-in (`DROP_IN_GUIDE.md`) và **hồ sơ phiên bản + danh mục toàn bộ file** (`docs/PROJECT_CATALOG.md`)
