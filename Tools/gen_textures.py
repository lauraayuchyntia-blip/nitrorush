#!/usr/bin/env python3
"""Generate tileable procedural textures (256x256) for Nitro Rush. Needs numpy + Pillow."""
import os, sys
import numpy as np
from PIL import Image

N = 256
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "Content-Source", "Textures")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1337)

def tile_noise(freq, seed):
    """Tileable value noise via FFT-free periodic bilinear interpolation of a random lattice."""
    r = np.random.default_rng(seed)
    g = r.random((freq, freq))
    xs = np.linspace(0, freq, N, endpoint=False)
    x0 = np.floor(xs).astype(int) % freq
    x1 = (x0 + 1) % freq
    t = xs - np.floor(xs)
    t = t * t * (3 - 2 * t)
    a = g[x0][:, x0]; b = g[x0][:, x1]; c = g[x1][:, x0]; d = g[x1][:, x1]
    tx = t[None, :]; ty = t[:, None]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty

def fbm(base, octaves, seed):
    v = np.zeros((N, N)); amp = 1.0; tot = 0.0
    for o in range(octaves):
        v += amp * tile_noise(base * 2 ** o, seed + o * 17)
        tot += amp; amp *= 0.5
    return v / tot

def save(name, arr):
    arr = np.clip(arr, 0, 1)
    img = Image.fromarray((arr * 255).astype(np.uint8))
    img.save(os.path.join(OUT, name + ".png"))

def rgb(base, var, mod):
    base = np.array(base, float) / 255.0
    return np.clip(base[None, None, :] * (1 - var + var * 2 * mod[..., None]), 0, 1)

yy, xx = np.mgrid[0:N, 0:N]

# 1. Asphalt: dark grain + cracks + faint aggregate
n = fbm(4, 5, 1); fine = rng.random((N, N))
crack = np.abs(fbm(3, 4, 40) - 0.5) < 0.012
asph = rgb((58, 60, 66), 0.35, 0.6 * n + 0.4 * fine)
asph[crack] *= 0.45
save("T_Asphalt", asph)

# 2. Road with lane marks (center dashed line + edge lines) -- U along width, V along length
road = asph.copy()
edge = (xx < 10) | (xx > N - 11)
dash = (np.abs(xx - N // 2) < 4) & ((yy // 32) % 2 == 0)
road[edge] = road[edge] * 0.2 + np.array([0.92, 0.92, 0.9]) * 0.8
road[dash] = road[dash] * 0.2 + np.array([0.98, 0.8, 0.15]) * 0.8
save("T_Road", road)

# 3. Concrete tunnel wall: panels, seams, stains, dark band
n = fbm(3, 5, 7)
conc = rgb((150, 152, 150), 0.3, n)
seam = ((xx % 64) < 2) | ((yy % 64) < 2)
conc[seam] *= 0.55
stain = np.clip(fbm(2, 3, 90) - 0.5, 0, 1) * 1.5
conc *= (1 - stain[..., None] * 0.6)
conc[:24] *= 0.75  # lower grime band
save("T_Concrete", conc)

# 4. Grass
g1 = fbm(6, 5, 11); g2 = rng.random((N, N))
grass = np.stack([0.18 + 0.15 * g1 + 0.05 * g2, 0.42 + 0.3 * g1 + 0.08 * g2, 0.12 + 0.08 * g1], -1)
save("T_Grass", grass)

# 5. Sand / dirt
s1 = fbm(5, 5, 21)
ripple = 0.5 + 0.5 * np.sin((yy / N) * 2 * np.pi * 10 + s1 * 6)
sand = rgb((205, 170, 110), 0.25, 0.6 * s1 + 0.4 * ripple)
save("T_Sand", sand)

# 6. Carbon fiber weave
cell = 16
wx = ((xx // cell) + (yy // cell)) % 2
t = np.where(wx == 0, (xx % cell) / cell, (yy % cell) / cell)
carbon = 0.08 + 0.22 * np.abs(np.sin(t * np.pi)) + 0.03 * rng.random((N, N))
carbon = np.stack([carbon, carbon, carbon * 1.08], -1)
save("T_Carbon", carbon)

# 7. Curb: red/white stripes (V along length)
curb = np.where(((yy // 32) % 2 == 0)[..., None], np.array([0.85, 0.1, 0.1]), np.array([0.95, 0.95, 0.95]))
curb = curb * (0.9 + 0.1 * fbm(5, 3, 31))[..., None]
save("T_Curb", curb)

# 8. Metal grate / industrial panel with rivets
metal = rgb((110, 118, 128), 0.25, fbm(4, 4, 51))
rim = ((xx % 128) < 3) | ((yy % 128) < 3)
metal[rim] *= 0.5
for cx in (16, 112):
    for cy in (16, 112):
        for ox in (0, 128):
            for oy in (0, 128):
                d = (xx - (cx + ox)) ** 2 + (yy - (cy + oy)) ** 2
                metal[d < 20] = np.array([0.75, 0.78, 0.82])
slot = ((xx % 32) > 8) & ((xx % 32) < 24) & ((yy % 128) > 40) & ((yy % 128) < 88)
metal[slot] *= 0.25
save("T_Metal", metal)

# 9. Tunnel light strip (emissive-ish): bright center band
lt = np.zeros((N, N, 3)); band = np.exp(-((yy - N / 2) / 18.0) ** 2)
lt += band[..., None] * np.array([1.0, 0.95, 0.75]); lt += 0.04
save("T_LightStrip", lt)

# 9b. Checker (start/finish): 8x8 squares
chk = (((xx // 32) + (yy // 32)) % 2).astype(float)
chk = np.stack([0.05 + 0.9 * chk] * 3, -1)
save("T_Checker", chk)

# 10. Soft noise (for shader detail / dirt overlay)
save("T_Noise", np.stack([fbm(8, 5, 61)] * 3, -1))
print("textures ->", os.path.abspath(OUT))
