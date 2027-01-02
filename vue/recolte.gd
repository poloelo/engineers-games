extends Node3D
## Ce qu'on voit et entend de la récolte : l'outil en main, les copeaux, la poussière, les feuilles,
## les bruits, et la jauge du sac. Tout vient des énergies et des masses que donne monde/recolte.gd.

const Recolte := preload("res://monde/recolte.gd")
const Outil := preload("res://sim/outil.gd")
const Outils := preload("res://vue/outils.gd")
const Bruits := preload("res://vue/bruits.gd")
const Formes := preload("res://monde/formes.gd")
const Arbres := preload("res://monde/arbres.gd")
const Personnage := preload("res://vue/personnage.gd")

const COPEAU := Color(0.93, 0.76, 0.52)
const POUSSIERE := Color(0.80, 0.77, 0.70)
const VOIX := 14
const SAC_S := 3.0
const COUDE := Vector3(0.50, -0.80, -0.05)  # dans le repère de la caméra
const POIGNET_M := 0.14
const AVANT_BRAS := Vector3(0.0, -0.585, 0.811)  # dans le modèle du bras, de la main vers le coude, à plat sur le manche

@export var recolte: Recolte
@export var camera: Camera3D
@export var calque: Control

var _outils := {}
var _bras := Node3D.new()
var _main := Node3D.new()  # le gant et la manche du personnage, autour du manche de l'outil
var _voix: Array[AudioStreamPlayer3D] = []
var _suivante := 0
var _pose := Transform3D()
var _depart := Transform3D()  # la pose au moment où le coup est parti, ou reparti
var _etat := Outil.REPOS
var _vise_m := 1.3
var _recul := Vector2.ZERO
var _recul_v := Vector2.ZERO
var _sac_s := 0.0
var _reprise := 0.0


func _ready() -> void:
	camera.add_child(_bras)
	camera.add_child(_main)
	_main.hide()
	recolte.jeu.aspect_change.connect(_ganter)
	_ganter()
	for nom: String in Recolte.OUTILS:
		var m := Outils.creer(nom)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.hide()
		_bras.add_child(m)
		_outils[nom] = m
	Bruits.son("prise")
	for i in VOIX:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 9.0
		v.max_distance = 400.0
		add_child(v)
		_voix.append(v)
	_pose = _repos()
	_depart = _pose
	recolte.coup.connect(_sur_coup)
	recolte.craque.connect(_sur_craque)
	recolte.tombe.connect(_sur_tombe)
	recolte.detache.connect(_sur_detache)
	recolte.ronge.connect(_sur_ronge)
	recolte.choc.connect(_sur_choc)
	recolte.feuilles.connect(_sur_feuilles)
	recolte.pris.connect(_sur_pris)
	recolte.dans_le_vide.connect(func() -> void: _jouer("souffle", camera.global_position - camera.global_basis.z, 0.35))
	calque.draw.connect(_dessiner)


# --- L'outil en main ---

## Vue d'une autre caméra, derrière le personnage ou à la forge, la main flotterait dans l'air.
func _main_montree() -> bool:
	return camera.current and not recolte.mains_prises()


func _ganter() -> void:
	for n in _main.get_children():
		n.queue_free()
	_main.add_child(Personnage.bras(recolte.jeu.personnage))


## Étire le long de l'avant-bras, sans bouger le poignet.
static func _etirer(k: float) -> Transform3D:
	var d := Vector3(0.10, -0.26, 0.36).normalized()
	var b := Basis(Vector3.RIGHT + d * d.x * (k - 1.0), Vector3.UP + d * d.y * (k - 1.0), Vector3.BACK + d * d.z * (k - 1.0))
	return Transform3D(b, -d * POIGNET_M * (k - 1.0))


## La main serre le manche, l'avant-bras va vers le coude.
func _serrer() -> void:
	var manche := _bras.basis.y.normalized()
	var coude := COUDE - _bras.position
	coude = (coude - manche * coude.dot(manche)).normalized()
	var modele := Basis(Vector3.RIGHT, AVANT_BRAS, Vector3.RIGHT.cross(AVANT_BRAS))
	_main.transform = Transform3D(Basis(manche, coude, manche.cross(coude)) * modele.inverse(), _bras.position)
	# Bras tendu, la manche continue jusqu'au coude : on l'allonge depuis le poignet, sinon on en verrait le bout.
	var manche_veste: Node3D = _main.get_child(-1).find_child("veste_manche", true, false)
	var longueur := clampf(_bras.position.distance_to(COUDE) / 0.30, 1.0, 4.0)
	manche_veste.transform = _etirer(longueur)


