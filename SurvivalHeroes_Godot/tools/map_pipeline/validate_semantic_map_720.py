"""
validate_semantic_map_720.py
Automated validation suite for assets/maps/map720/ outputs (R1-R3 / AC-1..AC-5).
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage import morphology

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_DATA_DIR = ROOT / "assets" / "maps" / "map720"
DEFAULT_INPUT = ROOT / "assets" / "maps" / "map720" / "source" / "map_2d_source.jpg"

WORLD_SIZE_METERS = 720.0
HALF_WORLD_METERS = 360.0
OUT_RES = 1024
METERS_PER_PIXEL = WORLD_SIZE_METERS / float(OUT_RES)
VALID_AREA_STYLES = {"ruin_rim", "urban_compound"}
FORBIDDEN_PROP_TOKENS = ("sample.glb",)

EXPECTED_REGIONS = {
    0: ("nw_exile_prison", (72, 110, 88)),
    1: ("ne_tribal_ruins", (64, 152, 168)),
    2: ("center_citadel", (148, 138, 120)),
    3: ("west_cathedral", (138, 66, 74)),
    4: ("sw_goldtown_mine", (178, 134, 72)),
    5: ("se_crypt_temple", (96, 82, 128)),
}

R3_HEIGHTS = {
    "square_building": (3.8, 2.2),
    "round_hut_cluster": (3.8, 2.2),
    "rectangular_hall": (4.0, 2.5),
    "l_shaped_building": (4.0, 2.5),
    "citadel_fortress": (6.0, 4.5),
    "circular_temple": (6.0, 4.5),
}

VALID_SHAPE_CATEGORIES = set(R3_HEIGHTS.keys())


def check(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def world_to_px_idx(wx: float, wz: float) -> tuple[int, int]:
    px = int(np.clip(round((wx / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
    py = int(np.clip(round((wz / WORLD_SIZE_METERS + 0.5) * OUT_RES), 0, OUT_RES - 1))
    return px, py


def build_obb_mask(buildings: list[dict], margin_m: float) -> np.ndarray:
    """Rasterize union of building OBBs expanded by margin_m onto 1024x1024 grid."""
    xs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx, gz = np.meshgrid(xs, zs)
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        hw = float(b["width_m"]) * 0.5 + margin_m
        hd = float(b["depth_m"]) * 0.5 + margin_m
        rot_y = float(b["rot_y"])
        c = math.cos(rot_y)
        s = math.sin(rot_y)
        dx = gx - bx
        dz = gz - bz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        mask |= (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return mask


ROUND_SHAPE_CATEGORIES = {"circular_temple", "round_hut_cluster"}


def is_round_building(b: dict) -> bool:
    return b.get("shape_category") in ROUND_SHAPE_CATEGORIES


def build_footprint_mask(buildings: list[dict], margin_m: float = 0.0) -> np.ndarray:
    """Rasterize true 3D building footprints (Cylinder for round buildings, OBB for rectangular)."""
    xs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx, gz = np.meshgrid(xs, zs)
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        if is_round_building(b):
            rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
            mask |= ((gx - bx) ** 2 + (gz - bz) ** 2) <= rad * rad
        else:
            hw = float(b["width_m"]) * 0.5 + margin_m
            hd = float(b["depth_m"]) * 0.5 + margin_m
            rot_y = float(b["rot_y"])
            c = math.cos(rot_y)
            s = math.sin(rot_y)
            dx = gx - bx
            dz = gz - bz
            lx = dx * c - dz * s
            lz = dx * s + dz * c
            mask |= (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return mask


def point_in_any_obb(wx: float, wz: float, buildings: list[dict], margin_m: float = 0.0) -> bool:
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        if is_round_building(b):
            rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
            if math.hypot(wx - bx, wz - bz) <= rad:
                return True
        else:
            dx = wx - bx
            dz = wz - bz
            rot_y = float(b["rot_y"])
            c = math.cos(rot_y)
            s = math.sin(rot_y)
            lx = dx * c - dz * s
            lz = dx * s + dz * c
            if abs(lx) <= float(b["width_m"]) * 0.5 + margin_m and abs(lz) <= float(b["depth_m"]) * 0.5 + margin_m:
                return True
    return False


def obb_overlaps_obb(
    ax: float, az: float, ahw: float, ahd: float, arot: float,
    bx: float, bz: float, bhw: float, bhd: float, brot: float,
) -> bool:
    """Exact rotated 2D SAT test matching Godot Basis(Vector3.UP, rot_y)."""
    ca, sa = math.cos(arot), math.sin(arot)
    cb, sb = math.cos(brot), math.sin(brot)
    ua = (ca, -sa)
    va = (sa, ca)
    ub = (cb, -sb)
    vb = (sb, cb)
    dx = bx - ax
    dz = bz - az
    for lx, lz in (ua, va, ub, vb):
        dist = abs(dx * lx + dz * lz)
        ra = ahw * abs(ua[0] * lx + ua[1] * lz) + ahd * abs(va[0] * lx + va[1] * lz)
        rb = bhw * abs(ub[0] * lx + ub[1] * lz) + bhd * abs(vb[0] * lx + vb[1] * lz)
        if dist >= ra + rb - 1e-5:
            return False
    return True


def circle_overlaps_obb(
    cx: float, cz: float, r: float,
    bx: float, bz: float, bhw: float, bhd: float, brot: float,
) -> bool:
    """Exact 2D circle vs rotated OBB overlap test."""
    if r <= 0.0:
        return False
    dx = cx - bx
    dz = cz - bz
    c = math.cos(brot)
    s = math.sin(brot)
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    qx = min(max(lx, -bhw), bhw)
    qz = min(max(lz, -bhd), bhd)
    dist_sq = (lx - qx) ** 2 + (lz - qz) ** 2
    return dist_sq < (r - 1e-5) ** 2


def obb_overlaps_any_building(
    ax: float, az: float, ahw: float, ahd: float, arot: float,
    buildings: list[dict], margin_m: float = 0.0,
) -> bool:
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        if is_round_building(b):
            rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
            if circle_overlaps_obb(bx, bz, rad, ax, az, ahw, ahd, arot):
                return True
        else:
            if obb_overlaps_obb(
                ax, az, ahw, ahd, arot,
                bx, bz,
                float(b["width_m"]) * 0.5 + margin_m,
                float(b["depth_m"]) * 0.5 + margin_m,
                float(b["rot_y"]),
            ):
                return True
    return False


def circle_overlaps_any_building(
    cx: float, cz: float, r: float,
    buildings: list[dict], margin_m: float = 0.0,
) -> bool:
    for b in buildings:
        bx = float(b["x"])
        bz = float(b["z"])
        if is_round_building(b):
            rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
            if math.hypot(cx - bx, cz - bz) < (r + rad - 1e-5):
                return True
        else:
            if circle_overlaps_obb(
                cx, cz, r,
                bx, bz,
                float(b["width_m"]) * 0.5 + margin_m,
                float(b["depth_m"]) * 0.5 + margin_m,
                float(b["rot_y"]),
            ):
                return True
    return False


def obb_overlaps_any_poi(
    ax: float, az: float, ahw: float, ahd: float, arot: float,
    pois: list[dict], clearance_m: float = 2.0,
) -> bool:
    for p in pois:
        if circle_overlaps_obb(float(p["x"]), float(p["z"]), clearance_m, ax, az, ahw, ahd, arot):
            return True
    return False


def circle_overlaps_any_poi(
    cx: float, cz: float, r: float,
    pois: list[dict], clearance_m: float = 2.0,
) -> bool:
    lim = r + clearance_m - 1e-5
    for p in pois:
        if math.hypot(cx - float(p["x"]), cz - float(p["z"])) < lim:
            return True
    return False


def obb_overlaps_road_mask(
    cx: float, cz: float, hw: float, hd: float, rot_y: float, road_bool: np.ndarray,
) -> bool:
    px_c, py_c = world_to_px_idx(cx, cz)
    if road_bool[py_c, px_c]:
        return True
    c = math.cos(rot_y)
    s = math.sin(rot_y)
    extent_x = hw * abs(c) + hd * abs(s)
    extent_z = hw * abs(s) + hd * abs(c)
    px_min = max(0, int(math.floor(((cx - extent_x) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    px_max = min(OUT_RES - 1, int(math.ceil(((cx + extent_x) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    py_min = max(0, int(math.floor(((cz - extent_z) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    py_max = min(OUT_RES - 1, int(math.ceil(((cz + extent_z) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    sub_road = road_bool[py_min:py_max + 1, px_min:px_max + 1]
    if not np.any(sub_road):
        return False
    xs = (np.arange(px_min, px_max + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(py_min, py_max + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx, gz = np.meshgrid(xs, zs)
    dx = gx - cx
    dz = gz - cz
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    in_obb = (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return bool(np.any(sub_road & in_obb))


def circle_overlaps_road_mask(cx: float, cz: float, r: float, road_bool: np.ndarray) -> bool:
    px_c, py_c = world_to_px_idx(cx, cz)
    if road_bool[py_c, px_c]:
        return True
    px_min = max(0, int(math.floor(((cx - r) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    px_max = min(OUT_RES - 1, int(math.ceil(((cx + r) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    py_min = max(0, int(math.floor(((cz - r) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    py_max = min(OUT_RES - 1, int(math.ceil(((cz + r) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
    sub_road = road_bool[py_min:py_max + 1, px_min:px_max + 1]
    if not np.any(sub_road):
        return False
    xs = (np.arange(px_min, px_max + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(py_min, py_max + 1, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    gx, gz = np.meshgrid(xs, zs)
    in_circle = ((gx - cx) ** 2 + (gz - cz) ** 2) <= (r ** 2)
    return bool(np.any(sub_road & in_circle))


def rasterize_boxes_mask(boxes: list[dict]) -> np.ndarray:
    """Rasterize oriented boxes ({x, z, w, d, rot_y}) onto the 1024x1024 grid."""
    mask = np.zeros((OUT_RES, OUT_RES), dtype=bool)
    xs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    zs = (np.arange(OUT_RES, dtype=np.float64) / float(OUT_RES) - 0.5) * WORLD_SIZE_METERS
    for box in boxes:
        cx = float(box["x"])
        cz = float(box["z"])
        hw = float(box["w"]) * 0.5
        hd = float(box["d"]) * 0.5
        rot_y = float(box.get("rot_y", 0.0))
        c = math.cos(rot_y)
        s = math.sin(rot_y)
        ex = hw * abs(c) + hd * abs(s) + METERS_PER_PIXEL
        ez = hw * abs(s) + hd * abs(c) + METERS_PER_PIXEL
        px0 = max(0, int(math.floor(((cx - ex) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
        px1 = min(OUT_RES - 1, int(math.ceil(((cx + ex) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
        py0 = max(0, int(math.floor(((cz - ez) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
        py1 = min(OUT_RES - 1, int(math.ceil(((cz + ez) / WORLD_SIZE_METERS + 0.5) * OUT_RES)))
        if px0 > px1 or py0 > py1:
            continue
        dx = xs[px0:px1 + 1][None, :] - cx
        dz = zs[py0:py1 + 1][:, None] - cz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        mask[py0:py1 + 1, px0:px1 + 1] |= (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return mask


def outward_edge_normal_world(px: float, pz: float, b: dict) -> tuple[float, float]:
    """Return world-space outward unit normal from the nearest edge of building OBB b to (px, pz)."""
    bx, bz = float(b["x"]), float(b["z"])
    hw, hd = float(b["width_m"]) * 0.5, float(b["depth_m"]) * 0.5
    rot_y = float(b["rot_y"])
    c, s = math.cos(rot_y), math.sin(rot_y)
    dx, dz = px - bx, pz - bz
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    qx = min(max(lx, -hw), hw)
    qz = min(max(lz, -hd), hd)
    olx, olz = lx - qx, lz - qz
    olen = math.hypot(olx, olz)
    if olen < 1e-6:
        # Fallback: pick nearest OBB face
        dists = [
            (abs(hw - lx), 1.0, 0.0),
            (abs(lx + hw), -1.0, 0.0),
            (abs(hd - lz), 0.0, 1.0),
            (abs(lz + hd), 0.0, -1.0),
        ]
        _, olx, olz = min(dists, key=lambda t: t[0])
    else:
        olx /= olen
        olz /= olen
    nx = olx * c + olz * s
    nz = -olx * s + olz * c
    return nx, nz


def obb_north_z_at_x(x_world: float, b: dict) -> float | None:
    """Return northernmost (minimum Z) point on building OBB boundary along world X = x_world, or None."""
    bx, bz = float(b["x"]), float(b["z"])
    hw, hd = float(b["width_m"]) * 0.5, float(b["depth_m"]) * 0.5
    rot_y = float(b["rot_y"])
    c, s = math.cos(rot_y), math.sin(rot_y)
    corners_local = [(-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)]
    corners_w = [(bx + lx * c + lz * s, bz - lx * s + lz * c) for lx, lz in corners_local]
    z_hits: list[float] = []
    for i in range(4):
        x1, z1 = corners_w[i]
        x2, z2 = corners_w[(i + 1) % 4]
        if (x1 <= x_world <= x2) or (x2 <= x_world <= x1):
            if abs(x2 - x1) < 1e-7:
                z_hits.extend([z1, z2])
            else:
                t = (x_world - x1) / (x2 - x1)
                if -1e-6 <= t <= 1.0 + 1e-6:
                    z_hits.append(z1 + t * (z2 - z1))
    return min(z_hits) if z_hits else None


def reconstruct_perim_and_ext(src_path: Path) -> np.ndarray:
    src_arr = np.array(
        Image.open(src_path).convert("RGB").resize((OUT_RES, OUT_RES), Image.Resampling.BILINEAR),
        dtype=np.float32,
    )
    r_ch, g_ch, b_ch = src_arr[..., 0], src_arr[..., 1], src_arr[..., 2]
    yellow = (r_ch > 155.0) & (g_ch > 115.0) & (b_ch < 115.0) & ((r_ch - b_ch) > 65.0)
    lum = 0.299 * r_ch + 0.587 * g_ch + 0.114 * b_ch
    obstacle = (~yellow) & (lum < 128.0)
    non_obstacle = (~yellow) & (lum >= 128.0)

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

    obs_lbl, _ = ndimage.label(obstacle, structure=np.ones((3, 3), dtype=np.int32))
    ext_near = morphology.dilation(exterior_corners, morphology.disk(2))
    border_labels = set(obs_lbl[ext_near & obstacle].tolist())
    border_labels.discard(0)
    perimeter_obstacle = np.isin(obs_lbl, list(border_labels))
    return perimeter_obstacle | exterior_corners


def main() -> None:
    parser = argparse.ArgumentParser(description="Validate assets/maps/map720 extraction outputs.")
    parser.add_argument("--data-dir", type=Path, default=DEFAULT_DATA_DIR)
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    args = parser.parse_args()

    d = args.data_dir
    required = [
        "heightmap.png",
        "road_mask.png",
        "region_mask.png",
        "walkable_mask.png",
        "ground_layout_mask.png",
        "poi_manifest.json",
        "obstacle_colliders.json",
        "scatter_zones.json",
        "debug_preview.png",
    ]
    for fname in required:
        check((d / fname).exists(), f"Missing output artifact: {d / fname}")

    hm_img = Image.open(d / "heightmap.png")
    rm_img = Image.open(d / "road_mask.png")
    reg_img = Image.open(d / "region_mask.png")
    walk_img = Image.open(d / "walkable_mask.png")
    layout_img = Image.open(d / "ground_layout_mask.png")
    dbg_img = Image.open(d / "debug_preview.png")

    for name, im, expected_mode in (
        ("heightmap.png", hm_img, "L"),
        ("road_mask.png", rm_img, "L"),
        ("walkable_mask.png", walk_img, "L"),
        ("region_mask.png", reg_img, "RGB"),
        ("ground_layout_mask.png", layout_img, "RGB"),
        ("debug_preview.png", dbg_img, "RGB"),
    ):
        check(im.size == (OUT_RES, OUT_RES), f"{name} size {im.size} != (1024, 1024)")
        check(im.mode == expected_mode, f"{name} mode {im.mode} != {expected_mode}")

    hm = np.array(hm_img, dtype=np.uint8)
    road = np.array(rm_img, dtype=np.uint8)
    walk = np.array(walk_img, dtype=np.uint8)
    reg = np.array(reg_img, dtype=np.uint8)
    layout = np.array(layout_img, dtype=np.uint8)

    with open(d / "poi_manifest.json", "r", encoding="utf-8") as f:
        manifest = json.load(f)
    with open(d / "obstacle_colliders.json", "r", encoding="utf-8") as f:
        obs_data = json.load(f)
    with open(d / "scatter_zones.json", "r", encoding="utf-8") as f:
        scatter_data = json.load(f)

    buildings = manifest["buildings"]

    # 1. Walkable vs heightmap invariants (AC-1, AC-2, AC-3)
    unique_walk = set(np.unique(walk).tolist())
    check(unique_walk == {0, 255}, f"walkable_mask unexpected values: {unique_walk}")

    walk_bool = walk == 255
    blocked_bool = walk == 0
    check(int(hm[walk_bool].max()) == 0, f"AC-2: Walkable heightmap max {hm[walk_bool].max()} != 0")
    check(int(hm.max()) <= 223, f"AC-1: Heightmap max {hm.max()} exceeds 223 (13.99 m)")

    # Forbidden gap between plateau max (19) and perimeter min (160)
    forbidden_band = (hm > 19) & (hm < 160)
    check(
        int(forbidden_band.sum()) == 0,
        f"AC-1/AC-3: Found {int(forbidden_band.sum())} pixels in forbidden height band (19, 160)",
    )

    # Verify exterior corners are blocked & in [220, 223]
    for cy, cx in ((0, 0), (0, 1023), (1023, 0), (1023, 1023)):
        check(walk[cy, cx] == 0, f"AC-1: Exterior corner ({cx},{cy}) must not be walkable")
        check(220 <= int(hm[cy, cx]) <= 223, f"AC-1: Exterior corner ({cx},{cy}) height {hm[cy, cx]} not in [220, 223]")

    # Building OBB + 2.0m flattening check (AC-2)
    obb_inner = build_obb_mask(buildings, 1.95)
    obb_outer = build_obb_mask(buildings, 2.05)
    obb_max_h = int(hm[obb_inner].max()) if np.any(obb_inner) else 0
    check(obb_max_h == 0, f"AC-2: heightmap inside OBB+2.0m must be 0, got max={obb_max_h}")

    if args.input.exists():
        perim_and_ext = reconstruct_perim_and_ext(args.input)
        perim_active = perim_and_ext & (~obb_outer)
        check(np.any(perim_active), "AC-1: Reconstructed perim_and_ext \\ obb_plus_2m is empty")
        p_min = int(hm[perim_active].min())
        p_max = int(hm[perim_active].max())
        check(160 <= p_min and p_max <= 223, f"AC-1: perim_and_ext \\ obb_plus_2m range [{p_min}, {p_max}] not in [160, 223]")
        # All interior pixels outside perim_and_ext must be <= 19
        interior_mask = ~perim_and_ext
        int_max = int(hm[interior_mask].max())
        check(int_max <= 19, f"AC-3: Interior max height {int_max} > 19 (1.192 m)")
    else:
        perim_and_ext = hm >= 160
        interior_mask = ~perim_and_ext

    # AC-3: Smooth interior plateaus
    plateau_mask = interior_mask & (hm > 0)
    check(np.any(plateau_mask), "AC-3: Expected at least one raised interior plateau (hm in 1..19)")
    check(int(hm[plateau_mask].max()) <= 19, f"AC-3: Plateau max {hm[plateau_mask].max()} > 19")
    plateau_core = morphology.erosion(plateau_mask, morphology.disk(4))
    check(np.any(plateau_core), "AC-3: Plateau core (erode 4 px) is empty")
    core_vals = hm[plateau_core]
    core_min, core_max = int(core_vals.min()), int(core_vals.max())
    core_std = float(core_vals.std())
    check(
        13 <= core_min and core_max <= 19,
        f"AC-3: Plateau core values [{core_min}, {core_max}] outside [13, 19] (0.816-1.192 m)",
    )
    check(core_std <= 1.0, f"AC-3: Plateau core std {core_std:.3f} > 1.0 u8 (not flat-topped)")

    # 2. Road mask invariants
    road_bool = road > 127
    road_pct = float(road_bool.mean() * 100.0)
    check(2.5 <= road_pct <= 5.0, f"Road coverage {road_pct:.2f}% outside [2.5%, 5.0%]")
    check(int((road_bool & blocked_bool).sum()) == 0, "Road mask overlaps blocked obstacle/exterior pixels")
    check(int(hm[road_bool].max()) == 0, "Road pixels must have heightmap == 0")

    if args.input.exists():
        src_arr = np.array(
            Image.open(args.input).convert("RGB").resize((OUT_RES, OUT_RES), Image.Resampling.BILINEAR),
            dtype=np.float32,
        )
        r_ch, g_ch, b_ch = src_arr[..., 0], src_arr[..., 1], src_arr[..., 2]
        yellow = (r_ch > 155.0) & (g_ch > 115.0) & (b_ch < 115.0) & ((r_ch - b_ch) > 65.0)
        solid_cores = morphology.opening(yellow, morphology.disk(4))
        core_overlap = int((road_bool & solid_cores).sum())
        check(core_overlap == 0, f"Road mask overlaps solid building cores by {core_overlap} px")

    # 3. Region mask exact 6 RGB colors & no anti-aliasing
    flat_rgb = reg.reshape(-1, 3)
    uniq_colors, counts = np.unique(flat_rgb, axis=0, return_counts=True)
    expected_rgb_set = {rgb: rid for rid, (_, rgb) in EXPECTED_REGIONS.items()}
    check(len(uniq_colors) == 6, f"region_mask has {len(uniq_colors)} unique colors, expected exactly 6")
    reg_id_map = np.zeros((OUT_RES, OUT_RES), dtype=np.int32)
    for col, cnt in zip(uniq_colors, counts):
        tup = (int(col[0]), int(col[1]), int(col[2]))
        check(tup in expected_rgb_set, f"Unexpected region RGB {tup}")
        pct = float(cnt) / float(OUT_RES * OUT_RES) * 100.0
        check(pct >= 5.0, f"Region RGB {tup} area {pct:.2f}% too small")
        mask_c = (reg[..., 0] == tup[0]) & (reg[..., 1] == tup[1]) & (reg[..., 2] == tup[2])
        reg_id_map[mask_c] = expected_rgb_set[tup]

    # 4. POI manifest & R3 standardized heights
    check(manifest["world_size_meters"] == 720.0, "world_size_meters != 720.0")
    check(manifest["half_world_meters"] == 360.0, "half_world_meters != 360.0")
    check(manifest["mask_resolution"] == 1024, "mask_resolution != 1024")
    check(abs(manifest["meters_per_pixel"] - 0.703125) < 1e-6, "meters_per_pixel != 0.703125")
    check(len(manifest["regions"]) == 6, "regions count != 6")
    for r in manifest["regions"]:
        rid = r["region_id"]
        exp_key, exp_rgb = EXPECTED_REGIONS[rid]
        check(r["region_key"] == exp_key, f"Region {rid} key mismatch: {r['region_key']}")
        check(tuple(r["rgb"]) == exp_rgb, f"Region {rid} rgb mismatch: {r['rgb']}")

    pois = manifest["pois_22"]
    check(len(pois) == 22, f"pois_22 length {len(pois)} != 22")
    check({p["poi_index"] for p in pois} == set(range(1, 23)), "poi_index must cover 1..22")
    check(sum(1 for p in pois if p["golden_chest"]) == 4, "Expected 4 golden chests")
    check({p["mystery_shop"] for p in pois if p["mystery_shop"] > 0} == {1, 2, 3}, "Expected mystery shops 1,2,3")
    check(sum(1 for p in pois if p["is_circular_temple"]) == 1, "Expected 1 circular temple POI")

    for p in pois:
        x, z = p["x"], p["z"]
        check(-360.0 <= x <= 360.0 and -360.0 <= z <= 360.0, f"POI {p['name']} out of bounds: ({x},{z})")
        px, py = world_to_px_idx(x, z)
        check(walk[py, px] == 255, f"POI {p['name']} at ({x},{z}) px=({px},{py}) landed on blocked/cliff pixel!")
        check(int(reg_id_map[py, px]) == p["region_id"], f"POI {p['name']} region mismatch at ({px},{py})")
        p_style = p.get("area_style")
        check(p_style in VALID_AREA_STYLES, f"R1: POI {p['name']} invalid area_style '{p_style}'")
        if p["name"] == "TÀNG KIM TRẤN":
            check(p_style == "ruin_rim", f"R1: TÀNG KIM TRẤN must be ruin_rim, got '{p_style}'")

    poi_style_by_name = {p["name"]: p["area_style"] for p in pois}

    check(manifest["building_count"] == len(buildings), "building_count mismatch")
    check(len(buildings) >= 80, f"Expected >= 80 buildings, got {len(buildings)}")

    req_b_keys = {
        "id", "name", "shape_category", "prefab_slot", "region_id", "region_key",
        "nearest_poi", "x", "z", "width_m", "depth_m", "height_m", "rot_y",
        "area_px", "area_m2", "has_separable_roof",
    }
    seen_cats = set()
    buildings_by_id: dict[int, dict] = {}
    style_b_counts = {"ruin_rim": 0, "urban_compound": 0}
    urban_non_fortress_total = 0
    urban_non_fortress_walled = 0
    tang_kim_count = 0

    for b in buildings:
        check(req_b_keys.issubset(b.keys()), f"Building {b.get('id')} missing keys")
        bid_int = int(b["id"])
        buildings_by_id[bid_int] = b
        cat = b["shape_category"]
        check(cat in VALID_SHAPE_CATEGORIES, f"Invalid shape_category {cat}")
        seen_cats.add(cat)
        check(-360.0 <= b["x"] <= 360.0 and -360.0 <= b["z"] <= 360.0, f"Building {b['id']} out of bounds")
        check(b["width_m"] > 0 and b["depth_m"] > 0 and b["height_m"] > 0, f"Building {b['id']} non-positive dims")
        check(-math.pi - 1e-6 <= b["rot_y"] <= math.pi + 1e-6, f"Building {b['id']} rot_y out of [-pi, pi]")
        check(b["has_separable_roof"] is True, f"Building {b['id']} has_separable_roof != True")

        b_style = b.get("area_style")
        check(b_style in VALID_AREA_STYLES, f"R1: Building {b['id']} invalid area_style '{b_style}'")
        expected_p_style = poi_style_by_name.get(b["nearest_poi"])
        if expected_p_style is not None:
            check(b_style == expected_p_style, f"R1: Building {b['id']} style '{b_style}' != POI '{b['nearest_poi']}' style '{expected_p_style}'")
        style_b_counts[b_style] += 1
        if b["nearest_poi"] == "TÀNG KIM TRẤN":
            tang_kim_count += 1
            check(b_style == "ruin_rim", f"R1: Building {b['id']} in TÀNG KIM TRẤN must be ruin_rim")
        check(b.get("neg_z_occluded") is True, f"R1: Building {b['id']} neg_z_occluded != True")
        cw_flag = b.get("courtyard_walled")
        check(isinstance(cw_flag, bool), f"R1: Building {b['id']} courtyard_walled must be bool")
        if b_style == "ruin_rim":
            check(cw_flag is False, f"R1: ruin_rim building {b['id']} must have courtyard_walled == False")
        elif cat != "citadel_fortress":
            urban_non_fortress_total += 1
            if cw_flag:
                urban_non_fortress_walled += 1

        exp_wall_h, exp_roof_h = R3_HEIGHTS[cat]
        check(
            abs(float(b["height_m"]) - exp_wall_h) < 1e-4,
            f"R3: Building {b['id']} ({cat}) height_m={b['height_m']} != {exp_wall_h}",
        )
        check(
            "wall_height_m" in b and abs(float(b["wall_height_m"]) - exp_wall_h) < 1e-4,
            f"R3: Building {b['id']} ({cat}) wall_height_m={b.get('wall_height_m')} != {exp_wall_h}",
        )
        check(
            "roof_height_m" in b and abs(float(b["roof_height_m"]) - exp_roof_h) < 1e-4,
            f"R3: Building {b['id']} ({cat}) roof_height_m={b.get('roof_height_m')} != {exp_roof_h}",
        )

    check(tang_kim_count == 15, f"R1: Expected 15 buildings in TÀNG KIM TRẤN, got {tang_kim_count}")
    check(style_b_counts["ruin_rim"] > 0 and style_b_counts["urban_compound"] > 0, "R1: Both ruin_rim and urban_compound must be non-empty")
    check(urban_non_fortress_total > 0, "R1: Expected urban_compound non-fortress buildings")
    cw_ratio = float(urban_non_fortress_walled) / float(urban_non_fortress_total)
    check(
        0.25 <= cw_ratio <= 0.55,
        f"R1: urban_compound courtyard_walled ratio {cw_ratio:.2%} ({urban_non_fortress_walled}/{urban_non_fortress_total}) outside [25%, 55%]",
    )

    check(seen_cats == VALID_SHAPE_CATEGORIES, f"Missing shape categories: {VALID_SHAPE_CATEGORIES - seen_cats}")
    temple_count = sum(1 for b in buildings if b["shape_category"] == "circular_temple")
    check(temple_count == 1, f"Expected 1 circular_temple building, got {temple_count}")

    # 5. AC-4 & R1-R2: Obstacle colliders invariants (perimeter + divider_wall + courtyard_wall + neg_z_occluder)
    check(obs_data["grid_resolution"] == 360, "grid_resolution != 360")
    check(abs(obs_data["cell_size_meters"] - 2.0) < 1e-6, "cell_size_meters != 2.0")
    colliders = obs_data["colliders"]
    check(obs_data["collider_count"] == len(colliders) and len(colliders) > 0, "Empty or mismatched colliders")

    kinds: dict[str, int] = {}
    courtyard_walls: list[dict] = []
    neg_z_occluders: list[dict] = []
    divider_walls_list: list[dict] = []

    for c in colliders:
        k = c["kind"]
        kinds[k] = kinds.get(k, 0) + 1
        check(k in {"perimeter", "divider_wall", "courtyard_wall", "neg_z_occluder"}, f"AC-4: Unexpected collider kind '{k}'")
        check(-360.0 <= c["x"] <= 360.0 and -360.0 <= c["z"] <= 360.0, f"Collider {c['id']} out of bounds")
        check(c["w"] > 0 and c["d"] > 0 and c["h"] > 0, f"Collider {c['id']} non-positive dimensions")
        check("rot_y" in c and -math.pi - 1e-4 <= float(c["rot_y"]) <= math.pi + 1e-4, f"Collider {c['id']} invalid rot_y")
        cx_w, cz_w = float(c["x"]), float(c["z"])
        hw_w, hd_w = float(c["w"]) * 0.5, float(c["d"]) * 0.5
        rot_w = float(c["rot_y"])
        px, py = world_to_px_idx(cx_w, cz_w)

        if k == "perimeter":
            check(10.0 <= float(c["h"]) <= 14.05, f"AC-1: Perimeter collider {c['id']} h={c['h']} outside [10.0, 14.05]")
        elif k == "divider_wall":
            divider_walls_list.append(c)
            check(2.5 <= float(c["h"]) <= 3.5, f"AC-4: Divider wall collider {c['id']} h={c['h']} outside [2.5, 3.5]")
            check(float(c["d"]) <= 2.2 + 1e-4, f"R2: Divider wall {c['id']} thickness d={c['d']} > 2.2m")
            c_style = c.get("area_style")
            if c_style is None:
                np_obj = min(pois, key=lambda q: (float(q["x"]) - cx_w) ** 2 + (float(q["z"]) - cz_w) ** 2)
                c_style = np_obj["area_style"]
            check(c_style == "urban_compound", f"R1/R2: divider_wall {c['id']} must not appear in ruin_rim (style={c_style})")
            check(int(hm[py, px]) == 0, f"AC-4: Divider wall {c['id']} at ({cx_w},{cz_w}) has heightmap={hm[py, px]} != 0")
            check(
                not obb_overlaps_any_building(cx_w, cz_w, hw_w, hd_w, rot_w, buildings, 0.0),
                f"AC-4: Divider wall {c['id']} OBB overlaps unexpanded building OBB",
            )
            check(
                not obb_overlaps_any_poi(cx_w, cz_w, hw_w, hd_w, rot_w, pois, 2.0),
                f"AC-4: Divider wall {c['id']} violates >= 2.0m POI clearance",
            )
            check(
                not obb_overlaps_road_mask(cx_w, cz_w, hw_w, hd_w, rot_w, road_bool),
                f"AC-4: Divider wall {c['id']} overlaps road_mask.png",
            )
        elif k == "courtyard_wall":
            courtyard_walls.append(c)
            check(0.8 <= float(c["h"]) <= 2.0, f"R1: Courtyard wall {c['id']} h={c['h']} outside [0.8, 2.0]")
            check(int(hm[py, px]) == 0, f"R1: Courtyard wall {c['id']} heightmap={hm[py, px]} != 0")
            bid_ref = c.get("building_id")
            check(bid_ref is not None and int(bid_ref) in buildings_by_id, f"R1: Courtyard wall {c['id']} missing valid building_id")
            b_ref = buildings_by_id[int(bid_ref)]
            check(b_ref["area_style"] == "urban_compound", f"R1: Courtyard wall {c['id']} belongs to non-urban building {bid_ref}")
            check(b_ref.get("courtyard_walled") is True, f"R1: Courtyard wall {c['id']} building {bid_ref} has courtyard_walled != True")
            _, edge_nz = outward_edge_normal_world(cx_w, cz_w, b_ref)
            check(edge_nz >= -0.26, f"R1: Courtyard wall {c['id']} placed on -Z blind side (nz={edge_nz:.3f})")
            check(
                not obb_overlaps_any_building(cx_w, cz_w, hw_w, hd_w, rot_w, buildings, 0.0),
                f"R1: Courtyard wall {c['id']} overlaps building OBB",
            )
            check(
                not obb_overlaps_any_poi(cx_w, cz_w, hw_w, hd_w, rot_w, pois, 2.0),
                f"R1: Courtyard wall {c['id']} violates >= 2.0m POI clearance",
            )
            check(
                not obb_overlaps_road_mask(cx_w, cz_w, hw_w, hd_w, rot_w, road_bool),
                f"R1: Courtyard wall {c['id']} overlaps road_mask.png",
            )
        elif k == "neg_z_occluder":
            neg_z_occluders.append(c)
            check(c.get("style") in {"natural", "tight_barrier"}, f"R1: neg_z_occluder {c['id']} invalid style '{c.get('style')}'")
            check(int(hm[py, px]) == 0, f"R1: neg_z_occluder {c['id']} heightmap={hm[py, px]} != 0")
            check(
                not obb_overlaps_any_building(cx_w, cz_w, hw_w, hd_w, rot_w, buildings, 0.0),
                f"R1: neg_z_occluder {c['id']} overlaps building OBB",
            )
            check(
                not obb_overlaps_road_mask(cx_w, cz_w, hw_w, hd_w, rot_w, road_bool),
                f"R1: neg_z_occluder {c['id']} overlaps road_mask.png",
            )

    check(kinds.get("perimeter", 0) > 0, "AC-1: No 'perimeter' colliders found")
    div_cnt = kinds.get("divider_wall", 0)
    check(25 <= div_cnt <= 48, f"R2: divider_wall count {div_cnt} outside [25, 48]")
    check(len(courtyard_walls) > 0, "R1: No 'courtyard_wall' colliders found")
    check(len(neg_z_occluders) > 0, "R1: No 'neg_z_occluder' colliders found")
    perim_colliders_list = [c for c in colliders if c["kind"] == "perimeter"]

    # Zero SAT overlap between courtyard_wall and neg_z_occluder
    for cw in courtyard_walls:
        for nz in neg_z_occluders:
            check(
                not obb_overlaps_obb(
                    float(cw["x"]), float(cw["z"]), float(cw["w"]) * 0.5, float(cw["d"]) * 0.5, float(cw["rot_y"]),
                    float(nz["x"]), float(nz["z"]), float(nz["w"]) * 0.5, float(nz["d"]) * 0.5, float(nz["rot_y"]),
                ),
                f"R1: Courtyard wall {cw['id']} SAT-overlaps neg_z_occluder {nz['id']}",
            )

    # 6. AC-5 & AC-3 & R1-R4: scatter_zones.json invariants (large_clusters + isolated_dots + neg_z_clusters + stealth_bushes)
    check(scatter_data.get("world_size_meters") == 720.0, "scatter_zones world_size_meters != 720.0")
    check(scatter_data.get("half_world_meters") == 360.0, "scatter_zones half_world_meters != 360.0")
    large_clusters = scatter_data.get("large_clusters", [])
    isolated_dots = scatter_data.get("isolated_dots", [])
    neg_z_clusters = scatter_data.get("neg_z_clusters", [])
    stealth_bushes = scatter_data.get("stealth_bushes", [])
    check(scatter_data.get("large_cluster_count") == len(large_clusters), "large_cluster_count mismatch")
    check(scatter_data.get("isolated_dot_count") == len(isolated_dots), "isolated_dot_count mismatch")
    check(len(large_clusters) >= 1, "AC-5: Expected >= 1 large_clusters in scatter_zones.json")
    check(len(isolated_dots) >= 20, f"R2: Expected >= 20 isolated_dots in scatter_zones.json, got {len(isolated_dots)}")
    check(isinstance(neg_z_clusters, list) and len(neg_z_clusters) > 0, "R1: Expected non-empty neg_z_clusters")
    check(isinstance(stealth_bushes, list) and len(stealth_bushes) > 0, "R1/R4: Expected non-empty stealth_bushes")

    total_cluster_cols = 0
    total_cluster_rocks = 0
    total_cluster_trees = 0
    all_cluster_pcols: list[dict] = []
    all_rock_tree_pts: list[tuple[float, float]] = []

    for cl in large_clusters:
        check(cl.get("source_kind") == "speckled_cluster", f"AC-3/AC-5: Cluster {cl.get('id')} source_kind != speckled_cluster")
        check(0 <= int(cl.get("region_id", -1)) <= 5, f"Cluster {cl.get('id')} invalid region_id")
        cx, cz = float(cl["center_x"]), float(cl["center_z"])
        check(-360.0 <= cx <= 360.0 and -360.0 <= cz <= 360.0, f"Cluster {cl.get('id')} center out of bounds")
        pcols = cl.get("perimeter_colliders", [])
        rocks = cl.get("rocks", [])
        trees = cl.get("trees", [])
        check(isinstance(pcols, list) and isinstance(rocks, list) and isinstance(trees, list), "Cluster lists invalid")
        total_cluster_cols += len(pcols)
        total_cluster_rocks += len(rocks)
        total_cluster_trees += len(trees)
        all_cluster_pcols.extend(pcols)
        for pc in pcols:
            px_c, pz_c = float(pc["x"]), float(pc["z"])
            hw_pc, hd_pc = float(pc["w"]) * 0.5, float(pc["d"]) * 0.5
            rot_pc = float(pc.get("rot_y", 0.0))
            check(-360.0 <= px_c <= 360.0 and -360.0 <= pz_c <= 360.0, "Cluster collider out of bounds")
            check(float(pc["w"]) > 0 and float(pc["d"]) > 0 and float(pc["h"]) > 0, "Cluster collider non-positive dims")
            ix, iy = world_to_px_idx(px_c, pz_c)
            check(not plateau_core[iy, ix], f"AC-3: LargeClusterCollider at ({px_c},{pz_c}) covers plateau core")
            check(int(hm[iy, ix]) == 0, f"AC-2: LargeClusterCollider at ({px_c},{pz_c}) heightmap={hm[iy, ix]} != 0")
            check(
                not obb_overlaps_any_building(px_c, pz_c, hw_pc, hd_pc, rot_pc, buildings, 0.0),
                f"LargeClusterCollider at ({px_c},{pz_c}) overlaps unexpanded building OBB",
            )
            check(
                not obb_overlaps_any_poi(px_c, pz_c, hw_pc, hd_pc, rot_pc, pois, 2.0),
                f"LargeClusterCollider at ({px_c},{pz_c}) violates >= 2.0m POI clearance",
            )
            check(
                not obb_overlaps_road_mask(px_c, pz_c, hw_pc, hd_pc, rot_pc, road_bool),
                f"LargeClusterCollider at ({px_c},{pz_c}) overlaps road_mask.png",
            )
        for rk in rocks:
            check(float(rk["scale_x"]) > 0 and float(rk["scale_y"]) > 0 and float(rk["scale_z"]) > 0, "Rock non-positive scale")
            all_rock_tree_pts.append((float(rk["x"]), float(rk["z"])))
            check(
                not obb_overlaps_any_building(
                    float(rk["x"]), float(rk["z"]),
                    0.5 * float(rk["scale_x"]), 0.5 * float(rk["scale_z"]),
                    float(rk.get("rot_y", 0.0)), buildings, 0.0,
                ),
                f"Cluster {cl.get('id')} rock at ({rk['x']},{rk['z']}) overlaps unexpanded building OBB",
            )
        for tr in trees:
            check(float(tr["trunk_radius"]) > 0 and float(tr["trunk_height"]) > 0 and float(tr["canopy_radius"]) > 0, "Tree non-positive dims")
            all_rock_tree_pts.append((float(tr["x"]), float(tr["z"])))
            check(
                not circle_overlaps_any_building(
                    float(tr["x"]), float(tr["z"]), float(tr["trunk_radius"]), buildings, 0.0,
                ),
                f"Cluster {cl.get('id')} tree trunk at ({tr['x']},{tr['z']}) overlaps unexpanded building OBB",
            )

    for ncl in neg_z_clusters:
        for rk in ncl.get("rocks", []):
            check(float(rk["scale_x"]) > 0 and float(rk["scale_y"]) > 0 and float(rk["scale_z"]) > 0, "neg_z rock non-positive scale")
            all_rock_tree_pts.append((float(rk["x"]), float(rk["z"])))
            check(
                not obb_overlaps_any_building(
                    float(rk["x"]), float(rk["z"]),
                    0.5 * float(rk["scale_x"]), 0.5 * float(rk["scale_z"]),
                    float(rk.get("rot_y", 0.0)), buildings, 0.0,
                ),
                f"neg_z_cluster rock at ({rk['x']},{rk['z']}) overlaps building OBB",
            )
            check(
                not obb_overlaps_road_mask(
                    float(rk["x"]), float(rk["z"]),
                    0.5 * float(rk["scale_x"]), 0.5 * float(rk["scale_z"]),
                    float(rk.get("rot_y", 0.0)), road_bool,
                ),
                f"neg_z_cluster rock at ({rk['x']},{rk['z']}) overlaps road_mask",
            )
        for tr in ncl.get("trees", []):
            check(float(tr["trunk_radius"]) > 0 and float(tr["trunk_height"]) > 0 and float(tr["canopy_radius"]) > 0, "neg_z tree non-positive dims")
            all_rock_tree_pts.append((float(tr["x"]), float(tr["z"])))
            check(
                not circle_overlaps_any_building(float(tr["x"]), float(tr["z"]), float(tr["trunk_radius"]), buildings, 0.0),
                f"neg_z_cluster tree at ({tr['x']},{tr['z']}) overlaps building OBB",
            )
            check(
                not circle_overlaps_road_mask(float(tr["x"]), float(tr["z"]), float(tr["trunk_radius"]), road_bool),
                f"neg_z_cluster tree at ({tr['x']},{tr['z']}) overlaps road_mask",
            )

    check(total_cluster_cols > 0, "AC-5: Total large_clusters perimeter_colliders == 0")
    check(total_cluster_rocks > 0, "AC-5: Total large_clusters rocks == 0")
    check(total_cluster_trees > 0, "AC-5: Total large_clusters trees == 0")

    dot_kinds = set()
    for dot in isolated_dots:
        dk = dot.get("kind")
        check(dk in {"tree", "rock"}, f"AC-5: Isolated dot {dot.get('id')} invalid kind '{dk}'")
        dot_kinds.add(dk)
        dx, dz = float(dot["x"]), float(dot["z"])
        drot = float(dot.get("rot_y", 0.0))
        all_rock_tree_pts.append((dx, dz))
        check(-360.0 <= dx <= 360.0 and -360.0 <= dz <= 360.0, "Isolated dot out of bounds")
        ix, iy = world_to_px_idx(dx, dz)
        check(int(hm[iy, ix]) == 0, f"AC-2: Isolated dot {dot.get('id')} heightmap={hm[iy, ix]} != 0")
        col = dot.get("collider", {})
        if dk == "tree":
            check(col.get("shape") == "cylinder", f"Tree dot {dot.get('id')} collider.shape != cylinder")
            tr_rad = float(col.get("radius", 0.0))
            check(0.35 <= tr_rad <= 0.55, f"Tree dot {dot.get('id')} radius outside [0.35, 0.55]")
            check(float(col.get("h", 0.0)) > 0, f"Tree dot {dot.get('id')} collider h <= 0")
            tr = dot.get("tree", {})
            check(float(tr.get("trunk_radius", 0.0)) > 0 and float(tr.get("trunk_height", 0.0)) > 0 and float(tr.get("canopy_radius", 0.0)) > 0, "Tree dot missing tree dims")
            check(
                not circle_overlaps_any_building(dx, dz, tr_rad, buildings, 0.0),
                f"Isolated tree dot {dot.get('id')} collider overlaps unexpanded building OBB",
            )
            check(
                not circle_overlaps_any_poi(dx, dz, tr_rad, pois, 2.0),
                f"Isolated tree dot {dot.get('id')} violates >= 2.0m POI clearance",
            )
            check(
                not circle_overlaps_road_mask(dx, dz, tr_rad, road_bool),
                f"Isolated tree dot {dot.get('id')} overlaps road_mask.png",
            )
        else:
            check(col.get("shape") == "box", f"Rock dot {dot.get('id')} collider.shape != box")
            rw = float(col.get("w", 0.0))
            rd = float(col.get("d", 0.0))
            check(0.8 <= rw <= 3.2 and 0.8 <= rd <= 3.2, f"Rock dot {dot.get('id')} w/d outside [0.8, 3.2]")
            check(float(col.get("h", 0.0)) > 0, f"Rock dot {dot.get('id')} collider h <= 0")
            rk = dot.get("rock", {})
            check(float(rk.get("scale_x", 0.0)) > 0 and float(rk.get("scale_y", 0.0)) > 0 and float(rk.get("scale_z", 0.0)) > 0, "Rock dot missing rock dims")
            check(
                not obb_overlaps_any_building(dx, dz, rw * 0.5, rd * 0.5, drot, buildings, 0.0),
                f"Isolated rock dot {dot.get('id')} collider overlaps unexpanded building OBB",
            )
            check(
                not obb_overlaps_any_poi(dx, dz, rw * 0.5, rd * 0.5, drot, pois, 2.0),
                f"Isolated rock dot {dot.get('id')} violates >= 2.0m POI clearance",
            )
            check(
                not obb_overlaps_road_mask(dx, dz, rw * 0.5, rd * 0.5, drot, road_bool),
                f"Isolated rock dot {dot.get('id')} overlaps road_mask.png",
            )
    check(len(dot_kinds) >= 1, "AC-5: No valid isolated dot kinds")

    # 7. R1/R4: Stealth bushes density & clearances
    bush_style_counts = {"ruin_rim": 0, "urban_compound": 0}
    for sb in stealth_bushes:
        sx, sz = float(sb["x"]), float(sb["z"])
        srad = float(sb["radius_m"])
        s_style = sb.get("area_style")
        check(-360.0 <= sx <= 360.0 and -360.0 <= sz <= 360.0, f"Stealth bush {sb.get('id')} out of bounds")
        check(srad > 0.0, f"Stealth bush {sb.get('id')} non-positive radius_m")
        check(s_style in VALID_AREA_STYLES, f"Stealth bush {sb.get('id')} invalid area_style '{s_style}'")
        bush_style_counts[s_style] += 1
        ix, iy = world_to_px_idx(sx, sz)
        check(int(hm[iy, ix]) == 0, f"Stealth bush {sb.get('id')} heightmap={hm[iy, ix]} != 0")
        check(
            not circle_overlaps_any_building(sx, sz, 0.4, buildings, 0.0),
            f"Stealth bush {sb.get('id')} overlaps building OBB",
        )
        check(
            not circle_overlaps_road_mask(sx, sz, srad, road_bool),
            f"Stealth bush {sb.get('id')} overlaps road_mask.png",
        )

    ruin_bush_dens = float(bush_style_counts["ruin_rim"]) / float(style_b_counts["ruin_rim"])
    urban_bush_dens = float(bush_style_counts["urban_compound"]) / float(style_b_counts["urban_compound"])
    check(
        bush_style_counts["ruin_rim"] > 0 and bush_style_counts["urban_compound"] > 0,
        f"R1: Both ruin_rim ({bush_style_counts['ruin_rim']}) and urban_compound ({bush_style_counts['urban_compound']}) must have stealth bushes",
    )
    check(
        ruin_bush_dens >= 2.2 * urban_bush_dens,
        f"R1: ruin_rim bush density/bldg {ruin_bush_dens:.3f} < 2.2x urban_compound {urban_bush_dens:.3f}",
    )

    # 8. R1-R2: Build obstacle/building anchor masks -> verify -Z blind occlusion, >= 80% border concentration, <= 44m one-screen anchors
    obb_0_mask = build_footprint_mask(buildings, 0.0)
    wall_mask_all = rasterize_boxes_mask(divider_walls_list + courtyard_walls + neg_z_occluders)
    cluster_col_mask = rasterize_boxes_mask(all_cluster_pcols)
    occ_mask = (hm > 0) | obb_0_mask | wall_mask_all | cluster_col_mask
    occ_with_perim = occ_mask | (~walk_bool) | rasterize_boxes_mask(perim_colliders_list)
    road_guard = morphology.dilation(road_bool, morphology.disk(1))

    unoccluded_bldgs: list[int] = []
    for b in buildings:
        bx, bz = float(b["x"]), float(b["z"])
        hw, hd = float(b["width_m"]) * 0.5, float(b["depth_m"]) * 0.5
        is_round = is_round_building(b)
        rad = min(hw, hd)
        rot_y = float(b["rot_y"])
        c_r, s_r = math.cos(rot_y), math.sin(rot_y)
        x_extent = rad if is_round else (hw * abs(c_r) + hd * abs(s_r))
        blind_depth = min(4.2, max(2.6, 0.70 * float(b.get("wall_height_m", b["height_m"]))))
        xs_sample = np.linspace(bx - x_extent + 0.35, bx + x_extent - 0.35, max(3, int(round((2.0 * x_extent) / 0.85))))
        non_road_slices = 0
        occluded_slices = 0
        for x_s in xs_sample:
            if is_round:
                zn = bz - math.sqrt(max(0.0, rad * rad - (float(x_s) - bx) ** 2))
            else:
                zn = obb_north_z_at_x(float(x_s), b)
            if zn is None:
                continue
            zs_strip = np.linspace(zn - blind_depth, zn - 0.25, 8)
            slice_road = False
            slice_occ = False
            for z_s in zs_strip:
                px_s, py_s = world_to_px_idx(float(x_s), float(z_s))
                if road_guard[py_s, px_s]:
                    slice_road = True
                if occ_with_perim[py_s, px_s]:
                    slice_occ = True
            if not slice_road:
                non_road_slices += 1
                if slice_occ:
                    occluded_slices += 1
        if non_road_slices > 0 and (float(occluded_slices) / float(non_road_slices)) < 0.75:
            unoccluded_bldgs.append(int(b["id"]))
    check(
        len(unoccluded_bldgs) == 0,
        f"R1: {len(unoccluded_bldgs)} buildings lack -Z blind-side occlusion (sample ids={unoccluded_bldgs[:5]})",
    )

    # Border concentration (>= 80% of rocks/trees within 5.5m of unwalkable obstacles / building OBBs)
    dist_to_anchor_m = ndimage.distance_transform_edt(~occ_mask) * METERS_PER_PIXEL
    in_border_count = 0
    for rx, rz in all_rock_tree_pts:
        ix, iy = world_to_px_idx(rx, rz)
        if dist_to_anchor_m[iy, ix] <= 5.5:
            in_border_count += 1
    border_ratio = float(in_border_count) / float(max(1, len(all_rock_tree_pts)))
    check(
        len(all_rock_tree_pts) > 0 and border_ratio >= 0.80,
        f"R2: Border concentration {border_ratio:.2%} ({in_border_count}/{len(all_rock_tree_pts)}) < 80%",
    )

    # One-screen visual anchors: 100% of walkable pixels within <= 44.0m of a building/wall/cluster anchor
    max_anchor_dist_m = float(dist_to_anchor_m[walk_bool].max())
    check(
        max_anchor_dist_m <= 44.0,
        f"R2: Max walkable distance to visual anchor is {max_anchor_dist_m:.2f}m > 44.0m",
    )

    # 9. R3: ground_layout_mask.png channel checks (R=grass border, G=contact AO, B=urban/ruin style)
    check(int(layout[..., 0].max()) >= 120, "R3: ground_layout_mask.png R (grass border) appears empty")
    check(int(layout[..., 1].max()) >= 180, "R3: ground_layout_mask.png G (contact AO) appears empty")
    urban_b_vals = [int(layout[world_to_px_idx(p["x"], p["z"])[1], world_to_px_idx(p["x"], p["z"])[0], 2]) for p in pois if p["area_style"] == "urban_compound"]
    ruin_b_vals = [int(layout[world_to_px_idx(p["x"], p["z"])[1], world_to_px_idx(p["x"], p["z"])[0], 2]) for p in pois if p["area_style"] == "ruin_rim"]
    check(
        min(urban_b_vals) >= 150 and max(ruin_b_vals) <= 105,
        f"R3: ground_layout_mask.png B style separation invalid (urban min={min(urban_b_vals)}, ruin max={max(ruin_b_vals)})",
    )

    print("[PASS] All R1-R4 semantic map validations (AC-1..AC-5 + R3 heights + two-style/-Z/bushes/anchors) passed!")
    print(f"       - Walkable coverage: {walk_bool.mean() * 100:.2f}% | Road coverage: {road_pct:.2f}% | Max anchor dist: {max_anchor_dist_m:.2f}m")
    print(f"       - Plateau core: [{core_min}, {core_max}] u8 (std={core_std:.3f}) | Border rocks/trees: {border_ratio:.1%}")
    print(f"       - POIs: {len(pois)}/22 | Buildings: {len(buildings)} (ruin_rim={style_b_counts['ruin_rim']}, urban={style_b_counts['urban_compound']}, walled={urban_non_fortress_walled}/{urban_non_fortress_total})")
    print(f"       - Colliders: {kinds} | Scatter: {len(large_clusters)} clusters ({total_cluster_cols} cols), {len(neg_z_clusters)} neg_z, {len(isolated_dots)} dots, {len(stealth_bushes)} bushes (ruin={bush_style_counts['ruin_rim']}, urban={bush_style_counts['urban_compound']})")


if __name__ == "__main__":
    main()
