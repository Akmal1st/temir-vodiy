"""Rolik uchun asos: modellar, material, yer, osmon, zarralar. O'lchov: o'yindagi 10 birlik = 1 metr."""
import bpy, json, math, os
import numpy as np
from mathutils import Matrix, Vector

S = 0.1
BOT = 0.475 * S      # robot modellari o'yinda shuncha kichraytiriladi
sc = bpy.context.scene
DIR = ''
IDX = {}
GOLD = (1.15, 0.86, 0.02)

lin = lambda c: tuple((v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in c)
hexc = lambda h: lin([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])

def start(model_dir):
    global DIR
    DIR = model_dir
    IDX.update(json.load(open(os.path.join(model_dir, 'index.json'))))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)

# ---------- Tasodif ----------
def noise2(x, y, seed=0):
    x, y = np.asarray(x, float), np.asarray(y, float)
    X, Y = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    u, v = x - X, y - Y
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    def h(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 974711) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        return ((n ^ (n >> 16)) & 0xffff) / 65535.0
    return (h(X, Y) * (1 - u) + h(X + 1, Y) * u) * (1 - v) + (h(X, Y + 1) * (1 - u) + h(X + 1, Y + 1) * u) * v

def fbm(x, y, seed=0, n=4):
    r, a = 0, 0.5
    for i in range(n):
        r = r + a * noise2(np.asarray(x) * 2 ** i, np.asarray(y) * 2 ** i, seed + i)
        a *= 0.5
    return r

smooth = lambda a, b, x: (lambda k: k * k * (3 - 2 * k))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
def ease(a, b, t): return float(smooth(a, b, t))

# ---------- Materiallar ----------
FOG = {}
def fogged(nt, shader):
    """Uzoqlashgan sari havo rangiga singadi (hajmli tuman o'rniga: tez)."""
    n, l = nt.nodes, nt.links
    cam = n.new('ShaderNodeCameraData')
    m = n.new('ShaderNodeMath'); m.operation = 'MULTIPLY'; m.inputs[1].default_value = -FOG['k']
    e = n.new('ShaderNodeMath'); e.operation = 'EXPONENT'
    s = n.new('ShaderNodeMath'); s.operation = 'SUBTRACT'; s.inputs[0].default_value = 1
    em = n.new('ShaderNodeEmission'); em.inputs[0].default_value = (*FOG['c'], 1); em.inputs[1].default_value = FOG.get('e', 1)
    mix = n.new('ShaderNodeMixShader'); o = n.new('ShaderNodeOutputMaterial')
    l.new(cam.outputs['View Distance'], m.inputs[0]); l.new(m.outputs[0], e.inputs[0]); l.new(e.outputs[0], s.inputs[1])
    l.new(s.outputs[0], mix.inputs[0]); l.new(shader, mix.inputs[1]); l.new(em.outputs[0], mix.inputs[2]); l.new(mix.outputs[0], o.inputs[0])

