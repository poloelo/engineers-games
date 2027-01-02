extends Node3D
## Le personnage dans la partie. À la première personne il ne reste que son ombre.
## Derrière l'épaule, il regarde où il va. Dès que ses mains servent, il se tourne vers ce que montre le viseur.
## Ses gestes suivent la récolte : l'outil monte de la hauteur dont on l'a levé, et retombe avec la tête simulée.

const Jeu := preload("res://monde/jeu.gd")
const Recolte := preload("res://monde/recolte.gd")
const Outil := preload("res://sim/outil.gd")
const Formes := preload("res://monde/formes.gd")
const Personnage := preload("res://vue/personnage.gd")
const Allure := preload("res://vue/allure.gd")
const Outils := preload("res://vue/outils.gd")
const Cables := preload("res://vue/cables.gd")

const TOURNE_S := 9.0  # plus c'est grand, plus il se retourne vite
const MARCHE_MIN_M_S := 0.4
const SOL_S := 0.12  # un cahot n'est pas un saut
const TETE_MAX := Vector2(1.1, 0.8)
const POITRINE := Vector3(0.06, 1.28, -0.05)
const PORTE := Vector3(0.0, 1.0, -0.40)

var jeu: Jeu
var recolte: Recolte
var allure: Allure

var _personnage := Personnage.new()
var _devant := Vector3.FORWARD  # dans le monde : la souris fait tourner la vue sans le faire pivoter
var _visible := true
var _en_l_air_s := 0.0
var _outils := {}
var _manche := Transform3D()  # l'outil, dans le repère du corps
var _etat := Outil.REPOS
var _depart := Transform3D()
var _porte := Node3D.new()
var _porte_quoi := ""


func _init(p_jeu: Jeu, p_recolte: Recolte) -> void:
	jeu = p_jeu
	recolte = p_recolte
	add_child(_personnage)
	add_child(_porte)
	_porte.position = PORTE


func _ready() -> void:
	position.y = -jeu.pieds_m()
	_devant = -jeu.joueur.global_basis.z
	allure = Allure.new(_personnage.squelette())
	for nom: String in Recolte.OUTILS:
		_outils[nom] = Outils.creer(nom)
		_outils[nom].hide()
		add_child(_outils[nom])
	_manche = _repos()
	jeu.aspect_change.connect(_habiller)
	_habiller()
	_montrer(false)


func _habiller() -> void:
	_personnage.habiller(jeu.personnage)


func _montrer(oui: bool) -> void:
	if oui != _visible:
		_visible = oui
		_personnage.ombre_seule(not oui)


func _process(delta: float) -> void:
	var joueur := jeu.joueur
	_montrer(joueur.epaule.montre_le_corps())
	_se_tourner(delta)
	var v := global_basis.inverse() * joueur.velocity
	_en_l_air_s = 0.0 if joueur.is_on_floor() or jeu.a_bord or joueur.en_vol else _en_l_air_s + delta
	allure.vitesse = Vector3(v.x, 0.0, v.z)
	allure.montee_m_s = v.y
	allure.au_sol = _en_l_air_s < SOL_S
	allure.nage = move_toward(allure.nage, 1.0 if jeu.immersion_m() > joueur.FLOTTE_M - 0.25 and not jeu.a_bord else 0.0, 3.0 * delta)
	allure.pente = (global_basis.inverse() * joueur.get_floor_normal()).normalized() if joueur.is_on_floor() else Vector3.UP
	var oeil: Vector3 = global_basis.inverse() * -joueur.oeil().basis.z
	allure.regard = Vector2(atan2(-oeil.x, -oeil.z), asin(clampf(oeil.y, -1.0, 1.0))).clamp(-TETE_MAX, TETE_MAX)
	_occuper_les_mains(delta)
	allure.avancer(delta)
	for nom: String in _outils:
		_outils[nom].visible = _visible and nom == recolte.en_main and not recolte.mains_prises()
		# L'outil est là où la main arrive vraiment.
		_outils[nom].transform = Transform3D(_manche.basis, allure.paumes.Right)


func _se_tourner(delta: float) -> void:
	var joueur := jeu.joueur
	var haut: Vector3 = joueur.global_basis.y
	var vers: Vector3 = -joueur.global_basis.z
	if joueur.epaule.current and not _mains_occupees():
		var marche: Vector3 = joueur.velocity - haut * joueur.velocity.dot(haut)
		vers = marche.normalized() if marche.length() > MARCHE_MIN_M_S else _devant
	elif not joueur.epaule.current:
		_devant = vers
	# Sur une planète, le haut change en marchant : on reste à plat.
	_devant = (_devant - haut * _devant.dot(haut)).normalized()
	vers = (vers - haut * vers.dot(haut)).normalized()
	if _devant.is_zero_approx() or vers.is_zero_approx():
		_devant = -joueur.global_basis.z
	else:
		_devant = _devant.rotated(haut, _devant.signed_angle_to(vers, haut) * (1.0 - exp(-TOURNE_S * delta)))
	global_basis = Basis.looking_at(_devant, haut)


