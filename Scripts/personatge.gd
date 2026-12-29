extends CharacterBody3D
const SPEED = 5.0
const SPRINT_SPEED = 10.0
const JUMP_FORCE = 8.0
const GRAVITY = 20.0

# Personalitzacio
@export var hair: AnimatedSprite3D
@export var skin: AnimatedSprite3D
@export var eyes: AnimatedSprite3D
@export var tshirt: AnimatedSprite3D
@export var jeans: AnimatedSprite3D
@export var boots: AnimatedSprite3D

@onready var sprites: Array[AnimatedSprite3D] = [
	hair,
	skin,
	eyes,
	tshirt,
	jeans,
	boots
]

var ultima_direccio = "down"
var mirall_horitzontal = false

# Variables combat
enum Estat { NORMAL, COMBAT }
var estat: Estat = Estat.NORMAL
var atacant: bool = false
## Temps que el personatge es queda girat cap a allò amb què ha interactuat
var temps_encarat := 0.0
## La barca que condueix (null si va a peu)
var barca: Barca = null

@onready var skeleton: Node3D = $Skeleton

# Moviment suau en monitors de més de 60 Hz: la física va a 60 tics per segon, però el
# sprite es dibuixa en un punt intermedi entre l'últim tic i l'actual (interpolació).
var pos_fisica_anterior := Vector3.ZERO
var posicio_visual := Vector3.ZERO
var offset_esquelet := Vector3.ZERO

# Apuntar enemics amb el ratolí (boles de foc guiades)
const RADI_APUNTAR := 0.06   # fracció de l'alçada de la pantalla
var marcador_objectiu: Sprite3D
var enemic_apuntat_actual: Node3D = null
@onready var pivot_espasa: Node3D = $Skeleton/PivotEspasa
@onready var anim_player: AnimationPlayer = $AnimationPlayer
var te_espasa: bool = true
@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
var shake_intensitat: float = 0.0   # (ja no es fa servir: ara és `trauma`)
## Sacseig de càmera: cada cop suma "trauma" (0..1). El sacseig és trauma², i es mou
## amb soroll suau (no salts aleatoris). Una mica de desplaçament i una mica de rotació.
const SACSEIG_DESPLACAMENT := 0.35
const SACSEIG_ROTACIO := 0.0     # sense inclinar la imatge: l'horitzó sempre recte
const SACSEIG_RECUPERACIO := 1.6    # trauma que es perd per segon
var trauma := 0.0
## L'empenta d'un cop rebut: uns instants que el personatge recula sense control
var empenta_cop := Vector3.ZERO
var escut: EscutArca   # l'habilitat de la Q amb l'espasa (vegeu EscutArca)
var parpelleig := 0.0
var soroll_sacseig := FastNoiseLite.new()

# Estocada (atac secundari)
@export var dash_estocada_velocitat: float = 12.0
@export var dash_estocada_durada: float = 0.18
var dash_actiu: bool = false
var dash_direccio: Vector3 = Vector3.ZERO
var dash_temps_restant: float = 0.0
var dash_velocitat: float = 12.0     # la de l'impuls actual (estocada o esquiva)

# Esquiva (habilitat "dash"): en prémer l'esprint, un impuls ràpid i invulnerable cap on
# camines (o cap on mires). Mantenint la tecla, després esprintes com sempre.
const ESQUIVA_VELOCITAT := 17.0
const ESQUIVA_DURADA := 0.17
const ESQUIVA_RECARREGA_BASE := 1.8   # menys Progressio.valor("dash") (0,3 per rang)
const COLOR_ESQUIVA := Color(0.75, 0.95, 1.0, 0.55)
var esquiva_recarrega := 0.0          # segons que falten
var esquivant := false
signal esquiva_feta(recarrega: float)
# Trail
@export var trail_interval: float = 0.03
@export var trail_durada: float = 0.25
@export var trail_color: Color = Color(0.6, 0.85, 1.0, 0.45)
var trail_temps: float = 0.0
# Combat màgic
@export var bola_foc_scene: PackedScene
@export var cooldown_magia: float = 0.8
var temps_darrera_magia: float = 0.0
@export var cercle_colors: Array[Color] = [Color(1.0, 0.5, 0.1), Color(1.0, 0.8, 0.2), Color(0.9, 0.2, 0.8)]
@export var cercle_durada_visible: float = 1.5

signal magia_no_disponible
signal mana_insuficient
signal magia_bloquejada

# Mana: el gasten la bola de foc, l'estocada i llaurar. Es recupera sol.
const MANA_BASE := 50.0
const REGEN_MANA_BASE := 5.0       # per segon
const COST_BOLA_FOC := 12.0
const COST_ESTOCADA := 8.0
var mana := MANA_BASE