def material(name, rough=0.6, metal=0.0, grain=0.25, scale=3.0, glow=6.0, bump=0.0, spec=0.5, alpha=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear(); n, l = nt.nodes, nt.links
    a = n.new('ShaderNodeAttribute'); a.attribute_name = 'col'
    g = n.new('ShaderNodeAttribute'); g.attribute_name = 'glow'
    p = n.new('ShaderNodeBsdfPrincipled')
    p.inputs['Roughness'].default_value = rough; p.inputs['Metallic'].default_value = metal; p.inputs['Specular IOR Level'].default_value = spec
    tc = n.new('ShaderNodeTexCoord'); nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = scale; nz.inputs['Detail'].default_value = 4
    l.new(tc.outputs['Object'], nz.inputs['Vector'])
    mr = n.new('ShaderNodeMapRange'); mr.inputs[1].default_value = 0.3; mr.inputs[2].default_value = 0.7; mr.inputs[3].default_value = 1 - grain; mr.inputs[4].default_value = 1 + grain
    l.new(nz.outputs[0], mr.inputs[0])
    vm = n.new('ShaderNodeVectorMath'); vm.operation = 'SCALE'; l.new(a.outputs['Color'], vm.inputs[0]); l.new(mr.outputs[0], vm.inputs['Scale'])
    l.new(vm.outputs[0], p.inputs['Base Color']); l.new(a.outputs['Color'], p.inputs['Emission Color'])
    k = n.new('ShaderNodeMath'); k.operation = 'MULTIPLY'; k.inputs[1].default_value = glow
    l.new(g.outputs['Fac'], k.inputs[0]); l.new(k.outputs[0], p.inputs['Emission Strength'])
    if bump:
        b = n.new('ShaderNodeBump'); b.inputs['Strength'].default_value = bump; b.inputs['Distance'].default_value = 0.05
        l.new(nz.outputs[0], b.inputs['Height']); l.new(b.outputs[0], p.inputs['Normal'])
    fogged(nt, p.outputs[0])
    return m

MAT = {}
def materials():
    MAT['vox'] = material('zirh', 0.42, 0.4, 0.2, 2.2, 1.7)
    MAT['yer'] = material('yer', 0.95, 0, 0.22, 1.3, 0, 0.5, 0.15)
    MAT['tabiat'] = material('tabiat', 0.85, 0, 0.18, 1.5, 1.4, 0, 0.2)
    MAT['zarra'] = material('zarra', 1, 0, 0, 1, 1.0, 0, 0)
    m = bpy.data.materials.new('suv'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); n, l = nt.nodes, nt.links
    p = n.new('ShaderNodeBsdfPrincipled'); p.inputs['Base Color'].default_value = (*hexc('1d4a5a'), 1); p.inputs['Roughness'].default_value = 0.12
    tc = n.new('ShaderNodeTexCoord'); mp = n.new('ShaderNodeMapping'); mp.name = 'oqim'; nz = n.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 1.1; nz.inputs['Detail'].default_value = 5
    b = n.new('ShaderNodeBump'); b.inputs['Strength'].default_value = 0.35; b.inputs['Distance'].default_value = 0.12
    l.new(tc.outputs['Object'], mp.inputs[0]); l.new(mp.outputs[0], nz.inputs[0]); l.new(nz.outputs[0], b.inputs['Height']); l.new(b.outputs[0], p.inputs['Normal'])
    fogged(nt, p.outputs[0]); MAT['suv'] = m

def build(name, verts, faces, col, glow=None, mat='tabiat', me=None):
    """verts (n,3), faces (m,4) yoki (m,3), col (m,3): har yuzaning o'z rangi."""
    verts, faces = np.asarray(verts, np.float32), np.asarray(faces, np.int32)
    me = me or bpy.data.meshes.new(name); me.clear_geometry()
    n, k = faces.shape if len(faces) else (0, 4)
    me.vertices.add(len(verts)); me.vertices.foreach_set('co', verts.ravel())
    me.loops.add(n * k); me.loops.foreach_set('vertex_index', faces.ravel())
    me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(0, n * k, k, dtype=np.int32))
    c = me.attributes.get('col') or me.attributes.new('col', 'FLOAT_COLOR', 'FACE')
    if n: c.data.foreach_set('color', np.hstack([np.asarray(col, np.float32), np.ones((n, 1), np.float32)]).ravel())
    g = me.attributes.get('glow') or me.attributes.new('glow', 'FLOAT', 'FACE')
    if n: g.data.foreach_set('value', np.zeros(n, np.float32) if glow is None else np.asarray(glow, np.float32))
    if not me.materials: me.materials.append(MAT[mat])
    me.update(calc_edges=True)
    return me

def obj(me, name='o', m=None):
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    if m is not None: o.matrix_world = m
    return o

