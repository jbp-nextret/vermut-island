extends RefCounted
class_name VistaMaqueta
## La "vista maqueta" (opció de càmera, com el mod 3D de l'Stardew Valley): perspectiva
## suau, càmera alta (uns 50°) i el desenfocament de dalt i de baix. Amb la càmera tan
## inclinada, els sprites que només giren en vertical (billboard Y) es veurien aixafats,
## així que passen a mirar la càmera del tot:
##   - Sprite3D / AnimatedSprite3D amb billboard Y → billboard sencer, pujant una mica el
##     dibuix (offset) perquè els peus continuïn on toquen a terra
##   - materials estàndard amb billboard Y → billboard sencer
##   - els shaders de vegetació i cultius ho fan amb el global `vista_maqueta`
## Tot es desfà en tornar a la vista normal.

static var activa := false

static func aplicar(arbre: SceneTree, actiu: bool, inclinacio_graus: float) -> void:
	activa = actiu
	RenderingServer.global_shader_parameter_set("vista_maqueta", 1.0 if actiu else 0.0)
	_recorrer(arbre.root, actiu, inclinacio_graus)

## Per als nodes que es creen mentre la vista és activa (enemics, criatures...)
static func node_nou(node: Node, inclinacio_graus: float) -> void:
	if activa:
		# (diferit: els scripts sovint configuren el billboard al _ready)
		(func():
			if is_instance_valid(node):
				_un(node, true, inclinacio_graus)).call_deferred()

static func _recorrer(node: Node, actiu: bool, inclinacio_graus: float) -> void:
	_un(node, actiu, inclinacio_graus)
	for fill in node.get_children():
		_recorrer(fill, actiu, inclinacio_graus)

static func _un(node: Node, actiu: bool, inclinacio_graus: float) -> void:
	if node is SpriteBase3D:
		var s := node as SpriteBase3D
		if actiu and s.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y and not s.has_meta("maqueta_offset"):
			s.set_meta("maqueta_offset", s.offset)
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			# Billboard sencer: el sprite s'inclina cap enrere des del seu origen i la part
			# de sota l'origen baixaria a la pantalla. El pugem el que caldria.
			var aabb := s.get_aabb()
			var sota := maxf(0.0, -aabb.position.y)
			var pujar := sota * (1.0 - cos(deg_to_rad(absf(inclinacio_graus))))
			# (en píxels sencers: amb mig píxel, les vores de les capes del personatge no
			# quadraven i es veien ratlles entre elles)
			s.offset.y += roundf(pujar / maxf(s.pixel_size, 0.0001))
		elif not actiu and s.has_meta("maqueta_offset"):
			s.offset = s.get_meta("maqueta_offset")
			s.remove_meta("maqueta_offset")
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	if node is GeometryInstance3D:
		var g := node as GeometryInstance3D
		_material(g.material_override, actiu)
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				_material(mi.get_surface_override_material(i), actiu)
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					_material(mi.mesh.surface_get_material(i), actiu)

static func _material(m: Material, actiu: bool) -> void:
	var b := m as BaseMaterial3D
	if b == null:
		return
	if actiu and b.billboard_mode == BaseMaterial3D.BILLBOARD_FIXED_Y:
		b.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		b.set_meta("maqueta", true)
	elif not actiu and b.has_meta("maqueta"):
		b.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		b.remove_meta("maqueta")
