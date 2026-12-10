extends Node3D
class_name GemmaXP
## La gemma que deixa un enemic en morir: quan el jugador s'hi acosta (radi d'imant, que
## creix amb la millora "Mà d'imant") vola cap a ell i dona experiència d'incursió.

const RADI_IMANT := 2.2
var valor := 1
var volant := false
var temps := 0.0
var sprite: Sprite3D
static var _textures := {}

static func deixar(pare: Node, on: Vector3, p_valor: int) -> GemmaXP:
	var g := GemmaXP.new()
	g.valor = p_valor
	pare.add_child(g)
	g.global_position = on + Vector3(randf_range(-0.3, 0.3), 0.25, randf_range(-0.3, 0.3))
	return g

func _ready():
	sprite = Sprite3D.new()
	sprite.texture = _textura(valor)
	sprite.pixel_size = 0.05
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(sprite)
	temps = randf() * 3.0

func _process(delta):
	temps += delta
	var j := get_tree().get_first_node_in_group("player") as Node3D
	if j == null:
		return
	var cap := j.global_position + Vector3.UP * 0.5 - global_position
	if not volant and cap.length() < RADI_IMANT + Incursio.bonus("iman"):
		volant = true
	if volant:
		global_position += cap.normalized() * minf(cap.length(), (6.0 + temps * 2.0) * delta)
		if cap.length() < 0.35:
			Incursio.afegir_xp(valor)
			queue_free()
	else:
		sprite.position.y = 0.06 * sin(temps * 4.0)

## Un rombe de pixel art (blau, verd o morat segons el valor)
static func _textura(v: int) -> ImageTexture:
	var clau := mini(v, 3)
	if _textures.has(clau):
		return _textures[clau]
	var colors := {1: Color(0.4, 0.8, 1.0), 2: Color(0.45, 1.0, 0.5), 3: Color(0.85, 0.5, 1.0)}
	var c: Color = colors[clau]
	var img := Image.create(7, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		var ample := 3 - absi(y - 4) * 3 / 4
		for x in range(3 - ample, 4 + ample):
			var col := c.lightened(0.45) if x < 3 and y < 4 else (c.darkened(0.3) if x > 3 or y > 5 else c)
			img.set_pixel(x, y, col)
	_textures[clau] = ImageTexture.create_from_image(img)
	return _textures[clau]
