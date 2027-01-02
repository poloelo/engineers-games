extends Node3D
## Tient les cellules du décor autour du joueur, et rend solides les plus proches.
## vue/decor.gd les dessine. Sans lui, on ne garde que ce qu'il faut pour se cogner.

signal prete(cellule: Semis.Cellule)
signal oubliee(id: Vector4i)

const Planete := preload("res://monde/planete.gd")
const Semis := preload("res://monde/semis.gd")
const Modeles := preload("res://monde/modeles.gd")
const Grottes := preload("res://monde/grottes.gd")
const Formes := preload("res://monde/formes.gd")
const Cube := preload("res://monde/cube.gd")
const Position := preload("res://monde/position.gd")
const Relief := preload("res://monde/relief.gd")

const SOLIDE_M := 130.0  # du centre d'une cellule au joueur
const SOLIDE_LACHE_M := 170.0
const RECOIT_USEC := 1500
const PAS_M := 25.0  # on ne revoit la liste que quand le joueur a bougé d'autant
const CELLULE_M := 0.5 * PI * Relief.RAYON_M / (1 << Semis.NIVEAU)
const FINE_M := 250.0  # portée des petites choses : fougères, fleurs, roseaux
const REBOND := 0.85  # un chapeau de champignon rend 72 % de l'énergie
const PONT_M := 1.5  # demi-largeur d'un pont de racines

@export var planete: Planete

var portee_m := 200.0  ## Réglée par l'affichage.
var filtre := Callable()  ## Reçoit chaque cellule neuve, pour en changer les pièces avant qu'on la voie.
var cellules: Dictionary[Vector4i, Semis.Cellule] = {}

var _semis: Semis
var _taches: Dictionary[int, Array] = {}
var _voulues: Array[Vector4i] = []
var _corps: Dictionary[Vector4i, StaticBody3D] = {}
var _vu: Position = null


func _ready() -> void:
	planete.recentre.connect(func(_d: Vector3) -> void: _replacer())
	planete.change.connect(recommencer)
	planete.astre_change.connect(recommencer)
	recommencer()


func _exit_tree() -> void:
	_attendre()


func recommencer() -> void:
	_attendre()
	for id: Vector4i in cellules.keys():
		oubliee.emit(id)
	cellules.clear()
	for c: StaticBody3D in _corps.values():
		c.queue_free()
	_corps.clear()
	_semis = Semis.new(planete.sol)
	_vu = null


func _attendre() -> void:
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()


func occupe() -> bool:
	return _vu == null or not _taches.is_empty() or not _voulues.is_empty()


func _physics_process(_delta: float) -> void:
	_recevoir()
	var ici := planete.locale_de(planete.joueur.global_position)
	if _vu == null or Vector3(ici.x_m - _vu.x_m, ici.y_m - _vu.y_m, ici.z_m - _vu.z_m).length() > PAS_M:
		_vu = ici
		_lister(ici)
		_solidifier()
	while _taches.size() < maxi(1, OS.get_processor_count() - 3) and not _voulues.is_empty():
		var id: Vector4i = _voulues.pop_back()
		var resultat := []
		_taches[WorkerThreadPool.add_task(func() -> void: resultat.append(_semis.semer(id)))] = [id, resultat]


func _ecart_m(c: Position, p: Position) -> float:
	return Vector3(c.x_m - p.x_m, c.y_m - p.y_m, c.z_m - p.z_m).length()


func _lister(ici: Position) -> void:
	var r := ici.rayon_m()
	var haut := Vector3(ici.x_m / r, ici.y_m / r, ici.z_m / r)
	var base := Semis.base_en(haut)
	var utiles := {}
	_voulues.clear()
	var nb := ceili(portee_m / (0.8 * CELLULE_M))
	if r - planete.sol.rayon_m < minf(3000.0, 0.1 * r) + maxf(0.0, planete.sol.altitude_m(haut.x, haut.y, haut.z)):
		for i in range(-nb, nb + 1):
			for j in range(-nb, nb + 1):
				var e := Vector2(i, j) * 0.8 * CELLULE_M
				if e.length() > portee_m:
					continue
				var d := haut + (base.x * e.x + base.z * e.y) / planete.sol.rayon_m
				var id := Cube.trouver(d.x, d.y, d.z, Semis.NIVEAU + planete.sol.niveau_fin - 13)
				utiles[id] = e.length()
				if e.length() < FINE_M:
					utiles[id + Vector4i(Semis.FINE, 0, 0, 0)] = e.length() + 60.0
	for id: Vector4i in cellules.keys():
		if id not in utiles and _ecart_m(cellules[id].centre, ici) > (portee_m if id.x < Semis.FINE else FINE_M) + 2.0 * CELLULE_M:
			cellules.erase(id)
			if id in _corps:
				_corps[id].queue_free()
				_corps.erase(id)
			oubliee.emit(id)
	var en_cours := _taches.values().map(func(t: Array) -> Vector4i: return t[0])
	for id: Vector4i in utiles:
		if id not in cellules and id not in en_cours:
			_voulues.append(id)
	_voulues.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return utiles[a] > utiles[b])  # la plus proche à la fin


