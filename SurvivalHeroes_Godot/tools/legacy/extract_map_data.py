"""
extract_map_data.py
Pipeline bóc tách bản đồ 2D (Survival Heroes) bằng Python + NumPy + Pillow:
  1. Tự động cắt đúng khung bản đồ vuông từ ảnh chụp màn hình gốc (source_map_2d.png).
  2. Phân tách màu HSV -> trích xuất:
     - assets/maps/legacy_180/map_albedo.png      (512x512 - Texture nền đấu trường & Minimap)
     - assets/maps/legacy_180/road_mask.png       (512x512 - Mặt nạ mạng lưới đường lát đá)
     - assets/maps/legacy_180/water_mask.png      (512x512 - Mặt nạ sông hồ Đông Bắc & Tây Nam)
     - assets/maps/legacy_180/heightmap_black.png (512x512 - Bản đồ độ cao địa hình)
     - assets/maps/legacy_180/buildings.json      (Tọa độ 3D, kích thước, góc xoay PCA của từng tòa nhà + 22 Địa danh)
     - assets/maps/legacy_180/debug_preview.png   (Ảnh đối chiếu kiểm chứng các vùng đã bóc tách)
"""

from collections import deque
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
MAP_DIR = ROOT / "assets" / "maps" / "legacy_180"
SOURCE_IMG = MAP_DIR / "source_map_2d.png"

WORLD_SIZE_METERS = 180.0   # Bản đồ 3D 180m x 180m (-90 .. +90)
OUT_RES = 512


