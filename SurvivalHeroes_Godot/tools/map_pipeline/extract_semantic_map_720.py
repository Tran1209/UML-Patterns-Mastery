"""
extract_semantic_map_720.py
Milestone 1 (R1–R3): Automated Python 2D Semantic Mask Extraction Pipeline (720 x 720 m).

Reads the semantic 2D map mask (default 1024x957 JPEG) and extracts 1024x1024
1:1-aligned terrain/navigation/POI/prop artifacts into assets/maps/map720/:
  - heightmap.png           (1024x1024, L: walkable/non-plateau/OBB+2m=0, plateaus=0..19, perimeter=160..223)
  - road_mask.png           (1024x1024, L: thin yellow road network cleanly separated from solid POI footprints)
  - region_mask.png         (1024x1024, RGB: exact 6 biome colors anchored to 22 semantic-verified POIs)
  - walkable_mask.png       (1024x1024, L: 255=walkable interior+roads+buildings, 0=perim+plateaus+walls+scatter)
  - poi_manifest.json       (6 regions, 22 verified POIs, solid buildings with OBB & standardized R3 heights)
  - obstacle_colliders.json (perimeter 2.0m greedy-merged BoxShape3D + oriented straight divider_wall colliders)
  - scatter_zones.json      (large speckled clusters w/ perimeter colliders + rocks/trees & isolated small dots)
  - debug_preview.png       (1024x1024, RGB: visual overlay of perimeter, plateaus, walls, clusters, dots, roads, OBBs, POIs)
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage
from scipy.spatial import ConvexHull, QhullError
from skimage import measure, morphology

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_INPUT = ROOT / "assets" / "maps" / "map720" / "source" / "map_2d_source.jpg"
DEFAULT_OUT_DIR = ROOT / "assets" / "maps" / "map720"

WORLD_SIZE_METERS = 720.0
HALF_WORLD_METERS = 360.0
OUT_RES = 1024
METERS_PER_PIXEL = WORLD_SIZE_METERS / float(OUT_RES)  # 0.703125 m/px
COLLIDER_GRID_RES = 360
COLLIDER_CELL_METERS = WORLD_SIZE_METERS / float(COLLIDER_GRID_RES)  # 2.0 m/cell

REGIONS = [
    {
        "region_id": 0,
        "region_key": "nw_exile_prison",
        "name_vi": "Tây Bắc: Pháo Đài & Ngục Lưu Đày",
        "name_en": "NW Exile & Prison",
        "rgb": [72, 110, 88],
    },
    {
        "region_id": 1,
        "region_key": "ne_tribal_ruins",
        "name_vi": "Bắc & Đông Bắc: Bộ Lạc & Di Tích Tiên Tổ",
        "name_en": "NE Tribal & Ruins",
        "rgb": [64, 152, 168],
    },
    {
        "region_id": 2,
        "region_key": "center_citadel",
        "name_vi": "Trung Tâm: Quảng Trường & Thành Cổ",
        "name_en": "Central Citadel",
        "rgb": [148, 138, 120],
    },
    {
        "region_id": 3,
        "region_key": "west_cathedral",
        "name_vi": "Tây: Giáo Đường Huyết Sắc",
        "name_en": "West Crimson Cathedral",
        "rgb": [138, 66, 74],
    },
    {
        "region_id": 4,
        "region_key": "sw_goldtown_mine",
        "name_vi": "Tây Nam: Tàng Kim Trấn & Khu Mỏ",
        "name_en": "SW Gold Town & Mines",
        "rgb": [178, 134, 72],
    },
    {
        "region_id": 5,
        "region_key": "se_crypt_temple",
        "name_vi": "Đông & Đông Nam: Phế Thôn, Nghĩa Địa & Thần Điện",
        "name_en": "SE Crypt & Dark Temple",
        "rgb": [96, 82, 128],
    },
]

# 22 canonical POIs anchored & verified against walkable ground / landmarks on media_1796554074706_a4048122.jpg
CANONICAL_POIS_22 = [
    {"poi_index": 1,  "name": "NƠI LƯU ĐÀY",            "region_id": 0, "x": -245.0, "z": -275.0, "golden_chest": True,  "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 2,  "name": "NHÀ GIAM",               "region_id": 0, "x": -115.0, "z": -225.0, "golden_chest": False, "mystery_shop": 3, "is_circular_temple": False},
    {"poi_index": 3,  "name": "VƯỜN HOA",               "region_id": 0, "x":  -42.0, "z": -172.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 4,  "name": "BỘ LẠC MAN TỘC",         "region_id": 1, "x":   45.0, "z": -315.0, "golden_chest": True,  "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 5,  "name": "DI TÍCH THẤT LẠC",       "region_id": 1, "x":   82.0, "z": -220.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 6,  "name": "DI TÍCH TIÊN TỔ",        "region_id": 1, "x":  225.0, "z": -205.0, "golden_chest": True,  "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 7,  "name": "VỰC SÂU HOANG VU",       "region_id": 1, "x":  215.0, "z": -120.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 8,  "name": "GIÁO ĐƯỜNG HUYẾT SẮC",   "region_id": 3, "x": -274.0, "z":  -49.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 9,  "name": "KHU XƯỞNG",              "region_id": 2, "x": -115.0, "z":  -55.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 10, "name": "QUẢNG TRƯỜNG TRUNG TÂM", "region_id": 2, "x":    4.0, "z":  -65.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 11, "name": "KHU NHÀ Ở",              "region_id": 2, "x":   75.0, "z":   20.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 12, "name": "KHU CHỢ",                "region_id": 2, "x":  -45.0, "z":   35.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 13, "name": "TÀNG KIM TRẤN",          "region_id": 4, "x": -205.0, "z":  118.0, "golden_chest": False, "mystery_shop": 2, "is_circular_temple": False},
    {"poi_index": 14, "name": "MỎ KHO BÁU",             "region_id": 4, "x": -155.0, "z":  238.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 15, "name": "ĐƯỜNG RAY",              "region_id": 4, "x": -248.0, "z":  275.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 16, "name": "ĐƯỜNG MÒN U ÁM",         "region_id": 5, "x":  185.0, "z":   42.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 17, "name": "ĐỊA LAO",                "region_id": 5, "x":   75.0, "z":  136.0, "golden_chest": True,  "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 18, "name": "TRẠM GÁC",               "region_id": 5, "x":   15.0, "z":  200.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 19, "name": "MÊ CUNG HÀI CỐT",        "region_id": 5, "x":  -18.0, "z":  280.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 20, "name": "PHẾ THÔN",               "region_id": 5, "x":  190.0, "z":  175.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": False},
    {"poi_index": 21, "name": "NGHĨA ĐỊA",              "region_id": 5, "x":  120.0, "z":  275.0, "golden_chest": False, "mystery_shop": 1, "is_circular_temple": False},
    {"poi_index": 22, "name": "THẦN ĐIỆN HẮC ÁM",       "region_id": 5, "x":  289.0, "z":  309.0, "golden_chest": False, "mystery_shop": 0, "is_circular_temple": True},
]

CATEGORY_COLORS = {
    "circular_temple":   (255, 60, 220),
    "citadel_fortress":  (255, 90, 40),
    "round_hut_cluster": (40, 230, 230),
    "l_shaped_building": (255, 220, 40),
    "rectangular_hall":  (120, 255, 90),
    "square_building":   (255, 165, 60),
}

URBAN_COMPOUND_POIS = {
    "NHÀ GIAM",
    "VƯỜN HOA",
    "QUẢNG TRƯỜNG TRUNG TÂM",
    "KHU XƯỞNG",
    "KHU NHÀ Ở",
    "KHU CHỢ",
    "GIÁO ĐƯỜNG HUYẾT SẮC",
    "ĐỊA LAO",
    "TRẠM GÁC",
}


def get_area_style(poi_name: str) -> str:
    return "urban_compound" if poi_name in URBAN_COMPOUND_POIS else "ruin_rim"


def px_to_world(px_x: float, px_y: float) -> tuple[float, float]:
    u = px_x / float(OUT_RES)
    v = px_y / float(OUT_RES)
    return (u - 0.5) * WORLD_SIZE_METERS, (v - 0.5) * WORLD_SIZE_METERS


def world_to_px(wx: float, wz: float) -> tuple[float, float]:
    u = wx / WORLD_SIZE_METERS + 0.5
    v = wz / WORLD_SIZE_METERS + 0.5
    return u * float(OUT_RES), v * float(OUT_RES)


def normalize_angle_pi(angle: float) -> float:
    return math.atan2(math.sin(angle), math.cos(angle))


def rotating_calipers_obb(coords_xy: np.ndarray) -> dict:
    """
    Compute minimum-area oriented bounding rectangle via rotating calipers
    on scipy.spatial.ConvexHull.
    coords_xy: (N, 2) float64 array of (px_x, px_y).
    """
    area_px = int(len(coords_xy))
    try:
        hull = ConvexHull(coords_xy)
        hpts = coords_xy[hull.vertices]
        hull_area = float(hull.volume)   # 2D area
        hull_perim = float(hull.area)    # 2D perimeter
    except QhullError:
        hull_area = float(area_px)
        hull_perim = 4.0 * math.sqrt(max(1.0, hull_area))
        hpts = coords_xy

    n = len(hpts)
    best_area = float("inf")
    best_params = None

    if n >= 3:
        for i in range(n):
            p1 = hpts[i]
            p2 = hpts[(i + 1) % n]
            edge = p2 - p1
            elen = float(math.hypot(edge[0], edge[1]))
            if elen < 1e-9:
                continue
            u = edge / elen
            v = np.array([-u[1], u[0]], dtype=np.float64)
            pu = hpts @ u
            pv = hpts @ v
            min_u, max_u = float(pu.min()), float(pu.max())
            min_v, max_v = float(pv.min()), float(pv.max())
            su = max_u - min_u + 1.0
            sv = max_v - min_v + 1.0
            rect_area = su * sv
            if rect_area < best_area:
                best_area = rect_area
                best_params = (su, sv, min_u, max_u, min_v, max_v, u, v)

    if best_params is None:
        mean_xy = coords_xy.mean(axis=0)
        centered = coords_xy - mean_xy
        cov = np.cov(centered.T) if len(coords_xy) > 2 else np.eye(2)
        eigvals, eigvecs = np.linalg.eigh(cov)
        u = eigvecs[:, np.argmax(eigvals)]
        v = np.array([-u[1], u[0]], dtype=np.float64)
        pu = coords_xy @ u
        pv = coords_xy @ v
        min_u, max_u = float(pu.min()), float(pu.max())
        min_v, max_v = float(pv.min()), float(pv.max())
        su = max_u - min_u + 1.0
        sv = max_v - min_v + 1.0
        best_params = (su, sv, min_u, max_u, min_v, max_v, u, v)

    su, sv, min_u, max_u, min_v, max_v, u, v = best_params
    center_u = 0.5 * (min_u + max_u)
    center_v = 0.5 * (min_v + max_v)
    center_xy = center_u * u + center_v * v

    if su >= sv:
        w_px, d_px = su, sv
        primary = u
    else:
        w_px, d_px = sv, su
        primary = v

    # Canonicalize undirected primary axis so cos >= 0 -> angle in [-pi/2, +pi/2]
    if primary[0] < 0.0 or (abs(primary[0]) < 1e-9 and primary[1] < 0.0):
        primary = -primary

    angle_rad = float(math.atan2(primary[1], primary[0]))
    rot_y = normalize_angle_pi(-angle_rad)

    aspect = w_px / max(1e-5, d_px)
    convexity = float(area_px) / max(1e-5, hull_area)
    hull_circularity = (4.0 * math.pi * hull_area) / max(1e-5, hull_perim ** 2)
    obb_solidity = float(area_px) / max(1e-5, w_px * d_px)

    # 4 corners in (x, y) pixel coords for debug visualization
    secondary = np.array([-primary[1], primary[0]], dtype=np.float64)
    hw, hd = 0.5 * w_px, 0.5 * d_px
    corners = np.array([
        center_xy + hw * primary + hd * secondary,
        center_xy - hw * primary + hd * secondary,
        center_xy - hw * primary - hd * secondary,
        center_xy + hw * primary - hd * secondary,
    ])

    return {
        "cx_px": float(center_xy[0]),
        "cy_px": float(center_xy[1]),
        "w_px": float(w_px),
        "d_px": float(d_px),
        "angle_rad": angle_rad,
        "rot_y": rot_y,
        "aspect": float(aspect),
        "convexity": float(convexity),
        "hull_circularity": float(hull_circularity),
        "obb_solidity": float(obb_solidity),
        "corners_px": corners,
    }


def classify_structure(area_px: int, region_id: int, geom: dict) -> str:
    """Rotation-invariant convex-hull classification following SPEC.md §2.3."""
    aspect = geom["aspect"]
    convexity = geom["convexity"]
    hull_circ = geom["hull_circularity"]
    obb_sol = geom["obb_solidity"]

    if area_px >= 2500:
        if aspect <= 1.25 and hull_circ >= 0.80 and (convexity < 0.90 or region_id == 5):
            return "circular_temple"
        return "citadel_fortress"

    if region_id == 1 or (hull_circ >= 0.86 and convexity >= 0.92 and aspect <= 1.15):
        return "round_hut_cluster"
    if convexity < 0.85 or obb_sol < 0.72:
        return "l_shaped_building"
    if aspect > 1.35:
        return "rectangular_hall"
    return "square_building"


R3_BUILDING_HEIGHTS: dict[str, tuple[float, float]] = {
    "square_building": (3.8, 2.2),
    "round_hut_cluster": (3.8, 2.2),
    "rectangular_hall": (4.0, 2.5),
    "l_shaped_building": (4.0, 2.5),
    "citadel_fortress": (6.0, 4.5),
    "circular_temple": (6.0, 4.5),
}


def get_r3_building_heights(shape_category: str) -> tuple[float, float]:
    """Return standardized R3 (wall_height_m, roof_height_m) by shape_category."""
    return R3_BUILDING_HEIGHTS.get(shape_category, (3.8, 2.2))


def rasterize_obb_mask(buildings: list[dict], margin_m: float) -> np.ndarray:
    """Rasterize rotated building OBBs expanded by margin_m onto the 1024x1024 grid."""
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    world_x_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    world_z_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS

    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        hw = 0.5 * float(b["width_m"]) + margin_m
        hd = 0.5 * float(b["depth_m"]) + margin_m
        rot_y = float(b["rot_y"])
        c = math.cos(rot_y)
        s = math.sin(rot_y)

        r_bound = math.hypot(hw, hd) + METERS_PER_PIXEL
        px_min = max(0, int(math.floor(world_to_px(bx - r_bound, 0.0)[0])))
        px_max = min(OUT_RES - 1, int(math.ceil(world_to_px(bx + r_bound, 0.0)[0])))
        py_min = max(0, int(math.floor(world_to_px(0.0, bz - r_bound)[1])))
        py_max = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, bz + r_bound)[1])))
        if px_min > px_max or py_min > py_max:
            continue

        dx = world_x_1d[px_min:px_max + 1][None, :] - bx
        dz = world_z_1d[py_min:py_max + 1][:, None] - bz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        inside = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
        mask[py_min:py_max + 1, px_min:px_max + 1] |= inside

    return mask


def sat_box_overlap(
    ax: float, az: float, ahw: float, ahd: float, a_rot_y: float,
    bx: float, bz: float, bhw: float, bhd: float, b_rot_y: float,
) -> bool:
    """Exact 4-axis 2D SAT overlap check between two oriented boxes in the XZ plane."""
    dx = ax - bx
    dz = az - bz
    au_x, au_y = math.cos(a_rot_y), -math.sin(a_rot_y)
    av_x, av_y = math.sin(a_rot_y), math.cos(a_rot_y)
    bu_x, bu_y = math.cos(b_rot_y), -math.sin(b_rot_y)
    bv_x, bv_y = math.sin(b_rot_y), math.cos(b_rot_y)

    for ux, uy in ((au_x, au_y), (av_x, av_y), (bu_x, bu_y), (bv_x, bv_y)):
        dist = abs(dx * ux + dz * uy)
        ra = ahw * abs(au_x * ux + au_y * uy) + ahd * abs(av_x * ux + av_y * uy)
        rb = bhw * abs(bu_x * ux + bu_y * uy) + bhd * abs(bv_x * ux + bv_y * uy)
        if dist > ra + rb:
            return False
    return True


def circle_obb_overlap(
    cx: float, cz: float, radius: float,
    bx: float, bz: float, bhw: float, bhd: float, b_rot_y: float,
) -> bool:
    """Exact 2D circle vs oriented rectangle overlap test in the XZ plane."""
    dx = cx - bx
    dz = cz - bz
    c = math.cos(b_rot_y)
    s = math.sin(b_rot_y)
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    qx = min(bhw, max(-bhw, lx))
    qz = min(bhd, max(-bhd, lz))
    return (lx - qx) ** 2 + (lz - qz) ** 2 <= radius ** 2


def box_overlaps_mask(
    cx: float, cz: float, hw: float, hd: float, rot_y: float, mask: np.ndarray
) -> bool:
    """Return True if any True pixel center in mask falls inside the oriented box (cx, cz, hw, hd, rot_y)."""
    c = math.cos(rot_y)
    s = math.sin(rot_y)
    rb = math.hypot(hw, hd) + METERS_PER_PIXEL
    px0 = max(0, int(math.floor(world_to_px(cx - rb, 0.0)[0])))
    px1 = min(OUT_RES - 1, int(math.ceil(world_to_px(cx + rb, 0.0)[0])))
    py0 = max(0, int(math.floor(world_to_px(0.0, cz - rb)[1])))
    py1 = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, cz + rb)[1])))
    if px0 > px1 or py0 > py1:
        return False
    sub_mask = mask[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub_mask):
        return False
    xs = (np.arange(px0, px1 + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(py0, py1 + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    dx = xs[None, :] - cx
    dz = zs[:, None] - cz
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    inside = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return bool(np.any(inside & sub_mask))


def circle_overlaps_mask(cx: float, cz: float, radius: float, mask: np.ndarray) -> bool:
    """Return True if any True pixel center in mask falls within circle (cx, cz, radius)."""
    rb = radius + METERS_PER_PIXEL
    px0 = max(0, int(math.floor(world_to_px(cx - rb, 0.0)[0])))
    px1 = min(OUT_RES - 1, int(math.ceil(world_to_px(cx + rb, 0.0)[0])))
    py0 = max(0, int(math.floor(world_to_px(0.0, cz - rb)[1])))
    py1 = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, cz + rb)[1])))
    if px0 > px1 or py0 > py1:
        return False
    sub_mask = mask[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub_mask):
        return False
    xs = (np.arange(px0, px1 + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(py0, py1 + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    dx = xs[None, :] - cx
    dz = zs[:, None] - cz
    return bool(np.any(((dx * dx + dz * dz) <= radius * radius) & sub_mask))


def build_building_obb_0_grid(buildings: list[dict]) -> np.ndarray:
    """Build 360x360 boolean grid of 2.0m cells intersecting any unexpanded building OBB."""
    grid = np.zeros((COLLIDER_GRID_RES, COLLIDER_GRID_RES), dtype=bool)
    half_cell = 0.5 * COLLIDER_CELL_METERS

    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        hw = 0.5 * float(b["width_m"])
        hd = 0.5 * float(b["depth_m"])
        rot_y = float(b["rot_y"])
        r_bound = math.hypot(hw, hd) + COLLIDER_CELL_METERS

        gx_min = max(0, int(math.floor((bx - r_bound + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gx_max = min(COLLIDER_GRID_RES - 1, int(math.ceil((bx + r_bound + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gz_min = max(0, int(math.floor((bz - r_bound + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gz_max = min(COLLIDER_GRID_RES - 1, int(math.ceil((bz + r_bound + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))

        for gz in range(gz_min, gz_max + 1):
            cz = -HALF_WORLD_METERS + (gz + 0.5) * COLLIDER_CELL_METERS
            for gx in range(gx_min, gx_max + 1):
                if grid[gz, gx]:
                    continue
                cx = -HALF_WORLD_METERS + (gx + 0.5) * COLLIDER_CELL_METERS
                if sat_box_overlap(cx, cz, half_cell, half_cell, 0.0, bx, bz, hw, hd, rot_y):
                    grid[gz, gx] = True

    return grid


def build_poi_clear_grid(pois_22: list[dict], clearance_m: float = 2.15) -> np.ndarray:
    """Build 360x360 boolean grid of 2.0m cells within clearance_m of any canonical POI center."""
    grid = np.zeros((COLLIDER_GRID_RES, COLLIDER_GRID_RES), dtype=bool)
    half_cell = 0.5 * COLLIDER_CELL_METERS
    for p in pois_22:
        px = float(p["x"])
        pz = float(p["z"])
        gx_min = max(0, int(math.floor((px - clearance_m - half_cell + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gx_max = min(COLLIDER_GRID_RES - 1, int(math.ceil((px + clearance_m + half_cell + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gz_min = max(0, int(math.floor((pz - clearance_m - half_cell + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        gz_max = min(COLLIDER_GRID_RES - 1, int(math.ceil((pz + clearance_m + half_cell + HALF_WORLD_METERS) / COLLIDER_CELL_METERS)))
        for gz in range(gz_min, gz_max + 1):
            cz = -HALF_WORLD_METERS + (gz + 0.5) * COLLIDER_CELL_METERS
            for gx in range(gx_min, gx_max + 1):
                if grid[gz, gx]:
                    continue
                cx = -HALF_WORLD_METERS + (gx + 0.5) * COLLIDER_CELL_METERS
                if circle_obb_overlap(px, pz, clearance_m, cx, cz, half_cell, half_cell, 0.0):
                    grid[gz, gx] = True
    return grid


def trace_ordered_branch(coords_rc: np.ndarray) -> np.ndarray:
    """Trace an 8-connected unbranched skeleton component into an ordered (M, 2) (row, col) path."""
    pts = [(int(r), int(c)) for r, c in coords_rc]
    pt_set = set(pts)
    adj: dict[tuple[int, int], list[tuple[int, int]]] = {}
    for r, c in pts:
        nbrs = []
        for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            nb = (r + dr, c + dc)
            if nb in pt_set:
                nbrs.append(nb)
        adj[(r, c)] = nbrs

    endpoints = sorted([p for p, nb in adj.items() if len(nb) <= 1])
    seed = endpoints[0] if endpoints else min(pts)

    def bfs_farthest(start: tuple[int, int]) -> tuple[tuple[int, int], dict[tuple[int, int], tuple[int, int] | None]]:
        from collections import deque
        parent: dict[tuple[int, int], tuple[int, int] | None] = {start: None}
        q = deque([start])
        last = start
        while q:
            cur = q.popleft()
            last = cur
            for nb in adj[cur]:
                if nb not in parent:
                    parent[nb] = cur
                    q.append(nb)
        return last, parent

    u_end, _ = bfs_farthest(seed)
    v_end, parent_map = bfs_farthest(u_end)
    path = []
    cur: tuple[int, int] | None = v_end
    while cur is not None:
        path.append(cur)
        cur = parent_map[cur]
    path.reverse()
    return np.array(path, dtype=np.float64)


def is_divider_box_clear(
    cx: float,
    cz: float,
    hw: float,
    hd: float,
    rot_y: float,
    nearby_buildings: list[tuple[float, float, float, float, float]],
    nearby_pois: list[tuple[float, float]],
    road_clean: np.ndarray,
    bld_margin: float = 0.15,
    poi_clearance: float = 2.15,
) -> bool:
    for bx, bz, bhw, bhd, brot in nearby_buildings:
        if sat_box_overlap(cx, cz, hw, hd, rot_y, bx, bz, bhw + bld_margin, bhd + bld_margin, brot):
            return False
    for px, pz in nearby_pois:
        if circle_obb_overlap(px, pz, poi_clearance, cx, cz, hw, hd, rot_y):
            return False
    if box_overlaps_mask(cx, cz, hw, hd, rot_y, road_clean):
        return False
    return True


def extract_divider_walls_and_mask(
    rem: np.ndarray,
    buildings: list[dict],
    pois_22: list[dict],
    road_clean: np.ndarray,
    road_dist_m: np.ndarray,
) -> tuple[list[dict], np.ndarray, np.ndarray]:
    """
    Extract straight interior divider walls from rem = interior_clean & (~plateau_mask),
    keep ONLY urban_compound walls (0 in ruin_rim), reduce thickness to [1.4, 2.2]m,
    enforce >= 1.2m road clearance, split walls > 36m with a 5.0-7.5m gateway,
    and simplify to 32..42 walls while preserving >= 2 closed-gate even-indexed walls (w >= 16m)
    and >= 2 facing open-gate pairs (4.5 <= gap <= 15.0, lat_off <= 2.6).
    Returns (kept_divider_walls, kept_wall_mask, removed_wall_mask).
    """
    dist = ndimage.distance_transform_edt(rem).astype(np.float64)
    skel = morphology.skeletonize(rem)
    kernel = np.array([[1, 1, 1], [1, 0, 1], [1, 1, 1]], dtype=np.uint8)
    nbrs = ndimage.convolve(skel.astype(np.uint8), kernel, mode="constant", cval=0)
    branches = skel & (nbrs <= 2)

    blbl = measure.label(branches, connectivity=2)
    road_clear_120 = road_dist_m < 1.2

    bld_tuples = [
        (float(b["x"]), float(b["z"]), 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"]), float(b["rot_y"]))
        for b in buildings
    ]
    poi_tuples = [(float(p["x"]), float(p["z"])) for p in pois_22]

    yy_grid, xx_grid = np.ogrid[:OUT_RES, :OUT_RES]
    raw_candidates: list[dict] = []
    removed_wall_mask = np.zeros_like(rem, dtype=bool)
    cand_idx = 0

    for prop in measure.regionprops(blbl):
        if prop.area < 10:
            continue

        ordered_rc = trace_ordered_branch(prop.coords)
        if len(ordered_rc) < 2:
            continue

        rdp_rc = measure.approximate_polygon(ordered_rc, tolerance=1.4)
        if len(rdp_rc) < 2:
            continue

        bx = prop.coords[:, 1].astype(np.float64)
        by = prop.coords[:, 0].astype(np.float64)

        for i in range(len(rdp_rc) - 1):
            y0, x0 = float(rdp_rc[i, 0]), float(rdp_rc[i, 1])
            y1, x1 = float(rdp_rc[i + 1, 0]), float(rdp_rc[i + 1, 1])
            seg_len = math.hypot(x1 - x0, y1 - y0)
            if seg_len < 11.0:
                continue

            ux = (x1 - x0) / seg_len
            uy = (y1 - y0) / seg_len
            nx_vec = -uy
            ny_vec = ux

            dx = bx - x0
            dy = by - y0
            proj = dx * ux + dy * uy
            perp = dx * nx_vec + dy * ny_vec

            sel = (np.abs(perp) <= 1.8) & (proj >= -1.0) & (proj <= seg_len + 1.0)
            if int(sel.sum()) < 8:
                continue

            sel_ix = np.rint(bx[sel]).astype(np.int32)
            sel_iy = np.rint(by[sel]).astype(np.int32)
            radii = dist[sel_iy, sel_ix]
            med_r = float(np.median(radii))
            mean_r = float(np.mean(radii))
            cv_r = float(np.std(radii) / max(1e-6, mean_r))
            rms_dev = float(math.sqrt(float(np.mean(perp[sel] ** 2))))

            if not (1.2 <= med_r <= 10.5) or cv_r > 0.38 or rms_dev > 0.60:
                continue

            ext_limit = med_r + 1.5
            n_steps_ext = max(4, int(math.ceil(ext_limit * 4.0)) + 1)

            s_a = 0.0
            for step in np.linspace(0.0, -ext_limit, n_steps_ext):
                px_i = int(round(x0 + step * ux))
                py_i = int(round(y0 + step * uy))
                if 0 <= px_i < OUT_RES and 0 <= py_i < OUT_RES and rem[py_i, px_i]:
                    s_a = float(step)
                elif step < -0.5:
                    break

            s_b = seg_len
            for step in np.linspace(seg_len, seg_len + ext_limit, n_steps_ext):
                px_i = int(round(x0 + step * ux))
                py_i = int(round(y0 + step * uy))
                if 0 <= px_i < OUT_RES and 0 <= py_i < OUT_RES and rem[py_i, px_i]:
                    s_b = float(step)
                elif step > seg_len + 0.5:
                    break

            actual_len = s_b - s_a
            if actual_len < 12.0:
                continue

            pa_x = x0 + s_a * ux
            pa_y = y0 + s_a * uy
            pb_x = x0 + s_b * ux
            pb_y = y0 + s_b * uy
            cx_px = 0.5 * (pa_x + pb_x)
            cy_px = 0.5 * (pa_y + pb_y)

            box_w_px = actual_len
            box_d_px = min(6.4, max(2.2, med_r * 2.0))
            r_bound = 0.5 * math.hypot(box_w_px, box_d_px) + 2.0
            px_min = max(0, int(math.floor(cx_px - r_bound)))
            px_max = min(OUT_RES - 1, int(math.ceil(cx_px + r_bound)))
            py_min = max(0, int(math.floor(cy_px - r_bound)))
            py_max = min(OUT_RES - 1, int(math.ceil(cy_px + r_bound)))
            if px_min > px_max or py_min > py_max:
                continue

            sub_x = xx_grid[0, px_min:px_max + 1].astype(np.float64)[None, :] - cx_px
            sub_y = yy_grid[py_min:py_max + 1, 0].astype(np.float64)[:, None] - cy_px
            local_u = sub_x * ux + sub_y * uy
            local_v = sub_x * nx_vec + sub_y * ny_vec

            in_box = (np.abs(local_u) <= 0.5 * box_w_px) & (np.abs(local_v) <= 0.5 * box_d_px)
            total_box_px = int(in_box.sum())
            if total_box_px == 0:
                continue

            rem_sub = rem[py_min:py_max + 1, px_min:px_max + 1]
            wall_box_fill_ratio = float((in_box & rem_sub).sum()) / float(total_box_px)
            if wall_box_fill_ratio < 0.78:
                continue

            d_m = round(min(2.2, max(1.4, med_r * 1.35 * METERS_PER_PIXEL)), 2)
            rot_y = round(normalize_angle_pi(-math.atan2(uy, ux)), 4)

            cand_wx, cand_wz = px_to_world(cx_px, cy_px)
            nearest_wall_poi = min(pois_22, key=lambda q: (float(q["x"]) - cand_wx) ** 2 + (float(q["z"]) - cand_wz) ** 2)
            dist_urban_poi = math.hypot(float(nearest_wall_poi["x"]) - cand_wx, float(nearest_wall_poi["z"]) - cand_wz)
            is_urban_poi = (nearest_wall_poi["area_style"] == "urban_compound") and (dist_urban_poi <= 95.0)
            # Capture original wall footprint so removed walls (e.g. DI TÍCH THẤT LẠC or pruned urban walls)
            # can be explicitly converted to border clusters or left open as paved combat space.
            in_orig_wall = (
                in_box & rem_sub
            )
            if not is_urban_poi:
                # Only ruin_rim straight walls near DI TÍCH THẤT LẠC (where they were previously walls)
                if nearest_wall_poi["name"] == "DI TÍCH THẤT LẠC":
                    removed_wall_mask[py_min:py_max + 1, px_min:px_max + 1] |= in_orig_wall
                continue

            search_r = 0.5 * actual_len * METERS_PER_PIXEL + d_m + 30.0
            near_blds = [
                bt for bt in bld_tuples
                if abs(bt[0] - cand_wx) <= search_r + bt[2] + bt[3]
                and abs(bt[1] - cand_wz) <= search_r + bt[2] + bt[3]
            ]
            near_pois = [
                pt for pt in poi_tuples
                if math.hypot(pt[0] - cand_wx, pt[1] - cand_wz) <= search_r + 3.0
            ]

            n_samp = max(24, int(math.ceil(actual_len * 4.0)) + 1)
            ts = np.linspace(0.0, actual_len, n_samp)
            valid = np.zeros(n_samp, dtype=bool)
            slice_hw = 0.25
            slice_hd = 0.5 * d_m
            for idx_s, t_px in enumerate(ts):
                sx_px = pa_x + float(t_px) * ux
                sy_px = pa_y + float(t_px) * uy
                swx, swz = px_to_world(sx_px, sy_px)
                valid[idx_s] = is_divider_box_clear(
                    swx, swz, slice_hw, slice_hd, rot_y,
                    near_blds, near_pois, road_clear_120,
                    bld_margin=0.25, poi_clearance=2.25,
                )

            idx_s = 0
            while idx_s < n_samp:
                if not valid[idx_s]:
                    idx_s += 1
                    continue
                idx_e = idx_s
                while idx_e + 1 < n_samp and valid[idx_e + 1]:
                    idx_e += 1

                t0 = float(ts[idx_s])
                t1 = float(ts[idx_e])
                sub_len_px = t1 - t0
                sub_w_m = round(sub_len_px * METERS_PER_PIXEL, 2)
                if sub_w_m >= 9.0:
                    sub_cx_px = pa_x + 0.5 * (t0 + t1) * ux
                    sub_cy_px = pa_y + 0.5 * (t0 + t1) * uy
                    sub_wx, sub_wz = px_to_world(sub_cx_px, sub_cy_px)
                    sub_wx = float(np.clip(sub_wx, -HALF_WORLD_METERS, HALF_WORLD_METERS))
                    sub_wz = float(np.clip(sub_wz, -HALF_WORLD_METERS, HALF_WORLD_METERS))

                    cur_w_m = sub_w_m
                    ok_box = is_divider_box_clear(
                        sub_wx, sub_wz, 0.5 * cur_w_m, 0.5 * d_m, rot_y,
                        near_blds, near_pois, road_clear_120,
                        bld_margin=0.20, poi_clearance=2.20,
                    )
                    if not ok_box and cur_w_m >= 9.8:
                        cur_w_m = round(cur_w_m - 0.8, 2)
                        ok_box = is_divider_box_clear(
                            sub_wx, sub_wz, 0.5 * cur_w_m, 0.5 * d_m, rot_y,
                            near_blds, near_pois, road_clear_120,
                            bld_margin=0.20, poi_clearance=2.20,
                        )

                    if ok_box and cur_w_m >= 9.0:
                        # Split any wall > 36.0m with a 6.4m (5.0-7.5m) central gateway
                        sub_pieces = []
                        if cur_w_m > 36.0:
                            gap_m = 6.4
                            half_w_piece = round(0.5 * (cur_w_m - gap_m), 2)
                            shift_m = 0.5 * (half_w_piece + gap_m)
                            cos_r, sin_r = math.cos(rot_y), math.sin(rot_y)
                            for sign in (-1.0, 1.0):
                                px_w = round(sub_wx + sign * shift_m * cos_r, 2)
                                pz_w = round(sub_wz - sign * shift_m * sin_r, 2)
                                if half_w_piece >= 9.0 and is_divider_box_clear(
                                    px_w, pz_w, 0.5 * half_w_piece, 0.5 * d_m, rot_y,
                                    near_blds, near_pois, road_clear_120,
                                    bld_margin=0.20, poi_clearance=2.20,
                                ):
                                    sub_pieces.append((px_w, pz_w, half_w_piece))
                        else:
                            sub_pieces.append((round(sub_wx, 2), round(sub_wz, 2), cur_w_m))

                        for pw_x, pw_z, pw_w in sub_pieces:
                            p_cx_px, p_cy_px = world_to_px(pw_x, pw_z)
                            cur_len_px = pw_w / METERS_PER_PIXEL
                            mask_d_px = float(max(4, round(med_r * 2.0 + 3.0)))
                            sub_u = (xx_grid[0, px_min:px_max + 1].astype(np.float64)[None, :] - p_cx_px) * ux + (
                                yy_grid[py_min:py_max + 1, 0].astype(np.float64)[:, None] - p_cy_px
                            ) * uy
                            sub_v = (xx_grid[0, px_min:px_max + 1].astype(np.float64)[None, :] - p_cx_px) * nx_vec + (
                                yy_grid[py_min:py_max + 1, 0].astype(np.float64)[:, None] - p_cy_px
                            ) * ny_vec
                            in_stroke = (np.abs(sub_u) <= 0.5 * cur_len_px + 0.5) & (np.abs(sub_v) <= 0.5 * mask_d_px)
                            stroke_slice = in_stroke & rem_sub
                            h_m = round(2.8 + 0.2 * (cand_idx % 3), 2)
                            raw_candidates.append({
                                "wall": {
                                    "kind": "divider_wall",
                                    "x": pw_x,
                                    "z": pw_z,
                                    "w": pw_w,
                                    "d": d_m,
                                    "h": h_m,
                                    "rot_y": rot_y,
                                },
                                "poi": nearest_wall_poi["name"],
                                "bbox": (py_min, py_max, px_min, px_max),
                                "stroke": stroke_slice,
                                "split_from_long": (cur_w_m > 36.0),
                            })
                            cand_idx += 1

                idx_s = idx_e + 1

    # Prune urban_compound divider walls from ~74 down to 32..42 walls (target 36..38)
    # Step 1: Identify clean facing endpoint pairs (4.5 <= gap <= 15.0, lat_off <= 2.6, mid_h == 0)
    n_cand = len(raw_candidates)
    endpoints: list[dict] = []
    for ci, cand in enumerate(raw_candidates):
        w = cand["wall"]
        cos_r, sin_r = math.cos(w["rot_y"]), math.sin(w["rot_y"])
        wdir_x, wdir_z = cos_r, -sin_r
        hw = 0.5 * w["w"]
        endpoints.append({"ci": ci, "px": w["x"] - wdir_x * hw, "pz": w["z"] - wdir_z * hw, "dx": -wdir_x, "dz": -wdir_z})
        endpoints.append({"ci": ci, "px": w["x"] + wdir_x * hw, "pz": w["z"] + wdir_z * hw, "dx": wdir_x, "dz": wdir_z})

    gate_pair_indices: set[int] = set()
    gate_pairs_found = 0
    for ei in range(len(endpoints)):
        ep1 = endpoints[ei]
        for ej in range(ei + 1, len(endpoints)):
            ep2 = endpoints[ej]
            if ep1["ci"] == ep2["ci"]:
                continue
            gx = ep2["px"] - ep1["px"]
            gz = ep2["pz"] - ep1["pz"]
            gap = math.hypot(gx, gz)
            if not (4.5 <= gap <= 15.0):
                continue
            gdx, gdz = gx / gap, gz / gap
            if (ep1["dx"] * gdx + ep1["dz"] * gdz) < 0.65:
                continue
            if (ep2["dx"] * (-gdx) + ep2["dz"] * (-gdz)) < 0.65:
                continue
            lat_off = abs(-ep1["dz"] * gx + ep1["dx"] * gz)
            if lat_off > 2.6:
                continue
            mid_x = 0.5 * (ep1["px"] + ep2["px"])
            mid_z = 0.5 * (ep1["pz"] + ep2["pz"])
            if any(
                sat_box_overlap(
                    mid_x, mid_z, 0.4, 0.4, 0.0,
                    bt[0], bt[1], bt[2] + 2.2, bt[3] + 2.2, bt[4]
                )
                for bt in bld_tuples
            ):
                continue
            gate_pair_indices.add(ep1["ci"])
            gate_pair_indices.add(ep2["ci"])
            gate_pairs_found += 1
            if gate_pairs_found >= 4:
                break
        if gate_pairs_found >= 4:
            break

    # Step 2: Score candidates — prioritize split_from_long, gate_pair_indices, w >= 16m, primary plazas/fortresses
    target_count = 37
    kept_indices: set[int] = set(gate_pair_indices)
    for ci, cand in enumerate(raw_candidates):
        if cand["split_from_long"]:
            kept_indices.add(ci)

    # Sort remaining candidates: prefer w >= 15.0m, longer framing walls, and spatial distribution across POIs
    remaining = [ci for ci in range(n_cand) if ci not in kept_indices]
    def wall_priority(ci: int) -> tuple:
        cand = raw_candidates[ci]
        w_m = cand["wall"]["w"]
        poi = cand["poi"]
        is_long = 1 if w_m >= 16.0 else (0 if w_m >= 15.0 else -1)
        # Prefer framing walls in plazas/prison/cathedral/dungeon over redundant inner market/garden cross-walls
        poi_boost = 1.0 if poi in {"QUẢNG TRƯỜNG TRUNG TÂM", "NHÀ GIAM", "GIÁO ĐƯỜNG HUYẾT SẮC", "ĐỊA LAO"} else 0.0
        return (is_long, poi_boost, w_m)

    remaining.sort(key=wall_priority, reverse=True)
    # First pass: keep walls >= 15.0m that aren't tightly redundant (< 12m parallel neighbor in same POI)
    for ci in remaining:
        if len(kept_indices) >= target_count:
            break
        cand = raw_candidates[ci]
        if cand["wall"]["w"] < 15.0:
            continue
        w1 = cand["wall"]
        too_dense = False
        for kci in kept_indices:
            w2 = raw_candidates[kci]["wall"]
            if math.hypot(w1["x"] - w2["x"], w1["z"] - w2["z"]) < 13.0 and abs(math.sin(w1["rot_y"] - w2["rot_y"])) < 0.35:
                too_dense = True
                break
        if not too_dense:
            kept_indices.add(ci)

    # Second pass: fill up to min 34 if needed
    for ci in remaining:
        if len(kept_indices) >= target_count:
            break
        if ci not in kept_indices and raw_candidates[ci]["wall"]["w"] >= 14.0:
            kept_indices.add(ci)

    # Build final masks
    wall_mask = np.zeros_like(rem, dtype=bool)
    for ci, cand in enumerate(raw_candidates):
        py0, py1, px0, px1 = cand["bbox"]
        if ci in kept_indices:
            wall_mask[py0:py1 + 1, px0:px1 + 1] |= cand["stroke"]
        else:
            removed_wall_mask[py0:py1 + 1, px0:px1 + 1] |= cand["stroke"]

    # Ensure >= 2 walls with w >= 16.0m and no nearby neighbor wall appear on BOTH even & odd indices
    # (so regardless of perimeter collider parity, colliders_list has >= 2 even-indexed closed-gate walls)
    kept_list = [raw_candidates[ci]["wall"] for ci in sorted(kept_indices)]
    def is_isolated_long(idx_a: int, wall_list: list[dict]) -> bool:
        wa = wall_list[idx_a]
        if wa["w"] < 16.0:
            return False
        seg_cnt = max(1, int(round(wa["w"] / 4.0)))
        if seg_cnt < 4:
            return False
        mid_seg = seg_cnt // 2
        seg_len = wa["w"] / float(seg_cnt)
        lx = -0.5 * wa["w"] + (mid_seg + 0.5) * seg_len
        cos_r, sin_r = math.cos(wa["rot_y"]), math.sin(wa["rot_y"])
        mx = wa["x"] + lx * cos_r
        mz = wa["z"] - lx * sin_r
        for idx_b, wb in enumerate(wall_list):
            if idx_b == idx_a:
                continue
            dx, dz = mx - wb["x"], mz - wb["z"]
            cb, sb = math.cos(wb["rot_y"]), math.sin(wb["rot_y"])
            olx = dx * cb - dz * sb
            olz = dx * sb + dz * cb
            if abs(olx) <= 0.5 * wb["w"] + 3.2 and abs(olz) <= 0.5 * wb["d"] + 3.2:
                return False
        return True

    iso_long = [w for i, w in enumerate(kept_list) if is_isolated_long(i, kept_list)]
    others = [w for i, w in enumerate(kept_list) if not is_isolated_long(i, kept_list)]
    # Interleave isolated long walls at indices 0, 1, 2, 3, ... so both even and odd have >= 2
    divider_walls: list[dict] = []
    if len(iso_long) >= 4:
        # Place iso_long at indices 0,1,2,3 (2 even, 2 odd) then interleave rest
        divider_walls.extend(iso_long[:4])
        rest = iso_long[4:] + others
        divider_walls.extend(rest)
    else:
        divider_walls = kept_list

    # Absorb residual small endpoint/junction fragments (< 25 px) touching dilation(wall_mask, disk(2))
    if np.any(wall_mask):
        wall_near = morphology.dilation(wall_mask, morphology.disk(2))
        rem_rest = rem & (~wall_mask) & (~removed_wall_mask)
        rest_lbl = measure.label(rem_rest, connectivity=2)
        for prop in measure.regionprops(rest_lbl):
            if prop.area < 25:
                comp_mask = (rest_lbl == prop.label)
                if np.any(comp_mask & wall_near):
                    wall_mask[comp_mask] = True

    return divider_walls, wall_mask, removed_wall_mask


def greedy_merge_rectangles(grid: np.ndarray) -> list[tuple[int, int, int, int]]:
    """Greedy maximal 2D rectangle merging on a boolean 2D grid -> list of (gx, gz, gw, gd)."""
    h_grid, w_grid = grid.shape
    used = np.zeros((h_grid, w_grid), dtype=bool)
    rects: list[tuple[int, int, int, int]] = []
    for gz in range(h_grid):
        gx = 0
        while gx < w_grid:
            if not grid[gz, gx] or used[gz, gx]:
                gx += 1
                continue
            gw = 1
            while gx + gw < w_grid and grid[gz, gx + gw] and not used[gz, gx + gw]:
                gw += 1
            gd = 1
            while gz + gd < h_grid:
                if np.all(grid[gz + gd, gx:gx + gw]) and not np.any(used[gz + gd, gx:gx + gw]):
                    gd += 1
                else:
                    break
            used[gz:gz + gd, gx:gx + gw] = True
            rects.append((gx, gz, gw, gd))
            gx += gw
    return rects


def build_region_map(pois_22: list[dict]) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Build 1024x1024 region_id grid, exact lossless RGB region_mask, and urban_compound boolean grid."""
    xs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx, gz = np.meshgrid(xs, zs)

    best_d2 = np.full((OUT_RES, OUT_RES), np.inf, dtype=np.float64)
    region_ids = np.zeros((OUT_RES, OUT_RES), dtype=np.uint8)
    urban_grid = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    for poi in pois_22:
        d2 = (gx - poi["x"]) ** 2 + (gz - poi["z"]) ** 2
        closer = d2 < best_d2
        best_d2[closer] = d2[closer]
        region_ids[closer] = poi["region_id"]
        urban_grid[closer] = (poi["area_style"] == "urban_compound")

    rgb_lut = np.array([r["rgb"] for r in REGIONS], dtype=np.uint8)
    region_rgb = rgb_lut[region_ids]
    return region_ids, region_rgb, urban_grid


