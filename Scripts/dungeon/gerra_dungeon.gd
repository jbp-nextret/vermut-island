extends StaticBody3D
class_name GerraDungeon
## Gerres i caixes que es trenquen amb l'espasa o la bola de foc (grup "destructibles") i
## deixen anar cors, pocions, algun escut o unes monedes. N'hi ha unes quantes a cada sala.

const BOTI := [["cor", 0.42], ["pocio", 0.14], ["escut", 0.08], ["monedes", 0.18]]

var vida := 1
var caixa := false
var sprite: Sprite3D
static var _textures := {}

static func crear(p_caixa: bool) -> GerraDungeon:
	var g := GerraDungeon.new()
	g.caixa = p_caixa
	g.vida = 2 if p_caixa else 1
	return g

func _ready():
	add_to_group("destructibles")
	collision_layer = 2
	collision_mask = 0
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.32
	cil.height = 0.8
	forma.shape = cil
	forma.position.y = 0.4
	add_child(forma)
	sprite = Sprite3D.new()
	sprite.texture = _textura(caixa)
	sprite.pixel_size = 0.05
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.offset.y = sprite.texture.get_height() * 0.5
	add_child(sprite)

func prendre_dany(_dany: int, _origen: Vector3 = Vector3.INF):
	if vida <= 0:
		return
	vida -= 1
	sprite.modulate = Color(2.5, 2.5, 2.5)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.1)
	if vida <= 0:
		_trencar()

func _trencar():
	var pare := get_parent()
	var r := randf()
	var acumulat := 0.0
	for b in BOTI:
		acumulat += float(b[1])
		if r < acumulat:
			if b[0] == "monedes":
				var m := randi_range(2, 5)
				Incursio.afegir_boti("diners", m)
				TextFlotant.mostrar(pare, global_position + Vector3.UP * 1.2, "+%d 🪙" % m, Color(1, 0.85, 0.3))
			else:
				ObjecteDungeon.deixar(pare, global_position, b[0])
			break
	# Trossos
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -14, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.55, 0.38, 0.22) if caixa else Color(0.72, 0.42, 0.28)
	q.material = mat
	p.mesh = q
	pare.add_child(p)
	p.global_position = global_position + Vector3.UP * 0.4
	p.emitting = true
	p.finished.connect(p.queue_free)
	queue_free()

## Una gerra de terrissa o una caixa de fusta, en pixel art
static func _textura(es_caixa: bool) -> ImageTexture:
	if _textures.has(es_caixa):
		return _textures[es_caixa]
	var files: Array
	var paleta: Dictionary
	if es_caixa:
		files = [
			"XXXXXXXXXXXX",
			"XLLLLLLLLLDX",
			"XLXDDDDDDXDX",
			"XLDXDDDDXDDX",
			"XLDDXDDXDDDX",
			"XLDDDXXDDDDX",
			"XLDDDXXDDDDX",
			"XLDDXDDXDDDX",
			"XLDXDDDDXDDX",
			"XLXDDDDDDXDX",
			"XDDDDDDDDDDX",
			"XXXXXXXXXXXX",
		]
		paleta = {"X": Color(0.25, 0.14, 0.08), "L": Color(0.78, 0.56, 0.32), "D": Color(0.58, 0.38, 0.2)}
	else:
		files = [
			"...XXXXX...",
			"...XLMMX...",
			"....XMX....",
			"..XXMMMXX..",
			".XLLMMMMMX.",
			"XLLMMMMMMDX",
			"XLMMBBBBMDX",
			"XLMMMMMMMDX",
			"XMMMMMMMDDX",
			".XMMMMMDDX.",
			"..XMMMDDX..",
			"...XXXXX...",
		]
		paleta = {"X": Color(0.3, 0.12, 0.08), "L": Color(0.95, 0.65, 0.45), "M": Color(0.78, 0.42, 0.26),
			"D": Color(0.55, 0.26, 0.16), "B": Color(0.95, 0.85, 0.6)}
	var img := Image.create(files[0].length(), files.size(), false, Image.FORMAT_RGBA8)
	for y in files.size():
		for x in (files[y] as String).length():
			var ch: String = files[y][x]
			if paleta.has(ch):
				img.set_pixel(x, y, paleta[ch])
	_textures[es_caixa] = ImageTexture.create_from_image(img)
	return _textures[es_caixa]
