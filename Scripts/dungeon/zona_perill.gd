extends Node3D
class_name ZonaPerill
## Un atac d'àrea anunciat: primer surt la zona vermella a terra i es va omplint; quan és
## plena, l'atac cau i fa mal si hi ets a dins (l'esquiva, que fa invulnerable, també
## salva). Cercle (explosió) o rectangle (envestida, raig).

const SHADER := preload("res://Shaders/zona_perill.gdshader")

var forma := 0
var mida := Vector2(2, 2)
var durada := 1.0
var dany := 15
var temps := 0.0
var material: ShaderMaterial
var acabada := false
signal caiguda   # quan l'atac cau

static func cercle(pare: Node, centre: Vector3, radi: float, p_durada: float, p_dany: int) -> ZonaPerill:
	var z := ZonaPerill.new()
	z.forma = 0
	z.mida = Vector2(radi * 2.0, radi * 2.0)
	z.durada = p_durada
	z.dany = p_dany
	pare.add_child(z)
	z.global_position = centre + Vector3.UP * 0.04
	return z

## Un rectangle que surt d'`origen` cap a `direccio`
static func rectangle(pare: Node, origen: Vector3, direccio: Vector3, llarg: float, ample: float, p_durada: float, p_dany: int) -> ZonaPerill:
	var z := ZonaPerill.new()
	z.forma = 1
	z.mida = Vector2(ample, llarg)
	z.durada = p_durada
	z.dany = p_dany
	pare.add_child(z)
	var d := Vector3(direccio.x, 0, direccio.z).normalized()
	z.global_position = origen + d * llarg * 0.5 + Vector3.UP * 0.04
	z.global_basis = Basis.looking_at(-d, Vector3.UP)   # +Z local cap enrere: UV.y=1 a l'origen
	return z

func _ready():
	var malla := MeshInstance3D.new()
	var pla := PlaneMesh.new()
	pla.size = mida
	malla.mesh = pla
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("forma", forma)
	material.set_shader_parameter("mida", mida)
	malla.material_override = material
	add_child(malla)

func _process(delta):
	if acabada:
		return
	temps += delta
	material.set_shader_parameter("progres", clampf(temps / durada, 0.0, 1.0))
	if temps >= durada:
		_caure()

func _caure():
	acabada = true
	if conte(_jugador_pos()):
		SalutJugador.prendre_dany(dany)
		var j := get_tree().get_first_node_in_group("player")
		if j and j.has_method("camera_shake"):
			j.camera_shake(0.25)
	caiguda.emit()
	_esclat()
	var t := create_tween()
	t.tween_method(func(v): material.set_shader_parameter("color", Color(1, 0.6, 0.3, v)), 1.0, 0.0, 0.25)
	t.tween_callback(queue_free)

func _jugador_pos() -> Vector3:
	var j := get_tree().get_first_node_in_group("player") as Node3D
	return j.global_position if j else Vector3.INF

## Si un punt del món és dins de la zona
func conte(p: Vector3) -> bool:
	if p == Vector3.INF:
		return false
	var local := global_transform.affine_inverse() * p
	if absf(local.y) > 2.5:
		return false
	if forma == 0:
		return Vector2(local.x, local.z).length() <= mida.x * 0.5
	return absf(local.x) <= mida.x * 0.5 and absf(local.z) <= mida.y * 0.5

## Unes guspires i pols quan cau
func _esclat():
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = int(clampf(mida.x * mida.y * 3.0, 12, 60))
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(mida.x * 0.5, 0.05, mida.y * 0.5)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -6, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 0.45, 0.2)
	q.material = m
	p.mesh = q
	add_child(p)
	p.emitting = true
