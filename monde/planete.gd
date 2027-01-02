extends Node3D
## La planète côté physique : où on est, vers où on tombe, sur quoi on marche.
##
## Jolt et l'affichage sont en 32 bits. On leur donne des positions relatives à `origine`,
## un point en 64 bits qui suit le joueur. Quand il s'en éloigne, tout le monde recule d'un
## coup du même nombre entier de mètres : rien ne bouge par rapport au reste.
##
## Simplification : au-delà de DISTANCE_ACTIVE_M du joueur, un objet est en pause, chaleur
## comprise. Il reprend exactement où il en était. Sinon il lui faudrait son propre repère.

signal recentre(decalage: Vector3)
signal change  ## Un autre monde vient de remplacer celui-ci.
signal astre_change  ## On vient de passer dans l'attraction d'une autre planète.

const Joueur := preload("res://monde/joueur.gd")
const Cube := preload("res://monde/cube.gd")
const Morceau := preload("res://monde/morceau.gd")
const Position := preload("res://monde/position.gd")
const Relief := preload("res://monde/relief.gd")
const Reglages := preload("res://monde/reglages.gd")
const Astres := preload("res://monde/astres.gd")

const DISTANCE_RECENTRAGE_M := 1500.0
const DISTANCE_ACTIVE_M := 2000.0  # avec le recentrage, tout reste à moins de 4 km de l'origine
const DISTANCE_REPRISE_M := 1900.0
const PORTEE_SOL_M := 15.0  # sol solide autour de chaque corps
const PAS_SURVEILLANCE_M := 3.0
const PRISE := 1.3  # une autre planète doit attirer plus fort de tant pour prendre le relais

@export var graine := 8
@export var joueur: Joueur
var objets: Array[RigidBody3D] = []

var relief: Relief  ## Celui de la planète du départ.
var origine := Position.new()  ## Depuis le centre de la planète du départ, où qu'on soit.

var astres: Array[Astres.Fiche] = []
var reliefs: Array[Relief] = []
var ici := 0  ## La planète qui attire le joueur.
var sol: Relief  ## Le relief de celle-là.

var _base_depart := Basis()
var _positions: Dictionary[Node3D, Position] = {}  ## En 64 bits : ce qui est en pause.
var _sols: Dictionary[Vector4i, StaticBody3D] = {}
var _taches: Dictionary[int, Morceau] = {}  ## Morceaux en cours de calcul, par numéro de tâche.
var _demandes: Dictionary[Vector4i, bool] = {}
var _surveilles: Dictionary[Node3D, Position] = {}  ## Où était chaque corps à la dernière recherche de sol.
var _besoins: Dictionary[Node3D, Array] = {}


func _ready() -> void:
	process_physics_priority = 100  # après les mouvements du joueur
	_tirer(Reglages.new(graine))
	var haut := Vector3(Relief.DEPART_X, Relief.DEPART_Y, Relief.DEPART_Z).normalized()
	_base_depart = Basis(Quaternion(Vector3.UP, haut))
	var rayon_m := Relief.RAYON_M + relief.altitude_depart_m
	origine = Position.new(roundf(Relief.DEPART_X * rayon_m), roundf(Relief.DEPART_Y * rayon_m), roundf(Relief.DEPART_Z * rayon_m))
	var place := Transform3D(_base_depart, Vector3(Relief.DEPART_X * rayon_m - origine.x_m,
			Relief.DEPART_Y * rayon_m - origine.y_m, Relief.DEPART_Z * rayon_m - origine.z_m))
	_regler_gravite()
	for noeud in _tous():
		_deplacer(noeud, place * noeud.transform)
	_sol_tout_de_suite()


## Remplace tout le relief. Les objets gardent leur place : c'est à monde/jeu.gd de les remettre.
func refaire(reglages: Reglages) -> void:
	if relief and reglages.en_texte() == relief.reglages.en_texte():
		return
	_oublier_sols()
	_tirer(reglages)
	_regler_gravite()
	change.emit()


func _tirer(reglages: Reglages) -> void:
	relief = Relief.new(reglages.graine, reglages)
	astres = Astres.systeme(reglages)
	reliefs = [relief]
	for i in range(1, astres.size()):
		reliefs.append(Relief.new(0, Astres.reglages_de(astres[i], i, reglages), astres[i]))
	ici = 0
	sol = relief


