extends Node3D
class_name DecoracioMon
## Flors, mates, bolets i pedretes per l'herba de les illes (només decoració: no es
## recullen ni xoquen). Cada bioma té les seves (Biomes):
##   prat: flors de colors i tulipes · costa: herba seca, flors blanques i grogues, pedretes
##   bosc humit: bolets, falgueres i flors blaves · terres roges: flors taronges i vermelles
##   volcà: pedretes fosques i poca herba seca
## Són sprites de 16 × 16 dibuixats aquí, amb el shader de vegetació (vent i de cara a la
## càmera). Sempre surten igual (la llavor és la cel·la). En llaurar una cel·la, la seva
## decoració desapareix (`treure_a`).

const MIDA_PIXEL := 0.05   # la mateixa escala de píxels que el personatge
const DENSITAT := {"prat": 0.24, "costa": 0.2, "bosc": 0.42, "argila": 0.26, "volca": 0.1}
const DENSITAT_PRINCIPAL := 0.2
const SHADER := preload("res://Shaders/vegetation_wind.gdshader")

## Què hi surt a cada bioma: [tipus de dibuix, color, pes]
const CONJUNTS := {
	"prat": [["flor", Color(0.98, 0.98, 0.95), 3], ["flor", Color(1.0, 0.85, 0.25), 3], ["flor", Color(0.78, 0.55, 0.95), 2],
		["flor", Color(0.95, 0.3, 0.3), 2], ["tulipa", Color(1.0, 0.55, 0.7), 2], ["mata", Color(0.3, 0.62, 0.22), 5]],
	"costa": [["sec", Color(0.85, 0.78, 0.45), 5], ["flor", Color(0.98, 0.98, 0.95), 2], ["flor", Color(1.0, 0.88, 0.35), 2],
		["pedres", Color(0.82, 0.78, 0.7), 2]],
	"bosc": [["bolet", Color(0.85, 0.2, 0.15), 2], ["bolet", Color(0.75, 0.55, 0.35), 2], ["falguera", Color(0.18, 0.45, 0.2), 5],
		["flor", Color(0.45, 0.6, 1.0), 2], ["mata", Color(0.2, 0.42, 0.18), 3]],
	"argila": [["flor", Color(1.0, 0.55, 0.15), 3], ["flor", Color(0.9, 0.25, 0.15), 2], ["tulipa", Color(1.0, 0.7, 0.2), 2],
		["sec", Color(0.8, 0.6, 0.35), 3], ["pedres", Color(0.7, 0.42, 0.3), 2]],
	"volca": [["pedres", Color(0.3, 0.28, 0.28), 4], ["sec", Color(0.55, 0.5, 0.4), 2]],
}

static var _materials := {}

var mon: Node3D
var gridmap: GridMap
var per_cella := {}   # Vector3i -> Sprite3D

static func crear(p_mon: Node3D, p_gridmap: GridMap) -> DecoracioMon:
	var d := DecoracioMon.new()
	d.name = "DecoracioMon"
	d.mon = p_mon
	d.gridmap = p_gridmap
	return d

## (diferit: cal que la física del terreny ja hi sigui per trobar l'alçada)
func generar(celles_principal: Array, illes: Array) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_omplir(celles_principal, DENSITAT_PRINCIPAL)
	for illa in illes:
		_omplir(illa.herba, -1.0)

func _omplir(celles: Array, densitat: float):
	var casa := mon.get_node_or_null("Casa") as Node3D
	var moll := mon.get_node_or_null("Moll") as Node3D
	var ocupants := get_tree().get_nodes_in_group("ocupa_terreny")
	var espai := get_world_3d().direct_space_state
	for cella in celles:
		if per_cella.has(cella) or mon.llaurades.has(cella):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(cella * 31 + Vector3i(7, 3, 11))
		var centre := gridmap.to_global(gridmap.map_to_local(cella))
		var bioma := Biomes.a(centre)
		if rng.randf() >= (densitat if densitat >= 0.0 else DENSITAT.get(bioma, 0.2)):
			continue
		if gridmap.get_cell_item(cella + Vector3i.UP) != GridMap.INVALID_CELL_ITEM:
			continue
		var p := centre + Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
		if casa and Vector2(p.x - casa.global_position.x, p.z - casa.global_position.z).length() < 5.5:
			continue
		if moll and Vector2(p.x - moll.global_position.x, p.z - moll.global_position.z).length() < 2.5:
			continue
		var ocupat := false
		for o in ocupants:
			if Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length() < float(o.get_meta("radi", 2.0)):
				ocupat = true
				break
		if ocupat:
			continue
		# L'alçada del terra (i que no hi hagi res a sobre: arbres, roques, cases...)
		var raig := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 3.0, 1)
		var cop := espai.intersect_ray(raig)
		if cop.is_empty() or not cop.collider is GridMap:
			continue
		var tria: Array = _triar(CONJUNTS.get(bioma, CONJUNTS.prat), rng)
		var s := Sprite3D.new()
		s.texture = _textura(tria[0], tria[1], rng.randi() % 3)
		s.pixel_size = MIDA_PIXEL
		s.offset = Vector2(0, 8)    # la base a terra
		s.material_override = _material(s.texture)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.flip_h = rng.randf() < 0.5
		add_child(s)
		s.global_position = cop.position + Vector3.UP * 0.01
		per_cella[cella] = s

