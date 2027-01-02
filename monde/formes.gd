extends RefCounted
## Des formes simples pour la partie : un corps fixe, sa collision et sa couleur.

const Modeles := preload("res://monde/modeles.gd")

const BOIS := Color(0.5, 0.35, 0.2)
const PIERRE := Color(0.5, 0.5, 0.52)
const CUIVRE := Color(0.85, 0.45, 0.25)
const ECORCE := Color(0.36, 0.25, 0.17)
const AUBIER := Color(0.86, 0.70, 0.46)
const EAU := Color(0.2, 0.45, 0.7, 0.65)
const COULEURS := {"bois": BOIS, "pierre": PIERRE, "cuivre": CUIVRE, "seau": Color(0.65, 0.68, 0.7)}

const SOLIDE := 1  # le joueur s'y cogne
const VISABLE := 2  # le regard le touche, le joueur passe au travers

const VUE_PAR_M := 400.0  # une forme se voit jusqu'à tant de fois sa taille : ensuite, deux pixels
const VUE_MIN_M := 15.0

# Deux formes pareilles partagent leur mesh et leur matière : la carte graphique les dessine d'un coup.
static var _matieres := {}
static var _meshes := {}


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
	m.visibility_range_end = maxf(VUE_MIN_M, VUE_PAR_M * mesh.get_aabb().size.length())
	parent.add_child(m)
	return m


static func solide(parent: CollisionObject3D, forme: Shape3D, place := Transform3D()) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = forme
	c.transform = place
	parent.add_child(c)
	return c


## Un modèle de monde/modeles/. Sa matière est posée par l'affichage, qui cherche ce groupe.
static func piece(parent: Node3D, nom: String, place := Transform3D(), teinte := Color.WHITE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Modeles.mesh(nom)
	m.transform = place
	m.set_meta("modele", nom)
	m.set_meta("teinte", teinte)
	m.add_to_group("modeles")
	parent.add_child(m)
	return m


static func en(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))


static func boite(parent: Node3D, taille: Vector3, couleur: Color, place := Transform3D(), dur := true) -> MeshInstance3D:
	if taille not in _meshes:
		_meshes[taille] = BoxMesh.new()
		_meshes[taille].size = taille
	var b: BoxMesh = _meshes[taille]
	if dur and parent is CollisionObject3D:
		var f := BoxShape3D.new()
		f.size = taille
		solide(parent, f, place)
	return montrer(parent, b, couleur, place)


static func rond(parent: Node3D, rayon: float, haut: float, couleur: Color, place := Transform3D(), dur := true, rayon_haut := -1.0) -> MeshInstance3D:
	var cle := Vector4(rayon, haut, rayon if rayon_haut < 0.0 else rayon_haut, 0.0)
	if cle not in _meshes:
		var neuf := CylinderMesh.new()
		neuf.bottom_radius = cle.x
		neuf.top_radius = cle.z
		neuf.height = haut
		neuf.radial_segments = 16
		neuf.rings = 0
		_meshes[cle] = neuf
	var c: CylinderMesh = _meshes[cle]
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
			var couche := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.11, 0.0))
			rond(parent, 0.11, 0.8, ECORCE, couche, dur)
			rond(parent, 0.095, 0.815, AUBIER, couche, false)  # les bouts coupés, clairs
		"pierre":
			piece(parent, "rocher_b", Transform3D(Basis().scaled(Vector3.ONE * 0.16), Vector3(0.0, 0.02, 0.0)), PIERRE)
			if dur:
				_sans_dessin(parent, Vector3(0.34, 0.22, 0.34))
		"cuivre":
			# Une gangue grise d'où sortent des pépites orange.
			piece(parent, "rocher_b", Transform3D(Basis().scaled(Vector3.ONE * 0.11), Vector3(0.0, 0.01, 0.0)), Color(0.42, 0.44, 0.42))
			for i in 5:
				var a := i * 2.4
				piece(parent, "rocher_b", Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * (0.045 + 0.012 * (i % 3))), Vector3(0.10 * cos(a), 0.06 + 0.025 * i, 0.09 * sin(a))), CUIVRE)
			if dur:
				_sans_dessin(parent, Vector3(0.28, 0.2, 0.28))
		"seau":
			rond(parent, 0.11, 0.26, COULEURS.seau, en(0.0, 0.13, 0.0), dur, 0.14)
			rond(parent, 0.125, 0.01, Color(0.25, 0.27, 0.3), en(0.0, 0.262, 0.0), false)
			for cote: float in [-1.0, 1.0]:
				boite(parent, Vector3(0.15, 0.012, 0.012), ECORCE, Transform3D(Basis(Vector3.BACK, -cote * 0.75), Vector3(cote * 0.07, 0.34, 0.0)), false)


## Une collision sans rien à voir, posée sur l'origine.
static func _sans_dessin(parent: Node3D, taille: Vector3) -> void:
	var f := BoxShape3D.new()
	f.size = taille
	solide(parent as CollisionObject3D, f, en(0.0, 0.5 * taille.y, 0.0))


static func arbre(parent: StaticBody3D, taille: float) -> void:
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.28 * taille
	tronc.height = 3.0 * taille
	solide(parent, tronc, en(0.0, 1.5 * taille, 0.0))
	# Le même arbre pour tous, agrandi : une collision ne supporte pas d'être agrandie, elle est à part.
	var dessin := Node3D.new()
	dessin.scale = Vector3.ONE * taille
	parent.add_child(dessin)
	piece(dessin, "prairie_arbre_b")
