extends Node3D
## Una dungeon de sota les ruïnes (escena Scenes/Dungeon.tscn). Es genera a partir de
## la incursió (Incursio: profunditat i bioma):
##   entrada (amb l'escala per tornar a dalt) → 3 sales de combat → sala del guardià
## A cada sala de combat, en entrar-hi es tanquen les portes (barreres vermelles) i
## arriben onades durant una estona; quan s'acaba el temps, cal acabar amb els que queden
## i les portes s'obren (i hi ha una mica de botí). Al final, el guardià; si el
## derrotes, s'obre el portal per sortir amb tot el botí.

const ESCENA_JUGADOR := preload("res://Scenes/Personatge.tscn")
const MODEL_COLUMNA := "res://Models/Dungeons/Columna.glb"
const PX_PER_METRE := 20
const ALCADA_PARET := 1.3          # les del davant (cap a la càmera), baixes
const ALCADA_PARET_FONS := 2.8     # les del fons
const AMPLE_PORTA := 3.0
const LLARG_PASSADIS := 6.0

## Les sales: [tipus, ample (X), fons (Z)]
const SALES := [["entrada", 10.0, 10.0], ["combat", 15.0, 13.0], ["combat", 16.0, 14.0], ["combat", 17.0, 15.0], ["boss", 21.0, 18.0]]

var sales := []            # {tipus, centre, mida, estat, barreres, temps, ...}
var jugador: CharacterBody3D
var hud: HudIncursio
var mat_terra: StandardMaterial3D
var mat_paret: StandardMaterial3D
var mat_barrera: StandardMaterial3D
var profunditat := 0
var bioma := "prat"
var sala_actual := -1

func _ready():
	profunditat = Incursio.profunditat
	bioma = Incursio.bioma
	GameState.dins_casa = false
	_entorn()
	_materials()
	_construir()
	jugador = ESCENA_JUGADOR.instantiate()
	jugador.bola_foc_scene = load("res://Scenes/BolaFoc.tscn")   # (al món la posa l'escena)
	add_child(jugador)
	jugador.global_position = sales[0].centre + Vector3(0, 0.6, 1.5)
	hud = HudIncursio.new()
	add_child(hud)
	add_child(HudJoc.new())
	hud.posar_objectiu("🕯 Avança cap a l'est. L'escala de darrere et torna a la superfície.")
	await get_tree().process_frame
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("centrar_de_cop"):
		camera.centrar_de_cop()
	# A punt per lluitar
	if jugador.estat != 1 and jugador.te_espasa:
		jugador.toggle_mode_combat()

func _exit_tree():
	# Si se'n surt d'una altra manera (el menú de pausa), que no quedi el temps aturat
	if Incursio.activa:
		Incursio.abandonar()

# ─────────────── Construcció

func _entorn():
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.55)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.1
	we.environment = env
	add_child(we)
	var llum := DirectionalLight3D.new()
	llum.light_color = Color(0.6, 0.55, 0.8)
	llum.light_energy = 0.35
	llum.shadow_enabled = true
	llum.rotation_degrees = Vector3(-60, 30, 0)
	add_child(llum)

func _materials():
	var pedra: Array = Roca3D.PEDRES[int(Biomes.BIOMES.get(bioma, Biomes.BIOMES.prat).pedra) % Roca3D.PEDRES.size()]
	mat_terra = _material_triplanar(_textura_lloses(pedra[0], pedra[1]))
	mat_paret = _material_triplanar(_textura_maons(pedra[0].darkened(0.15), pedra[1].darkened(0.1)))
	mat_barrera = StandardMaterial3D.new()
	mat_barrera.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_barrera.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_barrera.albedo_color = Color(1.0, 0.2, 0.25, 0.45)
	mat_barrera.emission_enabled = true

