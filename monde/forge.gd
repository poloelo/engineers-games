extends Node3D
## L'atelier de forge. Le joueur s'y installe avec E : un foyer à gauche, l'enclume devant, la forme à droite.
## La plaque et tout ce qui lui arrive sont dans sim/tole.gd. Ici : où elle est, ce que fait la main.
##
## Cliquer un poste y porte la plaque. Sur l'enclume : maintenir pour lever la masse, lâcher pour frapper.
## Sur la forme : pousser la plaque pour la rouler ; roulée, maintenir pour chauffer la couture.
## L'anneau la scanne. Le tas donne une plaque neuve. Clic droit : du feu à l'enclume et retour.
## Une pièce finie emporte son cuivre : il en faut d'autre pour la suivante, que fournir() va chercher autour.
##
## Repère : origine au sol, au milieu de l'enclume. Le forgeron est du côté +Z et regarde vers -Z.

const Tole := preload("res://sim/tole.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Etagere := preload("res://sim/etagere.gd")
const Formes := preload("res://monde/formes.gd")
const Cage := preload("res://monde/cage.gd")

signal entree
signal sortie
signal frappe(bilan: Dictionary, ou: Vector3)
signal deplacee(vers: int)
signal refusee
signal relevee(piece: PieceForgee)  ## Le scanner a fini : il reste à lui donner un nom.
signal faite(piece: PieceForgee)

const ENCLUME := Vector3(0.0, 0.82, 0.0)
const FOYER := Vector3(-1.2, 0.0, -0.1)
const BRAISES := Vector3(-1.2, 0.69, -0.1)
const FORME := Vector3(1.2, 1.02, -0.05)
const TAS := Vector3(-1.05, 0.0, 0.85)
const POSTES := {  # centre, demi-taille
	"feu": [Vector3(-1.2, 0.45, -0.1), Vector3(0.62, 0.5, 0.62)],
	"enclume": [Vector3(0.0, 0.55, 0.0), Vector3(0.46, 0.32, 0.38)],
	"anneau": [Vector3(1.78, 0.98, -0.05), Vector3(0.10, 0.32, 0.26)],
	"forme": [Vector3(1.2, 0.68, -0.05), Vector3(0.44, 0.48, 0.26)],
	"tas": [Vector3(-1.05, 0.12, 0.85), Vector3(0.28, 0.16, 0.22)],
}
const CAGE := Transform3D(Basis(Vector3.UP, -0.5), Vector3(3.7, 0.0, 0.55))
const FRONT_M := 4.6
const PROFOND_M := 2.9

const PRECHAUFFEE_K := 850.0  # la plaque neuve attend déjà au bord du feu
const LEVER_S := 0.55
const ENERGIE_MIN_J := 30.0
const ENERGIE_MAX_J := 350.0
const REPOS_M := 0.10  # la masse flotte au-dessus de la plaque
const LEVEE_M := 0.55
const MAIN_RETIENT := 0.12  # part du rebond que le bras laisse voir
const TRAJET_S := 0.4
const PENCHE_M := 0.45
const SECOUSSE_M := 0.012
const ROULER_PAR_M := 1.15
const ROULER_MAX_S := 2.2  # tours par seconde que la main peut donner
const SCAN_S := 1.7

var tole: Tole
var ouverte := false
var vide := false  ## Plus de plaque : il faut apporter du cuivre.
var creuset_kg := 0.0  ## Les chutes et ce qui a coulé, ici et à la cage. Simplification : rien ne se perd en refondant.
var fournir: Callable  ## (kg) -> bool : du cuivre pris autour de l'atelier. Sans elle, il n'en manque jamais.
var cage := Cage.new()  ## La cage à marteaux, à côté de l'abri.
var survol := ""  ## Le poste sous la souris.
var visee := Vector2.INF  ## Le point de la plaque sous la souris, en mètres.
var levee := 0.0  ## De 0 à 1.
var hauteur_m := REPOS_M  ## De la face de la masse à la plaque.
var chalumeau := false
var trajet := 1.0  ## 0 : la plaque quitte un poste. 1 : elle est arrivée.
var depart := Tole.Lieu.ENCLUME
var scan := -1.0  ## De 0 à 1 pendant que l'anneau passe.
var en_attente: PieceForgee  ## Scannée, pas encore nommée.
var souris_px := Vector2.ZERO
var camera := Camera3D.new()
var secousse := 0.0  ## Le coup dans les bras, de 0 à 1.

var _joueur: Node3D
var _plaques: Array[Node3D] = []  # celles du tas
var _camera_avant: Camera3D
var _appuie := false
var _tombe := false
var _vitesse_m_s := 0.0
var _energie_j := 0.0
var _cible := Vector2.ZERO
var _main_rouler := 0.0
var _penche := 0.0


func _ready() -> void:
	camera.fov = 42.0
	camera.near = 0.05
	camera.far = 60000.0
	add_child(camera)
	_cadrer(1.0)
	_batir()
	cage.transform = CAGE
	cage.forge = self
	add_child(cage)
	neuve()
	set_process_input(false)


func _batir() -> void:
	var corps := Formes.corps("forge")
	Formes.piece(corps, "forge_abri")
	Formes.piece(corps, "forge_enclume")
	Formes.piece(corps, "forge_foyer", Formes.en(FOYER.x, FOYER.y, FOYER.z))
	Formes.piece(corps, "forge_chevalet", Formes.en(FORME.x, 0.0, FORME.z))
	for p: Array in [[Vector3(0.9, 0.82, 0.72), Vector3(0.0, 0.41, 0.0)], [Vector3(1.2, 0.8, 1.2), FOYER + Vector3(0.0, 0.4, 0.0)],
			[Vector3(1.0, 1.1, 0.6), Vector3(FORME.x, 0.55, FORME.z)]]:
		var b := BoxShape3D.new()
		b.size = p[0]
		Formes.solide(corps, b, Transform3D(Basis(), p[1]))
	for x: float in [-2.05, 2.05]:
		for z: float in [-1.25, 1.25]:
			var b := BoxShape3D.new()
			b.size = Vector3(0.18, 2.6, 0.18)
			Formes.solide(corps, b, Formes.en(x, 1.3, z))
	# Trois plaques brutes empilées, pour en reprendre une.
	for i in 3:
		_plaques.append(Formes.boite(corps, Vector3(0.36, 0.014, 0.28), Formes.CUIVRE.darkened(0.12 * i), Transform3D(Basis(Vector3.UP, 0.2 + 0.25 * i), TAS + Vector3(0.0, 0.21 + 0.018 * i, 0.0)), false))
	Formes.boite(corps, Vector3(0.44, 0.2, 0.34), Formes.BOIS, Transform3D(Basis(Vector3.UP, 0.2), TAS + Vector3(0.0, 0.1, 0.0)))
	# Pour s'installer, on peut viser n'importe où dans l'abri, debout et le regard droit devant aussi.
	var volume := Formes.corps("forge", Formes.VISABLE)
	var v := BoxShape3D.new()
	v.size = Vector3(3.9, 2.3, 1.5)
	Formes.solide(volume, v, Formes.en(0.0, 1.15, 0.0))
	add_child(corps)
	add_child(volume)


## Ce qu'il y a dans le creuset, et le reste apporté par le joueur. Faux, et rien ne bouge, s'il en manque.
func prendre_cuivre(kg: float) -> bool:
	var manque := kg - creuset_kg
	if manque > 1e-6 and fournir.is_valid() and not fournir.call(manque):
		return false
	creuset_kg = maxf(0.0, creuset_kg - kg)
	return true


## Une plaque brute, déjà dans le feu. L'ancienne est rendue à la fonte, avec ce qui en a coulé.
func neuve() -> void:
	if tole and not vide:
		creuset_kg += tole.masse_totale_kg() + tole.coule_kg
	vide = not prendre_cuivre(Tole.MASSE_KG)
	for p in _plaques:
		p.visible = not vide
	tole = Tole.new(PRECHAUFFEE_K)
	tole.lieu = Tole.Lieu.FEU
	depart = Tole.Lieu.FEU
	trajet = 1.0
	scan = -1.0
	en_attente = null


# --- S'installer, partir ---

## Le joueur est à la forge ou à sa cage.
func occupee() -> bool:
	return ouverte or cage.ouverte


func entrer(joueur: Node3D) -> void:
	if ouverte:
		return
	ouverte = true
	_joueur = joueur
	_figer(true)
	_camera_avant = get_viewport().get_camera_3d()
	camera.make_current()
	if vide:
		neuve()
	_cadrer(1.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process_input(true)
	entree.emit()


func sortir() -> void:
	if not ouverte:
		return
	ouverte = false
	_lacher()
	_figer(false)
	if is_instance_valid(_camera_avant):
		_camera_avant.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	set_process_input(false)
	sortie.emit()


func _figer(oui: bool) -> void:
	if _joueur:
		_joueur.velocity = Vector3.ZERO
		_joueur.set_physics_process(not oui)
		_joueur.set_process_unhandled_input(not oui)


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if en_attente:
			return  # le clavier écrit son nom
		if event.physical_keycode in [KEY_ESCAPE, KEY_E]:
			sortir()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		souris_px = event.position
		if _appuie and tole.lieu == Tole.Lieu.FORME and tole.roule < 1.0:
			_main_rouler -= event.relative.y * _metres_par_pixel() * ROULER_PAR_M
	elif event is InputEventMouseButton and not en_attente:
		souris_px = event.position
		_viser()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				presser()
			else:
				_lacher()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			porter(Tole.Lieu.ENCLUME if tole.lieu == Tole.Lieu.FEU else Tole.Lieu.FEU)


func presser() -> void:
	if scan >= 0.0 or trajet < 1.0 or vide and survol != "tas":
		return
	match survol:
		"feu":
			porter(Tole.Lieu.FEU)
		"enclume":
			if tole.lieu == Tole.Lieu.ENCLUME:
				_appuie = true
			else:
				porter(Tole.Lieu.ENCLUME)
		"forme":
			if tole.lieu == Tole.Lieu.FORME:
				_appuie = true
				_main_rouler = 0.0
			else:
				porter(Tole.Lieu.FORME)
		"anneau":
			scanner()
		"tas":
			neuve()
			if vide:
				refusee.emit()
			else:
				deplacee.emit(Tole.Lieu.FEU)


func _lacher() -> void:
	if _appuie and tole.lieu == Tole.Lieu.ENCLUME and not _tombe:
		_tombe = true
		_cible = visee
		_energie_j = lerpf(ENERGIE_MIN_J, ENERGIE_MAX_J, levee)
		_vitesse_m_s = 0.0
	_appuie = false
	chalumeau = false


## Brasée, elle ne peut plus être remise à plat.
func porter(vers: int) -> void:
	if vide or tole.lieu == vers or trajet < 1.0 or scan >= 0.0:
		return
	if tole.est_entamee():
		refusee.emit()
		return
	depart = tole.lieu
	tole.lieu = vers
	tole.roule = 0.0
	trajet = 0.0
	_appuie = false
	_tombe = false
	deplacee.emit(vers)


func scanner() -> void:
	if tole.lieu != Tole.Lieu.FORME or tole.roule < 1.0:
		refusee.emit()
		return
	scan = 0.0


## Le joueur a donné un nom : la pièce va sur l'étagère du monde bleu.
func nommer(nom: String) -> void:
	if en_attente == null:
		return
	var piece := en_attente
	piece.nom = nom
	Etagere.ranger(piece)
	_emporter(piece)
	neuve()
	faite.emit(piece)


func renoncer() -> void:
	en_attente = null


## La pièce part avec son cuivre. Ce qui a coulé reste au creuset.
func _emporter(piece: PieceForgee) -> void:
	creuset_kg += maxf(0.0, tole.masse_totale_kg() + tole.coule_kg - piece.masse_tole_kg)
	vide = true


## Simplification : la pièce en cours n'est pas gardée, son cuivre si. On retrouve une plaque brute.
func etat() -> Dictionary:
	return {"creuset_kg": creuset_kg, "vide": vide, "cage_vide": cage.vide}


func reprendre(e: Dictionary) -> void:
	creuset_kg = e.get("creuset_kg", 0.0)
	vide = e.get("vide", false)
	cage.vide = e.get("cage_vide", false)
	for p in _plaques:
		p.visible = not vide


# --- Le temps ---

func _physics_process(delta: float) -> void:
	if vide:
		if ouverte:
			_viser()
			_cadrer(1.0 - exp(-5.0 * delta))
		return
	if not ouverte and tole.plus_chaud_k() < Tole.T_AIR_K + 15.0:
		return
	if not ouverte and tole.lieu == Tole.Lieu.FEU:
		return  # personne n'active le feu : la plaque attend au bord
	trajet = minf(1.0, trajet + delta / TRAJET_S)
	_viser()
	_rouler(delta)
	chalumeau = _appuie and tole.lieu == Tole.Lieu.FORME and tole.roule >= 1.0 and not tole.est_fermee() and visee.is_finite()
	tole.avancer(delta, visee if chalumeau else Vector2.INF)
	_marteau(delta)
	if scan >= 0.0:
		scan += delta / SCAN_S
		if scan >= 1.0:
			scan = -1.0
			en_attente = tole.scanner()
			relevee.emit(en_attente)
	_cadrer(1.0 - exp(-5.0 * delta))


## La masse monte tant qu'on tient, tombe quand on lâche, puis rebondit de ce que le cuivre n'a pas pris.
func _marteau(delta: float) -> void:
	if tole.lieu != Tole.Lieu.ENCLUME or trajet < 1.0:
		levee = 0.0
		hauteur_m = REPOS_M
		_tombe = false
		return
	if _tombe:
		# Elle arrive avec la vitesse de son énergie, après être tombée de sa hauteur.
		var vise := sqrt(2.0 * _energie_j / Tole.MARTEAU_KG)
		var haut := REPOS_M + LEVEE_M * levee
		_vitesse_m_s = minf(vise, _vitesse_m_s + vise * vise / (2.0 * haut) * delta)
		hauteur_m -= maxf(_vitesse_m_s, 0.5) * delta
		if hauteur_m > 0.0:
			return
		hauteur_m = 0.0
		_tombe = false
		levee = 0.0
		var bilan := {"touche": false, "absorbe_j": 0.0, "rebond_j": _energie_j, "ecrase": 0.0, "temperature_k": Tole.T_AIR_K, "epaisseur_m": 0.0}
		if _cible.is_finite():
			bilan = tole.frapper(_cible, _energie_j)
		bilan.energie_j = _energie_j
		_vitesse_m_s = sqrt(2.0 * bilan.rebond_j * MAIN_RETIENT / Tole.MARTEAU_KG)
		secousse = maxf(secousse, _energie_j / ENERGIE_MAX_J)
		frappe.emit(bilan, sur_enclume(_cible if _cible.is_finite() else Vector2.ZERO))
		return
	if _appuie:
		levee = minf(1.0, levee + delta / LEVER_S)
		hauteur_m = lerpf(hauteur_m, REPOS_M + LEVEE_M * levee, 1.0 - exp(-18.0 * delta))
		_vitesse_m_s = 0.0
		return
	_vitesse_m_s -= 9.81 * delta
	hauteur_m += _vitesse_m_s * delta
	if hauteur_m <= REPOS_M and _vitesse_m_s < 0.0:
		_vitesse_m_s = 0.0
		hauteur_m = lerpf(hauteur_m, REPOS_M, 1.0 - exp(-14.0 * delta))


func _rouler(delta: float) -> void:
	if _main_rouler == 0.0:
		return
	var part := clampf(_main_rouler, -ROULER_MAX_S * delta, ROULER_MAX_S * delta)
	_main_rouler = 0.0
	tole.rouler(part)
	if tole.roule >= 1.0:
		_appuie = false  # la main lâche la plaque avant de prendre le chalumeau


# --- Où sont les choses ---

## Un point de la plaque posée sur l'enclume.
func sur_enclume(p: Vector2) -> Vector3:
	return ENCLUME + Vector3(p.x, 0.0, p.y)


## Inclinaison de la couture vers le forgeron, quand le tube est fermé.
func tourne_rad() -> float:
	return 0.55 * smoothstep(0.9, 1.0, tole.roule)


## Le haut du tube, là où passe la couture.
func place_couture(part: float) -> Vector3:
	var r := tole.rayon_m()
	var a := tourne_rad()
	return FORME + Vector3((part - 0.5) * tole.longueur_m(), r * cos(a), r * sin(a))


func _metres_par_pixel() -> float:
	return 2.0 * camera.position.distance_to(FORME) * tan(0.5 * deg_to_rad(camera.fov)) / get_viewport().get_visible_rect().size.y


func _rayon_souris() -> Array[Vector3]:
	var vers := global_transform.affine_inverse()
	var debut := vers * camera.project_ray_origin(souris_px)
	return [debut, (vers.basis * camera.project_ray_normal(souris_px)).normalized()]


func _viser() -> void:
	survol = ""
	visee = Vector2.INF
	if not ouverte:
		return
	var rayon := _rayon_souris()
	# La plaque d'abord : elle dépasse parfois de l'enclume.
	if tole.lieu == Tole.Lieu.ENCLUME:
		var p: Variant = Plane(Vector3.UP, ENCLUME.y).intersects_ray(rayon[0], rayon[1])
		if p != null:
			var ici := Vector2(p.x, p.z)
			if tole.cadre().grow(0.05).has_point(ici):
				visee = ici
				survol = "enclume"
				return
	elif tole.lieu == Tole.Lieu.FORME and tole.roule >= 1.0:
		var haut := place_couture(0.5)
		var n := Vector3(0.0, cos(tourne_rad()), sin(tourne_rad()))
		var p: Variant = Plane(n, haut).intersects_ray(rayon[0], rayon[1])
		if p != null:
			var ecart: float = (p - haut).dot(Vector3(0.0, -n.z, n.y))
			if absf(p.x - haut.x) < 0.5 * tole.longueur_m() + 0.03 and absf(ecart) < 0.09:
				visee = tole.couture(0.5) + Vector2(ecart, p.x - haut.x)
				survol = "forme"
				return
	var proche := INF
	for nom: String in POSTES:
		var boite := AABB(POSTES[nom][0] - POSTES[nom][1], 2.0 * POSTES[nom][1])
		var ou: Variant = boite.intersects_ray(rayon[0], rayon[1])
		if ou == null:
			continue
		if nom == "anneau":
			survol = nom  # il dépasse derrière la forme : dès qu'on le voit, on peut le cliquer
			return
		if rayon[0].distance_to(ou) < proche:
			proche = rayon[0].distance_to(ou)
			survol = nom


## La vue se penche vers le poste où est la plaque.
func _cadrer(part: float) -> void:
	var ou := Vector3(0.04, 1.66, 0.86)
	var vers := Vector3(0.02, 0.83, 0.0)
	if tole and tole.lieu == Tole.Lieu.FORME:
		ou = Vector3(1.20, 1.74, 0.76)
		vers = Vector3(1.23, 1.0, 0.0)
	elif tole and tole.lieu == Tole.Lieu.FEU:
		ou = Vector3(-0.72, 1.78, 1.02)
		vers = Vector3(-0.80, 0.74, -0.04)
	# La tête suit la souris quand elle va vers un bord : les postes voisins sont juste à côté.
	if ouverte and not _appuie:
		_penche = clampf(2.0 * souris_px.x / get_viewport().get_visible_rect().size.x - 1.0, -1.0, 1.0)
	var ecart := PENCHE_M * signf(_penche) * smoothstep(0.6, 1.0, absf(_penche))
	ou.x += ecart
	vers.x += 1.3 * ecart
	var voulu := Transform3D(Basis.looking_at(vers - ou, Vector3.UP), ou)
	camera.transform = camera.transform.interpolate_with(voulu, part)
	secousse *= exp(-9.0 * get_physics_process_delta_time())
	camera.v_offset = SECOUSSE_M * secousse * cos(40.0 * Time.get_ticks_msec() / 1000.0)
