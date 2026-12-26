"""Draws the pictures of clouds, fog, sunbeams, the moon and what the weather leaves on the digits in Shared/Sky.xcassets. Needs numpy.
Nothing is taken from elsewhere: all of it is noise and light, the same at each run."""
import json, os, struct, sys, zlib
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else "Shared/Sky.xcassets"


def png(path, rgba):
    a = np.clip(rgba * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w = a.shape[:2]
    # the "up" filter: smooth pictures pack far better with it
    up = np.diff(np.vstack([np.zeros((1, w, 4), np.uint8), a]).astype(np.int16), axis=0).astype(np.uint8)
    raw = b"".join(b"\x02" + up[y].tobytes() for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def save(name, rgba):
    d = os.path.join(OUT, name + ".imageset")
    os.makedirs(d, exist_ok=True)
    png(os.path.join(d, name + ".png"), rgba)
    info = {"author": "xcode", "version": 1}
    with open(os.path.join(d, "Contents.json"), "w", newline="\n") as f:
        json.dump({"images": [{"filename": name + ".png", "idiom": "universal"}], "info": info}, f, indent=2)
    with open(os.path.join(OUT, "Contents.json"), "w", newline="\n") as f:
        json.dump({"info": info}, f, indent=2)


def noise(h, w, seed, beta=1.7, stretch=1.0, low=1.0):
    """Cloudy noise, 0 on average and 1 wide. It joins at the edges. `stretch` > 1 draws it out sideways."""
    r = np.random.default_rng(seed)
    fy, fx = np.fft.fftfreq(h)[:, None] * h, np.fft.fftfreq(w)[None, :] * w * h / w
    k = np.sqrt(fy ** 2 + (fx * stretch) ** 2)
    k[0, 0] = 1
    amp = np.where(k < low, 0, k ** -beta)
    amp[0, 0] = 0
    n = np.fft.ifft2(np.fft.fft2(r.standard_normal((h, w))) * amp).real
    return n / n.std()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, sigma):
    """Around the edges it wraps, so the picture must be empty there."""
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.fftfreq(a.shape[1])[None, :]
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * sigma) ** 2 * (fx ** 2 + fy ** 2))).real


def white(alpha, tone=1.0):
    out = np.ones(alpha.shape + (4,))
    out[..., :3] *= np.asarray(tone)[..., None] if np.ndim(tone) else tone
    out[..., 3] = alpha
    return out


def cumulus(w, h, balls, seed, edge=0.35, rough=0.2, soft=0.007):
    """A cloud: a soft heap of balls that noise eats into. It is dark where there is much cloud between it and the light above."""
    y, x = np.mgrid[0:h, 0:w] / h
    x = x + 0.03 * noise(h, w, seed + 5, 2.2, low=2)
    y = y + 0.02 * noise(h, w, seed + 6, 2.2, low=2)
    heap = np.zeros((h, w))
    for cx, cy, r in balls:
        d2 = ((x - cx) ** 2 + (y - cy) ** 2) / r ** 2
        heap = np.maximum(heap, np.sqrt(np.clip(1.25 - d2, 0, None)))
    base = max(cy + r * 0.6 for _, cy, r in balls)
    puffs = np.abs(noise(h, w, seed, 1.7, low=3))  # folds: round billows with creases between them
    d = heap - 0.45 + rough * (0.75 - puffs) + 0.06 * noise(h, w, seed + 1, 1.5, low=8)
    d = d - 3.2 * smooth(base - 0.14, base + 0.12, y)
    alpha = np.clip(blur(smooth(0, edge, d) * smooth(0, 0.06, heap), h * soft), 0, 1)
    # how much cloud the light has passed, coming from above and a little from the left
    full, past = np.clip(d, 0, 0.8), np.zeros((h, w))
    n = 26
    for k in range(1, n + 1):
        dy, dx = int(k * h * 0.013), int(k * h * 0.006)
        past += np.pad(full, ((dy, 0), (dx, 0)))[:h, :w]
    past = blur(past / n, h * 0.03)
    # each billow is bright on its upper left side
    b = blur(d, h * 0.022)
    side = np.roll(b, (int(h * 0.03), int(h * 0.018)), (0, 1)) - b
    crease = np.clip(side * 0.55, -0.1, 0.16) * smooth(0.0, 0.3, d)
    tone = np.clip(1.0 - 0.52 * smooth(0.08, 0.95, past) - crease - 0.02, 0.45, 1)
    out = white(alpha, tone)
    # shadows are a little blue
    out[..., 0] = np.clip(tone - (1 - tone) * 0.22, 0, 1)
    out[..., 1] = np.clip(tone - (1 - tone) * 0.06, 0, 1)
    out[..., 2] = np.clip(tone + (1 - tone) * 0.16, 0, 1)
    return out


