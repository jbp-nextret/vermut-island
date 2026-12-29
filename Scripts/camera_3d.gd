extends Camera3D
## Càmera del jugador:
##  - zoom amb la rodeta
##  - gir al voltant del jugador: Z / C, o arrossegant amb el botó central en horitzontal.
##    R torna a la vista inicial. Segons on ets i l'opció "Gir de la càmera" (vegeu _mode):
##      · a terra (per defecte): a passos de 90°, tota la volta; en deixar d'arrossegar
##        s'ajusta al pas més proper (sempre es veu l'escena "ben posada")
##      · a terra amb la càmera lliure, i en barca: sense passos (Z / C giren 45°)
##      · dins de casa: a passos de 45° i com a molt GIR_MAXIM per banda (per les parets)
##  - inclinació (perspectiva): el jugador ja no la pot canviar (des de dalt, els sprites
##    pixelats no queden bé). Només els nivells la poden fixar amb `establir_vista()`
##    (p. ex. més de costat per al plataformeig). Les accions inclinar_camera_* no fan res.
##  - opció "Vista" (vegeu VistaMaqueta): la normal (ortogràfica, -24°, gira a passos)
##    o la maqueta, com el mod 3D de l'Stardew: perspectiva suau (FOV_MAQUETA), alta
##    (INCLINACIO_MAQUETA), sempre mirant al nord i amb desenfocament a dalt i a baix
##    o el diorama (per defecte): com la maqueta però més des de dalt (INCLINACIO_DIORAMA),
##    amb un teleobjectiu (FOV_DIORAMA), més lluny i amb un tilt-shift més marcat
##  - segueix el jugador amb una mica de suavitat
##  - postprocessat (vores blanques i color): F10 l'activa o el desactiva
##  - la baixa resolució (pixel art) la fa l'autoload ResolucioPixel amb un SubViewport

const ZOOM_SPEED = 0.5
const MIN_ZOOM = 7.0
const MAX_ZOOM = 14.0   # amb la "Distància de visió" normal (vegeu ZOOM_MAXIM)
## Fins on es pot allunyar el zoom i fins on arriben les ombres, segons l'opció
## (més lluny que abans, sobretot per veure venir les onades)
const ZOOM_MAXIM := {"curta": 14.0, "normal": 20.0, "llarga": 27.0, "molt_llarga": 36.0}
const OMBRES := {"curta": 100.0, "normal": 150.0, "llarga": 210.0, "molt_llarga": 300.0}
## El desenfocament del fons: [quant, a quantes unitats per darrere del personatge comença]
const DESENFOCAMENT := {"cap": [0.0, 0.0], "suau": [0.07, 18.0], "normal": [0.2, 10.0]}
const PAS_GIR := 45.0
const PAS_GIR_TERRA := 90.0
const PAS_INCLINACIO := 10.0
## Com de des de dalt pot arribar a mirar (la vista inicial és -24°). Més avall de -40°
## ja comença a semblar una vista zenital i es perd la sensació de volum.
const INCLINACIO_MINIMA := -40.0
const INCLINACIO_MAXIMA := -12.0   # gairebé de costat
const GIR_MAXIM := 45.0   # graus a cada costat de la vista inicial (només dins de casa)
const SENSIBILITAT_GIR := 0.008
## Com de ràpid segueix el jugador, segons l'opció "Suavitat de la càmera":
## 0 % = enganxada (sense retard) · 25 % (per defecte) ≈ 30 · 100 % = 6 (molt suau)
const SEGUIMENT_MES_RAPID := 40.0
const SEGUIMENT_MES_SUAU := 6.0
const SEGUIMENT_VERTICAL := 8.0
const SUAVITAT_GIR := 12.0
const SHADER_POSTPROCESSAT := preload("res://Shaders/postprocessat.gdshader")
const FOV_MAQUETA := 30.0          # horitzontal (keep_aspect = amplada)
const INCLINACIO_MAQUETA := -38.0   # (a -50° els sprites es veien aixafats)
const GIR_MAQUETA := 0.0           # mirant cap a -Z (les cases tenen la porta a +Z)
const FOV_DIORAMA := 17.0
const INCLINACIO_DIORAMA := -54.0
const ZOOM_DIORAMA := 22.0          # ample visible inicial (el personatge es veu petit)
const MIN_ZOOM_DIORAMA := 10.0
const ZOOM_MAXIM_DIORAMA := 1.5     # × el zoom màxim de l'opció "Distància de visió"
## Al diorama: [quant, quina part de la profunditat visible queda enfocada]. La franja va
## amb el zoom: només es desenfoquen les vores de dalt i de baix de la pantalla.
const DESENFOCAMENT_DIORAMA := {"cap": [0.0, 0.0], "suau": [0.12, 0.6], "normal": [0.22, 0.42]}
## Desenfocament de la maqueta: [quant, quanta franja enfocada per davant i per darrere]
const DESENFOCAMENT_MAQUETA := {"cap": [0.0, 0.0], "suau": [0.08, 4.0], "normal": [0.16, 2.5]}

