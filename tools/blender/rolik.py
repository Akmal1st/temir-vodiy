"""Temir Vodiy: 3D kirish roligi sahnalari.
blender -b --factory-startup -P tools/blender/rolik.py -- <sahna> <boshi> <oxiri> <qadam> <eni> <chiqish_papkasi> [model_papkasi]"""
import sys, os, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asos import *
A = sys.argv[sys.argv.index('--') + 1:]
SHOT, F0, F1, STEP, WID, OUT = A[0], int(A[1]), int(A[2]), int(A[3]), int(A[4]), A[5]
FPS = 24
start(A[6] if len(A) > 6 else os.path.join(OUT, '../model'))
R = np.random.default_rng(11)
GR, GR2, DIRT, ROCK, SAND = hexc('5d7a34'), hexc('3f5f2c'), hexc('7a6244'), hexc('6f6a66'), hexc('a98d5c')
def spots(n, x0, x1, y0, y1, ok, seed=2):
    r = np.random.default_rng(seed); x, y = r.uniform(x0, x1, n), r.uniform(y0, y1, n); m = ok(x, y); return list(zip(x[m], y[m]))
def trees(h, pts, size=(1.1, 2.0), tone='2f5a34', seed=4): scatter([tree_mesh('archa', i, hexc(tone)) for i in range(4)] + [tree_mesh('eman', i, np.array(hexc(tone)) * 1.5) for i in range(2)], h, pts, size, seed)
def rocks(h, pts, size=(0.3, 1.4), tone='77716c', seed=5): scatter([rock_mesh(i, hexc(tone)) for i in range(5)], h, pts, size, seed, 0.25)
def ore(h, pts, size=(0.8, 1.5), glow=0.5, seed=6): scatter([rock_mesh(20 + i, hexc('d8741a'), glow, True) for i in range(5)], h, pts, size, seed)
def march(o, t, x0, v, y, yaw=0): x = x0 + v * t; return o.put(x, y, yaw, 0, abs(v) * t)

# 1. Tong: vodiy, daryo, ruda. Kamera daryo ustidan pastlab uchadi
def vodiy():
    FOG.update(c=hexc('d8946a'), k=0.0058, e=0.75); materials()
    sky((1, 0.18, 0.13), 4.2, hexc('ffc890'), hexc('2f5a98'), hexc('b08898'), hexc('f8a868'), hexc('ffa858'), 1.0, 0.5)
    riv = lambda x: 9 * np.sin(np.asarray(x) * 0.035) + 3 * np.sin(np.asarray(x) * 0.09)
    def h(x, y):
        d = np.abs(y - riv(x)); hills = smooth(16, 75, d) * (6 + 46 * fbm(np.asarray(x) * 0.022, np.asarray(y) * 0.022, 3) ** 1.6) + smooth(120, 230, np.asarray(x)) * 60 * fbm(np.asarray(x) * 0.02, np.asarray(y) * 0.02, 8) * smooth(8, 40, d)
        return -1.5 + 1.9 * smooth(4, 8.5, d) + hills + 0.9 * fbm(np.asarray(x) * 0.2, np.asarray(y) * 0.2, 5) * smooth(6, 14, d)
    def paint(x, y, z, up):
        g = mixc(GR2, GR, fbm(x * 0.12, y * 0.12, 4) * 1.3 - 0.15); c = mixc(g, ROCK, smooth(0.86, 0.66, up)); c = mixc(c, hexc('f2efe9'), smooth(27, 34, z) * smooth(0.5, 0.75, up)); return mixc(SAND, c, smooth(0.35, 0.9, z))
    land(h, paint, -45, 330, -130, 130, 520)
    X = [(-45, -40, 0), (330, -40, 0), (330, 40, 0), (-45, 40, 0)]; w = bpy.data.meshes.new('suv'); w.from_pydata(X, [], [(0, 1, 2, 3)]); w.materials.append(MAT['suv']); obj(w, 'suv')
    d = lambda x, y: np.abs(y - riv(x))
    trees(h, spots(2600, -20, 190, -75, 75, lambda x, y: (d(x, y) > 12) & (fbm(x * 0.06, y * 0.06, 12) > 0.47) & (h(x, y) < 24)))
    rocks(h, spots(900, -25, 150, -60, 60, lambda x, y: (d(x, y) > 5.5) & (d(x, y) < 40) & (fbm(x * 0.1, y * 0.1, 2) > 0.5)))
    ore(h, spots(900, 0, 80, -20, 26, lambda x, y: (d(x, y) > 7) & (fbm(x * 0.09, y * 0.09, 31) > 0.58)), (0.8, 1.9), 0.35)
    grass(h, spots(26000, -25, 40, -25, 25, lambda x, y: d(x, y) > 6.5), hexc('7d8f3c'))
    c = Cam(26); q = lambda x, up: (x, float(riv(x)), up)
    def up(t):
        x = -24 + 6.2 * t; c.look(t, q(x, 5.6 - 3.2 * ease(0, 5.5, t)), q(x + 24, 3.6 + 1.0 * ease(2, 7, t)), 0.008, math.radians(-4 + 6 * ease(0, 7, t)))
        MAT['suv'].node_tree.nodes['oqim'].inputs['Location'].default_value = (t * 0.7, 0, t * 0.25)
    return up

