#!/usr/bin/env python3
"""Pembuat tekstur partikel dan ikon UI Auroborn (M23).

Hanya pustaka standar Python (tanpa Pillow/numpy, tanpa jaringan). Keluaran deterministik ke
assets/textures/{particles,icons}/*.png: putih di atas transparan, diwarnai di game lewat Color/ImageColor3.

Jalankan: python3 tools/textures/gen.py [nama ...]   (tanpa argumen = semua)
Daftar nama harus sama dengan `file` di src/shared/Data/Assets.luau (dijaga uji Lune).
"""

import math
import os
import struct
import sys
import zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures")
TAU = math.pi * 2

# ---------------------------------------------------------------- PNG


def write_png(path, size, alpha_fn):
    """alpha_fn(u, v) -> 0..1 dengan u, v dalam [-1, 1] (v positif = bawah gambar)."""
    w, h = size if isinstance(size, tuple) else (size, size)
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        v = (y + 0.5) / h * 2 - 1
        for x in range(w):
            u = (x + 0.5) / w * 2 - 1
            a = alpha_fn(u, v)
            a = 0 if a < 0 else 255 if a > 1 else int(a * 255 + 0.5)
            raw += bytes((255, 255, 255, a))

    def chunk(tag, data):
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


# ---------------------------------------------------------------- matematika


def clamp01(x):
    return 0.0 if x < 0 else 1.0 if x > 1 else x


