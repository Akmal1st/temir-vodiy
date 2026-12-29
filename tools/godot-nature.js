// Tabiat: daraxtlar, qoyalar va ruda. Voksel emas: qavariq ko'pyoqlar (kristall, xarsang, tana) va ellipsoidlar (barg to'plami) nur bilan aniq chiziladi,
const KY = 0.57735, KZ = 0.9428, KV = 2 * KY / KZ;   // kamera burchagi: util.gd dagi U.KY, U.KZ bilan bir xil
// shuning uchun qirralar 1x sprite'da ham, 256 lik tasvirda ham toza chiqadi. godot-sprites.js chaqiradi.
// Koordinatalar dunyo birligida: ekran x = X - Y, y = (X + Y) / 2 - Z; tomoshabin (1, 1, 1) tomonda, quyosh L tomonda (light(): boshqa sprite'lar bilan bir xil; soyalari har mavzu uchun, falls).
'use strict';
module.exports = ({ n3, hex, clip, shrink, shade, INK, light, dusk, falls }) => {
  const Z = 3, TAU = Math.PI * 2, VIEW = [1, 1, KV];
  const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  const unit = (a) => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; }, cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  const ramp = (c, t) => { t = clip(t, 0, 0.9999) * (c.length - 1); const i = Math.floor(t); return mix(c[i], c[i + 1], t - i); };
  const random = (sd) => { for (let i = 0; i < 3; i++) sd = (sd * 1103515245 + 12345) % 2147483648; return (a = 0, b = 1) => { sd = (sd * 1103515245 + 12345) % 2147483648; return a + (b - a) * sd / 2147483648; }; };
  const basis = (w) => { const u = unit(cross(Math.abs(w[2]) > 0.9 ? [1, 0, 0] : [0, 0, 1], w)); return [u, cross(w, u)]; };

  // ---------- Jismlar ----------
  // qavariq: P — [n, d] tekisliklar (n·p <= d); ellipsoid: o'qlari f[i] / yarim uzunligi
  const solid = (c, r, P, mat, q = {}) => ({ c, r, P, mat, ...q });
  const ell = (c, a, w, mat, q = {}) => { const [u, v] = basis(w); return { c, r: Math.max(...a), f: [u.map((x) => x / a[0]), v.map((x) => x / a[1]), w.map((x) => x / a[2])], mat, ...q }; };
  // prizma: asosi p, o'qi w; tip > 0 — uchi qirrali
  function prism(p, w, r, h, n, mat, rnd, q = {}, tip = 0, taper = 0) {
    const [u, v] = basis(w), P = [[w.map((x) => -x), -dot(w, p) + r]], top = p.map((x, i) => x + w[i] * h), a0 = rnd(0, TAU);
    for (let i = 0; i < n; i++) {
      const a = a0 + (i + rnd(-0.18, 0.18)) / n * TAU, m = u.map((x, k) => x * Math.cos(a) + v[k] * Math.sin(a)), s = unit(m.map((x, k) => x + w[k] * taper)); P.push([s, dot(s, p) + r * rnd(0.82, 1.08)]);
      if (tip) { const t = unit(m.map((x, k) => x + w[k] * tip * rnd(0.8, 1.25))); P.push([t, dot(t, top)]); }
    }
    if (!tip) P.push([w, dot(w, top)]);
    return solid(p.map((x, i) => x + w[i] * h / 2), h / 2 + r * 1.6, P, mat, { w, p, h, ...q });
  }
  function boulder(c, a, n, rnd, mat, q = {}) {
    const P = [], f = rnd(0, 9); for (let i = 0; i < n; i++) { const z = 1 - (i + 0.5) / n * 1.04, r = Math.sqrt(Math.max(0, 1 - z * z)), t = i * 2.39996 + f, m = unit([Math.cos(t) * r + rnd(-0.2, 0.2), Math.sin(t) * r + rnd(-0.2, 0.2), z + rnd(-0.14, 0.14)]); P.push([m, dot(m, c) + Math.hypot(m[0] * a[0], m[1] * a[1], m[2] * a[2]) * rnd(0.74, 0.98)]); }
    P.push([[0, 0, -1], 1]); return solid(c, Math.max(...a) * 1.35, P, mat, q);
  }
  // nur bilan kesishuv: [kirish, chiqish, kirish tekisligi, chiqish tekisligi]
  const hit = [0, 0, 0, 0];
  function cast(s, o, d) {
    if (s.P) {
      let a = -1e9, b = 1e9, i = 0, j = 0; for (let k = 0; k < s.P.length; k++) { const [n, e] = s.P[k], v = n[0] * d[0] + n[1] * d[1] + n[2] * d[2], g = e - n[0] * o[0] - n[1] * o[1] - n[2] * o[2]; if (Math.abs(v) < 1e-9) { if (g < 0) return false; } else { const t = g / v; if (v > 0) { if (t < b) { b = t; j = k; } } else if (t > a) { a = t; i = k; } if (a > b) return false; } }
      hit[0] = a; hit[1] = b; hit[2] = i; hit[3] = j; return true;
    }
    const x = o[0] - s.c[0], y = o[1] - s.c[1], z = o[2] - s.c[2]; let A = 0, B = 0, C = -1; for (const f of s.f) { const p = f[0] * x + f[1] * y + f[2] * z, q = f[0] * d[0] + f[1] * d[1] + f[2] * d[2]; A += q * q; B += p * q; C += p * p; }
    const D = B * B - A * C; if (D < 0) return false; const r = Math.sqrt(D); hit[0] = (-B - r) / A; hit[1] = (-B + r) / A; return true;
  }
  const blocked = (S, o, d, max, me) => { for (const s of S) { if (s === me && s.P) continue; const x = s.c[0] - o[0], y = s.c[1] - o[1], z = s.c[2] - o[2], t = x * d[0] + y * d[1] + z * d[2]; if (t < -s.r || x * x + y * y + z * z - t * t > s.r * s.r) continue; if (cast(s, o, d) && hit[1] > 0.02 && hit[0] < max) return true; } return false; };

  // ---------- Chizish ----------
  // S — jismlar, paint(jism, nuqta, normal, yorug'lik ma'lumoti) -> [r, g, b, yonadimi]
  function draw(S, s, paint, line = 2) {
    const L = light();
    let a = 1e9, b = 1e9, c = -1e9, e = -1e9; for (const q of S) { const x = q.c[0] - q.c[1], y = (q.c[0] + q.c[1]) * KY - q.c[2] * KZ, r = q.r * 1.55; a = Math.min(a, x - r); c = Math.max(c, x + r); b = Math.min(b, y - r); e = Math.max(e, y + r); }
    const ox = Math.ceil(-a * s + 3) * 3, oy = Math.ceil(-b * s + 3) * 3, W = ox + Math.ceil(c * s + 3) * 3, H = oy + Math.ceil(Math.max(e, 0) * s + 3) * 3, N = W * H, G = s * Z;
    const dep = new Float32Array(N).fill(-1e9), id = new Int16Array(N).fill(-1), pl = new Uint8Array(N), col = new Float32Array(N * 3), on = new Uint8Array(N), gl = new Uint8Array(N), bare = new Uint8Array(N);   // soft jism (tuproq): konturi yo'q, paint null qaytargan joyi shaffof
    const at = (x, y) => { const px = (x + 0.5 - ox) / G, py = (y + 0.5 - oy) / G; return [py / (2 * KY) + px / 2, py / (2 * KY) - px / 2, 0]; };
    S.forEach((q, i) => {
      const x = q.c[0] - q.c[1], y = (q.c[0] + q.c[1]) * KY - q.c[2] * KZ, r = q.r * 1.55;
      for (let Y = Math.max(0, Math.floor(oy + (y - r) * G)); Y < Math.min(H, oy + (y + r) * G); Y++) for (let X = Math.max(0, Math.floor(ox + (x - r) * G)); X < Math.min(W, ox + (x + r) * G); X++) { const o = at(X, Y), k = Y * W + X; if (cast(q, o, VIEW) && hit[1] > dep[k] && hit[1] >= 0) { dep[k] = hit[1]; id[k] = i; pl[k] = hit[3]; } }
    });
    const AO = [[0.5, 0.2, 0.85], [-0.6, 0.4, 0.7], [0.1, -0.7, 0.7], [0.85, -0.35, 0.4], [-0.3, 0.9, 0.35], [0.6, 0.75, 0.3]].map(unit);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const k = y * W + x; if (id[k] < 0) continue; const q = S[id[k]], o = at(x, y), t = dep[k], p = [o[0] + t, o[1] + t, t * KV]; let n, edge = 9;
      if (q.P) { n = q.P[pl[k]][0]; q.P.forEach(([m, d], i) => { if (i !== pl[k]) { const c = dot(m, n); if (c < 0.985) edge = Math.min(edge, (d - dot(m, p)) / Math.sqrt(1 - c * c)); } }); }
      else { const d = [p[0] - q.c[0], p[1] - q.c[1], p[2] - q.c[2]]; n = [0, 0, 0]; for (const f of q.f) { const v = dot(f, d); n = n.map((g, i) => g + f[i] * v); } n = unit(n); }
      const h = [p[0] + n[0] * 0.12, p[1] + n[1] * 0.12, p[2] + n[2] * 0.12], sun = dot(n, L) > 0 && !blocked(S, h, L, 1e9, q) ? 1 : 0; let ao = 0; for (const d of AO) if (dot(d, n) > 0 && blocked(S, h, d, 4.5, q)) ao++;
      let line = false; for (const g of [k - 1, k + 1, k - W, k + W]) if (id[g] >= 0 && id[g] !== id[k] && dep[g] - t > (q.gap || 0.8)) line = true;
      const c = paint(q, p, n, { sun, nl: Math.max(0, dot(n, L)), ao: 1 - ao / 6, edge, pl: pl[k] }), z = line && !q.soft ? 0.62 : 1; if (!c) { bare[k] = 1; continue; } col[k * 3] = clip(c[0] * z, 0, 255); col[k * 3 + 1] = clip(c[1] * z, 0, 255); col[k * 3 + 2] = clip(c[2] * z, 0, 255); if (c[3] && !line) gl[k] = 1;
    }
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (id[y * W + x] >= 0) { if (S[id[y * W + x]].soft) { if (!bare[y * W + x]) on[y * W + x] = 1; continue; } for (let i = -line; i <= line; i++) for (let j = -line; j <= line; j++) { const X = x + j, Y = y + i, k = Y * W + X; if (i * i + j * j <= line * line + 1 && X >= 0 && Y >= 0 && X < W && Y < H && !on[k]) { on[k] = 1; if (id[k] < 0 || bare[k]) col.set(INK, k * 3); } } }
    // yerdagi soya: har yer nuqtasidan quyoshga nur
    let sh = null; if (s < 2) {
      const top = Math.max(...S.map((q) => q.c[2] + q.r)) * s, R = c - a;
      sh = falls.map(([dx, dy]) => {
        const pts = [], sun = unit([-(dy + dx / 2), -(dy - dx / 2), 1]);
        for (let y = Math.floor(b * s + Math.min(0, dy) * top); y <= e * s + 2 + Math.max(0, dy) * top; y++) for (let x = Math.floor(a * s + Math.min(0, dx) * top); x <= c * s + Math.max(0, dx) * top; x++) { const u = (x + 0.5) / s, v = (y + 0.5) / s; if (v >= -R && blocked(S, [v / (2 * KY) + u / 2, v / (2 * KY) - u / 2, 0.01], sun, 1e9)) pts.push(x, y); }
        return shade(pts);
      });
    }
    return { ...shrink(W, H, col, on, null, gl), ox: ox / 3, oy: oy / 3, sh };
  }

  // ---------- Ruda ----------
  const ORE = { ore: ['#22356e', '#3f62b4', '#7199e4', '#b4d6fb', '#f2fbff'].map(hex), rich: ['#6e3410', '#b8681a', '#eda62a', '#ffdc62', '#fffbe0'].map(hex) }, STONE = ['#37333f', '#5d5860', '#8b857f', '#b8b0a0', '#d8d1be'].map(hex);
  // n — uyum darajasi (1..5). Druzalar yorilgan tuproqdan o'sib chiqadi: o'rtada bitta yirik kristall, atrofida qiya shoxlari, tagida tosh va tuproq.
  // Druzalar o'rni o'zgarmaydi: ruda kamaygani sari kristallar kaltalashadi, siyraklashadi, oxirida tosh orasidagi parchalar qoladi
  const SOIL = ['#2c2026', '#4a3630', '#6c503e', '#8f6e52', '#b0906c'].map(hex);
  const earth = (R) => ell([0, 0, -0.6], [R, R, 1.3], [0, 0, 1], 'soil', { soft: 1, gap: 99 });
  function dirt(p, n, i, v, R) {   // yorilgan tuproq: cheti yemirilib maysaga singadi
    const e = Math.hypot(p[0], p[1]) / R + (n3(p[0] * 0.24 + v * 7, p[1] * 0.24, 1) - 0.5) * 0.8 + (n3(p[0] * 1.3, p[1] * 1.3 + v, 5) - 0.5) * 0.45; if (e > 1) return null;
    const c = Math.abs(n3(p[0] * 0.3 + v * 3, p[1] * 0.3, 9) - 0.5) < 0.03; return ramp(SOIL, (c ? 0.04 : 0.36) + 0.24 * i.nl + (n3(p[0] * 0.9, p[1] * 0.9 + v, 3) - 0.5) * 0.42 - Math.max(0, e - 0.8) * 0.5);
  }
  // Ruda zamini: katakdan kengroq, qo'shni katakniki bilan tutashadi. O'yinda hamma kristallardan oldin alohida chiziladi
  const bed = (v) => ({ ...draw([earth(25)], 1, (q, p, n, i) => dirt(p, n, i, v, 21), 2), sh: null });
  function ore(n, v, kind, s = 1, ground = false) {
    const rnd = random(v * 977 + 31), S = [], a0 = rnd(0, TAU), H = 6, sx = rnd(-2.6, 2.6), sy = rnd(-2.6, 2.6), big = [];
    for (let i = 0; i < H; i++) { const a = a0 + i / (H - 1) * TAU + rnd(-0.32, 0.32), r = i ? rnd(8.2, 13) : rnd(0, 1.6); big.push([Math.cos(a) * r + sx, Math.sin(a) * r + sy, i ? rnd(0.62, 1) : 1.12]); }
    if (ground) S.push(earth(17));
    big.forEach(([x, y, m], i) => {
      const geo = random(i * 71 + v * 13 + 5), have = n * 1.35 >= i + 0.4, k = have ? clip((n * 1.35 - i) / 3 + 0.45, 0.45, 1) * m : 0, f = geo(0, 9);
      if (have) {
        S.push(prism([x, y, -0.4], unit([geo(-0.16, 0.16), geo(-0.16, 0.16), 1]), 2.1 * (0.7 + 0.3 * k), 8.6 * k, 6, 'gem', geo, { f, gap: 0.5 }, 0.7, 0.05));
        for (let j = 0; j < 5; j++) { const a = f + j / 5 * TAU + geo(-0.3, 0.3), l = geo(0.42, 0.95), h = geo(3.6, 5.8) * (j % 2 ? 0.8 : 1.1) * k; S.push(prism([x + Math.cos(a) * 1.9, y + Math.sin(a) * 1.9, -0.4], unit([Math.cos(a) * l, Math.sin(a) * l, 1]), geo(1.15, 1.5) * (0.75 + 0.25 * k), h, 6, 'gem', geo, { f: f + j, gap: 0.5 }, 0.66)); }
      }
      for (let j = 0; j < 4; j++) { const a = f + j * 1.7 + 0.6, d = geo(2.8, 4.8), r = geo(0.8, 1.7); S.push(boulder([x + Math.cos(a) * d, y + Math.sin(a) * d, 0], [r, r * 0.85, r * 0.8], 9, geo, 'stone', { f: j + i * 4, gap: 0.6 })); }
      for (let j = 0; j < 3; j++) { const a = f + j * 2.3, d = geo(3, 6), q = geo(0.4, 1); if (j < n - 1) S.push(prism([x + Math.cos(a) * d, y + Math.sin(a) * d, 0], unit([Math.cos(a) * 1.4, Math.sin(a) * 1.4, q]), 0.6, 1.8, 5, 'gem', geo, { f: j, gap: 0.5 }, 0.6)); }
    });
    const G = ORE[kind];
    return draw(S, s, (q, p, n, i) => {
      const lit = i.nl * (0.32 + 0.68 * i.sun);
      if (q.mat === 'soil') return dirt(p, n, i, v, 15);
      if (q.mat === 'stone') { const vein = n3(p[0] * 0.9 + q.f, p[1] * 0.9, p[2] * 1.1) > 0.68; return vein ? ramp(G, 0.35 + 0.4 * i.nl) : ramp(STONE, 0.12 + (0.55 * lit + 0.18 * n[2]) * (0.6 + 0.4 * i.ao) + (i.edge < 0.22 ? 0.1 : 0)); }
      const u = clip(((p[0] - q.p[0]) * q.w[0] + (p[1] - q.p[1]) * q.w[1] + (p[2] - q.p[2]) * q.w[2]) / q.h, 0, 1), tip = n[2] > 0.5;
      // har qirra o'z tusida: yorug' yon, oraliq yon va soya yon aniq ajraladi, tagi to'q, uchi shaffofdek och
      let t = 0.08 + 0.46 * lit + 0.24 * u + (tip ? 0.14 : 0) + (((i.pl * 7 + Math.floor(q.f * 3)) % 3) - 1) * 0.045; t *= 0.7 + 0.3 * i.ao;
      t += (n3(p[0] * 0.8 + q.f, p[1] * 0.8, p[2] * 0.45) - 0.5) * 0.14; if (i.edge < 0.24) t += 0.17;
      const glint = u > 0.72 && i.nl > 0.6 && i.edge < 0.55; if (glint) t += 0.16;
      return [...ramp(G, t), glint && t > 0.84];
    }, s > 2 ? 3 : 2);
  }

  // ---------- Qoya ----------
  const ROCK = [['#34313f', '#5a5763', '#858189', '#b3aeab', '#dcd7cc'], ['#37323a', '#625a5c', '#90867d', '#bfb4a2', '#e2d9c4']].map((c) => c.map(hex)), MOSS = ['#2f4a30', '#4f7038', '#86a04a'].map(hex), RED = [['#4a2a30', '#7c4a3c', '#b0744e', '#d6a26c', '#f2cf98'], ['#523230', '#8a5842', '#bc8458', '#dfb07a', '#f8dca8']].map((c) => c.map(hex)), SNOW = ['#8f9cc4', '#c6d2e8', '#f2f6fc', '#ffffff'].map(hex);
  // Uslubi foydalanuvchi namunalaridan: yirik qirrali bloklar, qirrasi yorug', soya yoni to'q, chuqur yoriqlar, tagida mayda toshlar.
  // slab — yon tomonlari n ta, usti tekis (qiyaligi lean), burchaklari yo'nilgan blok; a — yarim o'lchamlari, top — balandligi
  function slab(c, a, top, n, rnd, q = {}, lean = [0, 0], taper = 0.18) {
    const P = [], yaw = q.yaw ?? rnd(0, TAU), up = unit([lean[0], lean[1], 1]), peak = [c[0], c[1], c[2] + top];
    P.push([up, dot(up, peak)]);
    for (let i = 0; i < n; i++) {
      const t = yaw + (i + rnd(-0.16, 0.16)) / n * TAU, h = [Math.cos(t), Math.sin(t), 0], e = Math.hypot(h[0] * a[0], h[1] * a[1]) * rnd(0.86, 1.02), m = unit([h[0], h[1], taper * rnd(0.4, 1.5)]);
      P.push([m, dot(m, [c[0] + h[0] * e, c[1] + h[1] * e, c[2]])]);
      const k = unit([h[0], h[1], rnd(0.75, 1.3)]), at = [c[0] + h[0] * (e - taper * top), c[1] + h[1] * (e - taper * top), c[2] + top - (h[0] * lean[0] + h[1] * lean[1]) * e]; P.push([k, dot(k, at) - rnd(0.35, 1.1)]);   // yo'nilgan qirra
    }
    P.push([[0, 0, -1], -c[2] + 0.6]);
    return solid([c[0], c[1], c[2] + top / 2], Math.hypot(Math.max(a[0], a[1]) * 1.1, top / 2 + 1), P, 'rock', q);
  }
  const ROCKS = 10;
  function rock(v, s, snow, dry) {
    const rnd = random(v * 1301 + 77), S = []; let f = 0;
    const put = (x, y, z, a, b, h, n, lean, taper, yaw) => S.push(slab([x, y, z], [a, b], h, n, rnd, { f: f++, gap: 0.6, yaw }, lean, taper));
    const spire = (x, y, r, h, l) => S.push(prism([x, y, -0.5], unit([l[0], l[1], 1]), r, h, 5, 'rock', rnd, { f: f++, gap: 0.6 }, 0.75, 0.12));
    if (v === 0) { put(0, 0, 0, 8.4, 7.6, 10.5, 7, [0.16, -0.1], 0.3); put(7, 3.5, 0, 3.4, 3, 4.2, 6, [-0.1, 0.2], 0.25); }                                      // gumbaz
    else if (v === 1) { put(0.5, 0, 0, 9, 7.6, 4.4, 7, [0.05, 0], 0.08); put(-0.6, -0.4, 3.9, 7.6, 6.6, 3.8, 6, [-0.06, 0.05], 0.06); put(-1.2, 0.2, 7.2, 5.8, 5, 3.2, 7, [0.1, 0.06], 0.1); }   // taxlangan plitalar
    else if (v === 2) { spire(-1, -1, 4.2, 15, [0.05, -0.03]); spire(4.4, -1.6, 3.2, 10.4, [0.16, -0.1]); spire(-2.4, 4.6, 3, 9, [-0.08, 0.16]); put(3.6, 4, 0, 3.3, 3, 4.4, 6, [0.1, 0.1], 0.2); }     // cho'qqilar
    else if (v === 3) { put(-0.5, -0.5, 0, 7.8, 7, 9, 4, [0.12, 0.08], 0.07, 0.25); put(6.4, 4.6, 0, 3.6, 3.2, 4.6, 5, [0.1, -0.1], 0.1); }                              // xarsang kub
    else if (v === 4) { put(0, 0, 0, 9, 6, 8.6, 5, [0.62, -0.14], 0.12, 0.5); put(-5.6, 5, 0, 3.4, 3, 3.8, 6, [0.1, 0], 0.2); }                                          // qiya pona
    else if (v === 5) { put(-3.6, -2.4, 0, 5, 4.6, 6, 6, [0, 0.1], 0.22); put(4, -2.6, 0, 4.6, 4.4, 5.4, 6, [0.1, 0], 0.22); put(0, 4, 0, 4.8, 4.2, 5, 6, [-0.1, 0], 0.22); put(0, -0.8, 4.8, 4.4, 4, 5, 6, [0.08, 0.1], 0.24); }   // uyum
    else if (v === 6) { put(-1.6, -1.6, 0, 6, 5.4, 12.5, 6, [0.1, 0.16], 0.1); put(4.4, 0.4, 0, 4.2, 4.4, 8, 5, [0.14, 0], 0.09); put(0.4, 5.2, 0, 4.4, 3.4, 5, 5, [0, 0.18], 0.1); }                       // zinasimon ustunlar
    else if (v === 7) { put(0, 0, 0, 9.4, 6.4, 5, 6, [0.08, 0.05], 0.14); put(7.6, -3.4, 0, 2.6, 2.4, 3, 6, [0, 0], 0.2); }                                              // past yassi tosh
    else if (v === 8) { put(-3, -1, 0, 6.4, 6, 8.6, 6, [-0.12, 0.2], 0.22); put(4.4, 1, 0, 5, 5.4, 6.2, 6, [0.26, 0.04], 0.2); }                                         // yorilgan juftlik
    else { put(0, -0.4, 0, 6.6, 6, 7.4, 6, [0, 0.06], -0.06); put(0.6, -0.4, 6.8, 7.8, 6.8, 3.6, 7, [0.14, -0.06], 0.04); put(-5.4, 5, 0, 3, 2.8, 3.4, 6, [0.1, 0.1], 0.2); }                  // qalpoqli qoya
    const R = Math.max(...S.map((q) => Math.hypot(q.c[0], q.c[1]) + q.r * 0.55)), a0 = rnd(0, TAU);
    for (let i = 0; i < 7; i++) { const a = a0 + i * 0.9 + rnd(-0.3, 0.3), r = rnd(0.9, 2), d = R * rnd(0.9, 1.12); S.push(boulder([Math.cos(a) * d, Math.sin(a) * d, 0], [r, r, r * 0.85], 9, rnd, 'rock', { f: i + 9, gap: 0.5, small: 1 })); }
    const C = (dry ? RED : ROCK)[v % 2], fine = s > 2, damp = [0.66, 0.6, 0.9, 0.72, 0.74, 0.85, 0.66, 0.6, 0.8, 0.6][v];   // damp — mox chegarasi: kichigi ko'proq
    return draw(S, s, (q, p, n, i) => {
      const [x, y, z] = p, big = n3(x * 0.3 + v * 3, y * 0.3 + q.f * 2, z * 0.3), grain = n3(x * 1.8 + 5, y * 1.8, z * 1.8 + v), top = n[2] > 0.72;
      // uch tus aniq ajraladi: och usti, o'rtacha yorug' yoni, to'q soya yoni
      let t = 0.06 + 0.4 * i.nl * (0.35 + 0.65 * i.sun) + (top ? 0.2 : 0) + 0.08 * n[dusk() ? 0 : 1]; t *= 0.55 + 0.45 * i.ao;
      t += (big - 0.5) * 0.16 + (grain - 0.5) * 0.1 + ((i.pl * 5 + q.f) % 3 - 1) * 0.025;
      if (!q.small) {   // siniq yoriqlar: ichi qora, bir cheti yorug'
        const u = x * 0.8 - y * 0.6 + (n3(x * 0.45 + q.f * 3, y * 0.45, z * 0.4) - 0.5) * 5, w = z * 1.1 + (x + y) * 0.12 + (n3(x * 0.4, y * 0.4 + q.f, 7) - 0.5) * 3, m = fine ? 0.17 : 0.3;
        const c1 = Math.abs(((u + q.f * 2.3) % 7.2 + 7.2) % 7.2 - 3.6), c2 = Math.abs(((w + q.f) % 5.4 + 5.4) % 5.4 - 2.7);
        if (c1 < m && big > 0.36) t -= 0.24; else if (c1 < m * 2.2 && big > 0.36) t += 0.07;
        if (!top && c2 < m && big < 0.6) t -= 0.18;
      }
      if (i.edge < (fine ? 0.2 : 0.34)) t += n[2] > 0.3 ? 0.27 : i.nl > 0.2 ? 0.14 : 0.04;                    // yorug' qirra
      if (z < 1.6) t -= (1.6 - z) * 0.09;
      if (snow && n[2] + (big - 0.5) * 0.7 > 0.6 && (i.edge > 0.25 || grain > 0.5)) return ramp(SNOW, 0.16 + 0.8 * i.nl * (0.35 + 0.65 * i.sun) * (0.6 + 0.4 * i.ao) + (grain - 0.5) * 0.15);
      const c = ramp(C, t); if (snow || dry) return c;
      const wet = n3(x * 0.42 + 20, y * 0.42 + v * 2, z * 0.42) + (grain - 0.5) * 0.4 + (n[2] - 0.5) * 0.22 + (i.ao < 0.7 ? 0.05 : 0);
      return wet > damp ? ramp(MOSS, clip(t * 1.25 + (grain - 0.5) * 0.3, 0.02, 0.98)) : c;
    }, fine ? 3 : 2);
  }

  // ---------- Daraxt ----------
  // turlari: 0 — keng eman, 1 — archa, 2 — ikki shoxli eman, 3 — qayin, 4 — ingichka archa, 5 — baland eman
  const KIND = ['oak', 'fir', 'elm', 'birch', 'fir', 'oak'];
  const DRY = ['palm', 'cactus', 'saxaul', 'palm', 'saxaul', 'cactus'];   // cho'l (pre 'd'): 0 va 3 — palma, faqat suv yonida (WorldView._tree_key)
  const WOODS = {   // Look.pre: kunduz, tong, shom, kuz, qish
    '': { oak: ['#12343a', '#1c5744', '#37803e', '#76ae40', '#c0dc58'], elm: ['#183c38', '#2a663c', '#558f38', '#97bc42', '#d8e868'], birch: ['#2a5434', '#4c8438', '#7eb040', '#b4d654', '#e6f488'], fir: ['#0e2e38', '#184c44', '#2c704a', '#5a9a4c', '#a0c85e'] },
    t: { oak: ['#3a5a58', '#54786a', '#759880', '#9cba98', '#c6d8b4'], elm: ['#42645a', '#64886e', '#88a884', '#aec69c', '#d2e0ba'], birch: ['#54725e', '#7c9a76', '#a2ba8c', '#c8d8a6', '#e8eec8'], fir: ['#30505a', '#446a6c', '#5e867e', '#82a498', '#aac4b2'] },
    s: { oak: ['#2c2228', '#4c3630', '#745030', '#a27638', '#d0a04c'], elm: ['#321f28', '#583230', '#864a32', '#b46c3c', '#de9c54'], birch: ['#3c2a26', '#66482c', '#967032', '#c89a40', '#f0c860'], fir: ['#1c1c26', '#2e2e30', '#484534', '#6c643e', '#968a50'] },
    k: { oak: ['#5a1c34', '#96303a', '#cc4c36', '#ee7c40', '#fcb262'], elm: ['#6a2c2c', '#a84e2c', '#dc7e30', '#f6ae48', '#ffd87a'], birch: ['#7a4420', '#b47424', '#e6a632', '#fcd050', '#fff092'], fir: ['#142e36', '#244c42', '#3c6c48', '#628e54', '#94b46c'] },
    w: { oak: ['#26404e', '#3c6070', '#58808e', '#7ea2ac', '#a8c6cc'], elm: ['#2c4650', '#466a72', '#66898e', '#8caaac', '#b6cfd0'], birch: ['#3a525c', '#5a7880', '#7c989c', '#a2babc', '#c8dadc'], fir: ['#142c3a', '#224854', '#34646a', '#548486', '#80a8a6'] },
    d: { palm: ['#1c4a34', '#327040', '#58964a', '#8cbc56', '#c8e07a'], cactus: ['#1e4a3e', '#2e6c4c', '#4a8c58', '#78ae68', '#b4d48c'], saxaul: ['#4a4a34', '#6a6a42', '#8e8c56', '#b2ac70', '#d4cc94'] },
  };
  const BARK = ['#2b1d24', '#4a3230', '#6f4c3a', '#97704e'].map(hex), PALE = ['#6a6470', '#a8a29c', '#d8d2c4', '#f4f0e4'].map(hex), leaf = {}; for (const k in WOODS) for (const q in WOODS[k]) leaf[k + q] = WOODS[k][q].map(hex);
  const BLOOM = ['#a83a5a', '#f07a8c', '#ffd0c4'].map(hex), shapes = new Map();
  function shape(v, dry) {
    const key = v + (dry ? 10 : 0); if (shapes.has(key)) return shapes.get(key); const kind = (dry ? DRY : KIND)[v], rnd = random(v * 733 + 211), S = [], up = [0, 0, 1];
    const trunk = (r, h, w = up, p = [0, 0, -0.5]) => S.push(prism(p, unit(w), r, h, 8, 'bark', rnd, { pale: kind === 'birch' }, 0, 0.05));
    const roots = (r) => { for (let i = 0; i < 4; i++) { const a = i / 4 * TAU + rnd(-0.3, 0.3); S.push(prism([Math.cos(a) * r, Math.sin(a) * r, 1.4], unit([Math.cos(a), Math.sin(a), -0.62]), r * 0.46, r * 1.7, 7, 'bark', rnd, { pale: kind === 'birch' }, 0.5, 0.2)); } };
    if (kind === 'palm') {
      // egilgan tana va pastga osilgan barglar
      const top = v ? 21 : 25, a0 = rnd(0, TAU), bend = v ? 3.4 : 2.2; let p = [0, 0, -0.5];
      for (let i = 0; i < 7; i++) { const k = (i + 1) / 7, n = [Math.cos(a0) * bend * k * k, Math.sin(a0) * bend * k * k, top * k], d = [n[0] - p[0], n[1] - p[1], n[2] - p[2]]; S.push(prism(p, unit(d), 1.35 - 0.5 * k, Math.hypot(...d) + 0.5, 8, 'bark', rnd, { gap: 0.4 }, 0, -0.12)); p = n; }
      roots(1.1);
      for (let i = 0; i < 11; i++) {
        const a = a0 + i / 11 * TAU + rnd(-0.15, 0.15), up0 = i % 2 ? 0.75 : 0.25, l = rnd(3, 3.7); let c = [...p], h = up0;
        for (let j = 0; j < 4; j++) { const w = unit([Math.cos(a), Math.sin(a), h]), m = c.map((x, k) => x + w[k] * l * 0.45); S.push(ell(m, [[1, 1.35, 1.15, 0.6][j], 0.34, l * 0.62], w, 'leaf', { frond: 1, gap: 0.5 })); c = c.map((x, k) => x + w[k] * l * 0.86); h -= 0.62; }
      }
      for (let i = 0; i < 4; i++) { const a = rnd(0, TAU); S.push(ell([p[0] + Math.cos(a) * 1.1, p[1] + Math.sin(a) * 1.1, p[2] - 1], [0.8, 0.8, 0.8], up, 'bark')); }
    } else if (kind === 'cactus') {
      const stem = (q, w, r, h) => S.push(prism(q, unit(w), r, h, 9, 'leaf', rnd, { rib: 1, gap: 0.6 }, 0.9));
      const H = v === 1 ? 18 : 13; stem([0, 0, -0.5], up, 2.1, H);
      const arms = v === 1 ? [[-0.75, 6, 7], [2.4, 8.5, 5.5]] : [[2.3, 5, 5], [-0.8, 4, 6.5], [0.8, 6.5, 3.5]];
      for (const [a, z, h] of arms) { const d = [Math.cos(a), Math.sin(a)]; stem([d[0] * 1.2, d[1] * 1.2, z], [d[0], d[1], 0.25], 1.15, 4); stem([d[0] * 4.4, d[1] * 4.4, z + 0.3], up, 1.3, h); }
      S.push(ell([0, 0, H - 0.3], [0.8, 0.8, 0.7], up, 'bloom'));
    } else if (kind === 'saxaul') {
      // qiyshiq quruq shoxlar, uchida siyrak ko'katlar
      const n = v === 2 ? 6 : 5; roots(1.2);
      for (let i = 0; i < n; i++) {
        const a = i / n * TAU + rnd(-0.3, 0.3), w = unit([Math.cos(a) * rnd(0.4, 0.8), Math.sin(a) * rnd(0.4, 0.8), 1]), l = rnd(5, 7), e = w.map((x) => x * l), w2 = unit([w[0] + rnd(-0.6, 0.6), w[1] + rnd(-0.6, 0.6), 0.8]), l2 = rnd(3.5, 5.5), f = e.map((x, k) => x + w2[k] * l2);
        trunk(0.95, l + 0.5, w); trunk(0.6, l2 + 0.4, w2, e);
        for (let j = 0; j < 7; j++) { const r = rnd(1, 1.9), c = [f[0] + rnd(-2.4, 2.4), f[1] + rnd(-2.4, 2.4), f[2] + rnd(-1.6, 1.8)]; S.push(ell(c, [r, r, r * 0.6], unit([rnd(-0.4, 0.4), rnd(-0.4, 0.4), 1]), 'leaf', { lobe: [0, 0, 7], gap: 0.8 })); }
      }
    } else if (kind === 'fir') {
      const slim = v === 4, T = slim ? 8 : 7, R = slim ? 6.6 : 8.8, top = slim ? 29 : 27; trunk(1.25, 8); roots(1.2);
      for (let t = 0; t < T; t++) {
        const k = t / T, z = 5.5 + (top - 7) * k ** 0.92, r = R * (1 - k) ** 0.9 + 1, n = Math.max(5, Math.round(10 - t * 0.8)), a0 = rnd(0, TAU);
        S.push(ell([0, 0, z + 0.8], [r * 0.55, r * 0.55, 2.4], up, 'leaf', { crown: 0.3, dark: 0.12 }));
        for (let i = 0; i < n; i++) { const a = a0 + (i + rnd(-0.2, 0.2)) / n * TAU, l = r * rnd(0.86, 1.1), d = unit([Math.cos(a), Math.sin(a), -0.52]); S.push(ell([d[0] * l * 0.52, d[1] * l * 0.52, z + 1.2 + d[2] * l * 0.5], [r * 0.2 + 0.55, 0.95 + r * 0.05, l * 0.56], d, 'leaf', { needle: d, out: l, gap: 0.6 })); }
      }
      S.push(ell([0, 0, top - 0.6], [0.8, 0.8, 2.6], up, 'leaf', { needle: up, out: 1 }));
    } else {
      // tojning yirik bo'laklari: [x, y, z, radius]
      const lobes = { 0: [[0, 0, 19, 6.4], [5.2, 1.4, 14.6, 5], [-4.4, 3.4, 15, 5], [0.6, -5.4, 15.4, 4.8], [1.6, 5.6, 13.6, 4.4], [-5, -2.6, 15.6, 4.4], [5, -4, 16.4, 4]], 2: [[3.6, -3, 19.4, 5.2], [-3.6, 3.4, 16.4, 5.4], [5.4, 1.6, 14.4, 4.4], [0.4, 0, 21.6, 4.2], [-1.6, -4.6, 15, 4.2], [1.4, 5.4, 13.6, 4]], 3: [[0, 0, 24, 3.6], [1.4, -1.2, 19.8, 4.4], [-1.6, 1.8, 17, 4.6], [2.6, 1.6, 14.4, 4], [-2, -2.4, 13.8, 3.6]], 5: [[0, 0, 24, 5], [3, -1.8, 19.4, 5], [-3, 2.4, 18.4, 5.2], [3.4, 3, 14.6, 4.6], [-2.6, -3.6, 15, 4.6], [0.6, 0.4, 14, 5]] }[v];
      // foydalanuvchi namunasi: yirik barg to'dalari orasidan shoxlar ko'rinadi, ildizlari yerga yoyilgan
      if (kind === 'birch') { trunk(1.05, 17, [0.04, -0.03, 1]); trunk(0.6, 8, [0.4, 0.25, 1], [0.3, 0.2, 8]); roots(0.9); } else { trunk(v === 0 ? 2.1 : 1.8, 12); trunk(1.05, 10, [0.75, -0.5, 1], [0, 0, 4.5]); trunk(1, 10, [-0.7, 0.7, 1], [0, 0, 4.8]); trunk(0.8, 8, [0.7, 0.75, 1], [0, 0, 5.5]); roots(2.3); }
      for (const [x, y, z, r] of lobes) {
        S.push(ell([x, y, z], [r * 0.86, r * 0.86, r * 0.78], up, 'leaf', { crown: 1, dark: 0.16, lobe: [x, y, z] })); const n = Math.round(r * 2.7);
        for (let i = 0; i < n; i++) { const h = 1 - (i + 0.5) / n * 1.62, q = Math.sqrt(1 - h * h), a = i * 2.39996 + rnd(-0.3, 0.3), d = [Math.cos(a) * q, Math.sin(a) * q, h], b = r * rnd(0.34, 0.52); S.push(ell([x + d[0] * r * 0.84, y + d[1] * r * 0.84, z + d[2] * r * 0.74], [b, b, b * 0.72], unit([d[0], d[1], d[2] + 0.8]), 'leaf', { lobe: [x, y, z], gap: 1 })); }
      }
    }
    shapes.set(key, S); return S;
  }
  function tree(v, s, pre) {
    const dry = pre === 'd', S = shape(v, dry), C = leaf[pre + (dry ? DRY : KIND)[v]], snow = pre === 'w', fine = s > 2, top = Math.max(...S.map((q) => q.c[2]));
    return draw(S, s, (q, p, n, i) => {
      const [x, y, z] = p, g = n3(x * 1.5 + v * 5, y * 1.5, z * 1.5);
      if (q.mat === 'bloom') return ramp(BLOOM, 0.3 + 0.6 * i.nl);
      if (q.mat === 'bark') { const B = q.pale ? PALE : BARK; let t = 0.12 + 0.6 * i.nl * (0.35 + 0.65 * i.sun) + 0.22 * i.ao + (n3(x * 2.6, y * 2.6, z * 0.5) - 0.5) * 0.4; if (q.pale && n3(x * 0.8 + 3, y * 0.8, z * 2.4) > 0.63) t = 0; return ramp(B, t); }
      const m = q.needle ? unit([n[0] + p[0] / q.out * 0.5, n[1] + p[1] / q.out * 0.5, n[2] + 0.25]) : q.lobe ? unit([n[0] + (x - q.lobe[0]) * 0.14, n[1] + (y - q.lobe[1]) * 0.14, n[2] + (z - q.lobe[2]) * 0.14]) : n;
      let t = 0.06 + 0.56 * Math.max(0, dot(m, light())) * (0.42 + 0.58 * i.sun) + 0.1 * Math.max(0, m[2]) + 0.16 * z / top - (q.dark || 0); t *= 0.66 + 0.34 * i.ao;
      if (q.lobe) { const u = (z - q.lobe[2]) * 0.034 + (dot([x - q.lobe[0], y - q.lobe[1], 0], light()) * 0.022); t = t * 0.92 + clip(u, -0.16, 0.18) + (i.sun && n[2] > 0.55 ? 0.07 : 0); }   // har to'daning usti sarg'ish yorug', osti to'q ko'kish
      const w = q.needle ? n3(x * 2.2 + z, y * 2.2 - z, z * 0.9 + 3) : fine ? n3(x * 2.6 + 7, y * 2.6, z * 2.6 + v) : g; t += (w - 0.5) * (q.rib ? 0.1 : fine ? 0.34 : 0.24); if (q.rib && i.edge < 0.22) t += 0.16; if (q.frond) t += 0.07;   // barg va igna donadorligi
      if (snow && n[2] + (g - 0.5) * 0.8 > (q.needle ? 0.62 : 0.6) && i.ao > 0.45) return ramp(SNOW, 0.2 + 0.7 * i.nl * (0.4 + 0.6 * i.sun));
      return ramp(C, Math.floor(clip(t, 0, 0.99) * 8 + 0.5) / 8);                                              // pog'onali ranglar: piksel-art ko'rinishi
    }, fine ? 3 : 2);
  }
  // ---------- O'rmon detallari ----------
  // Uslubi foydalanuvchi namunasidan: g'o'la, to'nka, singan shox, qo'ziqorin, buta. Faqat ko'rinish, daraxt katagida yotadi (WorldView._litter)
  // 0 — moxli g'o'la, 1 — qayin g'o'lasi, 2 — ichi kovak singan g'o'la, 3 — ayri shox, 4 — keng to'nka, 5 — singan to'nka, 6 — g'o'la uyumi, 7 — buta, 8 — qo'ziqorinli kichik to'nka, 9 — tosh va maysa
  const LITTER = 10, CUT = ['#7a4f2c', '#b07c40', '#d8a85c', '#f0cd84'].map(hex), CAP = ['#5e2420', '#a8432c', '#d8703c', '#f4b072'].map(hex);
  function litter(v, s, pre) {
    const rnd = random(v * 617 + 91), S = [], dry = pre === 'd', snow = pre === 'w', C = leaf[pre + (dry ? 'saxaul' : 'elm')], up = [0, 0, 1]; let f = 0;
    const log = (x, y, a, r, h, q = {}, z = r * 0.8, tilt = 0) => { const w = unit([Math.cos(a), Math.sin(a), tilt]); S.push(prism([x - w[0] * h / 2, y - w[1] * h / 2, z - w[2] * h / 2], w, r, h, 10, 'bark', rnd, { id: f++, r0: r, gap: 0.6, lie: 1, ...q })); return w; };
    const jag = (x, y, z, w, r, n = 5) => { const [a, b] = basis(w); for (let i = 0; i < n; i++) { const t = i / n * TAU + rnd(-0.3, 0.3), k = r * 0.62; S.push(prism([x + (a[0] * Math.cos(t) + b[0] * Math.sin(t)) * k, y + (a[1] * Math.cos(t) + b[1] * Math.sin(t)) * k, z + (a[2] * Math.cos(t) + b[2] * Math.sin(t)) * k], w, r * 0.42, rnd(1.4, 3.4), 5, 'bark', rnd, { id: f++, gap: 0.6 }, 0.6)); } };
    const sprig = (x, y, z = 0.6, n = 5) => { for (let i = 0; i < n; i++) { const a = i / n * TAU + rnd(-0.4, 0.4), d = unit([Math.cos(a), Math.sin(a), 0.7]); S.push(ell([x + d[0] * 1.1, y + d[1] * 1.1, z + d[2] * 0.9], [0.75, 0.32, 1.15], d, 'leaf', { gap: 0.5, id: f++ })); } };
    const cap = (x, y, r, z) => { S.push(prism([x, y, z - 0.3], up, r * 0.34, r * 1.1 + 0.3, 6, 'stem', rnd, { id: f++, gap: 0.4 })); S.push(ell([x, y, z + r * 1.05], [r, r, r * 0.62], up, 'cap', { id: f++, gap: 0.4 })); };
    const stump = (x, y, r, h) => { S.push(prism([x, y, -0.4], up, r, h, 11, 'bark', rnd, { id: f++, r0: r, gap: 0.6 }, 0, 0.12)); for (let i = 0; i < 6; i++) { const a = i / 6 * TAU + rnd(-0.3, 0.3); S.push(prism([x + Math.cos(a) * r * 0.75, y + Math.sin(a) * r * 0.75, r * 0.62], unit([Math.cos(a), Math.sin(a), -0.5]), r * 0.34, r * rnd(0.8, 1.25), 6, 'bark', rnd, { id: f++, gap: 0.6 }, 0.5)); } };
    const pebble = (x, y, r) => S.push(boulder([x, y, 0], [r, r, r * 0.85], 9, rnd, 'stone', { id: f++, gap: 0.5 }));
    if (v === 0) { log(0, 0, 1.75, 2.3, 13, { moss: 1 }); log(1.6, -2.4, 0.5, 0.8, 3.6, {}, 2.6, 0.7); sprig(3.4, 1.4); sprig(-2.8, -3); pebble(-2.6, 4.4, 1.1); }
    else if (v === 1) { log(0, 0, 0.12, 2, 13.5, { pale: 1 }); sprig(-1, 3.2); sprig(3.6, -2.8); }
    else if (v === 2) { const w = log(0, 0, 1.4, 2.7, 10, { hollow: 1, moss: 0.6 }); jag(-w[0] * 4.6, -w[1] * 4.6, 2.1, [-w[0], -w[1], 0.1], 2.6, 6); sprig(3.2, -1); cap(3.4, 2.8, 1.2, 0); cap(4.6, 1.4, 0.85, 0); }
    else if (v === 3) { log(0, 0, 0.35, 1.2, 12, {}, 1.2, 0.08); log(2.6, 2.8, 1.35, 0.8, 6.4, {}, 1.8, 0.35); log(-1.4, -2.4, -1, 0.65, 5.4, {}, 2.4, 0.6); sprig(3.6, 5.8, 2.6, 4); sprig(-2.8, -4.4, 3.4, 4); }
    else if (v === 4) { stump(0, 0, 3.5, 4.6); sprig(4.4, 1.8); sprig(0.6, 5, 0.4, 4); }
    else if (v === 5) { stump(0, 0, 2.8, 5.4); jag(0, 0, 4.6, up, 2.8, 7); log(4.6, 3, 0.4, 0.9, 5, {}, 0.8); sprig(-1.4, 4.6); }
    else if (v === 6) { for (const [x, z] of [[-3.6, 0], [0, 0], [3.6, 0], [-1.8, 3], [1.8, 3], [0, 6]]) log(x, rnd(-0.6, 0.6), 1.571 + rnd(-0.04, 0.04), 1.85, 9 + rnd(-0.8, 0.8), {}, z + 1.6); sprig(6.4, 1.6); }
    else if (v === 7) { for (let i = 0; i < 20; i++) { const h = 1 - i / 20 * 1.1, q = Math.sqrt(Math.max(0, 1 - h * h)), a = i * 2.4, b = rnd(1.4, 2.1); S.push(ell([Math.cos(a) * q * 4.4, Math.sin(a) * q * 4.4, 2.2 + h * 3.2], [b, b, b * 0.72], unit([Math.cos(a) * q, Math.sin(a) * q, h + 0.7]), 'leaf', { id: f++, gap: 0.8, bush: 1 })); } }
    else if (v === 8) { stump(0, 0, 2.3, 3.2); cap(3.4, 1.6, 1.5, 0); cap(2, 3.8, 1.1, 0); cap(4.6, 3.2, 0.8, 0); sprig(-2.4, 3.2, 0.4, 4); }
    else { pebble(0, 0, 2.4); pebble(2.8, 1.2, 1.4); pebble(0.6, 3, 1); sprig(-2.4, 1.4); sprig(1.6, -2.8, 0.5, 4); sprig(3.4, 3.4, 0.4, 4); }
    return draw(S, s, (q, p, n, i) => {
      const [x, y, z] = p, g = n3(x * 1.6 + v * 5, y * 1.6, z * 1.6), lit = i.nl * (0.35 + 0.65 * i.sun);
      if (snow && n[2] > 0.62 + (g - 0.5) * 0.5 && q.mat !== 'stem') return ramp(SNOW, 0.25 + 0.65 * lit);
      if (q.mat === 'leaf') return ramp(C, Math.floor(clip(0.16 + 0.55 * lit + 0.16 * n[2] + (q.bush ? (z - 3) * 0.05 : 0.1) + (g - 0.5) * 0.24, 0, 0.99) * 8 + 0.5) / 8);
      if (q.mat === 'cap') return n3(x * 2.2 + q.id, y * 2.2, z * 2) > 0.7 ? CAP[3] : ramp(CAP, 0.15 + 0.7 * lit);
      if (q.mat === 'stem') return ramp(PALE, 0.4 + 0.5 * lit);
      if (q.mat === 'stone') return ramp(ROCK[0], 0.1 + 0.6 * lit + 0.1 * n[2] + (i.edge < 0.3 ? 0.16 : 0));
      const w = q.w, d = [p[0] - q.p[0], p[1] - q.p[1], p[2] - q.p[2]], h = dot(d, w), e = Math.sqrt(Math.max(0, dot(d, d) - h * h)) / (q.r0 || 9);
      if (q.r0 && Math.abs(dot(n, w)) > 0.95) {   // kesilgan joyi: yillik halqalar yoki kovak
        if (q.hollow && e < 0.68) return ramp(BARK, 0.02 + (e > 0.5 ? 0.12 : 0));
        if (e > 0.86) return ramp(q.pale ? PALE : BARK, 0.35 + 0.3 * lit);
        return ramp(CUT, 0.42 + 0.42 * lit + (Math.abs((e * 3.2) % 1 - 0.5) < 0.17 ? -0.2 : 0.04) + (g - 0.5) * 0.12);
      }
      const [a, b] = basis(w), t0 = Math.atan2(dot(d, b), dot(d, a)); let t = 0.14 + 0.62 * lit + 0.16 * i.ao + (n3(t0 * 2.6 + q.id * 3, h * 0.42, q.id) - 0.5) * 0.62;   // bo'ylama po'stloq
      if (q.pale) { t = 0.25 + 0.62 * lit + 0.1 * i.ao; if (n3(h * 1.7, t0 * 0.9 + 4, 2) > 0.64) t = 0; return ramp(PALE, t); }
      if (q.moss && !dry && n[2] > 0.25 && n3(x * 0.4 + 6, y * 0.4, 3) + (g - 0.5) * 0.4 > 0.68 - 0.16 * q.moss) return ramp(MOSS, 0.2 + 0.75 * lit + (g - 0.5) * 0.4);
      return ramp(dry ? DUST : WOOD, t);
    }, s > 2 ? 3 : 2);
  }
  const WOOD = ['#2e1c1a', '#5a3826', '#8a5c36', '#b98a50', '#dcb478'].map(hex), DUST = ['#4a3428', '#7c5c44', '#a88862', '#ccae84', '#ead2a8'].map(hex);
  return { tree, rock, litter, LITTER, ROCKS, ore, bed, KINDS: KIND.length, PRE: Object.keys(WOODS), one: (k, s) => k === 'tree' ? tree(0, s, '') : k === 'rock' ? rock(6, s, 0) : ore(5, 1, 'ore', s, true) };
};
