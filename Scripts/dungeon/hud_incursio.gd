extends CanvasLayer
class_name HudIncursio
## El HUD de la dungeon: l'objectiu de la sala (i el temps que queda), la barra
## d'experiència i el nivell d'incursió, el botí que portes i la vida del cap final.

var objectiu: Label
var barra_xp: ProgressBar
var nivell: Label
var boti: Label
var barra_boss: ProgressBar
var nom_boss: Label
var boss: EnemicDungeon

func _ready():
	layer = 5
	objectiu = Label.new()
	objectiu.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objectiu.position = Vector2(-300, 52)
	objectiu.size = Vector2(600, 30)
	objectiu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objectiu.add_theme_font_size_override("font_size", 20)
	objectiu.add_theme_color_override("font_outline_color", Color.BLACK)
	objectiu.add_theme_constant_override("outline_size", 8)
	add_child(objectiu)
	barra_xp = ProgressBar.new()
	barra_xp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	barra_xp.position = Vector2(-160, 84)
	barra_xp.size = Vector2(320, 8)
	barra_xp.show_percentage = false
	var fons := StyleBoxFlat.new()
	fons.bg_color = Color(0, 0, 0, 0.5)
	var ple := StyleBoxFlat.new()
	ple.bg_color = Color(0.5, 0.85, 1.0)
	barra_xp.add_theme_stylebox_override("background", fons)
	barra_xp.add_theme_stylebox_override("fill", ple)
	add_child(barra_xp)
	nivell = Label.new()
	nivell.set_anchors_preset(Control.PRESET_CENTER_TOP)
	nivell.position = Vector2(168, 76)
	nivell.add_theme_font_size_override("font_size", 14)
	nivell.add_theme_color_override("font_outline_color", Color.BLACK)
	nivell.add_theme_constant_override("outline_size", 6)
	add_child(nivell)
	boti = Label.new()
	boti.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	boti.position = Vector2(-260, 56)
	boti.size = Vector2(250, 60)
	boti.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boti.add_theme_font_size_override("font_size", 14)
	boti.add_theme_color_override("font_outline_color", Color.BLACK)
	boti.add_theme_constant_override("outline_size", 6)
	add_child(boti)
	nom_boss = Label.new()
	nom_boss.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	nom_boss.position = Vector2(-250, -128)
	nom_boss.size = Vector2(500, 24)
	nom_boss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom_boss.text = "👑 Guardià de les ruïnes"
	nom_boss.add_theme_font_size_override("font_size", 16)
	nom_boss.add_theme_color_override("font_outline_color", Color.BLACK)
	nom_boss.add_theme_constant_override("outline_size", 6)
	add_child(nom_boss)
	barra_boss = ProgressBar.new()
	barra_boss.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	barra_boss.position = Vector2(-250, -104)
	barra_boss.size = Vector2(500, 12)
	barra_boss.show_percentage = false
	var ple_b := StyleBoxFlat.new()
	ple_b.bg_color = Color(0.85, 0.25, 0.4)
	barra_boss.add_theme_stylebox_override("background", fons)
	barra_boss.add_theme_stylebox_override("fill", ple_b)
	add_child(barra_boss)
	Incursio.boti_canviat.connect(_actualitzar_boti)
	_actualitzar_boti()

func _process(_delta):
	barra_xp.max_value = Incursio.xp_per_nivell(Incursio.nivell)
	barra_xp.value = Incursio.xp
	nivell.text = "Nv %d" % Incursio.nivell
	var hi_ha_boss := is_instance_valid(boss) and boss.vida > 0
	barra_boss.visible = hi_ha_boss
	nom_boss.visible = hi_ha_boss
	if hi_ha_boss:
		barra_boss.max_value = boss.vida_maxima
		barra_boss.value = boss.vida

func posar_objectiu(text: String):
	objectiu.text = text

func _actualitzar_boti():
	var t := Incursio._text_boti()
	boti.text = ("🎒 " + t) if not t.is_empty() else ""