def both(v):
    """Above 0 white, below 0 dark; how much of it is in the alpha."""
    out = np.ones(v.shape + (4,))
    out[v < 0, :3] = (0.05, 0.08, 0.14)
    out[..., 3] = np.abs(v)
    return out


# the cloud of the small picture, and 2 for the ground
save("cumulus", cumulus(420, 280, [(0.34, 0.62, 0.21), (0.55, 0.45, 0.27), (0.8, 0.42, 0.23), (1.02, 0.56, 0.22), (1.18, 0.68, 0.15), (0.68, 0.64, 0.24), (0.9, 0.68, 0.2), (0.22, 0.72, 0.12)], 4, edge=0.22, rough=0.12))
save("cumulus2", cumulus(640, 300, [(0.3, 0.7, 0.16), (0.5, 0.58, 0.22), (0.76, 0.46, 0.27), (1.02, 0.5, 0.24), (1.26, 0.6, 0.22), (1.5, 0.66, 0.18), (1.72, 0.74, 0.13), (0.88, 0.7, 0.2), (1.38, 0.74, 0.16), (0.62, 0.74, 0.16)], 21))

# a closed sheet of clouds: billows, light on one side of each
h, w = 400, 900
n = noise(h, w, 31, 1.75, stretch=1.5, low=1.5)
lit = np.roll(n, (5, 7), (0, 1)) - n
v = 0.1 * n + 0.5 * lit / lit.std() * 0.1
save("overcast", both(np.clip(v, -0.45, 0.45)))

# fog: long pale banks
n = noise(300, 800, 47, 2.1, stretch=3.6, low=1.0)
save("fog", white(0.62 * smooth(-1.3, 2.1, n)))

# sunbeams from the middle: soft, of uneven width, gone at the edge
s = 640
y, x = (np.mgrid[0:s, 0:s] - s / 2 + 0.5) / (s / 2)
r, a = np.hypot(x, y), np.arctan2(y, x)
g = np.random.default_rng(12)
ring = np.zeros(4096)
t = np.linspace(-np.pi, np.pi, 4096, endpoint=False)
for k in range(2, 22):
    ring += g.standard_normal() * k ** -0.7 * np.cos(k * t + g.uniform(0, 2 * np.pi))
ring = smooth(-0.9, 2.6, ring / ring.std())
beam = np.interp(a, t, ring, period=2 * np.pi)
# right below the sun stand the temperature and the words
beam *= 1 - 0.75 * np.exp(-((a - np.pi / 2) / 0.42) ** 4)
fall = np.clip(1 - r, 0, 1) ** 1.7 * smooth(0.0, 0.1, r)
save("beams", white(beam * fall))

# the moon: seas where the noise is low, craters with bright rims, darker towards the edge
s = 240
y, x = (np.mgrid[0:s, 0:s] - s / 2 + 0.5) / (s / 2)
r = np.hypot(x, y)
z = np.sqrt(np.clip(1 - r ** 2, 0, 1))
sea = noise(s, s, 8, 2.0, low=1.5) + 1.3 * np.exp(-((x + 0.3) ** 2 + (y + 0.3) ** 2) / 0.12) + 0.9 * np.exp(-((x - 0.35) ** 2 + (y + 0.2) ** 2) / 0.06) - 1.2 * smooth(0.2, 0.9, y)
tone = 0.95 - 0.3 * smooth(0.0, 1.5, sea) + 0.035 * noise(s, s, 9, 1.0, low=6)
g = np.random.default_rng(5)
for i in range(46):
    q, f = 0.8 * np.sqrt(g.uniform()), g.uniform(0, 2 * np.pi)
    cx, cy, c = q * np.cos(f), q * np.sin(f), 0.022 + 0.06 * g.uniform() ** 3
    d = np.hypot(x - cx, y - cy) / c
    tone += -0.1 * (1 - smooth(0.5, 0.95, d)) + 0.09 * np.exp(-((d - 1.05) / 0.22) ** 2)