func _oublier_sols() -> void:
	_attendre()
	for id: Vector4i in _sols.keys():
		_sols[id].free()
	_sols.clear()
	_surveilles.clear()
	_besoins.clear()
	_demandes.clear()


## Change de planète si une autre attire bien plus fort ici. En vol, c'est à mi-chemin, loin de tout sol.
func choisir_astre() -> void:
	var p := position_de(joueur.global_position)
	var fort := 0.0
	var celui := ici
	for i in astres.size():
		var f := astres[i]
		var d2 := (p.x_m - f.x_m) ** 2 + (p.y_m - f.y_m) ** 2 + (p.z_m - f.z_m) ** 2
		var g := f.g_m_s2 * f.rayon_m * f.rayon_m / maxf(d2, 1.0) * (PRISE if i == ici else 1.0)
		if g > fort:
			fort = g
			celui = i
	if celui == ici:
		return
	_oublier_sols()
	ici = celui
	sol = reliefs[ici]
	_regler_gravite()
	astre_change.emit()


## Pose le joueur sur une planète, debout, à cette hauteur au-dessus du sol. Direction : depuis le centre.
func aller(numero: int, direction: Vector3, hauteur_m: float) -> void:
	var d := direction.normalized()
	var f := astres[numero]
	var r := f.rayon_m + maxf(0.0, reliefs[numero].altitude_m(d.x, d.y, d.z)) + hauteur_m
	joueur.velocity = Vector3.ZERO
	var base := Basis(Quaternion(Vector3.UP, d))
	joueur.global_transform = Transform3D(base, point_de(Position.new(f.x_m + d.x * r, f.y_m + d.y * r, f.z_m + d.z * r)))
	recentrer(joueur.global_position.round())
	choisir_astre()


## Le sol sous le joueur est prêt avant la première chute.
func _sol_tout_de_suite() -> void:
	for id in _morceaux_autour(joueur):
		if id in _sols:
			continue
		var morceau := Morceau.new(id, sol.rayon_m)
		morceau.calculer(sol)
		_ajouter_sol(morceau, morceau.faces_collision())


func _exit_tree() -> void:
	_attendre()


func _attendre() -> void:
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()


func _physics_process(_delta: float) -> void:
	if joueur.global_position.length() > DISTANCE_RECENTRAGE_M:
		recentrer(joueur.global_position.round())
		choisir_astre()
	_mettre_en_pause()
	_suivre_sols()


## Position en 64 bits d'un point du monde affiché.
func position_de(point: Vector3) -> Position:
	return Position.new(origine.x_m + point.x, origine.y_m + point.y, origine.z_m + point.z)


## Point du monde affiché pour une position en 64 bits.
func point_de(position_64: Position) -> Vector3:
	return Vector3(position_64.x_m - origine.x_m, position_64.y_m - origine.y_m, position_64.z_m - origine.z_m)


## Position depuis le centre de la planète où l'on est.
func locale_de(point: Vector3) -> Position:
	var f := astres[ici]
	return Position.new(origine.x_m - f.x_m + point.x, origine.y_m - f.y_m + point.y, origine.z_m - f.z_m + point.z)


func point_local(locale: Position) -> Vector3:
	var f := astres[ici]
	return Vector3(locale.x_m + f.x_m - origine.x_m, locale.y_m + f.y_m - origine.y_m, locale.z_m + f.z_m - origine.z_m)


func altitude_sol_m(point: Vector3) -> float:
	var p := locale_de(point)
	var r := p.rayon_m()
	return sol.altitude_m(p.x_m / r, p.y_m / r, p.z_m / r)


func altitude_m(point: Vector3) -> float:
	return locale_de(point).rayon_m() - sol.rayon_m


func haut_en(point: Vector3) -> Vector3:
	return (point - point_local(Position.new())).normalized()


## La gravité ici, la même que celle donnée à Jolt. Pour un corps que Jolt ne fait pas tomber lui-même
## (le joueur), get_gravity() garde la valeur du dernier recentrage, prise jusqu'à 1,5 km plus loin.
func gravite_en(point: Vector3) -> Vector3:
	var vers := point_local(Position.new()) - point
	var f := astres[ici]
	return vers.normalized() * f.g_m_s2 * f.rayon_m * f.rayon_m / maxf(vers.length_squared(), 1.0)


