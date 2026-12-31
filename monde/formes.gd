extends RefCounted
## Des formes simples pour la partie : un corps fixe, sa collision et sa couleur.

const BOIS := Color(0.5, 0.35, 0.2)
const PIERRE := Color(0.5, 0.5, 0.52)
const CUIVRE := Color(0.85, 0.45, 0.25)
const FEUILLES := Color(0.22, 0.42, 0.2)
const EAU := Color(0.2, 0.45, 0.7, 0.65)
const COULEURS := {"bois": BOIS, "pierre": PIERRE, "cuivre": CUIVRE, "seau": Color(0.65, 0.68, 0.7)}

const SOLIDE := 1  # le joueur s'y cogne
const VISABLE := 2  # le regard le touche, le joueur passe au travers

static var _matieres := {}


static func matiere(couleur: Color) -> StandardMaterial3D:
	if couleur not in _matieres:
		var m := StandardMaterial3D.new()
		m.albedo_color = couleur
		m.roughness = 0.9
		if couleur.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.1
		_matieres[couleur] = m
	return _matieres[couleur]


static func corps(role: String, couche := SOLIDE) -> StaticBody3D:
	var c := StaticBody3D.new()
	c.collision_layer = couche
	c.collision_mask = 0
	c.set_meta("role", role)
	return c


static func montrer(parent: Node3D, mesh: Mesh, couleur: Color, place := Transform3D()) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = matiere(couleur)
	m.transform = place
	parent.add_child(m)
	return m


static func solide(parent: CollisionObject3D, forme: Shape3D, place := Transform3D()) -> void:
	var c := CollisionShape3D.new()
	c.shape = forme
	c.transform = place
	parent.add_child(c)


static func en(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))


static func boite(parent: Node3D, taille: Vector3, couleur: Color, place := Transform3D(), dur := true) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = taille
	if dur and parent is CollisionObject3D:
		var f := BoxShape3D.new()
		f.size = taille
		solide(parent, f, place)
	return montrer(parent, b, couleur, place)


static func rond(parent: Node3D, rayon: float, haut: float, couleur: Color, place := Transform3D(), dur := true, rayon_haut := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = rayon
	c.top_radius = rayon if rayon_haut < 0.0 else rayon_haut
	c.height = haut
	c.radial_segments = 16
	if dur and parent is CollisionObject3D:
		var f := CylinderShape3D.new()
		f.radius = rayon
		f.height = haut
		solide(parent, f, place)
	return montrer(parent, c, couleur, place)


## Une bûche, une pierre, une pépite ou un seau, posé sur son origine.
static func objet(parent: Node3D, quoi: String, dur := false) -> void:
	match quoi:
		"bois":
			rond(parent, 0.09, 0.8, BOIS, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.09, 0.0)), dur)
		"pierre":
			boite(parent, Vector3(0.24, 0.17, 0.2), PIERRE, en(0.0, 0.085, 0.0), dur)
		"cuivre":
			boite(parent, Vector3(0.12, 0.08, 0.1), CUIVRE, en(0.0, 0.04, 0.0), dur)
		"seau":
			rond(parent, 0.11, 0.26, COULEURS.seau, en(0.0, 0.13, 0.0), dur, 0.14)


static func arbre(parent: StaticBody3D, taille: float) -> void:
	rond(parent, 0.16 * taille, 3.0 * taille, BOIS, en(0.0, 1.5 * taille, 0.0))
	rond(parent, 1.3 * taille, 2.2 * taille, FEUILLES, en(0.0, 3.0 * taille, 0.0), false, 0.5 * taille)
	rond(parent, 0.9 * taille, 1.9 * taille, FEUILLES, en(0.0, 4.4 * taille, 0.0), false, 0.0)
