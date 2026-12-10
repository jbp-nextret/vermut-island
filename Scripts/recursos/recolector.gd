extends Node3D
class_name Recolector
## Talar arbres i picar roques amb el ratolí: cal tenir a la mà (barra ràpida) la destral
## o el pic. En passar-hi per sobre surt "🪓 Talar" o "⛏ Picar" (o quina eina cal), i en
## clicar apareix l'eina màgica i hi dona un cop.
## (L'herba es talla amb l'espasa: ho fa CombatMagic.)

const ABAST := 2.8
const RECARREGA := 0.4
const COLOR_EINA := Color(0.75, 0.9, 1.0)

var mon: Node3D
var jugador: Node3D
var eines_actives: Array = []   # plantador, regador, llaurador: si n'hi ha cap d'activa, no fem res
var recurs_sota_ratoli: RecursNatural = null
var etiqueta: Label3D
var temps_des_del_cop := 99.0

func _ready():
	etiqueta = Label3D.new()
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.font_size = 40
	etiqueta.outline_size = 12
	etiqueta.pixel_size = 0.008
	etiqueta.top_level = true
	etiqueta.visible = false
	add_child(etiqueta)

func _process(delta):
	temps_des_del_cop += delta
	recurs_sota_ratoli = _recurs_sota_ratoli() if _pot_recollectar() else null
	etiqueta.visible = recurs_sota_ratoli != null and SettingsManager.valor("indicacions_eines")
	if recurs_sota_ratoli:
		var a_labast := _a_labast(recurs_sota_ratoli)
		var eina_ok := _te_eina(recurs_sota_ratoli)
		etiqueta.text = _eina_que_cal(recurs_sota_ratoli) if not eina_ok else (recurs_sota_ratoli.nom_accio() if a_labast else "Massa lluny")
		etiqueta.modulate = Color(1, 1, 1) if a_labast and eina_ok else Color(1, 0.6, 0.55)
		var caixa := recurs_sota_ratoli.caixa()
		# A l'alçada del cap del personatge, no a dalt de tot de l'arbre (que pot ser molt alt)
		var alcada := minf(caixa.end.y + 0.3, caixa.position.y + 2.2)
		etiqueta.global_position = Vector3(caixa.get_center().x, alcada, caixa.get_center().z)

## L'eina que cal a la mà per a aquest recurs
func _te_eina(recurs: RecursNatural) -> bool:
	return BarraRapida.accio_activa() == ("talar" if recurs.tipus == RecursNatural.Tipus.ARBRE else "picar")

func _eina_que_cal(recurs: RecursNatural) -> String:
	return "Cal la destral 🪓" if recurs.tipus == RecursNatural.Tipus.ARBRE else "Cal el pic ⛏️"

func _unhandled_input(event: InputEvent):
	if not event.is_action_pressed("accio_primaria"):
		return
	if recurs_sota_ratoli == null:
		_cop_a_laire()
		return
	if not _te_eina(recurs_sota_ratoli):
		if BarraRapida.accio_activa().is_empty():
			EventBus.avis.emit("%s (tria-la a la barra ràpida)" % _eina_que_cal(recurs_sota_ratoli))
		# Amb la destral o el pic sobre una cosa que en vol una altra (sovint l'herba, que
		# és per tot arreu i es talla amb l'espasa): el cop a l'aire igualment
		_cop_a_laire()
		return   # el clic segueix (p. ex. per atacar amb l'espasa)
	get_viewport().set_input_as_handled()   # no ataquem quan cliquem un arbre o una roca
	if not _a_labast(recurs_sota_ratoli):
		_cop_a_laire()   # massa lluny: el cop a l'aire, cap allà
		return
	if temps_des_del_cop < RECARREGA:
		return
	temps_des_del_cop = 0.0
	var recurs := recurs_sota_ratoli
	# El personatge s'hi gira i fa el gest; l'eina apareix al costat del recurs
	if jugador.has_method("encarar"):
		jugador.encarar(recurs.global_position, true, 1.6)
	var punt := CombatMagic.terra_sota(jugador, recurs.global_position) + Vector3.UP * 0.4
	var eina := "destral" if recurs.tipus == RecursNatural.Tipus.ARBRE else "pic"
	var durada := EinaMagica.invocar(mon, punt, eina, COLOR_EINA)
	get_tree().create_timer(durada).timeout.connect(func():
		if is_instance_valid(recurs):
			recurs.rebre_cop()
			if jugador.has_method("camera_shake"):
				jugador.camera_shake(0.05))

## Amb la destral o el pic a la mà i sense res a sota: el cop igualment (cap on hi ha el
## ratolí), amb una mica de pols, perquè l'eina sempre respongui
func _cop_a_laire():
	var accio := BarraRapida.accio_activa()
	if not accio in ["talar", "picar"] or not _pot_recollectar() or temps_des_del_cop < RECARREGA:
		return
	# (si hi ha una tanca sota el ratolí, la desmunta Tanques)
	if mon and "tanques" in mon and mon.tanques and mon.tanques.tanca_sota_ratoli != null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	get_viewport().set_input_as_handled()
	temps_des_del_cop = 0.0
	var ratoli := get_viewport().get_mouse_position()
	var origen := camera.project_ray_origin(ratoli)
	var dir := camera.project_ray_normal(ratoli)
	var cap := jugador.global_position
	if absf(dir.y) > 0.001:
		cap = origen + dir * ((jugador.global_position.y - origen.y) / dir.y)
	var pla := Vector3(cap.x - jugador.global_position.x, 0.0, cap.z - jugador.global_position.z)
	if pla.length() < 0.1:
		pla = Vector3(0, 0, 1)
	var punt := jugador.global_position + pla.normalized() * 1.1
	if jugador.has_method("encarar"):
		jugador.encarar(punt, true, 0.8)
	var terra := CombatMagic.terra_sota(jugador, punt)
	var durada := EinaMagica.invocar(mon, terra + Vector3.UP * 0.4, "destral" if accio == "talar" else "pic", COLOR_EINA)
	get_tree().create_timer(durada).timeout.connect(func():
		var efectes := jugador.get_node_or_null("EfectesJugador") as EfectesJugador
		if efectes:
			efectes.pols(terra, 5, Vector3.ZERO, 0.6))

func _pot_recollectar() -> bool:
	if not GameState.pot_atacar() or BarraRapida.mode_foc:
		return false
	for e in eines_actives:
		if e.actiu:
			return false
	return true

func _a_labast(recurs: RecursNatural) -> bool:
	var d := recurs.global_position - jugador.global_position
	d.y = 0
	return d.length() <= ABAST

## L'arbre o roca sota el ratolí (pel rectangle que ocupa a la pantalla)
func _recurs_sota_ratoli() -> RecursNatural:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var ratoli := get_viewport().get_mouse_position()
	var millor: RecursNatural = null
	var millor_distancia := INF
	for r in get_tree().get_nodes_in_group("recursos"):
		if not r.clicable():
			continue
		var caixa: AABB = r.caixa()
		var rect := Rect2()
		for i in 8:
			var p := camera.unproject_position(caixa.get_endpoint(i))
			rect = Rect2(p, Vector2.ZERO) if i == 0 else rect.expand(p)
		# Una mica més estret que la caixa (els sprites tenen marges transparents)
		rect = rect.grow_individual(-rect.size.x * 0.2, -rect.size.y * 0.1, -rect.size.x * 0.2, 0.0)
		if rect.has_point(ratoli):
			var d := ratoli.distance_to(rect.get_center())
			if d < millor_distancia:
				millor = r
				millor_distancia = d
	return millor
