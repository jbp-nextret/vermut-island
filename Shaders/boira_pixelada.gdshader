shader_type spatial;
// Boira pixelada (quad de pantalla completa fill de la càmera, com les ombres de núvols):
//  - més com més lluny del personatge (el voltant del jugador queda clar)
//  - arran de terra i de mar, a les zones baixes, més espessa, amb filagarses de soroll
//    que es mouen amb el vent
//  - pixelada: l'opacitat va a graons amb dithering ordenat (Bayer 4 × 4), en blocs de
//    `mida_bloc` píxels; amb la baixa resolució (pixel art) els blocs ja són grossos
// Els valors els posa Ambient (Meteorologia.boira, la pluja i la boira del matí).
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest;
uniform sampler2D soroll : repeat_enable, filter_linear;
uniform float densitat = 0.0;              // 0 = gens
uniform vec3 color_boira : source_color = vec3(0.8, 0.84, 0.9);
uniform float distancia_clara = 30.0;      // fins on no hi ha boira (la del personatge)
uniform float alcada_boira = 1.6;          // per sota d'aquesta alçada, la boira de terra
uniform vec2 desplacament = vec2(0.0);
uniform float mida_bloc = 2.0;
uniform float graons = 6.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	if (densitat < 0.001) {
		discard;
	}
	float d = texture(DEPTH_TEXTURE, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 vista = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vista.xyz /= vista.w;
	float dist = min(-vista.z, 600.0);
	vec3 mon = (INV_VIEW_MATRIX * vec4(vista.xyz, 1.0)).xyz;
	// Lluny
	float lluny = 1.0 - exp(-max(dist - distancia_clara, 0.0) * 0.05);
	// Arran de terra, amb filagarses
	float fila = texture(soroll, (mon.xz - desplacament * 1.4) / 26.0).r;
	float baixa = clamp((alcada_boira - mon.y) / 1.6, 0.0, 1.0) * smoothstep(0.3, 0.7, fila);
	float a = clamp(densitat * (lluny * 0.9 + baixa * 0.75), 0.0, 0.88);
	// Pixelada: a graons, amb dithering
	ivec2 p = ivec2(floor(FRAGCOORD.xy / mida_bloc)) % 4;
	float llindar = BAYER[p.y * 4 + p.x] / 16.0;
	a = floor(a * graons + llindar) / graons;
	ALBEDO = color_boira;
	ALPHA = a;
}
