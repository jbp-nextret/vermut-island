extends CanvasLayer
class_name HudJoc
## A dalt a l'esquerra, la vida en cors de pixel art (cada cor = 10 de vida, amb mitjos cors).
## A dalt a la dreta, el rellotge: l'hora i el dia de la setmana.

const VIDA_PER_COR := 10
const MIDA_COR := Vector2(18, 16)
const DIES := ["Dilluns", "Dimarts", "Dimecres", "Dijous", "Divendres", "Dissabte", "Diumenge"]

var mostrar_rellotge := true

var fila_cors: HBoxContainer
var cors: Array[TextureRect] = []
var rellotge: Label
var barra_mana: ProgressBar
var barra_xp: ProgressBar
var barra_energia: ProgressBar   # les hores que et queden abans de desmaiar-te (Descans)
var barra_esquiva: ProgressBar   # la recàrrega de l'esquiva (si es té l'habilitat)
var label_esquiva: Label
var barra_escut: ProgressBar     # la de l'Escut arcà (Q)
var label_escut: Label
var ple_energia: StyleBoxFlat
var label_nivell: Label
var label_son: Label   # descansat, cansat... (Descans)
var label_oxigen: Label
var label_xp_guanyada: Label
var cartell_nivell: Label
var xp_acumulada := 0
var tween_xp: Tween
var dia: Label

static var _textures := {}

func _ready():
	fila_cors = HBoxContainer.new()
	fila_cors.add_theme_constant_override("separation", 1)
	fila_cors.position = Vector2(10, 8)
	fila_cors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fila_cors)
	_crear_cors()

	# Mana (blau) i experiència (lila) a sota dels cors, amb el nivell al costat
	barra_mana = _barra(Vector2(10, 28), Vector2(180, 7), Color(0.35, 0.6, 1.0))
	barra_xp = _barra(Vector2(10, 38), Vector2(180, 5), Color(0.75, 0.5, 1.0))
	# Energia (groga): es buida mentre estàs despert; dormir l'omple
	barra_energia = _barra(Vector2(10, 47), Vector2(180, 6), Color(0.95, 0.82, 0.3))
	ple_energia = barra_energia.get_theme_stylebox("fill") as StyleBoxFlat
	barra_energia.max_value = 1.0
	barra_energia.step = 0.0
	barra_energia.mouse_filter = Control.MOUSE_FILTER_STOP
	# Unes marques on et cansaràs i on t'esgotaràs
	for hores in [Descans.HORES_CANSAT, Descans.HORES_ESGOTAT]:
		var marca := ColorRect.new()
		marca.color = Color(0, 0, 0, 0.6)
		marca.size = Vector2(1, 6)
		marca.position = Vector2(180.0 * (1.0 - hores / Descans.HORES_DESMAI), 0)
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barra_energia.add_child(marca)
	label_nivell = _label(13, Color(0.85, 0.75, 1.0))
	label_nivell.position = Vector2(196, 29)
	add_child(label_nivell)
	label_son = _label(13, Color.WHITE)
	label_son.position = Vector2(196, 43)
	# L'esquiva: una barreta curta que s'omple mentre es recarrega
	label_esquiva = Label.new()
	label_esquiva.text = "💨"
	label_esquiva.position = Vector2(8, 54)
	label_esquiva.add_theme_font_size_override("font_size", 11)
	add_child(label_esquiva)
	barra_esquiva = _barra(Vector2(26, 59), Vector2(60, 4), Color(0.7, 0.95, 1.0))
	barra_esquiva.max_value = 1.0
	barra_esquiva.step = 0.0
	label_escut = Label.new()
	label_escut.text = "💠"
	label_escut.position = Vector2(92, 54)
	label_escut.add_theme_font_size_override("font_size", 11)
	add_child(label_escut)
	barra_escut = _barra(Vector2(110, 59), Vector2(50, 4), Color(0.5, 0.75, 1.0))
	barra_escut.max_value = 1.0
	barra_escut.step = 0.0
	add_child(label_son)
	label_xp_guanyada = _label(12, Color(0.85, 0.7, 1.0))
	label_xp_guanyada.position = Vector2(240, 29)
	label_xp_guanyada.modulate.a = 0.0
	add_child(label_xp_guanyada)
	cartell_nivell = _label(30, Color(1.0, 0.85, 0.4))
	cartell_nivell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cartell_nivell.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cartell_nivell.offset_top = 90
	cartell_nivell.modulate.a = 0.0
	add_child(cartell_nivell)
	label_oxigen = _label(16, Color(0.75, 0.95, 1.0))
	label_oxigen.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label_oxigen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_oxigen.offset_left = -200
	label_oxigen.offset_right = 200
	label_oxigen.offset_top = 60
	label_oxigen.visible = false
	add_child(label_oxigen)
	Progressio.xp_guanyada.connect(_on_xp_guanyada)
	Progressio.nivell_pujat.connect(_on_nivell_pujat)

	rellotge = _label(18, Color(1, 0.95, 0.8))
	rellotge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(rellotge)
	rellotge.anchor_left = 1.0
	rellotge.anchor_right = 1.0
	rellotge.offset_left = -160
	rellotge.offset_right = -10
	rellotge.offset_top = 4
	dia = _label(11, Color(0.8, 0.88, 1.0))
	dia.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(dia)
	dia.anchor_left = 1.0
	dia.anchor_right = 1.0
	dia.offset_left = -260
	dia.offset_right = -10
	dia.offset_top = 26
	rellotge.visible = mostrar_rellotge
	dia.visible = mostrar_rellotge

	SalutJugador.vida_canviat.connect(_on_vida_canviat)
	_pintar_cors(SalutJugador.vida_actual)