## Distància de la càmera al personatge. Com que és ortogràfica, no canvia el que es veu
## (això ho fa `size`): només serveix perquè la càmera quedi sempre per sobre del terreny.
## Si fos a prop (abans era 10), quedava dins dels turons, arbres o parets que hi havia
## entre ella i el personatge, i es veia l'interior buit dels blocs.
const DISTANCIA := 45.0
var target_size = 9.5   # més lluny que abans (7): es veu més tros de món

var pivot: Node3D
var jugador: Node3D
var offset_pivot := Vector3.ZERO
var gir_inicial := 0.0
var gir_objectiu := 0.0
var inclinacio_inicial := 0.0
var inclinacio_objectiu := 0.0
var girant_amb_ratoli := false
var mode_abans := ""
var postprocessat: MeshInstance3D
var ombres_nuvols: MeshInstance3D   # quad de pantalla completa (Shaders/ombres_nuvols.gdshader)
var boira: MeshInstance3D           # quad de pantalla completa (Shaders/boira_pixelada.gdshader)
var maqueta := false   # en perspectiva (maqueta o diorama)
var diorama := false

func _ready():
	position.z = DISTANCIA
	near = 0.5
	far = DISTANCIA + 200.0
	_ajustar_desenfocament()
	pivot = get_parent() as Node3D
	jugador = pivot.get_parent() as Node3D if pivot else null
	if pivot and jugador is CharacterBody3D:
		offset_pivot = pivot.position
		gir_inicial = pivot.rotation.y
		gir_objectiu = gir_inicial
		inclinacio_inicial = pivot.rotation.x
		inclinacio_objectiu = inclinacio_inicial
		# El pivot deixa d'anar enganxat al jugador i el segueix amb suavitat
		pivot.top_level = true
		pivot.global_position = jugador.global_position + offset_pivot
	_crear_postprocessat()
	_crear_ombres_nuvols()
	get_tree().node_added.connect(_node_afegit)
	_aplicar_vista.call_deferred()

func _node_afegit(n: Node):
	VistaMaqueta.node_nou(n, _inclinacio_perspectiva())

## La vista normal o la maqueta (opció "vista")
func _aplicar_vista():
	var vista: String = SettingsManager.valor("vista")
	var era_diorama := diorama
	diorama = vista == "diorama"
	maqueta = vista == "maqueta" or diorama
	projection = Camera3D.PROJECTION_PERSPECTIVE if maqueta else Camera3D.PROJECTION_ORTHOGONAL
	fov = _fov()
	if diorama != era_diorama:
		target_size = ZOOM_DIORAMA if diorama else 9.5
	target_size = clampf(target_size, _zoom_minim(), zoom_maxim())
	if maqueta:
		inclinacio_objectiu = deg_to_rad(_inclinacio_perspectiva())
		gir_objectiu = deg_to_rad(GIR_MAQUETA)
	else:
		inclinacio_objectiu = inclinacio_inicial
		gir_objectiu = _ajustar_al_pas(gir_inicial)
		position.z = DISTANCIA
		far = DISTANCIA + 200.0
	VistaMaqueta.aplicar(get_tree(), maqueta, _inclinacio_perspectiva())
	_ajustar_desenfocament()

## En perspectiva, la distància que fa que es vegi `amplada` unitats d'ample (com el size)
func _distancia_maqueta(amplada: float) -> float:
	return amplada / (2.0 * tan(deg_to_rad(_fov()) * 0.5))

func _fov() -> float:
	return FOV_DIORAMA if diorama else FOV_MAQUETA

func _inclinacio_perspectiva() -> float:
	return INCLINACIO_DIORAMA if diorama else INCLINACIO_MAQUETA