func _material_triplanar(textura: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = textura
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.5   # una tessel·la (2 m) cada 2 unitats
	m.roughness = 1.0
	return m

func _construir():
	var x := 0.0
	for i in SALES.size():
		var d: Array = SALES[i]
		var mida := Vector2(d[1], d[2])
		if i > 0:
			x += mida.x * 0.5
		var centre := Vector3(x, 0, 0)
		var sala := {"tipus": d[0], "centre": centre, "mida": mida, "estat": "espera", "barreres": [], "temps": 0.0, "index": i}
		sales.append(sala)
		_terra(centre, mida)
		_parets_sala(sala, i > 0, i < SALES.size() - 1)
		_decorar(sala)
		x += mida.x * 0.5
		if i < SALES.size() - 1:
			# El passadís cap a la següent
			var p := Vector3(x + LLARG_PASSADIS * 0.5, 0, 0)
			_terra(p, Vector2(LLARG_PASSADIS, AMPLE_PORTA))
			_caixa(p + Vector3(0, ALCADA_PARET_FONS * 0.5, -AMPLE_PORTA * 0.5 - 0.25), Vector3(LLARG_PASSADIS, ALCADA_PARET_FONS, 0.5), mat_paret)
			_caixa(p + Vector3(0, ALCADA_PARET * 0.5, AMPLE_PORTA * 0.5 + 0.25), Vector3(LLARG_PASSADIS, ALCADA_PARET, 0.5), mat_paret)
			_torxa(p + Vector3(0, 1.8, -AMPLE_PORTA * 0.5))
			x += LLARG_PASSADIS
	# L'escala de tornada, a l'entrada
	var escala := SortidaDungeon.crear(SortidaDungeon.Tipus.ESCALA)
	add_child(escala)
	escala.global_position = sales[0].centre + Vector3(-sales[0].mida.x * 0.5 + 1.6, 0, 0)

func _terra(centre: Vector3, mida: Vector2):
	_caixa(centre + Vector3(0, -0.5, 0), Vector3(mida.x, 1.0, mida.y), mat_terra)

## Les parets d'una sala, amb forat per a les portes (oest i est)
func _parets_sala(sala: Dictionary, porta_oest: bool, porta_est: bool):
	var c: Vector3 = sala.centre
	var m: Vector2 = sala.mida
	var g := 0.5
	# Fons (nord, -Z) alt; davant (sud, +Z) baix
	_caixa(c + Vector3(0, ALCADA_PARET_FONS * 0.5, -m.y * 0.5 - g * 0.5), Vector3(m.x + g * 2, ALCADA_PARET_FONS, g), mat_paret)
	_caixa(c + Vector3(0, ALCADA_PARET * 0.5, m.y * 0.5 + g * 0.5), Vector3(m.x + g * 2, ALCADA_PARET, g), mat_paret)
	for costat in [-1.0, 1.0]:
		var amb_porta: bool = porta_oest if costat < 0.0 else porta_est
		var xp: float = c.x + costat * (m.x * 0.5 + g * 0.5)
		if not amb_porta:
			_paret_lateral(Vector3(xp, 0, c.z), m.y, g)
		else:
			var tros := (m.y - AMPLE_PORTA) * 0.5
			_paret_lateral(Vector3(xp, 0, c.z - AMPLE_PORTA * 0.5 - tros * 0.5), tros, g)
			_paret_lateral(Vector3(xp, 0, c.z + AMPLE_PORTA * 0.5 + tros * 0.5), tros, g)
			# La barrera (oberta fins que comença el combat)
			if sala.tipus in ["combat", "boss"]:
				sala.barreres.append(_barrera(Vector3(xp, 0, c.z)))

## Les laterals fan de rampa d'alçada: altes al fons i baixes al davant (es veu dins)
func _paret_lateral(centre: Vector3, llarg: float, gruix: float):
	_caixa(centre + Vector3(0, ALCADA_PARET * 0.5, 0), Vector3(gruix, ALCADA_PARET, llarg), mat_paret)

func _caixa(centre: Vector3, mida: Vector3, mat: Material, amb_col := true) -> Node3D:
	var malla := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = mida
	malla.mesh = b
	malla.material_override = mat
	if not amb_col:
		add_child(malla)
		malla.global_position = centre
		return malla
	var cos := StaticBody3D.new()
	cos.collision_layer = 1
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = mida
	forma.shape = caixa
	cos.add_child(forma)
	cos.add_child(malla)
	add_child(cos)
	cos.global_position = centre
	return cos

func _barrera(centre: Vector3) -> StaticBody3D:
	var cos := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(0.4, 3.0, AMPLE_PORTA)
	forma.shape = caixa
	forma.position.y = 1.5
	forma.disabled = true
	cos.add_child(forma)
	var malla := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.2, 2.2, AMPLE_PORTA)
	malla.mesh = b
	malla.position.y = 1.1
	malla.material_override = mat_barrera
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cos.add_child(malla)
	var llum := OmniLight3D.new()
	llum.light_color = Color(1, 0.25, 0.3)
	llum.omni_range = 3.0
	llum.position.y = 1.2
	cos.add_child(llum)
	add_child(cos)
	cos.global_position = centre
	cos.visible = false
	return cos

