extends Node3D
## Le personnage dans la partie. À la première personne il ne reste que son ombre.
## Derrière l'épaule, il regarde où il va. Dès que ses mains servent, il se tourne vers ce que montre le viseur.

const Jeu := preload("res://monde/jeu.gd")
const Personnage := preload("res://vue/personnage.gd")

const TOURNE_S := 9.0  # plus c'est grand, plus il se retourne vite
const MARCHE_MIN_M_S := 0.4

var jeu: Jeu

var _personnage := Personnage.new()
var _devant := Vector3.FORWARD  # dans le monde : la souris fait tourner la vue sans le faire pivoter
var _visible := true


func _init(p_jeu: Jeu) -> void:
	jeu = p_jeu
	add_child(_personnage)


func _ready() -> void:
	position.y = -jeu.pieds_m()
	_devant = -jeu.joueur.global_basis.z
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
	if _devant.is_zero_approx() or not vers.is_finite() or vers.is_zero_approx():
		_devant = -joueur.global_basis.z
	else:
		var angle := _devant.signed_angle_to(vers, haut)
		_devant = _devant.rotated(haut, angle * (1.0 - exp(-TOURNE_S * delta)))
	global_basis = Basis.looking_at(_devant, haut)


func _mains_occupees() -> bool:
	return jeu.a_bord or jeu.pose_en_cours or not jeu.porte.is_empty() or is_instance_valid(jeu.joueur.en_mains) or jeu.tire_un_fil()
