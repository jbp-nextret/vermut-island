shader_type spatial;
// Boira pixelada (quad de pantalla completa fill de la càmera, com les ombres de núvols):
//  - més com més lluny del personatge (el voltant del jugador queda clar)
//  - arran de terra i de mar, a les zones baixes, més espessa, amb filagarses de soroll
//    que es mouen amb el vent
//  - pixelada com un sprite: les filagarses es mostregen a "texels" del món de
//    `mida_texel` unitats (taques quadrades) i l'opacitat va a graons nets; només una mica
//    de dithering a les vores entre graons (`dithering`), perquè sembli boira i no trama
// Els valors els posa Ambient (Meteorologia.boira, la pluja i la boira del matí).
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest;
uniform sampler2D soroll : repeat_enable, filter_linear;
uniform float densitat = 0.0;              // 0 = gens
uniform vec3 color_boira : source_color = vec3(0.8, 0.84, 0.9);
uniform float distancia_clara = 30.0;      // fins on no hi ha boira (la del personatge)
uniform float alcada_boira = 3.0;          // per sota d'aquesta alçada, la boira de terra (la illa és a 1-2)
uniform vec2 desplacament = vec2(0.0);
uniform float mida_bloc = 1.0;
uniform float graons = 7.0;
uniform float mida_texel = 0.1;            // unitats del món (2 píxels del personatge, que en fa 0,05 per píxel)
uniform float dithering = 0.3;             // 0 = graons nets, 1 = tota la trama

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
	vec2 texel = (floor(mon.xz / mida_texel) + 0.5) * mida_texel;
	float fila = texture(soroll, (texel - desplacament * 1.4) / 26.0).r;
	float baixa = clamp((alcada_boira - mon.y) / 1.6, 0.0, 1.0) * smoothstep(0.25, 0.75, fila);
	float a = clamp(densitat * (lluny * 0.9 + baixa * 1.1), 0.0, 0.88);
	// Pixelada: a graons, amb dithering
	ivec2 p = ivec2(floor(FRAGCOORD.xy / mida_bloc)) % 4;
	float llindar = 0.5 + (BAYER[p.y * 4 + p.x] / 16.0 - 0.5) * dithering;
	a = floor(a * graons + llindar) / graons;
	ALBEDO = color_boira;
	ALPHA = a;
}
