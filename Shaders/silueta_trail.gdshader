shader_type spatial;
// Fantasma del trail (esquiva i estocada): la silueta del sprite d'un sol color, que
// s'esvaeix. La transparència la posa el modulate del Sprite3D (COLOR.a).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform sampler2D textura : source_color, filter_nearest;
uniform vec3 color : source_color = vec3(0.6, 0.9, 1.0);

void vertex() {
	// De cara a la càmera del tot (també a la vista maqueta)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float a = texture(textura, UV).a;
	if (a < 0.5) {
		discard;
	}
	ALBEDO = color;
	ALPHA = COLOR.a;
}
