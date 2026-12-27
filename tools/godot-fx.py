#!/usr/bin/env python3
"""Effekt rasmlari: data/fx.png (olov, tutun, chang, chaqnash) va data/crater.png (portlash chuquri, yer osti tuynugi).
Hammasi piksel-art: har o'lcham alohida chizilgan, o'yinda cho'zilmaydi va aylantirilmaydi (WorldView._spr, _pit).
Ishga tushirish: python3 tools/godot-fx.py [ko'rish.png]. Joylashuvi sprites.gd dagi FX_* va PIT_* bilan bir xil bo'lsin."""
import os, sys
import numpy as np
from PIL import Image

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'data')
SIZES = [6, 7, 9, 11, 13, 16, 19, 23, 28, 34, 41, 49, 59, 71, 86]
GROUPS, VARS, LEVELS, COLS = ['fire', 'smoke', 'puff', 'flash'], 4, 3, 16
RADII, PITS, SUNS, BIG = [5, 7, 10, 14, 19, 26, 35, 48, 66, 90, 128], 4, 2, 35   # BIG dan kattasi: 2 xil, tuynuksiz
rgb = lambda s: np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in s.split()], float)
TONES = {'fire': rgb('3a1712 7e2417 c4441a ee7d22 ffb93c ffe885 fffbe0'), 'smoke': rgb('17161a 252429 35343a 48474c 5e5c5f 767371'),
         'puff': rgb('6f6250 8d7d66 ab9a80 c8b99e e0d5bf f2ebdd'), 'flash': rgb('d9791f ffb93c ffe27a fff6c8 ffffff')}
SOIL = rgb('0c0806 1a110b 2c1e14 432f1f 5c4229 775737 947048 b28c5f cfae80')


def lattice(seed, n=64):
    return np.random.default_rng(seed).random((n, n))


def noise(g, x, y):
    """Silliq shovqin (panjara g), x va y istalgan massiv"""
    n = len(g); i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - i, y - j; u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = lambda p, q: g[(j + q) % n, (i + p) % n]
    return (a(0, 0) * (1 - u) + a(1, 0) * u) * (1 - v) + (a(0, 1) * (1 - u) + a(1, 1) * u) * v


def pick(tones, k, x, y):
    """Rang pog'onasi; chegarasida 2 pikselli tartibli aralashma"""
    k = np.clip(k, 0, 1) * (len(tones) - 1); d = np.where((x + y) % 2, 0.62, 0.38)
    return tones[np.clip(np.floor(k + d), 0, len(tones) - 1).astype(int)]


def cloud(group, v, level, s):
    """To'planib turgan sharlar: bitta v hamma o'lchamda bir xil shaklda (kattalashganda sakramaydi)"""
    r = np.random.default_rng([v, len(group)]); Y, X = np.mgrid[0:s, 0:s]; px, py = (X + 0.5) / s * 2 - 1, (Y + 0.5) / s * 2 - 1
    if group == 'flash':
        a, d = np.arctan2(py, px), np.hypot(px, py); n = 5 + v; ray = np.abs(np.cos(a * n / 2 + v)) ** 5
        edge = 0.42 + 0.5 * ray * (0.6 + 0.4 * np.cos(a * 3 + v * 2)) - level * 0.12; k = 1 - d / np.maximum(edge, 0.05); mask = k > 0; k = k * 1.7 + 0.05
    else:
        balls = [(0, 0.08, 0.5)] + [(np.cos(t) * q, np.sin(t) * q * 0.85, z) for t, q, z in zip(np.arange(7) * 0.9 + r.random(7) * 0.5 + v, 0.36 + r.random(7) * 0.16, 0.26 + r.random(7) * 0.16)]
        top = np.full((s, s), -9.0); nx = np.zeros((s, s)); ny = np.zeros((s, s))
        for cx, cy, q in balls:
            u, w = (px - cx) / q, (py - cy) / q; h = 1 - u * u - w * w; z = np.where(h > 0, np.sqrt(np.maximum(h, 0)) * q - np.hypot(cx, cy) * 0.25, -9); up = z > top
            top = np.where(up, z, top); nx = np.where(up, u, nx); ny = np.where(up, w, ny)
        mask = top > -9; lit = (-0.5 * nx - 0.75 * ny) * 0.5 + 0.5; n1 = noise(lattice(40 + v), px * 3 + 9, py * 3 + 9)
        if group == 'fire': k = 1.12 - np.hypot(px, py - 0.12) * 1.15 + (n1 - 0.5) * 0.35 + (lit - 0.5) * 0.18 - level * 0.2
        else: k = 0.08 + lit * 0.82 + (n1 - 0.5) * 0.18
        if s >= 16:   # sharlar orasidagi qorong'i chok va chetdagi kontur
            pad = np.pad(mask, 1); rim = mask & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]); k = np.where(rim, k - 0.3, k)
        if level:     # so'nish: ichi teshilib, parchalanadi
            hole = noise(lattice(70 + v), px * 4.2 + 20, py * 4.2 + 20) * 0.75 + noise(lattice(90 + v), px * 9 + 20, py * 9 + 20) * 0.25 + np.hypot(px, py) * 0.22
            mask &= hole < [0, 0.66, 0.5][level]
    out = np.zeros((s, s, 4)); out[..., :3] = pick(TONES[group], k, X, Y); out[..., 3] = mask * 255
    return out