func _desenfocament_perspectiva() -> Array:
	var taula: Dictionary = DESENFOCAMENT_DIORAMA if diorama else DESENFOCAMENT_MAQUETA
	return taula.get(SettingsManager.valor("desenfocament"), taula.suau)

## [on comença el desenfocament (per davant i per darrere del personatge), transició]
func _franja_desenfocament(amplada: float) -> Array:
	var m: Array = _desenfocament_perspectiva()
	if not diorama:
		return [m[1], 6.0, 3.0]
	var ratio := 9.0 / 16.0
	var vp := get_viewport()
	if vp:
		var mida := vp.get_visible_rect().size
		ratio = mida.y / maxf(1.0, mida.x)
	# Meitat de la diferència de profunditat entre la part de dalt i la de baix
	var meitat := amplada * ratio / (2.0 * tan(deg_to_rad(absf(INCLINACIO_DIORAMA))))
	return [meitat * m[1], meitat * (1.0 - m[1]) + 0.5, meitat * (1.0 - m[1]) + 0.5]

func _zoom_minim() -> float:
	return MIN_ZOOM_DIORAMA if diorama else MIN_ZOOM

## El desenfocament de profunditat (CameraAttributes) es va configurar amb la càmera a 10
## unitats: es desenfocava el que quedava a més de 20 (és a dir, 10 per darrere del
## personatge). Amb la càmera a DISTANCIA, ho desplacem igual perquè tot l'escenari
## proper al personatge continuï enfocat.
const DISTANCIA_ORIGINAL := 10.0

func _ajustar_desenfocament():
	var atributs := attributes as CameraAttributesPractical
	if atributs == null:
		return
	if not atributs.has_meta("propi"):
		atributs = atributs.duplicate()   # no modificar el recurs compartit de l'escena
		atributs.set_meta("propi", true)
	if maqueta:
		# Efecte maqueta (tilt-shift): enfocat només el que és a la distància del
		# personatge; a dalt (lluny) i a baix (a prop) de la pantalla, desenfocat
		var m: Array = _desenfocament_perspectiva()
		var dist := _distancia_maqueta(target_size)
		var f := _franja_desenfocament(target_size)
		atributs.dof_blur_amount = m[0]
		atributs.dof_blur_far_enabled = m[0] > 0.0
		atributs.dof_blur_far_distance = dist + f[0]
		atributs.dof_blur_far_transition = f[1]
		atributs.dof_blur_near_enabled = m[0] > 0.0
		atributs.dof_blur_near_distance = maxf(0.5, dist - f[0])
		atributs.dof_blur_near_transition = f[2]
		attributes = atributs
		return
	var d: Array = DESENFOCAMENT.get(SettingsManager.valor("desenfocament"), DESENFOCAMENT.suau)
	atributs.dof_blur_far_enabled = d[0] > 0.0
	atributs.dof_blur_far_distance = DISTANCIA + d[1]
	atributs.dof_blur_amount = d[0]
	# El de prop només afectava el que tocava la càmera: ara ja no hi ha res tan a prop
	atributs.dof_blur_near_enabled = false
	attributes = atributs

## Com més lluny, passos més grans (si no, calia girar molt la rodeta)
func _pas_zoom() -> float:
	return maxf(ZOOM_SPEED, target_size * 0.08)

func zoom_maxim() -> float:
	var z: float = ZOOM_MAXIM.get(SettingsManager.valor("distancia_visio"), MAX_ZOOM)
	return z * ZOOM_MAXIM_DIORAMA if diorama else z

## Les ombres del sol han d'arribar fins on es veu
func _aplicar_distancia_visio():
	var llum := get_tree().current_scene.get_node_or_null("GridMap/DirectionalLight3D") as DirectionalLight3D if get_tree().current_scene else null
	if llum:
		llum.directional_shadow_max_distance = OMBRES.get(SettingsManager.valor("distancia_visio"), 110.0)
	target_size = minf(target_size, zoom_maxim())