## L'air à cet endroit : celui de la planète, plus haut ou plus bas, réchauffé ou refroidi par le milieu.
func air_en(point: Vector3) -> Astres.Air:
	var f := astres[ici]
	var air: Astres.Air = Astres.air_de(f.nom).monte_de(maxf(0.0, altitude_m(point)), f.g_m_s2)
	if ici == 0:
		var p := locale_de(point)
		var r := p.rayon_m()
		var parts := sol.milieux_en(p.x_m / r, p.y_m / r, p.z_m / r, sol.altitude_m(p.x_m / r, p.y_m / r, p.z_m / r))
		for milieu: int in Astres.ECARTS_K:
			air.temperature_k += parts[milieu] * Astres.ECARTS_K[milieu]
	return air


## Le haut selon la planète du départ, même quand on est ailleurs.
func haut_depart_en(point: Vector3) -> Vector3:
	return (point - point_de(Position.new())).normalized()


## Distance à l'atelier en suivant la courbe de la planète, au niveau zéro.
func distance_depart_m(point: Vector3) -> float:
	var depart := Vector3(Relief.DEPART_X, Relief.DEPART_Y, Relief.DEPART_Z)
	return haut_depart_en(point).angle_to(depart) * Relief.RAYON_M


## Repère de l'atelier dans le monde affiché.
func repere_depart() -> Transform3D:
	var rayon_m := Relief.RAYON_M + relief.altitude_depart_m
	return Transform3D(_base_depart, point_de(Position.new(
			Relief.DEPART_X * rayon_m, Relief.DEPART_Y * rayon_m, Relief.DEPART_Z * rayon_m)))


## Le sol sous ce corps est-il déjà solide ?
func sol_pret(corps: Node3D) -> bool:
	return _id_sous(locale_de(corps.global_position)) in _sols


## Déplace l'origine. Le décalage doit être en mètres entiers : la soustraction est alors exacte.
func recentrer(decalage: Vector3) -> void:
	# Toutes les places d'abord : déplacer un corps peut entraîner celui qui est posé dessus.
	var places: Dictionary[Node3D, Vector3] = {}
	for noeud in _tous():
		places[noeud] = noeud.global_position - decalage
	origine.avancer(decalage)
	for noeud in _positions:
		places[noeud] = point_de(_positions[noeud])
	_regler_gravite()
	for noeud in places:
		_deplacer(noeud, Transform3D(noeud.global_basis, places[noeud]))
	for corps: StaticBody3D in _sols.values():
		corps.global_position = point_local(corps.get_meta("centre"))
		corps.force_update_transform()  # Jolt le sait tout de suite : sinon le joueur tombe pendant un pas
	recentre.emit(decalage)


## Un objet va disparaître.
func oublier(objet: RigidBody3D) -> void:
	objets.erase(objet)
	_positions.erase(objet)
	_surveilles.erase(objet)
	_besoins.erase(objet)


func _tous() -> Array[Node3D]:
	var tous: Array[Node3D] = [joueur]
	tous.append_array(objets)
	return tous


## Gravité vers le centre, en 1/r² comme une vraie planète, celle de la fiche au niveau zéro.
func _regler_gravite() -> void:
	var espace := get_world_3d().space
	PhysicsServer3D.area_set_param(espace, PhysicsServer3D.AREA_PARAM_GRAVITY_IS_POINT, true)
	PhysicsServer3D.area_set_param(espace, PhysicsServer3D.AREA_PARAM_GRAVITY_POINT_UNIT_DISTANCE, astres[ici].rayon_m)
	PhysicsServer3D.area_set_param(espace, PhysicsServer3D.AREA_PARAM_GRAVITY, astres[ici].g_m_s2)
	PhysicsServer3D.area_set_param(espace, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, point_local(Position.new()))