func _tancar(sala: Dictionary, tancar: bool):
	for b in sala.barreres:
		b.visible = tancar
		(b.get_child(0) as CollisionShape3D).set_deferred("disabled", not tancar)

## Columnes, torxes i alguna runa
func _decorar(sala: Dictionary):
	var c: Vector3 = sala.centre
	var m: Vector2 = sala.mida
	# Torxes al fons
	var n := int(m.x / 4.5)
	for i in n:
		var tx := c.x - m.x * 0.5 + (i + 0.5) * m.x / n
		_torxa(Vector3(tx, 1.9, c.z - m.y * 0.5))
	_gerres(sala)
	if sala.tipus == "entrada":
		return
	# Columnes a les cantonades (amb col·lisió), algunes trencades
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(c.x), sala.index))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := c + Vector3(sx * (m.x * 0.5 - 2.6), 0, sz * (m.y * 0.5 - 2.4))
			_columna(p, rng.randf() < 0.35, rng)

## Gerres i caixes arrambades a les parets (amb cors, pocions i escuts a dins)
func _gerres(sala: Dictionary):
	var c: Vector3 = sala.centre
	var m: Vector2 = sala.mida
	var n := 2 if sala.tipus == "entrada" else (5 + int(sala.index) if sala.tipus == "combat" else 6)
	for i in n:
		var g := GerraDungeon.crear(randf() < 0.35)
		add_child(g)
		var costat := randi() % 3   # nord, oest o est (al sud hi ha la paret baixa)
		var p := c
		if costat == 0:
			p += Vector3(randf_range(-m.x * 0.5 + 1.0, m.x * 0.5 - 1.0), 0, -m.y * 0.5 + 0.7)
		else:
			p += Vector3((m.x * 0.5 - 0.7) * (1.0 if costat == 2 else -1.0), 0, randf_range(-m.y * 0.5 + 1.0, m.y * 0.5 - 1.0))
			# (sense tapar les portes, al mig de les parets laterals)
			if absf(p.z - c.z) < AMPLE_PORTA * 0.5 + 0.6:
				p.z = c.z + (AMPLE_PORTA * 0.5 + 0.9) * (1.0 if randf() < 0.5 else -1.0)
		g.global_position = p

func _columna(on: Vector3, trencada: bool, rng: RandomNumberGenerator):
	if not ResourceLoader.exists(MODEL_COLUMNA):
		return
	var cos := StaticBody3D.new()
	var model: Node3D = (load(MODEL_COLUMNA) as PackedScene).instantiate()
	var alcada := rng.randf_range(0.4, 0.7) if trencada else 1.0
	model.scale = Vector3(0.28, 0.28 * alcada, 0.28)
	model.rotation.y = rng.randf() * TAU
	cos.add_child(model)
	var forma := CollisionShape3D.new()
	var cil := CylinderShape3D.new()
	cil.radius = 0.36
	cil.height = 2.8 * alcada
	forma.shape = cil
	forma.position.y = cil.height * 0.5
	cos.add_child(forma)
	add_child(cos)
	cos.global_position = on
	# La pedra i les plantes del bioma (com a les ruïnes de dalt)
	var r := Ruines.new()
	r.bioma = bioma
	r.rng.seed = rng.randi()
	r._pintar(model)
	r.free()

