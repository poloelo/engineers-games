extends Node3D
## Les câbles tirés dehors, et celui qu'on a dans la main. Tout est lu dans monde/cables.gd.

const Jeu := preload("res://monde/jeu.gd")
const Solides := preload("res://vue/solides.gd")

const RAYON_M := 0.009
const COTES := 6
const MAIN := Vector3(0.25, -0.3, -0.6)  # depuis les yeux
const BOUGE_M := 0.05

var jeu: Jeu
var camera: Camera3D
var _tenu := MeshInstance3D.new()
var _tenu_de := Vector3.INF
var _tenu_a := Vector3.INF


func _init(p_jeu: Jeu, p_camera: Camera3D) -> void:
	jeu = p_jeu
	camera = p_camera
	_tenu.material_override = Solides.fil()
	add_child(_tenu)


func _process(_delta: float) -> void:
	for c in jeu.cables.liste:
		if not c.noeud.has_meta("habille"):
			c.noeud.set_meta("habille", true)
			var m := MeshInstance3D.new()
			m.material_override = Solides.fil()
			c.noeud.add_child(m)
			m.mesh = _tube(c.points, c.noeud.global_transform.affine_inverse())
	_tenu.visible = not jeu.cables.en_main.is_empty()
	if not _tenu.visible:
		_tenu_de = Vector3.INF
		return
	var de := jeu.cables.prise_m(jeu.cables.en_main.machine, jeu.cables.en_main.prise)
	var a := jeu.reperer(camera.global_transform * MAIN)
	# Refait seulement quand la main a bougé, et posé sur elle : un recentrage du monde ne se voit pas.
	if de != _tenu_de or a.distance_to(_tenu_a) > BOUGE_M:
		_tenu_de = de
		_tenu_a = a
		_tenu.mesh = _tube(jeu.cables.trace(de, a), jeu.repere(a.x, a.y, a.z).affine_inverse())
	_tenu.global_transform = jeu.repere(_tenu_a.x, _tenu_a.y, _tenu_a.z)


## Un tube qui suit des points (est, nord, altitude), dans un repère donné.
func _tube(points: PackedVector3Array, repere: Transform3D) -> ArrayMesh:
	var ici := PackedVector3Array()
	for p in points:
		ici.append(repere * jeu.point(p.x, p.y, p.z))
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var rangs := PackedInt32Array()
	for i in ici.size():
		var le_long := (ici[mini(i + 1, ici.size() - 1)] - ici[maxi(i - 1, 0)]).normalized()
		var cote := le_long.cross(Vector3.UP if absf(le_long.y) < 0.9 else Vector3.RIGHT).normalized()
		var dessus := cote.cross(le_long)
		for k in COTES:
			var n := cote * cos(k * TAU / COTES) + dessus * sin(k * TAU / COTES)
			sommets.append(ici[i] + n * RAYON_M)
			normales.append(n)
			if i > 0:
				var a := (i - 1) * COTES + k
				var b := (i - 1) * COTES + (k + 1) % COTES
				rangs.append_array([a, a + COTES, b, b, a + COTES, b + COTES])
	var tout := []
	tout.resize(Mesh.ARRAY_MAX)
	tout[Mesh.ARRAY_VERTEX] = sommets
	tout[Mesh.ARRAY_NORMAL] = normales
	tout[Mesh.ARRAY_INDEX] = rangs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tout)
	return mesh