## A cada fotograma (no a cada tic de física): en monitors de més de 60 Hz, si la càmera
## només es mogués a 60 Hz faria batzegades
func _process(delta: float) -> void:
	size = lerp(size, target_size, delta * 8.0)
	if maqueta:
		# El zoom és la distància: es veu el mateix ample que amb `size`
		position.z = _distancia_maqueta(size)
		far = position.z + 200.0
		var atributs := attributes as CameraAttributesPractical
		if atributs and atributs.dof_blur_near_enabled:
			var f := _franja_desenfocament(size)
			atributs.dof_blur_far_distance = position.z + f[0]
			atributs.dof_blur_far_transition = f[1]
			atributs.dof_blur_near_distance = maxf(0.5, position.z - f[0])
			atributs.dof_blur_near_transition = f[2]
	if pivot and jugador is CharacterBody3D:
		var posicio_jugador: Vector3 = jugador.posicio_visual if "posicio_visual" in jugador else jugador.global_position
		var desti := posicio_jugador + offset_pivot
		var suavitat: float = SettingsManager.valor("suavitat_camera")
		var actual := pivot.global_position
		# En horitzontal, segons l'opció (0 % = enganxada)
		if suavitat <= 0.01:
			actual.x = desti.x
			actual.z = desti.z
		else:
			var rapidesa := lerpf(SEGUIMENT_MES_RAPID, SEGUIMENT_MES_SUAU, suavitat)
			var t := 1.0 - exp(-rapidesa * delta)
			actual.x = lerpf(actual.x, desti.x, t)
			actual.z = lerpf(actual.z, desti.z, t)
		# En vertical, sempre una mica esmorteïda: pujar o baixar un graó no la sacseja
		actual.y = lerpf(actual.y, desti.y, 1.0 - exp(-SEGUIMENT_VERTICAL * delta))
		pivot.global_position = actual
		# En baixar de la barca, torna al pas més proper
		var mode := _mode()
		if mode != mode_abans:
			if _amb_passos(mode) and not girant_amb_ratoli and not maqueta:
				gir_objectiu = _ajustar_al_pas(gir_objectiu)
			mode_abans = mode
		pivot.rotation.y = lerp_angle(pivot.rotation.y, gir_objectiu, 1.0 - exp(-SUAVITAT_GIR * delta))
		pivot.rotation.x = lerp_angle(pivot.rotation.x, inclinacio_objectiu, 1.0 - exp(-SUAVITAT_GIR * delta))


## Quan el jugador apareix en un altre lloc (porta, càrrega...), la càmera hi salta de cop
func centrar_de_cop():
	if pivot and jugador:
		pivot.global_position = jugador.global_position + offset_pivot
		pivot.rotation.y = gir_objectiu
		pivot.rotation.x = inclinacio_objectiu

func _input(event):
	if not current:
		return   # construint a casa hi ha una altra càmera activa
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_size = clamp(target_size - _pas_zoom(), _zoom_minim(), zoom_maxim())
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_size = clamp(target_size + _pas_zoom(), _zoom_minim(), zoom_maxim())
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			girant_amb_ratoli = event.pressed
			if not event.pressed and _amb_passos(_mode()):
				gir_objectiu = _ajustar_al_pas(gir_objectiu)
	elif event is InputEventMouseMotion and girant_amb_ratoli and not maqueta:
		gir_objectiu = _limitar(gir_objectiu - event.relative.x * SENSIBILITAT_GIR)

func _unhandled_input(event):
	if not current:
		return
	if maqueta and (event.is_action_pressed("girar_camera_esquerra") or event.is_action_pressed("girar_camera_dreta")):
		return   # a la maqueta la càmera no gira
	if event.is_action_pressed("girar_camera_esquerra"):
		gir_objectiu = _limitar(_ajustar_al_pas(gir_objectiu) - deg_to_rad(_pas()))
	elif event.is_action_pressed("girar_camera_dreta"):
		gir_objectiu = _limitar(_ajustar_al_pas(gir_objectiu) + deg_to_rad(_pas()))
	elif event.is_action_pressed("reset_camera"):
		gir_objectiu = deg_to_rad(GIR_MAQUETA) if maqueta else gir_inicial
		inclinacio_objectiu = deg_to_rad(_inclinacio_perspectiva()) if maqueta else inclinacio_inicial
	elif event.is_action_pressed("alternar_postprocessat") and postprocessat:
		# Es desa a GameState: en canviar d'escena (o de partida) es manté com el vas deixar
		GameState.postprocessat_actiu = not GameState.postprocessat_actiu
		postprocessat.visible = GameState.postprocessat_actiu

## Per als nivells (p. ex. una zona de plataformes): fixa el gir i la inclinació, en graus,
## respecte a la vista inicial. `null` deixa el valor com està.
func establir_vista(gir_graus = null, inclinacio_graus = null) -> void:
	if gir_graus != null:
		gir_objectiu = _limitar(gir_inicial + deg_to_rad(gir_graus))
	if inclinacio_graus != null:
		inclinacio_objectiu = _limitar_inclinacio(deg_to_rad(inclinacio_graus))

