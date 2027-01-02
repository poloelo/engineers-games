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
const Herbes := preload("res://vue/herbes.gd")
const Textures := preload("res://vue/textures.gd")
const Ciel := preload("res://vue/ciel.gd")

const FINESSE := 2.2  # on découpe un morceau plus proche que tant de fois sa taille
const FINESSE_FUSION := 2.5  # un peu plus loin, pour ne pas hésiter
const FINESSE_REPERE := 4.0  # fois plus fin sur ce qui se voit de loin : pitons, deuxième île
const FINESSE_SOMMET := 2.0
const FINESSE_LARGE := 0.5  # fois moins sur la mer profonde
const CHEMIN_PIXELS := 2048
const TRACE_M := 7.0  # plus large que le chemin : la terre pâle déborde dans la pente, sinon le bord le cache
const TEMPS_ENVOI_USEC := 2000  # par image, pour créer les surfaces prêtes
const RELIEF_MAX_M := 3000.0
const RELIEF_AUTRE_M := 7000.0  # les autres planètes ont des sommets plus hauts
const REPERE_M := 400.0  # sur une autre planète, le plan des textures suit le joueur tant qu'il est haut
const FOND_CACHE_M := -10.0  # la mer est opaque : plus bas que ça, le fond ne se dessine pas
const PAS_OEIL_M := 1.0  # on ne revoit le découpage que quand l'œil a bougé d'autant
const PAS_OEIL_HAUTEUR := 0.01  # ou de cette part de sa hauteur, en vol
const VOL_M := 3.0  # par image : au-delà, on vole vite

const FORMAT_SOL := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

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
	var herbe := PackedFloat32Array()
	var parent := PackedFloat64Array()  # hauteurs du morceau découpé, pour ne pas les recalculer

	func _init(id: Vector4i, rayon_m: float) -> void:
		morceau = Morceau.new(id, rayon_m)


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
var _ciel: Ciel
var _relief_max_m := RELIEF_MAX_M
var _repere := Transform3D()  ## Sur une autre planète : est, haut et sud, et le lieu, depuis son centre.
var _repere_ou := Position.new()


func _ready() -> void:
	_mat_sol.shader = preload("res://vue/planete.gdshader")
	_mat_mer.shader = preload("res://vue/mer.gdshader")
	Textures.brancher(_mat_sol)
	Textures.brancher(Herbes.matiere())
	_preparer()
	for face in 6:
		_racines.append(Noeud.new(Vector4i(face, 0, 0, 0), planete.sol.rayon_m))
	soleil.global_basis = planete.repere_depart().basis * soleil.global_basis
	planete.recentre.connect(_on_recentre)
	planete.change.connect(_recommencer)
	planete.astre_change.connect(_recommencer)
	_ciel = Ciel.new(planete, soleil, ambiance.environment)
	planete.change.connect(_ciel.oublier)
	_suivre_origine()


func _exit_tree() -> void:
	_attendre()
	_ciel.attendre()


func _attendre() -> void:
	for tache in _taches:
		WorkerThreadPool.wait_for_task_completion(tache)
	_taches.clear()


## Ce qui dépend du relief : l'image des chemins, et ce qui se voit de loin.
func _preparer() -> void:
	_reperes.clear()
	var fiche := planete.astres[planete.ici]
	_relief_max_m = RELIEF_AUTRE_M if planete.ici else RELIEF_MAX_M
	_mat_mer.set_shader_parameter("liquide", fiche.mer)
	RenderingServer.global_shader_parameter_set("monde_rayon_m", fiche.rayon_m)
	RenderingServer.global_shader_parameter_set("monde_teinte", Vector3(fiche.teinte.r, fiche.teinte.g, fiche.teinte.b))
	RenderingServer.global_shader_parameter_set("monde_sable", Vector3(fiche.sable.r, fiche.sable.g, fiche.sable.b))
	RenderingServer.global_shader_parameter_set("monde_neige_m", fiche.neige_m)
	if planete.ici:
		for mat: ShaderMaterial in [_mat_sol, Herbes.matiere()]:
			mat.set_shader_parameter("chemin_coin", Vector2(1e9, 1e9))  # pas de chemins
		for b in planete.sol.bouches:
			_reperes.append({position = Position.new(b[0] * fiche.rayon_m, b[1] * fiche.rayon_m, b[2] * fiche.rayon_m), rayon_m = 0.3 * b[3], finesse = FINESSE_SOMMET})
		_choisir_repere()
		return
	_peindre_chemins()
	var archipel := planete.relief.archipel
	for p in archipel.pitons:
		_ajouter_repere(p.x, p.y, 1.3 * p.w)
	_ajouter_repere(archipel.ile2.x, archipel.ile2.y, Archipel.ILE2_RAYON_M)
	_ajouter_repere(archipel.sommet.x, archipel.sommet.y, 600.0, FINESSE_SOMMET)