def rgb_to_hsv_np(rgb_u8: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    rgb = rgb_u8.astype(np.float32) / 255.0
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn

    h = np.zeros_like(mx)
    nz = df > 1e-5
    r_m = nz & (mx == r)
    g_m = nz & (mx == g)
    b_m = nz & (mx == b)
    h[r_m] = (60.0 * ((g[r_m] - b[r_m]) / df[r_m]) + 360.0) % 360.0
    h[g_m] = (60.0 * ((b[g_m] - r[g_m]) / df[g_m]) + 120.0) % 360.0
    h[b_m] = (60.0 * ((r[b_m] - g[b_m]) / df[b_m]) + 240.0) % 360.0

    s = np.where(mx > 1e-5, df / mx, 0.0)
    v = mx
    return h, s, v


def connected_components_extract(mask: np.ndarray, min_pixels: int = 18, max_pixels: int = 6500):
    """Tách từng cụm mái nhà liên thông (8-connectivity) và tính Bounding Box + góc xoay PCA."""
    h_img, w_img = mask.shape
    visited = np.zeros((h_img, w_img), dtype=np.bool_)
    ys, xs = np.where(mask)
    components = []

    for start_y, start_x in zip(ys, xs):
        if visited[start_y, start_x]:
            continue
        q = deque([(int(start_y), int(start_x))])
        visited[start_y, start_x] = True
        pts = []
        while q:
            cy, cx = q.popleft()
            pts.append((cx, cy))
            for dy in (-1, 0, 1):
                ny = cy + dy
                if ny < 0 or ny >= h_img:
                    continue
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    nx = cx + dx
                    if 0 <= nx < w_img and mask[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        q.append((ny, nx))

        area = len(pts)
        if area < min_pixels or area > max_pixels:
            continue

        arr = np.array(pts, dtype=np.float32)
        mean_xy = arr.mean(axis=0)
        centered = arr - mean_xy

        # PCA để tìm hướng xoay chính của mái nhà trên mặt phẳng 2D
        cov = np.cov(centered.T) if area > 3 else np.eye(2)
        eigvals, eigvecs = np.linalg.eigh(cov)
        principal = eigvecs[:, np.argmax(eigvals)]
        angle_rad = float(math.atan2(principal[1], principal[0]))

        # Chiếu tọa độ lên trục chính & trục phụ để lấy chiều rộng/dài chuẩn theo góc xoay
        cos_a, sin_a = math.cos(-angle_rad), math.sin(-angle_rad)
        rot_x = centered[:, 0] * cos_a - centered[:, 1] * sin_a
        rot_y = centered[:, 0] * sin_a + centered[:, 1] * cos_a
        span_x = float(rot_x.max() - rot_x.min() + 1.0)
        span_y = float(rot_y.max() - rot_y.min() + 1.0)

        # Lọc bỏ các vệt mảnh dài quá mức (viền UI / chữ / đường kẻ)
        aspect = max(span_x, span_y) / max(1.0, min(span_x, span_y))
        if aspect > 4.2 or min(span_x, span_y) < 3.0:
            continue

        components.append({
            "px_x": float(mean_xy[0]),
            "px_y": float(mean_xy[1]),
            "span_x": span_x,
            "span_y": span_y,
            "area": area,
            "angle_rad": angle_rad,
        })

    return components


def main():
    if not SOURCE_IMG.exists():
        raise FileNotFoundError(f"Không tìm thấy ảnh nguồn: {SOURCE_IMG}")

    src = Image.open(SOURCE_IMG).convert("RGB")
    w_src, h_src = src.size

    # Cắt chính xác khung bản đồ vuông (viền vàng kim trong ảnh 700x350 nằm ở x=48..399, y=4..346)
    crop_box = (
        int(w_src * 0.070),
        int(h_src * 0.014),
        int(w_src * 0.568),
        int(h_src * 0.986),
    )
    map_crop = src.crop(crop_box).resize((OUT_RES, OUT_RES), Image.Resampling.LANCZOS)
    map_crop.save(MAP_DIR / "map_albedo.png")

    rgb = np.array(map_crop)
    h, s, v = rgb_to_hsv_np(rgb)

    # Che vùng UI bị đè lên ảnh gốc (khung avatar ViiShiin phía trên giữa & chữ SURVIVAL HEROES góc dưới trái)
    ui_ignore = np.zeros((OUT_RES, OUT_RES), dtype=np.bool_)
    ui_ignore[36:104, 210:490] = True     # Thanh "ViiShiin | Đánh dấu tọa độ"
    ui_ignore[385:510, 0:165] = True      # Logo SURVIVAL HEROES góc dưới trái
    ui_ignore[0:10, :] = True             # Viền vàng trên
    ui_ignore[OUT_RES - 10:, :] = True    # Viền vàng dưới
    ui_ignore[:, 0:10] = True             # Viền vàng trái
    ui_ignore[:, OUT_RES - 10:] = True    # Viền vàng phải

    # 1. Tách Mái nhà vàng nâu (Golden-Beige Roofs): Hue 22..56 độ, Saturation 0.16..0.68, Value 0.42..0.90
    building_mask = (
        (h >= 20.0) & (h <= 58.0)
        & (s >= 0.16) & (s <= 0.72)
        & (v >= 0.40) & (v <= 0.90)
        & (~ui_ignore)
    )

    # Làm mịn nhẹ để nối các pixel trong cùng 1 mái nhà và lọc nhiễu li ti
    b_img = Image.fromarray((building_mask.astype(np.uint8) * 255), mode="L")
    b_img = b_img.filter(ImageFilter.MedianFilter(size=3))
    building_mask_clean = np.array(b_img) > 127

    # 2. Tách Sông hồ (Water Mask): Hue 188..228 độ, Saturation >= 0.24, Value 0.25..0.82
    water_mask = (
        (h >= 186.0) & (h <= 230.0)
        & (s >= 0.22) & (v >= 0.22) & (v <= 0.85)
        & (~ui_ignore)
    )
    water_img = Image.fromarray((water_mask.astype(np.uint8) * 255), mode="L").filter(ImageFilter.MedianFilter(size=5))
    water_img.save(MAP_DIR / "water_mask.png")
    water_clean = np.array(water_img) > 127

    # 3. Tách Đường lát đá (Road Mask): màu xanh xám trung tính sáng hơn nền cỏ sẫm nhưng không phải mái vàng hay nước
    road_mask = (
        (h >= 195.0) & (h <= 245.0)
        & (s >= 0.08) & (s <= 0.32)
        & (v >= 0.26) & (v <= 0.56)
        & (~building_mask_clean)
        & (~water_clean)
        & (~ui_ignore)
    )
    road_img = Image.fromarray((road_mask.astype(np.uint8) * 255), mode="L").filter(ImageFilter.MedianFilter(size=3))
    road_img.save(MAP_DIR / "road_mask.png")
    road_clean = np.array(road_img) > 127

    # 4. Sinh Heightmap (heightmap_black.png):
    #    - Nền đất đi bộ chuẩn: giá trị 128 (Y = 0)
    #    - Vùng sông hồ: trũng xuống giá trị 40
    #    - Vùng đồi cây/vách đá tối màu ở rìa: nâng nhẹ lên 165..210
    height = np.full((OUT_RES, OUT_RES), 128, dtype=np.float32)
    dark_terrain = (v < 0.23) & (~water_clean) & (~road_clean) & (~building_mask_clean)
    height[dark_terrain] = 178.0
    height[road_clean] = 126.0
    height[building_mask_clean] = 132.0
    height[water_clean] = 42.0

    h_img = Image.fromarray(np.clip(height, 0, 255).astype(np.uint8), mode="L")
    h_img = h_img.filter(ImageFilter.GaussianBlur(radius=3.5))
    h_img.save(MAP_DIR / "heightmap_black.png")

    # 5. Trích xuất danh sách từng tòa nhà ra buildings.json
    comps = connected_components_extract(building_mask_clean, min_pixels=20, max_pixels=6000)
    meters_per_px = WORLD_SIZE_METERS / float(OUT_RES)
    half_world = WORLD_SIZE_METERS * 0.5

    buildings_json = []
    for idx, c in enumerate(comps, start=1):
        world_x = round(c["px_x"] * meters_per_px - half_world, 2)
        world_z = round(c["px_y"] * meters_per_px - half_world, 2)
        width_m = round(max(2.2, min(14.0, c["span_x"] * meters_per_px)), 2)
        depth_m = round(max(2.2, min(14.0, c["span_y"] * meters_per_px)), 2)
        # Tòa nhà lớn (như Quảng Trường Trung Tâm / Giáo Đường) cao hơn nhà dân thường
        height_m = round(2.6 + min(4.2, math.sqrt(c["area"]) * 0.14), 2)
        kind = "landmark" if c["area"] >= 450 else ("hall" if c["area"] >= 140 else "house")

        buildings_json.append({
            "id": idx,
            "kind": kind,
            "x": world_x,
            "z": world_z,
            "w": width_m,
            "d": depth_m,
            "h": height_m,
            "rot_y": round(-c["angle_rad"], 4),
            "area_px": c["area"],
        })

    # 22 Địa Danh chuẩn từ ảnh gốc (quy đổi trên bản đồ 180m x 180m)
    pois = [
        {"name": "NƠI LƯU ĐÀY",            "x": -62.0, "z": -70.0, "golden_chest": True,  "mystery_shop": 0},
        {"name": "NHÀ GIAM",               "x": -45.0, "z": -49.0, "golden_chest": False, "mystery_shop": 3},
        {"name": "VƯỜN HOA",               "x": -19.0, "z": -40.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "BỘ LẠC MAN TỘC",         "x":  -4.0, "z": -72.0, "golden_chest": True,  "mystery_shop": 0},
        {"name": "DI TÍCH THẤT LẠC",       "x":  19.0, "z": -51.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "DI TÍCH TIÊN TỔ",        "x":  51.0, "z": -55.0, "golden_chest": True,  "mystery_shop": 0},
        {"name": "VỰC SÂU HOANG VU",       "x":  49.0, "z": -21.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "GIÁO ĐƯỜNG HUYẾT SẮC",   "x": -68.0, "z": -15.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "KHU XƯỞNG",              "x": -30.0, "z": -13.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "QUẢNG TRƯỜNG TRUNG TÂM", "x":  -4.0, "z":  -6.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "KHU NHÀ Ở",              "x":  17.0, "z":   4.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "ĐƯỜNG MÒN U ÁM",         "x":  40.0, "z":  15.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "TÀNG KIM TRẤN",          "x": -51.0, "z":  30.0, "golden_chest": False, "mystery_shop": 2},
        {"name": "ĐƯỜNG RAY",              "x": -61.0, "z":  74.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "MỎ KHO BÁU",             "x": -38.0, "z":  61.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "KHU CHỢ",                "x": -15.0, "z":  19.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "ĐỊA LAO",                "x":  -6.0, "z":  40.0, "golden_chest": True,  "mystery_shop": 0},
        {"name": "TRẠM GÁC",               "x": -15.0, "z":  57.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "MÊ CUNG HÀI CỐT",        "x":  -8.0, "z":  74.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "PHẾ THÔN",               "x":  25.0, "z":  36.0, "golden_chest": False, "mystery_shop": 0},
        {"name": "NGHĨA ĐỊA",              "x":  13.0, "z":  61.0, "golden_chest": False, "mystery_shop": 1},
        {"name": "THẦN ĐIỆN HẮC ÁM",       "x":  49.0, "z":  72.0, "golden_chest": False, "mystery_shop": 0},
    ]

    output_payload = {
        "world_size_meters": WORLD_SIZE_METERS,
        "resolution": OUT_RES,
        "building_count": len(buildings_json),
        "buildings": buildings_json,
        "pois": pois,
    }
    with open(MAP_DIR / "buildings.json", "w", encoding="utf-8") as f:
        json.dump(output_payload, f, ensure_ascii=False, indent=2)

    # 6. Tạo ảnh kiểm chứng debug_preview.png (Nước = Xanh dương, Đường = Xám sáng, Nhà = Khung vàng)
    debug = map_crop.copy().convert("RGBA")
    overlay = Image.new("RGBA", (OUT_RES, OUT_RES), (0, 0, 0, 0))
    ov_arr = np.array(overlay)
    ov_arr[water_clean] = [20, 150, 255, 110]
    ov_arr[road_clean] = [180, 220, 255, 65]
    debug = Image.alpha_composite(debug, Image.fromarray(ov_arr, mode="RGBA"))
    draw = ImageDraw.Draw(debug)
    for c in comps:
        r = max(3, int(math.sqrt(c["area"]) * 0.5))
        draw.rectangle(
            [c["px_x"] - r, c["px_y"] - r, c["px_x"] + r, c["px_y"] + r],
            outline=(255, 220, 40, 230),
            width=2,
        )
    debug.convert("RGB").save(MAP_DIR / "debug_preview.png")

    print(f"[OK] Da boc tach thanh cong ban do 2D -> {MAP_DIR}")
    print(f"     - So toa nha phat hien tu anh goc: {len(buildings_json)}")
    print(f"     - Ti le dien tich duong lat da: {road_clean.mean()*100:.1f}%")
    print(f"     - Ti le dien tich song ho:      {water_clean.mean()*100:.1f}%")


if __name__ == "__main__":
    main()
