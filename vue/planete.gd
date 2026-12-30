extends Node3D
## Affiche la planète : des morceaux de plus en plus fins près de la caméra.
##
## Un morceau n'est remplacé par ses quatre enfants que quand ils sont prêts tous les quatre.
## Pendant un vol rapide le sol est donc parfois grossier, mais jamais troué.

const Planete := preload("res://monde/planete.gd")
const Morceau := preload("res://monde/morceau.gd")
const Position := preload("res://monde/position.gd")
const Relief := preload("res://monde/relief.gd")

const FINESSE := 2.5  # on découpe un morceau plus proche que tant de fois sa taille
const FINESSE_FUSION := 2.8  # un peu plus loin, pour ne pas hésiter
const TEMPS_ENVOI_USEC := 2000  # par image, pour créer les surfaces prêtes
const RELIEF_MAX_M := 3000.0
const HAUTEUR_AIR_M := 12000.0  # le ciel devient noir en quelques fois cette hauteur

enum Etat { VIDE, EN_CALCUL, PRET }


class Noeud:
	var morceau: Morceau
	var etat := Etat.VIDE
	var enfants: Array[Noeud] = []
	var affiche: MeshInstance3D
	var urgence := 0.0
	var abandonne := false
	var surfaces: Array = []

	func _init(id: Vector4i) -> void:
		morceau = Morceau.new(id)


@export var planete: Planete
@export var camera: Camera3D
@export var soleil: DirectionalLight3D
@export var ambiance: WorldEnvironment

var nb_montres := 0

var _racines: Array[Noeud] = []
var _voulus: Array[Noeud] = []
var _taches: Dictionary[int, Noeud] = {}
var _taches_max := maxi(2, OS.get_processor_count() - 4)  # le reste sert au moteur
var _mat_sol := ShaderMaterial.new()
var _mat_mer := StandardMaterial3D.new()


func _ready() -> void:
	_mat_sol.shader = preload("res://vue/planete.gdshader")
	_mat_mer.albedo_color = Color(0.05, 0.2, 0.35)
	_mat_mer.roughness = 0.35
	for face in 6:
		_racines.append(Noeud.new(Vector4i(face, 0, 0, 0)))
	soleil.global_basis = planete.repere_depart().basis * soleil.global_basis
	planete.recentre.connect(_on_recentre)
	_mat_sol.set_shader_parameter("centre", planete.point_de(Position.new()))


func _exit_tree() -> void:
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()


func _process(_delta: float) -> void:
	_recevoir()
	_voulus.clear()
	nb_montres = 0
	var oeil := planete.position_de(camera.global_position)
	for racine in _racines:
		if racine.etat == Etat.PRET:
			_parcourir(racine, oeil)
		elif racine.etat == Etat.VIDE:
			racine.urgence = INF
			_voulus.append(racine)
	_lancer()
	_regler_vue()


func nb_en_calcul() -> int:
	return _taches.size()


func _parcourir(noeud: Noeud, oeil: Position) -> void:
	var c := noeud.morceau.centre
	var dx := oeil.x_m - c.x_m
	var dy := oeil.y_m - c.y_m
	var dz := oeil.z_m - c.z_m
	var eloignement := sqrt(dx * dx + dy * dy + dz * dz) / noeud.morceau.taille_m
	if noeud.morceau.id.y < Morceau.NIVEAU_FIN and eloignement < (FINESSE if noeud.enfants.is_empty() else FINESSE_FUSION):
		if noeud.enfants.is_empty():
			var id := noeud.morceau.id
			for k in 4:
				noeud.enfants.append(Noeud.new(Vector4i(id.x, id.y + 1, 2 * id.z + (k & 1), 2 * id.w + (k >> 1))))
		var prets := true
		for enfant in noeud.enfants:
			if enfant.etat != Etat.PRET:
				prets = false
				if enfant.etat == Etat.VIDE:
					enfant.urgence = noeud.morceau.taille_m / maxf(eloignement, 0.1)
					_voulus.append(enfant)
		if prets:
			noeud.affiche.hide()
			for enfant in noeud.enfants:
				_parcourir(enfant, oeil)
			return
	elif not noeud.enfants.is_empty():
		_oublier_enfants(noeud)
	noeud.affiche.show()
	nb_montres += 1


