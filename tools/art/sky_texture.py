"""Bake the repeating cloud density for Night Haul's sky shader."""
from pathlib import Path
import numpy as np
from PIL import Image

WIDTH, HEIGHT = 1024, 512
rng = np.random.default_rng(61578)


def noise(columns, rows):
    # The equirectangular seam must interpolate between the last and first cells.
    grid = rng.random((rows + 1, columns))
    x = np.linspace(0, columns, WIDTH, endpoint=False)
    y = np.linspace(0, rows, HEIGHT, endpoint=False)
    ix, iy = x.astype(int), y.astype(int)
    u, v = x - ix, y - iy
    u = u * u * (3 - 2 * u)
    v = (v * v * (3 - 2 * v))[:, None]
    right = (ix + 1) % columns
    lower = grid[iy[:, None], ix] * (1 - u) + grid[iy[:, None], right] * u
    upper = grid[iy[:, None] + 1, ix] * (1 - u) + grid[iy[:, None] + 1, right] * u
    return lower * (1 - v) + upper * v


broad = noise(13, 23)
contours = 0.61 * noise(40, 64) + 0.27 * noise(82, 99) + 0.12 * noise(172, 175)
front = 0.74 * broad + 0.26 * contours
cloud = np.clip((front - 0.38) / 0.30, 0, 1)
lit_edges = np.clip((cloud - np.roll(cloud, 5, axis=0)) * 2.4 + 0.28 * contours, 0, 1) * cloud
image = np.stack((cloud, lit_edges, contours), axis=-1)
path = Path(__file__).resolve().parents[2] / "assets/3d/sky_clouds.jpg"
Image.fromarray((255 * image).astype(np.uint8)).save(path, quality=91, subsampling=0)