def smooth(a, b, x):
    t = clamp01((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def hash2(ix, iy, seed=0):
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def vnoise(x, y, seed=0):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = hash2(ix, iy, seed), hash2(ix + 1, iy, seed)
    c, d = hash2(ix, iy + 1, seed), hash2(ix + 1, iy + 1, seed)
    return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy


def fbm(x, y, seed=0, octaves=4):
    total, amp, norm = 0.0, 0.5, 0.0
    for i in range(octaves):
        total += vnoise(x, y, seed + i) * amp
        norm += amp
        x, y, amp = x * 2.03, y * 2.03, amp * 0.5
    return total / norm


# SDF: negatif = di dalam bentuk. Satuan = koordinat [-1, 1].


def sd_circle(u, v, cx, cy, r):
    return math.hypot(u - cx, v - cy) - r


def sd_box(u, v, cx, cy, hx, hy, r=0.0):
    dx, dy = abs(u - cx) - hx + r, abs(v - cy) - hy + r
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - r


def sd_seg(u, v, ax, ay, bx, by, w):
    px, py, dx, dy = u - ax, v - ay, bx - ax, by - ay
    t = clamp01((px * dx + py * dy) / (dx * dx + dy * dy))
    return math.hypot(px - dx * t, py - dy * t) - w


def sd_poly(u, v, pts):
    d = (u - pts[0][0]) ** 2 + (v - pts[0][1]) ** 2
    sign = 1.0
    j = len(pts) - 1
    for i in range(len(pts)):
        ex, ey = pts[j][0] - pts[i][0], pts[j][1] - pts[i][1]
        wx, wy = u - pts[i][0], v - pts[i][1]
        t = clamp01((wx * ex + wy * ey) / (ex * ex + ey * ey))
        bx, by = wx - ex * t, wy - ey * t
        d = min(d, bx * bx + by * by)
        c1, c2, c3 = v >= pts[i][1], v < pts[j][1], ex * wy > ey * wx
        if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
            sign = -sign
        j = i
    return sign * math.sqrt(d)


def sd_ring(u, v, cx, cy, r, w):
    return abs(math.hypot(u - cx, v - cy) - r) - w


def star_pts(n, r_out, r_in, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = rot + i * math.pi / n
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def rot(u, v, a):
    c, s = math.cos(a), math.sin(a)
    return u * c + v * s, -u * s + v * c


def fill(d, px):
    """SDF -> alpha dengan anti-alias selebar satu piksel (px = lebar piksel dalam satuan SDF)."""
    return clamp01(0.5 - d / px)


# ---------------------------------------------------------------- partikel

PARTICLES = {}


def particle(name, size=256):
    def deco(fn):
        PARTICLES[name] = (size, fn)
        return fn

    return deco


@particle("soft_dot")
def _(u, v):
    return math.exp(-(u * u + v * v) * 4.5) * smooth(1.0, 0.8, math.hypot(u, v))


@particle("ring")
def _(u, v):
    d = abs(math.hypot(u, v) - 0.72)
    return math.exp(-(d * d) * 220) + 0.35 * math.exp(-(d * d) * 30)


@particle("ring_thin")
def _(u, v):
    d = abs(math.hypot(u, v) - 0.86)
    return math.exp(-(d * d) * 1400) + 0.2 * math.exp(-(d * d) * 90)


@particle("spark")
def _(u, v):
    r = math.hypot(u, v)
    cross = max(0.0, 1 - (abs(u) ** 0.42 + abs(v) ** 0.42) * 0.72)
    return clamp01(cross * 2.2 + math.exp(-r * r * 26)) * smooth(1.0, 0.7, r)


@particle("star")
def _(u, v):
    r = math.hypot(u, v)
    a, b = rot(u, v, math.pi / 4)
    c1 = max(0.0, 1 - (abs(u) ** 0.4 + abs(v) ** 0.4) * 0.7)
    c2 = max(0.0, 1 - (abs(a) ** 0.4 + abs(b) ** 0.4) * 0.95)
    return clamp01(c1 * 2 + c2 * 1.4 + math.exp(-r * r * 30)) * smooth(1.0, 0.7, r)


def petal_alpha(u, v):
    # Kelopak: ujung runcing di atas, pangkal membulat di bawah.
    t = (v + 0.9) / 1.8
    if t < 0 or t > 1:
        return 0.0
    half = 0.5 * math.sin(math.pi * t) ** 0.8 * (0.55 + 0.45 * t)
    edge = smooth(half, half - 0.12, abs(u))
    vein = 1 - 0.35 * math.exp(-(u * u) * 300)
    return edge * (0.55 + 0.45 * t) * vein


@particle("petal")
def _(u, v):
    return petal_alpha(u, v)


@particle("feather")
def _(u, v):
    t = (v + 0.95) / 1.9
    if t < 0 or t > 1:
        return 0.0
    half = 0.3 * math.sin(math.pi * t) ** 0.6
    barbs = 0.75 + 0.25 * math.sin((v + abs(u) * 1.4) * 60)
    shaft = math.exp(-(u * u) * 900)
    return clamp01(smooth(half, half - 0.06, abs(u)) * barbs * (0.5 + 0.5 * t) + shaft * 0.6 * smooth(0, 0.1, t))


@particle("mist")
def _(u, v):
    n = fbm(u * 2.2 + 5, v * 2.2 + 9, 3)
    return clamp01((n - 0.32) * 2.4) * smooth(1.0, 0.25, math.hypot(u, v)) * 0.9


def bolt_points(seed, steps=14, sway=0.33):
    pts, x = [], 0.0
    for i in range(steps + 1):
        t = i / steps
        if 0 < i < steps:
            x += (hash2(i, seed, 11) - 0.5) * sway
            x *= 0.85
        pts.append((x * (1 - abs(t - 0.5) * 0.6), -0.96 + 1.92 * t))
    return pts


def polyline_dist(u, v, pts):
    return min(sd_seg(u, v, pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], 0) for i in range(len(pts) - 1))


_BOLT_MAIN = bolt_points(4)
_BOLT_FORK = [(_BOLT_MAIN[6][0], _BOLT_MAIN[6][1]), (0.35, 0.2), (0.3, 0.45), (0.52, 0.7)]


@particle("bolt")
def _(u, v):
    d = polyline_dist(u, v, _BOLT_MAIN)
    f = polyline_dist(u, v, _BOLT_FORK)
    core = math.exp(-(d * d) * 2600) + 0.45 * math.exp(-(d * d) * 120)
    fork = 0.7 * math.exp(-(f * f) * 4200) + 0.25 * math.exp(-(f * f) * 200)
    return clamp01(core + fork) * smooth(1.0, 0.85, abs(v))


@particle("beam")
def _(u, v):
    # Untuk Beam/Trail: v = melintang lebar berkas. Garis-garis halus memberi kesan energi mengalir.
    streak = 0.7 + 0.3 * fbm(u * 1.5, v * 9, 21)
    return math.exp(-(v * v) * 5) * streak


@particle("chevron")
def _(u, v):
    # Panah petunjuk putus-putus (Beam, TextureMode Static): satu chevron "^" per ubin, sisanya kosong.
    # Sumbu tegak gambar berjalan sepanjang Beam (uji Studio), jadi ujung chevron menunjuk ke atas gambar.
    d = abs(-v - (0.4 - 0.75 * abs(u))) - 0.2
    return fill(max(d, abs(u) - 0.72), 2.0 / 256) * 0.95


@particle("crack")
def _(u, v):
    r = math.hypot(u, v)
    total = 0.0
    for k in range(7):
        ang = k * TAU / 7 + (hash2(k, 3, 5) - 0.5) * 0.5
        pts, px, py = [(0.0, 0.0)], 0.0, 0.0
        for i in range(1, 7):
            ang += (hash2(k, i, 8) - 0.5) * 0.7
            px, py = px + math.cos(ang) * 0.15, py + math.sin(ang) * 0.15
            pts.append((px, py))
        d = polyline_dist(u, v, pts)
        total += math.exp(-(d * d) * 3000) + 0.3 * math.exp(-(d * d) * 160)
    return clamp01(total) * smooth(0.95, 0.4, r)


def trigram_alpha(u, v, bits, px):
    # Tiga garis bagua mendatar; bit 0 = garis putus (yin).
    d = 9.0
    for i, bit in enumerate(bits):
        cy = (i - 1) * 0.07
        if bit:
            d = min(d, sd_box(u, v, 0, cy, 0.11, 0.02))
        else:
            d = min(d, sd_box(u, v, -0.068, cy, 0.042, 0.02), sd_box(u, v, 0.068, cy, 0.042, 0.02))
    return fill(d, px)


_BAGUA = [(1, 1, 1), (0, 1, 1), (1, 0, 1), (0, 0, 1), (1, 1, 0), (0, 1, 0), (1, 0, 0), (0, 0, 0)]


@particle("rune_ring", 512)
def _(u, v):
    px = 2 / 512
    r = math.hypot(u, v)
    a = fill(abs(r - 0.95) - 0.012, px) + fill(abs(r - 0.88) - 0.005, px)
    a += fill(abs(r - 0.58) - 0.008, px) + fill(abs(r - 0.52) - 0.004, px)
    for k in range(8):
        ru, rv = rot(u, v, k * TAU / 8)
        a += trigram_alpha(ru, rv + 0.735, _BAGUA[k], px)
        su, sv = rot(u, v, (k + 0.5) * TAU / 8)
        a += fill(sd_circle(su, sv, 0, -0.735, 0.022), px)
        a += fill(sd_seg(su, sv, 0, -0.6, 0, -0.86, 0.003), px)
    glow = 0.18 * math.exp(-((r - 0.9) ** 2) * 160)
    return clamp01(a + glow)


@particle("rune_core", 512)
def _(u, v):
    # Cakram dalam: taiji + bintang delapan, diputar berlawanan arah dengan rune_ring.
    px = 2 / 512
    r = math.hypot(u, v)
    a = fill(sd_ring(u, v, 0, 0, 0.93, 0.01), px)
    a += fill(abs(sd_poly(u, v, star_pts(8, 0.9, 0.62))) - 0.006, px)
    a += fill(abs(sd_poly(u, v, star_pts(4, 0.6, 0.26, 0))) - 0.005, px)
    yin = sd_circle(u, v, 0, 0, 0.3)
    half = u if v * v + u * u > 0 else 0
    s = max(yin, -half)
    s = min(s, sd_circle(u, v, 0, -0.15, 0.15))
    s = max(s, -sd_circle(u, v, 0, 0.15, 0.15))
    s = max(s, -sd_circle(u, v, 0, -0.15, 0.045))
    s = min(s, sd_circle(u, v, 0, 0.15, 0.045))
    a += fill(s, px) * 0.9 + fill(abs(yin) - 0.008, px)
    return clamp01(a) * smooth(1.0, 0.97, r)


@particle("lotus", 512)
def _(u, v):
    total = 0.0
    for ring, (n, scale, offset, twist) in enumerate([(12, 0.5, 0.48, 0), (8, 0.4, 0.3, TAU / 16), (6, 0.26, 0.15, 0)]):
        for k in range(n):
            ru, rv = rot(u, v, k * TAU / n + twist)
            total = max(total, petal_alpha(ru / scale, (rv + offset) / scale) * (0.6 + 0.2 * ring))
    return clamp01(total + math.exp(-(u * u + v * v) * 90))


@particle("sword")
def _(u, v):
    px = 2 / 256
    blade = sd_poly(u, v, [(0, -0.96), (0.085, -0.8), (0.07, 0.42), (-0.07, 0.42), (-0.085, -0.8)])
    guard = sd_box(u, v, 0, 0.46, 0.24, 0.035, 0.03)
    grip = sd_box(u, v, 0, 0.68, 0.035, 0.2, 0.02)
    pommel = sd_circle(u, v, 0, 0.9, 0.06)
    d = min(blade, guard, grip, pommel)
    ridge = 1 - 0.3 * math.exp(-(u * u) * 1500) * (1 if v < 0.42 else 0)
    return clamp01(fill(d, px) * ridge + 0.35 * math.exp(-max(d, 0) * 22))


def flame_frame(u, v, t):
    # Lidah api-roh: gumpalan noise yang naik; lebih sempit dan pudar ke atas.
    h = (1 - v) / 2
    width = 0.62 * (1 - h) ** 0.7 + 0.04
    n = fbm(u * 2.6, v * 2.2 + t * 2.4, 7)
    wob = (fbm(v * 1.8 + t * 1.7, t, 13) - 0.5) * 0.5 * h
    body = smooth(width, width * 0.25, abs(u - wob))
    return clamp01(body * (n * 1.9 - 0.35) * smooth(1.0, 0.55, h) * smooth(-0.02, 0.12, h) * 1.5)


@particle("flame_flip", 512)
def _(u, v):
    # Flipbook 4x4 (16 bingkai, urut baris): ParticleEmitter.FlipbookLayout = Grid4x4.
    gx, gy = (u + 1) * 2, (v + 1) * 2
    cx, cy = min(int(gx), 3), min(int(gy), 3)
    lu, lv = (gx - cx) * 2 - 1, (gy - cy) * 2 - 1
    edge = smooth(1.0, 0.86, max(abs(lu), abs(lv)))
    return flame_frame(lu, lv, (cy * 4 + cx) / 16.0) * edge


# ---------------------------------------------------------------- ikon UI

ICONS = {}
ICON_SIZE = 128
IPX = 2 / ICON_SIZE


def icon(name):
    def deco(fn):
        ICONS[name] = fn
        return fn

    return deco


def sub(a, b):
    return max(a, -b)


@icon("bag")
def _(u, v):
    body = sd_box(u, v, 0, 0.2, 0.62, 0.52, 0.2)
    handle = max(sd_ring(u, v, 0, -0.32, 0.3, 0.07), v + 0.3)
    clasp = sd_box(u, v, 0, 0.02, 0.14, 0.1, 0.05)
    return min(sub(body, clasp), handle, sd_box(u, v, 0, 0.02, 0.06, 0.04, 0.02))


@icon("quests")
def _(u, v):
    page = sd_box(u, v, 0, 0, 0.5, 0.66, 0.06)
    lines = min(
        sd_box(u, v, 0, -0.3, 0.32, 0.05, 0.04),
        sd_box(u, v, 0, -0.02, 0.32, 0.05, 0.04),
        sd_box(u, v, -0.1, 0.26, 0.22, 0.05, 0.04),
    )
    rolls = min(sd_box(u, v, 0, -0.72, 0.62, 0.1, 0.1), sd_box(u, v, 0, 0.72, 0.62, 0.1, 0.1))
    return min(sub(page, lines), rolls)


@icon("store")
def _(u, v):
    awning = sd_poly(u, v, [(-0.8, -0.2), (-0.6, -0.72), (0.6, -0.72), (0.8, -0.2)])
    scallop = min(sd_circle(u, v, x, -0.2, 0.2) for x in (-0.6, -0.2, 0.2, 0.6))
    walls = sd_box(u, v, 0, 0.3, 0.62, 0.42, 0.04)
    door = sd_box(u, v, 0.22, 0.42, 0.16, 0.3, 0.03)
    window = sd_box(u, v, -0.26, 0.26, 0.18, 0.16, 0.03)
    return min(awning, max(scallop, -(v + 0.2)), sub(sub(walls, door), window))


@icon("ranking")
def _(u, v):
    crown = sd_poly(u, v, [(-0.74, 0.34), (-0.8, -0.44), (-0.38, -0.02), (0, -0.66), (0.38, -0.02), (0.8, -0.44), (0.74, 0.34)])
    base = sd_box(u, v, 0, 0.54, 0.72, 0.1, 0.05)
    gems = min(sd_circle(u, v, 0, -0.72, 0.1), sd_circle(u, v, -0.8, -0.5, 0.09), sd_circle(u, v, 0.8, -0.5, 0.09))
    return min(crown - 0.03, base, gems)


@icon("realm")
def _(u, v):
    arch = max(sd_ring(u, v, 0, 0, 0.62, 0.1), v - 0.05)
    legs = min(sd_box(u, v, -0.62, 0.38, 0.1, 0.36, 0.03), sd_box(u, v, 0.62, 0.38, 0.1, 0.36, 0.03))
    swirl = max(sd_ring(u, v, 0, 0.12, 0.28, 0.06), -sd_box(u, v, 0.3, 0.3, 0.2, 0.2))
    return min(arch, legs, swirl, sd_circle(u, v, 0, 0.12, 0.09), sd_box(u, v, 0, 0.78, 0.82, 0.07, 0.04))


@icon("season")
def _(u, v):
    return sd_poly(u, v, star_pts(5, 0.86, 0.38)) - 0.04


@icon("elder")
def _(u, v):
    shield = sd_poly(u, v, [(-0.66, -0.66), (0.66, -0.66), (0.66, 0.1), (0, 0.84), (-0.66, 0.1)]) - 0.05
    return sub(shield, sd_poly(u, v - 0.02, star_pts(4, 0.4, 0.13)))


@icon("train")
def _(u, v):
    return sd_poly(u, v, [(0.2, -0.88), (-0.5, 0.1), (-0.06, 0.1), (-0.24, 0.88), (0.52, -0.2), (0.06, -0.2)]) - 0.03


@icon("album")
def _(u, v):
    cover = sd_box(u, v, 0, 0, 0.6, 0.74, 0.08)
    spine = sd_box(u, v, -0.38, 0, 0.03, 0.74)
    mark = sd_poly(u, v, [(0.12, -0.74), (0.4, -0.74), (0.4, -0.1), (0.26, -0.26), (0.12, -0.1)])
    return sub(sub(cover, spine), mark)


@icon("settings")
def _(u, v):
    d = sd_circle(u, v, 0, 0, 0.56)
    for k in range(8):
        ru, rv = rot(u, v, k * TAU / 8)
        d = min(d, sd_box(ru, rv, 0, -0.66, 0.13, 0.18, 0.04))
    return sub(d, sd_circle(u, v, 0, 0, 0.24))


@icon("stone")
def _(u, v):
    gem = sd_poly(u, v, [(0, -0.86), (0.62, -0.2), (0, 0.86), (-0.62, -0.2)]) - 0.03
    facet = min(
        sd_seg(u, v, -0.62, -0.2, 0.62, -0.2, 0.025),
        sd_seg(u, v, 0, -0.86, -0.22, -0.2, 0.02),
        sd_seg(u, v, 0, -0.86, 0.22, -0.2, 0.02),
        sd_seg(u, v, -0.22, -0.2, 0, 0.86, 0.02),
        sd_seg(u, v, 0.22, -0.2, 0, 0.86, 0.02),
    )
    return sub(gem, facet)


@icon("token")
def _(u, v):
    coin = sd_circle(u, v, 0, 0, 0.8)
    return sub(sub(coin, sd_ring(u, v, 0, 0, 0.62, 0.04)), sd_box(u, v, 0, 0, 0.2, 0.2, 0.03))


@icon("merit")
def _(u, v):
    flame = sd_poly(u, v, [(0, -0.9), (0.34, -0.3), (0.56, 0.1), (0.46, 0.56), (0, 0.84), (-0.46, 0.56), (-0.56, 0.1), (-0.22, -0.2)]) - 0.06
    return sub(flame, sd_circle(u, v, 0, 0.34, 0.22))


@icon("meditate")
def _(u, v):
    head = sd_circle(u, v, 0, -0.6, 0.2)
    torso = sd_poly(u, v, [(-0.26, -0.3), (0.26, -0.3), (0.36, 0.3), (-0.36, 0.3)]) - 0.06
    legs = sd_box(u, v, 0, 0.5, 0.74, 0.16, 0.16)
    return min(head, torso, legs)


@icon("fly")
def _(u, v):
    ru, rv = rot(u, v, math.pi / 4)
    blade = sd_poly(ru, rv, [(0, -1.1), (0.11, -0.9), (0.09, 0.3), (-0.09, 0.3), (-0.11, -0.9)])
    guard = sd_box(ru, rv, 0, 0.36, 0.3, 0.05, 0.04)
    grip = sd_box(ru, rv, 0, 0.62, 0.05, 0.22, 0.03)
    return min(blade, guard, grip, sd_circle(ru, rv, 0, 0.9, 0.09))


@icon("harvest")
def _(u, v):
    ru, rv = rot(u, v, -math.pi / 4)
    leaf = max(sd_circle(ru, rv, -0.46, 0, 0.9), sd_circle(ru, rv, 0.46, 0, 0.9))
    vein = sd_seg(ru, rv, 0, -0.66, 0, 0.9, 0.035)
    return min(sub(leaf, vein), sd_seg(ru, rv, 0, 0.66, 0, 1.05, 0.045))


@icon("qi")
def _(u, v):
    # Tiga koma berputar (tomoe): kepala bulat + ekor busur yang meruncing.
    ang = math.atan2(v, u)
    r = math.hypot(u, v)
    d = 9.0
    for k in range(3):
        a0 = k * TAU / 3
        d = min(d, sd_circle(u, v, math.cos(a0) * 0.46, math.sin(a0) * 0.46, 0.25))
        da = (ang - a0) % TAU
        if da < 1.9:
            d = min(d, abs(r - 0.66) - 0.13 * (1 - da / 1.9))
    return d


@icon("lock")
def _(u, v):
    body = sd_box(u, v, 0, 0.3, 0.52, 0.42, 0.1)
    shackle = max(sd_ring(u, v, 0, -0.2, 0.32, 0.08), v + 0.12)
    sides = min(sd_box(u, v, -0.32, -0.12, 0.08, 0.1), sd_box(u, v, 0.32, -0.12, 0.08, 0.1))
    hole = min(sd_circle(u, v, 0, 0.22, 0.1), sd_box(u, v, 0, 0.4, 0.04, 0.12))
    return min(sub(body, hole), shackle, sides)


@icon("check")
def _(u, v):
    return min(sd_seg(u, v, -0.6, 0.05, -0.18, 0.5, 0.11), sd_seg(u, v, -0.18, 0.5, 0.62, -0.46, 0.11))


@icon("close")
def _(u, v):
    return min(sd_seg(u, v, -0.52, -0.52, 0.52, 0.52, 0.11), sd_seg(u, v, -0.52, 0.52, 0.52, -0.52, 0.11))


@icon("plus")
def _(u, v):
    return min(sd_box(u, v, 0, 0, 0.62, 0.12, 0.08), sd_box(u, v, 0, 0, 0.12, 0.62, 0.08))


@icon("clock")
def _(u, v):
    hands = min(sd_seg(u, v, 0, 0, 0, -0.44, 0.06), sd_seg(u, v, 0, 0, 0.3, 0.16, 0.06))
    return min(sd_ring(u, v, 0, 0, 0.72, 0.09), hands)


@icon("gift")
def _(u, v):
    box = sd_box(u, v, 0, 0.36, 0.6, 0.42, 0.05)
    lid = sd_box(u, v, 0, -0.2, 0.7, 0.13, 0.05)
    ribbon = sd_box(u, v, 0, 0.2, 0.09, 0.62)
    bow = min(sd_ring(u, v, -0.22, -0.52, 0.17, 0.06), sd_ring(u, v, 0.22, -0.52, 0.17, 0.06))
    return min(sub(min(box, lid), ribbon), bow)


@icon("egg")
def _(u, v):
    # Telur: elips yang menyempit ke atas (nilai ~SDF, cukup untuk tepi halus).
    return (math.hypot(u / (0.62 + 0.12 * v), (v - 0.06) / 0.84) - 1) * 0.6


@icon("furnace")
def _(u, v):
    pot = sd_circle(u, v, 0, 0.12, 0.6)
    lid = sd_box(u, v, 0, -0.5, 0.5, 0.08, 0.05)
    knob = sd_circle(u, v, 0, -0.68, 0.1)
    legs = min(sd_seg(u, v, -0.36, 0.6, -0.5, 0.9, 0.07), sd_seg(u, v, 0.36, 0.6, 0.5, 0.9, 0.07))
    fire = sd_poly(u, v, [(0, -0.16), (0.2, 0.2), (0, 0.42), (-0.2, 0.2)])
    return min(sub(max(pot, -(v + 0.42)), fire), lid, knob, legs)


def make_emblem(tier):
    # Lambang tier: cincin + bintang (titik bertambah per tier) + inti; tier tinggi dapat cincin kedua.
    n = tier + 2

    def fn(u, v):
        d = sd_ring(u, v, 0, 0, 0.88, 0.05)
        d = min(d, sd_poly(u, v, star_pts(n, 0.74, 0.74 * (0.36 + 0.03 * tier))) - 0.01)
        d = sub(d, sd_circle(u, v, 0, 0, 0.2))
        d = min(d, sd_circle(u, v, 0, 0, 0.1))
        if tier >= 5:
            d = min(d, sd_ring(u, v, 0, 0, 0.98, 0.012))
        return d

    return fn


for _tier in range(1, 9):
    ICONS[f"tier_{_tier}"] = make_emblem(_tier)


# ---------------------------------------------------------------- utama


def main(argv):
    wanted = set(argv)
    count = 0
    for name, (size, fn) in PARTICLES.items():
        if wanted and name not in wanted:
            continue
        write_png(os.path.join(ROOT, "particles", name + ".png"), size, fn)
        count += 1
    for name, fn in ICONS.items():
        if wanted and name not in wanted:
            continue
        write_png(os.path.join(ROOT, "icons", name + ".png"), ICON_SIZE, lambda u, v, fn=fn: fill(fn(u, v), IPX))
        count += 1
    print(f"{count} tekstur ditulis ke {os.path.normpath(ROOT)}")
    return 0 if count else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