func _torxa(on: Vector3):
	var llum := OmniLight3D.new()
	llum.light_color = Color(1.0, 0.62, 0.3)
	llum.light_energy = 1.4
	llum.omni_range = 5.5
	llum.shadow_enabled = false
	add_child(llum)
	llum.global_position = on + Vector3(0, 0, 0.5)
	var flama := CPUParticles3D.new()
	flama.amount = 10
	flama.lifetime = 0.5
	flama.local_coords = false
	flama.direction = Vector3.UP
	flama.spread = 15.0
	flama.initial_velocity_min = 0.4
	flama.initial_velocity_max = 0.9
	flama.gravity = Vector3(0, 0.6, 0)
	flama.scale_amount_min = 0.6
	flama.scale_amount_max = 1.0
	var corba := Curve.new()
	corba.add_point(Vector2(0, 1))
	corba.add_point(Vector2(1, 0))
	flama.scale_amount_curve = corba
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var mq := StandardMaterial3D.new()
	mq.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mq.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mq.vertex_color_use_as_albedo = true
	q.material = mq
	flama.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.9, 0.4))
	grad.set_color(1, Color(1, 0.3, 0.1, 0.0))
	flama.color_ramp = grad
	add_child(flama)
	flama.global_position = on + Vector3(0, 0, 0.35)
	flama.emitting = true
	# El suport
	_caixa(on + Vector3(0, -0.25, 0.3), Vector3(0.12, 0.35, 0.12), mat_paret, false)

# ─────────────── Textures de pixel art (es repeteixen cada 2 m)

func _textura_lloses(fosc: Color, clar: Color) -> ImageTexture:
	var n := PX_PER_METRE * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var base := fosc.lerp(clar, 0.45)
	for y in n:
		for x in n:
			var c := base.lerp(clar if rng.randf() < 0.5 else fosc, rng.randf() * 0.12)
			# Junts de les lloses (4 per tessel·la, desplaçades)
			var mx := (x + (10 if y >= n / 2 else 0)) % (n / 2)
			if y % (n / 2) == 0 or mx == 0:
				c = fosc.darkened(0.35)
			elif y % (n / 2) == 1 or mx == 1:
				c = c.lightened(0.08)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _textura_maons(fosc: Color, clar: Color) -> ImageTexture:
	var n := PX_PER_METRE * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base := fosc.lerp(clar, 0.3)
	var alt := 5
	var llarg := 10
	for y in n:
		var fila := y / alt
		for x in n:
			var c := base.lerp(clar, rng.randf() * 0.15)
			var mx := (x + (llarg / 2 if fila % 2 else 0)) % llarg
			if y % alt == 0 or mx == 0:
				c = fosc.darkened(0.45)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

# ─────────────── Combat

func _physics_process(delta):
	if jugador == null or not is_instance_valid(jugador):
		return
	for sala in sales:
		match sala.estat:
			"espera":
				if sala.tipus in ["combat", "boss"] and _dins(sala, jugador.global_position, 1.5):
					_comencar(sala)
			"combat":
				_combat(sala, delta)
			"netejar":
				if _vius(sala) == 0:
					_acabar(sala)

func _dins(sala: Dictionary, p: Vector3, marge: float) -> bool:
	var c: Vector3 = sala.centre
	var m: Vector2 = sala.mida
	return absf(p.x - c.x) < m.x * 0.5 - marge and absf(p.z - c.z) < m.y * 0.5 - marge

func _comencar(sala: Dictionary):
	_tancar(sala, true)
	if sala.tipus == "boss":
		sala.estat = "netejar"
		var boss := EnemicDungeon.crear("guardia", profunditat)
		sala.enemics = [boss]
		add_child(boss)
		boss.global_position = sala.centre + Vector3(0, 0.3, -sala.mida.y * 0.25)
		hud.boss = boss
		hud.posar_objectiu("👑 Derrota el guardià de les ruïnes!")
		# Alguna ombra de tant en tant mentre dura
		sala.temps = 0.0
		sala.boss = boss
		return
	sala.estat = "combat"
	# La dificultat creix sala a sala: la primera és curta i amb pocs enemics
	sala.temps = 20.0 + 5.0 * (sala.index - 1) + 3.0 * profunditat
	sala.seguent = 0.5
	sala.enemics = []