# one young crater with rays
d, f = np.hypot(x + 0.08, y - 0.62), np.arctan2(y - 0.62, x + 0.08)
tone += 0.16 * np.exp(-d / 0.16) * (0.6 + 0.4 * np.cos(9 * f))
tone = np.clip(tone, 0, 1) * (0.72 + 0.28 * z ** 0.6)
out = np.stack([tone * 1.0, tone * 0.965, tone * 0.87, 1 - smooth(0.975, 1.0, r)], -1)
save("moon", out)


# ---- What the weather leaves on the digits. The widget cuts these out in the shape of the digits.
# White shows on white digits only over a tint, so each has a pale blue ground of its own.
W, H = 720, 390
Y, X = np.mgrid[0:H, 0:W].astype(float)


def over(below, colour, alpha):
    """Lays a colour over a picture."""
    a, b = np.clip(alpha, 0, 1), below[..., 3]
    out = a + b * (1 - a)
    c = (np.asarray(colour) * a[..., None] + below[..., :3] * (b * (1 - a))[..., None]) / np.maximum(out, 1e-6)[..., None]
    return np.dstack([c, out])


def tint(colour, alpha):
    out = np.zeros((H, W, 4))
    out[..., :3], out[..., 3] = colour, alpha
    return out


def strokes(lines):
    """Lines (x0, y0, x1, y1, half width, strength), soft at the edges and thinner towards their ends."""
    a = np.zeros((H, W))
    for x0, y0, x1, y1, q, v in lines:
        l, t = int(max(0, min(x0, x1) - q - 2)), int(max(0, min(y0, y1) - q - 2))
        r, b = int(min(W, max(x0, x1) + q + 3)), int(min(H, max(y0, y1) + q + 3))
        if l >= r or t >= b:
            continue
        x, y = X[t:b, l:r], Y[t:b, l:r]
        dx, dy = x1 - x0, y1 - y0
        k = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
        d = np.hypot(x - x0 - k * dx, y - y0 - k * dy)
        a[t:b, l:r] = np.maximum(a[t:b, l:r], v * np.clip(q * (1 - 0.65 * k) + 0.6 - d, 0, 1))
    return a


