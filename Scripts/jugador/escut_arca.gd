extends Node3D
class_name EscutArca
## L'habilitat "Escut arcà" (Q, amb l'espasa equipada): una esfera de màgia envolta el personatge
## uns segons (no reps mal) i, en invocar-la, fa un esclat que empeny els enemics del
## voltant, els fa una mica de mal i esborra els projectils propers. Mentre dura, els
## enemics que s'hi acosten reboten. Costa mana i es recarrega.
##   rang 1: 3 s, recàrrega 12 s · rang 2: 4 s, 10 s · rang 3: 5 s, 8 s
## (a les dungeons es pot tenir temporalment amb la millora "Esfera arcana")

const COST_MANA := 15.0
const RADI_ESCLAT := 3.6
const EMPENTA_ESCLAT := 22.0
const RADI_ESFERA := 0.95

var jugador: CharacterBody3D
var recarrega := 0.0
var actiu_fins := 0.0
var esfera: MeshInstance3D
var material_esfera: ShaderMaterial

func _ready():
	jugador = get_parent() as CharacterBody3D
	esfera = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = RADI_ESFERA
	s.height = RADI_ESFERA * 2.0
	s.radial_segments = 24
	s.rings = 12
	esfera.mesh = s
	material_esfera = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(0.45, 0.75, 1.0);
uniform float forca = 1.0;
uniform float flaix = 0.0;
void fragment() {
	float vora = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	// Franges que pugen (en graons, com un sprite)
	float franges = step(0.82, fract(UV.y * 9.0 - TIME * 0.8)) * 0.35;
	float hex = step(0.9, fract(UV.x * 18.0 + floor(UV.y * 9.0) * 0.5)) * 0.2;
	float a = clamp(vora * 0.9 + franges + hex * vora + 0.06, 0.0, 1.0);
	ALBEDO = mix(color, vec3(1.0), flaix);
	ALPHA = a * forca * (0.55 + flaix);
}
"""
	material_esfera.shader = sh
	esfera.material_override = material_esfera
	esfera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	esfera.position = Vector3.UP * 0.8
	esfera.visible = false
	add_child(esfera)

func rang() -> int:
	return roundi(Progressio.valor("escut"))

func durada() -> float:
	return 2.0 + 1.0 * maxi(1, rang())

func recarrega_total() -> float:
	return maxf(6.0, 14.0 - 2.0 * maxi(1, rang()))

func actiu() -> bool:
	return Time.get_ticks_msec() / 1000.0 < actiu_fins

## Invoca l'escut si es pot (retorna si s'ha fet)
func invocar() -> bool:
	if not Progressio.te("escut") or recarrega > 0.0:
		return false
	if not jugador.gastar_mana(COST_MANA):
		return false
	recarrega = recarrega_total()
	var ara := Time.get_ticks_msec() / 1000.0
	actiu_fins = ara + durada()
	SalutJugador.invulnerable_fins = maxf(SalutJugador.invulnerable_fins, actiu_fins)
	esfera.visible = true
	esfera.scale = Vector3.ONE * 0.2
	var t := create_tween()
	t.tween_property(esfera, "scale", Vector3.ONE * 1.25, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(esfera, "scale", Vector3.ONE, 0.15)
	material_esfera.set_shader_parameter("flaix", 1.0)
	create_tween().tween_method(func(v): material_esfera.set_shader_parameter("flaix", v), 1.0, 0.0, 0.35)
	_esclat()
	if jugador.has_method("camera_shake"):
		jugador.camera_shake(0.25)
	return true

func _process(delta):
	recarrega = maxf(0.0, recarrega - delta)
	if not esfera.visible:
		return
	var queda := actiu_fins - Time.get_ticks_msec() / 1000.0
	if queda <= 0.0:
		esfera.visible = false
		return
	# Parpelleja quan s'acaba
	material_esfera.set_shader_parameter("forca", 1.0 if queda > 0.8 or fmod(queda, 0.2) > 0.08 else 0.25)
	# Els enemics que toquen l'esfera reboten
	for e in _enemics():
		var fora: Vector3 = e.global_position - jugador.global_position
		fora.y = 0.0
		if fora.length() < RADI_ESFERA + 0.45 and "empenta" in e:
			e.empenta = fora.normalized() * 8.0
	# I els projectils s'hi desfan
	for p in get_tree().current_scene.get_children():
		if p is ProjectilEnemic and p.global_position.distance_to(esfera.global_position) < RADI_ESFERA + 0.2:
			FeedbackCop.espurnes(get_tree().current_scene, p.global_position, Color(0.6, 0.85, 1.0), 6)
			p.queue_free()

func _enemics() -> Array:
	return get_tree().get_nodes_in_group("enemics") + get_tree().get_nodes_in_group("criatures_salvatges")

## L'esclat en invocar-lo: empenta, una mica de mal, sense projectils al voltant i una ona
func _esclat():
	var centre := jugador.global_position
	var dany := 6 + 4 * maxi(1, rang())
	for e in _enemics():
		if not is_instance_valid(e):
			continue
		var fora: Vector3 = e.global_position - centre
		fora.y = 0.0
		if fora.length() > RADI_ESCLAT:
			continue
		if e.has_method("prendre_dany"):
			e.prendre_dany(dany, centre)
		if is_instance_valid(e) and "empenta" in e:
			var prop := 1.0 - fora.length() / RADI_ESCLAT * 0.5
			e.empenta = (fora.normalized() if fora.length() > 0.01 else Vector3.RIGHT) * EMPENTA_ESCLAT * prop
	for p in get_tree().current_scene.get_children():
		if p is ProjectilEnemic and p.global_position.distance_to(centre) < RADI_ESCLAT:
			p.queue_free()
	_ona(centre)
	FeedbackCop.espurnes(get_tree().current_scene, centre + Vector3.UP * 0.8, Color(0.6, 0.85, 1.0), 24, 1.8)

## Un anell de llum a terra que s'eixampla fins al radi de l'esclat
func _ona(centre: Vector3):
	var anell := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.orientation = PlaneMesh.FACE_Y
	anell.mesh = q
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float progres = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float gruix = mix(0.25, 0.06, progres);
	float a = step(1.0 - gruix, d) * step(d, 1.0);
	// en graons (pixelat)
	a *= (1.0 - progres);
	ALBEDO = vec3(0.55, 0.8, 1.0);
	ALPHA = a;
}
"""
	m.shader = sh
	anell.material_override = m
	anell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(anell)
	anell.global_position = centre + Vector3.UP * 0.08
	anell.scale = Vector3.ONE * 0.3
	var t := anell.create_tween().set_parallel(true)
	t.tween_property(anell, "scale", Vector3.ONE * RADI_ESCLAT, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v): m.set_shader_parameter("progres", v), 0.0, 1.0, 0.32)
	t.chain().tween_callback(anell.queue_free)
