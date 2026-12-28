// O'yinning voksel modellarini Blender uchun 3D to'plamga (yuzalar va ranglar) aylantiradi: rolik.py shuni o'qiydi.
//   node tools/blender/eksport.js chiqish_papkasi [tur ...]
// Generator (tools/godot-sprites.js) o'zi yuklanadi, faqat rasm chizadigan oxirgi qismi ishlamaydi.
'use strict';
const fs = require('fs'), path = require('path'), os = require('os'), Module = require('module');
const out = path.resolve(process.argv[2]), only = process.argv.slice(3), gen = path.join(__dirname, '../godot-sprites.js');
let src = fs.readFileSync(gen, 'utf8'); src = src.slice(0, src.indexOf('if (!isMainThread) {'));
src += `
module.exports = (dir, fine) => {
  const ctx = load(dir); TB = ctx.TB; M = TB.VX.M; NEWB = require('./godot-buildings.js')(TB); CARS3 = require('./godot-vehicles.js')(TB); DRESS = require('./godot-dress.js')(TB); MAIL = require('./godot-armour.js')(TB); LEG = require('./godot-legion.js')(TB, CARS3, NEWB, require('./godot-robots.js')(TB)); sharpen(fine);
  return { TB, CARS3, parts, botO, legion, tip, GLOW, colors: (o) => o.car === 2 ? (o.team === 2 ? BLD : o.leg ? LBASE : BASE) : o.car === 3 ? (o.leg ? LBOT : BOT) : o.leg ? LCAR : CAR };
};`;
const mod = new Module(gen, null); mod.filename = gen; mod.paths = Module._nodeModulePaths(path.dirname(gen)); mod._compile(src, gen);
const arx = path.join(os.homedir(), 'Downloads/temir-vodiy-brauzer-arxiv.tar.gz'), tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tv-'));
require('child_process').execFileSync('tar', ['xzf', arx, '-C', tmp]);
const G = mod.exports(path.join(tmp, fs.readdirSync(tmp)[0]), process.env.MAYDA !== '0');

// Ko'rinadigan yuzalar: bir xil rangli qo'shni kataklar bitta to'rtburchakka birlashtiriladi
function mesh(m) {
  const S = [m.sx, m.sy, m.sz], q = [], v = [];
  for (let d = 0; d < 3; d++) for (const s of [1, -1]) {
    const a = (d + 1) % 3, b = (d + 2) % 3, mask = new Uint8Array(S[a] * S[b]), p = [0, 0, 0];
    for (let i = 0; i < S[d]; i++) {
      if (d === 2 && s < 0 && i === 0) continue;
      for (let y = 0; y < S[b]; y++) for (let x = 0; x < S[a]; x++) { p[d] = i; p[a] = x; p[b] = y; const c = m.get(p[0], p[1], p[2]); p[d] = i + s; mask[y * S[a] + x] = c && !m.get(p[0], p[1], p[2]) ? c : 0; }
      for (let y = 0; y < S[b]; y++) for (let x = 0; x < S[a];) {
        const c = mask[y * S[a] + x]; if (!c) { x++; continue; }
        let w = 1, h = 1; while (x + w < S[a] && mask[y * S[a] + x + w] === c) w++;
        grow: for (; y + h < S[b]; h++) for (let k = 0; k < w; k++) if (mask[(y + h) * S[a] + x + k] !== c) break grow;
        for (let r = 0; r < h; r++) mask.fill(0, (y + r) * S[a] + x, (y + r) * S[a] + x + w);
        const P = s > 0 ? [[0, 0], [w, 0], [w, h], [0, h]] : [[0, 0], [0, h], [w, h], [w, 0]];
        for (const [u, t] of P) { p[d] = i + (s > 0 ? 1 : 0); p[a] = x + u; p[b] = y + t; q.push(p[0], p[1], p[2]); }
        v.push(c); x += w;
      }
    }
  }
  return { q, v };
}
fs.mkdirSync(out, { recursive: true });
const index = {};
function save(name, m, o) {
  const { q, v } = mesh(m), k = m.k || 1, pal = G.colors(o), used = [...new Set(v)], col = {};
  for (const c of used) { const s = (o.swap && o.swap[c]) || c; col[c] = [...(pal[s] || [200, 0, 200]), G.GLOW.has(s) || (o.car === 2 && s === 6) ? 1 : 0, s === 4 || s === 5 ? 1 : 0, s]; }
  const pos = new Float32Array(q.length); for (let i = 0; i < q.length; i += 3) { pos[i] = (q[i] - m.ox) * k; pos[i + 1] = (q[i + 1] - m.oy) * k; pos[i + 2] = q[i + 2] * k; }
  fs.writeFileSync(path.join(out, name + '.bin'), Buffer.concat([Buffer.from(pos.buffer), Buffer.from(v)]));
  index[name] = { n: v.length, col, leg: o.leg ? 1 : 0 };
}
const LIST = only.length ? only : process.env.TURLAR.split(' ');
const parts = {};
for (const key of LIST) {
  const [k, fr] = key.split(':'), u = G.TB.UNITS[k], bot = u && u.infantry;   // "ltank:8" — yurish kadrlari bilan
  if (bot && k !== 'medic') {
    const l = parts[k] = { frames: 0, stride: G.TB.VXM.stride(k) }; save(k, G.TB.VXM.inf(k, 0), G.botO(k));
    if (fr) for (let f = 0; f < 16; f++) { save(`${k}.${f}`, G.TB.VXM.inf(k, 6 + f), G.botO(k)); l.frames = 16; }
    continue;
  }
  const P = G.parts(k); parts[k] = { at: P.map((p) => p[3]) }; P.forEach((p, i) => save(i ? `${k}#${i}` : k, p[0], p[2]));
  if (u && P[1] && !(u.air)) parts[k].muzzle = G.tip(P[1][0]);
  if (fr) { const [stride, frames] = G.CARS3.drive(k); Object.assign(parts[k], { stride, frames }); for (let f = 0; f < frames; f++) save(`${k}.${f}`, G.CARS3.get(k, f, k === 'harvester' ? 3 : 0).hull, P[0][2]); }
}
fs.writeFileSync(path.join(out, 'index.json'), JSON.stringify({ mesh: index, parts }));
fs.rmSync(tmp, { recursive: true });
let sum = 0; for (const k in index) if (!/\.\d*[1-9]\d*$/.test(k)) { sum += index[k].n; console.log(k, index[k].n); }
console.log(JSON.stringify(parts));
