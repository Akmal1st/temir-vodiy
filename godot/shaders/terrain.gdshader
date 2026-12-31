shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Yer rasmi: bir marta SubViewport ga chiziladi (terrain_view.gd). Ranglar Look (kun, tun, qish) dan keladi.
// Chegaralar tabiiy: katak chegarasi (cut) yumshoq egiladi (warp), qo'shni yerlar chetda bir-biriga aralashadi.
// Chetdagi piksellar to'rt nuqta bo'yicha silliqlanadi.
const float KY = 0.57735;   // U.KY
uniform sampler2D tiles : filter_nearest;   // R: yer turi, G: ko'rinadigan balandlik, B: atrofi (1: balandlik bir xil, +2: yer turi ham), A: qiyalik
uniform sampler2D cuts : filter_nearest;    // har katakning to'rt choragi: RG — kesilgan burchagidagi yer turi va balandlik, BA — katakning o'ziniki
uniform sampler2D noise_a : filter_nearest; // R big(64), G mid(16), B small(4)
uniform sampler2D noise_l : filter_linear, repeat_enable;   // xuddi shu, silliq o'qish uchun
uniform sampler2D roads : filter_linear, repeat_disable;   // yo'l o'qigacha masofa, 1 — 40 dunyo birligi va undan uzoq (road_net.gd)
uniform vec2 origin;      // TOX, TOY
uniform vec4 chunk;       // shu kadrda chiziladigan bo'lak: joyi va o'lchami
uniform ivec2 map_size;
uniform vec3 grass[3];
uniform vec3 sand[3];
uniform vec3 forest[3];
uniform vec3 rock[3];
uniform vec3 water[3];
uniform vec3 chasm;
uniform vec3 wall_l;
uniform vec3 wall_r;
uniform vec3 ramp;
uniform vec3 ink;
uniform vec3 lip;
uniform vec3 rim;
uniform vec3 foam;
uniform vec3 cliff_shade;
uniform vec2 fall;      // 1 piksel balandlikdan tushgan soyaning yerdagi siljishi (Sprites.suns)
uniform float slab;       // tuproqli maydon chegarasi (katta — kam)
uniform float drip;       // jar labidan osilgan maysa yoki qor
uniform float grid;
uniform float flowers;
uniform float coral;      // marjon orollar: nilufar o'rniga suv ostida marjonlar
uniform float tufts;      // yer belgilarining ulushi
const float T = 32.0;
const float FACE = 36.0;   // bir daraja jar devori, Relief.LIFT bilan bir xil
uniform sampler2D lift : filter_linear, repeat_disable;   // relief.gd: R — orqa chetdan ko'tarilish chegarasi, G — daraja (piksel)
uniform float single;      // qiyalik bitta katakli (kampaniya xaritalari)
uniform vec2 span;        // eng past va eng baland daraja (piksel)
// Yer belgilari 7x4: yorug', to'q va gul niqoblari. Rasmlari tools/godot-stamps.py da, qo'lda o'zgartirmang
const int STAMP[84] = {
	0x0038aa4, 0x3c44400, 0x0000000,
	0x0030922, 0x3848200, 0x0000000,
	0x0010500, 0x1828000, 0x0000000,
	0x0000000, 0x1088000, 0x0021100,
	0x0018600, 0x3860000, 0x0000000,
	0x00c0100, 0x6008000, 0x0000000,
	0x0038a80, 0x0800000, 0x0000000,
	0x0080200, 0x4010000, 0x0000000,
	0x1000000, 0x6020301, 0x0000000,
	0x001871c, 0x38e1800, 0x0000000,
	0x00c0300, 0x6018000, 0x0000000,
	0x0400000, 0x0008610, 0x0000000,
	0x0001692, 0x0048900, 0x0000000,
	0x0089508, 0x3c20000, 0x0000000,
	0x0000000, 0x38a8100, 0x0001402,
	0x0018600, 0x1860000, 0x0000000,
	0x0000621, 0x00e1100, 0x0000000,
	0x0001900, 0x00c8000, 0x0000000,
	0x0000000, 0x0003300, 0x0000000,
	0x0021549, 0x1050000, 0x0000000,
	0x0020026, 0x1001300, 0x0000000,
	0x0018608, 0x3c60800, 0x0000000,
	0x0018600, 0x3860800, 0x000010c,
	0x0000000, 0x2071101, 0x0000000,
	0x0051549, 0x1020a00, 0x0000000,
	0x0020000, 0x1000000, 0x0001f1c,
	0x0001000, 0x10f8080, 0x0000000,
	0x4200002, 0x0801000, 0x0010020
};
vec4 na(int k) { k &= 65535; return texelFetch(noise_a, ivec2(k & 255, k >> 8), 0); }
int nk(ivec2 p) { return (p.y & 255) * 256 + (p.x & 255); }
vec4 cell(ivec2 c) { return texelFetch(tiles, clamp(c, ivec2(0), map_size - 1), 0); }
// Chegaralar to'g'ri chiziq: katak burchagi ikki qo'shnisi bir xil bo'lsa yarim katakdan 45 gradusda kesiladi, zinapoya chet tekis
// diagonalga aylanadi. Qaysi burchak kesilishi oldindan hisoblangan (`cuts`, TerrainView._cuts): bu funksiya shaderning 60 dan ortiq
// joyida ishlatiladi, hisobi shu yerda bo'lsa shader tayyorlanishi bir necha baravar cho'ziladi. Bitta o'qishdan og'irlashtirmang.
// Natija: x — yer turi, y — balandlik
vec2 cut(vec2 w) {
	vec2 g = w / T * 2.0;
	vec4 q = texelFetch(cuts, clamp(ivec2(floor(g)), ivec2(0), map_size * 2 - 1), 0);
	vec2 e = abs(fract(g * 0.5) - 0.5);
	return e.x + e.y > 0.5 ? q.rg : q.ba;
}
float he_at(vec2 w) { return cut(w).y; }
int type_at(vec2 w) { return int(cut(w).x + 0.5); }
// Yumshoq egilish: chegara, qirg'oq va jarlar to'g'ri chiziq bo'lib qolmasin. Qiyalik yonida so'nadi (u katakka aniq mos turadi)
vec2 warp(vec2 w) {
	vec4 a = texture(noise_l, w / 900.0), b = texture(noise_l, w.yx / 760.0 + 0.31);
	ivec2 c = ivec2(floor(w / T));
	float k = 1.0;
	for (int i = 0; i < 9; i++) {
		ivec2 e = c + ivec2(i % 3 - 1, i / 3 - 1);
		vec4 q = cell(e);
		bool gap = q.r > 5.5 && q.r < 6.5;   // yoriq labi kamroq egiladi: chetidagi birlik bo'shliqda osilib qolmasin
		if (q.a > 0.5 || gap) { vec2 o = max(vec2(e) * T - w, w - vec2(e + 1) * T); k = min(k, mix(gap ? 0.65 : 0.0, 1.0, smoothstep(1.0, 28.0, max(o.x, o.y)))); }
	}
	return w + ((vec2(a.g, b.g) - 0.5) * 27.0 + (vec2(a.b, b.b) - 0.5) * 6.0) * k;
}
// Nuqtaning ekrandagi balandligi. Ichkarida (atrofi tekis) bitta o'qish
float lift_at(vec2 w, vec4 c) {
	if (mod(c.b, 2.0) > 0.5) return (c.g < -1.5 ? c.g + 2.0 : c.g) * FACE;
	vec2 g = w / T, i = floor(g), n = vec2(map_size);
	float back = texture(lift, g / n).r;
	if (c.a > 0.5) {
		int d = (int(c.a + 0.5) - 1) % 4;
		vec2 f = g - i;
		float q = d == 0 ? f.x : d == 1 ? 1.0 - f.x : d == 2 ? f.y : 1.0 - f.y;
		return min(back, (c.g + (single > 0.5 ? q - 0.5 : q * 0.5 - (c.a > 4.5 ? 0.0 : 0.5))) * FACE);
	}
	float h = he_at(warp(w));
	return min(back, (h < -1.5 ? h + 2.0 : h) * FACE);
}
int kind_at(vec2 w) {
	vec4 c = cell(ivec2(floor(w / T)));
	if (c.b > 2.5) return int(c.r + 0.5);       // atrofi bir xil: egilish ta'sir qilmaydi
	int t = type_at(warp(w));
	return t == 5 ? type_at(w) : t;
}
// Orqa va yon chetgacha masofa (piksel, 9 — uzoq): devori ko'rinmaydigan jarlik tosh qirra bo'lib ajralib tursin
float back_edge(vec2 w, float h0) {
	for (float q = 1.0; q <= 8.0; q += 1.0) {
		if (h0 - he_at(w - vec2(q)) >= 0.75) return q;
		if (h0 - he_at(w + vec2(q, -q) * 0.5) >= 0.75 || h0 - he_at(w + vec2(-q, q) * 0.5) >= 0.75) return q;
	}
	return 9.0;
}
float hash(int x, int y, int s) {
	uint h = uint(x) * 374761393u + uint(y) * 668265263u + uint(s) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float(h ^ (h >> 16u)) / 4294967296.0;
}
// p nuqtasidagi belgi: 0 yo'q, 1 yorug', 2 to'q, 3 gul. Katak 13x8 piksel, belgi ichida tasodifiy suriladi
// more — ikkinchi qatlam: siyrakroq to'rda boshqa rasmlar (STAMP ning 12 dan keyingisi)
int stamp(ivec2 p, int t, bool more, out float pick) {
	ivec2 G = more ? ivec2(17, 11) : ivec2(13, 8);
	int sd = more ? 100 : 0;
	ivec2 g = p / G;
	pick = hash(g.x, g.y, 23 + sd);
	ivec2 o = g * G;
	vec4 n = na(nk(ivec2(o.x * 3 + o.y * 2, o.y * 4 - o.x) / 5 + 71));
	// to'p-to'p o'sadi: katta shovqin yuqori joyda zich, boshqa joyda siyrak
	float dens = t == 4 ? 0.55 : t == 3 ? 0.4 : t == 0 ? 0.1 + 0.65 * smoothstep(0.4, 0.75, n.r) : 0.04 + 0.26 * smoothstep(0.5, 0.85, n.g);
	if (more) dens = t == 4 ? 0.5 : t == 3 ? 0.45 : 0.1 + 0.3 * smoothstep(0.45, 0.75, n.g);
	if (hash(g.x, g.y, 11 + sd) > dens * tufts) return 0;
	ivec2 off = ivec2(int(hash(g.x, g.y, 13 + sd) * float(G.x - 7)), int(hash(g.x, g.y, 17 + sd) * float(G.y - 4)));
	ivec2 q = p - o - off;
	if (q.x < 0 || q.y < 0 || q.x > 6 || q.y > 3) return 0;
	int id = t == 0 || t == 4 ? (pick < 0.4 ? 0 : pick < 0.7 ? 1 : pick < 0.95 || t == 4 || flowers < 0.5 ? 2 : 3) : (t == 1 ? 4 : 8) + int(pick * 3.99);
	if (more) { id = (t == 0 ? 12 : t == 1 ? 16 : t == 3 ? 20 : 24) + int(pick * 3.99); if (flowers < 0.5 && (id == 14 || id == 25)) return 0; }
	int bit = 1 << (q.y * 7 + q.x);
	int c = (STAMP[id * 3] & bit) != 0 ? 1 : (STAMP[id * 3 + 1] & bit) != 0 ? 2 : (STAMP[id * 3 + 2] & bit) != 0 ? 3 : 0;
	if (c == 0) return 0;
	// chegarada yarim kesilgan belgi chiqmasin: to'rt burchagi ham shu yerda bo'lsin
	for (int i = 0; i < 4; i++) {
		vec2 s = vec2(o + off + ivec2((i & 1) * 6, (i >> 1) * 3)) + origin + 0.5;
		if (kind_at(vec2(s.y / (2.0 * KY) + s.x / 2.0, s.y / (2.0 * KY) - s.x / 2.0)) != t) return 0;
	}
	return c;
}
// Atrofdagi yo'nalishlar: avval to'rt tomon, keyin burchaklar. Uzun ifoda emas, tsikl: shader tez tayyorlansin
const vec2 RING[8] = { vec2(1, 0), vec2(-1, 0), vec2(0, 1), vec2(0, -1), vec2(0.707, 0.707), vec2(-0.707, -0.707), vec2(0.707, -0.707), vec2(-0.707, 0.707) };
bool near_type(vec2 w, float d, int t) {
	for (int i = 0; i < 4; i++) if (type_at(w + RING[i] * d) == t) return true;
	return false;
}
bool near_sea(vec2 w, float d) {
	for (int i = 0; i < 8; i++) if (type_at(w + RING[i] * d) == 2) return true;
	return false;
}
// Tepalik jari: yaxlit tabiiy qoya (foydalanuvchi qarori: terilgan toshga o'xshamasin). Tik bo'rtiqlar, orasida chuqur yoriq, siniq
// tokchalar, tepasida tuproq qatlami, tagida to'kilgan toshlar. face — labidan pastga masofa
vec3 crag(vec2 s, float face, vec3 c, float n, ivec2 p) {
	float hp = hash(p.x, p.y, 45), hk = hash(p.x / 2, p.y / 3, 88);
	float x = s.x + (n - 0.5) * 8.0 + face * 0.16, f1 = 99.0, f2 = 99.0, dx = 0.0, id = 0.0;
	int g = int(floor(x / 27.0));
	for (int i = -1; i <= 1; i++) {
		float d = x - (float(g + i) + 0.5 + (hash(g + i, 1, 81) - 0.5) * 0.8) * 27.0;
		if (abs(d) < f1) { f2 = f1; f1 = abs(d); dx = d; id = hash(g + i, 2, 82); } else f2 = min(f2, abs(d));
	}
	float i2 = fract(id * 17.0), i3 = fract(id * 41.0), gap = f2 - f1;
	float ridge = dx - (id - 0.5) * 9.0 - (face - 18.0) * (i2 - 0.5) * 0.55;       // to'g'ri qirra: chapi yorug', o'ngi soyada
	vec3 st = c * (ridge < 0.0 ? 1.12 : 0.84) * (0.94 + 0.12 * i3);
	if (abs(ridge) < 0.7) st *= 1.16;
	float cut2 = dx + 7.0 - (face - 10.0 - 14.0 * i3) * (0.7 - i2);                 // ikkinchi, qiya siniq
	if (cut2 < 0.0 && face > 8.0 + 12.0 * i3) st *= 0.88;
	float d = face + (n - 0.5) * 13.0;                                             // yotqiziqlar: to'lqinli, xira
	st *= d > 15.0 && d < 17.5 ? 0.86 : d > 24.0 && d < 26.0 ? 0.9 : d > 26.0 ? 0.93 : 1.0;
	if (gap < 1.5 + hk && face > 14.0 * i2 - 2.0) st = mix(st, ink, 0.5);           // tik yoriq: uzunligi har xil
	else if (gap < 4.0 && ridge > 0.0) st *= 0.9;
	if (hk > 0.95) st *= 1.12; else if (hk < 0.04) st *= 0.84;
	st *= hp > 0.92 ? 1.08 : hp < 0.08 ? 0.91 : 1.0;
	float soil = 3.5 + 5.0 * n + 2.5 * hash(int(floor(s.x / 4.0)), 6, 89);          // tepasidagi tuproq
	if (face < soil) st = mix(sand[0], c, 0.25) * (face > soil - 1.2 ? 0.66 : hk > 0.8 ? 1.05 : 0.86);
	st *= 1.08 - 0.32 * face / FACE;
	// tagiga to'kilgan toshlar: siyrak, har xil
	float bx = s.x / 9.0 + 0.4 * hash(int(floor(s.x / 9.0)), 7, 86);
	float R = 5.5 * hash(int(floor(bx)), 8, 87) - 0.6, bd = (fract(bx) - 0.5) * 9.0, fb = FACE - face, h = sqrt(max(0.0, R * R - bd * bd));
	if (R > 1.5 && fb < h) st = c * (fb > h - 1.0 ? 1.2 : bd > R * 0.25 ? 0.62 : 0.86);
	return st;
}
// Yer yorig'ining devori: tuproq qatlamlari, tik yoriqlar, ora-orada tosh; pastga qarab qorong'ilashadi
vec3 strata(vec2 s, float face, vec4 a, vec4 b, ivec2 p) {
	float hp = hash(p.x, p.y, 45), hk = hash(p.x / 3, p.y / 2, 121);
	float d = face + (a.b - 0.5) * 9.0 + (hash(int(floor(s.x / 5.0)), 3, 122) - 0.5) * 2.5;      // qatlam chegarasi to'lqinli
	vec3 c = mix(sand[1], rock[1], 0.25);
	vec3 st = d < 5.0 ? c * 0.62 : d < 13.0 ? c * vec3(0.98, 0.92, 0.86) : d < 18.0 ? c * 1.14 : d < 26.0 ? c * vec3(0.84, 0.76, 0.72) : mix(c, rock[0], 0.5) * 0.7;
	float col = floor((s.x + (b.b - 0.5) * 12.0) / 9.0), cx = fract((s.x + (b.b - 0.5) * 12.0) / 9.0);
	st *= 0.9 + 0.2 * hash(int(col), int(d / 9.0), 123);                                        // bo'laklar
	if (cx < 0.13 && hash(int(col), 9, 124) > 0.35) st *= 0.62; else if (cx < 0.26) st *= 1.12;   // tik yoriq va uning yorug' qirrasi
	if (hk > 0.95 && d > 6.0) st = mix(rock[2], c, 0.3) * (p.y % 2 == 0 ? 1.05 : 0.7);          // tosh
	st *= hp > 0.9 ? 1.1 : hp < 0.1 ? 0.88 : 1.0;
	return mix(st, chasm, clamp(floor((face - 8.0) / 4.0) * 4.0 / (FACE + 4.0), 0.0, 0.85));
}
// d masofada, sakkiz tomonda suvdan boshqa narsa bormi
// orollar xaritasida xarita cheti ham dengiz: u yerda qirg'oq ko'pigi bo'lmasin
bool dry_at(vec2 w) { int t = type_at(w); return t != 2 && !(coral > 0.5 && t == 5); }
bool near_land(vec2 w, float d) {
	for (int i = 0; i < 8; i++) if (dry_at(w + RING[i] * d)) return true;
	return false;
}
// Uch pog'onali yumshoq dog'lar
// ranglar alohida uzatiladi: Adreno massiv parametrda qo'shni uniformlarni o'qib yuboradi (yerda ko'k dog'lar)
vec3 blot(vec3 q0, vec3 q1, vec3 q2, float v) { return mix(mix(q0, q1, smoothstep(0.4, 0.43, v)), q2, smoothstep(0.585, 0.615, v)); }

