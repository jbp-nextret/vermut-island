extends CanvasLayer
class_name MenuMillores
## En pujar de nivell a la dungeon: atura el joc i tries 1 de 3 millores (tecles 1-3 o
## clic). Si en surten diverses seguides, es van obrint una darrere l'altra.

static var cua: Array = []   # llistes d'opcions pendents
static var obert: MenuMillores

var opcions: Array = []

static func obrir(arbre: SceneTree, p_opcions: Array):
	if p_opcions.is_empty():
		return
	if is_instance_valid(obert):
		cua.append(p_opcions)
		return
	var m := MenuMillores.new()
	m.opcions = p_opcions
	obert = m
	arbre.root.add_child(m)

func _ready():
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var fons := ColorRect.new()
	fons.color = Color(0.05, 0.02, 0.1, 0.6)
	fons.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fons)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	centre.add_child(v)
	var titol := Label.new()
	titol.text = "✨ Nivell %d! Tria una millora" % Incursio.nivell
	titol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titol.add_theme_font_size_override("font_size", 28)
	titol.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	titol.add_theme_color_override("font_outline_color", Color.BLACK)
	titol.add_theme_constant_override("outline_size", 8)
	v.add_child(titol)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(fila)
	for i in opcions.size():
		fila.add_child(_targeta(i, opcions[i]))

func _targeta(i: int, id: String) -> Button:
	var m: Array = Incursio.MILLORES[id]
	var b := Button.new()
	b.custom_minimum_size = Vector2(210, 230)
	b.theme = EstilMenus.tema()
	var cops := int(Incursio.millores.get(id, 0))
	b.text = "%s\n\n%s%s\n\n%s\n\n[%d]" % [m[1], m[0], ("  (%d)" % (cops + 1)) if cops > 0 else "", m[2], i + 1]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(func(): _triar(id))
	return b

func _input(event: InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.physical_keycode - KEY_1
		if n >= 0 and n < opcions.size():
			get_viewport().set_input_as_handled()
			_triar(opcions[n])

func _triar(id: String):
	Incursio.triar(id)
	get_tree().paused = false
	obert = null
	queue_free()
	if not cua.is_empty():
		var seguent: Array = cua.pop_front()
		MenuMillores.obrir(get_tree(), seguent)