func _mains_occupees() -> bool:
	return jeu.a_bord or jeu.pose_en_cours or not jeu.porte.is_empty() or is_instance_valid(recolte.tenu) or jeu.tire_un_fil() \
			or (recolte.en_main != "" and recolte.outils[recolte.en_main].etat != Outil.REPOS)


# --- Les mains ---

func _occuper_les_mains(delta: float) -> void:
	allure.mains = {"Left": {}, "Right": {}}
	var buste := Vector3.ZERO
	_montrer_porte()
	if jeu.a_bord:
		for cote: String in Allure.COTES:
			allure.mains[cote] = {"ou": Vector3(0.22 * Allure.COTES[cote], 1.08, -0.38)}
	elif is_instance_valid(recolte.tenu):
		# Une main de chaque côté de ce qu'il porte ou traîne.
		var ou := to_local(recolte.tenu.global_transform * recolte.prise)
		buste.x = clampf(0.9 * (ou.y - 0.9), -0.6, 0.0)
		for cote: String in Allure.COTES:
			allure.mains[cote] = {"ou": ou + Vector3(0.17 * Allure.COTES[cote], 0.0, 0.10)}
	elif jeu.tire_un_fil():
		allure.mains.Right = {"ou": to_local(jeu.joueur.get_node("Camera").global_transform * Cables.MAIN)}
	elif jeu.porte:
		for cote: String in Allure.COTES:
			allure.mains[cote] = {"ou": PORTE + Vector3(0.17 * Allure.COTES[cote], 0.08, 0.0)}
	elif recolte.en_main:
		buste = _manier(recolte.outils[recolte.en_main], delta)
	allure.buste = allure.buste.lerp(buste, 1.0 - exp(-16.0 * delta))


func _montrer_porte() -> void:
	_porte.visible = _visible
	var quoi: String = jeu.porte.get("quoi", "")
	if quoi == _porte_quoi:
		return
	_porte_quoi = quoi
	for n in _porte.get_children():
		n.queue_free()
	if quoi:
		Formes.objet(_porte, quoi)


## Lève, abat, reprend. Renvoie ce que fait le dos.
func _manier(o: Outil, delta: float) -> Vector3:
	if o.etat != _etat:
		_etat = o.etat
		_depart = _manche
	var buste := Vector3.ZERO
	var deux_mains := true
	match o.etat:
		Outil.LEVE:
			var t := smoothstep(0.0, 1.0, o.course_m / Outil.COURSE_MAX_M)
			_manche = _manche.interpolate_with(_repos().interpolate_with(_levee(), t), 1.0 - exp(-18.0 * delta))
			buste = Vector3(0.18, -0.45, 0.0) * t
		Outil.ABAT:
			var t := 1.0 - o.course_m / maxf(0.01, o.levee_m)
			var but := _au_but()
			_manche = _depart.interpolate_with(but, t)
			# Plus c'est bas, plus il se penche.
			buste = Vector3(0.18, -0.45, 0.0).lerp(Vector3(-0.35 - 0.5 * maxf(0.0, 1.2 - but.origin.y), 0.30, 0.0), t)
		_:
			_manche = _manche.interpolate_with(_repos(), 1.0 - exp(-9.0 * delta))
			deux_mains = o.etat == Outil.REPREND
	allure.mains.Right = {"ou": _manche.origin, "manche": _manche.basis.y}
	if deux_mains:
		allure.mains.Left = {"ou": _manche.origin - _manche.basis.y * 0.12, "manche": _manche.basis.y}
	return buste


static func _poser(main: Vector3, manche: Vector3, tranchant: Vector3) -> Transform3D:
	var y := manche.normalized()
	var z := tranchant.cross(y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), main)


## Porté à côté de lui, la tête devant. Il balance avec le pas.
func _repos() -> Transform3D:
	var pas := cos(allure.phase * TAU) * minf(1.0, allure.vitesse.length() / 2.0) if allure else 0.0
	return _poser(Vector3(0.33, 0.93 + 0.02 * absf(pas), -0.16 + 0.08 * pas), Vector3(-0.06, 0.45, -0.85), Vector3(0.0, -0.9, -0.45))


func _levee() -> Transform3D:
	return _poser(Vector3(0.24, 1.58, 0.02), Vector3(0.22, 0.72, 0.62), Vector3(0.0, 0.62, -0.75))


## Le manche tendu vers ce que touche le viseur.
func _au_but() -> Transform3D:
	var v := recolte.viser()
	var oeil: Transform3D = jeu.joueur.oeil()
	var but := to_local(v.position if v else oeil.origin - oeil.basis.z * 1.5)
	var vers := but - POITRINE
	var main := POITRINE + vers.normalized() * clampf(vers.length() - Outils.TETE_M, 0.25, 0.55)
	return _poser(main, but - main, Vector3(-0.35, -1.0, -0.1))
