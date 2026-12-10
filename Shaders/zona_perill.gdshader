shader_type spatial;
// La zona vermella d'un atac que arriba: un cercle o un rectangle a terra, amb la vora
// marcada, que es va omplint (progres 0 → 1). Quan és plena, l'atac cau.
// Pixelada (texels de mida_texel unitats) com la resta.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform int forma = 0;            // 0 = cercle, 1 = rectangle
uniform float progres = 0.0;
uniform vec2 mida = vec2(2.0);    // en unitats del món (la del quad)
uniform vec4 color : source_color = vec4(1.0, 0.15, 0.1, 1.0);
uniform float mida_texel = 0.1;

void fragment() {
	vec2 p = (floor((UV - 0.5) * mida / mida_texel) + 0.5) * mida_texel;   // en unitats, centrat
	vec2 r = mida * 0.5;
	float dins;
	float vora;
	float omplert;
	if (forma == 0) {
		float d = length(p) / r.x;
		dins = step(d, 1.0);
		vora = step(1.0 - 0.12, d) * dins;
		omplert = step(d, progres);
	} else {
		vec2 q = abs(p) / r;
		dins = step(max(q.x, q.y), 1.0);
		vora = step(1.0 - 0.1, max(q.x, q.y)) * dins;
		// El rectangle s'omple des del seu origen (UV.y = 1) cap endavant
		omplert = step(1.0 - UV.y, progres);
	}
	float pols = 0.75 + 0.25 * sin(TIME * 14.0);
	ALBEDO = color.rgb;
	ALPHA = dins * max(vora * 0.9 * pols, max(0.18, omplert * 0.45));
}