# Aigua: el jugador no sap nedar. Si l'aigua li cobreix el cap, es queda sense oxigen
# i perd vida. A l'aigua poc fonda camina més a poc a poc.
signal oxigen_canviat(actual: float, maxim: float)
const OXIGEN_MAXIM := 8.0          # segons que aguanta la respiració
const ALCADA_CAP := 1.3            # on té el cap respecte als peus (el fons marí, a -2, ja el cobreix)
const DANY_OFEGAR := 10            # vida que perd cada segon sense oxigen
const ALENTIMENT_AIGUA := 0.6      # velocitat a l'aigua que li arriba per sobre dels genolls
const CAIGUDA_MAXIMA := 8.0        # si cau tan per sota de l'aigua, torna a l'últim lloc segur
var oxigen := OXIGEN_MAXIM
var temps_ofegant := 0.0
var ultim_lloc_segur := Vector3.ZERO

# Regeneració de vida (habilitat "Recuperació")
const INTERVAL_REGENERACIO := 3.0
const ESPERA_REGENERACIO := 5.0     # segons sense rebre mal abans de començar
var temps_sense_mal := 0.0
var temps_regeneracio := 0.0

# Atacs màgics a curta distància (substitueixen l'espasa)
var combat: CombatMagic
var atac_en_cua := ""        # si prems mentre es recarrega, surt quan pugui
var temps_cua := 0.0
const MEMORIA_ATAC := 0.45   # una mica més que la recàrrega del tall
var vida_anterior := 0

# Les capes del personatge (pell, roba, cabell...) són retallades i escriuen profunditat
# (així tenen vora i l'aigua no les tapa). Perquè no parpellegin al mateix pla, cada capa
# s'avança una mica cap a la càmera segons el seu ordre, exactament en la direcció en què
# mira la càmera: amb càmera ortogràfica això no les mou gens a la pantalla, i no queden
# escletxes entre capes.
const SEPARACIO_CAPES := 0.002
var posicions_capes := {}

func _ready():
	ultim_lloc_segur = global_position
	offset_esquelet = skeleton.position
	add_child(EfectesJugador.crear(self))
	# Les capes (cabell, ulls, roba...) han de mostrar el mateix fotograma que la pell.
	# Al _process no n'hi ha prou: després, cada sprite avança la seva animació pel seu
	# compte i, si una canvia de fotograma i una altra no, es veuen ratlles entre elles.
	# Just abans de dibuixar les tornem a igualar.
	RenderingServer.frame_pre_draw.connect(_sincronitzar_capes)
	add_child(EinaALaMa.crear(self))
	pos_fisica_anterior = global_position
	posicio_visual = global_position
	add_to_group("player")
	# Interaccions (barrica, clients...) i objecte a la mà
	var interaccio := InteraccioJugador.new()
	interaccio.name = "Interaccio"
	add_child(interaccio)
	pivot_espasa.visible = false
	Customization.aplicar_aparenca(_sprites())
	# L'espasa ja no es fa servir: els atacs són màgics
	pivot_espasa.visible = false
	pivot_espasa.process_mode = Node.PROCESS_MODE_DISABLED
	combat = CombatMagic.new()
	combat.name = "CombatMagic"
	add_child(combat)
	combat.cop_encertat.connect(_on_cop_encertat)
	vida_anterior = SalutJugador.vida_actual
	SalutJugador.vida_canviat.connect(_on_vida_canviat)
	SalutJugador.colpejat.connect(_on_colpejat)
	escut = EscutArca.new()
	escut.name = "EscutArca"
	add_child(escut)
	call_deferred("_reset_interpolacio")
	