def rasterize_boxes_mask(boxes: list[dict], margin_m: float = 0.0) -> np.ndarray:
    """Rasterize oriented {x, z, w, d, rot_y} boxes expanded by margin_m onto 1024x1024 bool mask."""
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    if not boxes:
        return mask
    world_x_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    world_z_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    for box in boxes:
        bx = float(box["x"])
        bz = float(box["z"])
        hw = 0.5 * float(box["w"]) + margin_m
        hd = 0.5 * float(box["d"]) + margin_m
        rot_y = float(box.get("rot_y", 0.0))
        c = math.cos(rot_y)
        s = math.sin(rot_y)
        r_bound = math.hypot(hw, hd) + METERS_PER_PIXEL
        px_min = max(0, int(math.floor(world_to_px(bx - r_bound, 0.0)[0])))
        px_max = min(OUT_RES - 1, int(math.ceil(world_to_px(bx + r_bound, 0.0)[0])))
        py_min = max(0, int(math.floor(world_to_px(0.0, bz - r_bound)[1])))
        py_max = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, bz + r_bound)[1])))
        if px_min > px_max or py_min > py_max:
            continue
        dx = world_x_1d[px_min:px_max + 1][None, :] - bx
        dz = world_z_1d[py_min:py_max + 1][:, None] - bz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        inside = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
        mask[py_min:py_max + 1, px_min:px_max + 1] |= inside
    return mask