// s — ekrandagi nuqta (piksel kasri bilan), p — uning pikseli
// Piksel donadorligi: o't tolasi, barg to'shami, shag'al. Faqat ichki yuzada, chegaraga ta'sir qilmaydi
vec3 grain(vec3 col, ivec2 p, int t, vec4 a, vec4 b) {
	float h = hash(p.x, p.y / 2, 41), k = hash(p.x / 2, p.y, 43);
	if (t == 0) {
		float lush = 0.05 + 0.1 * b.g;
		col *= h > 1.0 - lush ? 1.09 : h < lush ? 0.91 : 1.0;
		if (b.g > 0.6 && (p.x + p.y * 2) % 4 == 0 && k > 0.45) col *= 0.88;                 // beda to'plari
		float worn = smoothstep(0.7, 0.72, a.g) * smoothstep(0.5, 0.52, a.r);                // siyqalangan yer
		if (worn > 0.0) col = mix(col, sand[0] * (k > 0.86 ? 1.18 : k < 0.12 ? 0.8 : 1.0), worn * (hash(p.x / 2, p.y, 47) > 0.25 ? 0.42 : 0.12));
		// o't tutamlari: uch tola, uchi yorug', tagida soya; zichligi joyiga qarab o'zgaradi
		ivec2 g = p / ivec2(9, 7);
		if (tufts > 0.0 && worn < 0.5 && hash(g.x, g.y, 121) < 0.08 + 0.62 * smoothstep(0.35, 0.7, b.g)) {
			ivec2 q = p - g * ivec2(9, 7) - ivec2(2 + int(hash(g.x, g.y, 122) * 5.0), 5);
			int x = abs(q.x), up = -q.y, tall = 2 + int(hash(g.x, g.y, 123) * 3.0);
			if (up >= 0 && ((x == 0 && up < tall) || (x == 1 && up < 2) || (x == 2 && up == 2 && tall > 2))) col *= up >= 2 ? 1.2 : 1.07;
			else if (up == -1 && x < 2) col *= 0.82;
		}
	} else if (t == 4) {
		col *= h > 0.88 ? 1.1 : h < 0.14 ? 0.86 : 1.0;
		if (k > 0.93) col = mix(col, sand[0], 0.4);                                          // xazon
	} else if (t == 3) {
		// shag'al: tartibsiz mayda toshlar (eng yaqin markaz bo'yicha), orasi to'qroq, usti yorug'
		ivec2 c = p / ivec2(7, 5);
		float d1 = 9.0, d2 = 9.0, id = 0.0, up = 0.0;
		for (int i = 0; i < 9; i++) {
			ivec2 e = c + ivec2(i % 3 - 1, i / 3 - 1);
			vec2 o = (vec2(e) + vec2(hash(e.x, e.y, 51), hash(e.x, e.y, 52))) * vec2(7.0, 5.0) - vec2(p);
			float d = length(o * vec2(1.0, 1.5)) / 5.0;
			if (d < d1) { d2 = d1; d1 = d; id = hash(e.x, e.y, 53); up = o.y; } else d2 = min(d2, d);
		}
		col *= d2 - d1 < 0.16 ? 0.87 : 0.94 + 0.13 * id + (up > 0.8 ? 0.05 : 0.0);
	}
	return col;
}
// Suvdagi narsa: 0 yo'q, 1 yaproq, 2 yaproq soyasi, 3 gul, 4 tosh yorug'i, 5 tosh, 6 ko'pik halqa. d — qirg'oqqacha masofa
int afloat(ivec2 p, float d) {
	ivec2 g = p / ivec2(38, 22);
	float h = hash(g.x, g.y, 61);
	if (h > 0.5 || d < 7.0 || d > 27.0) return 0;
	vec2 q = vec2(p - g * ivec2(38, 22)) - vec2(12.0 + 14.0 * hash(g.x, g.y, 62), 8.0 + 6.0 * hash(g.x, g.y, 63));
	if (h < 0.13) {
		float r = length(q / vec2(5.0, 3.0));
		if (r < 1.0) return q.y < -0.5 && q.x < 2.5 ? 4 : 5;
		return length((q - vec2(0.0, 1.0)) / vec2(7.0, 4.2)) < 1.0 ? 6 : 0;
	}
	for (int i = 0; i < 4; i++) {
		vec2 c = q - vec2(hash(g.x, i, 64) - 0.5, hash(g.y, i, 65) - 0.5) * vec2(20.0, 11.0);
		if (i == 0 && flowers > 0.5 && abs(c.x) + abs(c.y + 1.0) < 1.6) return 3;
		if (length(c / vec2(3.6, 2.1)) < 1.0 && !(c.x > 0.6 && abs(c.y) < 0.6)) return 1;
		if (length((c - vec2(1.0, 1.5)) / vec2(3.6, 2.1)) < 1.0) return 2;
	}
	return 0;
}