func _physics_process(delta):
	pos_fisica_anterior = global_position
	temps_darrera_magia += delta
	temps_encarat = maxf(0.0, temps_encarat - delta)
	if barca:
		_seure_a_barca()
		return
	if temps_cua > 0.0:
		temps_cua -= delta
		if temps_cua <= 0.0:
			atac_en_cua = ""
		elif not atac_en_cua.is_empty():
			_atac_magic(atac_en_cua)
	# Gravetat
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_actualitzar_parpelleig(delta)
	if empenta_cop.length() > 0.4 and not dash_actiu:
		velocity.x = empenta_cop.x
		velocity.z = empenta_cop.z
		move_and_slide()
		empenta_cop = empenta_cop.lerp(Vector3.ZERO, 1.0 - exp(-11.0 * delta))
		return
	esquiva_recarrega = maxf(0.0, esquiva_recarrega - delta)
	if Input.is_action_just_pressed("sprint"):
		esquivar()
	if dash_actiu:
		dash_temps_restant -= delta
		velocity.x = dash_direccio.x * dash_velocitat
		velocity.z = dash_direccio.z * dash_velocitat
		move_and_slide()
		# Trail
		trail_temps += delta
		if trail_temps >= trail_interval:
			trail_temps = 0.0
			_crear_trail()
		
		if dash_temps_restant <= 0:
			dash_actiu = false
			esquivant = false
		return
	# Salt
	if is_on_floor() and Input.is_action_just_pressed("jump") and GameState.pot_moure():
		velocity.y = JUMP_FORCE
	# Direcció segons les tecles
	var input_dir = Vector2.ZERO
	if Input.is_action_pressed("move_right"):
		input_dir.x += 1
	if Input.is_action_pressed("move_left"):
		input_dir.x -= 1
	if Input.is_action_pressed("move_down"):
		input_dir.y += 1
	if Input.is_action_pressed("move_up"):
		input_dir.y -= 1
	# Construint (o en altres modes que ho bloquegin) el personatge no es mou
	if not GameState.pot_moure():
		input_dir = Vector2.ZERO
	var direction = Vector3(input_dir.x, 0, input_dir.y)
	if direction.length() > 0:
		direction = direction.normalized()
		direction = direction.rotated(Vector3.UP, angle_camera())
	var current_speed = (SPRINT_SPEED if Input.is_action_pressed("sprint") else SPEED) * (1.0 + Progressio.valor("velocitat")) * Descans.mult_velocitat() * Trucs.velocitat_jugador
	if profunditat_aigua() > 0.4:
		current_speed *= ALENTIMENT_AIGUA
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed
	move_and_slide()
	actualitza_animacio(input_dir)
	_actualitzar_aigua(delta)
	if SalutJugador.vida_actual <= 0:
		print("Has mort!")
		if Incursio.activa:
			Incursio.morir()   # a la dungeon: es torna a la partida d'abans d'entrar
			set_physics_process(false)
			return
		# Abans la vida es quedava a 0 en recarregar i tornava a morir sense parar
		SalutJugador.restaurar_salut()
		get_tree().reload_current_scene()
	
func _process(delta):
	_interpolar_visual()
	_recuperar(delta)
	_actualitzar_marcador_objectiu()
	_separar_capes()
	_sincronitzar_capes()
	# Sacseig de càmera
	_actualitzar_sacseig(delta)
		
func play_anim(anim: String, flip: bool = false):
	for sprite in sprites:
		if sprite == null:
			continue
		if not sprite.sprite_frames.has_animation(anim):
			sprite.visible = false
			continue
		sprite.visible = true
		sprite.flip_h = flip
		if anim == "idle":
			sprite.speed_scale = 0.6
		else:
			sprite.speed_scale = 1.0
		if sprite.animation != anim or not sprite.is_playing():
			sprite.stop()
			sprite.animation = anim
			sprite.frame = 0
			sprite.play()

func actualitza_animacio(input_dir: Vector2):
	if atacant:
		return
	var anim = ""
	if input_dir.length() < 0.1:
		# Acabat d'interactuar: es queda mirant cap a l'objecte una estona
		if temps_encarat > 0.0 or GameState.en_dialeg:
			_pose_encarat()
			return
		anim = "idle"
	else:
		temps_encarat = 0.0
		# En diagonal (els dos components iguals) mira de costat: caminar de costat mirant
		# endavant o enrere quedava estrany
		if abs(input_dir.x) >= abs(input_dir.y):
			if input_dir.x > 0:
				ultima_direccio = "right"
				mirall_horitzontal = false
			else:
				ultima_direccio = "right"
				mirall_horitzontal = true
		else:
			if input_dir.y > 0:
				ultima_direccio = "down"
			else:
				ultima_direccio = "up"
			mirall_horitzontal = false
		anim = "walk_" + ultima_direccio
	play_anim(anim, mirall_horitzontal)
	_actualitzar_orientacio_espasa()

func _actualitzar_orientacio_espasa():
	pass   # l'espasa ja no es fa servir

func _sprites() -> Dictionary:
	return {
		"hair": hair,
		"skin": skin,
		"eyes": eyes,
		"tshirt": tshirt,
		"jeans": jeans,
		"boots": boots,
	}

func canviar_color(nom_part: String, nou_color: Color) -> void:
	Customization.canviar_color(nom_part, nou_color, _sprites())
	
func _sincronitzar_capes():
	if not is_instance_valid(skin):
		return
	for sprite in sprites:
		if sprite == skin or sprite == null:
			continue
		if sprite.animation != skin.animation and sprite.sprite_frames and sprite.sprite_frames.has_animation(skin.animation):
			sprite.animation = skin.animation
		sprite.frame = skin.frame
		sprite.frame_progress = skin.frame_progress
		sprite.flip_h = skin.flip_h

func _separar_capes():
	var cap_camera: Vector3 = camera.global_basis.z   # l'eix de visió, cap a la càmera
	var perspectiva: bool = camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	for sprite in sprites:
		if sprite == null:
			continue
		if not posicions_capes.has(sprite):
			posicions_capes[sprite] = sprite.position
		var lloc: Vector3 = sprite.get_parent().to_global(posicions_capes[sprite])
		# En perspectiva (vista maqueta), cap a la càmera vol dir cap a on és ella, no
		# l'eix de visió: si no, cada capa es desplaçava una mica de costat i entre les
		# capes es veien píxels de separació
		var cap: Vector3 = (camera.global_position - lloc).normalized() if perspectiva else cap_camera
		sprite.global_position = lloc + cap * SEPARACIO_CAPES * (sprite.render_priority + 1)

