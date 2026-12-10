extends Node3D
class_name EinaALaMa
## L'eina (o l'objecte) que tens triat a la barra, surant al costat del personatge: com
## que són màgiques, floten a l'alçada de l'espatlla, darrere seu, amb una aura del color
## de l'eina i alguna espurna. Les eines són sprites de pixel art (les mateixes que surten
## en fer-les servir), a la mateixa escala de píxels que el personatge; la resta
## d'objectes, la seva icona.
## S'amaga mentre ataques o fas servir l'eina (llavors ja surt l'eina espectral), a dins
## de casa i a la barca.

const ALCADA := 1.05            # respecte de l'origen del personatge
const COSTAT := 0.7
const DARRERE := 0.25           # una mica per darrere del cos (vist des de la càmera)
const MIDA_PIXEL := 0.05        # la mateixa que el personatge
const SEGUIMENT := 9.0          # com de ràpid el segueix (va una mica endarrerida)
const AMAGAR_EN_US := 0.5       # segons que s'amaga després de fer servir l'eina

static var darrer_us := -10.0   # (EinaMagica i l'aixada l'actualitzen)

var jugador: CharacterBody3D
var sprite: Sprite3D
var aura: Sprite3D
var icona: Label3D
var espurnes: CPUParticles3D
var eina_actual := ""
var temps := 0.0
var posicio := Vector3.ZERO
var costat_actual := 1.0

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
	aura = _sprite()
	aura.modulate = Color(1, 1, 1, 0.45)
	aura.shaded = false
	aura.scale = Vector3.ONE * 1.18
	aura.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # transparent: una aura suau
	aura.position = Vector3(0, 0, -0.03)                 # una mica per darrere
	add_child(aura)
	sprite = _sprite()
	add_child(sprite)
	icona = Label3D.new()
	icona.font_size = 64
	icona.pixel_size = 0.01
	icona.outline_size = 10
	icona.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(icona)
	espurnes = CPUParticles3D.new()
	espurnes.amount = 6
	espurnes.lifetime = 0.9
	espurnes.local_coords = false
	espurnes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	espurnes.emission_sphere_radius = 0.35
	espurnes.direction = Vector3.UP
	espurnes.spread = 30.0
	espurnes.gravity = Vector3(0, 0.4, 0)
	espurnes.initial_velocity_min = 0.1
	espurnes.initial_velocity_max = 0.3
	var malla := QuadMesh.new()
	malla.size = Vector2.ONE * MIDA_PIXEL
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	malla.material = m
	espurnes.mesh = malla
	add_child(espurnes)

func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = MIDA_PIXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s

func _process(delta):
	temps += delta
	var eina := BarraRapida.eina_activa()
	var ara := Time.get_ticks_msec() / 1000.0
	var amagar: bool = eina.is_empty() or GameState.dins_casa or jugador.barca != null \
			or jugador.atacant or ara - darrer_us < AMAGAR_EN_US or not jugador.visible
	if amagar:
		visible = false
		espurnes.emitting = false
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if eina != eina_actual:
		eina_actual = eina
		var tex := textura(eina)
		sprite.texture = tex
		aura.texture = tex
		sprite.visible = tex != null
		aura.visible = tex != null
		icona.visible = tex == null
		icona.text = str(BarraRapida.info(eina).icona) if tex == null else ""
		var color: Color = BarraRapida.EINES.get(eina, {}).get("color", Color(1, 0.9, 0.6))
		aura.modulate = Color(color.lightened(0.3), 0.5)
		espurnes.color = color.lightened(0.4)
	# Darrere de l'espatlla: si mira a la dreta, a l'esquerra (i al revés); de cara o
	# d'esquena, a la dreta de la pantalla
	var dir: String = jugador.ultima_direccio
	var costat := 1.0
	if dir == "right":
		costat = 1.0 if jugador.mirall_horitzontal else -1.0
	costat_actual = lerpf(costat_actual, costat, 1.0 - exp(-6.0 * delta))
	var base: Vector3 = jugador.posicio_visual if "posicio_visual" in jugador else jugador.global_position
	var cb := camera.global_basis
	var dreta := Vector3(cb.x.x, 0.0, cb.x.z).normalized()
	var cap_camera := Vector3(cb.z.x, 0.0, cb.z.z).normalized()
	# Sura: puja i baixa i es gronxa a poc a poc
	var sura := sin(temps * 2.2) * 0.08
	var desti := base + dreta * costat_actual * COSTAT + Vector3.UP * (ALCADA + sura) - cap_camera * DARRERE
	if not visible:
		posicio = desti   # en tornar a aparèixer, ja hi és
	posicio = posicio.lerp(desti, 1.0 - exp(-SEGUIMENT * delta))
	global_position = posicio
	var angle := deg_to_rad(20.0 * costat_actual + sin(temps * 1.6) * 7.0)
	global_basis = cb * Basis(Vector3(0, 0, 1), -angle)
	sprite.flip_h = costat_actual < 0.0
	aura.flip_h = sprite.flip_h
	visible = true
	espurnes.emitting = true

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