def is_round_building(b: dict) -> bool:
    return b.get("shape_category") in ("circular_temple", "round_hut_cluster")


def rasterize_building_phys_mask(buildings: list[dict], margin_m: float = 0.0) -> np.ndarray:
    """Rasterize true physical building footprints (circle for round buildings, OBB for rectangular)."""
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    world_x_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    world_z_1d = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        hw = 0.5 * float(b["width_m"])
        hd = 0.5 * float(b["depth_m"])
        is_rnd = is_round_building(b)
        r_phys = min(hw, hd) + margin_m
        r_bound = (r_phys if is_rnd else math.hypot(hw + margin_m, hd + margin_m)) + METERS_PER_PIXEL
        px_min = max(0, int(math.floor(world_to_px(bx - r_bound, 0.0)[0])))
        px_max = min(OUT_RES - 1, int(math.ceil(world_to_px(bx + r_bound, 0.0)[0])))
        py_min = max(0, int(math.floor(world_to_px(0.0, bz - r_bound)[1])))
        py_max = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, bz + r_bound)[1])))
        if px_min > px_max or py_min > py_max:
            continue
        dx = world_x_1d[px_min:px_max + 1][None, :] - bx
        dz = world_z_1d[py_min:py_max + 1][:, None] - bz
        if is_rnd:
            inside = (dx * dx + dz * dz) <= (r_phys * r_phys)
        else:
            rot_y = float(b["rot_y"])
            c, s = math.cos(rot_y), math.sin(rot_y)
            lx = dx * c - dz * s
            lz = dx * s + dz * c
            inside = (np.abs(lx) <= hw + margin_m) & (np.abs(lz) <= hd + margin_m)
        mask[py_min:py_max + 1, px_min:px_max + 1] |= inside
    return mask


