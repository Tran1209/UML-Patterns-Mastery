"""
Independent Black-Box Acceptance Tests (R1, R2, R3/AC-1..AC-5) for the 720 x 720 m 2D-to-3D Map Pipeline.

Authoritative Contracts:
- ORIGINAL_REQUEST.md
- SPEC.md

Usage:
    python.exe tools/tests/test_acceptance_720.py [--suite all|r1|r2] [--project-root PATH]
"""

from __future__ import annotations

import argparse
from collections import deque
import json
import math
from pathlib import Path
import re
import sys
import unicodedata
from typing import Any

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage import measure, morphology


DEFAULT_SOURCE_MASK = Path(__file__).resolve().parents[2] / "assets" / "maps" / "map720" / "source" / "map_2d_source.jpg"

CANONICAL_REGIONS: dict[int, tuple[str, tuple[int, int, int]]] = {
    0: ("nw_exile_prison", (72, 110, 88)),
    1: ("ne_tribal_ruins", (64, 152, 168)),
    2: ("center_citadel", (148, 138, 120)),
    3: ("west_cathedral", (138, 66, 74)),
    4: ("sw_goldtown_mine", (178, 134, 72)),
    5: ("se_crypt_temple", (96, 82, 128)),
}

CANONICAL_POIS_22: list[str] = [
    "NƠI LƯU ĐÀY",
    "NHÀ GIAM",
    "VƯỜN HOA",
    "BỘ LẠC MAN TỘC",
    "DI TÍCH THẤT LẠC",
    "DI TÍCH TIÊN TỔ",
    "VỰC SÂU HOANG VU",
    "QUẢNG TRƯỜNG TRUNG TÂM",
    "KHU XƯỞNG",
    "KHU NHÀ Ở",
    "KHU CHỢ",
    "GIÁO ĐƯỜNG HUYẾT SẮC",
    "TÀNG KIM TRẤN",
    "MỎ KHO BÁU",
    "ĐƯỜNG RAY",
    "ĐƯỜNG MÒN U ÁM",
    "ĐỊA LAO",
    "TRẠM GÁC",
    "MÊ CUNG HÀI CỐT",
    "PHẾ THÔN",
    "NGHĨA ĐỊA",
    "THẦN ĐIỆN HẮC ÁM",
]

R3_HEIGHTS: dict[str, tuple[float, float]] = {
    "square_building": (3.8, 2.2),
    "round_hut_cluster": (3.8, 2.2),
    "rectangular_hall": (4.0, 2.5),
    "l_shaped_building": (4.0, 2.5),
    "citadel_fortress": (6.0, 4.5),
    "circular_temple": (6.0, 4.5),
}

VALID_AREA_STYLES: set[str] = {"ruin_rim", "urban_compound"}

STRUCTURAL_CATEGORIES: set[str] = set(R3_HEIGHTS.keys())
SPEC_CATEGORIES: list[str] = sorted(STRUCTURAL_CATEGORIES | {"cliff_wall_barrier"})


def _nfc(s: str) -> str:
    return unicodedata.normalize("NFC", s)


class AcceptanceRunner:
    def __init__(self) -> None:
        self.passed: int = 0
        self.failed: int = 0

    def check(self, name: str, cond: bool, detail: str = "") -> bool:
        if cond:
            self.passed += 1
            suffix = f" ({detail})" if detail else ""
            print(f"[PASS] {name}{suffix}")
            return True
        self.failed += 1
        suffix = f" -> {detail}" if detail else ""
        print(f"[FAIL] {name}{suffix}")
        return False


def run_r1_checks(runner: AcceptanceRunner, root: Path) -> None:
    print("\n=== R1: Strategy & 3D Asset Specification Acceptance ===")
    doc_path = root / "docs" / "Map_2D_to_3D_Strategy_And_Asset_Spec.md"
    if not runner.check("R1.1 Spec document exists", doc_path.is_file(), str(doc_path)):
        return

    raw_text = doc_path.read_text(encoding="utf-8", errors="replace")
    text_nfc = _nfc(raw_text)
    text_lower = text_nfc.lower()
    line_count = len(text_nfc.splitlines())

    runner.check(
        "R1.2 Spec document is non-trivial",
        len(raw_text) >= 4000 and line_count >= 80,
        f"bytes={len(raw_text)}, lines={line_count}",
    )

    missing_regions = [
        key for _, (key, _) in CANONICAL_REGIONS.items() if key not in text_lower
    ]
    runner.check(
        "R1.3 All 6 region keys referenced",
        len(missing_regions) == 0,
        f"missing={missing_regions}" if missing_regions else "6/6 present",
    )

    missing_pois = [
        poi for poi in CANONICAL_POIS_22 if _nfc(poi).lower() not in text_lower
    ]
    runner.check(
        "R1.4 All 22 Vietnamese POI names referenced",
        len(missing_pois) == 0,
        f"missing={missing_pois}" if missing_pois else "22/22 present",
    )

    missing_cats = [c for c in SPEC_CATEGORIES if c not in text_lower]
    runner.check(
        "R1.5 All 7 structural categories referenced",
        len(missing_cats) == 0,
        f"missing={missing_cats}" if missing_cats else "7/7 present",
    )

    prop_patterns = {
        "destructible_crates": r"destructible|crate|thùng",
        "openable_chests": r"chest|hòm|rương",
        "mystery_shop": r"mystery\s*shop|lều\s*thần\s*bí",
        "altar": r"altar|tế\s*đàn|bàn\s*thờ",
        "monument": r"monument|tượng\s*đài|đài\s*tưởng\s*niệm",
        "trees": r"\btrees?\b|cây",
        "stealth_bushes": r"stealth|bush|bụi",
    }
    missing_props = [
        k for k, pat in prop_patterns.items() if not re.search(pat, text_lower)
    ]
    runner.check(
        "R1.6 Unmapped props & foliage covered",
        len(missing_props) == 0,
        f"missing={missing_props}" if missing_props else "7/7 groups present",
    )

    runner.check(
        "R1.7 Export format .glb (glTF 2.0)",
        ".glb" in text_lower and bool(re.search(r"gltf\s*2\.0", text_lower)),
    )
    runner.check(
        "R1.8 Metric scale (1 unit = 1m) & All Transforms",
        bool(re.search(r"1\s*unit\s*=\s*1\s*m", text_lower))
        and ("all transforms" in text_lower),
    )

    has_pivots = (
        bool(re.search(r"bottom[-\s]*left", text_lower))
        and bool(re.search(r"bottom[-\s]*center", text_lower))
        and bool(re.search(r"rear[-\s]*hinge|bản\s*lề\s*sau", text_lower))
    )
    runner.check(
        "R1.9 Exact pivot rules (bottom-left walls, bottom-center props/trees/rocks, rear-hinge chest lid)",
        has_pivots,
    )

    has_separation = (
        ("roof" in text_lower and "wall" in text_lower)
        and ("lid" in text_lower and "body" in text_lower)
    )
    runner.check(
        "R1.10 Mandatory Roof/Wall and Chest Lid/Body separation",
        has_separation,
    )

    has_grid_door = bool(re.search(r"4\.0\s*m|4\s*m\s*modular", text_lower)) and bool(
        re.search(r"3\.0\s*m|>=\s*3(?:\.0)?\s*m", text_lower)
    )
    runner.check(
        "R1.11 Modular 4.0m grid and >= 3.0m doorways",
        has_grid_door,
    )

    tier1 = bool(re.search(r"500\s*[–—\-~to]+\s*1[,.]?200", text_lower))
    tier2 = bool(re.search(r"1[,.]?500\s*[–—\-~to]+\s*3[,.]?500", text_lower))
    tier3 = bool(re.search(r"4[,.]?000\s*[–—\-~to]+\s*6[,.]?000", text_lower))
    runner.check(
        "R1.12 All 3 triangle budget tiers (500-1,200 / 1,500-3,500 / 4,000-6,000)",
        tier1 and tier2 and tier3,
        f"t1={tier1}, t2={tier2}, t3={tier3}",
    )

    has_ai_workflow = (
        "kaggle" in text_lower
        and bool(re.search(r"t4\s*[x×]\s*2|2\s*[x×]\s*t4|dual\s*t4", text_lower))
        and "trellis" in text_lower
        and "hi3dgen" in text_lower
        and "hunyuan3d" in text_lower
    )
    runner.check(
        "R1.13 Kaggle T4 x2 + TRELLIS / Hi3DGen / Hunyuan3D workflow",
        has_ai_workflow,
    )

    has_blender_orm = (
        "blender" in text_lower
        and "pbr" in text_lower
        and bool(re.search(r"\borm\b", text_lower))
        and ("occlusion" in text_lower and "roughness" in text_lower and "metallic" in text_lower)
    )
    runner.check(
        "R1.14 Blender PBR bake & ORM channel packing",
        has_blender_orm,
    )

    has_art_dir = (
        "vương đô tro tàn" in text_lower
        and "solmourne" in text_lower
        and bool(
            re.search(
                r"(even|diffuse).{0,80}(lit|lighting)|without\s+baked.{0,40}shadow|no\s+baked.{0,40}shadow",
                text_lower,
                re.S,
            )
        )
    )
    runner.check(
        "R1.15 Art direction (Vương Đô Tro Tàn - Solmourne) & even-lit no-baked-shadow rules",
        has_art_dir,
    )


