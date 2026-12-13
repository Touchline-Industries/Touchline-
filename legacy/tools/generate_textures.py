"""Generate Touchline's seamless high-resolution office materials.

Build-time utility only: the game ships the resulting PNG files and does not
require Pillow or NumPy at runtime.
"""
from __future__ import annotations

from pathlib import Path
import math
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "textures"
SIZE = 1024


def periodic_noise(x: np.ndarray, y: np.ndarray, seed: int, terms: int = 42) -> np.ndarray:
    rng = np.random.default_rng(seed)
    result = np.zeros_like(x, dtype=np.float32)
    total = 0.0
    for _ in range(terms):
        kx = int(rng.integers(1, 38))
        ky = int(rng.integers(1, 38))
        phase = float(rng.uniform(0, math.tau))
        amp = float(rng.uniform(.15, 1.0)) / (1.0 + .035 * (kx + ky))
        result += amp * np.sin(math.tau * (kx * x + ky * y) + phase)
        total += amp
    return result / max(total, 1e-6)


def save_rgb(name: str, rgb: np.ndarray) -> None:
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    Image.fromarray(rgb, "RGB").save(OUT / f"{name}.png", optimize=True)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    coords = np.arange(SIZE, dtype=np.float32) / SIZE
    x, y = np.meshgrid(coords, coords)

    # Rich walnut: long flowing grain with subtle pores and broad tonal shifts.
    noise = periodic_noise(x, y, 101)
    fine = periodic_noise(x, y, 102, 70)
    warp = .75*np.sin(math.tau*x*2.0) + .28*np.sin(math.tau*x*5.0 + .8)
    grain = np.sin(math.tau*(y*27.0 + warp*.055))
    grain2 = np.sin(math.tau*(y*73.0 + warp*.12 + .17*np.sin(math.tau*x*3.0)))
    walnut_v = .90 + .085*grain + .026*grain2 + .055*noise + .018*fine
    walnut = np.stack((103*walnut_v, 58*walnut_v, 37*walnut_v), axis=-1)
    save_rgb("walnut", walnut)

    # Dark oak for structural timber, with tighter, darker grain.
    n = periodic_noise(x, y, 202)
    grain = np.sin(math.tau*(y*34 + .04*np.sin(math.tau*x*3.1)))
    grain2 = np.sin(math.tau*(y*92 + .09*np.sin(math.tau*x*6.0)))
    dark_v = .88 + .095*grain + .025*grain2 + .075*n
    dark = np.stack((47*dark_v, 37*dark_v, 31*dark_v), axis=-1)
    save_rgb("dark_oak", dark)

    # Floorboards: narrow real-world plank proportions across the full room tile.
    # The older 5x8 pattern made huge slabs when mapped across the entire floor.
    noise = periodic_noise(x, y, 303, 72)
    micro = periodic_noise(x, y, 304, 110)
    row_count = 48                 # ~0.26 m wide boards across a 12.5 m room
    row = np.floor(y * row_count)
    local_y = y * row_count - row
    grain_warp = .018*np.sin(math.tau*x*2.0) + .006*np.sin(math.tau*x*7.0)
    long_grain = np.sin(math.tau*(x*58.0 + grain_warp))
    fine_grain = np.sin(math.tau*(x*177.0 + grain_warp*2.0 + .05*np.sin(math.tau*y*4)))
    row_tone = .035*np.sin(row*12.9898 + 2.7) + .018*np.sin(row*4.17)
    broad = .955 + .040*long_grain + .012*fine_grain + .052*noise + .020*micro + row_tone
    # Fine dark joints with a tiny edge highlight; six staggered board ends per row.
    seam_y = np.minimum(local_y, 1-local_y)
    side_edge = np.clip(seam_y/.010, 0, 1)
    joint_phase = np.mod(x*6.0 + (np.mod(row, 2.0))*.5, 1.0)
    joint_dist = np.minimum(joint_phase, 1-joint_phase)
    end_edge = np.clip(joint_dist/.012, 0, 1)
    groove = np.minimum(side_edge, end_edge)
    board_light = .895 + .105*groove
    # A few subdued knots and pores keep the grain organic without looking noisy.
    knots = np.exp(-(((x-.19)/.026)**2 + ((y-.36)/.018)**2))*-.045
    knots += np.exp(-(((x-.73)/.031)**2 + ((y-.79)/.021)**2))*-.035
    floor_v = np.clip(broad*board_light + knots, .70, 1.12)
    floor = np.stack((92*floor_v, 64*floor_v, 45*floor_v), axis=-1)
    save_rgb("floorboards", floor)

    # Aged plaster: mineral clouding and tiny pores, intentionally low contrast.
    n1 = periodic_noise(x, y, 404, 36)
    n2 = periodic_noise(x, y, 405, 100)
    plaster_v = .98 + .065*n1 + .018*n2
    plaster = np.stack((153*plaster_v, 143*plaster_v, 126*plaster_v), axis=-1)
    save_rgb("plaster", plaster)

    # Cork: fine granular pores, subtle warm mottling.
    n1 = periodic_noise(x, y, 505, 80)
    n2 = periodic_noise(x, y, 506, 140)
    speckle = np.sin(math.tau*(x*161 + .4*np.sin(math.tau*y*29))) * np.sin(math.tau*y*139)
    cork_v = .94 + .10*n1 + .025*n2 + .025*speckle
    cork = np.stack((157*cork_v, 103*cork_v, 64*cork_v), axis=-1)
    save_rgb("cork", cork)

    # Paper: parchment with fiber flecks and mild edge-independent mottling.
    n1 = periodic_noise(x, y, 607, 80)
    n2 = periodic_noise(x, y, 608, 150)
    fibers = np.sin(math.tau*(x*210 + .13*np.sin(math.tau*y*7))) * .012
    paper_v = .97 + .045*n1 + .018*n2 + fibers
    paper = np.stack((218*paper_v, 202*paper_v, 170*paper_v), axis=-1)
    save_rgb("paper", paper)

    # Brushed aluminium: anisotropic, very fine horizontal brushing.
    n = periodic_noise(x, y, 709, 90)
    brush = np.sin(math.tau*y*470) * .018 + np.sin(math.tau*y*113) * .012
    metal_v = .98 + brush + .035*n
    metal = np.stack((151*metal_v, 160*metal_v, 163*metal_v), axis=-1)
    save_rgb("brushed_metal", metal)

    # Dense woven burgundy wool rug.
    n = periodic_noise(x, y, 810, 100)
    weave = .035*np.sin(math.tau*x*180) + .035*np.sin(math.tau*y*180)
    rug_v = .93 + .07*n + weave
    rug = np.stack((83*rug_v, 43*rug_v, 45*rug_v), axis=-1)
    save_rgb("rug", rug)

    # Rain-darkened glass gradient with faint vertical water trails.
    n = periodic_noise(x, y, 911, 60)
    streaks = .025*np.sin(math.tau*x*43 + .6*np.sin(math.tau*y*3))
    glow = .78 + .18*y + .04*n + streaks
    glass = np.stack((24*glow, 43*glow, 59*glow), axis=-1)
    save_rgb("night_glass", glass)


if __name__ == "__main__":
    main()