## Où est la main, où va le manche, où regarde le tranchant. Dans le repère de la caméra.
static func _poser(main: Vector3, manche: Vector3, tranchant: Vector3) -> Transform3D:
	var y := manche.normalized()
	var z := tranchant.cross(y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), main)


func _repos() -> Transform3D:
	return _poser(Vector3(0.38, -0.50, -0.62), Vector3(-0.10, 0.82, -0.56), Vector3(-0.35, -0.3, -1.0))


func _levee() -> Transform3D:
	return _poser(Vector3(0.44, -0.26, -0.74), Vector3(0.34, 0.90, 0.12), Vector3(-0.5, 0.5, -0.7))


func _au_but() -> Transform3D:
	var manche := Vector3(-0.30, 0.22, -0.92).normalized()
	return _poser(Vector3(0.0, 0.0, -_vise_m) - manche * Outils.TETE_M + Vector3(0.10, 0.03, 0.10), manche, Vector3(-0.86, -0.40, -0.10))


func _process(duree: float) -> void:
	_sac_s = maxf(0.0, _sac_s - duree)
	# La tête de la caméra encaisse une part du choc, comme un ressort amorti.
	_recul_v += (-_recul * 420.0 - _recul_v * 26.0) * duree
	_recul += _recul_v * duree
	camera.h_offset = _recul.x
	camera.v_offset = _recul.y
	_habiller()
	for nom: String in _outils:
		_outils[nom].visible = nom == recolte.en_main and _main_montree()
	_main.visible = recolte.en_main != "" and _main_montree()
	if not recolte.en_main:
		_pose = _repos().translated(Vector3(0.0, -0.4, 0.0))
		return
	var o: Outil = recolte.outils[recolte.en_main]
	if o.etat != _etat:
		_depart = _pose
		_reprise = 0.0
		_etat = o.etat
		if o.etat == Outil.ABAT:
			var v := recolte.viser()
			_vise_m = clampf(camera.global_position.distance_to(v.position) if v else 1.5, 0.75, 1.9)
			_jouer("souffle", camera.global_position - camera.global_basis.z, 0.12 + 0.18 * o.levee_m / Outil.COURSE_MAX_M, 1.9 / sqrt(o.tete_kg))
	var but := _repos()
	match o.etat:
		Outil.LEVE:
			but = _repos().interpolate_with(_levee(), smoothstep(0.0, 1.0, o.course_m / Outil.COURSE_MAX_M))
			_pose = _pose.interpolate_with(but, 1.0 - exp(-18.0 * duree))
		Outil.ABAT:
			_pose = _depart.interpolate_with(_au_but(), 1.0 - o.course_m / maxf(0.01, o.levee_m))
		_:
			_reprise += duree
			_pose = _depart.interpolate_with(_repos(), smoothstep(0.06, 0.34, _reprise))
	_bras.transform = _pose
	# La marche balance un peu l'outil.
	var pas := minf(1.0, recolte.jeu.joueur.velocity.length() / 4.0)
	_bras.position += Vector3(0.010 * sin(Time.get_ticks_msec() * 0.0062), 0.008 * sin(Time.get_ticks_msec() * 0.0124), 0.0) * pas
	_serrer()


## Les outils posés au départ : la hache dans un billot, la pioche plantée dans l'herbe.
func _habiller() -> void:
	for nom: String in recolte.outils_poses:
		var n: Node3D = recolte.outils_poses[nom]
		if n.has_meta("habille"):
			continue
		n.set_meta("habille", true)
		var m := Outils.creer(nom)
		n.add_child(m)
		if nom == "hache":
			Formes.rond(n, 0.21, 0.34, Formes.ECORCE, Formes.en(0.0, 0.13, 0.0), false)
			Formes.rond(n, 0.19, 0.345, Formes.AUBIER, Formes.en(0.0, 0.1305, 0.0), false)
			m.transform = _poser(Vector3(0.50, 0.66, 0.0), Vector3(-0.95, -0.62, 0.0), Vector3(-0.5, -1.0, 0.0))
		else:
			m.transform = _poser(Vector3(0.18, 0.80, 0.0), Vector3(-0.20, -1.0, 0.0), Vector3(1.0, -0.4, 0.0))


# --- Les effets ---