// Suv ostidagi marjon: katakchalarda to'p-to'p shoxchalar. 0 — yo'q, 1..4 — rangi, +4 yorug' uchi, 9 — soyasi. near: 1 — qirg'oq yonida zich
int reef(ivec2 p, float near) {
	ivec2 g = p / ivec2(44, 26);
	float h = hash(g.x, g.y, 131);
	if (h > mix(0.13, 0.5, near) || hash(g.x / 4, g.y / 4, 132) > mix(0.42, 0.75, near)) return 0;
	vec2 q = vec2(p - g * ivec2(44, 26)) - vec2(18.0 + 8.0 * hash(g.x, g.y, 133), 13.0);
	int out_ = 0;
	for (int i = 0; i < 8; i++) {
		vec2 c = q - vec2((hash(g.x + i * 7, g.y, 134) - 0.5) * 25.0, (hash(g.x, g.y + i * 5, 135) - 0.5) * 12.0);
		float r = 2.2 + 2.8 * hash(g.x + i, g.y - i, 136);
		if (length((c - vec2(1.0, 2.0)) / vec2(r * 1.25, r * 0.9)) < 1.0 && out_ == 0) out_ = 9;
		if (length(c / vec2(r * 1.2, r)) < 1.0 && hash(p.x, p.y, 138) > 0.16) out_ = 1 + int(hash(g.x + i / 3, g.y, 137) * 3.99) + (c.y < -r * 0.3 ? 4 : 0);
	}
	return out_;
}

