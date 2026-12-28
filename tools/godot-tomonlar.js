// Har obyektning hamma tomondan ko'rinishi: node tools/godot-tomonlar.js papka [tur ...]
// Har turga bitta PNG: 4x4 katak, 16 yo'nalish (22.5 darajadan, 0 — ekranda o'ngga), hammasi bir xil masshtabda. Turlarsiz — hammasi; QISM=i/n — ro'yxatning bir bo'lagi.
'use strict';
const fs = require('fs'), path = require('path'), os = require('os'), Module = require('module'), gen = path.join(__dirname, 'godot-sprites.js');
let src = fs.readFileSync(gen, 'utf8'); src = src.slice(0, src.indexOf('if (!isMainThread) {')).replace(/^#!.*/, '');
src += `
const kinds = (ctx) => [...new Set([...Object.keys(TB.UNITS), ...Object.keys(CARS3.crews), ...Object.keys(TB.BUILDINGS).filter((k) => k !== "bridge"), ...ctx.GODOT_KINDS, "wall_l", "house2", "house3"])];
module.exports = (dir, out, want, part) => {
  const ctx = load(dir); TB = ctx.TB; M = TB.VX.M; NEWB = require('./godot-buildings.js')(TB); CARS3 = require('./godot-vehicles.js')(TB); DRESS = require('./godot-dress.js')(TB); MAIL = require('./godot-armour.js')(TB); LEG = require('./godot-legion.js')(TB, CARS3, NEWB, require('./godot-robots.js')(TB)); sharpen(true);
  const N = 192, FIT = 184, V = 16, e = { fine: 1, line: 1, gain: 1.12 };
  const turn = (list, fixed, s, t, extra) => {
    const l = list.map(([m, a, o, [X, Y, z]]) => { const g = fixed ? a + t : t, h = t; return { m, ang: g, o, at: [X * Math.cos(h) - Y * Math.sin(h), X * Math.sin(h) + Y * Math.cos(h), z] }; }), im = []; let b = [1e9, 1e9, -1e9, -1e9];
    for (const { m, ang, o, at } of l) { const r = trim(render(m, ang, { noShadow: true, ...o, ...extra, scale: s, lift: at[2] * s, occ: l, at })), x = Math.round((at[0] - at[1]) * s), y = Math.round((at[0] + at[1]) / 2 * s); if (!r) continue; im.push([r, x, y]); b = [Math.min(b[0], x - r.ox), Math.min(b[1], y - r.oy), Math.max(b[2], x - r.ox + r.w), Math.max(b[3], y - r.oy + r.h)]; }
    return { im, b };
  };
  const all = want.length ? want : kinds(ctx).filter((k) => !/^(tree|rock|ore|well)$/.test(k)).filter((_, i) => i % part[1] === part[0]);
  for (const k of all) {
    if (fs.existsSync(path.join(out, k + '.png'))) continue;
    const fixed = TB.VXB.has(k) || /^wall(_l)?$/.test(k), P = parts(k), A = [...Array(V).keys()].map((i) => -Math.PI / 4 + i * Math.PI * 2 / V);
    let w = 0, u = 1e9, d = -1e9; for (const t of A) { const b = turn(P, fixed, 1, t, { ...e, fine: 0 }).b; w = Math.max(w, -b[0], b[2]); u = Math.min(u, b[1]); d = Math.max(d, b[3]); }   // burilganda sakramasin: markaz va masshtab umumiy
    const s = FIT / Math.max(2 * w, d - u), im = new Uint8Array(N * 4 * N * 4 * 4);
    A.forEach((t, i) => { const c = new Uint8Array(N * N * 4), q = turn(P, fixed, s, t, e); for (const [r, X, Y] of q.im) over(c, N, N, r, N / 2 + X, Math.round(N / 2 - (u + d) / 2 * s) + Y, legion(k) ? GOLD8 : undefined); for (let y = 0; y < N; y++) im.set(c.subarray(y * N * 4, (y + 1) * N * 4), (((i >> 2) * N + y) * N * 4 + (i & 3) * N) * 4); });
    fs.writeFileSync(path.join(out, k + '.png'), png(N * 4, N * 4, im)); console.log(k);
  }
};
const GOLD8 = [1.15, 0.86, 0.02];`;
const mod = new Module(gen, null); mod.filename = gen; mod.paths = Module._nodeModulePaths(path.dirname(gen)); mod._compile(src, gen);
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tv-')), out = path.resolve(process.argv[2]); fs.mkdirSync(out, { recursive: true });
require('child_process').execFileSync('tar', ['xzf', path.join(os.homedir(), 'Downloads/temir-vodiy-brauzer-arxiv.tar.gz'), '-C', tmp]);
mod.exports(path.join(tmp, fs.readdirSync(tmp)[0]), out, process.argv.slice(3), (process.env.QISM || '0/1').split('/').map(Number)); fs.rmSync(tmp, { recursive: true });
