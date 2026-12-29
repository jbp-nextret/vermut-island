extends CharacterBody3D
class_name EnemicDungeon
## Les criatures hostils de les dungeons. Totes et fan mal si et toquen, i cada tipus té
## el seu atac, sempre anunciat perquè el puguis esquivar:
##   ombra:      va a per tu en grup (el farciment de les onades)
##   ull:        es manté a distància i et dispara boles d'energia
##   bombarder:  t'apunta una zona vermella rodona a terra que esclata al cap d'un moment
##   envestidor: marca una franja vermella i s'hi llança de cop
##   guardia:    el cap final: anells de projectils, pluja de zones i envestides
## Són al grup "enemics" i tenen prendre_dany(dany, origen): els atacs del jugador (espasa,
## estocada, bola de foc) ja els toquen.

signal mort(enemic: EnemicDungeon)

const TIPUS := {
	#               vida, vel., contacte, xp, mida (px), color
	"ombra":      [26,   3.3,  8,  1, 16, Color(0.36, 0.22, 0.5)],
	"ull":        [22,   2.3,  6,  2, 16, Color(0.55, 0.18, 0.3)],
	"bombarder":  [44,   2.0,  8,  2, 18, Color(0.5, 0.32, 0.16)],
	"envestidor": [60,   2.5,  12, 3, 20, Color(0.3, 0.34, 0.42)],
	"guardia":    [650,  1.9,  15, 0, 40, Color(0.25, 0.2, 0.32)],
}
const GRAVETAT := 18.0
## Més suaus que al principi (era massa difícil): menys mal i atacs més espaiats
const MAL_CONTACTE := 0.6
const MAL_ATACS := 0.65
const RECARREGA_ATACS := 1.35
const AVIS := 1.3          # el parpelleig d'avís dura més: es veu venir abans
const RECARREGA_CONTACTE := 1.0   # cada enemic, com a molt un cop per contacte cada segon

var tipus := "ombra"
var profunditat := 0
var vida := 26
var vida_maxima := 26
var velocitat := 3.0
var dany_contacte := 8
var sprite: Sprite3D
var jugador: Node3D
var empenta := Vector3.ZERO
var temps_atac := 0.0
var envestint := 0.0
var dir_envestida := Vector3.ZERO
var preparant := false
var temps := 0.0
var cicle_boss := 0
var mirall := 1.0
## La duresa segons la sala (la posa la dungeon): 0,7 a la primera, 0,85 a la segona,
## 1 a la tercera i al guardià. Multiplica el mal i fa els atacs més o menys seguits.
var forca := 1.0
var contacte_fins := 0.0
static var _textures := {}

static func crear(p_tipus: String, p_profunditat: int) -> EnemicDungeon:
	var e := EnemicDungeon.new()
	e.tipus = p_tipus
	e.profunditat = p_profunditat
	return e

