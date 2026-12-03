#!/usr/bin/env python3
"""Strip baked blue shields from cannon_gameboard.png and emit sector overlays.

Reads (or creates) cannon_gameboard_source.png, writes:
  cannon_gameboard.png          — bare cannon (no ring)
  shield_{nw,ne,se,sw}.png      — intact blue segments (same canvas as cannon)
  shield_over_{nw,ne,se,sw}.png — overcharge purple segments

Sector angles match BoardLayout / atan2(dy, dx) screen space:
  0=NW (-pi..-pi/2), 1=NE (-pi/2..0), 2=SE (0..pi/2), 3=SW (pi/2..pi)
"""

from __future__ import annotations

import colorsys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "art" / "gameboard"
SOURCE = OUT / "cannon_gameboard_source.png"
CANNON = OUT / "cannon_gameboard.png"

SECTOR_NAMES = ("nw", "ne", "se", "sw")
# Inclusive lo, exclusive hi — SW wraps via atan2 range.
_SECTOR_RANGES = (
    (-np.pi, -np.pi / 2),  # NW
    (-np.pi / 2, 0.0),  # NE
    (0.0, np.pi / 2),  # SE
    (np.pi / 2, np.pi + 1e-6),  # SW
)


def _is_blue(
    r: np.ndarray,
    g: np.ndarray,
    b: np.ndarray,
    a: np.ndarray,
    *,
    loose: bool = False,
) -> np.ndarray:
    if loose:
        # Catch soft glow fringes when stripping the cannon.
        return (
            (a > 8)
            & (b > 90)
            & (b > r + 8)
            & (b >= g - 25)
            & (r < 220)
        )
    return (
        (a > 40)
        & (b > 110)
        & (b > r + 15)
        & (b >= g - 15)
        & (g > 60)
        & (r < 200)
    )


def _to_purple(rgb: np.ndarray, a: np.ndarray) -> np.ndarray:
    """Hue-shift cyan/blue shield pixels toward purple; keep alpha."""
    out = np.zeros((*rgb.shape[:2], 4), dtype=np.uint8)
    mask = a > 0
    if not mask.any():
        return out
    rf = rgb[:, :, 0].astype(np.float32) / 255.0
    gf = rgb[:, :, 1].astype(np.float32) / 255.0
    bf = rgb[:, :, 2].astype(np.float32) / 255.0
    # Vectorized via python loop on masked pixels only (ring is small).
    ys, xs = np.where(mask)
    for y, x in zip(ys, xs, strict=True):
        h, s, v = colorsys.rgb_to_hsv(float(rf[y, x]), float(gf[y, x]), float(bf[y, x]))
        # Cyan ~0.5 → purple ~0.78
        h = (h + 0.28) % 1.0
        s = min(1.0, s * 1.15 + 0.05)
        v = min(1.0, v * 0.95 + 0.02)
        pr, pg, pb = colorsys.hsv_to_rgb(h, s, v)
        out[y, x, 0] = int(pr * 255)
        out[y, x, 1] = int(pg * 255)
        out[y, x, 2] = int(pb * 255)
        out[y, x, 3] = int(a[y, x])
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    if not SOURCE.exists():
        if not CANNON.exists():
            raise SystemExit(f"missing {CANNON}")
        SOURCE.write_bytes(CANNON.read_bytes())
        print(f"seeded source → {SOURCE.relative_to(ROOT)}")

    im = Image.open(SOURCE).convert("RGBA")
    arr = np.array(im)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    blue = _is_blue(r, g, b, a)
    blue_loose = _is_blue(r, g, b, a, loose=True)

    ys, xs = np.where(blue)
    if len(xs) == 0:
        raise SystemExit("no blue shield pixels found in source")
    cx = float(xs.mean())
    cy = float(ys.mean())
    rad = np.sqrt((xs.astype(np.float32) - cx) ** 2 + (ys.astype(np.float32) - cy) ** 2)
    r_med = float(np.median(rad))
    # Keep the outer energy ring; drop stray cyan on the metal.
    r_lo = r_med * 0.68
    r_hi = r_med * 1.30
    yy, xx = np.mgrid[0 : arr.shape[0], 0 : arr.shape[1]]
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    ring = blue & (dist >= r_lo) & (dist <= r_hi)
    strip_ring = blue_loose & (dist >= r_lo * 0.92) & (dist <= r_hi * 1.05)

    # Dilate so glow fringes leave the bare cannon.
    strip = strip_ring.copy()
    for _ in range(3):
        pad = np.pad(strip, 1, mode="constant")
        nxt = np.zeros_like(strip)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nxt |= pad[
                    1 + dy : arr.shape[0] + 1 + dy,
                    1 + dx : arr.shape[1] + 1 + dx,
                ]
        strip = nxt

    bare = arr.copy()
    bare[strip, 3] = 0
    Image.fromarray(bare, "RGBA").save(CANNON)
    print(f"wrote bare cannon → {CANNON.relative_to(ROOT)}")

    # Full ring RGBA (only ring pixels).
    ring_rgba = np.zeros_like(arr)
    ring_rgba[ring] = arr[ring]

    ang = np.arctan2(yy - cy, xx - cx)
    for i, name in enumerate(SECTOR_NAMES):
        lo, hi = _SECTOR_RANGES[i]
        wedge = ring & (ang >= lo) & (ang < hi)
        seg = np.zeros_like(arr)
        seg[wedge] = arr[wedge]
        blue_path = OUT / f"shield_{name}.png"
        Image.fromarray(seg, "RGBA").save(blue_path)

        purple = _to_purple(seg[:, :, :3], seg[:, :, 3])
        over_path = OUT / f"shield_over_{name}.png"
        Image.fromarray(purple, "RGBA").save(over_path)
        print(
            f"  {name}: blue={int(wedge.sum())} px → "
            f"{blue_path.name}, {over_path.name}"
        )

    print(f"center=({cx:.1f},{cy:.1f}) r_med={r_med:.1f} ring=[{r_lo:.1f},{r_hi:.1f}]")


if __name__ == "__main__":
    main()
