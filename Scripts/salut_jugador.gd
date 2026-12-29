extends Node

signal vida_canviat(vida_actual, vida_maxima)
signal mort
## Després de cada cop que fa mal (per al feedback: empenta, parpelleig...). `origen` és
## d'on ve el cop (Vector3.INF si no se sap, com quan t'ofegues)
signal colpejat(quantitat: int, origen: Vector3)

var vida_maxima = 100
var vida_actual = 100

## Després d'un cop, uns instants sense rebre'n més (si no, 3 ratpenats et fonen)
const INVULNERABILITAT := 0.6
var invulnerable_fins := 0.0

func _ready():
	vida_actual = vida_maxima

func prendre_dany(quantitat: int, origen: Vector3 = Vector3.INF):
	var ara := Time.get_ticks_msec() / 1000.0
	if ara < invulnerable_fins:
		return
	invulnerable_fins = ara + INVULNERABILITAT
	# La criatura que et segueix (el cranc roig) pot aturar part del cop
	quantitat = maxi(1, roundi(quantitat * (1.0 - Criatures.bonus("defensa"))))
	# Pausa tàctica: si la criatura et protegeix aquest torn, reps la meitat
	if Tactica.protegint:
		quantitat = maxi(1, quantitat / 2)
	vida_actual -= quantitat
	if vida_actual <= 0:
		vida_actual = 0
	emit_signal("vida_canviat", vida_actual, vida_maxima)
	colpejat.emit(quantitat, origen)
	if vida_actual <= 0:
		emit_signal("mort")

func curar(quantitat: int):
	vida_actual = mini(vida_actual + quantitat, vida_maxima)
	emit_signal("vida_canviat", vida_actual, vida_maxima)

func restaurar_salut():
	vida_actual = vida_maxima
	emit_signal("vida_canviat", vida_actual, vida_maxima)