func _ready():
	var dades: Array = TIPUS[tipus]
	var escala_vida := (1.0 + 0.35 * profunditat) * lerpf(0.8, 1.0, clampf((forca - 0.7) / 0.3, 0.0, 1.0))
	vida_maxima = roundi(int(dades[0]) * escala_vida)
	vida = vida_maxima
	velocitat = float(dades[1]) * randf_range(0.9, 1.1)
	dany_contacte = maxi(1, roundi(int(dades[2]) * (1.0 + 0.25 * profunditat) * MAL_CONTACTE * forca))
	add_to_group("enemics")
	add_to_group("enemics_dungeon")
	collision_layer = 2
	collision_mask = 1
	var forma := CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	var mida_px: int = dades[4]
	capsula.radius = 0.28 * mida_px / 16.0
	capsula.height = maxf(capsula.radius * 2.0, 0.8 * mida_px / 16.0)
	forma.shape = capsula
	forma.position.y = capsula.height * 0.5
	add_child(forma)
	sprite = Sprite3D.new()
	sprite.texture = _textura(tipus, dades[5])
	sprite.pixel_size = 0.05
	sprite.offset = Vector2(0, mida_px * 0.5)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	add_child(sprite)
	# Ulls que brillen
	var llum := OmniLight3D.new()
	llum.light_color = Color(1, 0.3, 0.4)
	llum.omni_range = 1.2 * mida_px / 16.0
	llum.light_energy = 0.5
	llum.position.y = mida_px * 0.05 * 0.6
	add_child(llum)
	temps_atac = randf_range(0.5, 2.0)
	temps = randf() * 10.0
	# Apareix creixent
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _physics_process(delta):
	temps += delta
	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("player")
		if jugador == null:
			return
	var cap := jugador.global_position - global_position
	cap.y = 0
	var dist := cap.length()
	var dir := cap / maxf(dist, 0.01)
	var desitjada := Vector3.ZERO
	if envestint > 0.0:
		envestint -= delta
		desitjada = dir_envestida * 13.0
	elif not preparant:
		match tipus:
			"ull":
				# A distància: s'apropa o s'allunya per quedar entre 5 i 8
				if dist > 8.0:
					desitjada = dir * velocitat
				elif dist < 5.0:
					desitjada = -dir * velocitat
				else:
					desitjada = Vector3(-dir.z, 0, dir.x) * velocitat * 0.6 * signf(sin(temps * 0.7))
			"bombarder":
				desitjada = dir * velocitat if dist > 4.5 else Vector3.ZERO
			_:
				desitjada = dir * velocitat
		_atacar(delta, dist, dir)
	# Que no s'amunteguin
	for altre in get_tree().get_nodes_in_group("enemics_dungeon"):
		if altre == self:
			continue
		var lluny: Vector3 = global_position - altre.global_position
		lluny.y = 0
		var d := lluny.length()
		if d < 0.8 and d > 0.01:
			desitjada += lluny / d * (0.8 - d) * 6.0
	empenta = empenta.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	velocity.x = desitjada.x + empenta.x
	velocity.z = desitjada.z + empenta.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVETAT * delta
	move_and_slide()
	# Mal per contacte
	if dist < 0.75 + (0.6 if tipus == "guardia" else 0.0) and absf(jugador.global_position.y - global_position.y) < 1.5 and temps > contacte_fins:
		contacte_fins = temps + RECARREGA_CONTACTE
		SalutJugador.prendre_dany(dany_contacte if envestint <= 0.0 else roundi(dany_contacte * 1.5), global_position)
	# Mira cap al jugador; l'ull sura
	var camera := get_viewport().get_camera_3d()
	if camera and absf(cap.dot(camera.global_basis.x)) > 0.3:
		mirall = -1.0 if cap.dot(camera.global_basis.x) < 0.0 else 1.0
	sprite.flip_h = mirall < 0.0
	if tipus == "ull":
		sprite.position.y = 0.35 + 0.1 * sin(temps * 3.0)

func _atacar(delta: float, dist: float, dir: Vector3):
	temps_atac -= delta
	if temps_atac > 0.0:
		return
	var pare := get_parent()
	var dany_atac := (1.0 + 0.25 * profunditat) * MAL_ATACS * forca
	var lent := RECARREGA_ATACS / lerpf(0.8, 1.0, clampf((forca - 0.7) / 0.3, 0.0, 1.0))
	match tipus:
		"ull":
			if dist < 11.0:
				_avis_atac(0.35 * AVIS, func():
					if is_instance_valid(jugador):
						var d := (jugador.global_position - global_position)
						ProjectilEnemic.disparar(pare, global_position + Vector3.UP * 0.6, d, 5.5, roundi(10 * dany_atac)))
				temps_atac = randf_range(2.0, 2.8) * lent
		"bombarder":
			if dist < 9.0:
				_avis_atac(0.25 * AVIS, func():
					if is_instance_valid(jugador):
						ZonaPerill.cercle(pare, jugador.global_position, 1.7, 1.3, roundi(18 * dany_atac)))
				temps_atac = randf_range(3.0, 4.0) * lent
		"envestidor":
			if dist < 7.5:
				var d := dir
				preparant = true
				var zona := ZonaPerill.rectangle(pare, global_position, d, 8.5, 1.4, 1.1, 0)
				zona.caiguda.connect(func():
					if is_instance_valid(self):
						preparant = false
						dir_envestida = d
						envestint = 0.6)
				temps_atac = randf_range(3.2, 4.2) * lent
		"guardia":
			_atac_guardia(dir, dany_atac, lent)