func _recommencer() -> void:
	_attendre()
	for racine in _racines:
		_oublier_enfants(racine)
		if racine.affiche:
			racine.affiche.queue_free()
	_racines.clear()
	for face in 6:
		_racines.append(Noeud.new(Vector4i(face, 0, 0, 0), planete.sol.rayon_m))
	_oeil_vu = null
	_taches_max = OS.get_processor_count()
	_preparer()
	_suivre_origine()


func _process(_delta: float) -> void:
	_recevoir()
	_regler_vue()
	var oeil := planete.locale_de(camera.global_position)
	if _oeil_vu and _taches.is_empty() and _voulus.is_empty() and _ecart_m(oeil, _oeil_vu) < _pas_oeil_m(oeil):
		_taches_max = maxi(2, OS.get_processor_count() - 4)  # le paysage est prêt : le reste sert au jeu
		_ciel.peindre_si_besoin()
		return
	if _oeil_vu and _ecart_m(oeil, _oeil_vu) > VOL_M:
		_taches_max = maxi(2, OS.get_processor_count() - 1)  # en vol rapide, le sol passe avant le reste
	_voulus.clear()
	nb_montres = 0
	_oeil_vu = oeil
	var altitude_m := maxf(oeil.rayon_m() - planete.sol.rayon_m, 1.0) + _pas_oeil_m(oeil)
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


func _pas_oeil_m(oeil: Position) -> float:
	return maxf(PAS_OEIL_M, PAS_OEIL_HAUTEUR * (oeil.rayon_m() - planete.sol.rayon_m))


## Jusqu'où on voit la surface de la mer depuis cette altitude.
func _vue_m(altitude_m: float) -> float:
	return sqrt(altitude_m * (2.0 * planete.sol.rayon_m + altitude_m))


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
	if noeud.morceau.id.y < planete.sol.niveau_fin and eloignement < (FINESSE if noeud.enfants.is_empty() else FINESSE_FUSION):
		if noeud.enfants.is_empty():
			var id := noeud.morceau.id
			for k in 4:
				noeud.enfants.append(Noeud.new(Vector4i(id.x, id.y + 1, 2 * id.z + (k & 1), 2 * id.w + (k >> 1)), planete.sol.rayon_m))
				noeud.enfants[k].parent = noeud.morceau.hauteurs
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
	m.calculer(planete.sol, noeud.parent)
	noeud.parent = PackedFloat64Array()
	noeud.finesse = _finesse(m)
	# Un sommet peut passer entre les mailles : on compte une maille de plus en hauteur, et le
	# relief le plus haut près des repères. Le morceau déborde aussi de son centre.
	var haut_m := maxf(0.0, m.plus_haut_m) + m.taille_m / Morceau.COTES
	noeud.portee_m = _vue_m(_relief_max_m if noeud.finesse > 1.0 else minf(haut_m, _relief_max_m)) + m.taille_m
	if m.plus_haut_m > FOND_CACHE_M or m.mer.is_empty():
		noeud.surfaces.append([_surface(m.sommets, m.normales, m.altitudes, m), _mat_sol])
		if m.id.y == planete.sol.niveau_fin:
			noeud.herbe = Herbes.semer(m)
	if not m.mer.is_empty():
		noeud.surfaces.append([_surface(m.mer, m.normales_mer, m.fonds), _mat_mer])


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


## Les chemins et les rivières sont trop étroits pour les sommets vus de loin : on les peint dans une
## image, chemins en rouge, rivières en vert.
func _peindre_chemins() -> void:
	var cadre := Rect2()
	for trace in planete.relief.archipel.traces:
		for p in trace:
			cadre = cadre.expand(Vector2(p.x, p.y))
	var cote_m := maxf(cadre.size.x, cadre.size.y) + 60.0
	var coin := cadre.get_center() - Vector2.ONE * 0.5 * cote_m
	var pixel_m := cote_m / CHEMIN_PIXELS
	var octets := PackedByteArray()
	octets.resize(2 * CHEMIN_PIXELS * CHEMIN_PIXELS)
	var rayon := ceili(TRACE_M / pixel_m)
	var traits: Array[Array] = []
	for trace in planete.relief.archipel.traces:
		traits.append([trace, 0, 1.2])
	for r in planete.relief.rivieres.liste:
		if Vector2(r.points[0].x, r.points[0].y).length() < 1.4 * Archipel.ILE_M:
			traits.append([r.points, 1, r.larges[r.larges.size() / 2]])
	for trait_: Array in traits:
		var trace: PackedVector3Array = trait_[0]
		for i in trace.size() - 1:
			var a := (Vector2(trace[i].x, trace[i].y) - coin) / pixel_m
			var b := (Vector2(trace[i + 1].x, trace[i + 1].y) - coin) / pixel_m
			var debut := Vector2i(a.min(b).floor()) - Vector2i.ONE * rayon
			var fin := Vector2i(a.max(b).ceil()) + Vector2i.ONE * rayon
			for y in range(maxi(0, debut.y), mini(CHEMIN_PIXELS, fin.y + 1)):
				for x in range(maxi(0, debut.x), mini(CHEMIN_PIXELS, fin.x + 1)):
					var q := Vector2(x + 0.5, y + 0.5)
					var ecart := q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) * pixel_m
					var force := int(255.0 * (1.0 - smoothstep(trait_[2], TRACE_M, ecart)))
					var k: int = 2 * (y * CHEMIN_PIXELS + x) + trait_[1]
					if force > octets[k]:
						octets[k] = force
	var image := Image.create_from_data(CHEMIN_PIXELS, CHEMIN_PIXELS, false, Image.FORMAT_RG8, octets)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	for mat: ShaderMaterial in [_mat_sol, Herbes.matiere()]:
		mat.set_shader_parameter("chemin", texture)
		mat.set_shader_parameter("chemin_coin", coin)
		mat.set_shader_parameter("chemin_cote_m", cote_m)