# Funcions combat
func camera_shake(intensitat: float = 0.15):
	# Els valors d'abans (0,08-0,2) equivalen a un terç-mig de trauma
	trauma = minf(1.0, trauma + intensitat * 2.5 * SettingsManager.valor("sacseig"))

func _actualitzar_sacseig(delta: float):
	if trauma <= 0.0:
		return
	trauma = maxf(0.0, trauma - SACSEIG_RECUPERACIO * delta)
	# (com més allunyada la càmera, més desplaçament, perquè es vegi igual a la pantalla)
	var forca := trauma * trauma * maxf(1.0, camera.size / 9.5)
	var t := Time.get_ticks_msec() * 0.06
	camera.h_offset = SACSEIG_DESPLACAMENT * forca * soroll_sacseig.get_noise_2d(t, 0.0)
	camera.v_offset = SACSEIG_DESPLACAMENT * forca * soroll_sacseig.get_noise_2d(0.0, t)
	camera.rotation.z = SACSEIG_ROTACIO * forca * soroll_sacseig.get_noise_2d(t, 100.0)
	if trauma <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		camera.rotation.z = 0.0
			
func _unhandled_input(event):
	# Dins de casa, construint o servint no es pot atacar
	# (i així la Q/E no treuen l'espasa ni llancen boles de foc)
	if not GameState.pot_atacar():
		return
	# La Q ja no entra ni surt del mode combat (això es fa equipant l'espasa a la barra):
	# ara invoca l'Escut arcà, i només amb l'espasa a la mà
	# (l'acció es diu "mode_combat" perquè la Q/E de plantar i llançar la fan servir)
	if event.is_action_pressed("mode_combat") and estat == Estat.COMBAT:
		if not Progressio.te("escut"):
			EventBus.avis.emit("Encara no tens l'Escut arcà (arbre d'atac, K)")
		elif not escut.invocar() and escut.recarrega > 0.0:
			EventBus.avis.emit("L'escut encara es recarrega (%d s)" % ceili(escut.recarrega))
	
	if estat == Estat.COMBAT:
		if event.is_action_pressed("accio_primaria"):
			_atac_magic("tall")
		elif event.is_action_pressed("accio_secundaria"):
			_atac_magic("estocada")
	# Atac màgic
	if event.is_action_pressed("atac_magia"):  # crea aquesta input action
		disparar_bola_foc()

## Llança un atac màgic cap al ratolí. Si encara es recarrega, el guarda uns instants.
## `direccio` buida = cap al ratolí (des de la barra d'accions es passa la de la mirada)
func _atac_magic(tipus: String, direccio := Vector3.ZERO):
	if direccio == Vector3.ZERO:
		direccio = _direccio_cap_al_cursor()
	if tipus == "estocada" and mana < COST_ESTOCADA:
		mana_insuficient.emit()
		return
	var fet: bool = combat.tall(direccio) if tipus == "tall" else combat.estocada(direccio)
	if fet and tipus == "estocada":
		mana -= COST_ESTOCADA
	if not fet:
		if atac_en_cua != tipus:
			atac_en_cua = tipus
			temps_cua = MEMORIA_ATAC
		return
	atac_en_cua = ""
	temps_cua = 0.0
	# El cos es gira cap on ataca i fa l'animació d'atac
	_mirar_cap_a(direccio)
	if tipus == "estocada":
		dash_actiu = true
		dash_direccio = direccio
		dash_velocitat = dash_estocada_velocitat
		dash_temps_restant = dash_estocada_durada * (1.0 + Progressio.valor("abast_dash"))
		# Invulnerable mentre dura el dash (per travessar enemics sense rebre)
		SalutJugador.invulnerable_fins = maxf(SalutJugador.invulnerable_fins, Time.get_ticks_msec() / 1000.0 + dash_estocada_durada + 0.1)
	atacant = true
	play_anim("attack_" + ultima_direccio, mirall_horitzontal)
	create_tween().tween_callback(func(): atacant = false).set_delay(0.25)

# ─────────────── Esquiva

func esquiva_recarrega_total() -> float:
	# (la millora temporal de la dungeon també hi suma, però si no tens l'habilitat
	# comences des de 1,5 s, com al primer rang)
	var base := ESQUIVA_RECARREGA_BASE - (0.0 if Progressio.rang("dash") > 0 else 0.3)
	return maxf(0.4, base - Progressio.valor("dash"))