func _recevoir() -> void:
	var debut := Time.get_ticks_usec()
	for tache: int in _taches.keys():
		if WorkerThreadPool.is_task_completed(tache):
			WorkerThreadPool.wait_for_task_completion(tache)
			var c: Semis.Cellule = _taches[tache][1][0]
			_taches.erase(tache)
			if filtre.is_valid():
				filtre.call(c)
			cellules[c.id] = c
			prete.emit(c)
			if _vu:
				_solidifier()
			if Time.get_ticks_usec() - debut > RECOIT_USEC:
				return  # le reste au pas suivant, pour ne pas faire sauter l'image


func _solidifier() -> void:
	for id in cellules:
		var c := cellules[id]
		var ecart := _ecart_m(c.centre, _vu)
		if id in _corps and ecart > SOLIDE_LACHE_M:
			_corps[id].queue_free()
			_corps.erase(id)
		elif id not in _corps and ecart < SOLIDE_M:
			_corps[id] = _creer_corps(c)


func _creer_corps(c: Semis.Cellule) -> StaticBody3D:
	var corps := Formes.corps("decor")
	var souple: StaticBody3D
	for piece: Array in c.pieces:
		if Modeles.sans_corps(piece[0]):
			continue
		var place: Transform3D = piece[1]
		var taille := place.basis.x.length()
		var forme := Modeles.forme(piece[0], taille)
		place.basis = place.basis.orthonormalized()
		if forme is CylinderShape3D:
			place.origin += place.basis.y * 0.5 * (forme as CylinderShape3D).height
		if (piece[0] as String).begins_with("champi"):
			if not souple:
				souple = Formes.corps("champignon")
				souple.physics_material_override = PhysicsMaterial.new()
				souple.physics_material_override.bounce = REBOND
				corps.add_child(souple)
			Formes.solide(souple, forme, place)
		else:
			Formes.solide(corps, forme, place)
	for pont in c.ponts:
		Formes.solide(corps, mesh_pont(pont, _haut(c)).create_trimesh_shape())
	for g in c.grottes:
		Formes.solide(corps, mesh_grotte(c, g).create_trimesh_shape())
	add_child(corps)
	corps.global_position = planete.point_local(c.centre)
	return corps


## La pièce qu'un rayon a touchée : [cellule, rang dans ses pièces], ou rien.
func piece_touchee(corps: Node, forme: int) -> Array:
	var id: Variant = _corps.find_key(corps)
	if id == null:
		return []
	var rang := 0
	for i in cellules[id].pieces.size():
		var nom: String = cellules[id].pieces[i][0]
		if Modeles.sans_corps(nom) or nom.begins_with("champi"):
			continue  # les champignons ont leur propre corps
		if rang == forme:
			return [cellules[id], i]
		rang += 1
	return []


## Enlève une pièce du décor : la cellule est refaite sans elle.
func retirer(c: Semis.Cellule, rang: int) -> void:
	c.pieces.remove_at(rang)
	if c.id in _corps:
		_corps[c.id].free()
		_corps[c.id] = _creer_corps(c)
	prete.emit(c)


static func _haut(c: Semis.Cellule) -> Vector3:
	return Vector3(c.centre.x_m, c.centre.y_m, c.centre.z_m).normalized()


## Une grosse racine aplatie, entre deux bouts, creusée au milieu.
static func mesh_pont(pont: PackedVector3Array, haut: Vector3) -> ArrayMesh:
	const ANNEAUX := 14
	const TOUR := 8
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cote := (pont[2] - pont[0]).cross(haut).normalized()
	for i in ANNEAUX + 1:
		var t := float(i) / ANNEAUX
		var p := pont[0].lerp(pont[1], t).lerp(pont[1].lerp(pont[2], t), t)
		var large := PONT_M * (1.0 + 0.25 * sin(i * 1.9) + 0.6 * pow(absf(2.0 * t - 1.0), 3.0))
		for k in TOUR:
			var a := TAU * k / TOUR
			var y := 0.0 if sin(a) >= 0.0 else 0.75 * sin(a) * large
			outil.set_color(Color(0.46, 0.34, 0.26).lightened(0.12 if sin(a) >= 0.0 else 0.0))
			outil.add_vertex(p + cote * large * cos(a) + haut * y)
	for i in ANNEAUX:
		for k in TOUR:
			var a := i * TOUR + k
			var b := i * TOUR + (k + 1) % TOUR
			for s in [a, a + TOUR, b, b, a + TOUR, b + TOUR]:
				outil.add_index(s)
	outil.generate_normals()
	return outil.commit()


static func mesh_grotte(c: Semis.Cellule, g: Dictionary) -> ArrayMesh:
	return Grottes.tube(g, func(est: float, nord: float, altitude: float) -> Vector3:
		return Semis._point(c, Relief.direction(est, nord), altitude))


func _replacer() -> void:
	for id in _corps:
		_corps[id].global_position = planete.point_local(cellules[id].centre)
		_corps[id].force_update_transform()