# Baza sahnalari uchun tekis yer
def field(seed, soft=0.7, far=1.0, road=None):
    def h(x, y):
        x, y = np.asarray(x, float), np.asarray(y, float); r = np.hypot(x, y); z = soft * (fbm(x * 0.09, y * 0.09, seed) - 0.5) * smooth(3, 25, np.abs(y) if road is not None else r + 5) + far * 42 * smooth(55, 150, r) * fbm(x * 0.022, y * 0.022, seed + 3) ** 1.4
        return z
    return h
def soil(road=4.5, dry=0.0):
    def paint(x, y, z, up):
        g = mixc(mixc(GR2, GR, fbm(x * 0.15, y * 0.15, 4) * 1.4 - 0.2), SAND, dry); k = np.clip(smooth(road + 2.5, road - 1, np.abs(y) + 2.4 * (fbm(x * 0.3, y * 0.3, 7) - 0.5)) + smooth(0.55, 0.7, fbm(x * 0.12, y * 0.12, 21)) * 0.7, 0, 1); c = mixc(g, np.array(DIRT) * (0.8 + 0.4 * fbm(x * 0.8, y * 0.8, 2))[:, None], k); return mixc(c, ROCK, smooth(0.9, 0.72, up))
    return paint

# 2. Tinch baza: yig'uvchi ruda orasidan o'tadi
def baza():
    FOG.update(c=hexc('c9d3dc'), k=0.0036, e=0.75); materials()
    sky((-0.5, -0.75, 0.62), 4.6, hexc('fff0d8'), hexc('3a78c0'), hexc('a9c8e0'), hexc('dfe6e6'), hexc('fff4e0'), 0.85, 0.6)
    h = field(5, 0.5); land(h, soil(3.4), -150, 150, -60, 170, 420)
    far = lambda x, y: (np.hypot(x, y - 12) > 34) | ((y < -5.5) & (np.abs(x) > 14))
    trees(h, spots(2400, -110, 110, -18, 120, lambda x, y: far(x, y) & (fbm(x * 0.07, y * 0.07, 9) > 0.45))); rocks(h, spots(200, -30, 30, -8, 40, lambda x, y: np.abs(y) > 5), (0.15, 0.5))
    ore(h, spots(260, -16, 18, -5.6, 5.4, lambda x, y: (np.abs(y) > 2.3) & (fbm(x * 0.2, y * 0.2, 3) > 0.4)), (0.55, 1.1), 0.3)
    grass(h, spots(16000, -22, 22, -7, 14, lambda x, y: np.abs(y) > 3.6), hexc('7d8f3c'), size=0.28)
    flat = lambda k, x, y, a=0: bld(k, x, y, float(h(x, y)) - 0.05, a)
    flat('refinery', -8, 14, 0); flat('hq', 5, 17, 0); flat('power', 16, 12, 0); flat('power', 16, 20); flat('tech', -20, 22); flat('factory', -4, 28); af = flat('airfield', 22, 30); rg = flat('railgun', 11, 7.5); cn = flat('cannon', -15, 7.5)
    v = Unit('harvester', h); bots = [Unit('rifle', h, True) for _ in range(4)]; fx = FX(h); fx.dust(lambda t: (-15.6 + 2.6 * t, 0), 0, 8, 34, size=0.3)
    heli = Unit('heli', lambda x, y: 0 * np.asarray(x)); rot = obj(model('heli#1'), 'parrak'); c = Cam(30)
    def up(t):
        v.put(-12.5 + 2.6 * t, 0, 0, 0, 2.6 * t)
        for i, b in enumerate(bots): b.put(15 - 1.5 * t + i * 1.5, 5.4 + 0.2 * (i % 2), math.pi, 0, 1.5 * t, phase=i * 0.27)
        for o, a in ((rg[1], 0.9 - 1.5 * ease(1, 6, t)), (cn[1], 2.4 + 1.2 * ease(0.5, 5, t)), (af[1], t * 2)): o.matrix_world = Matrix.Translation(o.matrix_world.translation) @ Matrix.Rotation(a, 4, 'Z')
        heli.put(-26 + 9 * t, 30 - 2.4 * t, -0.26, lift=10.5, tilt=False); rot.matrix_world = heli.m @ Matrix.Translation(Vector(IDX['parts']['heli']['at'][1][:3]) * S) @ Matrix.Rotation(t * 31, 4, 'Z')
        fx.update(t); c.look(t, (-12.5 + 2.2 * t, -11.8 + 0.25 * t, 2.1 + 0.22 * t), (-9.6 + 2.5 * t, 2.0, 1.75), 0.008)
    return up

