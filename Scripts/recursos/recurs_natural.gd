extends Node3D
class_name RecursNatural
## Una cosa que es pot recol·lectar: un arbre (destral), una roca (pic) o herba (espasa).
## Va com a fill del node que es veu (el sprite de l'arbre, la roca...). Quan s'esgota,
## aquest node s'amaga i torna a sortir al cap d'uns dies. L'estat es desa amb el món.

signal esgotat(recurs: RecursNatural)

enum Tipus { ARBRE, ROCA, HERBA }

const PROBABILITAT_OLIVES := 0.6

@export var tipus: Tipus = Tipus.ARBRE
## Cops que cal donar-li
@export var cops := 3
## Què dona i quant
@export var objecte := "fusta"
@export var quantitat_min := 2
@export var quantitat_max := 4
## Dies que triga a tornar a sortir
@export var dies_per_tornar := 3
## Experiència en esgotar-lo (clau de Progressio.XP)
@export var motiu_xp := "talar"
## No torna a sortir si a aquesta distància hi ha cultius, terra llaurada o l'hort
@export var marge_conreu := 1.5
## Distància a què ocupa el terra: no s'hi pot plantar ni llaurar
@export var radi_ocupat := 0.8
## Creixement (arbres): 0 = brot, 1 = jove, 2 = adult. Cada etapa dura uns dies.
@export_range(0, 2) var etapa := 2
@export var dies_per_etapa := 2

const ESCALA_ETAPA := [0.35, 0.65, 1.0]
const ESTAT_ETAPA := ["brot", "jove", "adult"]
const MIDA_SOCA_JOVE := 0.65   # el model de cada etapa (arbres 3D)
const PROPORCIO_ETAPA := [0.34, 0.67, 1.0]   # de cops i de recursos que dona

## Creat pel regenerador de recursos: quan s'esgota desapareix (en surten de nous en un
## altre lloc) en lloc de tornar a sortir al mateix lloc
var dinamic := false
var dia_etapa := 0
## Si el sprite té el centre a una alçada sobre el terra (com els arbres), en fer-se més
## petit també ha de baixar; si no, els brots surarien. < 0: no cal (roques, escena)
var terra_y := 0.0
var alcada_adult := -1.0

const NOMS_ACCIO := {Tipus.ARBRE: "🪓 Talar", Tipus.ROCA: "⛏ Picar", Tipus.HERBA: "Tallar"}

var cops_rebuts := 0
var esgotat_dia := -1    # -1 = disponible
var escala_original := Vector3.ONE
var _dia_comprovat := -1

func _ready():
	add_to_group("recursos")
	if tipus == Tipus.HERBA:
		add_to_group("herba")
	escala_original = visual().scale
	_aplicar_mida()

func escala_actual() -> Vector3:
	return escala_original * ESCALA_ETAPA[etapa]

## L'alçada del node visual per a la mida actual
func alcada_actual() -> float:
	return terra_y + alcada_adult * ESCALA_ETAPA[etapa]

