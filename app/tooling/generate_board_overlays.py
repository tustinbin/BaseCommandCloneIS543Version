#!/usr/bin/env python3
"""Generate stage-sized (1000x577) highlight overlays from stage_gameboard.png.

Ranges: first-try hard abutting bands (no gap between neighbors).
Sectors (A-Wing): soft wedges clipped to stage alpha + hub hole (pre-revert
look that read well on device).

Outputs under assets/art/gameboard/:
  overlay_sector_{nw,ne,se,sw}.png
  overlay_range_{1,2,3,4}.png
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
STAGE = ROOT / "assets" / "art" / "gameboard" / "stage_gameboard.png"
OUT_DIR = ROOT / "assets" / "art" / "gameboard"

HUB = (496.0, 235.0)
RX = 490.0
RY_N = 234.0
RY_S = 340.0

FILL_RGB = (232, 197, 71)
FILL_A = 110
SECTOR_SOFT = 0.008

# First-try abutting bounds. Shared edges ⇒ no gap between X-Wing rings.
RING_BOUNDS = [0.239, 0.417, 0.594, 0.777, 1.0]

SECTOR_NAMES = ("nw", "ne", "se", "sw")
_SECTOR_RANGES = (
    (-np.pi, -np.pi / 2),  # NW
    (-np.pi / 2, 0.0),  # NE
    (0.0, np.pi / 2),  # SE
    (np.pi / 2, np.pi),  # SW
)


def elliptical_rho(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    hx, hy = HUB
    ry = np.where(y <= hy, RY_N, RY_S)
    return np.sqrt(((x - hx) / RX) ** 2 + ((y - hy) / ry) ** 2)


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / (edge1 - edge0 + 1e-9), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def sector_coverage(ang: np.ndarray, sector: int) -> np.ndarray:
    """Full to cardinal gold dividers; AA only outside the wedge."""
    lo, hi = _SECTOR_RANGES[sector]
    soft = SECTOR_SOFT
    return _smoothstep(lo - soft, lo, ang) * (1.0 - _smoothstep(hi, hi + soft, ang))


def disc_mask_hard(alpha: np.ndarray, rho: np.ndarray) -> np.ndarray:
    return (alpha > 128) & (rho <= 1.02)


def fill_hard(mask: np.ndarray, zone: np.ndarray) -> Image.Image:
    h, w = mask.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    sel = mask & zone
    out[sel, 0] = FILL_RGB[0]
    out[sel, 1] = FILL_RGB[1]
    out[sel, 2] = FILL_RGB[2]
    out[sel, 3] = FILL_A
    return Image.fromarray(out, "RGBA")


def fill_coverage(coverage: np.ndarray) -> Image.Image:
    out = np.zeros((*coverage.shape, 4), dtype=np.uint8)
    a = np.clip(np.round(coverage * FILL_A), 0, 255).astype(np.uint8)
    out[:, :, 0] = FILL_RGB[0]
    out[:, :, 1] = FILL_RGB[1]
    out[:, :, 2] = FILL_RGB[2]
    out[:, :, 3] = a
    return Image.fromarray(out, "RGBA")


def main() -> None:
    rgba = np.array(Image.open(STAGE).convert("RGBA"))
    assert rgba.shape[0] == 577 and rgba.shape[1] == 1000, rgba.shape
    h, w = rgba.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    rho = elliptical_rho(xx, yy)
    ang = np.arctan2(yy - HUB[1], xx - HUB[0])
    hard_mask = disc_mask_hard(rgba[:, :, 3], rho)
    disc = np.clip(rgba[:, :, 3].astype(np.float64) / 255.0, 0.0, 1.0)
    hub_gate = _smoothstep(0.06, 0.11, rho)
    bounds = RING_BOUNDS
    print("range boundaries (rho):", bounds)

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Sectors — pre-revert A-Wing look (soft + stage alpha + hub hole).
    for s, name in enumerate(SECTOR_NAMES):
        cov = disc * sector_coverage(ang, s) * hub_gate
        path = OUT_DIR / f"overlay_sector_{name}.png"
        fill_coverage(cov).save(path)
        print("wrote", path.name, "(sector soft)")

    # Ranges — first-try hard abutting bands.
    for r in range(1, 5):
        lo, hi = bounds[r - 1], bounds[r]
        zone = (rho >= lo) & (rho < hi)
        path = OUT_DIR / f"overlay_range_{r}.png"
        fill_hard(hard_mask, zone).save(path)
        print("wrote", path.name, f"[{lo:.3f},{hi:.3f})")

    for p in OUT_DIR.glob("_prev_*.png"):
        p.unlink()
    for p in OUT_DIR.glob("_debug_*.png"):
        p.unlink()


if __name__ == "__main__":
    main()
