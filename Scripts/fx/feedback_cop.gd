extends RefCounted
class_name FeedbackCop
## Efectes compartits perquè els cops es notin (als que dones i als que reps):
##  - espurnes: un esclat de trossets de llum on toca el cop
##  - aixafar: el sprite s'aixafa i torna (squash & stretch)
##  - vinyeta: el vermell a les vores de la pantalla quan et fan mal

static var _material_espurna: StandardMaterial3D
static var _vinyeta: ColorRect

static func espurnes(pare: Node, on: Vector3, color: Color, quantes := 10, forca := 1.0) -> void:
	if pare == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = quantes
	p.lifetime = 0.28
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.5 * forca
	p.initial_velocity_max = 5.5 * forca
	p.damping_min = 8.0
	p.damping_max = 12.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var corba := Curve.new()
	corba.add_point(Vector2(0, 1))
	corba.add_point(Vector2(1, 0))
	p.scale_amount_curve = corba
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	if _material_espurna == null:
		_material_espurna = StandardMaterial3D.new()
		_material_espurna.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material_espurna.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_material_espurna.vertex_color_use_as_albedo = true
		_material_espurna.no_depth_test = true
		_material_espurna.render_priority = 10
	q.material = _material_espurna
	p.mesh = q
	p.color = color
	pare.add_child(p)
	p.global_position = on
	p.emitting = true
	p.finished.connect(p.queue_free)

## El sprite s'eixampla i s'aplana un moment i torna a la mida (sense perdre la seva escala)
static func aixafar(node: Node3D, forca := 1.0) -> void:
	if node == null:
		return
	if not node.has_meta("escala_base"):
		node.set_meta("escala_base", node.scale)
	var base: Vector3 = node.get_meta("escala_base")
	var t := node.create_tween()
	node.scale = base * Vector3(1.0 + 0.35 * forca, 1.0 - 0.3 * forca, 1.0)
	t.tween_property(node, "scale", base * Vector3(1.0 - 0.12 * forca, 1.0 + 0.15 * forca, 1.0), 0.06)
	t.tween_property(node, "scale", base, 0.1)

## Les vores de la pantalla es tenyeixen de vermell i s'esvaeixen
static func vinyeta(arbre: SceneTree, forca := 1.0) -> void:
	if not is_instance_valid(_vinyeta):
		var capa := CanvasLayer.new()
		capa.layer = 90
		capa.name = "VinyetaDany"
		_vinyeta = ColorRect.new()
		_vinyeta.set_anchors_preset(Control.PRESET_FULL_RECT)
		_vinyeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Shader.new()
		s.code = """
shader_type canvas_item;
uniform float forca = 0.0;
void fragment() {
	vec2 c = UV - 0.5;
	float d = length(c * vec2(1.0, 0.75)) * 2.0;
	float a = smoothstep(0.55, 1.15, d) * forca;
	COLOR = vec4(0.85, 0.05, 0.08, a * 0.75);
}
"""
		var m := ShaderMaterial.new()
		m.shader = s
		_vinyeta.material = m
		capa.add_child(_vinyeta)
		arbre.root.add_child(capa)
	var mat := _vinyeta.material as ShaderMaterial
	var t := _vinyeta.create_tween()
	mat.set_shader_parameter("forca", clampf(forca, 0.0, 1.0))
	t.tween_method(func(v): mat.set_shader_parameter("forca", v), clampf(forca, 0.0, 1.0), 0.0, 0.45).set_ease(Tween.EASE_IN)