// Uvalangan tuproq ulushi (0..1): shovqin bo'yicha dog'lar, jar yonida ko'proq
float crumble(vec2 w, float h, vec4 a, vec4 b, bool plain) {
	float k = smoothstep(0.59, 0.73, b.r * 0.7 + a.g * 0.3);
	if (!plain) for (float q = 8.0; q <= 26.0; q += 9.0)
		if (abs(he_at(w + vec2(q, 0.0)) - h) > 0.6 || abs(he_at(w - vec2(q, 0.0)) - h) > 0.6 || abs(he_at(w + vec2(0.0, q)) - h) > 0.6 || abs(he_at(w - vec2(0.0, q)) - h) > 0.6) { k = max(k, 1.15 - q / 30.0); break; }
	return k;
}
// Tuproqli yer (foydalanuvchi namunasi uslubida): mayda donador och qum, yumshoq shamol relyefi va qizg'ish uvalangan tuproq kesaklari
vec3 soil(vec2 s, ivec2 p, vec4 a, vec4 b, vec3 q[3], float rough) {
	float warm = smoothstep(-0.05, 0.12, grass[1].r - grass[1].b);          // qishda va tunda sovuq tusda qoladi
	float hp = hash(p.x, p.y, 45), hq = hash(p.x / 2, p.y, 46);
	vec3 fine = mix(q[1], q[2], smoothstep(0.35, 0.65, a.r)) * mix(vec3(1.0), vec3(1.07, 0.95, 0.76), warm);
	vec3 clay = mix(q[0], q[1], 0.25) * mix(vec3(0.86), vec3(0.89, 0.72, 0.54), warm);
	// shamol to'lqinlari: qiya, juda yumshoq
	float wave = sin((s.y * 1.6 + s.x * 0.5) / 13.0 + a.g * 9.0 + b.r * 6.0);
	fine *= 1.0 + 0.035 * floor(wave * 1.5 + 0.5) / 1.5;
	fine *= hp > 0.9 ? 1.1 : hp > 0.8 ? 1.04 : hp < 0.08 ? 0.84 : hp < 0.2 ? 0.94 : 1.0;
	clay *= hq > 0.82 ? 1.16 : hq < 0.2 ? 0.8 : 1.0;
	clay *= 0.9 + 0.2 * b.b;
	float edge = rough + (hash(p.x / 3, p.y / 2, 151) - 0.5) * 0.55 + (hp - 0.5) * 0.25;
	vec3 col = edge > 0.62 ? clay : edge > 0.45 ? mix(fine, clay, 0.5) : fine;
	// kesaklar: ikki o'lcham, usti yorug', o'ng pasti soyada; uvalangan joyda zich, qumda onda-sonda
	for (int k = 0; k < 2; k++) {
		ivec2 G = k == 0 ? ivec2(17, 11) : ivec2(7, 5);
		ivec2 g = p / G;
		if (hash(g.x, g.y, 152 + k) > (k == 0 ? 0.015 + 0.5 * rough : 0.035 + 0.55 * rough)) continue;
		float r = k == 0 ? 2.6 + 2.2 * hash(g.x, g.y, 154) : 1.1 + 1.0 * hash(g.x, g.y, 155);
		vec2 c = vec2(p - g * G) - vec2(G) * 0.5 - (vec2(hash(g.x, g.y, 156 + k), hash(g.x, g.y, 158 + k)) - 0.5) * vec2(5.0, 2.0) * (k == 0 ? 1.0 : 0.5);
		float z = length(c / vec2(r * 1.25, r * 0.8)) + (hash(p.x / 2, p.y / 2, 160) - 0.5) * 0.35;
		if (z < 1.0) col = clay * (c.x * 0.6 + c.y * 1.3 < -r * 0.25 ? 1.38 : c.x * 0.4 + c.y > r * 0.35 ? 0.66 : 1.05);
		else if (length((c - vec2(1.4, 1.2)) / vec2(r * 1.3, r * 0.85)) < 1.0) col *= 0.74;
	}
	return min(col, vec3(1.0));
}

// Qiyalik uchidan boshlangan so'qmoq: musbat — ichida (chetgacha piksel), yonida qiyalik uchi bo'lmasa manfiy
float trail(vec2 w, vec4 a, vec4 b) {
	ivec2 c = ivec2(floor(w / T));
	vec2 f = w - vec2(c) * T;
	for (int i = 0; i < 4; i++) {
		ivec2 d = i == 0 ? ivec2(1, 0) : i == 1 ? ivec2(-1, 0) : i == 2 ? ivec2(0, 1) : ivec2(0, -1), e = abs(d.yx);
		int sl = int(cell(c + d).a + 0.5);
		if (sl == 0 || ((sl - 1) % 4 < 2) != (i < 2)) continue;
		float lo = i < 2 ? f.y : f.x, hi = T - lo, along = i == 0 ? T - f.x : i == 1 ? f.x : i == 2 ? T - f.y : f.y;
		for (int k = 1; k < 5; k++) { if (cell(c + d - e * k).a < 0.5) break; lo += T; }
		for (int k = 1; k < 5; k++) { if (cell(c + d + e * k).a < 0.5) break; hi += T; }
		return min(min(lo, hi) - 9.0 - along * 0.35, 25.0 - along) + (a.g - 0.5) * 16.0 + (b.b - 0.5) * 8.0;
	}
	return -99.0;
}