## sol : le morceau, pour le sol. Rien pour la mer.
func _surface(sommets: PackedVector3Array, normales: PackedVector3Array, altitudes: PackedVector2Array, sol: Morceau = null) -> Array:
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = sommets
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_TEX_UV] = altitudes
	tableaux[Mesh.ARRAY_INDEX] = sol.triangles() if sol else Morceau.indices
	if sol:
		tableaux[Mesh.ARRAY_COLOR] = sol.milieux
		tableaux[Mesh.ARRAY_TEX_UV2] = sol.laves
		tableaux[Mesh.ARRAY_CUSTOM0] = sol.milieux2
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
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, noeud.surfaces[i][0], [], {},
					FORMAT_SOL if noeud.surfaces[i][1] == _mat_sol else 0)
			mesh.surface_set_material(i, noeud.surfaces[i][1])
		noeud.surfaces.clear()
		noeud.affiche = MeshInstance3D.new()
		noeud.affiche.mesh = mesh
		if not noeud.herbe.is_empty():
			noeud.affiche.add_child(Herbes.afficher(noeud.herbe))
			noeud.herbe = PackedFloat32Array()
		noeud.affiche.hide()
		noeud.affiche.position = planete.point_local(noeud.morceau.centre)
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
	# Lus par tous les shaders du monde : voir vue/peinture.gdshaderinc.
	var depart := planete.repere_depart() if planete.ici == 0 else Transform3D(_repere.basis, planete.point_local(_repere_ou))
	RenderingServer.global_shader_parameter_set("monde_centre", planete.point_local(Position.new()))
	RenderingServer.global_shader_parameter_set("monde_depart", depart.origin)
	RenderingServer.global_shader_parameter_set("monde_est", depart.basis.x)
	RenderingServer.global_shader_parameter_set("monde_nord", -depart.basis.z)


func _replacer(noeud: Noeud) -> void:
	if noeud.affiche:
		noeud.affiche.position = planete.point_local(noeud.morceau.centre)
	for enfant in noeud.enfants:
		_replacer(enfant)


## Ailleurs, il n'y a pas d'atelier : les textures se posent sur un plan pris sous le joueur.
## Il ne bouge plus près du sol, sinon elles glisseraient.
func _choisir_repere() -> void:
	var p := planete.locale_de(camera.global_position)
	var r := p.rayon_m()
	var haut := Vector3(p.x_m / r, p.y_m / r, p.z_m / r)
	_repere.basis = Basis(Quaternion(Vector3.UP, haut)) if haut.y > -0.99 else Basis(Vector3.RIGHT, PI)
	var bas := planete.sol.rayon_m + 30.0  # comme l'atelier, à 30 m
	_repere_ou = Position.new(p.x_m / r * bas, p.y_m / r * bas, p.z_m / r * bas)


## Le ciel et la portée de la caméra suivent l'altitude.
func _regler_vue() -> void:
	var haut := planete.haut_en(camera.global_position)
	var altitude_m := maxf(planete.altitude_m(camera.global_position), 1.0)
	var hauteur_m := altitude_m - maxf(0.0, planete.altitude_sol_m(camera.global_position))
	camera.near = clampf(0.02 * hauteur_m, 0.05, 1000.0)
	# Jusqu'à l'horizon, plus les sommets qui dépassent derrière.
	camera.far = _vue_m(altitude_m) + _vue_m(_relief_max_m) + 5000.0
	var ecart_m := (planete.point_local(_repere_ou) - camera.global_position).length() if planete.ici else 0.0
	if ecart_m > (0.25 if hauteur_m > REPERE_M else 0.6) * planete.sol.rayon_m + 2.0 * altitude_m:
		_choisir_repere()
		_suivre_origine()
	_ciel.suivre(camera.global_position, haut, altitude_m, not _racines.all(func(n: Noeud) -> bool: return n.etat == Etat.PRET))