# ---------- O'yin modellari ----------
made = {}
def model(name, k=S, dark=1.0):
    if name in made: return made[name]
    q = IDX['mesh'][name]; n = q['n']; raw = open(os.path.join(DIR, name + '.bin'), 'rb').read()
    v = np.frombuffer(raw, np.float32, n * 12).reshape(-1, 3) * k; c = np.frombuffer(raw, np.uint8, n, n * 48)
    tab, gl = np.zeros((256, 3)), np.zeros(256)
    for i, (r, g, b, glow, team, _) in q['col'].items():
        rgb = [r / 255, g / 255, b / 255]
        if team and q['leg']:
            lo, hi = min(rgb), max(rgb); rgb = [min(1, lo + (hi - lo) * d) for d in GOLD]
        tab[int(i)] = lin(rgb); gl[int(i)] = glow
    f = np.arange(n * 4).reshape(-1, 4)
    made[name] = build(name, v, f, tab[c] * dark, gl[c], 'vox')
    return made[name]

class Unit:
    """Texnika: tanasi, minorasi, yurish kadrlari. ground — yer balandligi funksiyasi."""
    def __init__(s, kind, ground, bot=False):
        s.kind, s.g, s.bot = kind, ground, bot
        s.p = IDX['parts'][kind]; k = s.k = BOT if bot else S
        s.fr = [model(f'{kind}.{i}', k) for i in range(s.p.get('frames', 0))] or [model(kind, k)]
        s.o = obj(s.fr[0], kind); s.t = None; s.pv = Vector((0, 0, 0))
        if not bot and len(s.p.get('at', [])) > 1 and kind != 'heli':
            s.t = obj(model(kind + '#1', k), kind + '_t'); s.pv = Vector(s.p['at'][1][:3]) * k
        s.kick = 0.0
    def put(s, x, y, yaw=0, turret=0, dist=0, lift=0, tilt=True, phase=0):
        z = float(s.g(x, y)); R = Matrix.Rotation(yaw, 4, 'Z')
        if tilt and not s.bot:
            e = 1.2; dx, dy = float(s.g(x + e, y) - s.g(x - e, y)) / 2 / e, float(s.g(x, y + e) - s.g(x, y - e)) / 2 / e
            up = Vector((-dx, -dy, 1)).normalized(); R = Vector((0, 0, 1)).rotation_difference(up).to_matrix().to_4x4() @ R
        s.m = Matrix.Translation((x, y, z + lift)) @ R
        s.o.matrix_world = s.m
        n = len(s.fr)
        if n > 1: s.o.data = s.fr[int((dist / (s.p['stride'] * S) + phase) * n) % n]
        if s.t:
            s.tm = s.m @ Matrix.Translation(s.pv) @ Matrix.Rotation(turret, 4, 'Z')
            s.t.matrix_world = s.tm @ Matrix.Translation((-s.kick, 0, 0))
        return s
    def tip(s):
        l, h = s.p.get('muzzle', [18, 3]); return s.tm @ Vector((l * s.k, 0, h * s.k))
    def hide(s, h=True):
        for o in (s.o, s.t):
            if o: o.hide_render = h

def bld(kind, x, y, z=0, yaw=0):
    """Bino: hamma qismlari joyida. Qaytadi: qismlar ro'yxati (aylantirish uchun)."""
    out = []
    for i, a in enumerate(IDX['parts'][kind]['at']):
        o = obj(model(kind + (f'#{i}' if i else '')), kind); o['pv'] = [v * S for v in a[:3]]
        o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Translation(o['pv']); out.append(o)
    return out

# ---------- Yer va tabiat ----------
def land(h, paint, x0, x1, y0, y1, n=260, name='yer'):
    X, Y = np.meshgrid(np.linspace(x0, x1, n), np.linspace(y0, y1, n)); Z = h(X, Y)
    v = np.stack([X, Y, Z], -1).reshape(-1, 3); i = np.arange(n * n).reshape(n, n)
    f = np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 4)
    c = v[f].mean(1); e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 3]] - v[f[:, 0]]; nr = np.cross(e1, e2); up = nr[:, 2] / np.linalg.norm(nr, axis=1)
    return obj(build(name, v, f, paint(c[:, 0], c[:, 1], c[:, 2], up), None, 'yer'), name)

def mixc(a, b, k): k = np.asarray(k)[..., None]; return np.asarray(a) * (1 - k) + np.asarray(b) * k

def cone(r, h, z, n=7):
    a = np.arange(n) / n * 2 * np.pi; v = [(math.cos(i) * r, math.sin(i) * r, z) for i in a] + [(0, 0, z + h)]
    return v, [(i, (i + 1) % n, n) for i in range(n)]