## L'impuls d'esquivar (si es té l'habilitat i no s'està recarregant)
func esquivar() -> bool:
	if not Progressio.te("dash") or esquiva_recarrega > 0.0 or dash_actiu or barca != null:
		return false
	if not GameState.pot_moure() or not GameState.pot_atacar():
		return false
	# Cap on camines; si estàs quiet, cap on mires
	var entrada := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(entrada.x, 0, entrada.y)
	if dir.length() < 0.1:
		dir = _direccio_mirada()
	else:
		dir = dir.normalized().rotated(Vector3.UP, angle_camera())
	dash_actiu = true
	esquivant = true
	dash_direccio = dir
	dash_velocitat = ESQUIVA_VELOCITAT
	dash_temps_restant = ESQUIVA_DURADA
	trail_temps = trail_interval   # el primer fantasma, de seguida
	esquiva_recarrega = esquiva_recarrega_total()
	# Invulnerable mentre dura (per travessar projectils i atacs)
	SalutJugador.invulnerable_fins = maxf(SalutJugador.invulnerable_fins, Time.get_ticks_msec() / 1000.0 + ESQUIVA_DURADA + 0.08)
	esquiva_feta.emit(esquiva_recarrega)
	return true

# ─────────────── Barca

func pujar_a_barca(b: Barca):
	barca = b
	GameState.a_barca = true
	velocity = Vector3.ZERO
	dash_actiu = false
	if estat == Estat.COMBAT:
		toggle_mode_combat()
	oxigen = OXIGEN_MAXIM
	oxigen_canviat.emit(oxigen, OXIGEN_MAXIM)

func baixar_de_barca(punt: Vector3):
	barca = null
	GameState.a_barca = false
	global_position = punt
	velocity = Vector3.ZERO
	ultim_lloc_segur = punt

## Dret a la popa, mirant cap a la proa
func _seure_a_barca():
	if SalutJugador.vida_actual <= 0:
		SalutJugador.restaurar_salut()
		get_tree().reload_current_scene()
		return
	velocity = Vector3.ZERO
	global_position = barca.seient(0)
	if not atacant:
		_mirar_cap_a(barca.endavant())
		_pose_encarat()

## Gira el personatge cap a un punt del món (una roca, un cultiu, un NPC...).
## Amb `gest` fa l'animació d'acció; després es queda mirant-hi `durada` segons
## mentre no es mogui (l'"idle" només mira endavant).
func encarar(punt: Vector3, gest := true, durada := 1.2):
	var direccio := punt - global_position
	direccio.y = 0.0
	if direccio.length() < 0.05:
		return
	_mirar_cap_a(direccio.normalized())
	temps_encarat = durada
	if gest:
		atacant = true
		play_anim("attack_" + ultima_direccio, mirall_horitzontal)
		create_tween().tween_callback(func(): atacant = false).set_delay(0.3)
	else:
		_pose_encarat()
	_actualitzar_orientacio_espasa()

## Quiet mirant cap a `ultima_direccio`: el primer fotograma de caminar (avall, l'idle)
func _pose_encarat():
	if ultima_direccio == "down":
		play_anim("idle", mirall_horitzontal)
		return
	var anim: String = "walk_" + ultima_direccio
	for sprite in sprites:
		if sprite == null:
			continue
		var te := sprite.sprite_frames.has_animation(anim)
		sprite.visible = te   # els ulls no tenen "d'esquena"
		if not te:
			continue
		sprite.flip_h = mirall_horitzontal
		if sprite.animation != anim or sprite.is_playing():
			sprite.stop()
			sprite.animation = anim
			sprite.frame = 0

## Converteix una direcció del món en "up/down/right" (+ mirall) relatiu a la càmera
func _mirar_cap_a(direccio: Vector3):
	var local := direccio.rotated(Vector3.UP, -angle_camera())
	if absf(local.x) >= absf(local.z) * 0.8:   # les diagonals, també de costat
		ultima_direccio = "right"
		mirall_horitzontal = local.x < 0
	else:
		ultima_direccio = "down" if local.z > 0 else "up"
		mirall_horitzontal = false

func _test_cercle():
	var cercle := Sprite3D.new()
	cercle.texture = preload("res://Sprites/Misc/magic-3.png")
	cercle.pixel_size = 0.04
	#cercle.billboard = SpriteBase3D.BILLBOARD_DISABLED
	cercle.rotation_degrees.x = -90
	get_tree().current_scene.add_child(cercle)
	cercle.global_position = global_position
	cercle.rotation_degrees.x = -90
	print("Cercle creat a: ", cercle.global_position, " textura: ", cercle.texture)
	
## Cop encertat: sacseig i una aturada molt curta (hitstop) perquè es noti l'impacte
func _on_cop_encertat(_enemic: Node3D, dany: int):
	camera_shake(0.08 if dany < 30 else 0.16)
	_hitstop(0.045 if dany < 30 else 0.08)