## El cap: va canviant d'atac
func _atac_guardia(dir: Vector3, dany_atac: float, lent: float):
	var pare := get_parent()
	cicle_boss += 1
	match cicle_boss % 4:
		0, 2:
			# Anell de projectils (amb un forat cap on no hi ha el jugador... no: tot el cercle)
			var n := 14 + profunditat * 2
			var gir := randf() * TAU
			_avis_atac(0.5 * AVIS, func():
				for i in n:
					var a := gir + TAU * i / n
					ProjectilEnemic.disparar(pare, global_position + Vector3.UP * 0.8, Vector3(cos(a), 0, sin(a)), 5.0, roundi(12 * dany_atac), Color(0.9, 0.35, 1.0)))
			temps_atac = 2.6 * lent
		1:
			# Pluja de zones sobre el jugador, una darrere l'altra
			for k in 4:
				get_tree().create_timer(0.4 * k).timeout.connect(func():
					if is_instance_valid(jugador) and is_instance_valid(self):
						var on := jugador.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
						ZonaPerill.cercle(pare, on, 2.0, 1.0, roundi(20 * dany_atac)))
			temps_atac = 3.4 * lent
		3:
			# Envestida llarga
			preparant = true
			var d := dir
			var zona := ZonaPerill.rectangle(pare, global_position, d, 12.0, 2.4, 1.1, 0)
			zona.caiguda.connect(func():
				if is_instance_valid(self):
					preparant = false
					dir_envestida = d
					envestint = 0.8)
			temps_atac = 3.2 * lent

## Un parpelleig abans d'atacar (perquè es vegi venir)
func _avis_atac(espera: float, atac: Callable):
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color(1.8, 0.7, 0.7), espera * 0.5)
	t.tween_property(sprite, "modulate", Color.WHITE, espera * 0.5)
	t.tween_callback(func():
		if is_instance_valid(self) and vida > 0:
			atac.call())

func prendre_dany(dany: int, origen: Vector3 = Vector3.INF):
	if vida <= 0:
		return
	vida -= dany
	TextFlotant.mostrar(get_parent(), global_position + Vector3.UP * 1.2, str(dany), Color(1, 0.85, 0.5))
	if origen != Vector3.INF and tipus != "guardia":
		var fora := global_position - origen
		fora.y = 0
		empenta = fora.normalized() * (9.0 if dany < 30 else 12.0)
		# Mentre l'empenta dura, no ataca (no et torna el cop a l'instant)
		temps_atac = maxf(temps_atac, 0.25)
	sprite.modulate = Color(3, 3, 3)
	var t := create_tween()
	t.tween_property(sprite, "modulate", Color.WHITE, 0.12)
	FeedbackCop.aixafar(sprite, 0.6 if tipus == "guardia" else 1.0)
	FeedbackCop.espurnes(get_parent(), global_position + Vector3.UP * 0.5, Color(1.0, 0.92, 0.6), 9 if dany < 30 else 14)
	if vida <= 0:
		_morir()

func _morir():
	var dades: Array = TIPUS[tipus]
	var pare := get_parent()
	for i in maxi(1, int(dades[3])):
		GemmaXP.deixar(pare, global_position, 1 + (1 if profunditat >= 2 and randf() < 0.3 else 0))
	# De tant en tant, un cor (els grossos, més sovint)
	var prob_cor := 0.06 if tipus == "ombra" else 0.14
	if tipus != "guardia" and randf() < prob_cor:
		ObjecteDungeon.deixar(pare, global_position, "pocio" if randf() < 0.15 else "cor")
	# A vegades, unes monedes
	if randf() < 0.18 or tipus == "guardia":
		var monedes := randi_range(2, 6) * (1 + profunditat)
		Incursio.afegir_boti("diners", monedes)
		TextFlotant.mostrar(pare, global_position + Vector3.UP * 1.6, "+%d 🪙" % monedes, Color(1, 0.85, 0.3))
	mort.emit(self)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 16
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, 1, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = (dades[5] as Color).lightened(0.2)
	q.material = m
	p.mesh = q
	pare.add_child(p)
	p.global_position = global_position + Vector3.UP * 0.4
	p.emitting = true
	p.finished.connect(p.queue_free)
	queue_free()

# ─────────────── Dibuixos