static func _triar(conjunt: Array, rng: RandomNumberGenerator) -> Array:
	var total := 0
	for c in conjunt:
		total += int(c[2])
	var r := rng.randi() % total
	for c in conjunt:
		r -= int(c[2])
		if r < 0:
			return c
	return conjunt[0]

## En llaurar o construir-hi: fora
func treure_a(cella: Vector3i):
	if per_cella.has(cella):
		var s: Node = per_cella[cella]
		per_cella.erase(cella)
		if is_instance_valid(s):
			var t := s.create_tween()
			t.tween_property(s, "scale", Vector3(1.3, 0.0, 1.3), 0.2)
			t.tween_callback(s.queue_free)

func _material(textura: Texture2D) -> ShaderMaterial:
	var clau := textura.get_instance_id()
	if not _materials.has(clau):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("texture_albedo", textura)
		m.set_shader_parameter("mirar_camera", true)
		m.set_shader_parameter("texels_moviment", 1.0)
		_materials[clau] = m
	return _materials[clau]

# ─────────────── Dibuixos (16 × 16)

static var _textures := {}

static func _textura(tipus: String, color: Color, variant: int) -> ImageTexture:
	var clau := "%s_%s_%d" % [tipus, color.to_html(), variant]
	if _textures.has(clau):
		return _textures[clau]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var tija := Color(0.25, 0.55, 0.2)
	var fosc := color.darkened(0.3)
	match tipus:
		"flor":
			var h := 6 + variant      # alçada de la tija
			for y in range(16 - h, 16):
				img.set_pixel(8, y, tija)
			img.set_pixel(7, 13, tija)
			img.set_pixel(9, 12, tija)
			var cy := 16 - h - 2
			for d in [Vector2i(0, -2), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				img.set_pixel(8 + d.x, cy + d.y, color if absi(d.x) + absi(d.y) == 2 else color.lightened(0.15))
			img.set_pixel(8, cy, Color(1.0, 0.8, 0.2) if color.v > 0.8 and color.s < 0.3 else Color(0.95, 0.9, 0.6))
			if variant == 2:   # una segona flor més baixa
				for y in range(11, 16):
					img.set_pixel(5, y, tija)
				for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
					img.set_pixel(5 + d.x, 10 + d.y, color)
				img.set_pixel(5, 10, Color(0.95, 0.85, 0.4))
		"tulipa":
			for y in range(8, 16):
				img.set_pixel(8, y, tija)
			for y in range(11, 15):
				img.set_pixel(6 + (y - 11) / 2, y, tija.darkened(0.1))
			for y in range(4, 8):
				for x in range(6, 11):
					if (y == 4 and (x == 7 or x == 9)) or y > 4:
						img.set_pixel(x, y, color if x != 10 else fosc)
		"mata", "falguera":
			var fulles := 5 + variant
			for i in fulles:
				var x0 := 3 + i * 10 / fulles
				var h := 5 + ((i * 7 + variant * 3) % 6)
				var inc := -1 if i < fulles / 2 else 1
				for k in h:
					var x := x0 + (k * inc) / 3
					var c := color if (k + i) % 3 else color.lightened(0.2)
					img.set_pixel(clampi(x, 0, 15), 15 - k, c)
					if tipus == "falguera" and k > 1 and k % 2 == 0:
						img.set_pixel(clampi(x + inc, 0, 15), 15 - k, color.darkened(0.15))
		"sec":
			for i in 5 + variant:
				var x0 := 4 + i * 2
				var h := 4 + ((i * 5 + variant) % 5)
				for k in h:
					img.set_pixel(clampi(x0 + (k / 3) * (1 if i % 2 else -1), 0, 15), 15 - k, color if k % 2 else color.darkened(0.15))
		"bolet":
			for y in range(12, 16):
				img.set_pixel(7, y, Color(0.95, 0.92, 0.85))
				img.set_pixel(8, y, Color(0.9, 0.86, 0.78))
			for y in range(9, 12):
				for x in range(4 + (11 - y), 12 - (11 - y)):
					img.set_pixel(x, y, color if y > 9 or (x > 5 and x < 10) else fosc)
			if color.r > 0.8:   # els vermells, amb punts blancs
				img.set_pixel(6, 10, Color.WHITE)
				img.set_pixel(9, 11, Color.WHITE)
		"pedres":
			for p in [[5, 14, 3], [10, 14, 2], [8, 15, 2]]:
				for x in range(p[0] - p[2] / 2, p[0] + (p[2] + 1) / 2 + 1):
					img.set_pixel(clampi(x, 0, 15), p[1], color)
					img.set_pixel(clampi(x, 0, 15), mini(p[1] + 1, 15), fosc)
				img.set_pixel(p[0], p[1] - 1, color.lightened(0.15))
	_textures[clau] = ImageTexture.create_from_image(img)
	return _textures[clau]
