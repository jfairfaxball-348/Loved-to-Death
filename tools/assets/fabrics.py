"""Tileable fabric maps, made from noise with numpy.

Eight fabrics are packed into two sheets that Godot imports as texture arrays:
  fabric_albedo.png  rgb = colour variation (0.5 is neutral), a = roughness
  fabric_normal.png  tangent-space normal map
The slice order must match FABRICS in kit.py.
"""
import struct
import zlib

import numpy as np

N = 512
RNG = np.random.default_rng(20)


def write_png(path, img):
    img = np.clip(np.asarray(img) * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = img.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), img.reshape(h, w * c)], axis=1).tobytes()

    def chunk(tag, data):
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data))
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {1: 0, 3: 2, 4: 6}[c], 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b''))


def norm(a):
    return (a - a.min()) / max(1e-9, a.max() - a.min())


def blur(a, sigma):
    f = np.fft.fftfreq(N) * 2 * np.pi
    k = np.exp(-0.5 * sigma ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def band(lo, hi, seed=None):
    """Tileable noise with detail between two blur widths, in pixels."""
    a = (np.random.default_rng(seed) if seed is not None else RNG).normal(size=(N, N))
    return norm(blur(a, lo) - blur(a, hi))


def fibres(count, length, curl, seed, along=None, spread=3.14):
    """Short curved hairs, wrapped at the edges."""
    r = np.random.default_rng(seed)
    x, y = r.uniform(0, N, count), r.uniform(0, N, count)
    a = r.uniform(-spread, spread, count) if along is None else along + r.normal(0, spread, count)
    bend = r.normal(0, curl, count)
    lum = r.uniform(0.3, 1.0, count)
    out = np.zeros((N, N))
    for i in range(length):
        np.add.at(out, (y.astype(int) % N, x.astype(int) % N), lum * np.sin(np.pi * (i + 1) / (length + 1)))
        x += np.cos(a)
        y += np.sin(a)
        a += bend
    return norm(np.minimum(blur(out, 0.7), np.percentile(out, 99.5) + 1e-6))


def cells(count, seed):
    """Distance to the nearest of some scattered points, tileable."""
    r = np.random.default_rng(seed)
    p = r.uniform(0, N, (count, 2))
    p = np.concatenate([p + [dx * N, dy * N] for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    p = p[(p > -60).all(1) & (p < N + 60).all(1)]
    yy, xx = np.mgrid[0:N, 0:N]
    best = np.full((N, N), 1e9)
    for a, b in p:
        d = (xx - a) ** 2 + (yy - b) ** 2
        np.minimum(best, d, out=best)
    return np.sqrt(best)


def normal_map(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def tone(value, warm=0.0):
    """Grey variation with a slight warm or cool drift."""
    w = (band(20, 90, 77) - 0.5) * warm
    return np.dstack([value + w, value, value - w])


def felt():
    f = fibres(15000, 34, 0.035, 1) * 0.65 + band(1, 5, 2) * 0.35
    mottled = band(10, 60, 3)
    return tone(0.40 + 0.16 * f + 0.09 * (mottled - 0.5), 0.05), 0.90 + 0.08 * band(2, 9, 4), f, 2.6


def fleece():
    d = cells(900, 5)
    curl = np.clip(1 - (d / 15) ** 2, 0, 1)
    h = blur(curl * 0.7 + band(2, 7, 6) * 0.5 + fibres(7000, 18, 0.16, 7) * 0.35, 1.0)
    h = norm(h)
    return tone(0.34 + 0.25 * h, 0.05), 0.94 + 0.05 * h, h, 6.0


def corduroy():
    yy, xx = np.mgrid[0:N, 0:N]
    wob = (band(16, 70, 8) - 0.5) * 5
    rib = np.abs(np.sin(np.pi * (xx + wob) * 16 / N)) ** 0.55
    h = norm(rib + 0.16 * fibres(11000, 12, 0.03, 9, 0.0, 0.35))
    return tone(0.25 + 0.27 * h + 0.05 * (band(10, 50, 10) - 0.5), 0.03), 0.96 - 0.10 * h, h, 6.5


def velvet():
    nap = band(14, 80, 11)
    h = band(0.8, 2.5, 12) * 0.6 + fibres(15000, 9, 0.02, 13, 1.57, 0.25) * 0.4
    return tone(0.44 + 0.07 * h + 0.10 * (nap - 0.5), 0.02), 0.62 + 0.22 * nap, h, 1.1


def cardboard():
    yy, xx = np.mgrid[0:N, 0:N]
    flute = 0.5 + 0.5 * np.sin(2 * np.pi * yy * 20 / N + (band(20, 80, 14) - 0.5) * 1.5)
    pulp = fibres(9000, 16, 0.05, 15)
    stain = band(30, 120, 16)
    v = 0.44 + 0.05 * flute + 0.07 * (pulp - 0.5) + 0.16 * (stain - 0.5) - 0.22 * (cells(60, 17) < 1.6)
    return tone(v, 0.06), 0.86 + 0.1 * pulp, flute * 0.6 + pulp * 0.4, 1.6


def weave():
    yy, xx = np.mgrid[0:N, 0:N]
    k = 48
    u, w = xx * k / N, yy * k / N
    over = (np.floor(u) + np.floor(w)) % 2
    a = np.sin(np.pi * (u % 1)) ** 0.6 * (0.55 + 0.45 * np.sin(np.pi * (w % 1)))
    b = np.sin(np.pi * (w % 1)) ** 0.6 * (0.55 + 0.45 * np.sin(np.pi * (u % 1)))
    h = norm(np.where(over > 0, a, b) + 0.12 * band(1, 4, 18))
    return tone(0.36 + 0.20 * h, 0.02), 0.80 + 0.1 * h, h, 2.4


def smooth():
    m = band(12, 70, 19)
    return tone(0.49 + 0.03 * (m - 0.5), 0.01), 0.90 + 0.1 * m, m, 0.35


def stuffing():
    h = norm(band(7, 26, 21) * 0.75 + band(2, 8, 22) * 0.4 + fibres(12000, 26, 0.10, 23) * 0.35)
    return tone(0.42 + 0.12 * h, 0.03), np.full((N, N), 0.98), h, 5.0


ARRAY_IMPORT = '''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"
uid="{uid}"

[deps]

source_file="res://assets/textures/{name}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=4
slices/vertical=2
'''


# Fixed names, so that rebuilding leaves the project exactly as it was.
UIDS = {'fabric_albedo.png': 'uid://dhbsn7ef3dost', 'fabric_normal.png': 'uid://c87hv8473dlqg'}
NOISE_IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://bbvfe7t38hovp"

[deps]

source_file="res://assets/textures/noise.png"

[params]

compress/mode=0
mipmaps/generate=true
mipmaps/limit=-1
detect_3d/compress_to=0
'''


def build(folder):
    maps = [f() for f in (felt, fleece, corduroy, velvet, cardboard, weave, smooth, stuffing)]
    alb = [np.dstack([np.clip(a, 0, 1), np.clip(r, 0, 1)]) for a, r, _, _ in maps]
    nrm = [normal_map(h, s) for _, _, h, s in maps]
    for name, tiles in (('fabric_albedo.png', alb), ('fabric_normal.png', nrm)):
        sheet = np.concatenate([np.concatenate(tiles[r * 4:r * 4 + 4], axis=1) for r in range(2)], axis=0)
        write_png(f'{folder}/{name}', sheet)
        with open(f'{folder}/{name}.import', 'w', newline='\n') as f:
            f.write(ARRAY_IMPORT.format(name=name, uid=UIDS[name]))
        print('TEXTURE', name, sheet.shape, flush=True)
    # Soft noise used by fog cards, water, dissolve and flames.
    n = np.dstack([band(8, 60, 31), band(3, 20, 32), band(20, 120, 33), band(1, 6, 34)])
    write_png(f'{folder}/noise.png', n)
    # Several shaders read its blurred versions, which Godot only makes when asked.
    with open(f'{folder}/noise.png.import', 'w', newline='\n') as f:
        f.write(NOISE_IMPORT)
    print('TEXTURE noise.png', flush=True)
    yy, xx = np.mgrid[0:N, 0:N] / N
    x, z = (xx - 0.5) * 2, 1 - yy
    t = np.clip((z - 0.55) / 0.38, 0, 1)
    half = 0.62 * np.where(z < 0.55, 1, np.cos(np.arcsin(t)) ** 0.8)
    m = ((np.abs(x) < half) & (z > 0.06) & (z < 0.93)).astype(float)
    m *= (np.abs(np.abs(x) - 0.2) > 0.035) & (np.abs((z * 5.2) % 1 - 0.5) > 0.07)
    m = blur(m, 6) * (0.75 + 0.5 * band(20, 90, 41))
    write_png(f'{folder}/window_light.png', np.dstack([m * 0.62, m * 0.76, m, m]))
    r = np.sqrt((xx - 0.5) ** 2 + (yy - 0.5) ** 2) * 2
    g = np.clip(1 - r, 0, 1) ** 1.7
    write_png(f'{folder}/glow.png', np.dstack([g, g, g, g]))
    print('TEXTURE window_light.png glow.png', flush=True)
    n = 48
    yy, xx = np.mgrid[0:n * 4, 0:n * 4] / 4.0
    a, b = (xx + yy) / 2 ** 0.5, (xx - yy) / 2 ** 0.5
    width = np.interp(a, [3, 12, 40, 50, 56], [0.3, 2.2, 3.2, 4.4, 0.5])
    body = (np.abs(b) < width) & (a > 3) & (a < 56) & ~((np.abs(b) < 1.3) & (a > 43) & (a < 52))
    rim = (np.abs(b) < width + 1.8) & (a > 1) & (a < 58)
    thread = np.abs(b - 9 * np.sin((a - 46) * 0.16)) < 1.5
    thread &= (a > 46) & (a < 66)
    img = np.zeros((n * 4, n * 4, 4))
    img[rim] = (0.16, 0.07, 0.12, 1)
    img[thread] = (0.85, 0.20, 0.29, 1)
    shine = 0.80 + 0.2 * (b < 0)
    for c, k in enumerate((0.96, 0.93, 0.88)):
        img[..., c][body] = (k * shine)[body]
    img[body, 3] = 1
    img = img.reshape(n, 4, n, 4, 4).mean(axis=(1, 3))
    write_png(f'{folder}/cursor.png', img)
    print('TEXTURE cursor.png', flush=True)
    # The icon: a stitched felt heart.
    n = 256
    yy, xx = (np.mgrid[0:n * 2, 0:n * 2] / n - 1.0) * 1.12
    xx = np.abs(xx) / 1.02

    def heart(k):
        x, y = xx / k, -(yy + 0.06) / k
        return (x * x + y * y - 0.55) ** 3 - 1.9 * x * x * y ** 3
    cloth = 0.86 + 0.28 * (noise_small(n * 2, 5) - 0.5)
    img = np.zeros((n * 2, n * 2, 4))
    ang = np.arctan2(yy + 0.02, (np.mgrid[0:n * 2, 0:n * 2][1] / n - 1.0))
    dash = np.abs(((ang * 34 / (2 * np.pi)) % 1) - 0.5) < 0.30
    for k, c in ((1.10, (0.13, 0.05, 0.09)), (1.02, (0.70, 0.14, 0.22)), (0.80, (0.84, 0.20, 0.29))):
        m = heart(k) < 0
        for i in range(3):
            img[..., i][m] = (c[i] * cloth)[m]
        img[..., 3][m] = 1
    seam = (heart(0.94) < 0) & (heart(0.88) > 0) & dash
    for i, c in enumerate((0.95, 0.80, 0.50)):
        img[..., i][seam] = c
    img = img.reshape(n, 2, n, 2, 4).mean(axis=(1, 3))
    write_png(f'{folder}/icon.png', img)
    print('TEXTURE icon.png', flush=True)


def noise_small(n, seed):
    r = np.random.default_rng(seed).standard_normal((n, n))
    f = np.fft.fft2(r)
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n)))
    return norm(np.real(np.fft.ifft2(f * np.exp(-(k / 0.09) ** 2))))