# 3. Legion yurishi: shom, past kamera, chang
def legion():
    FOG.update(c=hexc('a8685c'), k=0.0075, e=0.7); materials()
    sky((-1, 0.22, 0.12), 5.2, hexc('ffa870'), hexc('2c2f58'), hexc('8a5a78'), hexc('f0985a'), hexc('ff9a50'), 2.0, 0.7)
    h = field(9, 0.6, 1.1, 1); land(h, soil(9, 0.65), -160, 60, -90, 90, 380); rocks(h, spots(500, -80, 20, -40, 40, lambda x, y: np.abs(y) > 9.5), (0.2, 1.6), '6a5648'); grass(h, spots(9000, -40, 14, -16, 16, lambda x, y: np.abs(y) > 7.5), hexc('9a7a3c'))
    fx = FX(h); T = []
    for i, (k, x, y) in enumerate([('htank_l', -9, 0), ('ltank_l', -14.5, 4.9), ('ltank_l', -15, -5), ('htank_l', -20, 0.4), ('ltank_l', -26, 5.2), ('htank_l', -27, -5), ('ltank_l', -32, 0), ('htank_l', -38, 5), ('ltank_l', -39, -5)]):
        T.append((Unit(k, h), x, y, 2.3)); 
        if i < 6: fx.dust(lambda t, x=x, y=y: (x - 2 + 2.3 * t, y), -2, 8, 30, 'c8a078', 0.8)
    for i in range(12): T.append((Unit('guard' if i % 3 else 'rifle_l', h, True), -10.5 - 3.1 * (i // 2), (8.0 if i % 2 else -8.0) + 0.3 * (i % 3), 2.3))
    jets = [Unit('bomber', lambda x, y: 0 * np.asarray(x)) for _ in range(3)]; c = Cam(38); r = [i * 0.37 for i in range(40)]
    def up(t):
        for i, (u, x, y, v) in enumerate(T): u.put(x + v * t, y, 0, 0.12 * math.sin(t * 0.7 + i) if u.t else 0, v * t, phase=r[i])
        for i, j in enumerate(jets): j.put(-95 + 21 * t - abs(i - 1) * 6, (i - 1) * 9, 0, lift=17 + i, tilt=False)
        fx.update(t); c.look(t, (15.5 - 0.1 * t, -5.2 + 0.55 * t, 1.5 + 0.12 * t), (-4 + 1.5 * t, 0.4, 1.7 + 0.12 * t), 0.012 + 0.006 * t / 7)
    return up

# 4. Shimol safi: robotlar va tanklar yo'lga chiqadi
def shimol():
    FOG.update(c=hexc('8fa6c4'), k=0.0095, e=0.62); materials()
    sky((-0.85, -0.45, 0.32), 4.4, hexc('ffd9b0'), hexc('27466e'), hexc('7f9cc0'), hexc('d8c0b0'), hexc('ffd8b0'), 0.85, 0.7)
    h = field(13, 0.5, 1.0, 1); land(h, soil(8), -80, 120, -70, 110, 360); trees(h, spots(1500, -70, 110, 14, 80, lambda x, y: (np.hypot(x - 15, y - 14) > 17) & (fbm(x * 0.07, y * 0.07, 9) > 0.42))); grass(h, spots(14000, -14, 38, -9, 16, lambda x, y: np.abs(y) > 6.5), hexc('6d8a3c'))
    for k, x, y in (('factory', 2, 16), ('barracks', 13, 15.5), ('hq', 26, 18), ('orbital', 38, 17)): bld(k, x, y, float(h(x, y)))
    fx = FX(h); B = [(Unit('rifle', h, True), -2.2 * (i // 3) + 4, -2.6 + 1.35 * (i % 3), i) for i in range(18)]
    T = [(Unit(k, h), x, y) for k, x, y in (('ltank', -3, 4.6), ('htank', -10, 4.4), ('ltank', -17, 4.8), ('laser', -23, 4.4))]
    for u, x, y in T: fx.dust(lambda t, x=x, y=y: (x - 1.8 + 2.4 * t, y), -1, 7, 26, size=0.42)
    H = [(Unit('heli', lambda x, y: 0 * np.asarray(x)), obj(model('heli#1'), 'parrak')) for _ in range(2)]; c = Cam(34)
    def up(t):
        for u, x, y, i in B: u.put(x + 2.4 * t, y, 0, 0, 2.4 * t, phase=(i % 3) * 0.03)
        for i, (u, x, y) in enumerate(T): u.put(x + 2.4 * t, y, 0, -0.25 * math.sin(t + i), 2.4 * t)
        for i, (a, b) in enumerate(H): a.put(-24 + 9.5 * t - 8 * i, 13 + 3 * i, 0, lift=5.4 + 0.8 * i, tilt=False); a.o.matrix_world = a.m = a.m @ Matrix.Rotation(0.14, 4, 'Y'); b.matrix_world = a.m @ Matrix.Translation(Vector(IDX['parts']['heli']['at'][1][:3]) * S) @ Matrix.Rotation(t * 31 + i, 4, 'Z')
        fx.update(t); c.look(t, (10.2 + 1.95 * t, -7.4 - 0.1 * t, 1.1 + 0.1 * t), (3.6 + 2.3 * t, 0.6, 1.95 + 0.03 * t), 0.012)
    return up

def dusk(k=0.012, sun=(0.5, 0.85, 0.2)):
    FOG.update(c=hexc('6a4a50'), k=k, e=0.7); materials()
    sky(sun, 3.8, hexc('ffab70'), hexc('232a48'), hexc('7a4a50'), hexc('e0804a'), hexc('ff9a55'), 1.7, 0.8)
class Side:
    """Jangdagi birlik: otadi, tepki beradi, xohlasa portlab yonadi."""
    def __init__(s, fx, k, h, x, y, yaw, v=0.0, die=None): s.u = Unit(k, h); s.x, s.y, s.a, s.v, s.die, s.fx, s.f = x, y, yaw, v, die, fx, []; s.off = 0; s.top = 9
    def at(s, t): t = min(t, s.die or 99); return s.x + math.cos(s.a) * s.v * t, s.y + math.sin(s.a) * s.v * t
    def fire(s, t, goal, hit=0.6, col='ffe0a0'):
        x, y = s.at(t); s.off = math.atan2(goal[1] - y, goal[0] - x) - s.a; s.u.put(x, y, s.a, s.off); s.f.append(t); return s.fx.shot(t, s.u.tip(), goal, hit=hit, col=col)
    def go(s, t):
        x, y = s.at(t); s.u.kick = sum(0.32 * math.exp(-(t - a) * 7) for a in s.f if t >= a); s.u.put(x, y, s.a, s.off, s.v * min(t, s.die or 99))
        if s.die and t > s.die:   # minora uchib ketadi, korpus qorayadi
            b = t - s.die; z = max(0.0, 8.5 * b - 4.9 * b * b); k = min(b, 1.73); s.u.t.matrix_world = Matrix.Translation((-math.cos(s.a) * 1.6 * k, 1.4 * k, z - (0.5 if b > 1.73 else 0))) @ s.u.tm @ Matrix.Rotation(k * 3.3, 4, 'X') @ Matrix.Rotation(k * 2.1, 4, 'Y')
            for o, n in ((s.u.o, s.u.kind), (s.u.t, s.u.kind + '#1')): o.data = burnt(n)
burn = {}
def burnt(n):
    if n not in burn:
        m = model(n).copy(); c = np.zeros(len(m.polygons) * 4, np.float32); m.attributes['col'].data.foreach_get('color', c); c = c.reshape(-1, 4); c[:, :3] = c[:, :3].mean(1, keepdims=True) * 0.22; m.attributes['col'].data.foreach_set('color', c.ravel()); m.attributes['glow'].data.foreach_set('value', np.zeros(len(m.polygons), np.float32)); burn[n] = m
    return burn[n]

# 5. Jang: tanklar safi o't ochadi
def jang():
    dusk(0.0085, (-0.75, 0.5, 0.34)); h = field(17, 0.8, 1.0); land(h, soil(30), -90, 90, -60, 120, 380); rocks(h, spots(260, -30, 34, -14, 40, lambda x, y: np.hypot(x, y) > 5), (0.15, 0.9)); trees(h, spots(700, -80, 80, 32, 90, lambda x, y: fbm(x * 0.07, y * 0.07, 9) > 0.45), tone='2a4434')
    fx = FX(h); g = lambda x, y, z=1.0: (x, y, float(h(x, y)) + z); c = Cam(25)
    N = [Side(fx, k, h, x, y, 0, 1.5) for k, x, y in (('htank', -9.5, 0), ('ltank', -8, 5.6), ('laser', -12, 10.5), ('ltank', -10, 16))]
    L = [Side(fx, k, h, x, y, math.pi, 1.3, d) for k, x, y, d in (('ltank_l', 10.5, 1.5, 1.25), ('htank_l', 13.5, 7, 3.7), ('ltank_l', 11.5, 12.5, None), ('htank_l', 15.5, 18, None), ('ltank_l', 19, 3.5, None))]
    a = N[0].fire(1.05, g(8.9, 1.5), 0.5); fx.boom(L[0].die, g(8.9, 1.5), 1.35); c.shakes.append((L[0].die, 0.05)); fx.smoke(g(8.9, 1.5, 0.8), L[0].die + 0.2, 9, 22)
    N[1].fire(0.45, g(11.5, 6.4, 0.2), 0.7); L[1].fire(1.7, g(-1.5, -2.6, 0.1), 0.5); L[2].fire(0.8, g(3, 9, 0.1), 0.55); N[2].fire(2.2, g(10.5, 12.5), 0.6, '80e0ff'); L[3].fire(2.5, g(1, 17, 0.1), 0.6); N[3].fire(1.8, g(12.5, 17.4, 0.4), 0.6); N[0].fire(3.55, g(8.6, 7), 0.5); L[4].fire(3.0, g(1.5, 1.0, 0.1), 0.6); c.shakes += [(3.02, 0.05), (1.75, 0.03)]
    fx.boom(3.7, g(8.7, 7), 1.5); c.shakes.append((3.7, 0.06)); fx.smoke(g(8.7, 7, 0.8), 3.9, 9, 22)
    for s in N + L[2:]: fx.dust(lambda t, s=s: (s.at(t)[0] - math.cos(s.a) * 1.8, s.at(t)[1]), 0, 6, 20)
    B = [(Unit('rifle', h, True), -6 - 1.1 * (i % 3), 2.3 + 1.0 * i) for i in range(7)]; r = np.random.default_rng(3)
    for i, (_, x, y) in enumerate(B):
        for s in np.arange(0.2 + 0.13 * i, 5.4, 0.55):
            for j in range(3): t = s + j * 0.07; p = np.array(g(x + 1.9 * t + 0.6, y - 0.15, 1.35)); fx.lines.append((t, p, *(lambda d: (d / np.linalg.norm(d), 24))(np.array([17, y + r.normal(0, 2), 1.0]) - p), 90, 0.035, hexc('ffd880')))
    def up(t):
        for s in N + L: s.go(t)
        for i, (b, x, y) in enumerate(B): b.put(x + 1.9 * t, y, 0, 0, 1.9 * t, phase=i * 0.21)
        fx.update(t); c.look(t, (-0.6 + 0.5 * t, -10.6 + 0.3 * t, 2.9 + 0.12 * t), (0.9 + 0.35 * t, 6, 1.45), 0.016)
    return up

# 6. Relsli to'p: zaryadlanadi va bir o'qda qatorni teshadi
def relsli():
    dusk(0.013); h = field(23, 0.6, 1.0); land(h, soil(30), -60, 110, -60, 90, 340); rocks(h, spots(200, -10, 60, -20, 40, lambda x, y: np.abs(y) > 4), (0.15, 0.9)); trees(h, spots(500, -40, 100, 24, 80, lambda x, y: fbm(x * 0.07, y * 0.07, 9) > 0.45), tone='2a4434')
    fx = FX(h); tw = bld('railgun', 0, 0, float(h(0, 0))); top = tw[1]; base = top.matrix_world.copy(); c = Cam(30); FIRE = 1.75
    for i in (-13, 13): bld('wall', 6, i, float(h(6, i)), math.pi / 2)
    L = [Side(fx, k, h, 22 + 6.0 * i, 0.3 * (i % 2) + 0.2, math.pi, 1.4, FIRE + 0.05 + 0.13 * i) for i, k in enumerate(('ltank_l', 'htank_l', 'ltank_l', 'htank_l'))]; E = [Side(fx, 'ltank_l', h, 25 + 5 * i, (-1) ** i * 7, math.pi, 1.4) for i in range(4)]
    m = Vector((2.6, 0, 1.85)); r = np.random.default_rng(8); beam = obj(build('nur', CUBE, CF, [hexc('7adcff')] * 6, [9] * 6, 'zarra'), 'nur'); core = light('POINT', 0, hexc('8fdcff'), 0.3)
    n = 170; d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; t = r.uniform(0.35, FIRE - 0.1, n); fx.add(t, np.array(m) + d * 2.2, -d * 5.0, 0.45, (0.02, 0.09, 0.03), hexc('a8ecff'), hexc('3098f0'), 4, 0, 2.2, 0, 0)
    for s in L: x, y = s.at(s.die); fx.boom(s.die, (x, y, float(h(x, y)) + 1), 1.3, light=0.7); fx.smoke((x, y, float(h(x, y)) + 0.8), s.die + 0.2, 8, 20)
    n = 900; x = r.uniform(3, 62, n); fx.add(FIRE + 0.02, np.stack([x, r.normal(0, 0.12, n), 1.85 + r.normal(0, 0.12, n)], -1), r.normal(0, 0.8, (n, 3)), r.uniform(0.4, 1.4, n), (0.05, 0.12, 0), hexc('a0e4ff'), hexc('2a6aa8'), 3, 0, 1.5, 0.3, 0); c.shakes.append((FIRE, 0.1)); fx.flash.append((FIRE, m, 9000, 0.4, hexc('a0e4ff')))
    def up(t):
        for s in L + E: s.go(t)
        k = max(0, t - FIRE); kick = 0.7 * math.exp(-k * 3.2) if t > FIRE else 0; top.matrix_world = base @ Matrix.Rotation(0.5 * (1 - ease(0, 0.9, t)), 4, 'Z') @ Matrix.Translation((-kick, 0, 0)); core.location = m
        core.data.energy = 500 * ease(0.3, FIRE, t) ** 2 if t < FIRE else 0; w = 0.42 * math.exp(-k * 7) if t >= FIRE else 0; beam.hide_render = w < 0.012; beam.matrix_world = Matrix.Translation((m.x + 32, 0, m.z)) @ Matrix.Diagonal((64, w, w, 1))
        fx.update(t); c.look(t, (-6.0 + 0.35 * t, -5.6 + 0.25 * t, 3.9), (12 + 1.0 * t, 1.6, 0.9), 0.012)
    return up

# 7. Orbital zarba: osmondan nur, zarba to'lqini
def orbital():
    dusk(0.0085); h0 = field(29, 0.8, 1.0); HIT = 1.55; P = np.array([22.0, 10.0])
    h = h0; land(h, soil(40), -90, 120, -70, 130, 400); trees(h, spots(900, -70, 110, 40, 100, lambda x, y: fbm(x * 0.07, y * 0.07, 9) > 0.45), tone='2a4434'); rocks(h, spots(260, -10, 50, -10, 40, lambda x, y: x > -50), (0.15, 0.9))
    fx = FX(h); c = Cam(24); g = lambda x, y, z=0.0: (x, y, float(h(x, y)) + z); r = np.random.default_rng(4)
    gone = [o for k, x, y in (('hq_l', 24, 14), ('turret_l', 13, 6), ('turret_l', 17, 18)) for o in bld(k, x, y, float(h(x, y)))]
    L = [Side(fx, 'ltank_l' if i % 2 else 'htank_l', h, 13 + 5 * (i % 4), 4 + 5 * (i // 4), math.pi, 0.9, HIT + 0.15 + 0.05 * i if i not in (0,) else HIT + 0.3) for i in range(8)]
    beam = obj(build('nur', CUBE, CF, [hexc('9adcff')] * 6, [9] * 6, 'zarra'), 'nur'); hal = [obj(build(f'halqa{i}', CUBE, CF, [hexc('3aa8ff')] * 6, [4] * 6, 'zarra'), 'nur') for i in range(6)]; lamp = light('POINT', 0, hexc('a8e0ff'), 3)
    n = 2600; a = r.uniform(0, 6.28, n); fx.add(HIT + r.uniform(0, 0.12, n), np.stack([P[0] + np.cos(a) * 1.5, P[1] + np.sin(a) * 1.5, 0.6 + 0 * a], -1), np.stack([np.cos(a), np.sin(a), r.uniform(0.02, 0.18, n)], -1) * r.uniform(24, 42, (n, 1)), r.uniform(1.2, 2.6, n), (0.2, 0.62, 0), hexc('d8b890'), hexc('6a5648'), 0.15, 0, 1.5, 0.5)
    for i in range(9): t = HIT + r.uniform(0, 0.9); q = P + r.normal(0, 4.5, 2); fx.boom(t, g(q[0], q[1], 0.8), r.uniform(1.5, 2.6), 0.8, 0.6)
    n = 2400; t = HIT + r.uniform(0, 2.6, n); a = r.uniform(0, 6.28, n); q = r.uniform(0, 3.2, n); fx.add(t, np.stack([P[0] + np.cos(a) * q, P[1] + np.sin(a) * q, 0.5 + 0 * a], -1), np.stack([np.cos(a), np.sin(a), 7 + r.uniform(0, 5, n)], -1) * [1.2, 1.2, 1], r.uniform(1.5, 3, n), (0.3, 0.85, 0.05), hexc('ff8a38'), hexc('2a2426'), 1.3, 0, 0.7)
    c.shakes += [(HIT, 0.12), (HIT + 0.5, 0.08), (HIT + 1.1, 0.05)]
    def up(t):
        for s in L: s.go(t)
        for o in gone: o.hide_render = t > HIT + 0.35
        k = t - HIT; w = 0.10 * ease(0.5, 1.4, t) if k < 0 else 2.7 * math.exp(-max(0, k - 0.9) * 2.6) * (1 + 0.08 * math.sin(t * 60)) * ease(-0.01, 0.08, k); beam.hide_render = w < 0.02; beam.matrix_world = Matrix.Translation((*P, 75)) @ Matrix.Rotation(t * 3, 4, 'Z') @ Matrix.Diagonal((w, w, 150, 1))
        lamp.location = (*P, 9); lamp.data.energy = 90000 * math.exp(-max(0, k - 0.8) * 2.2) if k > 0 else 400 * ease(0.5, 1.4, t)
        for i, o in enumerate(hal): a = t * 5 + i * 1.047; q = w * 1.1 + 0.4; o.hide_render = k < 0 or w < 0.2; o.matrix_world = Matrix.Translation((P[0] + math.cos(a) * q, P[1] + math.sin(a) * q, 60)) @ Matrix.Diagonal((0.12, 0.12, 120, 1))
        fx.update(t); c.look(t, (-9 + 0.5 * t, -9.5 - 0.3 * t, 3.2 + 0.4 * t), (17, 7, 7.5 - 3.5 * ease(0.6, 1.6, t) + 1.2 * ease(2, 4.5, t)), 0.012)
    return up

# 8. Tong: omon qolgan android va o'yin nomi
def nom():
    FOG.update(c=hexc('c8785a'), k=0.0085, e=0.7); materials()
    sky((0.12, 1, 0.1), 4.0, hexc('ffbe80'), hexc('233a6a'), hexc('8a5a6a'), hexc('f0924a'), hexc('ff9a4a'), 1.0, 0.6)
    base = field(31, 0.6, 0.55); h = lambda x, y: base(x, y) + 2.6 * np.exp(-((np.asarray(x) + 5.2) ** 2 / 26 + (np.asarray(y) - 1) ** 2 / 16)) - 2.0 * smooth(4, 26, y); land(h, soil(0.5), -90, 90, -25, 170, 420)
    trees(h, spots(900, -90, 90, 34, 130, lambda x, y: fbm(x * 0.05, y * 0.05, 9) > 0.47), tone='32543a'); grass(h, spots(22000, -16, 16, -9, 12, lambda x, y: x > -99), hexc('8a8a3c')); rocks(h, spots(90, -16, 16, -6, 14, lambda x, y: np.hypot(x + 5, y - 1) > 2.5), (0.15, 0.6)); ore(h, spots(120, 1, 15, 2, 12, lambda x, y: fbm(x * 0.2, y * 0.2, 3) > 0.45), (0.5, 1.0), 0.6)
    fx = FX(h); w = Side(fx, 'htank_l', h, 11.5, 8.5, 2.3); w.u.put(11.5, 8.5, 2.3, 0.7); w.u.o.data, w.u.t.data = burnt('htank_l'), burnt('htank_l#1'); fx.smoke((11.5, 8.5, float(h(11.5, 8.5)) + 1.2), -4, 12, 16, 0.55, '4a4240', 1.4, True, (0.9, 0.1))
    for x, y, k in ((-26, 40, 1.2), (20, 52, 1.6), (34, 38, 1.1)): fx.smoke((x, y, float(h(x, y))), -5, 12, 9, k, '5a4c4a', 1.8, False, (-0.6, 0))
    b = Unit('rifle', h, True); T2 = [Unit('ltank', h), Unit('htank', h)]
    r = np.random.default_rng(6); n = 260; fx.add(r.uniform(-3, 9, n), np.stack([r.uniform(-12, 12, n), r.uniform(-3, 10, n), r.uniform(0, 4, n)], -1), np.stack([r.normal(-0.4, 0.3, n), r.normal(0, 0.2, n), r.uniform(0.1, 0.7, n)], -1), r.uniform(2, 4, n), (0.02, 0.035, 0), hexc('ffb040'), hexc('ff6a10'), 4, 0, 0.1)
    f = bpy.data.fonts.load(os.path.abspath(os.path.join(os.path.dirname(__file__), '../../godot/data/fonts/jersey15.ttf'))); cu = bpy.data.curves.new('nom', 'FONT'); cu.body = 'TEMIR VODIY'; cu.font = f; cu.size = 2.6; cu.extrude = 0.32; cu.bevel_depth = 0.035; cu.align_x = 'CENTER'; cu.space_character = 1.05
    m = bpy.data.materials.new('polat'); m.use_nodes = True; nt = m.node_tree; p = nt.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = (*hexc('c4ccd8'), 1); p.inputs['Metallic'].default_value = 0.85; p.inputs['Roughness'].default_value = 0.32; p.inputs['Emission Color'].default_value = (*hexc('ffb060'), 1); cu.materials.append(m); o = obj(cu, 'nom'); key = light('AREA', 0, hexc('ffe2c0')); key.data.size = 6; own = bpy.data.collections.new('nom'); own.objects.link(o); key.light_linking.receiver_collection = own; key.location = (-5, -8, 9); key.rotation_euler = (Vector((0.5, 3, 4)) - key.location).to_track_quat('-Z', 'Y').to_euler(); c = Cam(32); IN = 2.7
    n = 420; x = r.uniform(-7.4, 7.4, n); fx.add(IN + 0.45 + r.uniform(0, 0.12, n), np.stack([x + 1.95, 3 + r.normal(0, 0.2, n), 3.85 + r.uniform(0, 0.3, n)], -1), np.stack([r.normal(0, 2.4, n), r.normal(-1.5, 2, n), r.uniform(0.5, 5.5, n)], -1), r.uniform(0.6, 1.7, n), (0.07, 0.07, 0.02), hexc('ffc060'), hexc('ff5a10'), 6, -9.8, 0.6, 0, 0); c.shakes.append((IN + 0.42, 0.03))
    def up(t):
        x = -9.4 + 1.55 * min(t, 2.75); b.put(x, 1, 0 + 0.9 * ease(2.6, 3.3, t), 0, 1.55 * min(t, 2.75))
        if t > 2.75: b.o.data = model('rifle', BOT)
        for i, u in enumerate(T2): u.put(-34 + 2.2 * t - 7 * i, 24 + 3 * i, 0.05, 0, 2.2 * t)
        k = ease(IN, IN + 0.45, t); o.hide_render = t < IN; o.matrix_world = Matrix.Translation((1.95, 3 - 9 * (1 - k), 3.9 + 5 * (1 - k))) @ Matrix.Rotation(math.radians(90) + 0.7 * (1 - k), 4, 'X'); key.data.energy = 2600 * k; key.location.x = -8 + 1.7 * max(0, t - IN)
        p.inputs['Emission Strength'].default_value = 1.6 * math.exp(-max(0, t - IN - 0.4) * 2.4) + 0.14 if t > IN else 0
        fx.update(t); c.look(t, (-1.6 + 0.42 * min(t, 9), -11.5 - 0.22 * t, 1.6 + 0.08 * t), (-0.7 + 0.25 * t if t < 8 else 1.3, 3, 3.0 + 0.1 * ease(0, 6, t)), 0.007)
    return up

up = {f.__name__: f for f in (vodiy, baza, legion, shimol, jang, relsli, orbital, nom)}[SHOT]()
r = sc.render; r.engine = 'BLENDER_EEVEE'; r.resolution_x = WID; r.resolution_y = round(WID / 2.39 / 2) * 2; r.resolution_percentage = 100; r.image_settings.file_format = 'JPEG'; r.image_settings.quality = 96; r.fps = FPS; r.film_transparent = False
e = sc.eevee; e.taa_render_samples = int(os.environ.get('NAMUNA', 16)); e.use_shadows = True; r.use_motion_blur = os.environ.get('BLUR') == '1'
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - High Contrast'; sc.view_settings.exposure = 0.1
os.makedirs(OUT, exist_ok=True)
for f in range(F0, F1, STEP):
    p = os.path.join(OUT, f'{SHOT}_{f:04d}.jpg')
    if os.path.exists(p) and os.environ.get('QAYTA') != '1': continue   # to'xtab qolsa, davom etadi
    t0 = time.time(); sc.frame_set(f); up(f / FPS); t1 = time.time(); r.filepath = p; bpy.ops.render.render(write_still=True); print(f'KADR {SHOT} {f} hisob {t1 - t0:.1f} chizish {time.time() - t1:.1f}', flush=True)
if os.environ.get('BLEND'): bpy.ops.wm.save_as_mainfile(filepath=os.environ['BLEND'])