def ferns(seed, count):
    """Frost flowers: bent stems with side branches at 60 degrees, and small ones on those."""
    g, lines = np.random.default_rng(seed), []

    def grow(x, y, f, length, q, depth):
        n = max(3, int(length / 7))
        bend = g.normal(0, 0.06)
        for i in range(n):
            f += bend
            x2, y2 = x + 7 * np.cos(f), y + 7 * np.sin(f)
            lines.append((x, y, x2, y2, q * (1 - 0.6 * i / n), 1 - 0.35 * i / n))
            if depth and i and g.uniform() < 0.85:
                for side in (-1, 1):
                    grow(x2, y2, f + side * g.uniform(0.7, 1.15), length * (0.42 if depth == 2 else 0.34) * (1 - 0.8 * i / n) * g.uniform(0.35, 1.5), q * 0.62, depth - 1)
            x, y = x2, y2

    for i in range(count):
        grow((i % 8 + g.uniform()) * W / 8, (i // 8 + g.uniform()) * H / max(1, count // 8), g.uniform(0, 2 * np.pi), g.uniform(60, 125), 1.7, 2)
    return strokes(lines)


# rime: feathers of ice
n = noise(H, W, 61, 1.6, low=2)
p = tint((0.50, 0.70, 0.90), 0.46 + 0.07 * n)
p = over(p, (1, 1, 1), 0.95 * ferns(3, 32) * (0.55 + 0.45 * smooth(-0.8, 0.8, noise(H, W, 62, 1.8, low=2))))
grain = np.random.default_rng(4).uniform(size=(H, W))
p = over(p, (1, 1, 1), 0.55 * blur((grain > 0.985).astype(float), 0.8) * 3)
save("frost", p)

# solid ice: light and dark facets, cracks between them, bubbles
g = np.random.default_rng(14)
px, py = g.uniform(0, W, 58), g.uniform(0, H, 58)
wx, wy = X + 9 * noise(H, W, 71, 1.8, low=3), Y + 9 * noise(H, W, 72, 1.8, low=3)
d = np.stack([np.hypot(wx - a, wy - b) for a, b in zip(px, py)])
o = np.argsort(d, axis=0)[:2]
near = np.take_along_axis(d, o, 0)
gap = near[1] - near[0]
facet = g.uniform(-1, 1, 58)[o[0]]
sheen = noise(H, W, 73, 2.0, stretch=0.6, low=2)
p = tint((0.36, 0.64, 0.90), 0.52 + 0.1 * facet + 0.05 * sheen)
p = over(p, (1, 1, 1), 0.5 * smooth(0.5, 1.7, sheen) + 0.16 * np.clip(facet, 0, 1))
p = over(p, (0.16, 0.40, 0.68), 0.42 * np.exp(-((gap - 4) / 3) ** 2))
p = over(p, (1, 1, 1), 0.95 * np.exp(-(gap / 2.3) ** 2) * (0.45 + 0.55 * smooth(-0.8, 0.6, noise(H, W, 74, 1.6, low=3))))
for i in range(70):
    x, y, q = g.uniform(0, W), g.uniform(0, H), 1.5 + 4 * g.uniform() ** 3
    r = np.hypot(X - x, Y - y)
    p = over(p, (1, 1, 1), 0.7 * np.exp(-((r - q) / 0.9) ** 2))
save("ice", p)

# wet: beads that stand on the digits, each with a shadow, a dark upper side, a bright lower side and a spark
g = np.random.default_rng(22)
p = tint((0.55, 0.70, 0.84), 0.24 + 0.05 * noise(H, W, 81, 2.0, low=2))
beads = []
for i in range(5000):
    q = 3.2 + 11 * g.uniform() ** 4
    x, y = g.uniform(0, W), g.uniform(0, H)
    if all((x - a) ** 2 + (y - b) ** 2 > (q + c + 1.6) ** 2 for a, b, c in beads):
        beads.append((x, y, q))
    if len(beads) > 620:
        break
for x, y, q in beads:
    m = int(q * 1.8 + 4)
    l, t, r, b = max(0, int(x) - m), max(0, int(y) - m), min(W, int(x) + m), min(H, int(y) + m)
    u, v = (X[t:b, l:r] - x) / q, (Y[t:b, l:r] - y) / q
    u = u * (1 + 0.16 * np.clip(-v, 0, 1))  # narrower at the top
    d, part = np.hypot(u, v), p[t:b, l:r]
    inside = np.clip((1 - d) * q + 0.5, 0, 1)
    part = over(part, (0.10, 0.22, 0.38), 0.42 * np.clip(1.35 - np.hypot(u - 0.12, v - 0.28), 0, 1) * (1 - inside))
    part = over(part, (0.34, 0.52, 0.70), inside * (0.72 - 0.5 * smooth(-0.8, 0.7, v)))
    part = over(part, (1, 1, 1), inside * 0.9 * smooth(0.1, 0.9, v) * smooth(1.05, 0.55, d))
    part = over(part, (0.12, 0.26, 0.44), 0.5 * np.exp(-((d - 0.96) * q / 0.9) ** 2))
    part = over(part, (1, 1, 1), np.clip(1.5 - np.hypot(u + 0.32, v + 0.42) * 4.2, 0, 1))
    p[t:b, l:r] = part
save("wet", p)

# snow that has blown onto the digits: flakes and small heaps
n = noise(H, W, 91, 1.7, low=5)
p = tint((0.44, 0.62, 0.86), 0.36 + 0.05 * noise(H, W, 92, 2.0, low=2))
fine = blur((np.random.default_rng(6).uniform(size=(H, W)) > 0.965).astype(float), 1.1)
p = over(p, (0.30, 0.46, 0.72), 0.22 * smooth(0.7, 1.5, np.roll(n, 4, 0)))
p = over(p, (1, 1, 1), 0.9 * smooth(0.7, 1.5, n) + 0.9 * smooth(0.06, 0.3, fine))
save("rime", p)
print({f[:-9]: os.path.getsize(os.path.join(OUT, f, f[:-9] + ".png")) for f in sorted(os.listdir(OUT)) if f.endswith(".imageset")})