func _sur_coup(c: Dictionary) -> void:
	var haut: Vector3 = recolte.jeu.joueur.up_direction
	var force := sqrt(c.energie_j / 165.0)
	# Ce qui n'entre pas dans la matière revient dans les bras.
	var renvoi: float = force * (1.0 - 0.75 * c.entre)
	_recul_v += Vector2(randf_range(-0.25, 0.25), 0.55) * renvoi
	var vers: Vector3 = (c.normale * 0.9 - c.direction * 0.5 + haut * 0.5).normalized()
	match c.matiere:
		"bois":
			var copeaux: float = c.get("aire_m2", 0.0) * c.get("profondeur_m", 0.0)  # m3, à peu près
			_eclats(c.ou, vers, clampi(int(copeaux * 12000.0), 2, 26), COPEAU, Vector3(0.05, 0.012, 0.03), 3.2 * force, 1.3, -haut)
			_jouer("hache_bois" if c.entre > 0.5 else "pioche_bois", c.ou, force, randf_range(0.93, 1.07))
		"pierre", "cuivre":
			_eclats(c.ou, vers, int(5 + 12 * force * c.entre), POUSSIERE if c.matiere == "pierre" else Formes.CUIVRE, Vector3(0.025, 0.018, 0.022), 3.5 * force, 1.0, -haut)
			_poussiere(c.ou, vers, force * (0.3 + c.entre), -haut)
			_eclats(c.ou, vers, int(7 * force), Color(1.0, 0.75, 0.35), Vector3(0.006, 0.006, 0.03), 5.5 * force, 0.28, -haut, true)
			_jouer("pioche_pierre" if c.matiere == "pierre" else "cuivre", c.ou, force, randf_range(0.94, 1.06))
			if c.corps is RigidBody3D and c.entre > 0.3:
				# Plus la fente est longue, plus la roche sonne creux.
				_jouer("fente", c.ou, 0.5 * force, lerpf(1.35, 0.65, c.get("usure", 0.5)) * randf_range(0.95, 1.05))
		_:
			_eclats(c.ou, vers, 6, Color(0.42, 0.33, 0.22), Vector3(0.02, 0.02, 0.02), 2.0 * force, 0.7, -haut)
			_jouer("terre", c.ou, 0.7 * force, randf_range(0.9, 1.1))


## Plus le bois est près de céder, plus il se plaint.
func _sur_craque(corps: Node3D, effort: float) -> void:
	if effort > 0.03:
		_jouer("grince", corps.global_position + corps.global_basis.y, clampf(0.25 + 0.9 * sqrt(effort), 0.0, 1.0), randf_range(0.85, 1.1))


func _sur_tombe(corps: Node3D) -> void:
	_jouer("rupture", corps.global_position + corps.global_basis.y, 1.0, 0.85)
	_jouer("grince", corps.global_position + corps.global_basis.y * 2.0, 0.9, 0.6)


## Les dents d'une toupie : des cailloux qui giclent vers la machine, et de la poussière.
func _sur_ronge(ou: Vector3, vers: Vector3, kg: float, matiere: String) -> void:
	var haut: Vector3 = recolte.jeu.joueur.up_direction
	var sens := (vers + 0.6 * haut).normalized()
	_eclats(ou, sens, clampi(int(0.8 * kg), 4, 24), POUSSIERE if matiere == "pierre" else Formes.CUIVRE, Vector3(0.05, 0.035, 0.045), 3.0, 1.0, -haut)
	_poussiere(ou, sens, clampf(kg / 25.0, 0.3, 1.2), -haut)
	_jouer("pioche_pierre" if matiere == "pierre" else "cuivre", ou, clampf(kg / 40.0, 0.25, 0.8), randf_range(0.5, 0.65))


func _sur_detache(ou: Vector3, kg: float, matiere: String) -> void:
	_jouer("rupture" if matiere == "bois" else "fente", ou, 0.8, clampf(pow(40.0 / maxf(1.0, kg), 0.2), 0.6, 1.6))
	if matiere != "bois":
		_poussiere(ou, recolte.jeu.joueur.up_direction, 1.0, -recolte.jeu.joueur.up_direction)


func _sur_choc(corps: RigidBody3D, energie_j: float) -> void:
	var ou := corps.global_transform * corps.center_of_mass
	var bois: bool = corps.get_meta("role") == "bois"
	var force := clampf(sqrt(energie_j / 900.0), 0.0, 1.0)
	if force < 0.06:
		return
	_jouer("sol_bois" if bois else "sol_pierre", ou, force, clampf(pow(60.0 / corps.mass, 0.25), 0.55, 1.7))
	if force > 0.35:
		_poussiere(ou - recolte.jeu.joueur.up_direction * 0.2, recolte.jeu.joueur.up_direction, 2.0 * force, -recolte.jeu.joueur.up_direction)
	# Le sol tremble jusqu'aux pieds du joueur.
	_recul_v.y += 0.9 * force * clampf(1.0 - ou.distance_to(camera.global_position) / 18.0, 0.0, 1.0)