def _extract_colliders_list(raw: Any) -> list[dict[str, Any]] | None:
    if isinstance(raw, list):
        return raw
    if isinstance(raw, dict):
        for key in ("colliders", "obstacle_colliders", "obstacles", "boxes", "items"):
            val = raw.get(key)
            if isinstance(val, list):
                return val
    return None


def _world_to_pixel(x: float, z: float, res: int = 1024, world_size: float = 720.0) -> tuple[int, int]:
    u = x / world_size + 0.5
    v = z / world_size + 0.5
    px = int(np.clip(round(u * res), 0, res - 1))
    py = int(np.clip(round(v * res), 0, res - 1))
    return px, py


def _build_obb_mask(buildings: list[dict[str, Any]], margin_m: float, res: int = 1024, world_size: float = 720.0) -> np.ndarray:
    xs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    zs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    gx, gz = np.meshgrid(xs, zs)
    mask = np.zeros((res, res), dtype=bool)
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


ROUND_SHAPE_CATEGORIES: set[str] = {"circular_temple", "round_hut_cluster"}


def _is_round_building(b: dict[str, Any]) -> bool:
    return b.get("shape_category") in ROUND_SHAPE_CATEGORIES


def _build_footprint_mask(buildings: list[dict[str, Any]], margin_m: float = 0.0, res: int = 1024, world_size: float = 720.0) -> np.ndarray:
    xs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    zs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    gx, gz = np.meshgrid(xs, zs)
    mask = np.zeros((res, res), dtype=bool)
    for b in buildings:
        bx, bz = float(b["x"]), float(b["z"])
        if _is_round_building(b):
            rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
            mask |= ((gx - bx) ** 2 + (gz - bz) ** 2) <= rad * rad
        else:
            hw = float(b["width_m"]) * 0.5 + margin_m
            hd = float(b["depth_m"]) * 0.5 + margin_m
            rot_y = float(b["rot_y"])
            c, s = math.cos(rot_y), math.sin(rot_y)
            dx, dz = gx - bx, gz - bz
            lx, lz = dx * c - dz * s, dx * s + dz * c
            mask |= (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return mask


def _point_in_any_obb(wx: float, wz: float, buildings: list[dict[str, Any]], margin_m: float = 0.0) -> bool:
    for b in buildings:
        bx, bz = float(b["x"]), float(b["z"])
        if _is_round_building(b):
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


def _obb_overlaps_building(
    ax: float, az: float, ahw: float, ahd: float, arot: float,
    b: dict[str, Any], margin_m: float = 0.0,
) -> bool:
    bx, bz = float(b["x"]), float(b["z"])
    if _is_round_building(b):
        rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
        return _circle_overlaps_obb(bx, bz, rad, ax, az, ahw, ahd, arot)
    return _obb_overlaps_obb(
        ax, az, ahw, ahd, arot,
        bx, bz,
        0.5 * float(b["width_m"]) + margin_m,
        0.5 * float(b["depth_m"]) + margin_m,
        float(b["rot_y"]),
    )


def _circle_overlaps_building(
    cx: float, cz: float, r: float,
    b: dict[str, Any], margin_m: float = 0.0,
) -> bool:
    bx, bz = float(b["x"]), float(b["z"])
    if _is_round_building(b):
        rad = 0.5 * min(float(b["width_m"]), float(b["depth_m"])) + margin_m
        return math.hypot(cx - bx, cz - bz) < (r + rad - 1e-5)
    return _circle_overlaps_obb(
        cx, cz, r,
        bx, bz,
        0.5 * float(b["width_m"]) + margin_m,
        0.5 * float(b["depth_m"]) + margin_m,
        float(b["rot_y"]),
    )


def _obb_overlaps_obb(
    ax: float, az: float, ahw: float, ahd: float, arot: float,
    bx: float, bz: float, bhw: float, bhd: float, brot: float,
) -> bool:
    ca, sa = math.cos(arot), math.sin(arot)
    cb, sb = math.cos(brot), math.sin(brot)
    ua, va = (ca, -sa), (sa, ca)
    ub, vb = (cb, -sb), (sb, cb)
    dx, dz = bx - ax, bz - az
    for lx, lz in (ua, va, ub, vb):
        dist = abs(dx * lx + dz * lz)
        ra = ahw * abs(ua[0] * lx + ua[1] * lz) + ahd * abs(va[0] * lx + va[1] * lz)
        rb = bhw * abs(ub[0] * lx + ub[1] * lz) + bhd * abs(vb[0] * lx + vb[1] * lz)
        if dist >= ra + rb - 1e-5:
            return False
    return True


def _circle_overlaps_obb(
    cx: float, cz: float, r: float,
    bx: float, bz: float, bhw: float, bhd: float, brot: float,
) -> bool:
    if r <= 0.0:
        return False
    dx, dz = cx - bx, cz - bz
    c, s = math.cos(brot), math.sin(brot)
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    qx = min(max(lx, -bhw), bhw)
    qz = min(max(lz, -bhd), bhd)
    return ((lx - qx) ** 2 + (lz - qz) ** 2) < (r - 1e-5) ** 2


def _obb_overlaps_road_mask(
    cx: float, cz: float, hw: float, hd: float, rot_y: float, road_bool: np.ndarray,
    res: int = 1024, world_size: float = 720.0,
) -> bool:
    px_c, py_c = _world_to_pixel(cx, cz, res, world_size)
    if road_bool[py_c, px_c]:
        return True
    c, s = math.cos(rot_y), math.sin(rot_y)
    ex = hw * abs(c) + hd * abs(s)
    ez = hw * abs(s) + hd * abs(c)
    px0 = max(0, int(math.floor(((cx - ex) / world_size + 0.5) * res)))
    px1 = min(res - 1, int(math.ceil(((cx + ex) / world_size + 0.5) * res)))
    py0 = max(0, int(math.floor(((cz - ez) / world_size + 0.5) * res)))
    py1 = min(res - 1, int(math.ceil(((cz + ez) / world_size + 0.5) * res)))
    sub = road_bool[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub):
        return False
    xs = (np.arange(px0, px1 + 1, dtype=np.float64) / float(res) - 0.5) * world_size
    zs = (np.arange(py0, py1 + 1, dtype=np.float64) / float(res) - 0.5) * world_size
    gx, gz = np.meshgrid(xs, zs)
    dx, dz = gx - cx, gz - cz
    lx = dx * c - dz * s
    lz = dx * s + dz * c
    return bool(np.any(sub & (np.abs(lx) <= hw) & (np.abs(lz) <= hd)))


def _circle_overlaps_road_mask(
    cx: float, cz: float, r: float, road_bool: np.ndarray,
    res: int = 1024, world_size: float = 720.0,
) -> bool:
    px_c, py_c = _world_to_pixel(cx, cz, res, world_size)
    if road_bool[py_c, px_c]:
        return True
    px0 = max(0, int(math.floor(((cx - r) / world_size + 0.5) * res)))
    px1 = min(res - 1, int(math.ceil(((cx + r) / world_size + 0.5) * res)))
    py0 = max(0, int(math.floor(((cz - r) / world_size + 0.5) * res)))
    py1 = min(res - 1, int(math.ceil(((cz + r) / world_size + 0.5) * res)))
    sub = road_bool[py0:py1 + 1, px0:px1 + 1]
    if not np.any(sub):
        return False
    xs = (np.arange(px0, px1 + 1, dtype=np.float64) / float(res) - 0.5) * world_size
    zs = (np.arange(py0, py1 + 1, dtype=np.float64) / float(res) - 0.5) * world_size
    gx, gz = np.meshgrid(xs, zs)
    return bool(np.any(sub & (((gx - cx) ** 2 + (gz - cz) ** 2) <= r ** 2)))


def _rasterize_boxes_mask(boxes: list[dict[str, Any]], res: int = 1024, world_size: float = 720.0) -> np.ndarray:
    mask = np.zeros((res, res), dtype=bool)
    mpp = world_size / float(res)
    xs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    zs = (np.arange(res, dtype=np.float64) / float(res) - 0.5) * world_size
    for box in boxes:
        cx, cz = float(box["x"]), float(box["z"])
        hw, hd = float(box["w"]) * 0.5, float(box["d"]) * 0.5
        rot_y = float(box.get("rot_y", 0.0))
        c, s = math.cos(rot_y), math.sin(rot_y)
        ex = hw * abs(c) + hd * abs(s) + mpp
        ez = hw * abs(s) + hd * abs(c) + mpp
        px0 = max(0, int(math.floor(((cx - ex) / world_size + 0.5) * res)))
        px1 = min(res - 1, int(math.ceil(((cx + ex) / world_size + 0.5) * res)))
        py0 = max(0, int(math.floor(((cz - ez) / world_size + 0.5) * res)))
        py1 = min(res - 1, int(math.ceil(((cz + ez) / world_size + 0.5) * res)))
        if px0 > px1 or py0 > py1:
            continue
        dx = xs[px0:px1 + 1][None, :] - cx
        dz = zs[py0:py1 + 1][:, None] - cz
        lx = dx * c - dz * s
        lz = dx * s + dz * c
        mask[py0:py1 + 1, px0:px1 + 1] |= (np.abs(lx) <= hw) & (np.abs(lz) <= hd)
    return mask


def _outward_edge_normal_world(px: float, pz: float, b: dict[str, Any]) -> tuple[float, float]:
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
        dists = [(abs(hw - lx), 1.0, 0.0), (abs(lx + hw), -1.0, 0.0), (abs(hd - lz), 0.0, 1.0), (abs(lz + hd), 0.0, -1.0)]
        _, olx, olz = min(dists, key=lambda t: t[0])
    else:
        olx /= olen
        olz /= olen
    return olx * c + olz * s, -olx * s + olz * c


def _obb_north_z_at_x(x_world: float, b: dict[str, Any]) -> float | None:
    bx, bz = float(b["x"]), float(b["z"])
    hw, hd = float(b["width_m"]) * 0.5, float(b["depth_m"]) * 0.5
    rot_y = float(b["rot_y"])
    c, s = math.cos(rot_y), math.sin(rot_y)
    corners = [(bx + lx * c + lz * s, bz - lx * s + lz * c) for lx, lz in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd))]
    hits: list[float] = []
    for i in range(4):
        x1, z1 = corners[i]
        x2, z2 = corners[(i + 1) % 4]
        if (x1 <= x_world <= x2) or (x2 <= x_world <= x1):
            if abs(x2 - x1) < 1e-7:
                hits.extend([z1, z2])
            else:
                t = (x_world - x1) / (x2 - x1)
                if -1e-6 <= t <= 1.0 + 1e-6:
                    hits.append(z1 + t * (z2 - z1))
    return min(hits) if hits else None