var vida_anterior := -1

func _on_vida_canviat(actual, _maxima):
	if vida_anterior >= 0 and actual < vida_anterior:
		# Els cors tremolen quan et fan mal
		var t := create_tween()
		for x in [-3.0, 3.0, -2.0, 0.0]:
			t.tween_property(fila_cors, "position:x", 10 + x, 0.04)
	_pintar_cors(actual)

func _crear_cors():
	for c in cors:
		c.queue_free()
	cors.clear()
	for i in int(ceil(float(SalutJugador.vida_maxima) / VIDA_PER_COR)):
		var cor := TextureRect.new()
		cor.custom_minimum_size = MIDA_COR
		cor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cor.pivot_offset = MIDA_COR / 2.0
		cor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila_cors.add_child(cor)
		cors.append(cor)

func _pintar_cors(vida: int):
	# Si ha canviat la vida màxima (habilitat "Constitució"), hi ha més o menys cors
	if cors.size() != int(ceil(float(SalutJugador.vida_maxima) / VIDA_PER_COR)):
		_crear_cors()
	vida_anterior = vida
	for i in cors.size():
		var resta := vida - i * VIDA_PER_COR
		var tipus := "ple" if resta >= VIDA_PER_COR else ("mig" if resta >= VIDA_PER_COR / 2 else "buit")
		cors[i].texture = textura_cor(tipus)

