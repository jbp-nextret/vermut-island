extends Area3D
class_name ProjectilEnemic
## Una bola d'energia que dispara un enemic de la dungeon. Va en línia recta; si toca el
## jugador li fa mal (si no esquiva), i si toca una paret s'apaga.

var direccio := Vector3.FORWARD
var velocitat := 6.0
var dany := 10
var vida_util := 5.0
var color := Color(1.0, 0.3, 0.45)
var temps := 0.0
static var _malla: SphereMesh

static func disparar(pare: Node, des_de: Vector3, dir: Vector3, p_velocitat := 6.0, p_dany := 10, p_color := Color(1.0, 0.3, 0.45)) -> ProjectilEnemic:
	var p := ProjectilEnemic.new()
	p.direccio = Vector3(dir.x, 0, dir.z).normalized()
	p.velocitat = p_velocitat
	p.dany = p_dany
	p.color = p_color
	pare.add_child(p)
	p.global_position = des_de
	return p

func _ready():
	collision_layer = 0
	collision_mask = 1 | 2
	monitoring = true
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.22
	forma.shape = esfera
	add_child(forma)
	var nucli := MeshInstance3D.new()
	if _malla == null:
		_malla = SphereMesh.new()
		_malla.radius = 0.18
		_malla.height = 0.36
		_malla.radial_segments = 8
		_malla.rings = 4
	nucli.mesh = _malla
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color.lightened(0.5)
	nucli.material_override = m
	nucli.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nucli)
	# L'aura
	var aura := MeshInstance3D.new()
	aura.mesh = _malla
	aura.scale = Vector3.ONE * 1.8
	var ma := StandardMaterial3D.new()
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ma.albedo_color = Color(color, 0.4)
	aura.material_override = ma
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura)
	var llum := OmniLight3D.new()
	llum.light_color = color
	llum.omni_range = 1.6
	llum.light_energy = 0.8
	add_child(llum)
	body_entered.connect(_xoc)

func _physics_process(delta):
	global_position += direccio * velocitat * delta
	temps += delta
	if temps > vida_util:
		queue_free()

func _xoc(cos: Node):
	if cos.is_in_group("player"):
		SalutJugador.prendre_dany(dany)
		if cos.has_method("camera_shake"):
			cos.camera_shake(0.12)
		queue_free()
	elif cos is StaticBody3D or cos is GridMap:
		queue_free()
