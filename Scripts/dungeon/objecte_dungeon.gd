extends Node3D
class_name ObjecteDungeon
## Els objectes que es recullen a les dungeons (els deixen les gerres i, de tant en tant,
## els enemics). Suren una mica i, quan t'hi acostes, volen cap a tu com les gemmes:
##   cor:    cura una mica (15)
##   pocio:  cura molt (40)
##   escut:  uns segons d'immunitat (ESCUT_SEGONS)

const RADI := 1.4
const CURA := {"cor": 15, "pocio": 40}
const ESCUT_SEGONS := 5.0
const IMMUNITAT_NIVELL := 2.5   # en pujar de nivell (vegeu protegir)

var tipus := "cor"
var volant := false
var temps := 0.0
var vida := 25.0   # segons abans d'esvair-se (per no omplir la sala)
var sprite: Sprite3D
static var _textures := {}

static func deixar(pare: Node, on: Vector3, p_tipus: String) -> ObjecteDungeon:
	var o := ObjecteDungeon.new()
	o.tipus = p_tipus
	pare.add_child(o)
	o.global_position = on + Vector3(randf_range(-0.35, 0.35), 0.35, randf_range(-0.35, 0.35))
	return o

func _ready():
	sprite = Sprite3D.new()
	sprite.texture = _textura(tipus)
	sprite.pixel_size = 0.05
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(sprite)
	temps = randf() * 3.0

func _process(delta):
	temps += delta
	vida -= delta
	if vida < 4.0:
		sprite.visible = fmod(vida, 0.3) > 0.12   # parpelleja abans d'anar-se'n
	if vida <= 0.0:
		queue_free()
		return
	var j := get_tree().get_first_node_in_group("player") as Node3D
	if j == null:
		return
	var cap := j.global_position + Vector3.UP * 0.5 - global_position
	# La vida només se t'emporta si en necessites (si no, es queda per més tard)
	var serveix := tipus == "escut" or SalutJugador.vida_actual < SalutJugador.vida_maxima
	if not volant and serveix and cap.length() < RADI + Incursio.bonus("iman") * 0.5:
		volant = true
	if volant:
		global_position += cap.normalized() * minf(cap.length(), (7.0 + temps) * delta)
		if cap.length() < 0.4:
			_recollir(j)
	else:
		sprite.position.y = 0.08 * sin(temps * 3.5)

func _recollir(j: Node3D):
	if tipus == "escut":
		protegir(j, ESCUT_SEGONS)
		TextFlotant.mostrar(get_parent(), j.global_position + Vector3.UP * 1.8, "🛡 Immune!", Color(0.6, 0.85, 1.0))
	else:
		SalutJugador.curar(CURA[tipus])
		TextFlotant.mostrar(get_parent(), j.global_position + Vector3.UP * 1.8, "+%d ❤" % CURA[tipus], Color(1.0, 0.45, 0.5))
	queue_free()

## Uns segons sense rebre mal, amb una bombolla al voltant del personatge
static func protegir(j: Node3D, segons: float) -> void:
	var ara := Time.get_ticks_msec() / 1000.0
	SalutJugador.invulnerable_fins = maxf(SalutJugador.invulnerable_fins, ara + segons)
	var bombolla := j.get_node_or_null("BombollaEscut") as MeshInstance3D
	if bombolla == null:
		bombolla = MeshInstance3D.new()
		bombolla.name = "BombollaEscut"
		var esfera := SphereMesh.new()
		esfera.radius = 0.75
		esfera.height = 1.5
		esfera.radial_segments = 16
		esfera.rings = 8
		bombolla.mesh = esfera
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.45, 0.75, 1.0, 0.28)
		bombolla.material_override = m
		bombolla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bombolla.position = Vector3.UP * 0.75
		j.add_child(bombolla)
	bombolla.visible = true
	bombolla.set_meta("fins", ara + segons)
	var t := bombolla.create_tween().set_loops(int(segons / 0.5))
	t.tween_property(bombolla, "scale", Vector3.ONE * 1.08, 0.25)
	t.tween_property(bombolla, "scale", Vector3.ONE, 0.25)
	j.get_tree().create_timer(segons).timeout.connect(func():
		if is_instance_valid(bombolla) and Time.get_ticks_msec() / 1000.0 >= float(bombolla.get_meta("fins", 0.0)) - 0.05:
			bombolla.visible = false)

## Dibuixos de pixel art: un cor, una ampolla vermella i un escut blau
static func _textura(t: String) -> ImageTexture:
	if _textures.has(t):
		return _textures[t]
	var files: Array
	var paleta: Dictionary
	match t:
		"cor":
			files = [
				".XX.XX.",
				"XLLXRRX",
				"XLRRRRX",
				"XRRRRRX",
				".XRRRX.",
				"..XRX..",
				"...X...",
			]
			paleta = {"X": Color(0.35, 0.05, 0.1), "R": Color(0.9, 0.2, 0.3), "L": Color(1.0, 0.65, 0.7)}
		"pocio":
			files = [
				"..XXX..",
				"..XCX..",
				"..XGX..",
				".XGGGX.",
				"XGLRRRX",
				"XLRRRRX",
				"XRRRRDX",
				".XDDDX.",
				"..XXX..",
			]
			paleta = {"X": Color(0.2, 0.1, 0.15), "C": Color(0.7, 0.5, 0.3), "G": Color(0.75, 0.85, 0.9),
				"R": Color(0.9, 0.15, 0.3), "L": Color(1.0, 0.6, 0.65), "D": Color(0.55, 0.05, 0.2)}
		_:
			files = [
				"XXXXXXX",
				"XLLBBBX",
				"XLBBBBX",
				"XBBWBBX",
				"XBBBBDX",
				".XBBDX.",
				"..XDX..",
				"...X...",
			]
			paleta = {"X": Color(0.08, 0.12, 0.3), "B": Color(0.3, 0.55, 1.0), "L": Color(0.7, 0.85, 1.0),
				"D": Color(0.15, 0.3, 0.7), "W": Color(1.0, 1.0, 1.0)}
	var img := Image.create(files[0].length(), files.size(), false, Image.FORMAT_RGBA8)
	for y in files.size():
		for x in (files[y] as String).length():
			var ch: String = files[y][x]
			if paleta.has(ch):
				img.set_pixel(x, y, paleta[ch])
	_textures[t] = ImageTexture.create_from_image(img)
	return _textures[t]