// sea — suv bo'lsa qirg'oqqacha masofa (terrain_show.gdshader uchun), quruqlikda 1
// face — jar devorida labidan necha piksel pastda (0 — devor emas)
vec3 ground(vec2 s, ivec2 p, int m, float pick, float face, inout float sea) {
	vec2 w = vec2(s.y / (2.0 * KY) + s.x / 2.0, s.y / (2.0 * KY) - s.x / 2.0);
	vec2 w0 = w;                    // egilmagan nuqta: qiyalik katakka aniq mos
	vec4 ti = cell(ivec2(floor(w / T)));
	bool plain = ti.b > 2.5;        // atrofida na balandlik, na yer turi o'zgaradi
	if (!plain) w = warp(w);
	int t = plain ? int(ti.r + 0.5) : type_at(w);
	if (t == 5) t = type_at(w0);
	if (t == 5) t = 0;
	int t0 = t;
	// ikki xil burilgan nusxa: naqsh takrorlanmaydi
	vec2 u1 = vec2(s.x * 3.0 + s.y * 2.0, s.y * 4.0 - s.x) / 1280.0, u2 = vec2(s.x * 2.0 - s.y, s.y * 3.0 + s.x) / 1792.0;
	vec4 a = texture(noise_l, u1), b = texture(noise_l, u2 + 0.37);
	float n1 = clamp((a.r + b.r - 1.0) * 0.8 + 0.5 + (a.g - 0.5) * 0.35, 0.0, 1.0), n2 = b.g;
	float v = n1 * 0.75 + n2 * 0.25;
	vec3 col = chasm * (0.8 + 0.45 * n1);
	float paved = 0.0, h0 = plain ? ti.g : he_at(w), sand_d = 99.0;
	int clump = int(hash(p.x / 3, p.y / 2, 71) * 1000.0);
	float ch = float(clump) / 1000.0;
	if (!plain && t != 2 && t != 6) {
		// qo'shni yer bilan aralashish: chetga yaqin to'dalar narigi yerdan bo'ladi
		float an = hash(p.x / 3, p.y / 2, 72) * 6.283;
		vec2 o = w + vec2(cos(an), sin(an)) * ch * ch * 16.0;
		int e = type_at(o);
		if ((e == 0 || e == 1 || e == 3 || e == 4) && t != 7 && abs(he_at(o) - h0) < 0.1) t = e;
		bool wet = false;
		ivec2 cs = ivec2(floor(w / T));
		for (int i = 0; i < 9; i++) if (int(cell(cs + ivec2(i % 3 - 1, i / 3 - 1)).r + 0.5) == 2) { wet = true; break; }
		if (wet) for (float q = 1.0; q <= 21.0; q += 1.0) if (near_sea(w, q)) { sand_d = q; break; }
	}
	// tuproq bir marta hisoblanadi (har chaqiruv shader tayyorlanishini cho'zadi): tuproqli yer, cho'l, qiyalik va undan chiqqan so'qmoq
	int sl = face > 0.0 ? 0 : int(ti.a + 0.5);
	bool desert = drip == 0.0;
	float path = sl == 0 && !plain && (t == 0 || t == 1) ? trail(w0, a, b) + (ch - 0.5) * 9.0 : -1.0;   // qiyalikdan chiqqan so'qmoq
	float axis = 99.0;                             // yo'l o'qigacha masofa: eni va cheti notekis
	if (sl == 0 && (t == 0 || t == 1)) {
		axis = texture(roads, w0 / (vec2(map_size) * T)).r * 40.0 + (a.b - 0.5) * 5.0;
		path = max(path, 13.0 + (a.g - 0.5) * 11.0 - axis + (ch - 0.5) * 7.0);
	}
	vec3 earth = vec3(0.0);
	if (sl > 0 || path > 0.0 || (t == 1 && coral < 0.5) || (t == 0 && desert)) {
		// massivni uniformdan butunligicha nusxalamang: Adreno (Android) shader tayyorlayotganda dastur qulaydi
		bool sandy = desert && sl == 0;
		vec3 q3[3] = { sandy ? grass[0] : sand[0], sandy ? grass[1] : sand[1], sandy ? grass[2] : sand[2] };
		earth = soil(s, p, a, b, q3, sl > 0 ? 0.26 : path > 0.0 ? 0.16 : crumble(w, h0, a, b, plain) * (t == 0 ? 0.8 : 1.0));
	}
	if (t == 0) col = desert ? earth : blot(grass[0], grass[1], grass[2], v);   // cho'lda hamma yer qum
	else if (t == 3) col = blot(rock[0], rock[1], rock[2], v);
	else if (t == 4) col = blot(forest[0], forest[1], forest[2], v);
	else if (t == 1) {
		// tuproqli yer (foydalanuvchi qarori: g'ishtga o'xshash tosh yo'lak o'rniga); orollarda oqish qum
		float hp = hash(p.x, p.y, 45), hc = hash(p.x / 3, p.y / 2, 9);
		if (coral > 0.5) {
			paved = 1.0;
			col = blot(sand[0], sand[1], sand[2], v) * (hp > 0.93 ? 1.06 : hp < 0.07 ? 0.93 : 1.0) * (fract((s.y + b.g * 16.0) / 6.0 + a.g * 3.0) < 0.2 ? 0.965 : 1.0);   // shamol izlari
			if (n2 > 0.63 && hp > 0.35) col = mix(col, grass[2], 0.55);
		} else {
			// maysa to'da-to'da kirib kelgan: chegarasi piksel bilan aralashadi
			// cho'lda qum bilan tuproq bir xil: keskin chegara bo'lmasin
			paved = drip == 0.0 || n1 + (ch - 0.5) * 0.16 + (hp - 0.5) * 0.07 > slab - 0.07 ? 1.0 : 0.0;
			vec3 d = earth;
			if (n2 > 0.68 && hp > 0.45) d = mix(d, grass[1], 0.6);                                // siyrak o't
			col = paved > 0.5 ? d : blot(grass[0], grass[1], grass[2], v - 0.06);
		}
	} else if (t == 2) {
		// chuqurlik pog'onalari chetga parallel tekis chiziqlar; ichida to'q va och dog'lar
		float d = 32.0;
		if (!plain) for (float e = 2.0; e < 32.0; e += 2.0) if (near_land(w, e)) { d = e; break; }
		sea = 0.35 + 0.6 * d / 32.0;
		col = water[0] * (v < 0.4 ? 0.91 : v > 0.6 ? 1.07 : 1.0);
		if (!plain) {
			// sayoz suv (qirg'oqdan bir katak, `Sim.shoal`) chuqurdan ochroq: robot kecha oladigan joy bilinib tursin
			if (near_land(w, 31.0)) col = mix(water[0], water[1], near_land(w, 26.0) ? 1.0 : 0.6);
			if (near_land(w, 22.0)) col = mix(water[1], water[2], 0.2);
			if (near_land(w, 14.0)) col = mix(water[1], water[2], 0.45);
			// sayoz tub: qum, mayda tosh va suv o'ti
			if (d < 26.0) { float hs = hash(p.x / 2, p.y, 57); if (hs > 0.94) col = mix(col, sand[2], 0.3); else if (hs < 0.07) col *= 0.86; if (b.g > 0.6 && d > 11.0 && (p.x + p.y) % 3 == 0) col = mix(col, forest[0], 0.35); }
			if (near_land(w, 10.0)) col = mix(water[2], sand[2], hash(p.x / 2, p.y, 58) > 0.8 ? 0.4 : d < 4.0 ? 0.5 : d < 7.0 ? 0.3 : 0.14);
			else if (near_land(w, 13.0) && b.g > 0.42) col = foam;
			if (near_land(w, 4.5) && !near_land(w, 2.4) && a.g > 0.35) col = foam;
			int o = coral > 0.5 ? 0 : afloat(p, d);
			vec3 leaf = mix(forest[1], lip, 0.45);
			if (o == 1) col = leaf; else if (o == 2) col = mix(col, ink, 0.4); else if (o == 3) col = vec3(1.0, 0.86, 0.94); else if (o == 4) col = rock[2] * 1.1; else if (o == 5) col = rock[0] * 0.8; else if (o == 6) col = mix(col, foam, 0.7);
			if (o > 0) sea = 1.0;
		}
		if (coral > 0.5 && (plain || !near_land(w, 9.0))) {
			float shoal = !plain && near_land(w, 31.0) ? 1.0 : 0.0;
			int o = reef(p, shoal);
			if (o == 9) col = mix(col, ink, 0.28);
			else if (o > 0) {
				int k = (o - 1) % 4;
				vec3 c = k == 0 ? vec3(0.93, 0.42, 0.52) : k == 1 ? vec3(0.96, 0.62, 0.3) : k == 2 ? vec3(0.66, 0.42, 0.8) : vec3(0.95, 0.83, 0.5);
				col = mix(c * (o > 4 ? 1.12 : 0.82), col, shoal > 0.5 ? 0.22 : 0.5);
			}
		}
		if (hash(p.x / 9, p.y / 5, 31) < 0.01 && p.y % 5 == 2) col = mix(col, foam, 0.75);
	} else if (t == 7) {
		// muz: silliq yuza, siniq yoriqlar (ikki qatlam), qor uyumlari, cheti oqish
		col = mix(water[1], water[2], 0.3 + 0.35 * v);
		if (fract((s.x * 0.5 + s.y) / 46.0 + a.g * 0.6) < 0.1 && b.g > 0.45) col = mix(col, foam, 0.3);       // yaltiroq
		for (int k = 0; k < 2; k++) {
			vec2 G = k == 0 ? vec2(92.0, 56.0) : vec2(38.0, 24.0), z = (s + (vec2(a.b, b.b) - 0.5) * 7.0) / G;
			ivec2 c = ivec2(floor(z));
			float d1 = 9.0, d2 = 9.0;
			for (int i = 0; i < 9; i++) { ivec2 e = c + ivec2(i % 3 - 1, i / 3 - 1); float d = length(vec2(e) + vec2(hash(e.x, e.y, 111 + k), hash(e.x, e.y, 113 + k)) - z); if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d); }
			float w1 = (d2 - d1) * G.y;
			if (k == 0 ? w1 < 1.3 : w1 < 0.8 && a.r > 0.52) col = mix(col, foam, k == 0 ? 0.85 : 0.5);
			else if (k == 0 && w1 < 3.2) col = mix(col, water[0], 0.45);
		}
		if (n1 + (ch - 0.5) * 0.16 > 0.62) col = mix(grass[1], foam, 0.25);                                     // qor uyumi
		if (!plain) { if (!(type_at(w + vec2(2.0, 0.0)) == 7 && type_at(w - vec2(2.0, 0.0)) == 7 && type_at(w + vec2(0.0, 2.0)) == 7 && type_at(w - vec2(0.0, 2.0)) == 7)) col = mix(water[0], ink, 0.2);
			else if (!(type_at(w + vec2(7.0, 0.0)) == 7 && type_at(w - vec2(7.0, 0.0)) == 7 && type_at(w + vec2(0.0, 7.0)) == 7 && type_at(w - vec2(0.0, 7.0)) == 7)) col = mix(col, foam, 0.55); }
	}
	if (t != 2) {
		sea = 1.0;
		col *= 0.95 + 0.1 * a.r;
		if (t != 6) {
			// yer notekisligi: quyoshga qaragan yon yorug'roq, teskarisi to'qroq (piksel-art pog'onalari bilan)
			vec2 lean = s - vec2(fall.x - fall.y, (fall.x + fall.y) * KY) * 6.0;
			vec4 a2 = texture(noise_l, vec2(lean.x * 3.0 + lean.y * 2.0, lean.y * 4.0 - lean.x) / 1280.0);
			float rel = (a.r - a2.r) * 1.5 + (a.g - a2.g) * (t == 1 ? 0.12 : 0.3);
			col *= 1.0 + clamp(floor(rel / 0.035 + 0.5) * 0.035, -0.14, 0.12);
			// tuslar: qurigan va serob joylar (qor oqligicha qoladi)
			float live = clamp((grass[1].g - grass[1].b) * 4.0, 0.0, 1.0);
			if (t == 0 || t == 4) col = mix(col, col * vec3(1.13, 1.02, 0.78), smoothstep(0.56, 0.72, b.r) * 0.55 * live);
			if (t == 0 || t == 4) col = mix(col, col * vec3(0.86, 0.98, 1.04), smoothstep(0.56, 0.72, 1.0 - b.r) * 0.6 * live);
			if (!(t == 0 && drip == 0.0) && !(t == 1 && paved > 0.5)) col = grain(col, p, t == 1 ? 0 : t, a, b);
		}
		if (t != t0 || sand_d < 20.0 || t == 1 && paved > 0.5) m = 0;
		if (m == 1) col = min(vec3(1.0), col * (t == 0 || t == 4 ? 1.2 : 1.12));
		else if (m == 2) col = mix(col, ink, 0.34);
		else if (m == 3) col = pick < 0.965 ? vec3(0.98, 0.95, 0.85) : pick < 0.985 ? vec3(1.0, 0.8, 0.3) : vec3(0.85, 0.65, 0.9);
		if (!plain) {
			if (t != 4 && type_at(w - vec2(4.0 + 9.0 * ch)) == 4) col = mix(col, forest[0], 0.35);
			// plyaj: suv chizig'i, nam qum, to'lqin qoldirgan iz, quruq qum
			float wide = 9.0 + 12.0 * smoothstep(0.25, 0.75, a.g) - 5.0 * ch * ch;
			if (sand_d < wide) {
				float hs = hash(p.x, p.y, 91), hl = hash(p.x / 3, p.y / 2, 92);
				vec3 dry = min(vec3(1.0), sand[2] * vec3(1.15, 1.08, 0.92));
				dry = mix(dry, grass[1], 0.6 * smoothstep(0.55, 0.75, grass[1].b));             // qishda qor bosgan
				col = dry * (hs > 0.92 ? 1.07 : hs < 0.1 ? 0.9 : 1.0) * (fract((sand_d + b.g * 7.0) / 4.0) < 0.22 ? 0.95 : 1.0);
				if (sand_d <= 2.0) col = mix(sand[0], ink, 0.35);
				else if (sand_d <= 5.0 + 2.0 * b.g) col = mix(sand[0], water[1], 0.12) * (hs > 0.9 ? 1.12 : 0.96);
				else if (sand_d <= 7.0 + 2.0 * b.g && a.b > 0.42) col = mix(dry, foam, 0.5);
				if (hl > 0.975) col = p.y % 2 == 0 ? rock[2] * 1.12 : rock[0] * 0.72;                   // tosh
				else if (hl < 0.008 && hs > 0.4) col = vec3(1.0, 0.9, 0.86) * foam;                      // chig'anoq
			}
		}
	}
	if (grid > 0.0) {
		vec2 g = abs(fract(w / T + 0.5) - 0.5) * T;
		if (min(g.x, g.y) < 0.7) col = mix(col, ink, grid);
	}
	if (path > 0.0 && face <= 0.0) {
		// so'qmoq va yo'l: cheti maysaga to'da-to'da singib ketadi, o'rtasida ikkita g'ildirak izi
		float hk = hash(p.x / 3, p.y / 2, 96), rut = abs(axis - 5.5 - (b.b - 0.5) * 2.0);
		col = earth * (path < 2.5 ? 0.86 : desert ? 1.1 : 0.97);
		if (axis < 20.0 && rut < 1.7 && hk > 0.22) col *= rut < 0.9 ? 0.82 : 0.91;
		else if (!desert && axis < 2.5 && hk > 0.68) col = mix(col, grass[1], 0.6);
	}
	if (t != 2) col *= h0 >= 1.0 ? 1.0 + 0.05 * min(h0, 2.0) : h0 < 0.0 && t != 6 ? 0.9 : 1.0;
	if (face <= 0.0 && sl == 0 && span.y > span.x) {
		// tepalikning orqa qirrasi ustidagi (orqasidagi) yer: qirraga yaqin joyi to'q, shunda balandlik aniq bilinadi
		for (float q = 1.0; q <= 9.0; q += 2.0) if (he_at(w + vec2((FACE + q) / (2.0 * KY))) - h0 >= 0.75 && h0 > -1.5) { col *= mix(vec3(1.0), cliff_shade, 0.95 - q * 0.08); break; }
	}
	if (mod(ti.b, 2.0) < 0.5 || face > 0.0) {
		// jar devori: ekranda yuqoridagi baland yer shu nuqtani yopadimi
		if (face > 0.0) {
			// yorug' va to'q yon: qoya, ustida osilgan maysa
			vec2 e = w - vec2(face);
			float gx = he_at(e + vec2(6.0, 0.0)) - he_at(e - vec2(12.0, 0.0)), gy = he_at(e + vec2(0.0, 6.0)) - he_at(e - vec2(0.0, 12.0));
			vec3 c = abs(gx) > abs(gy) + 0.1 ? wall_r : abs(gy) > abs(gx) + 0.1 ? wall_l : (wall_l + wall_r) / 2.0;
			c = mix(c, rock[1], 0.38);
			float hp = hash(p.x, p.y, 45);
			bool rift = min(he_at(w - vec2(face / (2.0 * KY) - 5.0)), he_at(w - vec2(face / (2.0 * KY) - 10.0))) < -1.5;
			col = rift ? strata(s, face, a, b, p) * (abs(gx) > abs(gy) + 0.1 ? 0.84 : 1.0) : crag(s, face, c, b.b, p);
			if (!rift && drip > 0.0 && face > 7.0 && b.g > 0.6 && hp > 0.4) col = mix(col, grass[0], 0.5);          // mox
			// labi: har xil uzunlikdagi o't tutamlari, ora-orada yalang'och tosh
			float dr = (s.x + b.g * 8.0) / 4.0;
			int di = int(floor(dr));
			float bare = hash(int(floor((s.x + a.b * 6.0) / 21.0)), 4, 93), len = bare < 0.28 ? 0.0 : 1.5 + 7.5 * hash(di, 3, 8) * hash(di / 3, 4, 8) + (abs(fract(dr) - 0.5) < 0.3 ? 1.2 : 0.0);
			float vine = hash(int(floor(s.x / 17.0)), 5, 8);
			if (!rift && drip > 0.0 && vine > 0.72 && abs(fract(s.x / 17.0) * 17.0 - 8.0 + sin(face * 0.7)) < 1.0 && face < 7.0 + vine * 13.0) col = mix(lip, grass[0], fract(face / 4.0) < 0.5 ? 0.7 : 0.35);
			vec3 tuft = mix(lip, grass[2], 0.45);
			if (drip > 0.0 && face < len) col = face < 1.6 ? mix(tuft, rim, 0.35) : hash(p.x, p.y / 3, 48) < 0.3 ? tuft * 0.82 : tuft;
			else if (drip > 0.0 && face < len + 1.0) col = mix(col, ink, 0.6);
			if (!rift && mod(face, FACE) > FACE - 1.6) col = mix(col, ink, 0.6);
		} else {
			// jar soyasi: quyosh tomonda, shu nuqtani to'sadigan baland yer bormi (jar ekranda FACE piksel pastga chizilgan)
			if (sl == 0) for (float z = 1.0; z <= FACE; z += 1.0) if (he_at(w - fall * z) - h0 >= 0.75) { col *= cliff_shade; break; }
			if (sl == 0) for (float q = 1.0; q <= 9.0; q += 1.5) if (he_at(w - vec2(q)) - h0 >= 0.75) { if (q < 3.0) col *= mix(vec3(1.0), cliff_shade, 0.4); if (t != 2 && t != 6 && ch > 0.9) col = mix(wall_l, rock[1], 0.4) * (p.y % 2 == 0 ? 1.0 : 0.6); break; }   // to'kilgan toshlar
			vec2 sx = vec2(0.7, -0.7);
			bool edge = abs(he_at(w + vec2(0.7)) - h0) >= 0.75 || abs(he_at(w - vec2(0.7)) - h0) >= 0.75 || abs(he_at(w + sx) - h0) >= 0.75 || abs(he_at(w - sx) - h0) >= 0.75;
			if (sl == 0 && t != 2) {
				// chetda yer yorib chiqqan toshlar
				// (qatorlar har xil surilgan, toshlar ustma-ust terilib qolmaydi)
				float orow = floor(s.y / 5.0), osx = s.x + 7.0 * hash(int(orow), 6, 97);
				float oc = hash(int(floor(osx / 7.0)), int(orow), 95), od = hash(int(floor(osx / 7.0)), int(orow), 98);
				bool brink = h0 - he_at(w + vec2(5.0)) >= 0.75 || h0 - he_at(w - vec2(5.0)) >= 0.75 || h0 - he_at(w + vec2(4.0, -4.0)) >= 0.75 || h0 - he_at(w + vec2(-4.0, 4.0)) >= 0.75;
				vec2 of = (fract(vec2(osx, s.y) / vec2(7.0, 5.0)) - 0.5) * vec2(7.0, 5.0);
				float ol = length(of / (vec2(3.4, 2.4) * (0.6 + 0.4 * od)));
				float be = back_edge(w, h0), wide = 3.6 + 3.0 * b.g;
				if (edge) col = mix(col, ink, 0.4);
				if (!edge && be <= wide) {
					// tosh qirra: tepasi yorug', ichki cheti to'q, ora-orada yoriq
					float cr = hash(int(floor((s.x + s.y * 0.6 + a.b * 9.0) / 6.0)), 7, 96), gp = hash(p.x, p.y, 99);
					vec3 st = mix(wall_l, rock[2], 0.45) * (0.86 + 0.26 * cr) * (gp > 0.9 ? 1.1 : gp < 0.1 ? 0.88 : 1.0);
					col = be < 2.0 ? st * 1.16 : wide - be < 1.0 ? mix(st, ink, 0.45) : fract((s.x + s.y * 0.6 + a.b * 9.0) / 6.0) < 0.14 ? st * 0.68 : st;
				}
				else if (brink && oc < 0.26 && ol < 1.0) col = mix(wall_l, rock[2], 0.5) * (ol > 0.78 ? 0.5 : of.y < -0.3 ? 1.22 : 0.92);
				else if (edge) {}
				else if (drip > 0.0 && (h0 - he_at(w + vec2(3.0)) >= 0.75 || h0 - he_at(w + vec2(5.0)) >= 0.75)) col = mix(rim, grass[2], 0.4);
				else if (h0 - he_at(w - vec2(2.6)) >= 0.75 || h0 - he_at(w + vec2(2.0, -2.0)) >= 0.75 || h0 - he_at(w + vec2(-2.0, 2.0)) >= 0.75) col = mix(col, rim, 0.3);   // orqa va yon chet
			}
		}
	}
	// Qiyalik: g'ildirak izli tuproq yo'l, ikki chetida toshlar, uchlari atrofdagi yerga singib ketadi
	if (sl > 0) {
		int dir = (sl - 1) % 4;
		vec2 f = fract(w0 / T);
		float q = dir == 0 ? f.x : dir == 1 ? 1.0 - f.x : dir == 2 ? f.y : 1.0 - f.y;
		q = (q + (sl > 4 ? 1.0 : 0.0)) * 0.5;                                                  // 0 — past, 1 — baland
		ivec2 c = ivec2(floor(w0 / T)), e = dir < 2 ? ivec2(0, 1) : ivec2(1, 0);
		float lo = dir < 2 ? f.y : f.x, hi = 1.0 - lo;
		for (int i = 1; i < 5; i++) { if (cell(c - e * i).a < 0.5) break; lo += 1.0; }
		for (int i = 1; i < 5; i++) { if (cell(c + e * i).a < 0.5) break; hi += 1.0; }
		float side = min(lo, hi) * T + (a.g - 0.5) * 12.0 + (b.b - 0.5) * 5.0, mid = abs(lo - hi) * 0.5 * T, len = q * 64.0, hr = hash(p.x, p.y, 45), hk = hash(p.x / 3, p.y / 2, 96);
		float fade = min(len, 64.0 - len) + (hk - 0.5) * 10.0 - mid * mid / 190.0 + 3.0, curb = 8.0 + 3.0 * (a.b - 0.5);
		vec3 dirt = mix(ramp, sand[0], 0.55) * vec3(0.98, 0.9, 0.78) * (0.7 + 0.46 * q);
		if (side > curb) {
			// foydalanuvchi qarori: g'ishtga o'xshash pog'onalarsiz, atrofdagi tuproqning o'zi, balandga qarab yorishadi
			vec3 road = earth * (0.74 + 0.34 * q);
			float rut = abs(mid - 13.0 - (a.g - 0.5) * 9.0 - (b.b - 0.5) * 4.0);
			if (rut < 3.0) road *= hk < 0.25 ? 1.0 : rut < 1.8 ? 0.84 : 0.92;
			else if (rut < 4.2 && hk > 0.4) road *= 1.06;
			// yo'lga ko'milgan yog'och zinalar: uzunligi har xil, usti yorug', ostida soya
			float su = (len + (a.b - 0.5) * 3.0) / 12.0, sv = fract(su) * 12.0, sh = hash(int(floor(su)), c.x * 13 + c.y * 7 + int(lo < hi), 98);
			if (mid < 12.0 + 12.0 * sh && fade > 7.0) {
				vec3 log_c = mix(road, vec3(0.45, 0.29, 0.18), 0.62);
				if (sv < 1.2) road = log_c * 1.45; else if (sv < 2.8) road = log_c * (hr > 0.7 ? 0.85 : 1.0); else if (sv < 4.0) road *= 0.66;
			}
			if (fade > 5.0) col = road;
			else if (fade > 1.0) col = mix(col, road, 0.55);
		} else {
			// chetdagi xarsanglar
			float z = len / 8.5 + (lo < hi ? 0.0 : 0.45);
			int zi = int(floor(z));
			float hz = hash(zi, c.x * 31 + c.y * 57 + int(lo < hi), 97), R = 0.55 + 0.6 * hz * hz;
			vec2 o = vec2((fract(z) - 0.5) * 8.5 / 4.3, (side - 4.2) / 4.0) / R;
			float ol = length(o);
			vec3 st = mix(wall_l, rock[2], 0.5) * (0.84 + 0.25 * hz) * (0.86 + 0.2 * q);
			if (ol < 1.0) col = ol > 0.8 ? mix(st, ink, 0.6) : st * (dot(o, lo < hi ? vec2(0.2, -1.0) : vec2(0.2, 1.0)) > 0.15 ? 1.14 : 0.9) * (hr > 0.9 ? 1.1 : 1.0);
			else col = mix(col, dirt * 0.8, side > 4.0 ? 0.55 : 0.15);
		}
	}
	return min(col, vec3(1.0));
}

