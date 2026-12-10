extends Node3D
class_name EinaALaMa
## L'eina (o l'objecte) que tens triat a la barra, a la mà del personatge: així es veu què
## portes sense haver-la de fer servir. Les eines són sprites de pixel art (les mateixes
## que surten en fer-les servir); la resta d'objectes, la seva icona petita.
## S'amaga mentre ataques o fas servir l'eina (llavors ja surt l'eina espectral), a dins
## de casa i a la barca.

const ALCADA_MA := 0.3         # respecte de l'origen del personatge (que és a 0,19 dels peus)
const COSTAT_MA := 0.27
const MIDA_PIXEL := 0.022       # 32 px → 0,7 m
const AMAGAR_EN_US := 0.5       # segons que s'amaga després de fer servir l'eina

static var darrer_us := -10.0   # (EinaMagica i els atacs l'actualitzen)

var jugador: CharacterBody3D
var sprite: Sprite3D
var icona: Label3D
var eina_actual := ""
var temps := 0.0

static var _textures := {}

static func crear(p_jugador: CharacterBody3D) -> EinaALaMa:
	var e := EinaALaMa.new()
	e.name = "EinaALaMa"
	e.jugador = p_jugador
	return e

## Per amagar-la una estona (quan surt l'eina espectral)
static func fent_servir():
	darrer_us = Time.get_ticks_msec() / 1000.0

func _ready():
	top_level = true
	sprite = Sprite3D.new()
	sprite.pixel_size = MIDA_PIXEL
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)
	icona = Label3D.new()
	icona.font_size = 40
	icona.pixel_size = 0.006
	icona.outline_size = 6
	icona.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(icona)

func _process(delta):
	temps += delta
	var eina := BarraRapida.eina_activa()
	var ara := Time.get_ticks_msec() / 1000.0
	var amagar: bool = eina.is_empty() or GameState.dins_casa or jugador.barca != null \
			or jugador.atacant or ara - darrer_us < AMAGAR_EN_US or not jugador.visible
	visible = not amagar
	if amagar:
		return
	if eina != eina_actual:
		eina_actual = eina
		var tex := textura(eina)
		sprite.texture = tex
		sprite.visible = tex != null
		icona.visible = tex == null
		icona.text = str(BarraRapida.info(eina).icona) if tex == null else ""
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# A quina mà: de cara (avall) la dreta del personatge és l'esquerra de la pantalla;
	# d'esquena (amunt), la dreta; de costat, la del davant
	var dir: String = jugador.ultima_direccio
	var costat := -1.0
	var davant := 1.0   # davant o darrere del cos (vist des de la càmera)
	match dir:
		"up":
			costat = 1.0
			davant = -1.0
		"right":
			costat = -1.0 if jugador.mirall_horitzontal else 1.0
	var base: Vector3 = jugador.posicio_visual if "posicio_visual" in jugador else jugador.global_position
	var cb := camera.global_basis
	var dreta := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
	var cap_camera := Vector3(cb.z.x, 0.0, cb.z.z).normalized()
	# Es gronxa una mica en caminar
	var caminant := Vector2(jugador.velocity.x, jugador.velocity.z).length() > 0.5
	var bot := sin(temps * 12.0) * 0.03 if caminant else sin(temps * 2.0) * 0.01
	global_position = base + dreta * costat * COSTAT_MA + Vector3.UP * (ALCADA_MA + bot) + cap_camera * davant * 0.12
	# De cara a la càmera i inclinada, com si l'aguantés pel mànec
	var angle := deg_to_rad(-28.0 if costat > 0 else 28.0)
	global_basis = cb * Basis(Vector3(0, 0, 1), angle)
	sprite.flip_h = costat < 0
	sprite.offset = Vector2(0, 10)   # s'agafa pel mànec: el cap queda amunt

## La textura de pixel art de l'eina, o null (llavors es fa servir la icona)
static func textura(eina: String) -> Texture2D:
	if _textures.has(eina):
		return _textures[eina]
	var t: Texture2D = null
	match eina:
		"eina_destral":
			t = EinaMagica.textura("destral")
		"eina_pic":
			t = EinaMagica.textura("pic")
		"eina_aixada":
			t = Llaurador.textura_aixada()
		"eina_espasa":
			t = load("res://Sprites/sword.png") if ResourceLoader.exists("res://Sprites/sword.png") else null
		"eina_regadora":
			t = _regadora()
		"eina_grimori_foc":
			t = _grimori()
	_textures[eina] = t
	return t

static func _regadora() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var cos := Color(0.45, 0.62, 0.78)
	var fosc := Color(0.3, 0.42, 0.58)
	for y in range(14, 27):
		for x in range(9, 22):
			img.set_pixel(x, y, fosc if x == 9 or y == 26 else cos)
	for x in range(11, 21):            # nansa
		img.set_pixel(x, 10, fosc)
	for y in range(10, 14):
		img.set_pixel(11, y, fosc)
		img.set_pixel(20, y, fosc)
	for i in 8:                         # broc
		img.set_pixel(22 + i, 20 - i, cos)
		img.set_pixel(22 + i, 21 - i, fosc)
	for y in range(9, 13):
		img.set_pixel(29, y, cos)
		img.set_pixel(30, y, cos)
	return ImageTexture.create_from_image(img)

static func _grimori() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var tapa := Color(0.62, 0.2, 0.12)
	var vora := Color(0.4, 0.12, 0.08)
	var pagines := Color(0.95, 0.9, 0.75)
	var or_ := Color(1.0, 0.75, 0.25)
	for y in range(8, 26):
		for x in range(9, 24):
			var c := tapa
			if x == 9 or x == 23 or y == 8 or y == 25:
				c = vora
			if x == 23 and y > 9 and y < 24:
				c = pagines
			img.set_pixel(x, y, c)
	# Una flama daurada a la tapa
	for p in [Vector2i(16, 12), Vector2i(15, 13), Vector2i(16, 13), Vector2i(17, 13), Vector2i(15, 14), Vector2i(16, 14), Vector2i(17, 14), Vector2i(14, 15), Vector2i(15, 15), Vector2i(16, 15), Vector2i(17, 15), Vector2i(18, 15), Vector2i(15, 16), Vector2i(16, 16), Vector2i(17, 16)]:
		img.set_pixelv(p, or_)
	return ImageTexture.create_from_image(img)