func _oublier_enfants(noeud: Noeud) -> void:
	for enfant in noeud.enfants:
		_oublier_enfants(enfant)
		enfant.abandonne = true
		if enfant.affiche:
			enfant.affiche.queue_free()
			enfant.affiche.hide()
	noeud.enfants.clear()


## Les plus gros et les plus proches d'abord.
func _lancer() -> void:
	if _voulus.is_empty() or _taches.size() >= _taches_max:
		return
	_voulus.sort_custom(func(a: Noeud, b: Noeud) -> bool: return a.urgence > b.urgence)
	for noeud in _voulus:
		if _taches.size() >= _taches_max:
			return
		noeud.etat = Etat.EN_CALCUL
		_taches[WorkerThreadPool.add_task(_calculer.bind(noeud), true)] = noeud


## Hors du fil principal.
func _calculer(noeud: Noeud) -> void:
	var m := noeud.morceau
	m.calculer(planete.relief)
	noeud.surfaces.append(_surface(m.sommets, m.normales, m.altitudes))
	if not m.mer.is_empty():
		noeud.surfaces.append(_surface(m.mer, m.normales_mer, m.altitudes))


func _surface(sommets: PackedVector3Array, normales: PackedVector3Array, altitudes: PackedVector2Array) -> Array:
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = sommets
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_TEX_UV] = altitudes
	tableaux[Mesh.ARRAY_INDEX] = Morceau.indices
	return tableaux


func _recevoir() -> void:
	var debut := Time.get_ticks_usec()
	for tache: int in _taches.keys():
		if not WorkerThreadPool.is_task_completed(tache):
			continue
		WorkerThreadPool.wait_for_task_completion(tache)
		var noeud := _taches[tache]
		_taches.erase(tache)
		if noeud.abandonne:
			continue
		var mesh := ArrayMesh.new()
		for i in noeud.surfaces.size():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, noeud.surfaces[i])
			mesh.surface_set_material(i, _mat_sol if i == 0 else _mat_mer)
		noeud.surfaces.clear()
		noeud.affiche = MeshInstance3D.new()
		noeud.affiche.mesh = mesh
		noeud.affiche.hide()
		noeud.affiche.position = planete.point_de(noeud.morceau.centre)
		add_child(noeud.affiche)
		noeud.etat = Etat.PRET
		if Time.get_ticks_usec() - debut > TEMPS_ENVOI_USEC:
			return


func _on_recentre(_decalage: Vector3) -> void:
	_mat_sol.set_shader_parameter("centre", planete.point_de(Position.new()))
	for racine in _racines:
		_replacer(racine)


func _replacer(noeud: Noeud) -> void:
	if noeud.affiche:
		noeud.affiche.position = planete.point_de(noeud.morceau.centre)
	for enfant in noeud.enfants:
		_replacer(enfant)


## Le ciel et la portée de la caméra suivent l'altitude.
func _regler_vue() -> void:
	var haut := planete.haut_en(camera.global_position)
	var altitude_m := maxf(planete.altitude_m(camera.global_position), 1.0)
	var hauteur_m := altitude_m - maxf(0.0, planete.altitude_sol_m(camera.global_position))
	camera.near = clampf(0.02 * hauteur_m, 0.05, 1000.0)
	# Jusqu'à l'horizon, plus les sommets qui dépassent derrière.
	camera.far = (sqrt(altitude_m * (2.0 * Relief.RAYON_M + altitude_m))
			+ sqrt(RELIEF_MAX_M * (2.0 * Relief.RAYON_M + RELIEF_MAX_M)) + 5000.0)
	var ciel := ambiance.environment.sky.sky_material as ShaderMaterial
	var cote := planete.repere_depart().basis.x
	cote = (cote - haut * cote.dot(haut)).normalized() if absf(cote.dot(haut)) < 0.99 else haut.cross(planete.repere_depart().basis.z).normalized()
	ciel.set_shader_parameter("haut", haut)
	ciel.set_shader_parameter("cote", cote)
	ciel.set_shader_parameter("air", exp(-altitude_m / HAUTEUR_AIR_M))