static func _textura(t: String, color: Color) -> ImageTexture:
	if _textures.has(t):
		return _textures[t]
	var mida: int = TIPUS[t][4]
	var img := Image.create(mida, mida, false, Image.FORMAT_RGBA8)
	var fosc := color.darkened(0.45)
	var clar := color.lightened(0.25)
	var ull := Color(1.0, 0.35, 0.3)
	var c := Vector2(mida * 0.5, mida * 0.55)
	var rx := mida * 0.42
	var ry := mida * 0.38
	match t:
		"ull":
			ry = rx
			c.y = mida * 0.45
		"ombra":
			ry = mida * 0.3
			c.y = mida * 0.68
		"guardia":
			rx = mida * 0.4
			ry = mida * 0.45
			c.y = mida * 0.52
	for y in mida:
		for x in mida:
			var d := Vector2((x + 0.5 - c.x) / rx, (y + 0.5 - c.y) / ry)
			var r := d.length()
			if r <= 1.0:
				var col := color
				if r > 0.82:
					col = fosc
				elif d.x < -0.2 and d.y < -0.2:
					col = clar
				img.set_pixel(x, y, col)
	# Detalls
	match t:
		"ombra":
			for k in 2:   # orelles
				var ox := int(c.x - rx * 0.6) if k == 0 else int(c.x + rx * 0.45)
				for y in range(int(c.y - ry - 3), int(c.y - ry + 1)):
					img.set_pixel(clampi(ox, 0, mida - 1), clampi(y, 0, mida - 1), fosc)
					img.set_pixel(clampi(ox + 1, 0, mida - 1), clampi(y + 1, 0, mida - 1), color)
			_ulls(img, Vector2i(int(c.x) - 3, int(c.y) - 1), Vector2i(int(c.x) + 2, int(c.y) - 1), ull, 1)
		"ull":
			var cu := Vector2i(int(c.x), int(c.y))
			for y in range(-3, 4):
				for x in range(-4, 5):
					if Vector2(x / 4.0, y / 3.0).length() <= 1.0:
						img.set_pixelv(cu + Vector2i(x, y), Color(0.95, 0.9, 0.85))
			for y in range(-1, 2):
				for x in range(-1, 2):
					img.set_pixelv(cu + Vector2i(x, y), ull)
			img.set_pixelv(cu, Color(0.1, 0.0, 0.05))
		"bombarder":
			for k in 2:   # banyes
				var bx := int(c.x - rx * 0.55) if k == 0 else int(c.x + rx * 0.45)
				for i in 4:
					img.set_pixel(clampi(bx + (i / 2) * (1 if k else -1), 0, mida - 1), clampi(int(c.y - ry) - i, 0, mida - 1), Color(0.9, 0.85, 0.7))
			_ulls(img, Vector2i(int(c.x) - 3, int(c.y) - 1), Vector2i(int(c.x) + 2, int(c.y) - 1), Color(1, 0.75, 0.2), 1)
		"envestidor":
			for i in 5:   # banyes cap endavant
				img.set_pixel(clampi(int(c.x - rx) + i, 0, mida - 1), clampi(int(c.y) - 2 - i / 2, 0, mida - 1), Color(0.95, 0.9, 0.8))
				img.set_pixel(clampi(int(c.x + rx) - i, 0, mida - 1), clampi(int(c.y) - 2 - i / 2, 0, mida - 1), Color(0.95, 0.9, 0.8))
			_ulls(img, Vector2i(int(c.x) - 4, int(c.y)), Vector2i(int(c.x) + 3, int(c.y)), ull, 1)
		"guardia":
			# Corona de pedra i ulls grossos
			for x in range(int(c.x - rx * 0.6), int(c.x + rx * 0.6)):
				if x % 3 != 0:
					for y in range(int(c.y - ry) - 3, int(c.y - ry) + 1):
						img.set_pixel(x, y, Color(0.75, 0.65, 0.4))
			_ulls(img, Vector2i(int(c.x) - 7, int(c.y) - 4), Vector2i(int(c.x) + 5, int(c.y) - 4), Color(1, 0.3, 0.9), 2)
			for x in range(int(c.x) - 6, int(c.x) + 7):   # boca
				img.set_pixel(x, int(c.y) + 6, fosc.darkened(0.5))
	_textures[t] = ImageTexture.create_from_image(img)
	return _textures[t]

static func _ulls(img: Image, a: Vector2i, b: Vector2i, color: Color, mida: int):
	for p in [a, b]:
		for y in mida + 1:
			for x in mida + 1:
				img.set_pixelv(p + Vector2i(x, y), color if x < mida + 1 and y < mida else color.darkened(0.4))
