extends Decal
class_name OmbresNuvols
## Ombres de núvols que passen pel terra, amb soroll Perlin (FastNoiseLite). És una
## calcomania (Decal) gran que projecta cap avall una textura negra amb l'alfa del soroll:
##   - es mou amb el vent (la direcció del WeatherManager)
##   - segueix el jugador a salts de mitja calcomania: la textura són 2 × 2 còpies del
##     mateix soroll sense costures, així els salts no es veuen
##   - només de dia (segons la llum del sol) i més fosques quan està ennuvolat
## Les calcomanies només funcionen amb Forward+ i Mobile (no amb Compatibility).
## Es pot desactivar a Opcions (Ombres de núvols).

const MIDA := 240.0            # costat de la calcomania (la textura es repeteix cada MIDA / 2)
const PX_TESSELLA := 256
const VELOCITAT := 1.1         # unitats per segon
const FOSCOR := 0.42           # com de fosca és l'ombra més densa

var jugador: Node3D
var llum: DirectionalLight3D
var ancoratge := Vector3.ZERO   # el centre, a salts de MIDA / 2
var desplacament := Vector2.ZERO

static func crear(p_jugador: Node3D, p_llum: DirectionalLight3D) -> OmbresNuvols:
	var o := OmbresNuvols.new()
	o.name = "OmbresNuvols"
	o.jugador = p_jugador
	o.llum = p_llum
	return o

func _ready():
	size = Vector3(MIDA, 60.0, MIDA)
	texture_albedo = _textura()
	albedo_mix = 1.0
	upper_fade = 0.05
	lower_fade = 0.05
	normal_fade = 0.0
	cull_mask = 1   # el terreny i el que hi ha a sobre (no la interfície 3D)
	if jugador:
		ancoratge = Vector3(jugador.global_position.x, 0, jugador.global_position.z)

func _process(delta):
	visible = SettingsManager.valor("ombres_nuvols")
	if not visible or jugador == null:
		return
	var temps_node := get_parent().get_node_or_null("WeatherManager")
	var vent: Vector2 = temps_node.direccio_vent if temps_node and "direccio_vent" in temps_node else Vector2(1, 0.3)
	if vent.length() < 0.01:
		vent = Vector2(1, 0.3)
	desplacament += vent.normalized() * VELOCITAT * delta
	desplacament.x = fposmod(desplacament.x, MIDA * 0.5)
	desplacament.y = fposmod(desplacament.y, MIDA * 0.5)
	# Que el jugador sempre quedi lluny de les vores
	var meitat := MIDA * 0.5
	var p := jugador.global_position
	while p.x - ancoratge.x > meitat * 0.5:
		ancoratge.x += meitat
	while ancoratge.x - p.x > meitat * 0.5:
		ancoratge.x -= meitat
	while p.z - ancoratge.z > meitat * 0.5:
		ancoratge.z += meitat
	while ancoratge.z - p.z > meitat * 0.5:
		ancoratge.z -= meitat
	global_position = Vector3(ancoratge.x + desplacament.x - meitat * 0.5, p.y + 10.0, ancoratge.z + desplacament.y - meitat * 0.5)
	# De dia, segons el sol
	var sol := 1.0
	if llum:
		sol = clampf(llum.light_energy if llum.visible else 0.0, 0.0, 1.0)
	modulate = Color(1, 1, 1, sol)

## 2 × 2 còpies d'un soroll sense costures, negre amb l'alfa dels núvols
func _textura() -> ImageTexture:
	var soroll := FastNoiseLite.new()
	soroll.noise_type = FastNoiseLite.TYPE_PERLIN
	soroll.seed = 7
	soroll.frequency = 0.012
	soroll.fractal_octaves = 3
	var base := soroll.get_seamless_image(PX_TESSELLA, PX_TESSELLA)
	var img := Image.create(PX_TESSELLA * 2, PX_TESSELLA * 2, false, Image.FORMAT_RGBA8)
	for y in PX_TESSELLA:
		for x in PX_TESSELLA:
			var n := base.get_pixel(x, y).r
			# Només les zones més denses fan ombra, amb la vora suau
			var a := smoothstep(0.52, 0.72, n) * FOSCOR
			var c := Color(0, 0, 0, a)
			img.set_pixel(x, y, c)
			img.set_pixel(x + PX_TESSELLA, y, c)
			img.set_pixel(x, y + PX_TESSELLA, c)
			img.set_pixel(x + PX_TESSELLA, y + PX_TESSELLA, c)
	return ImageTexture.create_from_image(img)