func _sur_feuilles(ou: Vector3, rayon_m: float, toutes: bool) -> void:
	var haut: Vector3 = recolte.jeu.joueur.up_direction
	var p := _paquet(ou, 160 if toutes else 7, 2.6 if toutes else 4.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = rayon_m * 0.85
	p.mesh = _boite(Vector3(0.11, 0.008, 0.07))
	p.color_initial_ramp = _teintes([Color(0.24, 0.40, 0.20), Color(0.52, 0.56, 0.22), Color(0.70, 0.62, 0.25)])
	p.direction = haut
	p.spread = 180.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 3.5 if toutes else 0.5
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.gravity = -haut * (2.6 if toutes else 1.6)
	if toutes:
		_jouer("feuilles", ou, 1.0, 0.8)
		_jouer("rupture", ou, 0.8, 1.3)


func _sur_pris(quoi: String) -> void:
	match quoi:
		"refus": _jouer("terre", camera.global_position - camera.global_basis.z, 0.25, 1.4)
		"sac", "depot":
			_sac_s = SAC_S
			_jouer("cuivre" if quoi == "sac" else "sol_bois", camera.global_position - camera.global_basis.z, 0.3, 1.3)
		_: _jouer("prise", camera.global_position - camera.global_basis.z, 0.25)


func _paquet(ou: Vector3, nb: int, vie_s: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(1, nb)
	p.lifetime = vie_s
	p.local_coords = false
	p.particle_flag_rotate_y = false
	add_child(p)
	p.global_position = ou
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


func _eclats(ou: Vector3, vers: Vector3, nb: int, couleur: Color, taille: Vector3, vitesse: float, vie_s: float, bas: Vector3, brule := false) -> void:
	if nb <= 0:
		return
	var p := _paquet(ou, nb, vie_s)
	p.mesh = _boite(taille, brule)
	p.color_initial_ramp = _teintes([couleur * 0.8, couleur, couleur * 1.1])
	p.direction = vers
	p.spread = 38.0
	p.initial_velocity_min = 0.35 * vitesse
	p.initial_velocity_max = vitesse
	p.gravity = bas * 9.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.particle_flag_align_y = brule
	p.angle_max = 360.0


func _poussiere(ou: Vector3, vers: Vector3, force: float, bas: Vector3) -> void:
	var p := _paquet(ou, clampi(int(9 * force), 3, 22), 1.1)
	var boule := SphereMesh.new()
	boule.radius = 0.10
	boule.height = 0.20
	boule.radial_segments = 10
	boule.rings = 5
	boule.material = _matiere(true, true)
	p.mesh = boule
	p.direction = vers
	p.spread = 50.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.4 * force
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.gravity = -bas * 0.25
	p.scale_amount_min = 0.5 * force
	p.scale_amount_max = 1.5 * force
	var g := Gradient.new()
	g.set_color(0, Color(POUSSIERE, 0.34))
	g.set_color(1, Color(POUSSIERE, 0.0))
	p.color_ramp = g


static var _matieres := {}


static func _matiere(brule: bool, voile: bool) -> StandardMaterial3D:
	var cle := [brule, voile]
	if cle not in _matieres:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		if brule:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if voile:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_matieres[cle] = m
	return _matieres[cle]


static func _boite(taille: Vector3, brule := false) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = taille
	b.material = _matiere(brule, false)
	return b


static func _teintes(liste: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(liste[0], 1.0))
	g.set_color(1, Color(liste[-1], 1.0))
	if liste.size() > 2:
		g.add_point(0.5, Color(liste[1], 1.0))
	return g


func _jouer(nom: String, ou: Vector3, force := 1.0, hauteur := 1.0) -> void:
	if force < 0.02 or DisplayServer.get_name() == "headless":
		return
	var v := _voix[_suivante]
	_suivante = (_suivante + 1) % VOIX
	v.stream = Bruits.son(nom)
	v.volume_db = linear_to_db(force)
	v.pitch_scale = hauteur
	v.global_position = ou
	v.play()


# --- Le sac ---

## Une jauge sans texte, quelques secondes après qu'on y a touché : ce qu'il y a dedans, par couleur.
func _dessiner() -> void:
	if _sac_s <= 0.0 or not recolte.jeu.en_cours:
		return
	var a := clampf(_sac_s, 0.0, 1.0)
	var r := Rect2(28.0, calque.size.y - 128.0, 34.0, 100.0)
	calque.draw_rect(r, Color(0.0, 0.0, 0.0, 0.45 * a))
	var bas := r.end.y
	for quoi: String in recolte.sac:
		var h: float = r.size.y * recolte.sac[quoi] / Recolte.SAC_MAX_KG
		bas -= h
		calque.draw_rect(Rect2(r.position.x, bas, r.size.x, h), Color(Formes.COULEURS[quoi], a))
	calque.draw_rect(r, Color(1.0, 1.0, 1.0, a), false, 2.0)
