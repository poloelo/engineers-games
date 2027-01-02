extends Node3D
## La cage à marteaux-pistons, à côté de la forge. Le joueur s'y installe avec E et travaille sur une vue
## en coupe, façon monde bleu : vue/cage.gd. Le métal et les marteaux sont dans sim/cage.gd.
##
## Flèches (ou les lettres à la même place que WASD) : lancer un marteau. Clic sur un marteau : pareil,
## clic droit : avec celui d'en face. Espace tenu : feu. F tenu : eau. Q, E ou molette : tourner la pièce.
## V : élargir ou allonger. R : refondre. Entrée : terminer. Échap : partir.
##
## Simplification : l'anneau brut sort tout fait, et chaud, d'un four qu'on ne voit pas.
## Son cuivre vient du creuset de la forge, et de ce que le joueur a apporté : Forge.prendre_cuivre().

const Cage := preload("res://sim/cage.gd")
const Ebauche := preload("res://sim/ebauche.gd")
const Etagere := preload("res://sim/etagere.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Formes := preload("res://monde/formes.gd")

signal entree
signal sortie
signal coup(bilan: Dictionary)
signal lance(marteau: int)
signal refondue
signal relevee(piece: PieceForgee)
signal faite(piece: PieceForgee)

const T_DEPART_K := 1240.0
const TOURNE_RAD_S := 1.3
const CRAN_RAD := 0.13
const TOUCHES := {
	KEY_UP: 0, KEY_RIGHT: 1, KEY_DOWN: 2, KEY_LEFT: 3,
	KEY_W: 0, KEY_D: 1, KEY_S: 2, KEY_A: 3,
}

var cage: Cage
var ouverte := false
var vide := false  ## Plus d'anneau : il faut apporter du cuivre.
var forge: Node3D  ## Sans elle, le cuivre ne manque jamais.
var en_attente: PieceForgee  ## Scannée, pas encore nommée.
var feu := false  ## Tenus à la souris, sur les boutons.
var eau := false
var tourne := 0.0

var _joueur: Node3D


func _ready() -> void:
	_batir()
	refondre()


func _batir() -> void:
	var corps := Formes.corps("cage")
	Formes.piece(corps, "forge_cage")
	var b := BoxShape3D.new()
	b.size = Vector3(1.9, 2.3, 0.7)
	Formes.solide(corps, b, Formes.en(0.0, 1.15, 0.0))
	add_child(corps)


## Un anneau neuf. L'ancien est rendu à la fonte, avec ce qui en a coulé.
func refondre() -> void:
	if forge and cage and not vide:
		forge.creuset_kg += cage.ebauche.masse_totale_kg() + cage.ebauche.coule_kg
	vide = forge != null and not forge.prendre_cuivre(Ebauche.MASSE_KG)
	var large := cage.large if cage else true
	cage = Cage.new()
	cage.large = large
	cage.ebauche = Ebauche.new(T_DEPART_K)
	en_attente = null
	refondue.emit()


# --- S'installer, partir ---

func entrer(joueur: Node3D) -> void:
	if ouverte:
		return
	ouverte = true
	_joueur = joueur
	if vide:
		refondre()
	_figer(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	entree.emit()


func sortir() -> void:
	if not ouverte:
		return
	ouverte = false
	feu = false
	eau = false
	tourne = 0.0
	_figer(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sortie.emit()


func _figer(oui: bool) -> void:
	if _joueur:
		_joueur.velocity = Vector3.ZERO
		_joueur.set_physics_process(not oui)
		_joueur.set_process_unhandled_input(not oui)


func _input(event: InputEvent) -> void:
	if not ouverte or en_attente or get_tree().paused:
		return
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		var touche: int = event.physical_keycode
		if touche in TOUCHES:
			frapper(TOUCHES[touche])
		elif touche == KEY_V:
			cage.large = not cage.large
		elif touche == KEY_R:
			refondre()
		elif touche in [KEY_ENTER, KEY_KP_ENTER]:
			terminer()
		elif touche == KEY_ESCAPE:
			sortir()
		elif touche not in [KEY_SPACE, KEY_F, KEY_Q, KEY_E, KEY_T, KEY_B, KEY_X, KEY_H, KEY_1, KEY_2]:
			return  # Tab, F1, F3... : pas pour la cage
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cage.angle_rad += CRAN_RAD if event.button_index == MOUSE_BUTTON_WHEEL_UP else -CRAN_RAD
		get_viewport().set_input_as_handled()


func frapper(marteau: int) -> void:
	if not vide and cage.en_cage() and not cage.lance[marteau]:
		cage.lancer(marteau)
		lance.emit(marteau)


func terminer() -> void:
	if vide or en_attente or cage.ebauche.longueur_m() <= 0.0:
		return
	en_attente = cage.ebauche.scanner()
	relevee.emit(en_attente)


## Le joueur a donné un nom : la pièce va sur l'étagère du monde bleu.
func nommer(nom: String) -> void:
	if en_attente == null:
		return
	var piece := en_attente
	piece.nom = nom
	Etagere.ranger(piece)
	if forge:
		forge.creuset_kg += maxf(0.0, cage.ebauche.masse_totale_kg() + cage.ebauche.coule_kg - piece.masse_tole_kg)
		vide = true
	refondre()
	faite.emit(piece)


func renoncer() -> void:
	en_attente = null


func _physics_process(delta: float) -> void:
	# Quand personne ne regarde, ou pendant qu'il cherche un nom, la pièce attend au chaud.
	if not ouverte or en_attente or vide:
		return
	var vers := Ebauche.Milieu.CAGE
	if feu or Input.is_physical_key_pressed(KEY_SPACE):
		vers = Ebauche.Milieu.FEU
	elif eau or Input.is_physical_key_pressed(KEY_F):
		vers = Ebauche.Milieu.EAU
	cage.aller(vers)
	var sens := tourne
	sens += float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))
	cage.angle_rad += clampf(sens, -1.0, 1.0) * TOURNE_RAD_S * delta
	cage.avancer(delta)
	for bilan in cage.prendre_chocs():
		coup.emit(bilan)
