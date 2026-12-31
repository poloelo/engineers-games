extends Node3D
## Affiche la planète : des morceaux de plus en plus fins près de la caméra.
##
## Un morceau n'est remplacé par ses quatre enfants que quand ils sont prêts tous les quatre.
## Pendant un vol rapide le sol est donc parfois grossier, mais jamais troué.

const Planete := preload("res://monde/planete.gd")
const Morceau := preload("res://monde/morceau.gd")
const Position := preload("res://monde/position.gd")
const Relief := preload("res://monde/relief.gd")
const Archipel := preload("res://monde/archipel.gd")

const FINESSE := 2.5  # on découpe un morceau plus proche que tant de fois sa taille
const FINESSE_FUSION := 2.8  # un peu plus loin, pour ne pas hésiter
const FINESSE_REPERE := 4.0  # fois plus fin sur ce qui se voit de loin : pitons, deuxième île
const FINESSE_SOMMET := 2.0
const FINESSE_LARGE := 0.5  # fois moins sur la mer profonde
const CHEMIN_PIXELS := 1024
const TRACE_M := 11.0  # plus large que le chemin : la terre pâle déborde dans la pente, sinon le bord le cache
const TEMPS_ENVOI_USEC := 2000  # par image, pour créer les surfaces prêtes
const RELIEF_MAX_M := 3000.0
const FOND_CACHE_M := -10.0  # la mer est opaque : plus bas que ça, le fond ne se dessine pas
const PAS_OEIL_M := 1.0  # on ne revoit le découpage que quand l'œil a bougé d'autant
const PAS_OEIL_HAUTEUR := 0.01  # ou de cette part de sa hauteur, en vol
const HAUTEUR_AIR_M := 12000.0  # le ciel devient noir en quelques fois cette hauteur

enum Etat { VIDE, EN_CALCUL, PRET }


class Noeud:
	var morceau: Morceau
	var etat := Etat.VIDE
	var enfants: Array[Noeud] = []
	var affiche: MeshInstance3D
	var urgence := 0.0
	var finesse := 1.0
	var portee_m := 0.0  # plus loin que l'horizon de tant : le morceau est caché par la planète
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
var _taches_max := maxi(2, OS.get_processor_count() - 1)  # tout, le temps du premier chargement
var _mat_sol := ShaderMaterial.new()
var _mat_mer := ShaderMaterial.new()
var _reperes: Array[Dictionary] = []  ## Centre en 64 bits, rayon, finesse.
var _oeil_vu: Position  ## Où était l'œil au dernier découpage. Rien : à refaire.
var _horizon_m := 0.0


func _ready() -> void:
	_mat_sol.shader = preload("res://vue/planete.gdshader")
	_mat_mer.shader = preload("res://vue/mer.gdshader")
	_peindre_chemin()
	for p in Archipel.PITONS:
		_ajouter_repere(p.x, p.y, 1.3 * p.w)
	_ajouter_repere(Archipel.ILE2.x, Archipel.ILE2.y, Archipel.ILE2_RAYON_M)
	_ajouter_repere(Archipel.SOMMET.x, Archipel.SOMMET.y, 600.0, FINESSE_SOMMET)
	for face in 6:
		_racines.append(Noeud.new(Vector4i(face, 0, 0, 0)))
	soleil.global_basis = planete.repere_depart().basis * soleil.global_basis
	planete.recentre.connect(_on_recentre)
	_suivre_origine()


func _exit_tree() -> void:
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()


func _process(_delta: float) -> void:
	_recevoir()
	_regler_vue()
	var oeil := planete.position_de(camera.global_position)
	if _oeil_vu and _taches.is_empty() and _voulus.is_empty() and _ecart_m(oeil, _oeil_vu) < _pas_oeil_m(oeil):
		_taches_max = maxi(2, OS.get_processor_count() - 4)  # le paysage est prêt : le reste sert au jeu
		return
	_voulus.clear()
	nb_montres = 0
	_oeil_vu = oeil
	var altitude_m := maxf(oeil.rayon_m() - Relief.RAYON_M, 1.0) + _pas_oeil_m(oeil)
	_horizon_m = _vue_m(altitude_m)
	for racine in _racines:
		if racine.etat == Etat.PRET:
			_parcourir(racine, oeil)
		elif racine.etat == Etat.VIDE:
			racine.urgence = INF
			_voulus.append(racine)
	_lancer()


static func _ecart_m(a: Position, b: Position) -> float:
	return Vector3(a.x_m - b.x_m, a.y_m - b.y_m, a.z_m - b.z_m).length()


static func _pas_oeil_m(oeil: Position) -> float:
	return maxf(PAS_OEIL_M, PAS_OEIL_HAUTEUR * (oeil.rayon_m() - Relief.RAYON_M))


## Jusqu'où on voit la surface de la mer depuis cette altitude.
static func _vue_m(altitude_m: float) -> float:
	return sqrt(altitude_m * (2.0 * Relief.RAYON_M + altitude_m))


func nb_en_calcul() -> int:
	return _taches.size()


