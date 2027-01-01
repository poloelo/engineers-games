extends RefCounted
## Les modèles de monde/modeles/ : un fichier .glb par forme, 1 unité = 1 m, origine au pied.
## Pour remplacer une forme, déposer un fichier du même nom. Le fichier peut contenir plusieurs meshes.
## Un matériau dont le nom contient « feuille » est découpé par sa transparence et vu des deux côtés ;
## le rouge de ses sommets dit combien le vent le pousse, de 0 contre le tronc à 1 au bout.

const DOSSIER := "res://monde/modeles/"

## Comment on se cogne dedans : rayon d'un tronc en mètres, 0 pour la forme exacte, -1 pour rien.
const TRONCS := {
	"prairie_arbre_a": 0.32, "prairie_arbre_b": 0.24, "foret_arbre_a": 0.5, "foret_arbre_b": 0.45,
	"plage_palmier": 0.26, "feu_arbre_mort": 0.28, "desert_plante": 0.5, "ciel_ballon": 0.35,
	"prairie_buisson": -1.0, "foret_fougere": -1.0, "prairie_arbre_c": 0.3, "prairie_fleurs": -1.0, "champi_petit": -1.0, "marais_roseau": -1.0, "grotte_cristal": 0.5,
}

static var _meshes := {}
static var _formes := {}
static var _verrou := Mutex.new()


static func mesh(nom: String) -> Mesh:
	_verrou.lock()
	if nom not in _meshes:
		_meshes[nom] = _lire(nom)
	var m: Mesh = _meshes[nom]
	_verrou.unlock()
	return m


## Un modèle fabriqué par le jeu, pas lu dans un fichier.
static func ajouter(nom: String, m: Mesh) -> void:
	_verrou.lock()
	_meshes[nom] = m
	_verrou.unlock()


## Jolt n'aime pas qu'on agrandisse une forme : chaque taille a la sienne, partagée par tous.
static func forme(nom: String, echelle: float) -> Shape3D:
	var cle := "%s %.2f" % [nom, echelle]
	if cle not in _formes:
		var tronc: float = TRONCS.get(nom, 0.0)
		if tronc > 0.0:
			var c := CylinderShape3D.new()
			c.radius = tronc * echelle
			c.height = minf(0.7 * mesh(nom).get_aabb().end.y, 6.0) * echelle
			_formes[cle] = c
		else:
			var faces := mesh(nom).get_faces()
			for i in faces.size():
				faces[i] *= echelle
			var f := ConcavePolygonShape3D.new()
			f.set_faces(faces)
			_formes[cle] = f
	return _formes[cle]


## La version allégée pour le lointain, si le fichier <nom>_loin.glb existe.
static func mesh_loin(nom: String) -> Mesh:
	return mesh(nom + "_loin") if ResourceLoader.exists(DOSSIER + nom + "_loin.glb") else null


static func sans_corps(nom: String) -> bool:
	return TRONCS.get(nom, 0.0) < 0.0


## Le ou les meshes du fichier, réunis, avec leur place dans la scène appliquée.
static func _lire(nom: String) -> Mesh:
	var scene: Node = (load(DOSSIER + nom + ".glb") as PackedScene).instantiate()
	var trouves: Array[MeshInstance3D] = []
	var places: Array[Transform3D] = []
	_chercher(scene, Transform3D(), trouves, places)
	var total: Mesh
	if trouves.size() == 1 and places[0].is_equal_approx(Transform3D()):
		total = trouves[0].mesh  # garde les versions allégées faites à l'import
	else:
		var outil := SurfaceTool.new()
		var uni := ArrayMesh.new()
		for i in trouves.size():
			for s in trouves[i].mesh.get_surface_count():
				outil.clear()
				outil.append_from(trouves[i].mesh, s, places[i])
				outil.commit(uni)
				uni.surface_set_material(uni.get_surface_count() - 1, trouves[i].mesh.surface_get_material(s))
		total = uni
	scene.free()
	return total


static func _chercher(noeud: Node, place: Transform3D, trouves: Array[MeshInstance3D], places: Array[Transform3D]) -> void:
	if noeud is Node3D:
		place = place * (noeud as Node3D).transform
	if noeud is MeshInstance3D:
		trouves.append(noeud)
		places.append(place)
	for enfant in noeud.get_children():
		_chercher(enfant, place, trouves, places)