func _hitstop(durada: float):
	Engine.time_scale = 0.05
	# El temporitzador ignora el time_scale, si no duraria 20 vegades més
	get_tree().create_timer(durada, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

## Un cop rebut: empenta (si se sap d'on ve), una aturada curta, el número, les espurnes
## vermelles, la vinyeta i, mentre dura la invulnerabilitat, el personatge parpelleja
func _on_colpejat(quantitat: int, origen: Vector3):
	if origen.is_finite():
		var fora := global_position - origen
		fora.y = 0.0
		if fora.length() < 0.01:
			fora = -_direccio_mirada()
		empenta_cop = fora.normalized() * clampf(7.0 + quantitat * 0.15, 7.0, 11.0)
	camera_shake(0.22 + minf(0.15, quantitat * 0.008))
	_hitstop(0.07)
	TextFlotant.mostrar(get_parent(), global_position + Vector3.UP * 1.9, "-%d" % quantitat, Color(1.0, 0.3, 0.3), true)
	FeedbackCop.espurnes(get_parent(), global_position + Vector3.UP * 0.8, Color(1.0, 0.25, 0.25), 12)
	for sprite in sprites:
		if sprite:
			FeedbackCop.aixafar(sprite, 0.8)
	FeedbackCop.vinyeta(get_tree(), 0.6 + minf(0.4, quantitat * 0.02))
	parpelleig = SalutJugador.INVULNERABILITAT

func _actualitzar_parpelleig(delta: float):
	if parpelleig <= 0.0:
		return
	parpelleig -= delta
	# (amb la transparència i no amb `visible`: hi ha capes que s'amaguen per altres motius)
	var visible_ara := parpelleig <= 0.0 or fmod(parpelleig, 0.12) > 0.05
	for sprite in sprites:
		if sprite:
			sprite.transparency = 0.0 if visible_ara else 0.75

## Quan el jugador rep mal: parpelleig vermell i sacseig
func _on_vida_canviat(actual, _maxima):
	if actual < vida_anterior:
		temps_sense_mal = 0.0
		for sprite in sprites:
			if sprite:
				sprite.modulate = Color(2.5, 0.4, 0.4)   # (més viu: amb el diorama es veu petit)
		var t := create_tween()
		for sprite in sprites:
			if sprite:
				t.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.3)
	vida_anterior = actual

## Recàrrega de la bola de foc (l'habilitat "Foc ràpid" l'escurça)
func recarrega_magia() -> float:
	return cooldown_magia * (1.0 - Progressio.valor("recarrega_foc"))

func progres_magia() -> float:
	return clampf(temps_darrera_magia / recarrega_magia(), 0.0, 1.0)

func mana_max() -> float:
	return MANA_BASE + Progressio.valor("mana_max")

func gastar_mana(quantitat: float) -> bool:
	if mana < quantitat:
		mana_insuficient.emit()
		return false
	mana -= quantitat
	return true

## Quanta aigua hi ha per sobre dels peus (0 si no n'hi ha)
func profunditat_aigua() -> float:
	var mon := get_tree().current_scene
	if mon == null or not mon.has_method("nivell_aigua"):
		return 0.0
	return maxf(0.0, mon.nivell_aigua() - global_position.y)

func submergit() -> bool:
	return profunditat_aigua() > ALCADA_CAP

func _actualitzar_aigua(delta: float):
	var mon := get_tree().current_scene
	if mon == null or not mon.has_method("nivell_aigua"):
		return
	# Si cau a l'aigua fonda (on no hi ha terra), torna a l'últim lloc segur
	if global_position.y < mon.nivell_aigua() - CAIGUDA_MAXIMA:
		global_position = ultim_lloc_segur
		velocity = Vector3.ZERO
		_reset_interpolacio()
		if camera.has_method("centrar_de_cop"):
			camera.centrar_de_cop()
		SalutJugador.prendre_dany(DANY_OFEGAR)
		oxigen = OXIGEN_MAXIM
		return
	if submergit():
		oxigen = maxf(0.0, oxigen - delta)
		if oxigen <= 0.0:
			temps_ofegant += delta
			if temps_ofegant >= 1.0:
				temps_ofegant = 0.0
				SalutJugador.prendre_dany(DANY_OFEGAR)
	else:
		oxigen = minf(OXIGEN_MAXIM, oxigen + delta * 3.0)
		temps_ofegant = 0.0
		if is_on_floor() and profunditat_aigua() < 0.6:
			ultim_lloc_segur = global_position
	oxigen_canviat.emit(oxigen, OXIGEN_MAXIM)

## Mana i vida que es recuperen amb el temps
func _recuperar(delta: float):
	mana = minf(mana_max(), mana + REGEN_MANA_BASE * (1.0 + Progressio.valor("regen_mana")) * Descans.mult_mana() * delta)
	temps_sense_mal += delta
	var regen := roundi(Progressio.valor("regeneracio"))
	if regen > 0 and Descans.pot_regenerar_vida() and temps_sense_mal >= ESPERA_REGENERACIO and SalutJugador.vida_actual < SalutJugador.vida_maxima:
		temps_regeneracio += delta
		if temps_regeneracio >= INTERVAL_REGENERACIO:
			temps_regeneracio = 0.0
			SalutJugador.curar(regen)

func toggle_mode_combat():
	estat = Estat.COMBAT if estat == Estat.NORMAL else Estat.NORMAL