void fragment() {
	ivec2 p = ivec2(floor(chunk.xy + UV * chunk.zw));
	vec2 s = vec2(p) + origin;
	vec2 c = s + 0.5;
	vec2 w = vec2(c.y / (2.0 * KY) + c.x / 2.0, c.y / (2.0 * KY) - c.x / 2.0);
	COLOR = vec4(0.0);
	// relyef: shu pikselda ko'rinadigan eng baland yer. Undan keyin hammasi tekis yerdagidek, faqat shuncha pastdagi nuqtadan olinadi
	float face = 0.0;
	if (span.y > span.x) {
		float up = 0.0, z = span.y, ramp_ = 0.0;
		for (int i = 0; i < 150; i++) {
			vec2 e = w + vec2(z / (2.0 * KY));
			vec4 q = cell(ivec2(floor(e / T)));
			up = lift_at(e, q);
			ramp_ = q.a;
			if (up >= z - 0.5 || z <= span.x) break;
			z = mod(q.b, 2.0) > 0.5 ? max(up, z - 40.0) : z - 1.0;
		}
		up = floor(up + 0.5);
		if (up - z >= (ramp_ > 0.5 ? 5.0 : 1.0)) face = up - z;   // qiyalikning o'zi devor emas
		vec2 far = w + vec2(up / (2.0 * KY)), lim = vec2(map_size) * T;
		if (min(far.x, far.y) < 0.0 || far.x >= lim.x || far.y >= lim.y) { up = 0.0; face = 0.0; }   // xarita burchagi: qora joy qolmasin
		p.y += int(up);
		s.y += up;
		c.y += up;
		w += vec2(up / (2.0 * KY));
	}
	if (w.x >= 0.0 && w.y >= 0.0 && w.x < float(map_size.x) * T && w.y < float(map_size.y) * T && type_at(w) != 5) {
		vec4 ti = cell(ivec2(floor(w / T)));
		int t = kind_at(w);
		float pick = 0.0;
		int m = t == 2 || t == 6 || t == 1 || t == 7 ? 0 : stamp(p, t, false, pick);
		if (m == 0 && (t == 0 || t == 3 || t == 4)) m = stamp(p, t, true, pick);
		// chetda 4 nuqta o'rtachasi, ichkarida bitta. Bitta tsiklda: ground() har chaqirilgan joyda qayta ko'chiriladi va shader tayyorlanishi 5 baravar cho'ziladi
		vec3 col = vec3(0.0);
		float sea = 0.0;
		int n = ti.b > 2.5 && t != 1 ? 1 : 4;
		for (int i = 0; i < n; i++) {
			float e = 1.0;   // chetda bitta nuqtasi ham quruqlik bo'lsa, piksel jonlantirilmaydi
			col += ground(n == 1 ? c : s + vec2(0.25 + 0.5 * float(i & 1), 0.25 + 0.5 * float(i >> 1)), p, m, pick, face, e);
			sea = max(sea, face > 0.0 ? 1.0 : e);
		}
		col /= float(n);
		COLOR = vec4(col, sea);
	}
}