func _barra(posicio: Vector2, mida: Vector2, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.position = posicio
	b.custom_minimum_size = mida
	b.size = mida
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fons := StyleBoxFlat.new()
	fons.bg_color = Color(0, 0, 0, 0.55)
	fons.set_corner_radius_all(2)
	var ple := StyleBoxFlat.new()
	ple.bg_color = color
	ple.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", fons)
	b.add_theme_stylebox_override("fill", ple)
	add_child(b)
	return b

## "+5 XP" al costat de la barra (les que arriben seguides se sumen)
func _on_xp_guanyada(quantitat: int, _motiu: String):
	xp_acumulada = xp_acumulada + quantitat if label_xp_guanyada.modulate.a > 0.05 else quantitat
	label_xp_guanyada.text = "+%d XP" % xp_acumulada
	if tween_xp:
		tween_xp.kill()
	label_xp_guanyada.modulate.a = 1.0
	tween_xp = create_tween()
	tween_xp.tween_interval(1.0)
	tween_xp.tween_property(label_xp_guanyada, "modulate:a", 0.0, 0.5)

func _on_nivell_pujat(nivell: int):
	cartell_nivell.text = "✨ Nivell %d! ✨\nTens %d %s d'habilitat (%s)" % [nivell, Progressio.punts, "punt" if Progressio.punts == 1 else "punts", SettingsManager.tecla_de("habilitats")]
	cartell_nivell.pivot_offset = cartell_nivell.size / 2.0
	cartell_nivell.scale = Vector2.ONE * 0.6
	var t := create_tween()
	t.tween_property(cartell_nivell, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(cartell_nivell, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.2)
	t.tween_property(cartell_nivell, "modulate:a", 0.0, 0.6)

func _process(_delta):
	var jugador := get_tree().get_first_node_in_group("player")
	# Bombolles d'oxigen quan és sota l'aigua (una per segon que li queda)
	if jugador and "oxigen" in jugador:
		var oxigen: float = jugador.oxigen
		label_oxigen.visible = oxigen < jugador.OXIGEN_MAXIM - 0.05
		if label_oxigen.visible:
			var bombolles := ceili(oxigen)
			label_oxigen.text = ("🫧".repeat(bombolles) if bombolles > 0 else "Sense aire!") + "\n" + ("No saps nedar: surt de l'aigua!" if jugador.submergit() else "")
			label_oxigen.modulate = Color(1, 0.5, 0.45) if bombolles <= 2 else Color.WHITE
	if jugador and "mana" in jugador:
		barra_mana.max_value = jugador.mana_max()
		barra_mana.value = jugador.mana
	barra_xp.max_value = Progressio.xp_per_nivell(Progressio.nivell)
	barra_xp.value = Progressio.xp
	label_nivell.text = "Nv %d" % Progressio.nivell + ("  🌟%d" % Progressio.punts if Progressio.punts > 0 else "")
	# Esquiva
	var te_esquiva := Progressio.te("dash") and jugador != null and "esquiva_recarrega" in jugador
	barra_esquiva.visible = te_esquiva
	label_esquiva.visible = te_esquiva
	var te_escut := Progressio.te("escut") and jugador != null and "escut" in jugador and jugador.escut != null
	barra_escut.visible = te_escut
	label_escut.visible = te_escut
	if te_escut:
		barra_escut.value = 1.0 - jugador.escut.recarrega / jugador.escut.recarrega_total()
		label_escut.modulate.a = 1.0 if jugador.escut.recarrega <= 0.0 else 0.45
	if te_esquiva:
		barra_esquiva.value = 1.0 - jugador.esquiva_recarrega / jugador.esquiva_recarrega_total()
		label_esquiva.modulate.a = 1.0 if jugador.esquiva_recarrega <= 0.0 else 0.45
	# Energia
	var despert := Descans.hores_despert()
	var energia := clampf(1.0 - despert / Descans.HORES_DESMAI, 0.0, 1.0)
	barra_energia.value = energia
	if despert >= Descans.HORES_ESGOTAT:
		ple_energia.bg_color = Color(0.95, 0.3, 0.25).lerp(Color(1, 0.6, 0.5), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))
	elif despert >= Descans.HORES_CANSAT:
		ple_energia.bg_color = Color(1.0, 0.6, 0.2)
	else:
		ple_energia.bg_color = Color(0.95, 0.82, 0.3)
	barra_energia.tooltip_text = "⚡ Energia: portes %d h despert.\nA les %d h estaràs cansat, a les %d h esgotat i a les %d h et desmaiaràs. Dormir l'omple." % [floori(despert), Descans.HORES_CANSAT, Descans.HORES_ESGOTAT, Descans.HORES_DESMAI]
	var son := Descans.estat()
	label_son.visible = not son.is_empty()
	if label_son.visible:
		var queden := Descans.hores_efecte()
		label_son.text = "%s %s%s" % [son.icona, son.nom, ("  %d h" % ceili(queden)) if queden > 0.0 else ""]
		label_son.modulate = Color(0.75, 1.0, 0.75) if son.nom == "Descansat" else Color(1.0, 0.7, 0.5)
		label_son.tooltip_text = son.text
		label_son.mouse_filter = Control.MOUSE_FILTER_STOP

	# Amb poca vida, l'últim cor batega
	var vida: int = SalutJugador.vida_actual
	var ultim := clampi(int(ceil(float(vida) / VIDA_PER_COR)) - 1, 0, cors.size() - 1)
	for i in cors.size():
		var s := 1.0
		if vida <= SalutJugador.vida_maxima * 0.25 and i == ultim:
			s = 1.0 + 0.15 * absf(sin(Time.get_ticks_msec() * 0.008))
		cors[i].scale = Vector2.ONE * s

	if mostrar_rellotge:
		var h: float = GestorTemps.hora_actual
		var icona := "🌙" if h < 6.0 or h >= 20.0 else ("🌅" if h < 9.0 else ("☀" if h < 18.0 else "🌇"))
		rellotge.text = "%s %02d:%02d" % [icona, int(h), int((h - int(h)) * 60)]
		var d: int = GestorTemps.dia_actual
		dia.text = "%s · Setmana %d · %s %s" % [DIES[posmod(d - 1, 7)], (d - 1) / 7 + 1, Meteorologia.icona(), Meteorologia.nom()]

## Cor de 9x8 en pixel art: "ple", "mig" o "buit"
static func textura_cor(tipus: String) -> ImageTexture:
	if _textures.has(tipus):
		return _textures[tipus]
	const DIBUIX := [
		".oo...oo.",
		"orro.orro",
		"orwrorrro",
		"orrrrrrro",
		".orrrrro.",
		"..orrro..",
		"...oro...",
		"....o....",
	]
	var vora := Color(0.18, 0.05, 0.08)
	var vermell := Color(0.9, 0.15, 0.2)
	var brillantor := Color(1, 0.75, 0.75)
	var buit := Color(0.25, 0.2, 0.25)
	var img := Image.create(9, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 9:
			var ch: String = DIBUIX[y][x]
			var col := Color(0, 0, 0, 0)
			if ch == "o":
				col = vora
			elif ch == "r" or ch == "w":
				var plena := tipus == "ple" or (tipus == "mig" and x <= 4)
				col = (brillantor if ch == "w" else vermell) if plena else buit
			img.set_pixel(x, y, col)
	_textures[tipus] = ImageTexture.create_from_image(img)
	return _textures[tipus]

func _label(mida: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", mida)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l
