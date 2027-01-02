extends RefCounted
## Des volumes simples et leurs matières, pour dessiner des pièces de machine.
## Les boîtes, les rondins et les boules partagent un mesh d'un mètre, mis à l'échelle.

const BOIS := Color(0.5, 0.35, 0.2)
const CUIVRE := Color(0.85, 0.45, 0.25)

static var _matieres := {}
static var _boite: BoxMesh
static var _boule: SphereMesh
static var _rondins := {}


# --- Matières ---

static func neuve(couleur: Color, sans_ombre := false, metal := 0.0, rugueux := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.metallic = metal
	m.roughness = rugueux
	if sans_ombre:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if couleur.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _une(nom: String, couleur: Color, metal := 0.0, rugueux := 0.6) -> StandardMaterial3D:
	if not _matieres.has(nom):
		_matieres[nom] = neuve(couleur, false, metal, rugueux)
	return _matieres[nom]


static func fonte() -> Material:
	return _une("fonte", Color(0.27, 0.29, 0.32), 0.3, 0.5)


static func acier() -> Material:
	return _une("acier", Color(0.72, 0.75, 0.79), 0.4, 0.35)


static func laiton() -> Material:
	return _une("laiton", Color(0.86, 0.68, 0.32), 0.4, 0.38)


static func cuivre() -> Material:
	return _une("cuivre", CUIVRE, 0.35, 0.4)


static func bois() -> Material:
	return _une("bois", BOIS, 0.0, 0.85)


static func bois_clair() -> Material:
	return _une("bois_clair", BOIS.lightened(0.25), 0.0, 0.85)


static func rouge() -> Material:
	return _une("rouge", Color(0.8, 0.17, 0.1), 0.0, 0.4)


static func noir() -> Material:
	return _une("noir", Color(0.06, 0.06, 0.07), 0.0, 0.7)


static func papier() -> Material:
	return _une("papier", Color(0.93, 0.92, 0.87), 0.0, 0.9)


static func pierre() -> Material:
	return _une("pierre", Color(0.55, 0.55, 0.57), 0.0, 0.95)


static func chanvre() -> Material:
	return _une("chanvre", Color(0.76, 0.66, 0.45), 0.0, 0.95)


static func cuir() -> Material:
	var m := _une("cuir", Color(0.33, 0.2, 0.12), 0.0, 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func lame() -> Material:
	var m := _une("lame", Color(0.6, 0.66, 0.78), 0.4, 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func fil() -> Material:
	return _une("fil", Color(0.3, 0.75, 0.42), 0.0, 0.5)


static func bleu() -> Material:
	return _une("bleu", Color(0.35, 0.65, 0.95), 0.0, 0.4)


static func verre() -> Material:
	return _une("verre", Color(0.8, 0.93, 1.0, 0.16), 0.0, 0.08)


static func eau() -> Material:
	return _une("eau", Color(0.25, 0.58, 0.95, 0.62), 0.0, 0.1)


## Du cuivre dont chaque point a sa couleur.
static func cuivre_peint() -> Material:
	var m := _une("cuivre_peint", Color.WHITE, 0.3, 0.45)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func lisse(couleur: Color) -> Material:
	var nom := "lisse" + couleur.to_html()
	if not _matieres.has(nom):
		_matieres[nom] = neuve(couleur, true)
	return _matieres[nom]


# --- Volumes ---

static func _montrer(parent: Node3D, mesh: Mesh, matiere: Material, place := Transform3D()) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = matiere
	m.transform = place
	parent.add_child(m)
	return m


static func boite(parent: Node3D, taille: Vector3, matiere: Material, ou := Vector3.ZERO, tour := Basis()) -> MeshInstance3D:
	if _boite == null:
		_boite = BoxMesh.new()
	var m := _montrer(parent, _boite, matiere, Transform3D(tour.scaled_local(taille), ou))
	m.set_meta("taille", taille)
	return m


static func boule(parent: Node3D, rayon: float, matiere: Material, ou := Vector3.ZERO) -> MeshInstance3D:
	if _boule == null:
		_boule = SphereMesh.new()
		_boule.radius = 1.0
		_boule.height = 2.0
		_boule.radial_segments = 24
		_boule.rings = 12
	return _montrer(parent, _boule, matiere, Transform3D(Basis().scaled(Vector3.ONE * rayon), ou))


## Un cylindre debout. rayon_haut : un cône.
static func rondin(parent: Node3D, rayon: float, long: float, matiere: Material, ou := Vector3.ZERO, tour := Basis(), rayon_haut := -1.0) -> MeshInstance3D:
	var part := 1.0 if rayon_haut < 0.0 else snappedf(rayon_haut / rayon, 0.01)
	if not _rondins.has(part):
		var c := CylinderMesh.new()
		c.bottom_radius = 1.0
		c.top_radius = part
		c.height = 1.0
		c.radial_segments = 32
		c.rings = 0
		_rondins[part] = c
	return _montrer(parent, _rondins[part], matiere, Transform3D(tour.scaled_local(Vector3(rayon, long, rayon)), ou))


## Étire une boîte d'un point à l'autre. Elle garde sa section.
static func entre(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var trajet := b - a
	m.visible = trajet.length() > 0.001
	if m.visible:
		var taille: Vector3 = m.get_meta("taille")
		var cote := Vector3.BACK if absf(trajet.normalized().z) < 0.9 else Vector3.UP
		m.transform = Transform3D(Basis.looking_at(trajet.normalized(), cote).scaled_local(Vector3(taille.x, taille.y, trajet.length())), 0.5 * (a + b))


static func tuyau(parent: Node3D, points: PackedVector3Array, rayon: float, matiere: Material) -> void:
	for i in points.size() - 1:
		var trajet := points[i + 1] - points[i]
		if trajet.length() < 0.001:
			continue
		var tour := Basis(Quaternion(Vector3.UP, trajet.normalized())) if trajet.normalized().y > -0.999 else Basis(Vector3.RIGHT, PI)
		rondin(parent, rayon, trajet.length(), matiere, 0.5 * (points[i] + points[i + 1]), tour)
		if i > 0:
			boule(parent, rayon * 1.15, matiere, points[i])


static func cercle(rayon: float, nb: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in nb:
		points.append(Vector2.from_angle(i * TAU / nb) * rayon)
	return points


static func _pan(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for p: Vector3 in [a, c, b, a, d, c]:
		st.set_normal(n)
		st.add_vertex(p)


## Un contour dans le sens direct, percé d'un rond au milieu, épais de z0 à z1.
static func couronne(parent: Node3D, contour: PackedVector2Array, trou: float, z0: float, z1: float, matiere: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		var c := a.normalized() * minf(trou, a.length())
		var d := b.normalized() * minf(trou, b.length())
		_pan(st, _v(c, z1), _v(a, z1), _v(b, z1), _v(d, z1), Vector3.BACK)
		_pan(st, _v(c, z0), _v(d, z0), _v(b, z0), _v(a, z0), Vector3.FORWARD)
		var n := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized()
		_pan(st, _v(a, z0), _v(b, z0), _v(b, z1), _v(a, z1), n)
		_pan(st, _v(d, z0), _v(c, z0), _v(c, z1), _v(d, z1), -_v(c, 0.0).normalized())
	return _montrer(parent, st.commit(), matiere)


static func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Des contours pleins, tous de la même épaisseur.
static func plaques(contours: Array[PackedVector2Array], z0: float, z1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for contour in contours:
		if Geometry2D.is_polygon_clockwise(contour):
			contour = contour.duplicate()
			contour.reverse()
		var coins := Geometry2D.triangulate_polygon(contour)
		for i in range(0, coins.size(), 3):
			var t := [contour[coins[i]], contour[coins[i + 1]], contour[coins[i + 2]]]
			if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
				t.reverse()
			for k: int in [0, 2, 1]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(_v(t[k], z1))
			for k: int in [0, 1, 2]:
				st.set_normal(Vector3.FORWARD)
				st.add_vertex(_v(t[k], z0))
		for i in contour.size():
			var a := contour[i]
			var b := contour[(i + 1) % contour.size()]
			_pan(st, _v(a, z0), _v(b, z0), _v(b, z1), _v(a, z1), Vector3(b.y - a.y, a.x - b.x, 0.0).normalized())
	return st.commit()


static func barreau(a: Vector2, b: Vector2, demi: float) -> PackedVector2Array:
	var n := (b - a).normalized().orthogonal() * demi
	return PackedVector2Array([a + n, b + n, b - n, a - n])


## Une lame debout sur un tracé, de z0 à z1.
static func bande(points: PackedVector2Array, z0: float, z1: float) -> ArrayMesh:
	var p := PackedVector3Array()
	for q in points:
		p.append(_v(q, 0.5 * (z0 + z1)))
	return ruban(p, z1 - z0)


## Une bande plate dont la largeur est dans la profondeur.
static func ruban(points: PackedVector3Array, large: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d := Vector3(0.0, 0.0, 0.5 * large)
	for i in points.size() - 1:
		var t := points[i + 1] - points[i]
		_pan(st, points[i] - d, points[i + 1] - d, points[i + 1] + d, points[i] + d, Vector3(t.y, -t.x, 0.0).normalized())
	return st.commit()
