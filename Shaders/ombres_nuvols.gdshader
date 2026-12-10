shader_type spatial;
// Ombres de núvols que passen pel terra (i pel que hi ha a sobre). Va en un quad de
// pantalla completa fill de la càmera, com el postprocessat, però sempre actiu (no depèn
// de F10). Per a cada píxel es reconstrueix on és al món (amb la profunditat) i es mira
// el soroll Perlin (`soroll`, una textura sense costures que es repeteix) en el pla XZ.
// Enfosqueix el que hi ha a sota pintant negre amb l'alfa de l'ombra (no blend_mul: amb
// Compatibility el color passa pel tonemapping abans de barrejar i ho enfosquia tot).
// Els paràmetres els posa Ambient (vent, dia/nit, com d'ennuvolat és).
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest;
uniform sampler2D soroll : repeat_enable, filter_linear;
uniform float ombra_nuvols = 0.0;          // 0 = cap ombra
uniform vec2 desplacament_nuvols = vec2(0.0);
uniform float mida_nuvols = 48.0;          // unitats del món que ocupa la textura
uniform float cobertura = 0.5;             // més alt = menys núvols
uniform float vora = 0.07;                 // com de definida és la vora (petit = més marcada)
uniform vec3 color_ombra : source_color = vec3(0.04, 0.07, 0.16);   // fosca i blavosa
// Pixelada com la boira: el soroll es mira en "texels" quadrats del món i la vora fa un
// graó intermedi en lloc d'un degradat
uniform float mida_texel = 0.1;
uniform float graons = 3.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	float d = texture(DEPTH_TEXTURE, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 vista = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vista.xyz /= vista.w;
	float ombra = 0.0;
	// (el cel i el que és molt lluny no)
	if (ombra_nuvols > 0.001 && -vista.z < 400.0) {
		vec3 mon = (INV_VIEW_MATRIX * vec4(vista.xyz, 1.0)).xyz;
		vec2 texel = (floor(mon.xz / mida_texel) + 0.5) * mida_texel;
		vec2 p = (texel - desplacament_nuvols) / mida_nuvols;
		float n = texture(soroll, p).r;
		float s = smoothstep(cobertura, cobertura + vora, n);
		ombra = ombra_nuvols * ceil(s * graons) / graons;
	}
	ALBEDO = color_ombra;
	ALPHA = ombra;
}