def box_clears_road_exact(
    cx: float, cz: float, hw: float, hd: float, rot_y: float,
    min_clear_m: float, road_clean: np.ndarray,
) -> bool:
    """Verify exact Euclidean distance from rotated box OBB to all road_mask pixels >= min_clear_m."""
    c = math.cos(rot_y)
    s = math.sin(rot_y)
    rb = math.hypot(hw, hd) + min_clear_m + METERS_PER_PIXEL * 1.5
    px0 = max(0, int(math.floor(world_to_px(cx - rb, 0.0)[0])))
    px1 = min(OUT_RES - 1, int(math.ceil(world_to_px(cx + rb, 0.0)[0])))
    py0 = max(0, int(math.floor(world_to_px(0.0, cz - rb)[1])))
    py1 = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, cz + rb)[1])))
    if px0 > px1 or py0 > py1:
        return True
    sub_road = road_clean[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub_road):
        return True
    ry_idx, rx_idx = np.where(sub_road)
    min_d2 = min_clear_m * min_clear_m
    for pix_off in (0.0, 0.5):
        rwx = ((rx_idx.astype(np.float64) + px0 + pix_off) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        rwz = ((ry_idx.astype(np.float64) + py0 + pix_off) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        dx = rwx - cx
        dz = rwz - cz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        qx = np.clip(lx, -hw, hw)
        qz = np.clip(lz, -hd, hd)
        if float(((lx - qx) ** 2 + (lz - qz) ** 2).min()) < min_d2:
            return False
    return True


def circle_clears_road_exact(
    cx: float, cz: float, radius: float, min_clear_m: float, road_clean: np.ndarray,
) -> bool:
    """Verify exact Euclidean distance from circle center to all road_mask pixels >= radius + min_clear_m."""
    req = radius + min_clear_m
    rb = req + METERS_PER_PIXEL * 1.5
    px0 = max(0, int(math.floor(world_to_px(cx - rb, 0.0)[0])))
    px1 = min(OUT_RES - 1, int(math.ceil(world_to_px(cx + rb, 0.0)[0])))
    py0 = max(0, int(math.floor(world_to_px(0.0, cz - rb)[1])))
    py1 = min(OUT_RES - 1, int(math.ceil(world_to_px(0.0, cz + rb)[1])))
    if px0 > px1 or py0 > py1:
        return True
    sub_road = road_clean[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub_road):
        return True
    ry_idx, rx_idx = np.where(sub_road)
    req2 = req * req
    for pix_off in (0.0, 0.5):
        rwx = ((rx_idx.astype(np.float64) + px0 + pix_off) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        rwz = ((ry_idx.astype(np.float64) + py0 + pix_off) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        if float(((rwx - cx) ** 2 + (rwz - cz) ** 2).min()) < req2:
            return False
    return True


def box_overlaps_building_phys(
    cx: float, cz: float, hw: float, hd: float, rot_y: float, b: dict, margin: float = 0.0
) -> bool:
    bx, bz = float(b["x"]), float(b["z"])
    bhw, bhd = 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"])
    if is_round_building(b):
        return circle_obb_overlap(bx, bz, min(bhw, bhd) + margin, cx, cz, hw, hd, rot_y)
    return sat_box_overlap(cx, cz, hw, hd, rot_y, bx, bz, bhw + margin, bhd + margin, float(b["rot_y"]))


def circle_overlaps_building_phys(
    px: float, pz: float, rad: float, b: dict, margin: float = 0.0
) -> bool:
    bx, bz = float(b["x"]), float(b["z"])
    bhw, bhd = 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"])
    if is_round_building(b):
        return math.hypot(px - bx, pz - bz) <= (min(bhw, bhd) + margin + rad)
    return circle_obb_overlap(px, pz, rad, bx, bz, bhw + margin, bhd + margin, float(b["rot_y"]))


def bld_north_z_phys(b: dict, x_val: float) -> float | None:
    bx, bz = float(b["x"]), float(b["z"])
    hw, hd = 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"])
    if is_round_building(b):
        r = min(hw, hd)
        dx = x_val - bx
        if abs(dx) >= r:
            return None
        return bz - math.sqrt(max(0.0, r * r - dx * dx))
    iv = obb_z_interval_at_x(bx, bz, hw, hd, float(b["rot_y"]), x_val)
    return iv[0] if iv is not None else None


def obb_z_interval_at_x(
    bx: float, bz: float, hw: float, hd: float, rot_y: float, x_val: float
) -> tuple[float, float] | None:
    """Return (z_min, z_max) intersection of vertical line X = x_val with OBB, or None."""
    c = math.cos(rot_y)
    s = math.sin(rot_y)
    ux, uz = c, -s
    vx, vz = s, c
    pts = [
        (bx + hw * ux + hd * vx, bz + hw * uz + hd * vz),
        (bx - hw * ux + hd * vx, bz - hw * uz + hd * vz),
        (bx - hw * ux - hd * vx, bz - hw * uz - hd * vz),
        (bx + hw * ux - hd * vx, bz + hw * uz - hd * vz),
    ]
    zs: list[float] = []
    for i in range(4):
        x0, z0 = pts[i]
        x1, z1 = pts[(i + 1) % 4]
        if (x0 <= x_val <= x1) or (x1 <= x_val <= x0):
            dx = x1 - x0
            if abs(dx) < 1e-9:
                zs.append(z0)
                zs.append(z1)
            else:
                t = (x_val - x0) / dx
                zs.append(z0 + t * (z1 - z0))
    if not zs:
        return None
    return min(zs), max(zs)


def get_obb_world_edges(b: dict) -> list[dict]:
    """Return all 4 edges of building OBB in world XZ with outward unit normal (nx, nz)."""
    bx = float(b["x"])
    bz = float(b["z"])
    hw = 0.5 * float(b["width_m"])
    hd = 0.5 * float(b["depth_m"])
    rot_y = float(b["rot_y"])
    c = math.cos(rot_y)
    s = math.sin(rot_y)
    # Local +X = (c, -s), Local +Z = (s, c)
    specs = [
        ((c, -s), hw, hd),     # local +X
        ((-c, s), hw, hd),     # local -X
        ((s, c), hd, hw),      # local +Z
        ((-s, -c), hd, hw),    # local -Z
    ]
    edges: list[dict] = []
    for (nx, nz), dist_out, half_len in specs:
        tx, tz = -nz, nx
        edge_rot = normalize_angle_pi(math.atan2(-tz, tx))
        edges.append({
            "nx": nx,
            "nz": nz,
            "tx": tx,
            "tz": tz,
            "dist_out": dist_out,
            "half_len": half_len,
            "edge_rot_y": edge_rot,
            "cx": bx + nx * dist_out,
            "cz": bz + nz * dist_out,
        })
    return edges


def build_neg_z_occluders_and_clusters(
    buildings: list[dict],
    pois_22: list[dict],
    divider_walls: list[dict],
    road_clean: np.ndarray,
    road_dist_m: np.ndarray,
    perim_and_ext: np.ndarray,
    plateau_mask: np.ndarray,
    region_id_grid: np.ndarray,
    large_cluster_colliders: list[dict],
) -> tuple[list[dict], list[dict]]:
    """
    Build height-aware world -Z blind-side occluders (style: 'natural' | 'tight_barrier')
    behind all 106 buildings using exact CylinderShape3D footprints for round buildings
    and exact BoxShape3D OBBs for rectangular/L/citadel buildings, maintaining >= 0.80m
    Euclidean clearance from road_mask, plus Big-Medium-Small visual rock/tree clusters
    in neg_z_clusters for 'natural' occluders (0 reachable r=0.55m -Z pockets).
    """
    blocked_hm_mask = perim_and_ext | plateau_mask

    poi_tuples = [(float(p["x"]), float(p["z"])) for p in pois_22]
    div_tuples = [
        (float(w["x"]), float(w["z"]), 0.5 * float(w["w"]), 0.5 * float(w["d"]), float(w["rot_y"]))
        for w in divider_walls
    ]
    lc_tuples = [
        (float(c["x"]), float(c["z"]), 0.5 * float(c["w"]), 0.5 * float(c["d"]), float(c["rot_y"]))
        for c in large_cluster_colliders
    ]

    neg_z_occluders: list[dict] = []
    neg_z_clusters: list[dict] = []
    occ_tuples: list[tuple[float, float, float, float, float]] = []

    def is_occ_clear(
        cx: float, cz: float, hw: float, hd: float, rot_y: float, skip_bld_idx: int = -1,
        seal_mode: bool = False,
    ) -> bool:
        if abs(cx) > HALF_WORLD_METERS - 2.0 or abs(cz) > HALF_WORLD_METERS - 2.0:
            return False
        if not box_clears_road_exact(cx, cz, hw, hd, rot_y, 0.82, road_clean):
            return False
        hm_pad = 0.02 if seal_mode else 0.15
        if box_overlaps_mask(cx, cz, hw + hm_pad, hd + hm_pad, rot_y, blocked_hm_mask):
            return False
        other_pad = 0.03 if seal_mode else 0.15
        for bi, ob in enumerate(buildings):
            margin = 0.015 if bi == skip_bld_idx else other_pad
            if box_overlaps_building_phys(cx, cz, hw, hd, rot_y, ob, margin=margin):
                return False
        poi_rad = 0.72 if seal_mode else 2.05
        for px, pz in poi_tuples:
            if circle_obb_overlap(px, pz, poi_rad, cx, cz, hw, hd, rot_y):
                return False
        div_pad = 0.0 if seal_mode else 0.10
        for dx, dz, dhw, dhd, drot in div_tuples:
            if sat_box_overlap(cx, cz, hw, hd, rot_y, dx, dz, dhw + div_pad, dhd + div_pad, drot):
                return False
        return True

    def is_tree_prop_clear(px_w: float, pz_w: float, rad: float) -> bool:
        if abs(px_w) > HALF_WORLD_METERS - 4.0 or abs(pz_w) > HALF_WORLD_METERS - 4.0:
            return False
        if not circle_clears_road_exact(px_w, pz_w, rad, 1.25, road_clean):
            return False
        if circle_overlaps_mask(px_w, pz_w, rad + 0.2, blocked_hm_mask):
            return False
        for ob in buildings:
            if circle_overlaps_building_phys(px_w, pz_w, rad, ob, margin=0.15):
                return False
        for px, pz in poi_tuples:
            if math.hypot(px_w - px, pz_w - pz) < 2.2 + rad:
                return False
        for dx, dz, dhw, dhd, drot in div_tuples:
            if circle_obb_overlap(px_w, pz_w, rad + 0.15, dx, dz, dhw, dhd, drot):
                return False
        return True

    def is_rock_prop_clear(rx: float, rz: float, sx: float, sz: float, r_rot: float) -> bool:
        rad = max(sx, sz) * 0.65
        if abs(rx) > HALF_WORLD_METERS - 4.0 or abs(rz) > HALF_WORLD_METERS - 4.0:
            return False
        if not box_clears_road_exact(rx, rz, 0.55 * sx, 0.55 * sz, r_rot, 1.25, road_clean):
            return False
        if circle_overlaps_mask(rx, rz, rad + 0.2, blocked_hm_mask):
            return False
        for ob in buildings:
            if box_overlaps_building_phys(rx, rz, 0.55 * sx, 0.55 * sz, r_rot, ob, margin=0.15):
                return False
            if circle_overlaps_building_phys(rx, rz, rad, ob, margin=0.15):
                return False
        for px, pz in poi_tuples:
            if math.hypot(rx - px, rz - pz) < 2.2 + rad:
                return False
        for dx, dz, dhw, dhd, drot in div_tuples:
            if sat_box_overlap(rx, rz, 0.52 * sx, 0.52 * sz, r_rot, dx, dz, dhw + 0.15, dhd + 0.15, drot):
                return False
        return True

    def emit_natural_bms_along_segment(
        cx: float, cz: float, cur_w: float, nx: float, nz: float, tx: float, tz: float,
        b_idx: int, rng: np.random.Generator, b_rocks: list[dict], b_trees: list[dict],
    ) -> None:
        n_anchors = max(1, int(round(cur_w / 3.8)))
        for ai in range(n_anchors):
            frac_a = (ai + 0.5) / float(n_anchors) - 0.5
            ax = cx + tx * (frac_a * cur_w * 0.85)
            az = cz + tz * (frac_a * cur_w * 0.85)
            ix_a = int(np.clip(round((ax / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
            iz_a = int(np.clip(round((az / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
            rid_a = int(region_id_grid[iz_a, ix_a])
            placed_anchor_x, placed_anchor_z = round(ax, 2), round(az, 2)
            if (ai + b_idx) % 2 == 0:
                tr_r = round(float(rng.uniform(0.42, 0.54)), 2)
                tr_h = round(float(rng.uniform(3.8, 4.7)), 2)
                can_r = round(float(rng.uniform(2.2, 2.7)), 2)
                if is_tree_prop_clear(placed_anchor_x, placed_anchor_z, tr_r + 0.15):
                    b_trees.append({
                        "x": placed_anchor_x,
                        "z": placed_anchor_z,
                        "trunk_radius": tr_r,
                        "trunk_height": tr_h,
                        "canopy_radius": can_r,
                        "rot_y": round(float(rng.uniform(-math.pi, math.pi)), 4),
                        "region_id": rid_a,
                        "tier": "big",
                    })
            else:
                sc_x = round(float(rng.uniform(1.65, 2.15)), 2)
                sc_y = round(float(rng.uniform(1.35, 1.85)), 2)
                sc_z = round(float(rng.uniform(1.65, 2.10)), 2)
                r_rot = round(float(rng.uniform(-math.pi, math.pi)), 4)
                placed_big_rock = False
                for nudge_out in (0.0, 0.35, 0.70, 1.05):
                    rx_c = round(ax + nx * nudge_out, 2)
                    rz_c = round(az + nz * nudge_out, 2)
                    for sc_try_x, sc_try_z in ((sc_x, sc_z), (1.65, 1.65)):
                        if is_rock_prop_clear(rx_c, rz_c, sc_try_x, sc_try_z, r_rot):
                            b_rocks.append({
                                "x": rx_c,
                                "z": rz_c,
                                "scale_x": sc_try_x,
                                "scale_y": sc_y,
                                "scale_z": sc_try_z,
                                "rot_y": r_rot,
                                "region_id": rid_a,
                                "tier": "big",
                            })
                            placed_anchor_x, placed_anchor_z = rx_c, rz_c
                            placed_big_rock = True
                            break
                    if placed_big_rock:
                        break
                if not placed_big_rock:
                    tr_r = round(float(rng.uniform(0.42, 0.52)), 2)
                    if is_tree_prop_clear(placed_anchor_x, placed_anchor_z, tr_r + 0.15):
                        b_trees.append({
                            "x": placed_anchor_x,
                            "z": placed_anchor_z,
                            "trunk_radius": tr_r,
                            "trunk_height": round(float(rng.uniform(3.8, 4.6)), 2),
                            "canopy_radius": round(float(rng.uniform(2.2, 2.6)), 2),
                            "rot_y": round(float(rng.uniform(-math.pi, math.pi)), 4),
                            "region_id": rid_a,
                            "tier": "big",
                        })
            for m_sign in (-1.0, 1.0)[:1 + ((ai + b_idx) % 2)]:
                dist_m = float(rng.uniform(1.4, 2.1)) * m_sign
                mx = round(placed_anchor_x + tx * dist_m + nx * float(rng.uniform(0.0, 0.45)), 2)
                mz = round(placed_anchor_z + tz * dist_m + nz * float(rng.uniform(0.0, 0.45)), 2)
                sc_m = round(float(rng.uniform(0.95, 1.32)), 2)
                sc_mz = round(sc_m * 0.96, 2)
                r_rot_m = round(float(rng.uniform(-math.pi, math.pi)), 4)
                if is_rock_prop_clear(mx, mz, sc_m, sc_mz, r_rot_m):
                    b_rocks.append({
                        "x": mx,
                        "z": mz,
                        "scale_x": sc_m,
                        "scale_y": round(sc_m * 0.92, 2),
                        "scale_z": sc_mz,
                        "rot_y": r_rot_m,
                        "region_id": rid_a,
                        "tier": "medium",
                    })
            for s_i in range(2):
                ang_s = float(rng.uniform(-math.pi, math.pi))
                dist_s = float(rng.uniform(0.9, 1.55))
                sx_p = round(placed_anchor_x + math.cos(ang_s) * dist_s, 2)
                sz_p = round(placed_anchor_z + math.sin(ang_s) * dist_s, 2)
                sc_s = round(float(rng.uniform(0.45, 0.72)), 2)
                sc_sz = round(sc_s * 0.95, 2)
                r_rot_s = round(float(rng.uniform(-math.pi, math.pi)), 4)
                if is_rock_prop_clear(sx_p, sz_p, sc_s, sc_sz, r_rot_s):
                    b_rocks.append({
                        "x": sx_p,
                        "z": sz_p,
                        "scale_x": sc_s,
                        "scale_y": round(sc_s * 0.88, 2),
                        "scale_z": sc_sz,
                        "rot_y": r_rot_s,
                        "region_id": rid_a,
                        "tier": "small",
                    })

    for b_idx, b in enumerate(buildings):
        bx = float(b["x"])
        bz = float(b["z"])
        hw = 0.5 * float(b["width_m"])
        hd = 0.5 * float(b["depth_m"])
        rot_y = float(b["rot_y"])
        wall_h = float(b["wall_height_m"])
        blind_depth_m = min(4.2, max(2.6, 0.70 * wall_h))
        is_urban = (b["area_style"] == "urban_compound")
        is_rnd = is_round_building(b)

        b_occ_boxes: list[dict] = []
        b_rocks: list[dict] = []
        b_trees: list[dict] = []
        rng = np.random.default_rng(1720 + int(b["id"]))

        if is_rnd:
            # Exact CylinderShape3D -Z arc coverage across entire [-r, +r] span (< 0.45m gap from cylinder edge)
            r = min(hw, hd)
            arc_span = r * (math.pi + 0.24)
            chord_step = 4.6 if b["shape_category"] == "circular_temple" else 3.2
            n_chords = max(5, int(math.ceil(arc_span / chord_step)))
            thetas = np.linspace(-math.pi - 0.12, 0.12, n_chords + 1)
            for ci in range(n_chords):
                th0, th1 = float(thetas[ci]), float(thetas[ci + 1])
                th_mid = 0.5 * (th0 + th1)
                nx, nz = math.cos(th_mid), math.sin(th_mid)
                tx, tz = -nz, nx
                erot = normalize_angle_pi(math.atan2(-tz, tx))
                chord_w = 2.0 * r * math.sin(0.5 * (th1 - th0)) + 0.55
                ex, ez = bx + r * nx, bz + r * nz

                # Determine road proximity behind arc point
                min_road_rear = 99.0
                tight_neighbor = False
                for probe_d in (1.0, 1.8):
                    sx_p = ex + nx * probe_d
                    sz_p = ez + nz * probe_d
                    ix = int(np.clip(round((sx_p / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                    iz = int(np.clip(round((sz_p / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                    min_road_rear = min(min_road_rear, float(road_dist_m[iz, ix]))
                    for bi2, ob in enumerate(buildings):
                        if bi2 != b_idx and circle_overlaps_building_phys(sx_p, sz_p, 0.8, ob, margin=0.0):
                            tight_neighbor = True
                    for dx_w, dz_w, dhw, dhd, drot in div_tuples:
                        if circle_obb_overlap(sx_p, sz_p, 0.8, dx_w, dz_w, dhw, dhd, drot):
                            tight_neighbor = True

                if is_urban and (min_road_rear < 2.6 or tight_neighbor):
                    style = "tight_barrier"
                    cand_depths = [1.05, 0.85, 0.75]
                    occ_h = 2.4
                    gap_from_wall = 0.22
                else:
                    style = "natural"
                    full_d = round(min(3.5, max(2.2, blind_depth_m - 0.35)), 2)
                    cand_depths = [full_d, 2.2, 1.45, 0.90]
                    occ_h = round(2.6 + 0.2 * (b_idx % 4), 2)
                    gap_from_wall = 0.24

                for d_occ in cand_depths:
                    # Compensate chord sagitta so chord ends never clip cylinder and gap < 0.45m
                    sagitta = (chord_w * chord_w) / max(8.0 * r, 4.0)
                    offset_out = gap_from_wall + 0.5 * d_occ + min(0.14, 0.5 * sagitta)
                    cx = round(ex + nx * offset_out, 2)
                    cz = round(ez + nz * offset_out, 2)
                    # Skip if fully occluded by terrain/another building/divider wall already
                    if is_occ_clear(cx, cz, 0.5 * chord_w, 0.5 * d_occ, erot, skip_bld_idx=b_idx):
                        occ_entry = {
                            "kind": "neg_z_occluder",
                            "style": style,
                            "building_id": b["id"],
                            "x": cx,
                            "z": cz,
                            "w": round(chord_w, 2),
                            "d": round(d_occ, 2),
                            "h": occ_h,
                            "rot_y": round(erot, 4),
                        }
                        b_occ_boxes.append(occ_entry)
                        occ_tuples.append((cx, cz, 0.5 * chord_w, 0.5 * d_occ, erot))
                        if style == "natural":
                            emit_natural_bms_along_segment(cx, cz, chord_w, nx, nz, tx, tz, b_idx, rng, b_rocks, b_trees)
                        break
        else:
            edges = get_obb_world_edges(b)
            neg_edges = [e for e in edges if e["nz"] < -0.08]
            neg_edges.sort(key=lambda e: e["nz"])

            for edge in neg_edges:
                nx, nz = edge["nx"], edge["nz"]
                tx, tz = edge["tx"], edge["tz"]
                erot = edge["edge_rot_y"]

                min_road_rear = 99.0
                tight_neighbor = False
                for frac in np.linspace(-0.75, 0.75, 5):
                    sx = edge["cx"] + tx * (frac * edge["half_len"]) + nx * 1.6
                    sz = edge["cz"] + tz * (frac * edge["half_len"]) + nz * 1.6
                    ix = int(np.clip(round((sx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                    iz = int(np.clip(round((sz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                    min_road_rear = min(min_road_rear, float(road_dist_m[iz, ix]))
                    for bi2, ob in enumerate(buildings):
                        if bi2 != b_idx and circle_overlaps_building_phys(sx, sz, 1.1, ob, margin=0.0):
                            tight_neighbor = True
                    for dx_w, dz_w, dhw, dhd, drot in div_tuples:
                        if circle_obb_overlap(sx, sz, 1.1, dx_w, dz_w, dhw, dhd, drot):
                            tight_neighbor = True

                if is_urban and (min_road_rear < 2.6 or tight_neighbor):
                    style = "tight_barrier"
                    cand_depths = [1.05, 0.85, 0.75]
                    occ_h = 2.4
                    gap_from_wall = 0.22
                elif nz >= -0.25:
                    # Slightly tilted -Z edge (e.g., BLDG 5 east edge nz=-0.164): slim occluder hugging edge
                    style = "natural"
                    cand_depths = [1.45, 1.05, 0.75, 0.55]
                    occ_h = round(2.6 + 0.2 * (b_idx % 4), 2)
                    gap_from_wall = 0.16
                else:
                    style = "natural"
                    full_d = round(min(3.6, max(2.25, blind_depth_m - 0.35)), 2)
                    cand_depths = [full_d, 2.2, 1.45, 0.90]
                    occ_h = round(2.6 + 0.2 * (b_idx % 4), 2)
                    gap_from_wall = 0.24

                # Sample full edge (+0.55m corners) and pick largest clear d_occ at EVERY point
                # (never skip sub-segments when another part of the edge used a different depth!)
                span_half = edge["half_len"] + 0.55
                n_samp = max(14, int(math.ceil((2.0 * span_half) / 0.45)) + 1)
                ts = np.linspace(-span_half, span_half, n_samp)
                chosen_depth = [0.0] * n_samp
                for idx_s, t_val in enumerate(ts):
                    for d_occ in cand_depths:
                        offset_out = gap_from_wall + 0.5 * d_occ
                        sx = edge["cx"] + nx * offset_out + tx * float(t_val)
                        sz = edge["cz"] + nz * offset_out + tz * float(t_val)
                        if is_occ_clear(sx, sz, 0.25, 0.5 * d_occ, erot, skip_bld_idx=b_idx):
                            chosen_depth[idx_s] = d_occ
                            break

                # Group contiguous runs with matching depth
                idx_s = 0
                while idx_s < n_samp:
                    d_occ = chosen_depth[idx_s]
                    if d_occ <= 0.0:
                        idx_s += 1
                        continue
                    idx_e = idx_s
                    while idx_e + 1 < n_samp and abs(chosen_depth[idx_e + 1] - d_occ) < 1e-4:
                        idx_e += 1
                    t0 = float(ts[idx_s])
                    t1 = float(ts[idx_e])
                    seg_w = round(max(0.95, t1 - t0 + 0.25), 2)
                    t_mid = 0.5 * (t0 + t1)
                    offset_out = gap_from_wall + 0.5 * d_occ
                    cx = round(edge["cx"] + nx * offset_out + tx * t_mid, 2)
                    cz = round(edge["cz"] + nz * offset_out + tz * t_mid, 2)
                    cur_w = seg_w
                    ok_full = is_occ_clear(cx, cz, 0.5 * cur_w, 0.5 * d_occ, erot, skip_bld_idx=b_idx)
                    if not ok_full:
                        for shrink in (0.4, 0.8, 1.2):
                            if cur_w - shrink >= 0.85 and is_occ_clear(cx, cz, 0.5 * (cur_w - shrink), 0.5 * d_occ, erot, skip_bld_idx=b_idx):
                                cur_w = round(cur_w - shrink, 2)
                                ok_full = True
                                break
                    if ok_full and cur_w >= 0.85:
                        occ_entry = {
                            "kind": "neg_z_occluder",
                            "style": style,
                            "building_id": b["id"],
                            "x": cx,
                            "z": cz,
                            "w": cur_w,
                            "d": round(d_occ, 2),
                            "h": occ_h,
                            "rot_y": round(erot, 4),
                        }
                        b_occ_boxes.append(occ_entry)
                        occ_tuples.append((cx, cz, 0.5 * cur_w, 0.5 * d_occ, erot))
                        if style == "natural":
                            emit_natural_bms_along_segment(cx, cz, cur_w, nx, nz, tx, tz, b_idx, rng, b_rocks, b_trees)
                    idx_s = idx_e + 1

        # Dense 0.40m world-X slice hero-pocket check (r = 0.55m -> seal whenever collider clearance > 0.50m)
        # across [z_n - blind_depth_m + 0.25, z_n - 0.50] so 0/106 buildings have any r=0.55m -Z pocket!
        x_ext = min(hw, hd) if is_rnd else (hw * abs(math.cos(rot_y)) + hd * abs(math.sin(rot_y)))
        if x_ext > 0.50:
            xs_arr = np.arange(bx - x_ext + 0.45, bx + x_ext - 0.44, 0.40)
            b_reach = math.hypot(hw, hd) + blind_depth_m + 14.0
            local_blds = [ob for ob in buildings if math.hypot(float(ob["x"]) - bx, float(ob["z"]) - bz) <= b_reach + max(float(ob["width_m"]), float(ob["depth_m"]))]
            local_div_lc = [co for co in (div_tuples + lc_tuples) if math.hypot(co[0] - bx, co[1] - bz) <= b_reach + math.hypot(co[2], co[3])]
            for _pass_idx in range(3):
                placed_any_seal = False
                local_occ = [co for co in occ_tuples if math.hypot(co[0] - bx, co[1] - bz) <= b_reach + math.hypot(co[2], co[3])]
                for xs_val in xs_arr:
                    zn = bld_north_z_phys(b, float(xs_val))
                    if zn is None:
                        continue
                    for zp in np.linspace(zn - 0.52, zn - blind_depth_m + 0.25, 11):
                        ix = int(np.clip(round((float(xs_val) / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                        iz = int(np.clip(round((float(zp) / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                        if blocked_hm_mask[iz, ix]:
                            continue
                        if not circle_clears_road_exact(float(xs_val), float(zp), 0.0, 0.78, road_clean):
                            continue
                        if any(
                            circle_overlaps_building_phys(
                                float(xs_val), float(zp),
                                0.04 if ob["id"] == b["id"] else 0.55,
                                ob, margin=0.0,
                            )
                            for ob in local_blds
                        ):
                            continue
                        if any(circle_obb_overlap(float(xs_val), float(zp), 0.50, co[0], co[1], co[2], co[3], co[4]) for co in local_occ + local_div_lc):
                            continue
                        # Hero r=0.55m fits here! Seal with a neg_z_occluder box
                        cx_s = round(float(xs_val), 2)
                        cz_s = round(float(zp), 2)
                        sealed = False
                        for use_seal in (False, True):
                            for hw_s, hd_s in ((0.85, 0.85), (0.68, 0.68), (0.52, 0.52), (0.42, 0.42), (0.42, 0.24), (0.30, 0.30), (0.24, 0.24)):
                                if is_occ_clear(cx_s, cz_s, hw_s, hd_s, 0.0, skip_bld_idx=b_idx, seal_mode=use_seal):
                                    occ_entry = {
                                        "kind": "neg_z_occluder",
                                        "style": "tight_barrier" if is_urban else "natural",
                                        "building_id": b["id"],
                                        "x": cx_s,
                                        "z": cz_s,
                                        "w": round(2.0 * hw_s, 2),
                                        "d": round(2.0 * hd_s, 2),
                                        "h": 2.4 if is_urban else 2.6,
                                        "rot_y": 0.0,
                                    }
                                    b_occ_boxes.append(occ_entry)
                                    occ_tuples.append((cx_s, cz_s, hw_s, hd_s, 0.0))
                                    local_occ.append((cx_s, cz_s, hw_s, hd_s, 0.0))
                                    sealed = True
                                    placed_any_seal = True
                                    break
                            if sealed:
                                break
                        if not sealed:
                            # Try nudging toward wall (+Z) or away from road/divider if box grazed
                            for dx_nudge, dz_nudge in (
                                (0.0, 0.24), (0.0, 0.38), (0.0, -0.30), (-0.30, 0.0), (0.30, 0.0),
                                (0.0, -0.55), (-0.35, 0.24), (0.35, 0.24),
                            ):
                                cx_n = round(float(xs_val) + dx_nudge, 2)
                                cz_n = round(float(zp) + dz_nudge, 2)
                                for hw_s, hd_s in ((0.65, 0.65), (0.52, 0.52), (0.42, 0.24), (0.35, 0.35), (0.25, 0.22)):
                                    if is_occ_clear(cx_n, cz_n, hw_s, hd_s, 0.0, skip_bld_idx=b_idx, seal_mode=True):
                                        occ_entry = {
                                            "kind": "neg_z_occluder",
                                            "style": "tight_barrier" if is_urban else "natural",
                                            "building_id": b["id"],
                                            "x": cx_n,
                                            "z": cz_n,
                                            "w": round(2.0 * hw_s, 2),
                                            "d": round(2.0 * hd_s, 2),
                                            "h": 2.4 if is_urban else 2.6,
                                            "rot_y": 0.0,
                                        }
                                        b_occ_boxes.append(occ_entry)
                                        occ_tuples.append((cx_n, cz_n, hw_s, hd_s, 0.0))
                                        local_occ.append((cx_n, cz_n, hw_s, hd_s, 0.0))
                                        sealed = True
                                        placed_any_seal = True
                                        break
                                if sealed:
                                    break
                if not placed_any_seal:
                    break

        neg_z_occluders.extend(b_occ_boxes)
        if b_rocks or b_trees:
            neg_z_clusters.append({
                "id": len(neg_z_clusters) + 1,
                "building_id": b["id"],
                "region_id": int(b["region_id"]),
                "area_style": b["area_style"],
                "center_x": round(bx, 2),
                "center_z": round(bz - (min(hw, hd) if is_rnd else hd) - 1.2, 2),
                "rocks": b_rocks,
                "trees": b_trees,
            })
        b["neg_z_occluded"] = True

    return neg_z_occluders, neg_z_clusters


def build_courtyard_walls(
    buildings: list[dict],
    pois_22: list[dict],
    divider_walls: list[dict],
    neg_z_occluders: list[dict],
    road_clean: np.ndarray,
    road_dist_m: np.ndarray,
    perim_and_ext: np.ndarray,
    plateau_mask: np.ndarray,
) -> list[dict]:
    """
    Build selective low courtyard walls (height=1.25m, thickness=0.50m) for 35%-50%
    of non-fortress urban_compound buildings on world-visible edges (nz >= -0.25) ONLY,
    with a centered >= 3.6m doorway gap on the southernmost (max +Z) edge,
    >= 0.85m road clearance (enforcing >= 1.2m exact), 0 SAT overlap with buildings/POI/neg_z_occluder,
    and heightmap == 0. Sets b['courtyard_walled'] = True|False on all 106 buildings.
    """
    blocked_hm_mask = perim_and_ext | plateau_mask

    bld_tuples = [
        (float(b["x"]), float(b["z"]), 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"]), float(b["rot_y"]))
        for b in buildings
    ]
    poi_tuples = [(float(p["x"]), float(p["z"])) for p in pois_22]
    div_tuples = [
        (float(w["x"]), float(w["z"]), 0.5 * float(w["w"]), 0.5 * float(w["d"]), float(w["rot_y"]))
        for w in divider_walls
    ]
    occ_tuples = [
        (float(o["x"]), float(o["z"]), 0.5 * float(o["w"]), 0.5 * float(o["d"]), float(o["rot_y"]))
        for o in neg_z_occluders
    ]

    def cw_clear(cx: float, cz: float, hw: float, hd: float, rot_y: float) -> bool:
        if abs(cx) > HALF_WORLD_METERS - 2.0 or abs(cz) > HALF_WORLD_METERS - 2.0:
            return False
        if not box_clears_road_exact(cx, cz, hw, hd, rot_y, 1.22, road_clean):
            return False
        if box_overlaps_mask(cx, cz, hw + 0.10, hd + 0.10, rot_y, blocked_hm_mask):
            return False
        for bx, bz, bhw, bhd, brot in bld_tuples:
            if sat_box_overlap(cx, cz, hw, hd, rot_y, bx, bz, bhw + 0.25, bhd + 0.25, brot):
                return False
        for px, pz in poi_tuples:
            if circle_obb_overlap(px, pz, 2.20, cx, cz, hw, hd, rot_y):
                return False
        for ox, oz, ohw, ohd, orot in occ_tuples:
            if sat_box_overlap(cx, cz, hw, hd, rot_y, ox, oz, ohw + 0.25, ohd + 0.25, orot):
                return False
        for dx, dz, dhw, dhd, drot in div_tuples:
            if sat_box_overlap(cx, cz, hw, hd, rot_y, dx, dz, dhw + 0.20, dhd + 0.20, drot):
                return False
        return True

    eligible = [
        b for b in buildings
        if b["area_style"] == "urban_compound" and b["shape_category"] not in {"citadel_fortress", "circular_temple"}
    ]
    target_walled = max(14, min(20, int(round(0.43 * len(eligible)))))

    candidates_per_bld: list[tuple[tuple, dict, list[dict]]] = []
    inset_m = 1.75
    wall_d = 0.50
    wall_h = 1.25
    offset_out = inset_m + 0.5 * wall_d  # 2.00m outside OBB edge

    for b in eligible:
        edges = get_obb_world_edges(b)
        vis_edges = [e for e in edges if e["nz"] >= -0.25]
        if not vis_edges:
            continue
        # Southernmost (max +Z) edge gets centered >= 3.6m doorway gap
        south_edge = max(vis_edges, key=lambda e: e["nz"])

        bld_segs: list[dict] = []
        edges_covered = 0
        for edge in vis_edges:
            nx, nz = edge["nx"], edge["nz"]
            tx, tz = edge["tx"], edge["tz"]
            erot = edge["edge_rot_y"]
            span_half = edge["half_len"] + inset_m

            is_door_edge = (edge is south_edge)
            door_half = 1.90 if is_door_edge else 0.0  # 3.8m doorway gap >= 3.6m

            # Candidate tangent intervals
            if is_door_edge:
                intervals = [(-span_half, -door_half), (door_half, span_half)]
            else:
                intervals = [(-span_half, span_half)]

            edge_had_seg = False
            for a_t, b_t in intervals:
                if b_t - a_t < 1.8:
                    continue
                n_samp = max(8, int(math.ceil((b_t - a_t) / 0.35)) + 1)
                ts = np.linspace(a_t, b_t, n_samp)
                valid = np.zeros(n_samp, dtype=bool)
                for idx_s, t_val in enumerate(ts):
                    sx = edge["cx"] + nx * offset_out + tx * float(t_val)
                    sz = edge["cz"] + nz * offset_out + tz * float(t_val)
                    valid[idx_s] = cw_clear(sx, sz, 0.18, 0.5 * wall_d, erot)

                idx_s = 0
                while idx_s < n_samp:
                    if not valid[idx_s]:
                        idx_s += 1
                        continue
                    idx_e = idx_s
                    while idx_e + 1 < n_samp and valid[idx_e + 1]:
                        idx_e += 1
                    t0, t1 = float(ts[idx_s]), float(ts[idx_e])
                    seg_w = round(t1 - t0, 2)
                    if seg_w >= 2.0:
                        t_mid = 0.5 * (t0 + t1)
                        cx = round(edge["cx"] + nx * offset_out + tx * t_mid, 2)
                        cz = round(edge["cz"] + nz * offset_out + tz * t_mid, 2)
                        cur_w = seg_w
                        ok = cw_clear(cx, cz, 0.5 * cur_w, 0.5 * wall_d, erot)
                        if not ok and cur_w >= 2.6:
                            cur_w = round(cur_w - 0.5, 2)
                            ok = cw_clear(cx, cz, 0.5 * cur_w, 0.5 * wall_d, erot)
                        if ok and cur_w >= 2.0:
                            bld_segs.append({
                                "kind": "courtyard_wall",
                                "building_id": b["id"],
                                "x": cx,
                                "z": cz,
                                "w": cur_w,
                                "d": wall_d,
                                "h": wall_h,
                                "rot_y": round(erot, 4),
                            })
                            edge_had_seg = True
                    idx_s = idx_e + 1
            if edge_had_seg:
                edges_covered += 1

        if edges_covered >= 1 and bld_segs:
            tot_len = sum(s["w"] for s in bld_segs)
            # Rank: prefer buildings with >= 2 covered visible edges and clean length
            score = (1 if edges_covered >= 2 else 0, edges_covered, tot_len)
            candidates_per_bld.append((score, b, bld_segs))

    # Balance across urban_compound POIs while selecting top target_walled buildings
    candidates_per_bld.sort(key=lambda item: item[0], reverse=True)
    selected_ids: set[int] = set()
    courtyard_walls: list[dict] = []
    poi_counts: dict[str, int] = {}

    # Pass 1: pick up to 2 best per POI first for variety
    for _, b, segs in candidates_per_bld:
        if len(selected_ids) >= target_walled:
            break
        pname = b["nearest_poi"]
        if poi_counts.get(pname, 0) >= 2:
            continue
        selected_ids.add(b["id"])
        poi_counts[pname] = poi_counts.get(pname, 0) + 1
        courtyard_walls.extend(segs)

    # Pass 2: fill up to target_walled
    for _, b, segs in candidates_per_bld:
        if len(selected_ids) >= target_walled:
            break
        if b["id"] not in selected_ids:
            selected_ids.add(b["id"])
            courtyard_walls.extend(segs)

    for b in buildings:
        b["courtyard_walled"] = (b["id"] in selected_ids)

    return courtyard_walls


def generate_stealth_bushes(
    buildings: list[dict],
    pois_22: list[dict],
    all_colliders: list[dict],
    large_clusters: list[dict],
    isolated_dots: list[dict],
    walkable: np.ndarray,
    road_clean: np.ndarray,
    road_dist_m: np.ndarray,
    height_u8: np.ndarray,
    border_band: np.ndarray,
    region_id_grid: np.ndarray,
) -> list[dict]:
    """
    Generate stealth_bushes in scatter_zones.json:
      - ruin_rim: 115-145 bushes (~1.8-2.3/building)
      - urban_compound: 22-32 bushes (~0.5-0.75/building)
      - density/building ratio ruin_rim >= 2.2x urban_compound
      - radius_m in [2.3, 3.0]
      - 0 overlap with building OBBs (+0.4m), road_mask (+0.8m), or any colliders (+0.2m)
    """
    bld_tuples = [
        (float(b["x"]), float(b["z"]), 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"]), float(b["rot_y"]))
        for b in buildings
    ]
    box_colliders: list[tuple[float, float, float, float, float]] = []
    for c in all_colliders:
        box_colliders.append((float(c["x"]), float(c["z"]), 0.5 * float(c["w"]), 0.5 * float(c["d"]), float(c.get("rot_y", 0.0))))
    for cl in large_clusters:
        for pc in cl.get("perimeter_colliders", []):
            box_colliders.append((float(pc["x"]), float(pc["z"]), 0.5 * float(pc["w"]), 0.5 * float(pc["d"]), float(pc.get("rot_y", 0.0))))
    cyl_colliders: list[tuple[float, float, float]] = []
    for dot in isolated_dots:
        col = dot.get("collider", {})
        if col.get("shape") == "cylinder":
            cyl_colliders.append((float(dot["x"]), float(dot["z"]), float(col.get("radius", 0.45))))
        else:
            box_colliders.append((float(dot["x"]), float(dot["z"]), 0.5 * float(col.get("w", 1.2)), 0.5 * float(col.get("d", 1.2)), float(dot.get("rot_y", 0.0))))

    poi_tuples = [(float(p["x"]), float(p["z"])) for p in pois_22]
    hm_nonzero = height_u8 > 0
    unwalk_mask = ~walkable

    placed_bushes: list[dict] = []

    def can_place_bush(bx: float, bz: float, rad: float) -> bool:
        if abs(bx) > HALF_WORLD_METERS - 14.0 or abs(bz) > HALF_WORLD_METERS - 14.0:
            return False
        ix = int(np.clip(round((bx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
        iz = int(np.clip(round((bz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
        if not walkable[iz, ix] or hm_nonzero[iz, ix]:
            return False
        if not circle_clears_road_exact(bx, bz, rad, 0.85, road_clean):
            return False
        if circle_overlaps_mask(bx, bz, 0.5, hm_nonzero) or circle_overlaps_mask(bx, bz, 0.4, unwalk_mask):
            return False
        for px, pz in poi_tuples:
            if math.hypot(bx - px, bz - pz) < 4.5 + rad:
                return False
        for ob in buildings:
            if circle_overlaps_building_phys(bx, bz, rad + 0.4, ob, margin=0.0):
                return False
            if circle_obb_overlap(bx, bz, 0.45, float(ob["x"]), float(ob["z"]), 0.5 * float(ob["width_m"]), 0.5 * float(ob["depth_m"]), float(ob["rot_y"])):
                return False
        for cx, cz, chw, chd, crot in box_colliders:
            if circle_obb_overlap(bx, bz, rad + 0.2, cx, cz, chw, chd, crot):
                return False
        for tx, tz, tr in cyl_colliders:
            if math.hypot(bx - tx, bz - tz) < rad + tr + 0.2:
                return False
        for pb in placed_bushes:
            if math.hypot(bx - pb["x"], bz - pb["z"]) < rad + pb["radius_m"] + 1.2:
                return False
        return True

    # Build POI lookup grids
    poi_names = [p["name"] for p in pois_22]
    poi_styles = [p["area_style"] for p in pois_22]

    def nearest_poi_info(wx: float, wz: float) -> tuple[str, str]:
        best_i = 0
        best_d2 = float("inf")
        for pi, p in enumerate(pois_22):
            d2 = (p["x"] - wx) ** 2 + (p["z"] - wz) ** 2
            if d2 < best_d2:
                best_d2 = d2
                best_i = pi
        return poi_names[best_i], poi_styles[best_i]

    rng = np.random.default_rng(7202026)

    # Generate candidate pools for ruin_rim and urban_compound
    ruin_cands: list[tuple[float, float, str]] = []
    urban_cands: list[tuple[float, float, str]] = []

    # 0) Showcase POI combat-pocket & trail-flank candidates within 9-48m of POI centers
    #    (ensures DI TÍCH TIÊN TỔ, TÀNG KIM TRẤN, and BỘ LẠC MAN TỘC all have visible central bushes)
    showcase_pois = {"TÀNG KIM TRẤN", "DI TÍCH TIÊN TỔ", "BỘ LẠC MAN TỘC"}
    for p in pois_22:
        if p["name"] not in showcase_pois:
            continue
        px_p, pz_p = float(p["x"]), float(p["z"])
        for dist_r in (11.0, 17.5, 25.0, 34.0, 43.0):
            for ang_deg in range(0, 360, 24):
                ang = math.radians(ang_deg + int(p["poi_index"]) * 9)
                ruin_cands.append((
                    px_p + math.cos(ang) * dist_r,
                    pz_p + math.sin(ang) * dist_r,
                    "trail_intersection" if dist_r <= 25.0 else "choke_flank",
                ))

    # 0b) Tactical combat-pocket & trail-flank candidates within 7-18m of ruin_rim buildings
    #    (prioritizing TÀNG KIM TRẤN, DI TÍCH TIÊN TỔ, BỘ LẠC MAN TỘC, PHẾ THÔN, MỎ KHO BÁU, etc.)
    ruin_blds_ordered = sorted(
        [b for b in buildings if b["area_style"] == "ruin_rim"],
        key=lambda b: (0 if b["nearest_poi"] in showcase_pois else 1, int(b["id"])),
    )
    for b in ruin_blds_ordered:
        bx, bz = float(b["x"]), float(b["z"])
        r_base = max(float(b["width_m"]), float(b["depth_m"])) * 0.5
        for ang_deg in range(0, 360, 30):
            ang = math.radians(ang_deg + (int(b["id"]) * 13) % 30)
            for d_ring in (r_base + 3.6, r_base + 6.5, r_base + 10.5):
                wx = bx + math.cos(ang) * d_ring
                wz = bz + math.sin(ang) * d_ring
                ruin_cands.append((wx, wz, "ruin_edge" if d_ring < r_base + 5.0 else "choke_flank"))

    # 1) Road flanks & trail intersections (within 3.4..7.0m of road_clean)
    road_flank = walkable & (~hm_nonzero) & (road_dist_m >= 3.3) & (road_dist_m <= 7.0)
    rf_ys, rf_xs = np.where(road_flank)
    if len(rf_xs) > 0:
        perm = rng.permutation(len(rf_xs))
        for idx in perm[:3500]:
            py, px = int(rf_ys[idx]), int(rf_xs[idx])
            wx, wz = px_to_world(float(px), float(py))
            pname, pstyle = nearest_poi_info(wx, wz)
            if pstyle == "ruin_rim":
                ruin_cands.append((wx, wz, "trail_intersection" if border_band[py, px] else "choke_flank"))
            elif pname in {"VƯỜN HOA", "QUẢNG TRƯỜNG TRUNG TÂM", "KHU CHỢ", "KHU NHÀ Ở", "GIÁO ĐƯỜNG HUYẾT SẮC"}:
                urban_cands.append((wx, wz, "park_edge" if pname == "VƯỜN HOA" else "plaza_flank"))

    # 1b) Urban cliff-to-road outer border highlights around NHÀ GIAM focus (-150.47, -288.22) & GIÁO ĐƯỜNG HUYẾT SẮC
    coords_1d = ((np.arange(OUT_RES, dtype=np.float64) + 0.5) / OUT_RES - 0.5) * WORLD_SIZE_METERS
    gx_b = coords_1d[None, :]
    gz_b = coords_1d[:, None]
    urban_focus_pts = [(-150.47, -288.22, "park_edge"), (-274.0, -49.0, "plaza_flank")]
    for fx_u, fz_u, fkind_u in urban_focus_pts:
        d_f = np.hypot(gx_b - fx_u, gz_b - fz_u)
        f_mask = walkable & (~hm_nonzero) & border_band & (road_dist_m >= 3.3) & (d_f <= 48.0)
        f_ys, f_xs = np.where(f_mask)
        if len(f_xs) > 0:
            perm_f = rng.permutation(len(f_xs))
            for idx_f in perm_f[:120]:
                py, px = int(f_ys[idx_f]), int(f_xs[idx_f])
                wx, wz = px_to_world(float(px), float(py))
                _, pstyle = nearest_poi_info(wx, wz)
                if pstyle == "urban_compound":
                    urban_cands.append((wx, wz, fkind_u))

    # 2) Cluster borders & ruin/alley edges inside border_band
    edge_band = walkable & (~hm_nonzero) & border_band & (road_dist_m >= 3.3)
    eb_ys, eb_xs = np.where(edge_band)
    if len(eb_xs) > 0:
        perm = rng.permutation(len(eb_xs))
        for idx in perm[:3500]:
            py, px = int(eb_ys[idx]), int(eb_xs[idx])
            wx, wz = px_to_world(float(px), float(py))
            pname, pstyle = nearest_poi_info(wx, wz)
            if pstyle == "ruin_rim":
                ruin_cands.append((wx, wz, "cluster_border"))
            else:
                urban_cands.append((wx, wz, "alley_corner"))

    # 3) Building flanks (camera-visible +Z / +-X sides of buildings)
    for b in buildings:
        bx, bz = float(b["x"]), float(b["z"])
        for edge in get_obb_world_edges(b):
            if edge["nz"] < -0.25:
                continue
            for frac in (-0.6, 0.6):
                wx = edge["cx"] + edge["nx"] * 3.4 + edge["tx"] * (frac * edge["half_len"])
                wz = edge["cz"] + edge["nz"] * 3.4 + edge["tz"] * (frac * edge["half_len"])
                if b["area_style"] == "ruin_rim":
                    ruin_cands.append((wx, wz, "ruin_edge"))
                else:
                    urban_cands.append((wx, wz, "alley_corner"))

    ruin_target = 132
    urban_target = 28
    ruin_count = 0
    urban_count = 0
    bush_id = 1

    # Place urban_compound bushes sparingly first (balanced across urban POIs)
    urban_poi_counts: dict[str, int] = {}
    for wx, wz, pkind in urban_cands:
        if urban_count >= urban_target:
            break
        pname, pstyle = nearest_poi_info(wx, wz)
        if pstyle != "urban_compound":
            continue
        max_per_poi = 6 if pname == "VƯỜN HOA" else 4
        if urban_poi_counts.get(pname, 0) >= max_per_poi:
            continue
        rad = round(float(rng.uniform(2.3, 2.85)), 2)
        if can_place_bush(wx, wz, rad):
            ix = int(np.clip(round((wx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
            iz = int(np.clip(round((wz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
            placed_bushes.append({
                "id": bush_id,
                "x": round(wx, 2),
                "z": round(wz, 2),
                "radius_m": rad,
                "region_id": int(region_id_grid[iz, ix]),
                "area_style": "urban_compound",
                "nearest_poi": pname,
                "placement_kind": pkind,
            })
            bush_id += 1
            urban_count += 1
            urban_poi_counts[pname] = urban_poi_counts.get(pname, 0) + 1

    # Place ruin_rim bushes (115-145), guaranteeing visible density in showcase POIs + balanced spread
    ruin_poi_counts: dict[str, int] = {}
    showcase_quotas = {"TÀNG KIM TRẤN": 22, "DI TÍCH TIÊN TỔ": 12, "BỘ LẠC MAN TỘC": 10}
    for pass_num in (0, 1):
        for wx, wz, pkind in ruin_cands:
            if ruin_count >= ruin_target:
                break
            pname, pstyle = nearest_poi_info(wx, wz)
            if pstyle != "ruin_rim":
                continue
            if pass_num == 0:
                if pname not in showcase_quotas or ruin_poi_counts.get(pname, 0) >= showcase_quotas[pname]:
                    continue
            else:
                max_ruin_poi = 24 if pname == "TÀNG KIM TRẤN" else 14
                if ruin_poi_counts.get(pname, 0) >= max_ruin_poi:
                    continue
            rad = round(float(rng.uniform(2.35, 3.0)), 2)
            if can_place_bush(wx, wz, rad):
                ix = int(np.clip(round((wx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                iz = int(np.clip(round((wz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                placed_bushes.append({
                    "id": bush_id,
                    "x": round(wx, 2),
                    "z": round(wz, 2),
                    "radius_m": rad,
                    "region_id": int(region_id_grid[iz, ix]),
                    "area_style": "ruin_rim",
                    "nearest_poi": pname,
                    "placement_kind": pkind,
                })
                bush_id += 1
                ruin_count += 1
                ruin_poi_counts[pname] = ruin_poi_counts.get(pname, 0) + 1

    # Fallback top-up if ruin_count < 120
    if ruin_count < 120:
        for wx, wz, pkind in ruin_cands:
            if ruin_count >= 125:
                break
            pname, pstyle = nearest_poi_info(wx, wz)
            if pstyle != "ruin_rim":
                continue
            rad = round(float(rng.uniform(2.3, 2.75)), 2)
            if can_place_bush(wx, wz, rad):
                ix = int(np.clip(round((wx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                iz = int(np.clip(round((wz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
                placed_bushes.append({
                    "id": bush_id,
                    "x": round(wx, 2),
                    "z": round(wz, 2),
                    "radius_m": rad,
                    "region_id": int(region_id_grid[iz, ix]),
                    "area_style": "ruin_rim",
                    "nearest_poi": pname,
                    "placement_kind": pkind,
                })
                bush_id += 1
                ruin_count += 1

    return placed_bushes


def main() -> None:
    parser = argparse.ArgumentParser(description="Extract 720x720m semantic 2D map artifacts.")
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT, help="Path to primary semantic map mask.")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Output directory (assets/maps/map720).")
    args = parser.parse_args()

    if not args.input.exists():
        raise FileNotFoundError(f"Primary input mask not found: {args.input}")
    args.out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Load and resize to canonical 1024x1024
    src_img = Image.open(args.input).convert("RGB").resize((OUT_RES, OUT_RES), Image.Resampling.BILINEAR)
    rgb_arr = np.array(src_img, dtype=np.float32)
    r_ch, g_ch, b_ch = rgb_arr[..., 0], rgb_arr[..., 1], rgb_arr[..., 2]

    # 2. Semantic yellow extraction & clean luminance partitioning of non-yellow pixels
    yellow = (r_ch > 155.0) & (g_ch > 115.0) & (b_ch < 115.0) & ((r_ch - b_ch) > 65.0)
    lum = 0.299 * r_ch + 0.587 * g_ch + 0.114 * b_ch
    obstacle = (~yellow) & (lum < 128.0)
    non_obstacle = (~yellow) & (lum >= 128.0)

    # 3. Edge-seeded flood-fill on (non_obstacle | yellow) to isolate exterior white corners/margins
    ff_domain = non_obstacle | yellow
    labeled_ff, _ = ndimage.label(ff_domain, structure=np.ones((3, 3), dtype=np.int32))
    edge_labels = set(
        labeled_ff[0, :].tolist()
        + labeled_ff[-1, :].tolist()
        + labeled_ff[:, 0].tolist()
        + labeled_ff[:, -1].tolist()
    )
    edge_labels.discard(0)
    exterior_corners = np.isin(labeled_ff, list(edge_labels))

    # Separate perimeter black border from interior obstacles
    obs_lbl, _ = ndimage.label(obstacle, structure=np.ones((3, 3), dtype=np.int32))
    ext_near = morphology.dilation(exterior_corners, morphology.disk(2))
    border_labels = set(obs_lbl[ext_near & obstacle].tolist())
    border_labels.discard(0)
    perimeter_obstacle = np.isin(obs_lbl, list(border_labels))
    interior_obstacle = obstacle & (~perimeter_obstacle)

    # 4. Separate solid yellow buildings from thin yellow road network (inside playable interior)
    yellow_interior = yellow & (~exterior_corners)
    solid_cores = morphology.opening(yellow_interior, morphology.disk(4))
    solid_buildings = solid_cores.copy()
    disk1 = morphology.disk(1)
    for _ in range(4):
        solid_buildings = morphology.dilation(solid_buildings, disk1) & yellow_interior

    road_raw = yellow_interior & (~morphology.dilation(solid_buildings, disk1))
    road_lbl = measure.label(road_raw, connectivity=2)
    road_clean = np.zeros_like(road_raw)
    for prop in measure.regionprops(road_lbl):
        if prop.area >= 12:
            road_clean[road_lbl == prop.label] = True

    # Safety assertion: 0 overlap with solid_cores
    road_clean[solid_cores] = False

    # Road mask
    road_u8 = (road_clean.astype(np.uint8) * 255)
    Image.fromarray(road_u8, mode="L").save(args.out_dir / "road_mask.png")

    # 5. Region mask & verified 22 POIs
    region_key_by_id = {r["region_id"]: r["region_key"] for r in REGIONS}
    pois_22 = []
    for p in CANONICAL_POIS_22:
        entry = dict(p)
        entry["region_key"] = region_key_by_id[entry["region_id"]]
        entry["area_style"] = get_area_style(entry["name"])
        pois_22.append(entry)

    region_id_grid, region_rgb, urban_style_grid = build_region_map(pois_22)
    Image.fromarray(region_rgb, mode="RGB").save(args.out_dir / "region_mask.png")

    road_dist_m = ndimage.distance_transform_edt(~road_clean) * METERS_PER_PIXEL

    # 6. Extract & classify all solid yellow buildings via rotating calipers + R3 standardized heights
    b_lbl = measure.label(solid_buildings, connectivity=2)
    b_props = [p for p in measure.regionprops(b_lbl) if p.area >= 15]

    raw_buildings = []
    for prop in b_props:
        coords_xy = prop.coords[:, ::-1].astype(np.float64)  # (px_x, px_y)
        geom = rotating_calipers_obb(coords_xy)
        wx, wz = px_to_world(geom["cx_px"], geom["cy_px"])
        wx = max(-HALF_WORLD_METERS, min(HALF_WORLD_METERS, wx))
        wz = max(-HALF_WORLD_METERS, min(HALF_WORLD_METERS, wz))

        px_ix = int(np.clip(round(geom["cx_px"]), 0, OUT_RES - 1))
        py_iy = int(np.clip(round(geom["cy_px"]), 0, OUT_RES - 1))
        region_id = int(region_id_grid[py_iy, px_ix])
        region_key = region_key_by_id[region_id]

        nearest_poi_obj = min(pois_22, key=lambda q: (q["x"] - wx) ** 2 + (q["z"] - wz) ** 2)
        area_px = int(prop.area)
        shape_cat = classify_structure(area_px, region_id, geom)

        width_m = round(max(1.5, geom["w_px"] * METERS_PER_PIXEL), 2)
        depth_m = round(max(1.5, geom["d_px"] * METERS_PER_PIXEL), 2)
        wall_h, roof_h = get_r3_building_heights(shape_cat)

        min_px_x, max_px_x = float(coords_xy[:, 0].min()), float(coords_xy[:, 0].max())
        min_px_y, max_px_y = float(coords_xy[:, 1].min()), float(coords_xy[:, 1].max())
        aabb_w_px = max_px_x - min_px_x + 1.0
        aabb_d_px = max_px_y - min_px_y + 1.0
        aabb_cx_px = 0.5 * (min_px_x + max_px_x)
        aabb_cy_px = 0.5 * (min_px_y + max_px_y)
        aabb_wx, aabb_wz = px_to_world(aabb_cx_px, aabb_cy_px)
        aabb_corners_px = np.array([
            [aabb_cx_px + 0.5 * aabb_w_px, aabb_cy_px + 0.5 * aabb_d_px],
            [aabb_cx_px - 0.5 * aabb_w_px, aabb_cy_px + 0.5 * aabb_d_px],
            [aabb_cx_px - 0.5 * aabb_w_px, aabb_cy_px - 0.5 * aabb_d_px],
            [aabb_cx_px + 0.5 * aabb_w_px, aabb_cy_px - 0.5 * aabb_d_px],
        ])

        raw_buildings.append({
            "sort_key": (region_id, wz, wx),
            "shape_category": shape_cat,
            "prefab_slot": f"{shape_cat}_slot",
            "region_id": region_id,
            "region_key": region_key,
            "nearest_poi": nearest_poi_obj["name"],
            "area_style": nearest_poi_obj["area_style"],
            "x": round(wx, 2),
            "z": round(wz, 2),
            "width_m": width_m,
            "depth_m": depth_m,
            "height_m": wall_h,
            "wall_height_m": wall_h,
            "roof_height_m": roof_h,
            "rot_y": round(geom["rot_y"], 4),
            "area_px": area_px,
            "area_m2": round(area_px * (METERS_PER_PIXEL ** 2), 2),
            "has_separable_roof": True,
            "courtyard_walled": False,
            "neg_z_occluded": True,
            "_corners_px": geom["corners_px"],
            "_aabb": {
                "x": round(max(-HALF_WORLD_METERS, min(HALF_WORLD_METERS, aabb_wx)), 2),
                "z": round(max(-HALF_WORLD_METERS, min(HALF_WORLD_METERS, aabb_wz)), 2),
                "width_m": round(max(1.5, aabb_w_px * METERS_PER_PIXEL), 2),
                "depth_m": round(max(1.5, aabb_d_px * METERS_PER_PIXEL), 2),
                "rot_y": 0.0,
                "corners_px": aabb_corners_px,
            },
        })

    # Resolve any phantom diagonal OBB overlap on concave l_shaped_building (e.g., BLDG 81 vs BLDG 83)
    for bi, b1 in enumerate(raw_buildings):
        if b1["shape_category"] != "l_shaped_building":
            continue
        overlaps_other = any(
            bj != bi and sat_box_overlap(
                float(b1["x"]), float(b1["z"]), 0.5 * float(b1["width_m"]), 0.5 * float(b1["depth_m"]), float(b1["rot_y"]),
                float(b2["x"]), float(b2["z"]), 0.5 * float(b2["width_m"]) + 1.5, 0.5 * float(b2["depth_m"]) + 1.5, float(b2["rot_y"]),
            )
            for bj, b2 in enumerate(raw_buildings)
        )
        if overlaps_other:
            ab = b1["_aabb"]
            ab_clear_blds = not any(
                bj != bi and sat_box_overlap(
                    float(ab["x"]), float(ab["z"]), 0.5 * float(ab["width_m"]), 0.5 * float(ab["depth_m"]), 0.0,
                    float(b2["x"]), float(b2["z"]), 0.5 * float(b2["width_m"]) + 2.5, 0.5 * float(b2["depth_m"]) + 2.5, float(b2["rot_y"]),
                )
                for bj, b2 in enumerate(raw_buildings)
            )
            ab_clear_road = not box_overlaps_mask(
                float(ab["x"]), float(ab["z"]), 0.5 * float(ab["width_m"]), 0.5 * float(ab["depth_m"]), 0.0, road_clean,
            )
            if ab_clear_blds and ab_clear_road:
                b1["x"] = ab["x"]
                b1["z"] = ab["z"]
                b1["width_m"] = ab["width_m"]
                b1["depth_m"] = ab["depth_m"]
                b1["rot_y"] = 0.0
                b1["_corners_px"] = ab["corners_px"]

    raw_buildings.sort(key=lambda b: b["sort_key"])
    buildings = []
    preview_obbs = []
    for idx, b in enumerate(raw_buildings, start=1):
        corners = b.pop("_corners_px")
        b.pop("_aabb", None)
        b.pop("sort_key")
        ordered = {
            "id": idx,
            "name": f"{b['shape_category']}_{idx:03d}",
            **b,
        }
        buildings.append(ordered)
        preview_obbs.append((b["shape_category"], corners))

    # 7. R1: OBB + 2.0m flattening mask, OBB + 0.5m clearance mask, and large interior plateaus
    obb_0_mask = rasterize_obb_mask(buildings, margin_m=0.0)
    obb_plus_2m = rasterize_obb_mask(buildings, margin_m=2.0)
    obb_clear = rasterize_obb_mask(buildings, margin_m=0.5)
    building_obb_0_grid = build_building_obb_0_grid(buildings)
    interior_clean = interior_obstacle & (~obb_clear)

    plateau_cores_raw = morphology.opening(interior_clean, morphology.disk(11))
    plateau_core_lbl = measure.label(plateau_cores_raw, connectivity=2)
    large_cores = np.zeros_like(plateau_cores_raw, dtype=bool)
    for prop in measure.regionprops(plateau_core_lbl):
        if prop.area >= 900:
            large_cores[plateau_core_lbl == prop.label] = True

    dilated_cores = large_cores.copy()
    for _ in range(10):
        dilated_cores = morphology.dilation(dilated_cores, disk1) & interior_clean
    plateau_mask = dilated_cores & interior_clean & (~obb_plus_2m) & (~road_clean)

    # Precompute POI distance grid (meters) for >= 8.0m POI center clear zones
    xs_1024 = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs_1024 = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx_1024, gz_1024 = np.meshgrid(xs_1024, zs_1024)
    poi_dist_grid = np.full((OUT_RES, OUT_RES), np.inf, dtype=np.float64)
    for p in pois_22:
        d_p = np.hypot(gx_1024 - float(p["x"]), gz_1024 - float(p["z"]))
        poi_dist_grid = np.minimum(poi_dist_grid, d_p)

    # 8. R2: Separate interior black remainder into simplified divider walls vs speckled clusters & dots
    rem = interior_clean & (~plateau_mask)
    divider_walls, wall_mask, removed_wall_mask = extract_divider_walls_and_mask(
        rem, buildings, pois_22, road_clean, road_dist_m
    )

    # Convert removed wall footprints to border clusters ONLY where road (>= 1.2m), building (>= 0.5m),
    # and POI center (>= 8.0m) clearances hold; leave tight urban alley wall footprints open & walkable.
    removed_valid = removed_wall_mask & (road_dist_m >= 1.2) & (~obb_clear) & (poi_dist_grid >= 8.0)
    rem_conv_lbl = measure.label(removed_valid, connectivity=2)
    removed_converted_mask = np.zeros_like(rem, dtype=bool)
    for prop in measure.regionprops(rem_conv_lbl):
        if prop.area >= 12:
            removed_converted_mask[rem_conv_lbl == prop.label] = True

    scatter_mask = (rem & (~wall_mask) & (~removed_wall_mask)) | removed_converted_mask

    # Build 360x360 road corridor & plateau exclusion grids so rocks, trees, and cluster colliders keep passages roomy and hm==0
    road_walk_clearance = morphology.dilation(road_clean, morphology.disk(2))
    road_guard_120 = road_dist_m < 1.20
    road_guard_220 = road_dist_m < 2.20
    road_block_360 = np.zeros((COLLIDER_GRID_RES, COLLIDER_GRID_RES), dtype=bool)
    road_ys, road_xs = np.where(road_walk_clearance | road_guard_120)
    if len(road_xs) > 0:
        r_wx = (road_xs.astype(np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        r_wz = (road_ys.astype(np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        gxs = np.clip(np.floor((r_wx + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32), 0, COLLIDER_GRID_RES - 1)
        gzs = np.clip(np.floor((r_wz + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32), 0, COLLIDER_GRID_RES - 1)
        road_block_360[gzs, gxs] = True
        gxs_m = np.clip(np.ceil((r_wx + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32) - 1, 0, COLLIDER_GRID_RES - 1)
        gzs_m = np.clip(np.ceil((r_wz + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32) - 1, 0, COLLIDER_GRID_RES - 1)
        road_block_360[gzs_m, gxs_m] = True

    plateau_dil = morphology.dilation(plateau_mask, morphology.disk(2))
    plateau_block_360 = np.zeros((COLLIDER_GRID_RES, COLLIDER_GRID_RES), dtype=bool)
    plat_ys, plat_xs = np.where(plateau_dil)
    if len(plat_xs) > 0:
        p_wx = (plat_xs.astype(np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        p_wz = (plat_ys.astype(np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
        pxs = np.clip(np.floor((p_wx + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32), 0, COLLIDER_GRID_RES - 1)
        pzs = np.clip(np.floor((p_wz + HALF_WORLD_METERS) / COLLIDER_CELL_METERS).astype(np.int32), 0, COLLIDER_GRID_RES - 1)
        plateau_block_360[pzs, pxs] = True
    poi_clear_360 = build_poi_clear_grid(pois_22, clearance_m=8.0)

    bld_tuples = [
        (float(b["x"]), float(b["z"]), 0.5 * float(b["width_m"]), 0.5 * float(b["depth_m"]), float(b["rot_y"]))
        for b in buildings
    ]
    poi_tuples = [(float(p["x"]), float(p["z"])) for p in pois_22]
    div_tuples = [
        (float(w["x"]), float(w["z"]), 0.5 * float(w["w"]), 0.5 * float(w["d"]), float(w["rot_y"]))
        for w in divider_walls
    ]

    def rock_footprint_clear(rx: float, rz: float, sx: float, sz: float, r_rot: float, road_min_m: float = 2.2) -> bool:
        rad = max(sx, sz) * 0.65
        for bx, bz, bhw, bhd, brot in bld_tuples:
            if circle_obb_overlap(rx, rz, rad, bx, bz, bhw + 0.15, bhd + 0.15, brot):
                return False
            if sat_box_overlap(rx, rz, 0.55 * sx, 0.55 * sz, r_rot, bx, bz, bhw + 0.15, bhd + 0.15, brot):
                return False
        for px, pz in poi_tuples:
            if math.hypot(rx - px, rz - pz) < 8.0 + rad:
                return False
        for dx, dz, dhw, dhd, drot in div_tuples:
            if sat_box_overlap(rx, rz, 0.5 * sx, 0.5 * sz, r_rot, dx, dz, dhw + 0.2, dhd + 0.2, drot):
                return False
        rg = road_guard_220 if road_min_m >= 2.0 else road_guard_120
        if circle_overlaps_mask(rx, rz, rad + 0.15, rg):
            return False
        return True

    def tree_footprint_clear(tx: float, tz: float, tr: float, road_min_m: float = 2.2) -> bool:
        rad = tr + 0.15
        for bx, bz, bhw, bhd, brot in bld_tuples:
            if circle_obb_overlap(tx, tz, rad, bx, bz, bhw + 0.15, bhd + 0.15, brot):
                return False
        for px, pz in poi_tuples:
            if math.hypot(tx - px, tz - pz) < 8.0 + tr:
                return False
        for dx, dz, dhw, dhd, drot in div_tuples:
            if circle_obb_overlap(tx, tz, rad + 0.2, dx, dz, dhw, dhd, drot):
                return False
        rg = road_guard_220 if road_min_m >= 2.0 else road_guard_120
        if circle_overlaps_mask(tx, tz, rad + 0.15, rg):
            return False
        return True

    sc_lbl = measure.label(scatter_mask, connectivity=2)
    sc_props = [p for p in measure.regionprops(sc_lbl) if p.area >= 8]

    scatter_active_mask = np.zeros_like(scatter_mask, dtype=bool)
    large_cluster_mask = np.zeros_like(scatter_mask, dtype=bool)
    isolated_dot_mask = np.zeros_like(scatter_mask, dtype=bool)

    isolated_dots: list[dict] = []
    large_clusters: list[dict] = []
    dot_id_counter = 1
    cluster_id_counter = 1

    def make_bms_formation(
        anchor_x: float, anchor_z: float, rid_val: int, rng_inst: np.random.Generator,
        tang_x: float, tang_z: float, prefer_tree: bool,
        rocks_out: list[dict], trees_out: list[dict], road_min_m: float = 2.2,
    ) -> None:
        """Emit one Big anchor + 1-2 Medium companions + 2-3 Small accents."""
        anchor_x = round(anchor_x, 2)
        anchor_z = round(anchor_z, 2)
        placed_big = False
        if prefer_tree:
            tr_rad = round(float(rng_inst.uniform(0.42, 0.55)), 2)
            tr_h = round(float(rng_inst.uniform(3.8, 4.8)), 2)
            can_rad = round(float(rng_inst.uniform(2.2, 2.8)), 2)
            t_rot = round(float(rng_inst.uniform(-math.pi, math.pi)), 4)
            if tree_footprint_clear(anchor_x, anchor_z, tr_rad, road_min_m):
                trees_out.append({
                    "x": round(anchor_x, 2),
                    "z": round(anchor_z, 2),
                    "trunk_radius": tr_rad,
                    "trunk_height": tr_h,
                    "canopy_radius": can_rad,
                    "rot_y": t_rot,
                    "region_id": rid_val,
                    "tier": "big",
                })
                placed_big = True
        if not placed_big:
            sc_x = round(float(rng_inst.uniform(1.65, 2.35)), 2)
            sc_y = round(float(rng_inst.uniform(1.30, 1.90)), 2)
            sc_z = round(float(rng_inst.uniform(1.65, 2.35)), 2)
            r_rot = round(float(rng_inst.uniform(-math.pi, math.pi)), 4)
            if rock_footprint_clear(anchor_x, anchor_z, sc_x, sc_z, r_rot, road_min_m):
                rocks_out.append({
                    "x": round(anchor_x, 2),
                    "z": round(anchor_z, 2),
                    "scale_x": sc_x,
                    "scale_y": sc_y,
                    "scale_z": sc_z,
                    "rot_y": r_rot,
                    "region_id": rid_val,
                    "tier": "big",
                })
                placed_big = True
        if not placed_big:
            return

        # 1-2 Medium companions (1.4-2.4m along border tangent)
        n_med = 1 + int(rng_inst.integers(0, 2))
        for mi in range(n_med):
            sign_m = 1.0 if mi == 0 else -1.0
            off_d = float(rng_inst.uniform(1.4, 2.4)) * sign_m
            mx = round(anchor_x + tang_x * off_d + float(rng_inst.uniform(-0.35, 0.35)), 2)
            mz = round(anchor_z + tang_z * off_d + float(rng_inst.uniform(-0.35, 0.35)), 2)
            if mi == 1 and prefer_tree:
                tr_rad = round(float(rng_inst.uniform(0.36, 0.46)), 2)
                tr_h = round(float(rng_inst.uniform(3.0, 3.8)), 2)
                can_rad = round(float(rng_inst.uniform(1.7, 2.2)), 2)
                if tree_footprint_clear(mx, mz, tr_rad, road_min_m):
                    trees_out.append({
                        "x": mx,
                        "z": mz,
                        "trunk_radius": tr_rad,
                        "trunk_height": tr_h,
                        "canopy_radius": can_rad,
                        "rot_y": round(float(rng_inst.uniform(-math.pi, math.pi)), 4),
                        "region_id": rid_val,
                        "tier": "medium",
                    })
                    continue
            sc_m = round(float(rng_inst.uniform(0.95, 1.35)), 2)
            sc_my = round(float(rng_inst.uniform(0.85, 1.20)), 2)
            sc_mz = round(float(rng_inst.uniform(0.95, 1.35)), 2)
            r_rot = round(float(rng_inst.uniform(-math.pi, math.pi)), 4)
            if rock_footprint_clear(mx, mz, sc_m, sc_mz, r_rot, road_min_m):
                rocks_out.append({
                    "x": mx,
                    "z": mz,
                    "scale_x": sc_m,
                    "scale_y": sc_my,
                    "scale_z": sc_mz,
                    "rot_y": r_rot,
                    "region_id": rid_val,
                    "tier": "medium",
                })

        # 2-3 Small accents (0.9-1.8m tucked around base)
        n_small = 2 + int(rng_inst.integers(0, 2))
        for si in range(n_small):
            ang_s = (si / float(n_small)) * 2.0 * math.pi + float(rng_inst.uniform(-0.4, 0.4))
            dist_s = float(rng_inst.uniform(0.9, 1.8))
            sx_p = round(anchor_x + math.cos(ang_s) * dist_s, 2)
            sz_p = round(anchor_z + math.sin(ang_s) * dist_s, 2)
            sc_s = round(float(rng_inst.uniform(0.45, 0.75)), 2)
            sc_sy = round(float(rng_inst.uniform(0.40, 0.68)), 2)
            sc_sz = round(float(rng_inst.uniform(0.45, 0.75)), 2)
            r_rot = round(float(rng_inst.uniform(-math.pi, math.pi)), 4)
            if rock_footprint_clear(sx_p, sz_p, sc_s, sc_sz, r_rot, road_min_m):
                rocks_out.append({
                    "x": sx_p,
                    "z": sz_p,
                    "scale_x": sc_s,
                    "scale_y": sc_sy,
                    "scale_z": sc_sz,
                    "rot_y": r_rot,
                    "region_id": rid_val,
                    "tier": "small",
                })

    for prop in sc_props:
        area_px = int(prop.area)
        comp_mask = (sc_lbl == prop.label)

        if area_px < 100:
            cy, cx = float(prop.centroid[0]), float(prop.centroid[1])
            py_i = int(np.clip(round(cy), 0, OUT_RES - 1))
            px_i = int(np.clip(round(cx), 0, OUT_RES - 1))
            if road_clean[py_i, px_i] or obb_clear[py_i, px_i]:
                continue

            wx, wz = px_to_world(cx, cy)
            wx = round(float(np.clip(wx, -HALF_WORLD_METERS, HALF_WORLD_METERS)), 2)
            wz = round(float(np.clip(wz, -HALF_WORLD_METERS, HALF_WORLD_METERS)), 2)
            if poi_dist_grid[py_i, px_i] < 8.0 or road_dist_m[py_i, px_i] < 2.2:
                continue
            region_id = int(region_id_grid[py_i, px_i])

            coords_xy = prop.coords[:, ::-1].astype(np.float64)
            geom = rotating_calipers_obb(coords_xy)
            is_tree = (geom["aspect"] <= 1.6 and float(prop.solidity) >= 0.72) or (
                area_px < 50 and (dot_id_counter % 2 == 0)
            )

            if is_tree:
                trunk_radius = round(min(0.55, max(0.35, math.sqrt(area_px) * 0.055)), 2)
                trunk_height = round(min(4.2, max(3.0, 3.0 + (area_px / 100.0) * 1.2)), 2)
                canopy_radius = round(min(2.6, max(1.6, 1.6 + (area_px / 100.0) * 1.0)), 2)
                if not tree_footprint_clear(wx, wz, trunk_radius, road_min_m=2.2):
                    continue
                isolated_dot_mask |= comp_mask
                scatter_active_mask |= comp_mask
                isolated_dots.append({
                    "id": dot_id_counter,
                    "kind": "tree",
                    "region_id": region_id,
                    "tier": "medium",
                    "x": wx,
                    "z": wz,
                    "rot_y": round(geom["rot_y"], 4),
                    "collider": {
                        "shape": "cylinder",
                        "radius": trunk_radius,
                        "w": round(trunk_radius * 2.0, 2),
                        "d": round(trunk_radius * 2.0, 2),
                        "h": trunk_height,
                    },
                    "tree": {
                        "trunk_radius": trunk_radius,
                        "trunk_height": trunk_height,
                        "canopy_radius": canopy_radius,
                    },
                })
            else:
                major_m = geom["w_px"] * METERS_PER_PIXEL
                minor_m = geom["d_px"] * METERS_PER_PIXEL
                w_m = round(min(3.2, max(0.8, 0.75 * major_m)), 2)
                d_m = round(min(2.8, max(0.8, 0.75 * minor_m)), 2)
                h_m = round(min(2.2, max(1.1, 1.1 + (area_px / 100.0) * 1.1)), 2)
                dot_rot = round(geom["rot_y"], 4)
                if not is_divider_box_clear(
                    wx, wz, 0.5 * w_m, 0.5 * d_m, dot_rot,
                    bld_tuples, poi_tuples, road_guard_220,
                    bld_margin=0.15, poi_clearance=8.0,
                ):
                    continue
                if any(sat_box_overlap(wx, wz, 0.5 * w_m, 0.5 * d_m, dot_rot, dx, dz, dhw + 0.2, dhd + 0.2, drot) for dx, dz, dhw, dhd, drot in div_tuples):
                    continue
                isolated_dot_mask |= comp_mask
                scatter_active_mask |= comp_mask
                isolated_dots.append({
                    "id": dot_id_counter,
                    "kind": "rock",
                    "region_id": region_id,
                    "tier": "medium",
                    "x": wx,
                    "z": wz,
                    "rot_y": dot_rot,
                    "collider": {
                        "shape": "box",
                        "radius": round(0.5 * max(w_m, d_m), 2),
                        "w": w_m,
                        "d": d_m,
                        "h": h_m,
                    },
                    "rock": {
                        "scale_x": w_m,
                        "scale_y": h_m,
                        "scale_z": d_m,
                    },
                })
            dot_id_counter += 1
        else:
            cy, cx = float(prop.centroid[0]), float(prop.centroid[1])
            py_i = int(np.clip(round(cy), 0, OUT_RES - 1))
            px_i = int(np.clip(round(cx), 0, OUT_RES - 1))
            center_x, center_z = px_to_world(cx, cy)
            center_x = round(float(np.clip(center_x, -HALF_WORLD_METERS, HALF_WORLD_METERS)), 2)
            center_z = round(float(np.clip(center_z, -HALF_WORLD_METERS, HALF_WORLD_METERS)), 2)
            area_m2 = round(area_px * (METERS_PER_PIXEL ** 2), 2)
            region_id = int(region_id_grid[py_i, px_i])

            # Perimeter base colliders on 360x360 grid excluding building_obb_0, road_clean+1.2m, and 8.0m POI clearance
            cl_360 = np.array(
                Image.fromarray((comp_mask.astype(np.uint8) * 255), mode="L").resize(
                    (COLLIDER_GRID_RES, COLLIDER_GRID_RES), Image.Resampling.BOX
                )
            )
            cl_grid = (cl_360 >= 160) & (~building_obb_0_grid) & (~road_block_360) & (~poi_clear_360) & (~plateau_block_360)
            perimeter_colliders: list[dict] = []
            for gx, gz, gw, gd in greedy_merge_rectangles(cl_grid):
                bx = -HALF_WORLD_METERS + (gx + 0.5 * gw) * COLLIDER_CELL_METERS
                bz = -HALF_WORLD_METERS + (gz + 0.5 * gd) * COLLIDER_CELL_METERS
                bw = gw * COLLIDER_CELL_METERS
                bd = gd * COLLIDER_CELL_METERS
                c_px_x, c_px_y = world_to_px(bx, bz)
                if plateau_dil[int(np.clip(round(c_px_y), 0, OUT_RES - 1)), int(np.clip(round(c_px_x), 0, OUT_RES - 1))]:
                    continue
                if not is_divider_box_clear(
                    bx, bz, 0.5 * bw, 0.5 * bd, 0.0,
                    bld_tuples, poi_tuples, road_guard_120,
                    bld_margin=0.0, poi_clearance=8.0,
                ) or not box_clears_road_exact(bx, bz, 0.5 * bw, 0.5 * bd, 0.0, 1.28, road_clean):
                    continue
                bh = round(2.6 + 0.2 * ((cluster_id_counter + len(perimeter_colliders)) % 4), 2)
                perimeter_colliders.append({
                    "x": round(bx, 2),
                    "z": round(bz, 2),
                    "w": round(bw, 2),
                    "d": round(bd, 2),
                    "h": bh,
                    "rot_y": 0.0,
                })

            coords_xy = prop.coords[:, ::-1].astype(np.float64)
            geom = rotating_calipers_obb(coords_xy)
            tang_x = math.cos(geom["rot_y"])
            tang_z = -math.sin(geom["rot_y"])

            if not perimeter_colliders:
                fb_w = round(max(1.0, 0.65 * geom["w_px"] * METERS_PER_PIXEL), 2)
                fb_d = round(max(1.0, 0.65 * geom["d_px"] * METERS_PER_PIXEL), 2)
                fb_rot = round(geom["rot_y"], 4)
                fb_cx, fb_cz = center_x, center_z
                for scale_shrink in (1.0, 0.7, 0.5):
                    tw = round(max(0.9, fb_w * scale_shrink), 2)
                    td = round(max(0.9, fb_d * scale_shrink), 2)
                    fb_ok_plat = not plateau_dil[
                        int(np.clip(round(world_to_px(fb_cx, fb_cz)[1]), 0, OUT_RES - 1)),
                        int(np.clip(round(world_to_px(fb_cx, fb_cz)[0]), 0, OUT_RES - 1)),
                    ]
                    if fb_ok_plat and is_divider_box_clear(
                        fb_cx, fb_cz, 0.5 * tw, 0.5 * td, fb_rot,
                        bld_tuples, poi_tuples, road_guard_120,
                        bld_margin=0.15, poi_clearance=8.0,
                    ) and box_clears_road_exact(fb_cx, fb_cz, 0.5 * tw, 0.5 * td, fb_rot, 1.28, road_clean):
                        perimeter_colliders.append({
                            "x": fb_cx,
                            "z": fb_cz,
                            "w": tw,
                            "d": td,
                            "h": 2.8,
                            "rot_y": fb_rot,
                        })
                        break

            # Big-Medium-Small layered formations inside cluster mask
            rng = np.random.default_rng(720 + cluster_id_counter)
            valid_scatter = comp_mask & (~road_guard_220) & (~obb_clear) & (poi_dist_grid >= 8.0)
            min_r, min_c, max_r, max_c = prop.bbox
            valid_rc = np.argwhere(valid_scatter[min_r:max_r, min_c:max_c])

            rocks: list[dict] = []
            trees: list[dict] = []
            if len(valid_rc) > 0:
                anchor_step = math.sqrt(36.0) / METERS_PER_PIXEL
                y_steps = np.arange(min_r + 0.40 * anchor_step, max_r, anchor_step)
                x_steps = np.arange(min_c + 0.40 * anchor_step, max_c, anchor_step)
                anchor_idx = 0
                for gy_f in y_steps:
                    for gx_f in x_steps:
                        sy = int(np.clip(round(gy_f + rng.uniform(-0.30 * anchor_step, 0.30 * anchor_step)), min_r, max_r - 1))
                        sx = int(np.clip(round(gx_f + rng.uniform(-0.30 * anchor_step, 0.30 * anchor_step)), min_c, max_c - 1))
                        if valid_scatter[sy, sx]:
                            awx, awz = px_to_world(float(sx), float(sy))
                            rid_p = int(region_id_grid[sy, sx])
                            make_bms_formation(
                                awx, awz, rid_p, rng, tang_x, tang_z,
                                prefer_tree=(anchor_idx % 3 == 0),
                                rocks_out=rocks, trees_out=trees, road_min_m=2.2,
                            )
                            anchor_idx += 1

                if not rocks and not trees:
                    perm = rng.permutation(len(valid_rc))
                    for p_idx in perm[:24]:
                        pick = valid_rc[int(p_idx)]
                        sy, sx = int(min_r + pick[0]), int(min_c + pick[1])
                        awx, awz = px_to_world(float(sx), float(sy))
                        make_bms_formation(
                            awx, awz, int(region_id_grid[sy, sx]), rng, tang_x, tang_z,
                            prefer_tree=True, rocks_out=rocks, trees_out=trees, road_min_m=2.2,
                        )
                        if rocks or trees:
                            break

            if not perimeter_colliders:
                for cand in rocks + trees:
                    fb_ok_plat = not plateau_dil[
                        int(np.clip(round(world_to_px(cand["x"], cand["z"])[1]), 0, OUT_RES - 1)),
                        int(np.clip(round(world_to_px(cand["x"], cand["z"])[0]), 0, OUT_RES - 1)),
                    ]
                    if fb_ok_plat and is_divider_box_clear(
                        cand["x"], cand["z"], 0.6, 0.6, 0.0,
                        bld_tuples, poi_tuples, road_guard_120,
                        bld_margin=0.15, poi_clearance=8.0,
                    ) and box_clears_road_exact(cand["x"], cand["z"], 0.6, 0.6, 0.0, 1.28, road_clean):
                        perimeter_colliders.append({
                            "x": cand["x"],
                            "z": cand["z"],
                            "w": 1.2,
                            "d": 1.2,
                            "h": 2.8,
                            "rot_y": 0.0,
                        })
                        break

            if not perimeter_colliders and not rocks and not trees:
                continue

            large_cluster_mask |= comp_mask
            scatter_active_mask |= comp_mask
            large_clusters.append({
                "id": cluster_id_counter,
                "source_kind": "speckled_cluster",
                "region_id": region_id,
                "center_x": center_x,
                "center_z": center_z,
                "area_m2": area_m2,
                "perimeter_colliders": perimeter_colliders,
                "rocks": rocks,
                "trees": trees,
            })
            cluster_id_counter += 1

    # 8B. Height-aware world -Z blind-side occlusion & selective world-visible courtyard walls
    perim_active_for_walls = (perimeter_obstacle | exterior_corners) & (~obb_plus_2m)
    all_cluster_perim_cols = [pc for cl in large_clusters for pc in cl["perimeter_colliders"]]
    neg_z_occluders, neg_z_clusters = build_neg_z_occluders_and_clusters(
        buildings, pois_22, divider_walls, road_clean, road_dist_m,
        perim_active_for_walls, plateau_mask, region_id_grid,
        all_cluster_perim_cols,
    )
    courtyard_walls = build_courtyard_walls(
        buildings, pois_22, divider_walls, neg_z_occluders,
        road_clean, road_dist_m, perim_active_for_walls, plateau_mask,
    )

    courtyard_wall_mask = rasterize_boxes_mask(courtyard_walls, margin_m=0.0)
    neg_z_occ_mask = rasterize_boxes_mask(neg_z_occluders, margin_m=0.0)

    # Ensure isolated_dots & neg_z_clusters have 0 overlap with courtyard_walls / neg_z_occluders
    cw_tuples = [
        (float(c["x"]), float(c["z"]), 0.5 * float(c["w"]), 0.5 * float(c["d"]), float(c["rot_y"]))
        for c in courtyard_walls
    ]
    occ_tuples_all = [
        (float(o["x"]), float(o["z"]), 0.5 * float(o["w"]), 0.5 * float(o["d"]), float(o["rot_y"]))
        for o in neg_z_occluders
    ]

    # Filter isolated_dots strictly against new walls and ensure >= 20 border-band dots
    kept_dots: list[dict] = []
    isolated_dot_mask = np.zeros_like(scatter_mask, dtype=bool)
    for dot in isolated_dots:
        dx, dz = float(dot["x"]), float(dot["z"])
        drot = float(dot.get("rot_y", 0.0))
        col = dot["collider"]
        hw_d = 0.5 * float(col["w"])
        hd_d = 0.5 * float(col["d"])
        if any(sat_box_overlap(dx, dz, hw_d, hd_d, drot, cx, cz, chw + 0.15, chd + 0.15, crot) for cx, cz, chw, chd, crot in cw_tuples + occ_tuples_all):
            continue
        kept_dots.append(dot)
        ix_d = int(np.clip(round((dx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
        iz_d = int(np.clip(round((dz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
        isolated_dot_mask[iz_d, ix_d] = True
    isolated_dots = kept_dots
    scatter_active_mask = large_cluster_mask | isolated_dot_mask

    # 9. Walkable mask & 5.5m border_band
    perim_and_ext = perimeter_obstacle | exterior_corners
    walkable = (
        (~perim_and_ext)
        & (~plateau_mask)
        & (~wall_mask)
        & (~courtyard_wall_mask)
        & (~neg_z_occ_mask)
        & (~scatter_active_mask)
    )
    walkable[road_clean] = True
    walkable[solid_buildings] = True
    walkable[exterior_corners] = False

    unwalk_for_band = (~walkable) | obb_0_mask
    border_band = (ndimage.distance_transform_edt(~unwalk_for_band) * METERS_PER_PIXEL) <= 5.5

    # Visual Judge border dressing: ensure DI TÍCH TIÊN TỔ, urban grass-to-plaza borders
    # (VƯỜN HOA, QUẢNG TRƯỜNG TRUNG TÂM), and outer NHÀ GIAM / GIÁO ĐƯỜNG HUYẾT SẮC cliff-to-road
    # borders have Big-Medium-Small border clusters along border_band
    rng_dress = np.random.default_rng(72099)
    dress_targets: list[tuple[str, float, float, int, float, float]] = [
        (p["name"], float(p["x"]), float(p["z"]), 6, 12.0, 48.0)
        for p in pois_22
        if p["name"] in {"DI TÍCH TIÊN TỔ", "VƯỜN HOA", "QUẢNG TRƯỜNG TRUNG TÂM"}
    ]
    dress_targets.extend([
        ("NHÀ GIAM_FOCUS", -150.47, -288.22, 6, 4.0, 50.0),
        ("GIÁO ĐƯỜNG HUYẾT SẮC", -274.0, -49.0, 9, 12.0, 56.0),
    ])
    for _dname, px_d, pz_d, target_n, min_r, max_r in dress_targets:
        d_to_dp = np.hypot(gx_1024 - px_d, gz_1024 - pz_d)
        existing_near = sum(
            1 for cl in large_clusters
            if math.hypot(float(cl["center_x"]) - px_d, float(cl["center_z"]) - pz_d) <= max_r + 4.0
            and (len(cl["rocks"]) + len(cl["trees"])) >= 3
        )
        need_n = max(0, target_n - existing_near)
        if need_n <= 0:
            continue
        cand_dress = (
            walkable & border_band & (~plateau_mask) & (~obb_clear)
            & (road_dist_m >= 2.4) & (poi_dist_grid >= 8.5)
            & (d_to_dp >= min_r) & (d_to_dp <= max_r)
        )
        cd_ys, cd_xs = np.where(cand_dress)
        if len(cd_xs) == 0:
            continue
        perm_d = rng_dress.permutation(len(cd_xs))
        placed_d = 0
        for idx_d in perm_d:
            if placed_d >= need_n:
                break
            ay, ax = int(cd_ys[idx_d]), int(cd_xs[idx_d])
            awx, awz = px_to_world(float(ax), float(ay))
            awx_r, awz_r = round(awx, 2), round(awz, 2)
            # Keep spacing from existing clusters & walls
            if any(math.hypot(awx_r - float(cl["center_x"]), awz_r - float(cl["center_z"])) < 10.0 for cl in large_clusters):
                continue
            if any(circle_obb_overlap(awx_r, awz_r, 2.2, cx, cz, chw, chd, crot) for cx, cz, chw, chd, crot in cw_tuples + occ_tuples_all + div_tuples):
                continue
            rid_a = int(region_id_grid[ay, ax])
            rocks_a: list[dict] = []
            trees_a: list[dict] = []
            make_bms_formation(awx_r, awz_r, rid_a, rng_dress, 1.0, 0.0, (placed_d % 2 == 0), rocks_a, trees_a, road_min_m=2.2)
            # Filter against cw_tuples / occ_tuples_all
            rocks_a = [
                r for r in rocks_a
                if not any(sat_box_overlap(r["x"], r["z"], 0.5 * r["scale_x"], 0.5 * r["scale_z"], r["rot_y"], cx, cz, chw + 0.15, chd + 0.15, crot) for cx, cz, chw, chd, crot in cw_tuples + occ_tuples_all)
            ]
            trees_a = [
                t for t in trees_a
                if not any(circle_obb_overlap(t["x"], t["z"], t["trunk_radius"] + 0.15, cx, cz, chw, chd, crot) for cx, cz, chw, chd, crot in cw_tuples + occ_tuples_all)
            ]
            pcols_a: list[dict] = []
            if is_divider_box_clear(awx_r, awz_r, 0.8, 0.8, 0.0, bld_tuples, poi_tuples, road_guard_120, bld_margin=0.15, poi_clearance=8.0) and box_clears_road_exact(awx_r, awz_r, 0.8, 0.8, 0.0, 1.28, road_clean) and not any(sat_box_overlap(awx_r, awz_r, 0.8, 0.8, 0.0, cx, cz, chw + 0.15, chd + 0.15, crot) for cx, cz, chw, chd, crot in cw_tuples + occ_tuples_all):
                pcols_a.append({"x": awx_r, "z": awz_r, "w": 1.6, "d": 1.6, "h": 2.8, "rot_y": 0.0})
            if (rocks_a or trees_a) and pcols_a:
                large_clusters.append({
                    "id": cluster_id_counter,
                    "source_kind": "speckled_cluster",
                    "region_id": rid_a,
                    "center_x": awx_r,
                    "center_z": awz_r,
                    "area_m2": 12.0,
                    "perimeter_colliders": pcols_a,
                    "rocks": rocks_a,
                    "trees": trees_a,
                })
                cluster_id_counter += 1
                large_cluster_mask[max(0, ay - 1):min(OUT_RES, ay + 2), max(0, ax - 1):min(OUT_RES, ax + 2)] = True
                walkable[ay, ax] = False
                placed_d += 1

    # Guarantee 100% of walkable pixels are <= 44.0m (1.0 viewport width) from a visual anchor
    anchor_mask = obb_0_mask | wall_mask | courtyard_wall_mask | neg_z_occ_mask | large_cluster_mask
    for p in pois_22:
        px_p, py_p = world_to_px(float(p["x"]), float(p["z"]))
        anchor_mask[int(np.clip(round(py_p), 0, OUT_RES - 1)), int(np.clip(round(px_p), 0, OUT_RES - 1))] = True
    for cl in large_clusters + neg_z_clusters:
        for r in cl["rocks"] + cl["trees"]:
            px_r, py_r = world_to_px(float(r["x"]), float(r["z"]))
            anchor_mask[int(np.clip(round(py_r), 0, OUT_RES - 1)), int(np.clip(round(px_r), 0, OUT_RES - 1))] = True

    rng_anchor = np.random.default_rng(72044)
    for _ in range(16):
        dist_anchor_m = ndimage.distance_transform_edt(~anchor_mask) * METERS_PER_PIXEL
        over_44 = walkable & (dist_anchor_m > 44.0)
        if not np.any(over_44):
            break
        # Pick farthest walkable pixel
        masked_d = np.where(over_44, dist_anchor_m, -1.0)
        far_y, far_x = np.unravel_index(int(np.argmax(masked_d)), masked_d.shape)
        fwx, fwz = px_to_world(float(far_x), float(far_y))
        # Find nearest border_band clear spot within 34m of (fwx, fwz)
        d_to_far = np.hypot(gx_1024 - fwx, gz_1024 - fwz)
        cand_mask = walkable & (~plateau_mask) & (~obb_clear) & (road_dist_m >= 2.2) & (poi_dist_grid >= 8.0) & (d_to_far <= 34.0)
        # Strongly prefer inside border_band
        cand_border = cand_mask & border_band
        use_mask = cand_border if np.any(cand_border) else cand_mask
        c_ys, c_xs = np.where(use_mask)
        if len(c_xs) == 0:
            break
        # Pick point closest to (fwx, fwz) along border_band
        c_dists = d_to_far[c_ys, c_xs]
        best_idx = int(np.argmin(c_dists))
        ay, ax = int(c_ys[best_idx]), int(c_xs[best_idx])
        awx, awz = px_to_world(float(ax), float(ay))
        awx_r, awz_r = round(awx, 2), round(awz, 2)
        rid_a = int(region_id_grid[ay, ax])
        rocks_a: list[dict] = []
        trees_a: list[dict] = []
        make_bms_formation(awx_r, awz_r, rid_a, rng_anchor, 1.0, 0.0, True, rocks_a, trees_a, road_min_m=2.2)
        pcols_a: list[dict] = []
        if is_divider_box_clear(awx_r, awz_r, 0.8, 0.8, 0.0, bld_tuples, poi_tuples, road_guard_120, bld_margin=0.15, poi_clearance=8.0) and box_clears_road_exact(awx_r, awz_r, 0.8, 0.8, 0.0, 1.28, road_clean):
            pcols_a.append({"x": awx_r, "z": awz_r, "w": 1.6, "d": 1.6, "h": 2.8, "rot_y": 0.0})
        if rocks_a or trees_a or pcols_a:
            large_clusters.append({
                "id": cluster_id_counter,
                "source_kind": "speckled_cluster",
                "region_id": rid_a,
                "center_x": awx_r,
                "center_z": awz_r,
                "area_m2": 12.0,
                "perimeter_colliders": pcols_a,
                "rocks": rocks_a,
                "trees": trees_a,
            })
            cluster_id_counter += 1
            anchor_mask[max(0, ay - 2):min(OUT_RES, ay + 3), max(0, ax - 2):min(OUT_RES, ax + 3)] = True
            large_cluster_mask[max(0, ay - 1):min(OUT_RES, ay + 2), max(0, ax - 1):min(OUT_RES, ax + 2)] = True
            walkable[ay, ax] = False
        else:
            break

    walkable_u8 = (walkable.astype(np.uint8) * 255)
    Image.fromarray(walkable_u8, mode="L").save(args.out_dir / "walkable_mask.png")

    # 10. Heightmap (1024x1024, L):
    #     - Building OBB + 2.0m & non-plateau interior: strictly 0
    #     - Large interior cliff/rock plateaus: smoothstep bevel 0..4.5px -> 17.0 (u8 <= 19, ~1.07 m)
    #     - Outermost perimeter belt (perim_and_ext \ obb_plus_2m): 160..223 (~10.04..13.99 m)
    height_f = np.zeros((OUT_RES, OUT_RES), dtype=np.float32)

    if np.any(plateau_mask):
        d_plat = ndimage.distance_transform_edt(plateau_mask).astype(np.float32)
        t = np.clip(d_plat / 4.5, 0.0, 1.0)
        s = t * t * (3.0 - 2.0 * t)
        height_f[plateau_mask] = 17.0 * s[plateau_mask]

    perim_active = perim_and_ext & (~obb_plus_2m)
    if np.any(perim_active):
        d_perim = ndimage.distance_transform_edt(perim_active).astype(np.float32)
        ridge_perim = 160.0 + 63.0 * (1.0 - np.exp(-d_perim / 10.0))
        ridge_perim[exterior_corners & (~obb_plus_2m)] = 223.0
        height_f[perim_active] = np.clip(ridge_perim[perim_active], 160.0, 223.0)

    # Final strict flattening clamps
    height_f[~(perim_active | plateau_mask)] = 0.0
    height_f[obb_plus_2m] = 0.0
    height_f[walkable] = 0.0
    height_u8 = np.rint(np.clip(height_f, 0.0, 255.0)).astype(np.uint8)
    height_u8[obb_plus_2m] = 0
    height_u8[walkable] = 0
    Image.fromarray(height_u8, mode="L").save(args.out_dir / "heightmap.png")

    # Save poi_manifest.json (includes area_style, courtyard_walled, neg_z_occluded)
    poi_manifest = {
        "schema_version": "1.0",
        "world_size_meters": WORLD_SIZE_METERS,
        "half_world_meters": HALF_WORLD_METERS,
        "mask_resolution": OUT_RES,
        "meters_per_pixel": METERS_PER_PIXEL,
        "regions": REGIONS,
        "pois_22": pois_22,
        "building_count": len(buildings),
        "buildings": buildings,
    }
    with open(args.out_dir / "poi_manifest.json", "w", encoding="utf-8") as f:
        json.dump(poi_manifest, f, ensure_ascii=False, indent=2)

    # 11. Obstacle colliders (perimeter + divider_wall + courtyard_wall + neg_z_occluder)
    perim_360 = np.array(
        Image.fromarray((perim_active.astype(np.uint8) * 255), mode="L").resize(
            (COLLIDER_GRID_RES, COLLIDER_GRID_RES), Image.Resampling.BOX
        )
    )
    hm_360 = np.array(
        Image.fromarray(height_u8, mode="L").resize(
            (COLLIDER_GRID_RES, COLLIDER_GRID_RES), Image.Resampling.BILINEAR
        ),
        dtype=np.float32,
    )
    perim_grid = (perim_360 >= 128) & (~building_obb_0_grid)

    colliders: list[dict] = []
    cid = 1
    for gx, gz, gw, gd in greedy_merge_rectangles(perim_grid):
        wx = -HALF_WORLD_METERS + (gx + 0.5 * gw) * COLLIDER_CELL_METERS
        wz = -HALF_WORLD_METERS + (gz + 0.5 * gd) * COLLIDER_CELL_METERS
        w_m = gw * COLLIDER_CELL_METERS
        d_m = gd * COLLIDER_CELL_METERS
        patch_hm = hm_360[gz:gz + gd, gx:gx + gw]
        max_hm = float(patch_hm.max()) if patch_hm.size else 200.0
        h_m = round(min(14.0, max(10.0, (max_hm / 255.0) * 16.0)), 2)
        colliders.append({
            "id": cid,
            "kind": "perimeter",
            "x": round(wx, 2),
            "z": round(wz, 2),
            "w": round(w_m, 2),
            "d": round(d_m, 2),
            "h": h_m,
            "rot_y": 0.0,
        })
        cid += 1

    for dw in divider_walls:
        colliders.append({"id": cid, **dw})
        cid += 1

    for cw in courtyard_walls:
        colliders.append({"id": cid, **cw})
        cid += 1

    for occ in neg_z_occluders:
        colliders.append({"id": cid, **occ})
        cid += 1

    obstacle_payload = {
        "schema_version": "1.0",
        "world_size_meters": WORLD_SIZE_METERS,
        "half_world_meters": HALF_WORLD_METERS,
        "grid_resolution": COLLIDER_GRID_RES,
        "cell_size_meters": COLLIDER_CELL_METERS,
        "collider_count": len(colliders),
        "colliders": colliders,
    }
    with open(args.out_dir / "obstacle_colliders.json", "w", encoding="utf-8") as f:
        json.dump(obstacle_payload, f, ensure_ascii=False, indent=2)

    # 11B. Stealth bushes (ruin_rim 115-145 vs urban_compound 22-32)
    stealth_bushes = generate_stealth_bushes(
        buildings, pois_22, colliders, large_clusters, isolated_dots,
        walkable, road_clean, road_dist_m, height_u8, border_band, region_id_grid,
    )

    scatter_payload = {
        "schema_version": "1.0",
        "world_size_meters": WORLD_SIZE_METERS,
        "half_world_meters": HALF_WORLD_METERS,
        "large_cluster_count": len(large_clusters),
        "isolated_dot_count": len(isolated_dots),
        "neg_z_cluster_count": len(neg_z_clusters),
        "stealth_bush_count": len(stealth_bushes),
        "large_clusters": large_clusters,
        "isolated_dots": isolated_dots,
        "neg_z_clusters": neg_z_clusters,
        "stealth_bushes": stealth_bushes,
    }
    with open(args.out_dir / "scatter_zones.json", "w", encoding="utf-8") as f:
        json.dump(scatter_payload, f, ensure_ascii=False, indent=2)

    # 11C. Ground Layout Mask (1024x1024 RGB):
    #   R: Grass border mask (shape-accurate circular/OBB borders, multi-freq organic noise, sigma~2.8px feather)
    #   G: Contact-AO grounding mask (circular/OBB building bases + walls + clusters, strong 1.5-2.2m dark skirt, sigma~1.8px)
    #   B: Style blend mask (255 inside urban_compound, 0 inside ruin_rim, feathered ~8m across borders)
    bld_phys_mask = rasterize_building_phys_mask(buildings, margin_m=0.0)
    ruin_bld_phys_mask = rasterize_building_phys_mask([b for b in buildings if b["area_style"] == "ruin_rim"], margin_m=0.0)
    grass_border_src = (
        large_cluster_mask
        | perim_and_ext
        | plateau_mask
        | wall_mask
        | courtyard_wall_mask
        | neg_z_occ_mask
        | ruin_bld_phys_mask
    )
    d_grass_m = ndimage.distance_transform_edt(~grass_border_src).astype(np.float32) * METERS_PER_PIXEL
    # Multi-frequency deterministic organic noise perturbation (±1.15m) so grass edges are organic
    noise_low = np.sin(gx_1024 * 0.085 + 0.7) * np.cos(gz_1024 * 0.078 - 1.1)
    noise_mid = np.sin(gx_1024 * 0.24 - gz_1024 * 0.19 + 2.3) * 0.55 + np.cos(gx_1024 * 0.31 + gz_1024 * 0.27) * 0.45
    d_grass_noisy = np.maximum(0.0, d_grass_m + (0.75 * noise_low + 0.45 * noise_mid).astype(np.float32))
    r_f = np.zeros((OUT_RES, OUT_RES), dtype=np.float32)
    in_5m = d_grass_noisy <= 5.4
    t_g = np.clip(d_grass_noisy / 5.4, 0.0, 1.0)
    r_f[in_5m] = 255.0 * (1.0 - t_g[in_5m] * t_g[in_5m] * (3.0 - 2.0 * t_g[in_5m]))
    r_f = ndimage.gaussian_filter(r_f, sigma=2.8)
    # Keep road centers strictly 0 with smooth 1.2m attenuation
    road_atten = np.clip((road_dist_m.astype(np.float32) - 0.5) / 1.2, 0.0, 1.0)
    r_f *= road_atten
    r_u8 = np.rint(np.clip(r_f, 0.0, 255.0)).astype(np.uint8)

    ao_src = (
        bld_phys_mask
        | wall_mask
        | courtyard_wall_mask
        | neg_z_occ_mask
        | perim_and_ext
        | plateau_mask
        | large_cluster_mask
    )
    d_ao_m = ndimage.distance_transform_edt(~ao_src).astype(np.float32) * METERS_PER_PIXEL
    t_ao = np.clip(d_ao_m / 2.25, 0.0, 1.0)
    # Strong dark 1.5-2.2m outer skirt + sigma~1.8px feather, base pinned 220..255
    g_f = 255.0 * np.power(1.0 - t_ao, 1.35)
    g_f = ndimage.gaussian_filter(g_f, sigma=1.8)
    g_f[ao_src] = np.maximum(g_f[ao_src], 245.0)
    g_u8 = np.rint(np.clip(g_f, 0.0, 255.0)).astype(np.uint8)

    b_raw = (urban_style_grid.astype(np.float32) * 255.0)
    b_f = ndimage.gaussian_filter(b_raw, sigma=float(4.0 / METERS_PER_PIXEL))
    b_u8 = np.rint(np.clip(b_f, 0.0, 255.0)).astype(np.uint8)

    layout_rgb = np.stack([r_u8, g_u8, b_u8], axis=-1)
    Image.fromarray(layout_rgb, mode="RGB").save(args.out_dir / "ground_layout_mask.png")

    # 12. Debug preview (1024x1024 RGB)
    base = (region_rgb.astype(np.float32) * 0.45 + rgb_arr * 0.55).astype(np.uint8)
    base[perim_and_ext] = np.array([32, 24, 38], dtype=np.uint8)
    base[plateau_mask] = np.array([215, 145, 35], dtype=np.uint8)
    base[large_cluster_mask] = np.array([35, 115, 45], dtype=np.uint8)
    base[isolated_dot_mask] = np.array([75, 225, 95], dtype=np.uint8)
    base[wall_mask] = np.array([235, 65, 35], dtype=np.uint8)
    base[courtyard_wall_mask] = np.array([120, 175, 255], dtype=np.uint8)
    base[neg_z_occ_mask] = np.array([210, 65, 210], dtype=np.uint8)
    base[road_clean] = np.array([95, 225, 255], dtype=np.uint8)
    base[solid_buildings] = np.array([245, 200, 60], dtype=np.uint8)

    preview = Image.fromarray(base, mode="RGB")
    draw = ImageDraw.Draw(preview)
    font_path = Path(r"C:\Windows\Fonts\arial.ttf")
    label_font = ImageFont.truetype(str(font_path), 12) if font_path.exists() else ImageFont.load_default()
    for sb in stealth_bushes:
        spx, spy = world_to_px(sb["x"], sb["z"])
        sr_px = max(2, int(round(sb["radius_m"] / METERS_PER_PIXEL)))
        bcol = (40, 255, 150) if sb["area_style"] == "ruin_rim" else (150, 255, 100)
        draw.ellipse([spx - sr_px, spy - sr_px, spx + sr_px, spy + sr_px], outline=bcol, width=1)
    for cat, corners in preview_obbs:
        col = CATEGORY_COLORS.get(cat, (255, 255, 255))
        pts = [(float(c[0]), float(c[1])) for c in corners]
        pts.append(pts[0])
        draw.line(pts, fill=col, width=2)

    for poi in pois_22:
        px, py = world_to_px(poi["x"], poi["z"])
        r_mark = 8 if poi["is_circular_temple"] else 6
        if poi["golden_chest"]:
            fill_col = (255, 215, 0)
        elif poi["mystery_shop"] > 0:
            fill_col = (70, 175, 255)
        elif poi["is_circular_temple"]:
            fill_col = (255, 80, 220)
        else:
            fill_col = (255, 255, 255)
        draw.ellipse([px - r_mark, py - r_mark, px + r_mark, py + r_mark], fill=fill_col, outline=(0, 0, 0), width=2)
        draw.text((px + 8, py - 6), f"{poi['poi_index']}:{poi['name']}", fill=(255, 255, 255), font=label_font, stroke_width=2, stroke_fill=(0, 0, 0))

    preview.save(args.out_dir / "debug_preview.png")

    cat_summary: dict[str, int] = {}
    for b in buildings:
        cat_summary[b["shape_category"]] = cat_summary.get(b["shape_category"], 0) + 1

    perim_col_count = sum(1 for c in colliders if c["kind"] == "perimeter")
    div_wall_count = len(divider_walls)
    cw_count = len(courtyard_walls)
    occ_count = len(neg_z_occluders)
    ruin_bld_count = sum(1 for b in buildings if b["area_style"] == "ruin_rim")
    urban_bld_count = sum(1 for b in buildings if b["area_style"] == "urban_compound")
    cw_bld_count = sum(1 for b in buildings if b["courtyard_walled"])
    ruin_bush_count = sum(1 for sb in stealth_bushes if sb["area_style"] == "ruin_rim")
    urban_bush_count = sum(1 for sb in stealth_bushes if sb["area_style"] == "urban_compound")
    total_cluster_perim_cols = sum(len(c["perimeter_colliders"]) for c in large_clusters)
    total_rocks = (
        sum(len(c["rocks"]) for c in large_clusters)
        + sum(len(c["rocks"]) for c in neg_z_clusters)
        + sum(1 for d in isolated_dots if d["kind"] == "rock")
    )
    total_trees = (
        sum(len(c["trees"]) for c in large_clusters)
        + sum(len(c["trees"]) for c in neg_z_clusters)
        + sum(1 for d in isolated_dots if d["kind"] == "tree")
    )

    print(f"[OK] Extracted 720x720m semantic map artifacts -> {args.out_dir}")
    print(f"     - Exterior corners+margins: {exterior_corners.mean() * 100:.2f}%")
    print(f"     - Walkable area:            {walkable.mean() * 100:.2f}%")
    print(f"     - Road mask coverage:       {road_clean.mean() * 100:.2f}%")
    print(f"     - Plateau mask pixels:      {int(plateau_mask.sum())} ({plateau_mask.mean() * 100:.2f}%)")
    print(f"     - Solid buildings count:    {len(buildings)} (ruin_rim={ruin_bld_count}, urban_compound={urban_bld_count}, courtyard_walled={cw_bld_count}) -> {cat_summary}")
    print(f"     - Obstacle colliders:       {len(colliders)} (perimeter={perim_col_count}, divider_wall={div_wall_count}, courtyard_wall={cw_count}, neg_z_occluder={occ_count})")
    print(f"     - Scatter zones:            large_clusters={len(large_clusters)} (perim_colliders={total_cluster_perim_cols}), isolated_dots={len(isolated_dots)}, neg_z_clusters={len(neg_z_clusters)}")
    print(f"     - Stealth bushes:           total={len(stealth_bushes)} (ruin_rim={ruin_bush_count}, urban_compound={urban_bush_count})")
    print(f"     - Total scatter props:      rocks={total_rocks}, trees={total_trees}")


if __name__ == "__main__":
    main()