def tree_mesh(kind, seed, tone):
    """Archa yoki bargli daraxt: qirrali, o'yindagidek."""
    r = np.random.default_rng(seed); V, F, C = [], [], []
    def add(v, f, c):
        b = len(V); V.extend(v); F.extend([tuple(b + i for i in q) for q in f]); C.extend(c)
    v, f = cone(0.16, 2.2, 0, 6); add(v, f, [hexc('4a3626')] * len(f))
    if kind == 'archa':
        for j in range(4):
            v, f = cone(1.25 - j * 0.27, 1.5, 0.8 + j * 0.85, 8); v = [(a * r.uniform(0.86, 1.1), b * r.uniform(0.86, 1.1), c + r.uniform(-0.1, 0.1)) for a, b, c in v]
            add(v, f, [np.array(tone) * r.uniform(0.75, 1.25) for _ in f])
    else:
        import bmesh
        for j in range(5):
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r.uniform(0.75, 1.1)); o = np.array([r.uniform(-0.7, 0.7), r.uniform(-0.7, 0.7), 2.3 + r.uniform(-0.3, 0.9)])
            add([tuple(np.array(q.co) * r.uniform(0.88, 1.1) + o) for q in bm.verts], [tuple(q.index for q in g.verts) for g in bm.faces], [np.array(tone) * r.uniform(0.75, 1.25) for _ in bm.faces]); bm.free()
    return build(f'{kind}{seed}', V, F, C, None, 'tabiat')

def rock_mesh(seed, tone, glow=0.0, spike=False):
    import bmesh
    r = np.random.default_rng(seed); V, F, C, G = [], [], [], []
    for j in range(6 if spike else 1):
        if spike:   # ruda: kristallar to'plami
            a = r.uniform(0, 6.28); R, H = r.uniform(0.12, 0.24), r.uniform(0.5, 1.25); b = len(V); o = np.array([math.cos(a), math.sin(a), 0]) * r.uniform(0.05, 0.5); lean = np.array([math.cos(a), math.sin(a), 0]) * r.uniform(0.1, 0.5)
            for z, k in ((-0.2, 1), (H * 0.75, 0.9)): V.extend([tuple(o + lean * max(z, 0) + [math.cos(i * 1.047) * R * k, math.sin(i * 1.047) * R * k, z]) for i in range(6)])
            V.append(tuple(o + lean * H + [0, 0, H])); f = [(b + i, b + (i + 1) % 6, b + 6 + (i + 1) % 6) for i in range(6)] + [(b + i, b + 6 + (i + 1) % 6, b + 6 + i) for i in range(6)] + [(b + 6 + i, b + 6 + (i + 1) % 6, b + 12) for i in range(6)]
            F.extend(f); t = np.array(tone) * r.uniform(0.7, 1.3); C.extend([t] * 12 + [t * 1.5] * 6); G.extend([glow * 0.5] * 12 + [glow] * 6)
        else:
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); q = r.normal(size=(9, 3)); q /= np.linalg.norm(q, axis=1)[:, None]; cut = r.uniform(0.55, 0.85, 9)
            v = np.array([p.co for p in bm.verts])
            for d, w in zip(q, cut): e = v @ d; v -= np.maximum(e - w, 0)[:, None] * d
            V = v * [1, r.uniform(0.7, 1), r.uniform(0.6, 0.95)]; F = [tuple(p.index for p in f.verts) for f in bm.faces]; C = [np.array(tone) * r.uniform(0.85, 1.15) for _ in F]; G = [0] * len(F); bm.free()
    return build(f'tosh{seed}{spike}', V, F, C, G, 'tabiat')

def scatter(meshes, h, spots, size, seed=1, sink=0.05):
    r = np.random.default_rng(seed)
    for x, y in spots:
        k = r.uniform(*size); o = obj(meshes[r.integers(len(meshes))], 'tabiat')
        o.matrix_world = Matrix.Translation((x, y, float(h(x, y)) - sink)) @ Matrix.Rotation(r.uniform(0, 6.28), 4, 'Z') @ Matrix.Scale(k, 4)