## Jolt ne téléporte pas un corps cinématique : il le fait glisser, et pousser ce qu'il touche.
## On le rend fixe le temps du déplacement.
## Un AnimatableBody3D doit avoir sync_to_physics coupé, sinon il revient à son ancienne place.
func _deplacer(noeud: Node3D, place: Transform3D) -> void:
	var corps := noeud as PhysicsBody3D
	var fige := noeud is RigidBody3D and (noeud as RigidBody3D).freeze
	if not corps or not (corps is CharacterBody3D or corps is AnimatableBody3D or fige):
		noeud.global_transform = place
		return
	var mode := PhysicsServer3D.body_get_mode(corps.get_rid())
	PhysicsServer3D.body_set_mode(corps.get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
	corps.global_transform = place
	PhysicsServer3D.body_set_state(corps.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, place)
	PhysicsServer3D.body_set_mode(corps.get_rid(), mode)


func _mettre_en_pause() -> void:
	for objet in objets:
		var en_pause := objet in _positions
		var distance_m := objet.global_position.distance_to(joueur.global_position)
		if not en_pause and distance_m > DISTANCE_ACTIVE_M:
			_positions[objet] = position_de(objet.global_position)
			objet.process_mode = Node.PROCESS_MODE_DISABLED
		elif en_pause and distance_m < DISTANCE_REPRISE_M and sol_pret(objet):
			_positions.erase(objet)
			objet.process_mode = Node.PROCESS_MODE_INHERIT


func _suivre_sols() -> void:
	var corps: Array[Node3D] = []
	if not joueur.en_vol:
		corps.append(joueur)
	for objet in objets:
		if objet.global_position.distance_to(joueur.global_position) < DISTANCE_ACTIVE_M:
			corps.append(objet)
	var change := false
	for noeud in _besoins.keys():
		if noeud not in corps:
			_besoins.erase(noeud)
			_surveilles.erase(noeud)
			change = true
	for noeud in corps:
		if noeud not in _surveilles or point_de(_surveilles[noeud]).distance_to(noeud.global_position) > PAS_SURVEILLANCE_M:
			_surveilles[noeud] = position_de(noeud.global_position)
			_besoins[noeud] = _morceaux_autour(noeud)
			change = true
	if change:
		var utiles: Dictionary[Vector4i, bool] = {}
		for noeud in _besoins:
			for id: Vector4i in _besoins[noeud]:
				utiles[id] = true
		for id: Vector4i in _sols.keys():
			if id not in utiles:
				_sols[id].queue_free()
				_sols.erase(id)
		_demandes = utiles
		for id in utiles:
			if id not in _sols and not _en_calcul(id):
				var morceau := Morceau.new(id, sol.rayon_m)
				var faces := []
				morceau.set_meta("faces", faces)
				_taches[WorkerThreadPool.add_task(_calculer.bind(morceau, faces), true)] = morceau
	for tache: int in _taches.keys():
		if WorkerThreadPool.is_task_completed(tache):
			WorkerThreadPool.wait_for_task_completion(tache)
			var morceau := _taches[tache]
			_taches.erase(tache)
			if morceau.id in _demandes and morceau.id not in _sols:
				_ajouter_sol(morceau, morceau.get_meta("faces")[0])
			break  # un seul par pas : Jolt range les triangles à ce moment-là


func _calculer(morceau: Morceau, faces: Array) -> void:
	morceau.calculer(sol)
	faces.append(morceau.faces_collision())


func _en_calcul(id: Vector4i) -> bool:
	for morceau: Morceau in _taches.values():
		if morceau.id == id:
			return true
	return false


func _ajouter_sol(morceau: Morceau, faces: PackedVector3Array) -> void:
	var triangles := ConcavePolygonShape3D.new()
	triangles.set_faces(faces)
	var forme := CollisionShape3D.new()
	forme.shape = triangles
	var corps := StaticBody3D.new()
	corps.add_child(forme)
	corps.set_meta("centre", morceau.centre)
	add_child(corps)
	corps.global_position = point_local(morceau.centre)
	_sols[morceau.id] = corps


func _id_sous(p: Position) -> Vector4i:
	return Cube.trouver(p.x_m, p.y_m, p.z_m, sol.niveau_fin)


func _morceaux_autour(noeud: Node3D) -> Array[Vector4i]:
	var ids: Array[Vector4i] = []
	var base := Basis(Quaternion(Vector3.UP, haut_en(noeud.global_position)))
	for i in range(-1, 2):
		for j in range(-1, 2):
			var id := _id_sous(locale_de(noeud.global_position + base * Vector3(i * PORTEE_SOL_M, 0.0, j * PORTEE_SOL_M)))
			if id not in ids:
				ids.append(id)
	return ids