func _on_atac_finalitzat():
	atacant = false
	
# Estocada
func _direccio_mirada() -> Vector3:
	var dir := Vector3.ZERO
	match ultima_direccio:
		"down": dir = Vector3(0, 0, 1)
		"up": dir = Vector3(0, 0, -1)
		"right": dir = Vector3(1 if not mirall_horitzontal else -1, 0, 0)
	# Rota segons la càmera, igual que fas amb el moviment normal
	var cam_angle := angle_camera()
	return dir.rotated(Vector3.UP, cam_angle)
# Trail
## Un "fantasma" del personatge que s'esvaeix: la silueta (de totes les capes) d'un sol
## color clar, que se suma a la llum (Shaders/silueta_trail.gdshader)
const SHADER_TRAIL := preload("res://Shaders/silueta_trail.gdshader")

func _crear_trail():
	var color := COLOR_ESQUIVA if esquivant else trail_color
	for s in sprites:
		if s == null or not s.visible:
			continue
		var ghost := Sprite3D.new()
		var tex := s.sprite_frames.get_frame_texture(s.animation, s.frame)
		ghost.texture = tex
		ghost.pixel_size = s.pixel_size
		ghost.flip_h = s.flip_h
		ghost.offset = s.offset
		ghost.modulate = Color(1, 1, 1, color.a)
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = SHADER_TRAIL
		m.set_shader_parameter("textura", tex)
		m.set_shader_parameter("color", Color(color.r, color.g, color.b) * 0.6)
		ghost.material_override = m
		get_tree().current_scene.add_child(ghost)
		ghost.global_transform = s.global_transform
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "modulate:a", 0.0, trail_durada)
		tween.tween_callback(ghost.queue_free)

func disparar_bola_foc(direccio := Vector3.ZERO):
	if not Progressio.te("bola_foc"):
		magia_bloquejada.emit()
		return
	if temps_darrera_magia < recarrega_magia():
		magia_no_disponible.emit()
		return
	if not gastar_mana(COST_BOLA_FOC):
		return
	temps_darrera_magia = 0.0

	_crear_cercle_alquimia()

	var bola = bola_foc_scene.instantiate()
	get_tree().current_scene.add_child(bola)
	bola.global_position = global_position + Vector3(0, 1.0, 0)
	bola.dany = roundi(bola.dany * (1.0 + Progressio.valor("dany_foc")))
	bola.direccio = direccio if direccio != Vector3.ZERO else _direccio_cap_al_cursor()
	# Si el ratolí és sobre un enemic, la bola el persegueix
	if direccio == Vector3.ZERO and SettingsManager.valor("boles_guiades"):
		bola.objectiu = enemic_apuntat()


func _crear_cercle_alquimia():
	var cercle := Sprite3D.new()
	cercle.texture = preload("res://Sprites/Misc/magic-3.png")
	cercle.pixel_size = 0.04
	cercle.scale = Vector3.ONE * 0.3
	cercle.modulate = cercle_colors[0]
	cercle.modulate.a = 0.0

	# Arran de terra: abans era a l'alçada de l'origen del personatge, que és uns 20 cm
	# per sobre dels peus, i quedava surant (o dins del terra si saltaves). Ara cada frame
	# es busca on és el terra sota el personatge i el segueix.
	cercle.top_level = true
	cercle.render_priority = 1
	cercle.no_depth_test = false
	add_child(cercle)
	cercle.rotation_degrees.x = -90
	var seguir := func():
		if not is_instance_valid(cercle):
			return
		cercle.global_position = _terra_sota() + Vector3.UP * 0.04
	seguir.call()
	get_tree().process_frame.connect(seguir)
	cercle.tree_exiting.connect(func(): get_tree().process_frame.disconnect(seguir))

	var tween_aparicio = create_tween()
	tween_aparicio.set_parallel(true)
	tween_aparicio.tween_property(cercle, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_aparicio.tween_property(cercle, "modulate:a", 1.0, 0.15)

	var tween_rotacio = create_tween()
	tween_rotacio.set_loops()
	tween_rotacio.tween_property(cercle, "rotation_degrees:y", 360.0, 2.0).as_relative()

	var tween_colors = create_tween()
	tween_colors.set_loops()
	for color in cercle_colors:
		tween_colors.tween_property(cercle, "modulate", Color(color.r, color.g, color.b, 1.0), 0.4)

	var tween_final = create_tween()
	tween_final.tween_interval(cercle_durada_visible)
	tween_final.tween_callback(func():
		tween_rotacio.kill()
		tween_colors.kill()
		var fade_out = create_tween()
		fade_out.set_parallel(true)
		fade_out.tween_property(cercle, "modulate:a", 0.0, 0.5)
		fade_out.tween_property(cercle, "scale", Vector3.ONE * 1.3, 0.5)
		fade_out.chain().tween_callback(cercle.queue_free)
	)

## El punt de terra just sota el personatge (si no en troba, sota els peus)
func _terra_sota() -> Vector3:
	var p := posicio_visual if posicio_visual != Vector3.ZERO else global_position
	var raig := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 4.0, 1)
	raig.exclude = [get_rid()]
	var cop := get_world_3d().direct_space_state.intersect_ray(raig)
	return cop.position if not cop.is_empty() else p + Vector3.DOWN * 0.19