func _limitar_inclinacio(angle: float) -> float:
	return clampf(angle, deg_to_rad(INCLINACIO_MINIMA), deg_to_rad(INCLINACIO_MAXIMA))

## "casa", "barca", "passos" (a terra, per defecte) o "lliure" (a terra, amb l'opció)
func _mode() -> String:
	if GameState.dins_casa:
		return "casa"
	if jugador and "barca" in jugador and jugador.barca != null:
		return "barca"
	return "lliure" if SettingsManager.valor("camera_lliure") else "passos"

func _amb_passos(mode: String) -> bool:
	return mode in ["passos", "casa"]

func _pas() -> float:
	return PAS_GIR_TERRA if _mode() == "passos" else PAS_GIR

func _limitar(angle: float) -> float:
	if _mode() != "casa":
		return angle   # tota la volta
	return clampf(angle, gir_inicial - deg_to_rad(GIR_MAXIM), gir_inicial + deg_to_rad(GIR_MAXIM))

func _ajustar_al_pas(angle: float) -> float:
	if not _amb_passos(_mode()):
		return angle
	var pas := deg_to_rad(_pas())
	return gir_inicial + round((angle - gir_inicial) / pas) * pas

## Les ombres de núvols: un altre quad de pantalla completa, sempre actiu (els valors
## els posa Ambient). El soroll és Perlin, sense costures, i es repeteix.
func _crear_ombres_nuvols():
	ombres_nuvols = MeshInstance3D.new()
	ombres_nuvols.name = "OmbresNuvols"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	ombres_nuvols.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = preload("res://Shaders/ombres_nuvols.gdshader")
	# Després del postprocessat: aquest copia la pantalla d'abans de les transparències i
	# la torna a pintar a sobre (si les ombres anessin abans, les esborraria)
	material.render_priority = -90
	var soroll := FastNoiseLite.new()
	soroll.noise_type = FastNoiseLite.TYPE_PERLIN
	soroll.frequency = 0.02          # unes 5 taques per tessel·la (de mida_nuvols unitats)
	soroll.fractal_octaves = 3
	var textura := NoiseTexture2D.new()
	textura.width = 256
	textura.height = 256
	textura.seamless = true
	textura.noise = soroll
	material.set_shader_parameter("soroll", textura)
	ombres_nuvols.material_override = material
	ombres_nuvols.extra_cull_margin = 16384.0
	ombres_nuvols.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ombres_nuvols)
	# La boira pixelada (després de les ombres), amb el mateix soroll
	boira = MeshInstance3D.new()
	boira.name = "BoiraPixelada"
	boira.mesh = quad
	var mb := ShaderMaterial.new()
	mb.shader = preload("res://Shaders/boira_pixelada.gdshader")
	mb.render_priority = -85
	mb.set_shader_parameter("soroll", textura)
	boira.material_override = mb
	boira.extra_cull_margin = 16384.0
	boira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boira)

func _crear_postprocessat():
	postprocessat = MeshInstance3D.new()
	postprocessat.name = "Postprocessat"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	postprocessat.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = SHADER_POSTPROCESSAT
	material.render_priority = -100   # abans que la resta de coses transparents
	postprocessat.material_override = material
	postprocessat.extra_cull_margin = 16384.0
	postprocessat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	postprocessat.visible = GameState.postprocessat_actiu
	add_child(postprocessat)
	_aplicar_vores()
	SettingsManager.opcio_canviada.connect(_on_opcio_canviada)
	_aplicar_distancia_visio.call_deferred()   # (quan el cicle de dia i nit ja ha posat les seves)

func _on_opcio_canviada(clau: String, _valor):
	if clau == "postprocessat":
		postprocessat.visible = GameState.postprocessat_actiu
	elif clau == "vores":
		_aplicar_vores()
	elif clau == "desenfocament":
		_ajustar_desenfocament()
	elif clau == "vista":
		_aplicar_vista()
	elif clau == "distancia_visio":
		_aplicar_distancia_visio()

func _aplicar_vores():
	var material := postprocessat.material_override as ShaderMaterial
	material.set_shader_parameter("intensitat_vora", 0.75 if SettingsManager.valor("vores") else 0.0)