def pit(r, v, deep, sun):
    """Yerdagi chuqur: balandlik xaritasi qiya nigohdan nur bilan ko'riladi. deep — burg'ilangan tuynuk"""
    w, h = r * 4, r * 2 + r // 2 * 2; Y, X = np.mgrid[0:h, 0:w]; sx, sy = X + 0.5 - w / 2, Y + 0.5 - h / 2 - r * 0.1; H = r * 0.62 if deep else min(r * 0.36, 4 + r * 0.05)
    g, g2 = lattice(200 + v), lattice(230 + v)
    def ground(x, y):
        a, d = np.arctan2(y, x), np.hypot(x, y) / r; d = d / (1 + 0.08 * np.sin(a * 3 + v * 1.7) + 0.05 * np.sin(a * 7 + v * 2.9)); lump = noise(g, x / r * 4 + 30, y / r * 4 + 30) - 0.5
        rim = np.exp(-((d - 0.92) / (0.2 if deep else 0.17)) ** 2) * (0.5 + 0.5 * lump); bowl = np.clip((0.86 - d) / (0.3 if deep else 0.62), 0, 1)
        return rim + lump * 0.12 * (d < 1.3) - bowl * bowl * (3 - 2 * bowl) * (1.6 if deep else 0.85), d
    hit = np.zeros((h, w), bool); gx, gy, gz = sx.copy(), sy * 2, np.zeros((h, w))
    for z in np.linspace(0.8, -1.6, 80):   # tepadan pastga: nur birinchi tekkan joy
        y = 2 * (sy + z * H); q, _ = ground(sx, y); now = ~hit & (q >= z); gy[now] = y[now]; gz[now] = z; hit |= now
    _, d = ground(gx, gy); e = 0.5; dx = (ground(gx + e, gy)[0] - ground(gx - e, gy)[0]) * H; dy = (ground(gx, gy + e)[0] - ground(gx, gy - e)[0]) * H
    l = np.array([-0.62 if sun == 0 else 0.62, -0.42, 0.66]); lit = (-dx * l[0] - dy * l[1] + l[2]) / np.sqrt(dx * dx + dy * dy + 1)
    k = 0.16 + lit * 0.6 + np.minimum(gz, 0) * (0.5 if deep else 0.2) + (noise(g2, gx / 2.2 + 50, gy / 2.2 + 50) - 0.5) * 0.12
    burn = 0 if deep else np.clip(1.05 - d, 0, 1) * 0.2; col = pick(SOIL, k - burn, X, Y)
    spray = noise(g2, gx / 2.6 + 9, gy / 2.6 + 9) + (noise(g, np.arctan2(gy, gx) * 4 + 20, d * 0 + 3) - 0.5) * 0.7   # nur bo'ylab otilgan tuproq
    solid = d < 1.1 + (noise(g2, gx / 3 + 5, gy / 3 + 5) - 0.5) * 0.3; clod = ~solid & (spray > 0.5 + (d - 1.05) * 0.62) & (d < 1.9)
    out = np.zeros((h, w, 4)); out[..., :3] = col; out[..., 3] = solid * 255
    out[clod] = np.concatenate([SOIL[3 if not deep else 4], [205]])
    return out


def main():
    W = COLS * SIZES[-1]; rows = len(GROUPS) * VARS * LEVELS // COLS; fx = np.zeros((rows * sum(SIZES), W, 4)); y0 = 0
    for s in SIZES:
        for i in range(len(GROUPS) * VARS * LEVELS):
            x, y = i % COLS * s, y0 + i // COLS * s; fx[y:y + s, x:x + s] = cloud(GROUPS[i // (VARS * LEVELS)], i // LEVELS % VARS, i % LEVELS, s)
        y0 += rows * s
    Image.fromarray(fx.astype('uint8')).save(os.path.join(DATA, 'fx.png'), optimize=True)
    cell = lambda r: (r * 4, r * 2 + r // 2 * 2); cr = np.zeros((sum(cell(r)[1] for r in RADII), PITS * 2 * SUNS * cell(BIG)[0], 4)); y0 = 0
    for r in RADII:
        w, h = cell(r)
        for i in range(PITS * 2 * SUNS if r <= BIG else 2 * SUNS):
            cr[y0:y0 + h, i * w:(i + 1) * w] = pit(r, i % PITS, i // PITS % 2, i // (PITS * 2)) if r <= BIG else pit(r, i % 2, 0, i // 2)
        y0 += h
    Image.fromarray(cr.astype('uint8')).save(os.path.join(DATA, 'crater.png'), optimize=True)
    print('fx', fx.shape, 'crater', cr.shape)
    if len(sys.argv) > 1:
        bg = lambda a: Image.alpha_composite(Image.new('RGBA', a.size, (74, 122, 53, 255)), a); f, c = bg(Image.open(os.path.join(DATA, 'fx.png'))), bg(Image.open(os.path.join(DATA, 'crater.png')))
        o = Image.new('RGBA', (1400, 1500)); y = 0
        for s in (13, 23, 34, 49): t = 3 * sum(q for q in SIZES if q < s); b = f.crop((0, t, 16 * s, t + 3 * s)); k = max(1, 1300 // b.width); k = min(k, 3); o.paste(b.resize((b.width * k, b.height * k), 0), (0, y)); y += b.height * k + 6
        for r in (10, 19, 26): t = sum(cell(q)[1] for q in RADII if q < r); w, h = cell(r); b = c.crop((0, t, 8 * w, t + h)); k = 3 if r < 14 else 2 if r < 20 else 1; o.paste(b.resize((b.width * k, b.height * k), 0), (0, y)); y += b.height * k + 6
        o.crop((0, 0, 1400, y)).convert('RGB').save(sys.argv[1])


main()