def grass(h, spots, tone, seed=3, size=0.35):
    r = np.random.default_rng(seed); n = len(spots); P = np.array(spots); z = h(P[:, 0], P[:, 1]); a = r.uniform(0, 6.28, n); H = size * r.uniform(0.5, 1.3, n); w = 0.05
    b = np.stack([P[:, 0], P[:, 1], z - 0.03], -1); d = np.stack([np.cos(a) * w, np.sin(a) * w, 0 * a], -1); t = b + np.stack([r.normal(0, 0.1, n), r.normal(0, 0.1, n), H], -1)
    v = np.stack([b - d, b + d, t], 1).reshape(-1, 3); f = np.arange(n * 3).reshape(-1, 3)
    return obj(build('ot', v, f, np.array(tone) * r.uniform(0.6, 1.4, (n, 1)), None, 'tabiat'), 'ot')

# ---------- Zarralar: vokselga mos kubchalar ----------
CUBE = np.array([[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]], float) / 2
CF = np.array([[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]])
class FX:
    def __init__(s, ground, seed=5):
        s.g, s.r = ground, np.random.default_rng(seed); s.L = []; s.lines = []; s.flash = []; s.o = None
    def add(s, t0, pos, vel, life, size, c0, c1, glow=0.0, grav=0.0, drag=1.5, rise=0.0, floor=True):
        """Bir to'da zarra: pos, vel (n,3); size = (boshi, eng katta, oxiri)."""
        n = len(pos); f = lambda v: np.broadcast_to(np.asarray(v, float), (n,)).copy()
        s.L.append(dict(t=f(t0), p=np.asarray(pos, float), v=np.asarray(vel, float), l=f(life), s=np.broadcast_to(np.asarray(size, float), (n, 3)), c0=np.broadcast_to(np.asarray(c0, float), (n, 3)), c1=np.broadcast_to(np.asarray(c1, float), (n, 3)), g=f(glow), a=f(grav), d=f(drag), u=f(rise), f=f(floor), k=s.r.uniform(0.6, 1.4, n), r=s.r.uniform(0, 1.57, n)))
    def ball(s, n, sp, up=0.4):
        v = s.r.normal(size=(n, 3)); v /= np.linalg.norm(v, axis=1)[:, None]; v[:, 2] = np.abs(v[:, 2]) + up; return v * s.r.uniform(0.25, 1, (n, 1)) * sp
    def boom(s, t, p, k=1.0, smoke=1.0, light=1.0):
        r = s.r; at = lambda n, d=0.3: np.array(p) + r.normal(0, d * k, (n, 3))
        k2 = k ** 1.5
        n = int(330 * k2); s.add(t + r.uniform(0, 0.08, n), at(n, 0.35), s.ball(n, 8 * k), r.uniform(0.35, 0.95, n), (0.2, 0.4, 0.04), hexc('ffd070'), hexc('e83a08'), 3.2, 0, 5, 1.6)
        n = int(420 * k2 * smoke); s.add(t + r.uniform(0.05, 0.45, n), at(n, 0.65), s.ball(n, 4.4 * k), r.uniform(1.5, 3.8, n), (0.14, 0.46, 0), hexc('5a4a40'), hexc('262326'), 0, 0, 2.4, 1.4)
        n = int(110 * k); s.add(t, at(n), s.ball(n, 16 * k, 0.8), r.uniform(0.7, 1.7, n), (0.08, 0.08, 0.02), hexc('ffb848'), hexc('ff4008'), 6, -9.8, 0.7)
        n = int(60 * k); s.add(t, at(n), s.ball(n, 10 * k, 0.9), r.uniform(1.6, 3.2, n), (0.12, 0.17, 0.08), hexc('3a322c'), hexc('2a2522'), 0, -9.8, 0.3)
        n = int(220 * k); a = r.uniform(0, 6.28, n); s.add(t, np.array(p) - [0, 0, 0.6] + 0 * at(n), np.stack([np.cos(a), np.sin(a), 0.05 + r.uniform(0, 0.12, n)], -1) * r.uniform(5, 11, (n, 1)) * k, r.uniform(0.6, 1.5, n), (0.1, 0.3, 0), hexc('8a7658'), hexc('6a5c48'), 0, 0, 3, 0.4)
        s.flash.append((t, Vector(p) + Vector((0, 0, 1.5 * k)), 5200 * k * k * light, 0.55, hexc('ffb060')))
    def shot(s, t, p, q, speed=130, hit=0.6, col='ffe0a0', wide=0.09):
        """Otish: stvol alangasi, uchib boradigan iz, tegishi."""
        p, q = np.array(p), np.array(q); d = q - p; L = np.linalg.norm(d); d /= L; r = s.r; n = 60
        s.add(t, p + d * r.uniform(0, 0.9, (n, 1)) + r.normal(0, 0.06, (n, 3)), d * r.uniform(1, 9, (n, 1)) + r.normal(0, 0.8, (n, 3)), r.uniform(0.08, 0.2, n), (0.16, 0.2, 0.02), hexc('ffdc90'), hexc('ff6a14'), 5, 0, 4)
        n = 60; s.add(t + 0.04, p + r.normal(0, 0.12, (n, 3)), d * r.uniform(1, 6, (n, 1)) + r.normal(0, 0.7, (n, 3)), r.uniform(0.5, 1.3, n), (0.06, 0.22, 0), hexc('a8a094'), hexc('6a6662'), 0, 0, 3.5, 0.7)
        s.lines.append((t, p, d, L, speed, wide, hexc(col))); s.flash.append((t, Vector(p) + Vector((0, 0, 0.4)), 900, 0.14, hexc('ffd090')))
        if hit: s.boom(t + L / speed, q, hit)
        return t + L / speed
    def dust(s, path, t0, t1, rate=26, tone='9a8462', size=0.55, width=1.5):
        """Yurayotgan texnika changi: path(t) -> (x, y)."""
        n = int((t1 - t0) * rate * 3.4); t = np.sort(s.r.uniform(t0, t1, n)); P = np.array([path(i) for i in t]); w = s.r.normal(0, width * 0.5, (n, 2)); z = s.g(P[:, 0], P[:, 1])
        s.add(t, np.stack([P[:, 0] + w[:, 0], P[:, 1] + w[:, 1], z + 0.1], -1), np.stack([s.r.normal(0, 0.6, n), s.r.normal(0, 0.6, n), s.r.uniform(0.2, 1, n)], -1), s.r.uniform(0.9, 2.2, n), (0.05, size * 0.52, 0), hexc(tone), np.array(hexc(tone)) * 0.8, 0, 0, 1.4, 0.35)
    def smoke(s, p, t0, t1, rate=16, size=0.7, tone='2a2726', up=1.7, fire=True, wind=(0.7, 0.2)):
        n = int((t1 - t0) * rate * 3.6); r = s.r; t = r.uniform(t0, t1, n); at = np.array(p) + r.normal(0, 0.42, (n, 3))
        s.add(t, at, np.stack([wind[0] * r.uniform(0.5, 1.5, n), wind[1] + r.normal(0, 0.25, n), up * r.uniform(0.8, 1.3, n)], -1), r.uniform(2.5, 5, n), (size * 0.25, size * 0.72, 0), hexc(tone), np.array(hexc(tone)) * 1.6, 0, 0, 0.15)
        if fire: m = n; t = r.uniform(t0, t1, m); s.add(t, np.array(p) + r.normal(0, 0.35, (m, 3)) * [1, 1, 0.4], np.stack([r.normal(0, 0.3, m), r.normal(0, 0.3, m), r.uniform(1, 2.6, m)], -1), r.uniform(0.3, 0.8, m), (0.2, 0.17, 0.02), hexc('ffc050'), hexc('f03a08'), 3, 0, 0.5)
    def update(s, t):
        V, F, C, G, n0 = [], [], [], [], 0
        for q in s.L:
            a = t - q['t']; m = (a >= 0) & (a < q['l'])
            if not m.any(): continue
            a = a[m]; k = (a / q['l'][m])[:, None]; d = q['d'][m][:, None]; p = q['p'][m] + q['v'][m] * (1 - np.exp(-d * a[:, None])) / d
            p[:, 2] += 0.5 * q['a'][m] * a * a + q['u'][m] * a
            sz = q['s'][m]; w = np.where(k[:, 0] < 0.35, sz[:, 0] + (sz[:, 1] - sz[:, 0]) * (k[:, 0] / 0.35), sz[:, 1] + (sz[:, 2] - sz[:, 1]) * ((k[:, 0] - 0.35) / 0.65)) * q['k'][m]
            fl = q['f'][m] > 0; z = s.g(p[:, 0], p[:, 1]) + w * 0.4; p[:, 2] = np.where(fl, np.maximum(p[:, 2], z), p[:, 2])
            an = q['r'][m] + a * 0.6; ca, sa = np.cos(an)[:, None], np.sin(an)[:, None]; c = CUBE[None] * w[:, None, None]
            v = np.stack([c[..., 0] * ca - c[..., 1] * sa, c[..., 0] * sa + c[..., 1] * ca, c[..., 2]], -1) + p[:, None]
            n = len(p); V.append(v.reshape(-1, 3)); F.append((CF[None] + n0 + np.arange(n)[:, None, None] * 8).reshape(-1, 4)); n0 += n * 8
            C.append(np.repeat(q['c0'][m] * (1 - k) + q['c1'][m] * k, 6, 0)); G.append(np.repeat(q['g'][m] * (1 - k[:, 0]) ** 1.3, 6))
        for t0, p, d, L, sp, wd, c in s.lines:
            a = t - t0
            if a < 0 or a * sp > L + 5: continue
            e = min(L, a * sp + 1); b = max(0, a * sp - 4.5); u = np.cross(d, [0, 0, 1]); u /= np.linalg.norm(u); w = np.cross(d, u); q = np.stack([d * (e - b), u * wd, w * wd]); V.append(CUBE @ q + p + d * (e + b) / 2); F.append(CF + n0); n0 += 8; C.append(np.tile(c, (6, 1))); G.append([7] * 6)
        if not V: V, F, C, G = [np.zeros((4, 3)) - 999], [np.array([[0, 1, 2, 3]])], [np.zeros((1, 3))], [[0]]
        if not s.o: s.o = obj(bpy.data.meshes.new('zarra'), 'zarra'); s.lamps = [light('POINT', 0) for _ in range(3)]
        build('zarra', np.vstack(V), np.vstack(F), np.vstack(C), np.concatenate(G), 'zarra', s.o.data)
        now = sorted(((e * (1 - (t - a) / dur) ** 2, p, c) for a, p, e, dur, c in s.flash if 0 <= t - a < dur), key=lambda q: -q[0])[:3]
        for i, l in enumerate(s.lamps):
            l.data.energy = now[i][0] if i < len(now) else 0
            if i < len(now): l.location = now[i][1]; l.data.color = now[i][2]

