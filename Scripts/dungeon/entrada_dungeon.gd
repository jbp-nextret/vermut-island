extends Node3D
class_name EntradaDungeon
## L'entrada a la dungeon de sota una ruïna: un forat amb escales i una llum morada.
## Amb F s'hi baixa (es desa la partida abans: vegeu Incursio).

var profunditat := 0
var bioma := "prat"

static func crear(p_profunditat: int, p_bioma: String) -> EntradaDungeon:
	var e := EntradaDungeon.new()
	e.name = "EntradaDungeon"
	e.profunditat = p_profunditat
	e.bioma = p_bioma
	return e

func _ready():
	add_to_group("interactuables")
	# El forat
	var forat := MeshInstance3D.new()
	var pla := PlaneMesh.new()
	pla.size = Vector2(1.3, 1.3)
	forat.mesh = pla
	var negre := StandardMaterial3D.new()
	negre.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	negre.albedo_color = Color(0.03, 0.02, 0.05)
	forat.material_override = negre
	forat.position.y = 0.03
	add_child(forat)
	# El marc de pedra
	var pedra := StandardMaterial3D.new()
	pedra.albedo_color = Color(0.55, 0.52, 0.5)
	for i in 4:
		var vora := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.7, 0.18, 0.2)
		vora.mesh = b
		vora.material_override = pedra
		vora.rotation.y = i * PI / 2.0
		vora.position = Vector3(0, 0.09, 0).rotated(Vector3.UP, i * PI / 2.0) + Vector3(0, 0, 0.75).rotated(Vector3.UP, i * PI / 2.0)
		add_child(vora)
	var llum := OmniLight3D.new()
	llum.light_color = Color(0.7, 0.4, 1.0)
	llum.light_energy = 1.2
	llum.omni_range = 2.5
	llum.position.y = 0.4
	add_child(llum)
	var boira := CPUParticles3D.new()
	boira.amount = 8
	boira.lifetime = 1.6
	boira.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	boira.emission_box_extents = Vector3(0.5, 0.0, 0.5)
	boira.direction = Vector3.UP
	boira.spread = 10.0
	boira.initial_velocity_min = 0.2
	boira.initial_velocity_max = 0.5
	boira.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.75, 0.5, 1.0)
	q.material = m
	boira.mesh = q
	add_child(boira)

func pot_interactuar(_jugador: Node) -> bool:
	return not Incursio.activa and GameState.pot_atacar()

func text_interaccio(_jugador: Node) -> String:
	return "🕳 Baixar a la dungeon (es desa la partida)"

func punt_interaccio() -> Vector3:
	return global_position + Vector3.UP * 0.3

func interactuar(_interaccio: Node) -> void:
	# On tornaràs: just al costat del forat
	var j := get_tree().get_first_node_in_group("player") as Node3D
	var tornada := global_position + Vector3(0, 0.5, 1.6)
	if j:
		var fora := j.global_position - global_position
		fora.y = 0
		if fora.length() > 0.2:
			tornada = global_position + fora.normalized() * 1.6 + Vector3.UP * 0.5
	Incursio.entrar(self, profunditat, bioma, tornada)
