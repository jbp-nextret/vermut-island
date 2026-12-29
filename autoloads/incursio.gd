extends Node
## Les incursions a les dungeons de sota les ruïnes (combat estil Vampire Survivors):
##   - En entrar es desa la partida. Dins, el rellotge no corre i no es toca res que es
##     desi (inventari, experiència...): el botí i les millores són d'aquesta incursió.
##   - Si mors, tornes a la partida tal com era abans d'entrar (no et quedes res).
##   - Si en surts (per l'escala de l'entrada o en acabar), et quedes el botí.
##   - Recollint gemmes puges de nivell d'incursió i tries 1 de 3 millores temporals,
##     que se sumen a les habilitats (Progressio.valor les hi suma) mentre ets a dins.

signal xp_canviada(xp: int, cal: int, nivell: int)
signal millora_triada(id: String)
signal boti_canviat

const ESCENA := "res://Scenes/Dungeon.tscn"
const ESCENA_MON := "res://Scenes/World.tscn"

## Les millores que poden sortir: id -> [nom, icona, descripció, quant suma, màxim de cops]
## (els id que coincideixen amb habilitats se sumen a Progressio.valor)
const MILLORES := {
	"dany_espasa":   ["Fil esmolat", "⚔", "+25 % de mal amb l'espasa", 0.25, 5],
	"dany_foc":      ["Brasa viva", "🔥", "+30 % de mal amb la bola de foc", 0.3, 5],
	"recarrega_foc": ["Foc àgil", "✴", "Les boles de foc es recarreguen un 15 % més de pressa", 0.15, 3],
	"velocitat":     ["Pas lleuger", "👟", "+10 % de velocitat", 0.1, 4],
	"dash":          ["Boira ràpida", "💨", "L'esquiva es recarrega 0,25 s abans (i si no la tens, la tens)", 0.25, 3],
	"vida":          ["Cor robust", "❤", "+20 de vida màxima i et cura", 20.0, 5],
	"iman":          ["Mà d'imant", "🧲", "Atraus les gemmes des de més lluny", 1.5, 3],
	"mana_max":      ["Pou arcà", "🔮", "+25 de mana màxim", 25.0, 3],
	"escut":         ["Esfera arcana", "💠", "Q: l'escut arcà dura 1 s més (i si no el tens, el tens)", 1.0, 2],
	"cura":          ["Glop de vermut", "🍷", "Recuperes 40 de vida", 40.0, 99],
}

var activa := false
var nivell := 1
var xp := 0
var millores := {}          # id -> cops triada
var boti := {}              # objecte -> quantitat (diners: "diners")
var profunditat := 0        # 0 = la illeta més fàcil
var bioma := "prat"
var punt_tornada := Vector3.ZERO
var _vida_maxima_original := 100
var _temps_pausat_abans := false

## Entra a la dungeon de sota una ruïna
func entrar(ruina: Node3D, p_profunditat: int, p_bioma: String, tornada: Vector3):
	if activa:
		return
	GestorPartida.guardar_partida()   # el punt de restauració
	activa = true
	nivell = 1
	xp = 0
	millores.clear()
	boti.clear()
	profunditat = p_profunditat
	bioma = p_bioma
	punt_tornada = tornada
	_vida_maxima_original = SalutJugador.vida_maxima
	_temps_pausat_abans = GestorTemps.pausat
	GestorTemps.pausat = true
	BarraRapida.desactivar()
	get_tree().change_scene_to_file(ESCENA)

## Surts viu: et quedes el botí
func sortir():
	if not activa:
		return
	for id in boti:
		if id == "diners":
			Inventari.afegir_diners(int(boti[id]))
		else:
			Inventari.afegir(id, int(boti[id]))
	var resum := _text_boti()
	_acabar()
	if not resum.is_empty():
		EventBus.avis.emit("Has tornat de la dungeon amb: " + resum)
	GestorPartida.guardar_partida()

## Mors: la partida torna a com era abans d'entrar (no s'havia desat res de dins)
func morir():
	if not activa:
		return
	_acabar()
	EventBus.avis.emit("Has caigut a la dungeon. Tot torna a ser com abans d'entrar.")

## Si es deixa la dungeon d'una altra manera (p. ex. sortint al menú): sense botí i sense
## canviar d'escena, només que no quedi res a mitges
func abandonar():
	activa = false
	millores.clear()
	SalutJugador.vida_maxima = _vida_maxima_original
	SalutJugador.restaurar_salut()
	GestorTemps.pausat = _temps_pausat_abans

func _acabar():
	activa = false
	millores.clear()
	SalutJugador.vida_maxima = _vida_maxima_original
	SalutJugador.restaurar_salut()
	GestorTemps.pausat = _temps_pausat_abans
	EventBus.request_player_spawn(punt_tornada)
	get_tree().change_scene_to_file.call_deferred(ESCENA_MON)

# ─────────────── Experiència i millores

func xp_per_nivell(n: int) -> int:
	return 4 + n * 3

func afegir_xp(quantitat: int):
	xp += quantitat
	while xp >= xp_per_nivell(nivell):
		xp -= xp_per_nivell(nivell)
		nivell += 1
		_oferir_millores()
	xp_canviada.emit(xp, xp_per_nivell(nivell), nivell)

func _oferir_millores():
	var opcions := []
	for id in MILLORES:
		if int(millores.get(id, 0)) < int(MILLORES[id][4]):
			opcions.append(id)
	opcions.shuffle()
	MenuMillores.obrir(get_tree(), opcions.slice(0, 3))

func triar(id: String):
	millores[id] = int(millores.get(id, 0)) + 1
	var m: Array = MILLORES[id]
	match id:
		"vida":
			SalutJugador.vida_maxima += int(m[3])
			SalutJugador.curar(int(m[3]))
		"cura":
			SalutJugador.curar(int(m[3]))
	# En pujar de nivell, uns segons d'immunitat (mentre tries, hi ha enemics a sobre)
	var j := get_tree().get_first_node_in_group("player") as Node3D
	if j:
		ObjecteDungeon.protegir(j, ObjecteDungeon.IMMUNITAT_NIVELL)
	millora_triada.emit(id)

## El que suma una millora (Progressio.valor ho afegeix a l'habilitat del mateix nom)
func bonus(id: String) -> float:
	if not activa or not MILLORES.has(id):
		return 0.0
	return float(MILLORES[id][3]) * int(millores.get(id, 0))

## Si una millora dona una habilitat que no tens (l'esquiva)
func dona(id: String) -> bool:
	return activa and int(millores.get(id, 0)) > 0

# ─────────────── Botí

func afegir_boti(id: String, quantitat: int):
	boti[id] = int(boti.get(id, 0)) + quantitat
	boti_canviat.emit()

func _text_boti() -> String:
	var parts := []
	for id in boti:
		if id == "diners":
			parts.append("%d 🪙" % int(boti[id]))
		else:
			var info := CatalegObjectes.info(id)
			parts.append("%s %s ×%d" % [info.icona, info.nom, int(boti[id])])
	return ", ".join(parts)