def run_r2_checks(runner: AcceptanceRunner, root: Path, source_mask_path: Path | None) -> None:
    print("\n=== R2: Python 2D Mask Extraction Output Acceptance (AC-1..AC-5 + R3) ===")
    out_dir = root / "assets" / "maps" / "map720"
    required_files = [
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
    missing_files = [f for f in required_files if not (out_dir / f).is_file()]
    if not runner.check(
        "R2.1 All 9 required files exist in assets/maps/map720",
        len(missing_files) == 0,
        f"missing={missing_files}" if missing_files else "9/9 present",
    ):
        return

    img_names = [
        "heightmap.png",
        "road_mask.png",
        "region_mask.png",
        "walkable_mask.png",
        "ground_layout_mask.png",
        "debug_preview.png",
    ]
    loaded_imgs: dict[str, Image.Image] = {}
    bad_dims: list[str] = []
    for name in img_names:
        im = Image.open(out_dir / name)
        loaded_imgs[name] = im
        if im.size != (1024, 1024):
            bad_dims.append(f"{name}:{im.size}")
    runner.check(
        "R2.2 All 6 PNG outputs have exact 1024x1024 resolution",
        len(bad_dims) == 0,
        f"bad={bad_dims}" if bad_dims else "1024x1024",
    )
    if bad_dims:
        return

    height_arr = np.asarray(loaded_imgs["heightmap.png"].convert("L"), dtype=np.uint8)
    road_arr = np.asarray(loaded_imgs["road_mask.png"].convert("L"), dtype=np.uint8)
    walk_arr = np.asarray(loaded_imgs["walkable_mask.png"].convert("L"), dtype=np.uint8)
    region_arr = np.asarray(loaded_imgs["region_mask.png"].convert("RGB"), dtype=np.uint8)
    layout_img_raw = loaded_imgs["ground_layout_mask.png"]
    layout_arr = np.asarray(layout_img_raw.convert("RGB"), dtype=np.uint8)

    walk_bool = walk_arr >= 128
    blocked_bool = ~walk_bool
    road_bool = road_arr >= 128

    manifest = json.loads((out_dir / "poi_manifest.json").read_text(encoding="utf-8"))
    buildings = manifest.get("buildings", [])

    # AC-2: Walkable ground == 0
    walk_max_h = int(height_arr[walk_bool].max()) if np.any(walk_bool) else -1
    runner.check(
        "R2.3 Walkable interior ground heightmap == 0",
        np.any(walk_bool) and walk_max_h == 0,
        f"walkable_pct={walk_bool.mean()*100:.2f}%, max_h={walk_max_h}",
    )

    # AC-1 & AC-3: Reconstruct perim_and_ext independently from source mask if present
    obb_inner = _build_obb_mask(buildings, 1.95)
    obb_outer = _build_obb_mask(buildings, 2.05)
    obb_clear = _build_obb_mask(buildings, 0.5)

    perim_and_ext: np.ndarray | None = None
    plateau_allowed_bound: np.ndarray | None = None
    solid_cores: np.ndarray | None = None
    if source_mask_path is not None and source_mask_path.is_file():
        src_rgb = np.asarray(
            Image.open(source_mask_path).convert("RGB").resize((1024, 1024), Image.Resampling.BILINEAR),
            dtype=np.float32,
        )
        r = src_rgb[..., 0]
        g = src_rgb[..., 1]
        b = src_rgb[..., 2]
        yellow = (r > 155.0) & (g > 115.0) & (b < 115.0) & ((r - b) > 65.0)
        lum = 0.299 * r + 0.587 * g + 0.114 * b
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
        perim_and_ext = perimeter_obstacle | exterior_corners

        interior_clean = obstacle & (~perimeter_obstacle) & (~obb_clear)
        cores = morphology.opening(interior_clean, morphology.disk(11))
        core_lbl = measure.label(cores, connectivity=2)
        large_cores = np.zeros_like(cores)
        for prop in measure.regionprops(core_lbl):
            if prop.area >= 900:
                large_cores[core_lbl == prop.label] = True
        dilated = large_cores.copy()
        d1 = np.ones((3, 3), dtype=bool)
        for _ in range(12):
            dilated = ndimage.binary_dilation(dilated, structure=d1) & interior_clean
        plateau_allowed_bound = dilated & (~obb_inner) & (~road_bool)

        solid_cores = morphology.opening(yellow & (~exterior_corners), morphology.disk(4))

    perim_ref = perim_and_ext if perim_and_ext is not None else (height_arr >= 160)
    perim_active = perim_ref & (~obb_outer)
    perim_min = int(height_arr[perim_active].min()) if np.any(perim_active) else -1
    perim_max = int(height_arr[perim_active].max()) if np.any(perim_active) else -1
    forbidden_band = int(((height_arr > 19) & (height_arr < 160)).sum())
    runner.check(
        "R2.4 (AC-1) Perimeter mountain belt strictly in [160, 223] (10.04-13.99m) & zero pixels in (19, 160)",
        np.any(perim_active) and 160 <= perim_min and perim_max <= 223 and int(height_arr.max()) <= 223 and forbidden_band == 0,
        f"perim=[{perim_min}, {perim_max}], global_max={int(height_arr.max())}, forbidden_band={forbidden_band}",
    )

    corners = [(0, 0), (0, 1023), (1023, 0), (1023, 1023)]
    corner_vals = [int(height_arr[y, x]) for y, x in corners]
    corner_walk = [bool(walk_bool[y, x]) for y, x in corners]
    runner.check(
        "R2.5 (AC-1) All 4 exterior corners in [220, 223] (~13.8-13.99m) and non-walkable",
        all(220 <= v <= 223 for v in corner_vals) and not any(corner_walk),
        f"corner_heights={corner_vals}, corner_walkable={corner_walk}",
    )

    # Zero exterior flood-fill leak into interior arena
    visited = np.zeros_like(walk_bool, dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(1024):
        for y in (0, 1023):
            if walk_bool[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(1, 1023):
        for x in (0, 1023):
            if walk_bool[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < 1024 and 0 <= nx < 1024 and walk_bool[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))
    leaked_count = int(visited.sum())
    runner.check(
        "R2.6 Zero exterior flood-fill leak into interior walkable arena",
        leaked_count == 0,
        f"reachable_from_border={leaked_count}",
    )

    # Road mask coverage & cleanly separated from obstacles/buildings
    road_pct = float(road_bool.mean() * 100.0)
    road_on_blocked = int((road_bool & blocked_bool).sum())
    road_on_nonzero_h = int((road_bool & (height_arr > 0)).sum())
    runner.check(
        "R2.7 Road mask coverage (~2.5-5.0%) and 0 overlap with obstacles/elevated terrain",
        1.8 <= road_pct <= 6.0 and road_on_blocked == 0 and road_on_nonzero_h == 0,
        f"road_pct={road_pct:.2f}%, on_blocked={road_on_blocked}, on_nonzero_h={road_on_nonzero_h}",
    )

    # AC-2: OBB + 2.0m flattening & non-plateau interior flattening
    obb_max_h = int(height_arr[obb_inner].max()) if np.any(obb_inner) else 0
    non_plat_max_h = 0
    if plateau_allowed_bound is not None and perim_and_ext is not None:
        interior_non_plateau = (~perim_and_ext) & (~plateau_allowed_bound)
        non_plat_max_h = int(height_arr[interior_non_plateau].max()) if np.any(interior_non_plateau) else 0
    runner.check(
        "R2.8 (AC-2) Building OBB+2.0m and non-plateau interior heightmap == 0",
        obb_max_h == 0 and non_plat_max_h == 0,
        f"obb_plus_2m_max={obb_max_h}, interior_non_plateau_max={non_plat_max_h}",
    )

    # AC-3: Smooth interior plateaus <= 19 (1.192m) with core [13, 19] & std <= 1.0
    interior_mask = ~perim_ref
    int_max_h = int(height_arr[interior_mask].max()) if np.any(interior_mask) else 0
    plateau_mask = interior_mask & (height_arr > 0)
    plateau_core = morphology.erosion(plateau_mask, morphology.disk(4)) if np.any(plateau_mask) else np.zeros_like(plateau_mask)
    core_vals = height_arr[plateau_core] if np.any(plateau_core) else np.array([], dtype=np.uint8)
    core_min = int(core_vals.min()) if core_vals.size > 0 else -1
    core_max = int(core_vals.max()) if core_vals.size > 0 else -1
    core_std = float(core_vals.std()) if core_vals.size > 0 else 999.0
    runner.check(
        "R2.8b (AC-3) Interior plateaus <= 19 (1.192m), cores in [13, 19] (0.816-1.192m), std <= 1.0",
        int_max_h <= 19 and core_vals.size > 0 and 13 <= core_min and core_max <= 19 and core_std <= 1.0,
        f"int_max={int_max_h}, core_px={core_vals.size}, core=[{core_min},{core_max}], std={core_std:.3f}",
    )

    if solid_cores is not None:
        road_core_overlap = int((road_bool & solid_cores).sum())
        runner.check(
            "R2.9 Road mask has 0 overlap with solid yellow building cores",
            np.any(solid_cores) and road_core_overlap == 0,
            f"overlap_px={road_core_overlap}",
        )

    # region_mask.png strict 6 canonical RGB colors
    packed_rgb = (
        (region_arr[..., 0].astype(np.uint32) << 16)
        | (region_arr[..., 1].astype(np.uint32) << 8)
        | region_arr[..., 2].astype(np.uint32)
    )
    unique_vals, counts = np.unique(packed_rgb, return_counts=True)
    expected_packed = {
        (rgb[0] << 16) | (rgb[1] << 8) | rgb[2]: key
        for _, (key, rgb) in CANONICAL_REGIONS.items()
    }
    found_set = set(int(v) for v in unique_vals)
    expected_set = set(expected_packed.keys())
    min_region_pct = float(counts.min() / (1024 * 1024) * 100.0) if len(counts) > 0 else 0.0
    runner.check(
        "R2.10 region_mask.png uses strictly the 6 canonical RGB colors (all 6 present)",
        found_set == expected_set and min_region_pct >= 1.0,
        f"unique_colors={len(found_set)}/6, unexpected={len(found_set - expected_set)}, min_region_pct={min_region_pct:.2f}%",
    )

    # poi_manifest.json checks
    runner.check(
        "R2.11 poi_manifest.json world metadata (720.0m, half=360.0m, res=1024)",
        float(manifest.get("world_size_meters", 0.0)) == 720.0
        and float(manifest.get("half_world_meters", 0.0)) == 360.0
        and int(manifest.get("mask_resolution", 0)) == 1024,
        f"world={manifest.get('world_size_meters')}, half={manifest.get('half_world_meters')}, res={manifest.get('mask_resolution')}",
    )

    regions_list = manifest.get("regions", [])
    region_keys_in_manifest = {r.get("region_key") for r in regions_list if isinstance(r, dict)}
    expected_keys = {k for _, (k, _) in CANONICAL_REGIONS.items()}
    runner.check(
        "R2.12 poi_manifest.json contains all 6 canonical regions",
        len(regions_list) == 6 and region_keys_in_manifest == expected_keys,
        f"count={len(regions_list)}",
    )

    pois_22 = manifest.get("pois_22", [])
    poi_names = [_nfc(str(p.get("name", ""))).upper() for p in pois_22 if isinstance(p, dict)]
    expected_poi_set = {_nfc(p).upper() for p in CANONICAL_POIS_22}
    poi_on_cliff: list[str] = []
    poi_oob: list[str] = []
    for p in pois_22:
        px_x, px_z = float(p.get("x", 9999.0)), float(p.get("z", 9999.0))
        if not (-360.0 <= px_x <= 360.0 and -360.0 <= px_z <= 360.0):
            poi_oob.append(str(p.get("name")))
            continue
        ix, iy = _world_to_pixel(px_x, px_z)
        if not walk_bool[iy, ix] or height_arr[iy, ix] > 0:
            poi_on_cliff.append(f"{p.get('name')}@({px_x:.1f},{px_z:.1f})[h={height_arr[iy, ix]}]")
    mystery_shops = sorted(int(p.get("mystery_shop", 0)) for p in pois_22 if int(p.get("mystery_shop", 0)) > 0)
    golden_chests = sum(1 for p in pois_22 if bool(p.get("golden_chest", False)))
    circular_pois = [p for p in pois_22 if bool(p.get("is_circular_temple", False))]
    runner.check(
        "R2.13 pois_22 has all 22 POIs on walkable ground (none on cliffs), 3 Mystery Shops, 4 Golden Chests",
        len(pois_22) == 22
        and set(poi_names) == expected_poi_set
        and len(poi_oob) == 0
        and len(poi_on_cliff) == 0
        and mystery_shops == [1, 2, 3]
        and golden_chests == 4
        and len(circular_pois) >= 1,
        f"count={len(pois_22)}, oob={poi_oob}, on_cliff={poi_on_cliff}, shops={mystery_shops}, chests={golden_chests}",
    )

    building_count = int(manifest.get("building_count", -1))
    bad_buildings: list[str] = []
    bad_r3_heights: list[str] = []
    non_l_road_hits: list[str] = []
    found_cats: set[str] = set()
    for b in buildings:
        bid = str(b.get("id", "?"))
        bx = float(b.get("x", 9999.0))
        bz = float(b.get("z", 9999.0))
        bw = float(b.get("width_m", 0.0))
        bd = float(b.get("depth_m", 0.0))
        bh = float(b.get("height_m", 0.0))
        rot_y = float(b.get("rot_y", 99.0))
        cat = str(b.get("shape_category", ""))
        rid = b.get("region_id", -1)
        rkey = b.get("region_key", "")
        has_roof = b.get("has_separable_roof", False)
        found_cats.add(cat)
        if not (-360.0 <= bx <= 360.0 and -360.0 <= bz <= 360.0):
            bad_buildings.append(f"{bid}:oob({bx},{bz})")
        elif not (bw > 0.0 and bd > 0.0 and bh > 0.0):
            bad_buildings.append(f"{bid}:dim({bw},{bd},{bh})")
        elif not (-math.pi - 1e-4 <= rot_y <= math.pi + 1e-4):
            bad_buildings.append(f"{bid}:rot({rot_y})")
        elif cat not in STRUCTURAL_CATEGORIES:
            bad_buildings.append(f"{bid}:cat({cat})")
        elif has_roof is not True:
            bad_buildings.append(f"{bid}:has_separable_roof={has_roof}")
        elif rid not in CANONICAL_REGIONS or rkey != CANONICAL_REGIONS[rid][0]:
            bad_buildings.append(f"{bid}:region({rid},{rkey})")
        elif not b.get("prefab_slot") or not b.get("nearest_poi"):
            bad_buildings.append(f"{bid}:missing_slot_or_poi")

        if cat in R3_HEIGHTS:
            exp_wh, exp_rh = R3_HEIGHTS[cat]
            wh = b.get("wall_height_m")
            rh = b.get("roof_height_m")
            if (
                abs(bh - exp_wh) > 1e-4
                or wh is None
                or abs(float(wh) - exp_wh) > 1e-4
                or rh is None
                or abs(float(rh) - exp_rh) > 1e-4
            ):
                bad_r3_heights.append(f"{bid}({cat}):h={bh},wh={wh},rh={rh}!=({exp_wh},{exp_rh})")

        if cat != "l_shaped_building" and (-360.0 <= bx <= 360.0 and -360.0 <= bz <= 360.0):
            ix, iy = _world_to_pixel(bx, bz)
            if road_bool[iy, ix]:
                non_l_road_hits.append(f"{bid}@({bx:.1f},{bz:.1f})")

    runner.check(
        "R2.14 buildings (>= 80) match count, valid transforms, categories, and has_separable_roof == true",
        len(buildings) >= 80
        and len(buildings) == building_count
        and len(bad_buildings) == 0
        and "circular_temple" in found_cats
        and "citadel_fortress" in found_cats,
        f"count={len(buildings)}/{building_count}, cats={sorted(found_cats)}, bad={bad_buildings[:5]}",
    )
    runner.check(
        "R2.14b (R3) poi_manifest.json building (wall_height_m, roof_height_m, height_m) match exact R3 category specs",
        len(buildings) > 0 and len(bad_r3_heights) == 0,
        f"mismatches={len(bad_r3_heights)}, sample={bad_r3_heights[:5]}",
    )
    runner.check(
        "R2.15 Non-L building centers have 0 overlap with road_mask",
        len(non_l_road_hits) == 0,
        f"hits={non_l_road_hits[:5]}",
    )

    # AC-4 & R1-R2: obstacle_colliders.json checks (perimeter + divider_wall + courtyard_wall + neg_z_occluder)
    obs_raw = json.loads((out_dir / "obstacle_colliders.json").read_text(encoding="utf-8"))
    obs_list = _extract_colliders_list(obs_raw)
    bad_obs: list[str] = []
    perim_count = 0
    divider_count = 0
    courtyard_count = 0
    neg_z_count = 0
    bad_dividers: list[str] = []
    bad_courtyards: list[str] = []
    bad_neg_z: list[str] = []
    courtyard_list: list[dict[str, Any]] = []
    neg_z_list: list[dict[str, Any]] = []
    divider_list: list[dict[str, Any]] = []
    perim_list: list[dict[str, Any]] = []
    buildings_by_id = {int(b["id"]): b for b in buildings if "id" in b}
    poi_style_by_name = {_nfc(str(p.get("name", ""))).upper(): p.get("area_style") for p in pois_22 if isinstance(p, dict)}

    if obs_list is not None:
        for idx, c in enumerate(obs_list):
            if not isinstance(c, dict):
                bad_obs.append(f"idx={idx}:not_dict")
                continue
            ckind = str(c.get("kind", ""))
            cx = float(c.get("x", 9999.0))
            cz = float(c.get("z", 9999.0))
            cw = float(c.get("w", 0.0))
            cd = float(c.get("d", 0.0))
            ch = float(c.get("h", 0.0))
            crot = c.get("rot_y", None)
            if not (-360.0 <= cx <= 360.0 and -360.0 <= cz <= 360.0):
                bad_obs.append(f"idx={idx}:oob({cx},{cz})")
            elif not (cw > 0.0 and cd > 0.0 and ch > 0.0):
                bad_obs.append(f"idx={idx}:dim({cw},{cd},{ch})")
            elif ckind not in {"perimeter", "divider_wall", "courtyard_wall", "neg_z_occluder"}:
                bad_obs.append(f"idx={idx}:kind({ckind})")
            elif crot is None or not (-math.pi - 1e-4 <= float(crot) <= math.pi + 1e-4):
                bad_obs.append(f"idx={idx}:rot_y({crot})")

            rot_f = float(crot) if crot is not None else 0.0
            ix, iy = _world_to_pixel(cx, cz)
            hm_val = int(height_arr[iy, ix]) if (-360.0 <= cx <= 360.0 and -360.0 <= cz <= 360.0) else -1

            if ckind == "perimeter":
                perim_count += 1
                perim_list.append(c)
                if not (10.0 <= ch <= 14.05):
                    bad_obs.append(f"idx={idx}:perim_h({ch})")
            elif ckind == "divider_wall":
                divider_count += 1
                divider_list.append(c)
                c_style = c.get("area_style")
                if c_style is None and pois_22:
                    np_obj = min(pois_22, key=lambda q: (float(q["x"]) - cx) ** 2 + (float(q["z"]) - cz) ** 2)
                    c_style = np_obj.get("area_style")
                if not (2.5 <= ch <= 3.5):
                    bad_dividers.append(f"id={c.get('id')}:h={ch}")
                elif cd > 2.2 + 1e-4:
                    bad_dividers.append(f"id={c.get('id')}:d={cd}>2.2")
                elif c_style != "urban_compound":
                    bad_dividers.append(f"id={c.get('id')}:style={c_style}")
                elif hm_val != 0:
                    bad_dividers.append(f"id={c.get('id')}:hm={hm_val}!=0")
                elif _point_in_any_obb(cx, cz, buildings, 0.0):
                    bad_dividers.append(f"id={c.get('id')}:inside_building")
                elif _obb_overlaps_road_mask(cx, cz, cw * 0.5, cd * 0.5, rot_f, road_bool):
                    bad_dividers.append(f"id={c.get('id')}:on_road")
            elif ckind == "courtyard_wall":
                courtyard_count += 1
                courtyard_list.append(c)
                bid_ref = c.get("building_id")
                b_ref = buildings_by_id.get(int(bid_ref)) if bid_ref is not None else None
                if b_ref is None:
                    bad_courtyards.append(f"id={c.get('id')}:bad_bid({bid_ref})")
                else:
                    if b_ref.get("area_style") != "urban_compound" or b_ref.get("courtyard_walled") is not True:
                        bad_courtyards.append(f"id={c.get('id')}:non_walled_urban({bid_ref})")
                    else:
                        _, nz_edge = _outward_edge_normal_world(cx, cz, b_ref)
                        if nz_edge < -0.26:
                            bad_courtyards.append(f"id={c.get('id')}:neg_z_edge({nz_edge:.2f})")
                if hm_val != 0:
                    bad_courtyards.append(f"id={c.get('id')}:hm={hm_val}")
                elif _obb_overlaps_road_mask(cx, cz, cw * 0.5, cd * 0.5, rot_f, road_bool):
                    bad_courtyards.append(f"id={c.get('id')}:on_road")
            elif ckind == "neg_z_occluder":
                neg_z_count += 1
                neg_z_list.append(c)
                if c.get("style") not in {"natural", "tight_barrier"}:
                    bad_neg_z.append(f"id={c.get('id')}:style={c.get('style')}")
                elif hm_val != 0:
                    bad_neg_z.append(f"id={c.get('id')}:hm={hm_val}")
                elif _obb_overlaps_road_mask(cx, cz, cw * 0.5, cd * 0.5, rot_f, road_bool):
                    bad_neg_z.append(f"id={c.get('id')}:on_road")

    runner.check(
        "R2.16 obstacle_colliders.json valid boxes within [-360, 360] with perimeter/divider/courtyard/neg_z kinds",
        obs_list is not None and len(obs_list) > 0 and len(bad_obs) == 0 and perim_count > 0,
        f"total={len(obs_list) if obs_list is not None else 0}, perimeter={perim_count}, divider={divider_count}, courtyard={courtyard_count}, neg_z={neg_z_count}, bad={bad_obs[:5]}",
    )
    runner.check(
        "R2.16b (AC-4 & R2) divider_wall count in [25, 48], thickness <= 2.2m, urban_compound only, heightmap == 0",
        25 <= divider_count <= 48 and len(bad_dividers) == 0,
        f"divider_count={divider_count}, bad={bad_dividers[:5]}",
    )

    # AC-5 & AC-3: scatter_zones.json checks (including neg_z_clusters & stealth_bushes)
    scatter_raw = json.loads((out_dir / "scatter_zones.json").read_text(encoding="utf-8"))
    large_clusters = scatter_raw.get("large_clusters", [])
    isolated_dots = scatter_raw.get("isolated_dots", [])
    neg_z_clusters = scatter_raw.get("neg_z_clusters", [])
    stealth_bushes = scatter_raw.get("stealth_bushes", [])
    bad_scatter: list[str] = []
    total_pcols = 0
    total_rocks = 0
    total_trees = 0
    all_pcols: list[dict[str, Any]] = []
    all_rt_pts: list[tuple[float, float]] = []

    for cl in large_clusters:
        if cl.get("source_kind") != "speckled_cluster":
            bad_scatter.append(f"cl={cl.get('id')}:source_kind={cl.get('source_kind')}")
        pcols = cl.get("perimeter_colliders", [])
        rocks = cl.get("rocks", [])
        trees = cl.get("trees", [])
        if not (isinstance(pcols, list) and isinstance(rocks, list) and isinstance(trees, list)):
            bad_scatter.append(f"cl={cl.get('id')}:invalid_lists")
            continue
        total_pcols += len(pcols)
        total_rocks += len(rocks)
        total_trees += len(trees)
        all_pcols.extend(pcols)
        for rk in rocks:
            all_rt_pts.append((float(rk["x"]), float(rk["z"])))
        for tr in trees:
            all_rt_pts.append((float(tr["x"]), float(tr["z"])))
        for pc in pcols:
            px_c, pz_c = float(pc.get("x", 9999.0)), float(pc.get("z", 9999.0))
            if not (-360.0 <= px_c <= 360.0 and -360.0 <= pz_c <= 360.0):
                bad_scatter.append(f"cl={cl.get('id')}:pcol_oob")
                continue
            ix, iy = _world_to_pixel(px_c, pz_c)
            if plateau_core[iy, ix]:
                bad_scatter.append(f"cl={cl.get('id')}:pcol_on_plateau_core")
            elif int(height_arr[iy, ix]) != 0:
                bad_scatter.append(f"cl={cl.get('id')}:pcol_hm={height_arr[iy, ix]}")
            elif _point_in_any_obb(px_c, pz_c, buildings, 0.0):
                bad_scatter.append(f"cl={cl.get('id')}:pcol_in_building")

    for ncl in neg_z_clusters:
        n_rocks = ncl.get("rocks", [])
        n_trees = ncl.get("trees", [])
        total_rocks += len(n_rocks)
        total_trees += len(n_trees)
        for rk in n_rocks:
            rx, rz = float(rk["x"]), float(rk["z"])
            rsx, rsz, rrot = float(rk["scale_x"]), float(rk["scale_z"]), float(rk.get("rot_y", 0.0))
            all_rt_pts.append((rx, rz))
            if any(_obb_overlaps_building(rx, rz, 0.5 * rsx, 0.5 * rsz, rrot, b, 0.0) for b in buildings):
                bad_scatter.append(f"neg_z_rock_in_bldg({rx},{rz})")
            elif _obb_overlaps_road_mask(rx, rz, 0.5 * rsx, 0.5 * rsz, rrot, road_bool):
                bad_scatter.append(f"neg_z_rock_on_road({rx},{rz})")
        for tr in n_trees:
            tx, tz = float(tr["x"]), float(tr["z"])
            trad = float(tr["trunk_radius"])
            all_rt_pts.append((tx, tz))
            if any(_circle_overlaps_building(tx, tz, trad, b, 0.0) for b in buildings):
                bad_scatter.append(f"neg_z_tree_in_bldg({tx},{tz})")
            elif _circle_overlaps_road_mask(tx, tz, trad, road_bool):
                bad_scatter.append(f"neg_z_tree_on_road({tx},{tz})")

    dot_kinds: set[str] = set()
    for dot in isolated_dots:
        dk = str(dot.get("kind", ""))
        dx, dz = float(dot.get("x", 9999.0)), float(dot.get("z", 9999.0))
        col = dot.get("collider", {})
        if dk not in {"tree", "rock"}:
            bad_scatter.append(f"dot={dot.get('id')}:kind={dk}")
            continue
        dot_kinds.add(dk)
        all_rt_pts.append((dx, dz))
        if not (-360.0 <= dx <= 360.0 and -360.0 <= dz <= 360.0):
            bad_scatter.append(f"dot={dot.get('id')}:oob")
            continue
        ix, iy = _world_to_pixel(dx, dz)
        if int(height_arr[iy, ix]) != 0:
            bad_scatter.append(f"dot={dot.get('id')}:hm={height_arr[iy, ix]}")
        elif _point_in_any_obb(dx, dz, buildings, 0.0):
            bad_scatter.append(f"dot={dot.get('id')}:in_building")
        if dk == "tree":
            if col.get("shape") != "cylinder" or not (0.35 <= float(col.get("radius", 0.0)) <= 0.55) or float(col.get("h", 0.0)) <= 0.0:
                bad_scatter.append(f"dot={dot.get('id')}:bad_tree_col")
        else:
            if col.get("shape") != "box" or not (0.8 <= float(col.get("w", 0.0)) <= 3.2 and 0.8 <= float(col.get("d", 0.0)) <= 3.2) or float(col.get("h", 0.0)) <= 0.0:
                bad_scatter.append(f"dot={dot.get('id')}:bad_rock_col")

    runner.check(
        "R2.18 (AC-5) scatter_zones.json has speckled large_clusters, neg_z_clusters, and isolated_dots (>= 20)",
        len(large_clusters) >= 1
        and len(isolated_dots) >= 20
        and len(neg_z_clusters) > 0
        and int(scatter_raw.get("large_cluster_count", -1)) == len(large_clusters)
        and int(scatter_raw.get("isolated_dot_count", -1)) == len(isolated_dots)
        and total_pcols > 0
        and total_rocks > 0
        and total_trees > 0
        and len(dot_kinds) >= 1
        and len(bad_scatter) == 0,
        f"clusters={len(large_clusters)} (pcols={total_pcols}, neg_z={len(neg_z_clusters)}, rocks={total_rocks}, trees={total_trees}), dots={len(isolated_dots)} ({sorted(dot_kinds)}), bad={bad_scatter[:5]}",
    )

    # R2.19: Two-style split on all POIs & 106 buildings, TÀNG KIM TRẤN == ruin_rim
    bad_styles: list[str] = []
    style_b_counts = {"ruin_rim": 0, "urban_compound": 0}
    tang_kim_b_count = 0
    tang_kim_poi_style = poi_style_by_name.get(_nfc("TÀNG KIM TRẤN").upper())
    for p in pois_22:
        if p.get("area_style") not in VALID_AREA_STYLES:
            bad_styles.append(f"poi:{p.get('name')}={p.get('area_style')}")
    for b in buildings:
        bs = b.get("area_style")
        if bs not in VALID_AREA_STYLES:
            bad_styles.append(f"bldg:{b.get('id')}={bs}")
        else:
            style_b_counts[bs] += 1
            np_key = _nfc(str(b.get("nearest_poi", ""))).upper()
            if np_key in poi_style_by_name and bs != poi_style_by_name[np_key]:
                bad_styles.append(f"bldg:{b.get('id')}:{bs}!=poi:{poi_style_by_name[np_key]}")
            if np_key == _nfc("TÀNG KIM TRẤN").upper():
                tang_kim_b_count += 1
                if bs != "ruin_rim":
                    bad_styles.append(f"tang_kim:{b.get('id')}={bs}")
            if bs == "ruin_rim" and b.get("courtyard_walled") is not False:
                bad_styles.append(f"ruin_walled:{b.get('id')}")
    runner.check(
        "R2.19 (R1) All POIs & 106 buildings have valid area_style, TÀNG KIM TRẤN (15) == ruin_rim",
        len(bad_styles) == 0 and tang_kim_poi_style == "ruin_rim" and tang_kim_b_count == 15 and style_b_counts["ruin_rim"] > 0 and style_b_counts["urban_compound"] > 0,
        f"ruin_rim={style_b_counts['ruin_rim']}, urban={style_b_counts['urban_compound']}, tang_kim={tang_kim_b_count}({tang_kim_poi_style}), bad={bad_styles[:5]}",
    )

    # R2.20: Selective urban_compound courtyard walls (25%-55% non-fortress, world-visible edges, 0 SAT overlap w/ neg_z_occluder)
    urban_non_fort = [b for b in buildings if b.get("area_style") == "urban_compound" and b.get("shape_category") != "citadel_fortress"]
    urban_walled = [b for b in urban_non_fort if b.get("courtyard_walled") is True]
    cw_ratio = float(len(urban_walled)) / float(max(1, len(urban_non_fort)))
    cw_nz_overlaps = 0
    for cw in courtyard_list:
        for nz in neg_z_list:
            if _obb_overlaps_obb(
                float(cw["x"]), float(cw["z"]), float(cw["w"]) * 0.5, float(cw["d"]) * 0.5, float(cw["rot_y"]),
                float(nz["x"]), float(nz["z"]), float(nz["w"]) * 0.5, float(nz["d"]) * 0.5, float(nz["rot_y"]),
            ):
                cw_nz_overlaps += 1
    runner.check(
        "R2.20 (R1) urban_compound courtyard walls cover 25%-55% non-fortress, world-visible edges only, 0 SAT overlap w/ neg_z_occluder",
        courtyard_count > 0 and 0.25 <= cw_ratio <= 0.55 and len(bad_courtyards) == 0 and cw_nz_overlaps == 0,
        f"walled={len(urban_walled)}/{len(urban_non_fort)} ({cw_ratio:.1%}), cw_segs={courtyard_count}, bad={bad_courtyards[:4]}, sat_overlaps={cw_nz_overlaps}",
    )

    # R2.21: -Z blind-side occlusion coverage on all 106 buildings with 0 road_mask overlap
    obb_0_mask = _build_footprint_mask(buildings, 0.0)
    wall_mask_all = _rasterize_boxes_mask(divider_list + courtyard_list + neg_z_list)
    cluster_col_mask = _rasterize_boxes_mask(all_pcols)
    occ_mask = (height_arr > 0) | obb_0_mask | wall_mask_all | cluster_col_mask
    occ_with_perim = occ_mask | (~walk_bool) | _rasterize_boxes_mask(perim_list)
    road_guard = morphology.dilation(road_bool, morphology.disk(1))
    unoccluded_ids: list[Any] = []
    for b in buildings:
        if b.get("neg_z_occluded") is not True:
            unoccluded_ids.append(b.get("id"))
            continue
        bx, bz = float(b["x"]), float(b["z"])
        hw, hd = float(b["width_m"]) * 0.5, float(b["depth_m"]) * 0.5
        is_round = _is_round_building(b)
        rad = min(hw, hd)
        rot_y = float(b["rot_y"])
        c_r, s_r = math.cos(rot_y), math.sin(rot_y)
        x_ext = rad if is_round else (hw * abs(c_r) + hd * abs(s_r))
        blind_d = min(4.2, max(2.6, 0.70 * float(b.get("wall_height_m", b["height_m"]))))
        xs_s = np.linspace(bx - x_ext + 0.35, bx + x_ext - 0.35, max(3, int(round((2.0 * x_ext) / 0.85))))
        nr_slices, occ_slices = 0, 0
        for x_s in xs_s:
            if is_round:
                zn = bz - math.sqrt(max(0.0, rad * rad - (float(x_s) - bx) ** 2))
            else:
                zn = _obb_north_z_at_x(float(x_s), b)
            if zn is None:
                continue
            s_road, s_occ = False, False
            for z_s in np.linspace(zn - blind_d, zn - 0.25, 8):
                px_s, py_s = _world_to_pixel(float(x_s), float(z_s))
                if road_guard[py_s, px_s]:
                    s_road = True
                if occ_with_perim[py_s, px_s]:
                    s_occ = True
            if not s_road:
                nr_slices += 1
                if s_occ:
                    occ_slices += 1
        if nr_slices > 0 and (float(occ_slices) / float(nr_slices)) < 0.75:
            unoccluded_ids.append(b.get("id"))
    runner.check(
        "R2.21 (R1) Every building has -Z blind-side occlusion coverage with 0 road_mask overlap",
        neg_z_count > 0 and len(bad_neg_z) == 0 and len(unoccluded_ids) == 0,
        f"neg_z_occluders={neg_z_count}, bad_neg_z={bad_neg_z[:4]}, unoccluded={unoccluded_ids[:5]}",
    )

    # R2.22: stealth_bushes ruin_rim density >= 2.2x urban_compound, 0 road/building overlap
    bush_counts = {"ruin_rim": 0, "urban_compound": 0}
    bad_bushes: list[str] = []
    for sb in stealth_bushes:
        sx, sz = float(sb.get("x", 9999.0)), float(sb.get("z", 9999.0))
        srad = float(sb.get("radius_m", 0.0))
        s_style = sb.get("area_style")
        if s_style not in VALID_AREA_STYLES or srad <= 0.0:
            bad_bushes.append(f"id={sb.get('id')}:meta")
            continue
        bush_counts[s_style] += 1
        for b in buildings:
            if _circle_overlaps_building(sx, sz, 0.4, b, 0.0):
                bad_bushes.append(f"id={sb.get('id')}:on_bldg")
                break
        if _circle_overlaps_road_mask(sx, sz, srad, road_bool):
            bad_bushes.append(f"id={sb.get('id')}:on_road")
    ruin_dens = float(bush_counts["ruin_rim"]) / float(max(1, style_b_counts["ruin_rim"]))
    urban_dens = float(bush_counts["urban_compound"]) / float(max(1, style_b_counts["urban_compound"]))
    runner.check(
        "R2.22 (R1/R4) stealth_bushes ruin_rim density >= 2.2x urban_compound with 0 road/OBB overlap",
        bush_counts["ruin_rim"] > 0 and bush_counts["urban_compound"] > 0 and ruin_dens >= 2.2 * urban_dens and len(bad_bushes) == 0,
        f"ruin={bush_counts['ruin_rim']} ({ruin_dens:.2f}/bldg), urban={bush_counts['urban_compound']} ({urban_dens:.2f}/bldg), ratio={ruin_dens / max(1e-6, urban_dens):.2f}x, bad={bad_bushes[:4]}",
    )

    # R2.23: >= 80% border concentration (within 5.5m) & R2.24: 100% walkable pixels within <= 44.0m of visual anchor
    mpp = 720.0 / 1024.0
    dist_to_anchor_m = ndimage.distance_transform_edt(~occ_mask) * mpp
    in_border = sum(1 for rx, rz in all_rt_pts if dist_to_anchor_m[_world_to_pixel(rx, rz)[1], _world_to_pixel(rx, rz)[0]] <= 5.5)
    border_pct = float(in_border) / float(max(1, len(all_rt_pts)))
    runner.check(
        "R2.23 (R2) >= 80% of scatter_zones.json rocks/trees within 5.5m border band",
        len(all_rt_pts) > 0 and border_pct >= 0.80,
        f"in_border={in_border}/{len(all_rt_pts)} ({border_pct:.1%})",
    )

    max_anchor_dist_m = float(dist_to_anchor_m[walk_bool].max()) if np.any(walk_bool) else 999.0
    runner.check(
        "R2.24 (R2) 100% of walkable pixels within <= 44.0m of a building/wall/cluster anchor",
        max_anchor_dist_m <= 44.0,
        f"max_dist={max_anchor_dist_m:.2f}m",
    )

    # R2.25: ground_layout_mask.png (1024x1024 RGB) channel contract
    urban_b = [int(layout_arr[_world_to_pixel(float(p["x"]), float(p["z"]))[1], _world_to_pixel(float(p["x"]), float(p["z"]))[0], 2]) for p in pois_22 if p.get("area_style") == "urban_compound"]
    ruin_b = [int(layout_arr[_world_to_pixel(float(p["x"]), float(p["z"]))[1], _world_to_pixel(float(p["x"]), float(p["z"]))[0], 2]) for p in pois_22 if p.get("area_style") == "ruin_rim"]
    runner.check(
        "R2.25 (R3) ground_layout_mask.png is 1024x1024 RGB with grass border (R), contact-AO (G), and style separation (B)",
        layout_img_raw.mode == "RGB"
        and int(layout_arr[..., 0].max()) >= 120
        and int(layout_arr[..., 1].max()) >= 180
        and len(urban_b) > 0 and len(ruin_b) > 0
        and min(urban_b) >= 150 and max(ruin_b) <= 105,
        f"mode={layout_img_raw.mode}, R_max={int(layout_arr[...,0].max())}, G_max={int(layout_arr[...,1].max())}, urban_B_min={min(urban_b) if urban_b else -1}, ruin_B_max={max(ruin_b) if ruin_b else -1}",
    )

    # Regression check: every unique prefab_slot emitted in poi_manifest.json is documented in R1 spec
    doc_path = root / "docs" / "Map_2D_to_3D_Strategy_And_Asset_Spec.md"
    unique_slots = sorted({str(b.get("prefab_slot", "")).strip() for b in buildings if b.get("prefab_slot")})
    missing_slots: list[str] = []
    if doc_path.is_file():
        doc_lower = _nfc(doc_path.read_text(encoding="utf-8", errors="replace")).lower()
        missing_slots = [s for s in unique_slots if s.lower() not in doc_lower]
    else:
        missing_slots = unique_slots
    runner.check(
        "R2.17 Every unique prefab_slot in poi_manifest.json is documented in R1 spec",
        doc_path.is_file() and len(unique_slots) > 0 and len(missing_slots) == 0,
        f"slots={unique_slots}, missing={missing_slots}",
    )


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    parser = argparse.ArgumentParser(description="Black-box acceptance tests for 720x720 map pipeline (R1, R2, R3/AC-1..AC-5).")
    parser.add_argument("--suite", choices=["all", "r1", "r2"], default="all")
    parser.add_argument("--project-root", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--source-mask", type=Path, default=DEFAULT_SOURCE_MASK)
    args = parser.parse_args()

    runner = AcceptanceRunner()
    if args.suite in ("all", "r1"):
        run_r1_checks(runner, args.project_root)
    if args.suite in ("all", "r2"):
        src = args.source_mask if args.source_mask.is_file() else None
        run_r2_checks(runner, args.project_root, src)

    print(f"\n=== Summary: {runner.passed} passed, {runner.failed} failed ===")
    return 0 if runner.failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
