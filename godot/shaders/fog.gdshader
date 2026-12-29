shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Tuman: katak qiymatlari (alfa 0, 120, 255) kubik B-splayn bilan silliqlanadi, chet arra tishli bo'lmaydi.
// Qimmat hisob (har nuqtaga 16 o'qish), shuning uchun faqat tuman o'zgarganda kichik teksturaga chiziladi
// (WorldView._fog_vp, katakka FOG_K nuqta); ekranga uni fog_show.gdshader chiqaradi.
const float KY = 0.57735;   // U.KY
uniform sampler2D cur : filter_linear, repeat_disable;
uniform sampler2D lift : filter_linear, repeat_disable;   // relief.gd: tepalik ekranda ko'tarilgan, tumani ham
uniform vec2 span;

float soft(sampler2D t, vec2 p) {
	vec2 sz = vec2(textureSize(t, 0));
	p -= 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 g = 1.0 - f;
	vec2 w0 = g * g * g / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 b = 1.0 - w0 - w1;
	// 16 ta nuqta o'rniga 4 ta chiziqli o'qish
	vec2 lo = (i - 0.5 + w1 / (w0 + w1)) / sz;
	vec2 hi = (i + 1.5 + f * f * f / 6.0 / b) / sz;
	return mix(mix(texture(t, lo).a, texture(t, vec2(hi.x, lo.y)).a, b.x), mix(texture(t, vec2(lo.x, hi.y)).a, texture(t, hi).a, b.x), b.y);
}

// Yarim katakka surilgan to'rtta nuqta o'rtachasi: ekrandagi gorizontal va vertikal chetlarning romb-romb to'lqini yo'qoladi
float fog(sampler2D t, vec2 p) {
	return (soft(t, p + vec2(0.5, 0.0)) + soft(t, p - vec2(0.5, 0.0)) + soft(t, p + vec2(0.0, 0.5)) + soft(t, p - vec2(0.0, 0.5))) / 4.0;
}

void fragment() {
	vec2 p = UV * vec2(textureSize(cur, 0));
	if (span.y > span.x) {
		vec2 n = vec2(textureSize(lift, 0)) / 4.0;
		float z = span.y;
		for (int i = 0; i < 80; i++) {
			vec2 r = texture(lift, (p - 2.0 + z / (64.0 * KY)) / n).rg;
			if (min(r.r, r.g) >= z - 1.0 || z <= span.x) break;
			z -= 2.0;
		}
		p += max(z, span.x) / (64.0 * KY);
	}
	COLOR = vec4(fog(cur, p), 0.0, 0.0, 1.0);
}