func _parcourir(noeud: Noeud, oeil: Position) -> void:
	var c := noeud.morceau.centre
	var dx := oeil.x_m - c.x_m
	var dy := oeil.y_m - c.y_m
	var dz := oeil.z_m - c.z_m
	var distance_m := sqrt(dx * dx + dy * dy + dz * dz)
	if distance_m > _horizon_m + noeud.portee_m:
		# Entièrement derrière l'horizon : ni dessiné, ni découpé.
		if not noeud.enfants.is_empty():
			_oublier_enfants(noeud)
		noeud.affiche.hide()
		return
	var eloignement := distance_m / (noeud.morceau.taille_m * noeud.finesse)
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
	noeud.finesse = _finesse(m)
	# Un sommet peut passer entre les mailles : on compte une maille de plus en hauteur, et le
	# relief le plus haut près des repères. Le morceau déborde aussi de son centre.
	var haut_m := maxf(0.0, m.plus_haut_m) + m.taille_m / Morceau.COTES
	noeud.portee_m = _vue_m(RELIEF_MAX_M if noeud.finesse > 1.0 else minf(haut_m, RELIEF_MAX_M)) + m.taille_m
	if m.plus_haut_m > FOND_CACHE_M or m.mer.is_empty():
		noeud.surfaces.append([_surface(m.sommets, m.normales, m.altitudes), _mat_sol])
	if not m.mer.is_empty():
		noeud.surfaces.append([_surface(m.mer, m.normales_mer, m.altitudes), _mat_mer])


## Un grand morceau peut passer entre les mailles un piton de 100 m : on le découpe plus tôt.
func _finesse(m: Morceau) -> float:
	for repere in _reperes:
		var p: Position = repere.position
		var ecart := Vector3(m.centre.x_m - p.x_m, m.centre.y_m - p.y_m, m.centre.z_m - p.z_m).length()
		if ecart < 0.75 * m.taille_m + repere.rayon_m:
			return repere.finesse
	return FINESSE_LARGE if m.plus_haut_m < -40.0 and m.id.y > 6 else 1.0


func _ajouter_repere(est: float, nord: float, rayon_m: float, finesse := FINESSE_REPERE) -> void:
	var d := Relief.direction(est, nord)
	_reperes.append({position = Position.new(d[0] * Relief.RAYON_M, d[1] * Relief.RAYON_M, d[2] * Relief.RAYON_M), rayon_m = rayon_m, finesse = finesse})


## Le chemin est trop étroit pour les sommets vus de loin : on le peint dans une image.
func _peindre_chemin() -> void:
	var chemin := planete.relief.archipel.chemin
	var cadre := Rect2(chemin[0].x, chemin[0].y, 0.0, 0.0)
	for p in chemin:
		cadre = cadre.expand(Vector2(p.x, p.y))
	var cote_m := maxf(cadre.size.x, cadre.size.y) + 60.0
	var coin := cadre.get_center() - Vector2.ONE * 0.5 * cote_m
	var pixel_m := cote_m / CHEMIN_PIXELS
	var image := Image.create(CHEMIN_PIXELS, CHEMIN_PIXELS, true, Image.FORMAT_R8)
	for i in chemin.size() - 1:
		var a := Vector2(chemin[i].x, chemin[i].y)
		var b := Vector2(chemin[i + 1].x, chemin[i + 1].y)
		var debut := Vector2i(((a.min(b) - coin) / pixel_m).floor()) - Vector2i.ONE * 8
		var fin := Vector2i(((a.max(b) - coin) / pixel_m).ceil()) + Vector2i.ONE * 8
		for y in range(debut.y, fin.y + 1):
			for x in range(debut.x, fin.x + 1):
				var q := coin + (Vector2(x, y) + Vector2(0.5, 0.5)) * pixel_m
				var ecart := q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))
				var force := 1.0 - smoothstep(Archipel.CHEMIN_LARGE_M - 1.0, TRACE_M, ecart)
				if force > image.get_pixel(x, y).r:
					image.set_pixel(x, y, Color(force, 0.0, 0.0))
	image.generate_mipmaps()
	_mat_sol.set_shader_parameter("chemin", ImageTexture.create_from_image(image))
	_mat_sol.set_shader_parameter("chemin_coin", coin)
	_mat_sol.set_shader_parameter("chemin_cote_m", cote_m)
	var base := planete.repere_depart().basis
	_mat_sol.set_shader_parameter("est", base.x)
	_mat_sol.set_shader_parameter("nord", -base.z)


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
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, noeud.surfaces[i][0])
			mesh.surface_set_material(i, noeud.surfaces[i][1])
		noeud.surfaces.clear()
		noeud.affiche = MeshInstance3D.new()
		noeud.affiche.mesh = mesh
		noeud.affiche.hide()
		noeud.affiche.position = planete.point_de(noeud.morceau.centre)
		add_child(noeud.affiche)
		noeud.etat = Etat.PRET
		_oeil_vu = null  # il reste à le montrer
		if Time.get_ticks_usec() - debut > TEMPS_ENVOI_USEC:
			return


func _on_recentre(_decalage: Vector3) -> void:
	_oeil_vu = null
	_suivre_origine()
	for racine in _racines:
		_replacer(racine)


func _suivre_origine() -> void:
	_mat_sol.set_shader_parameter("centre", planete.point_de(Position.new()))
	_mat_sol.set_shader_parameter("depart", planete.repere_depart().origin)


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
	camera.far = _vue_m(altitude_m) + _vue_m(RELIEF_MAX_M) + 5000.0
	var ciel := ambiance.environment.sky.sky_material as ShaderMaterial
	var cote := planete.repere_depart().basis.x
	cote = (cote - haut * cote.dot(haut)).normalized() if absf(cote.dot(haut)) < 0.99 else haut.cross(planete.repere_depart().basis.z).normalized()
	ciel.set_shader_parameter("haut", haut)
	ciel.set_shader_parameter("cote", cote)
	ciel.set_shader_parameter("air", exp(-altitude_m / HAUTEUR_AIR_M))