# ---------- Yorug'lik, osmon, kamera ----------
def light(kind, energy, color=(1, 1, 1), size=0.6):
    l = bpy.data.lights.new('chiroq', kind); l.energy = energy; l.color = color
    if kind == 'POINT': l.shadow_soft_size = size; l.use_shadow = False   # chaqnash soyasi videokarta xotirasini to'ldirib, kadrni qora qiladi
    return obj(l, 'chiroq')

def sky(sun, power, tone, top, mid, low, glow, amb=0.8, clouds=0.25):
    """sun — quyosh tomoni (vektor), top/mid/low — osmon ranglari."""
    s = Vector(sun).normalized(); l = light('SUN', power, tone); l.data.angle = 0.02; l.rotation_euler = s.to_track_quat('Z', 'Y').to_euler()
    w = sc.world or bpy.data.worlds.new('osmon'); sc.world = w; w.use_nodes = True; nt = w.node_tree; nt.nodes.clear(); n, k = nt.nodes, nt.links
    g = n.new('ShaderNodeTexCoord'); sp = n.new('ShaderNodeSeparateXYZ'); k.new(g.outputs['Generated'], sp.inputs[0])
    r = n.new('ShaderNodeValToRGB'); e = r.color_ramp.elements; e[0].position = 0.0; e[0].color = (*low, 1); e[1].position = 0.55; e[1].color = (*top, 1); q = e.new(0.13); q.color = (*mid, 1); k.new(sp.outputs[2], r.inputs[0])
    d = n.new('ShaderNodeVectorMath'); d.operation = 'DOT_PRODUCT'; d.inputs[1].default_value = s; k.new(g.outputs['Generated'], d.inputs[0])
    c = r.outputs[0]
    if clouds:
        mp = n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.4, 1.4, 7); k.new(g.outputs['Generated'], mp.inputs[0]); z = n.new('ShaderNodeTexNoise'); z.inputs['Scale'].default_value = 2.2; z.inputs['Detail'].default_value = 7; k.new(mp.outputs[0], z.inputs[0])
        mr = n.new('ShaderNodeMapRange'); mr.inputs[1].default_value = 0.52; mr.inputs[2].default_value = 0.72; mr.inputs[4].default_value = clouds; k.new(z.outputs[0], mr.inputs[0]); mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; k.new(mr.outputs[0], mx.inputs[0]); k.new(c, mx.inputs[6]); mx.inputs[7].default_value = (*glow, 1); c = mx.outputs[2]
    for pw, amt in ((8, 0.28), (90, 0.7), (2600, 25)):
        m1 = n.new('ShaderNodeMath'); m1.operation = 'MAXIMUM'; m1.inputs[1].default_value = 0; k.new(d.outputs['Value'], m1.inputs[0]); m2 = n.new('ShaderNodeMath'); m2.operation = 'POWER'; m2.inputs[1].default_value = pw; k.new(m1.outputs[0], m2.inputs[0])
        v = n.new('ShaderNodeVectorMath'); v.operation = 'SCALE'; v.inputs[0].default_value = [i * amt for i in glow]; k.new(m2.outputs[0], v.inputs['Scale']); a = n.new('ShaderNodeVectorMath'); k.new(c, a.inputs[0]); k.new(v.outputs[0], a.inputs[1]); c = a.outputs[0]
    b = n.new('ShaderNodeBackground'); b.inputs[1].default_value = 1; k.new(c, b.inputs[0]); b2 = n.new('ShaderNodeBackground'); b2.inputs[1].default_value = amb; k.new(r.outputs[0], b2.inputs[0])
    lp = n.new('ShaderNodeLightPath'); ms = n.new('ShaderNodeMixShader'); k.new(lp.outputs['Is Camera Ray'], ms.inputs[0]); k.new(b2.outputs[0], ms.inputs[1]); k.new(b.outputs[0], ms.inputs[2]); o = n.new('ShaderNodeOutputWorld'); k.new(ms.outputs[0], o.inputs[0])

class Cam:
    def __init__(s, lens=35):
        c = bpy.data.cameras.new('kamera'); c.lens = lens; c.clip_end = 900; c.clip_start = 0.05; s.o = obj(c, 'kamera'); sc.camera = s.o; s.shakes = []
    def look(s, t, p, q, hand=0.012, roll=0, lens=None, focus=None):
        p, q = Vector(p), Vector(q); a = hand
        for t0, k in s.shakes:
            if 0 <= t - t0 < 1.2: a += k * (1 - (t - t0) / 1.2) ** 2
        f = lambda i, w: (float(noise2(t * w, i * 7.3, 9)) - 0.5) * 2
        slow, fast = (1.1, hand), (11, a - hand); d = (q - p).length
        off = Vector([sum(f(i + j * 5, w) * k for j, (w, k) in enumerate((slow, fast))) for i in range(3)]) * d * 0.25
        s.o.matrix_world = Matrix.Translation(p) @ (q + off - p).to_track_quat('-Z', 'Y').to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, 'Z')
        if lens: s.o.data.lens = lens
        if focus: s.o.data.dof.use_dof = True; s.o.data.dof.focus_distance = focus; s.o.data.dof.aperture_fstop = 1.2