func _combat(sala: Dictionary, delta: float):
	sala.temps -= delta
	sala.seguent -= delta
	hud.posar_objectiu("⚔ Aguanta: %d s  ·  sala %d/3" % [ceili(sala.temps), sala.index])
	var maxim: int = 3 + 2 * int(sala.index) + profunditat   # 5, 7, 9 (+ la profunditat)
	if sala.seguent <= 0.0 and _vius(sala) < maxim:
		sala.seguent = maxf(1.2, 2.6 - 0.4 * sala.index)      # 2,2 s, 1,8 s, 1,4 s
		var quants := 1 + (1 if sala.index >= 3 else 0) + (1 if sala.index >= 2 and randf() < 0.3 else 0)
		for k in quants:
			_apareixer(sala, _triar_tipus(sala.index))
	if sala.temps <= 0.0:
		sala.estat = "netejar"
		hud.posar_objectiu("🗡 Acaba amb els que queden!")

func _triar_tipus(index: int) -> String:
	# Sala 1: ombres i algun ull; els bombarders a partir de la 2 i els envestidors a la 3
	var r := randf()
	var pes_ull := 0.1 + 0.06 * index
	var pes_bomba := 0.0 if index < 2 else 0.06 * index
	var pes_envestida := 0.0 if index < 3 else 0.12
	if r < pes_ull:
		return "ull"
	if r < pes_ull + pes_bomba:
		return "bombarder"
	if r < pes_ull + pes_bomba + pes_envestida:
		return "envestidor"
	return "ombra"

func _apareixer(sala: Dictionary, tipus: String):
	var c: Vector3 = sala.centre
	var m: Vector2 = sala.mida
	var p := c
	for intent in 12:
		p = c + Vector3(randf_range(-m.x * 0.5 + 1.2, m.x * 0.5 - 1.2), 0.4, randf_range(-m.y * 0.5 + 1.2, m.y * 0.5 - 1.2))
		if p.distance_to(jugador.global_position) > 5.0:
			break
	var e := EnemicDungeon.crear(tipus, profunditat)
	e.forca = clampf(0.55 + 0.15 * int(sala.index), 0.7, 1.0) if sala.tipus == "combat" else 0.85
	add_child(e)
	e.global_position = p
	sala.enemics.append(e)

func _vius(sala: Dictionary) -> int:
	var n := 0
	for e in sala.get("enemics", []):
		if is_instance_valid(e) and e.vida > 0:
			n += 1
	return n

func _acabar(sala: Dictionary):
	sala.estat = "fet"
	_tancar(sala, false)
	if sala.tipus == "boss":
		# El tresor del guardià i el portal de sortida
		Incursio.afegir_boti("moneda_or", 1 + profunditat)
		Incursio.afegir_boti("diners", 40 + 25 * profunditat)
		if randf() < 0.5 + 0.15 * profunditat:
			Incursio.afegir_boti("ampolla_antiga", 1)
		var portal := SortidaDungeon.crear(SortidaDungeon.Tipus.PORTAL)
		add_child(portal)
		portal.global_position = sala.centre
		hud.posar_objectiu("🌀 Has guanyat! Entra al portal per sortir amb el botí")
		SalutJugador.curar(SalutJugador.vida_maxima)
		return
	# Una mica de vida per a la sala següent
	SalutJugador.curar(25)
	var monedes: int = 10 + 6 * int(sala.index) + 8 * profunditat
	Incursio.afegir_boti("diners", monedes)
	TextFlotant.mostrar(self, jugador.global_position + Vector3.UP * 1.8, "Sala neta! +%d 🪙  +25 ❤" % monedes, Color(1, 0.85, 0.3), true)
	hud.posar_objectiu("✅ Sala neta. Continua cap a l'est")

func _process(_delta):
	# Al guardià l'acompanyen ombres de tant en tant
	for sala in sales:
		if sala.tipus == "boss" and sala.estat == "netejar" and is_instance_valid(sala.get("boss")):
			sala.temps += _delta
			if sala.temps > 9.0:
				sala.temps = 0.0
				for k in 1 + profunditat:
					_apareixer(sala, "ombra")
				# I, cada dues tandes, una gerra nova
				sala.tandes = int(sala.get("tandes", 0)) + 1
				if sala.tandes % 2 == 0:
					var g := GerraDungeon.crear(false)
					add_child(g)
					var mm: Vector2 = sala.mida
					g.global_position = sala.centre + Vector3(randf_range(-mm.x * 0.4, mm.x * 0.4), 0, randf_range(-mm.y * 0.4, mm.y * 0.4))