## L'enemic que hi ha sota el ratolí (el més proper al cursor, dins d'un petit radi), o null
func enemic_apuntat() -> Node3D:
	var camera_activa := get_viewport().get_camera_3d()
	if camera_activa == null:
		return null
	var ratoli := get_viewport().get_mouse_position()
	var radi := get_viewport().get_visible_rect().size.y * RADI_APUNTAR
	var millor: Node3D = null
	var millor_distancia := radi
	for enemic in get_tree().get_nodes_in_group("enemics") + get_tree().get_nodes_in_group("criatures_salvatges"):
		var punt: Vector3 = enemic.sprite.global_position if "sprite" in enemic else enemic.global_position
		if camera_activa.is_position_behind(punt):
			continue
		var distancia := camera_activa.unproject_position(punt).distance_to(ratoli)
		if distancia < millor_distancia:
			millor = enemic
			millor_distancia = distancia
	return millor

## Una mira vermella sobre l'enemic apuntat (on aniria la bola de foc)
func _actualitzar_marcador_objectiu():
	if marcador_objectiu == null:
		marcador_objectiu = Sprite3D.new()
		marcador_objectiu.texture = _textura_mira()
		marcador_objectiu.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		marcador_objectiu.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marcador_objectiu.no_depth_test = true
		marcador_objectiu.pixel_size = 0.06
		marcador_objectiu.modulate = Color(1.0, 0.35, 0.3, 0.9)
		marcador_objectiu.top_level = true
		marcador_objectiu.visible = false
		add_child(marcador_objectiu)
	enemic_apuntat_actual = enemic_apuntat() if GameState.pot_atacar() and SettingsManager.valor("boles_guiades") and Progressio.te("bola_foc") else null
	marcador_objectiu.visible = enemic_apuntat_actual != null
	if enemic_apuntat_actual:
		var punt: Vector3 = enemic_apuntat_actual.sprite.global_position if "sprite" in enemic_apuntat_actual else enemic_apuntat_actual.global_position
		marcador_objectiu.global_position = punt
		marcador_objectiu.scale = Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.012))
		# Més apagada si la bola de foc encara es recarrega
		marcador_objectiu.modulate.a = 0.9 if progres_magia() >= 1.0 else 0.35

static var _mira: ImageTexture
static func _textura_mira() -> ImageTexture:
	if _mira:
		return _mira
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length()
			var a_la_creu := (absi(x * 2 - 15) <= 1 or absi(y * 2 - 15) <= 1) and (d > 3.5 and d < 7.5)
			if (d > 5.5 and d < 7.0) or a_la_creu:
				img.set_pixel(x, y, Color.WHITE)
	_mira = ImageTexture.create_from_image(img)
	return _mira

func _direccio_cap_al_cursor() -> Vector3:
	var camera = get_viewport().get_camera_3d()
	var mouse_pos = get_viewport().get_mouse_position()

	var origen = camera.project_ray_origin(mouse_pos)
	var direccio_ray = camera.project_ray_normal(mouse_pos)

	var pla = Plane(Vector3.UP, global_position.y + 1.0)
	var punt_impacte = pla.intersects_ray(origen, direccio_ray)

	if punt_impacte == null:
		return _direccio_mirada()

	var direccio = (punt_impacte - global_position)
	direccio.y = 0
	return direccio.normalized()

## Cap on mira la càmera (en horitzontal), en radians. Abans es calculava amb la posició
## de la càmera respecte al jugador, però com que la càmera el segueix amb una mica de
## retard, aquest angle anava canviant mentre caminaves: la direcció del moviment girava,
## la càmera es tornava a desplaçar... i feia estirades. L'eix de la càmera no canvia.
func angle_camera() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var enrere := cam.global_basis.z
	return atan2(enrere.x, enrere.z)

## On es dibuixa el personatge: entre la posició del tic de física anterior i l'actual
func _interpolar_visual():
	if pos_fisica_anterior.distance_to(global_position) > 2.0:
		pos_fisica_anterior = global_position   # ha aparegut en un altre lloc: sense interpolar
	var fraccio := Engine.get_physics_interpolation_fraction()
	posicio_visual = pos_fisica_anterior.lerp(global_position, fraccio)
	skeleton.position = offset_esquelet + (posicio_visual - global_position)

func _reset_interpolacio():
	pos_fisica_anterior = global_position
	posicio_visual = global_position
	reset_physics_interpolation()
	$CameraPivot.reset_physics_interpolation()
	$CameraPivot/Camera3D.reset_physics_interpolation()