## Posa el visual a la mida (i l'alçada) de l'etapa, de cop o amb una animació
func _aplicar_mida(animat := false):
	var v := visual()
	# Els arbres 3D amb un model per etapa no s'encongeixen: es canvia el model
	if v.has_method("posar_estat") and v.posar_estat(ESTAT_ETAPA[etapa]):
		if alcada_adult >= 0.0:
			v.global_position.y = terra_y + alcada_adult
		if animat:
			v.scale = escala_original * 0.6
			v.create_tween().tween_property(v, "scale", escala_original, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			v.scale = escala_original
		return
	if not animat:
		v.scale = escala_actual()
		if alcada_adult >= 0.0:
			v.global_position.y = alcada_actual()
		return
	var t := v.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(v, "scale", escala_actual(), 0.6)
	if alcada_adult >= 0.0:
		t.tween_property(v, "global_position:y", alcada_actual(), 0.6)

## Cops que cal donar-li segons com és de gran
func cops_necessaris() -> int:
	return maxi(1, roundi(cops * PROPORCIO_ETAPA[etapa]))

func visual() -> Node3D:
	return get_parent() as Node3D

func disponible() -> bool:
	return esgotat_dia < 0

func nom_accio() -> String:
	return NOMS_ACCIO[tipus]

## Es pot clicar (els arbres i les roques; l'herba es talla amb l'espasa)
func clicable() -> bool:
	return tipus != Tipus.HERBA and disponible()

## La caixa que ocupa al món (per saber si el ratolí hi és a sobre)
func caixa() -> AABB:
	var resultat := AABB()
	var primer := true
	var malles := visual().find_children("*", "VisualInstance3D", true, false)
	if visual() is VisualInstance3D:
		malles.append(visual())
	for m in malles:
		if m is VisualInstance3D and m.is_visible_in_tree():
			var c: AABB = m.global_transform * m.get_aabb()
			resultat = c if primer else resultat.merge(c)
			primer = false
	return resultat

func rebre_cop() -> void:
	if not disponible():
		return
	cops_rebuts += 1
	_sacsejar()
	_estelles()
	if cops_rebuts >= cops_necessaris():
		_esgotar()

## L'espasa talla l'herba que queda dins de l'arc del tall
func rebre_tall(origen: Vector3, direccio: Vector3, abast: float, mig_angle: float) -> void:
	if tipus != Tipus.HERBA or not disponible():
		return
	var pla := global_position - origen
	pla.y = 0.0
	if pla.length() > abast:
		return
	if pla.length() > 0.4 and rad_to_deg(direccio.angle_to(pla.normalized())) > mig_angle:
		return
	rebre_cop()

func _esgotar():
	esgotat_dia = Descans.dia_natura()
	cops_rebuts = 0
	var quantitat := maxi(1, roundi(randi_range(quantitat_min, quantitat_max) * PROPORCIO_ETAPA[etapa]))
	var info := CatalegObjectes.info(objecte)
	if Inventari.afegir(objecte, quantitat):
		TextFlotant.mostrar(get_tree().current_scene, global_position + Vector3.UP * 1.2, "+%d %s" % [quantitat, info.icona], Color(1.0, 0.9, 0.6))
	# Les oliveres: a vegades en cauen olives (per marinar-les a la barrica)
	if tipus == Tipus.ARBRE and etapa >= 2 and randf() < PROBABILITAT_OLIVES:
		var olives := randi_range(1, 3)
		if Inventari.afegir("olives", olives):
			TextFlotant.mostrar(get_tree().current_scene, global_position + Vector3.UP * 1.6, "+%d 🫒" % olives, Color(0.75, 0.9, 0.5))
	Progressio.guanyar_xp(motiu_xp)
	esgotat.emit(self)
	# L'arbre cau, la roca s'esmicola, l'herba desapareix
	var v := visual()
	var t := v.create_tween()
	match tipus:
		Tipus.ARBRE:
			t.tween_property(v, "scale", Vector3(escala_original.x * 1.1, escala_original.y * 0.05, escala_original.z), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_:
			t.tween_property(v, "scale", escala_original * 0.05, 0.2)
	if te_soca() and etapa >= 1:   # els brots no deixen res; els joves, una soca petita
		t.tween_callback(_quedar_soca)
	elif dinamic:
		t.tween_callback(visual().queue_free)
	else:
		t.tween_callback(func(): _mostrar(false))
	GestorPartida.call_deferred("guardar_mundo")

## Els arbres 3D amb model de soca: en talar-los en queda la soca, i d'aquí torna a
## créixer un brot al cap d'uns dies (al mateix lloc)
func te_soca() -> bool:
	return tipus == Tipus.ARBRE and visual().has_method("posar_estat") and Arbre3D.te_model("soca")

func es_soca() -> bool:
	return not disponible() and te_soca() and etapa >= 1

func _quedar_soca():
	if disponible():
		return   # ja ha tornat a créixer (p. ex. si l'animació de caure s'havia aturat)
	var v := visual()
	v.posar_estat("soca")
	v.visible = true
	# La d'un arbre jove és més petita
	var mida := 1.0 if etapa >= ESCALA_ETAPA.size() - 1 else MIDA_SOCA_JOVE
	v.scale = escala_original * mida
	if alcada_adult >= 0.0:
		v.global_position.y = terra_y + maxf(alcada_adult, 0.0) * mida

func _process(_delta):
	var dia: int = Descans.dia_natura()
	# Creix: brot → jove → adult
	if disponible() and etapa < 2 and dia >= dia_etapa + dies_per_etapa:
		etapa += 1
		dia_etapa = dia
		_aplicar_mida(true)
	if disponible() or dia < esgotat_dia + dies_per_tornar or dia == _dia_comprovat:
		return
	_dia_comprovat = dia
	# Si mentrestant hi han plantat o llaurat a prop, no torna (ho prova l'endemà)
	if conreu_a_prop():
		return
	reapareixer()

## Hi ha cultius, terra llaurada o l'hort massa a prop?
func conreu_a_prop() -> bool:
	var mon := get_tree().current_scene
	return mon != null and mon.has_method("zona_de_conreu_a_prop") and mon.zona_de_conreu_a_prop(global_position, marge_conreu)

## L'amaga sense donar res (quan és en un lloc on ara es conrea)
func retirar():
	esgotat_dia = Descans.dia_natura()
	cops_rebuts = 0
	_mostrar(false)

## Ocupa el terra en aquest punt? (per no plantar-hi ni llaurar-hi a sobre)
func ocupa(punt: Vector3) -> bool:
	return (disponible() or es_soca()) and Vector2(punt.x - global_position.x, punt.z - global_position.z).length() < radi_ocupat

func reapareixer():
	esgotat_dia = -1
	# De la soca (o d'on hi havia el brot) en surt un brot, que tornarà a créixer
	if te_soca():
		etapa = 0
		dia_etapa = Descans.dia_natura()
		_mostrar(true)
		_aplicar_mida(true)
		return
	_mostrar(true)
	var v := visual()
	v.scale = escala_actual() * 0.2
	v.create_tween().tween_property(v, "scale", escala_actual(), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Amaga o mostra el recurs (i desactiva les col·lisions, si en té)
func _mostrar(visible_ara: bool):
	var v := visual()
	v.visible = visible_ara
	if visible_ara:
		v.scale = escala_actual()
	for forma in v.find_children("*", "CollisionShape3D", true, false):
		forma.set_deferred("disabled", not visible_ara)

func _sacsejar():
	var v := visual()
	var pos := v.position
	var t := v.create_tween()
	for x in [0.12, -0.1, 0.06, 0.0]:
		t.tween_property(v, "position:x", pos.x + x, 0.04)

func _estelles():
	var color: Color = {Tipus.ARBRE: Color(0.55, 0.38, 0.2), Tipus.ROCA: Color(0.6, 0.6, 0.62), Tipus.HERBA: Color(0.4, 0.8, 0.3)}[tipus]
	var p := GPUParticles3D.new()
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3.UP
	mat.spread = 70.0
	mat.initial_velocity_min = 1.5
	mat.initial_velocity_max = 3.0
	mat.gravity = Vector3(0, -10, 0)
	mat.color = color
	p.process_material = mat
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.draw_pass_1 = q
	p.amount = 10
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	get_tree().current_scene.add_child(p)
	p.global_position = global_position + Vector3.UP * (0.8 if tipus == Tipus.ARBRE else 0.3)
	p.emitting = true
	p.finished.connect(p.queue_free)

# ─────────────── Desar / carregar

## { camí del node respecte al món: dia en què es va esgotar }
static func estats(mon: Node) -> Dictionary:
	var d := {}
	for r in mon.get_tree().get_nodes_in_group("recursos"):
		if not r.disponible() and not r.dinamic:   # els dinàmics els desa el regenerador
			d[str(mon.get_path_to(r))] = {"dia": r.esgotat_dia, "soca": r.es_soca()}
	return d

static func restaurar(mon: Node, d: Dictionary) -> void:
	for cami in d:
		var r := mon.get_node_or_null(NodePath(cami)) as RecursNatural
		if r:
			# (les partides antigues només hi tenien el dia)
			var v = d[cami]
			r.esgotat_dia = int(v.dia) if v is Dictionary else int(v)
			if r.te_soca() and (not v is Dictionary or v.get("soca", true)):
				r._quedar_soca()
			else:
				r._mostrar(false)
