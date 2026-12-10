extends Node3D
class_name SortidaDungeon
## Per on se surt de la dungeon (F): l'escala de l'entrada (tornes a dalt amb el que
## portis) o el portal que s'obre en derrotar el guardià.

enum Tipus { ESCALA, PORTAL }
var tipus := Tipus.ESCALA

static func crear(p_tipus: Tipus) -> SortidaDungeon:
	var s := SortidaDungeon.new()
	s.tipus = p_tipus
	return s

func _ready():
	add_to_group("interactuables")
	if tipus == Tipus.ESCALA:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.45, 0.42, 0.4)
		for i in 4:
			var grao := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.6, 0.25, 2.0)
			grao.mesh = b
			grao.material_override = m
			grao.position = Vector3(-i * 0.45, 0.125 + i * 0.25, 0)
			add_child(grao)
		var llum := OmniLight3D.new()
		llum.light_color = Color(0.8, 0.85, 1.0)
		llum.omni_range = 3.0
		llum.position = Vector3(-1.0, 1.8, 0)
		add_child(llum)
	else:
		# Un anell de llum que gira
		var anell := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.9
		t.outer_radius = 1.15
		anell.mesh = t
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.6, 0.9, 1.0)
		anell.material_override = m
		anell.rotation_degrees.x = 90
		anell.position.y = 1.3
		add_child(anell)
		var tw := anell.create_tween().set_loops()
		tw.tween_property(anell, "rotation_degrees:y", 360.0, 3.0).from(0.0)
		var llum := OmniLight3D.new()
		llum.light_color = Color(0.6, 0.9, 1.0)
		llum.light_energy = 2.0
		llum.omni_range = 6.0
		llum.position.y = 1.3
		add_child(llum)

func pot_interactuar(_jugador: Node) -> bool:
	return true

func text_interaccio(_jugador: Node) -> String:
	return "⬆ Tornar a la superfície" if tipus == Tipus.ESCALA else "🌀 Sortir amb el botí"

func punt_interaccio() -> Vector3:
	return global_position + Vector3.UP * 0.5

func interactuar(_interaccio: Node) -> void:
	Incursio.sortir()
