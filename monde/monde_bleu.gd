extends CanvasLayer
## Le monde bleu : un plan à l'échelle, en mètres, y vers le haut, l'axe du volant à l'origine.
## Tab : entrer et sortir, le monde réel est en pause pendant ce temps. R : remise à zéro.
## Clic maintenu : tirer sur une pièce pour la régler, ou faire tourner le volant.

const Machine := preload("res://sim/machine_vapeur.gd")

enum Prise { AUCUNE, DIAMETRE, FOND, BOUT, CALAGE, JANTE, VOLANT, POIDS, FEU }

const CADRE := Rect2(-1.42, -0.62, 2.6, 1.47)  # ce qui doit toujours tenir à l'écran

# Disposition des pièces
const TIGE_JEU_M := 0.06
const PISTON_M := 0.03
const PAROI_M := 0.008  # dessinée plus épaisse qu'en vrai, sinon on ne la verrait pas
const LUMIERE_M := Machine.EXCENTRIQUE_M - Machine.RECOUVREMENT_M
const BOITE_DEMI_M := 0.02
const ENTREE_M := 0.055  # de la lumière à l'arrivée de vapeur
const SORTIE_M := -0.065  # de la lumière à l'échappement
const FOYER_Y_M := 0.24
const FOYER_HAUT_M := 0.16
const CHAUDIERE_Y_M := FOYER_Y_M + FOYER_HAUT_M + Machine.CHAUDIERE_RAYON_M
const DISQUE_CALAGE_M := 0.06
const TREUIL := Vector2(0.78, 0.62)
const SOL_Y_M := -0.55
const RHO_PLOMB_KG_M3 := 11340.0
const POIDS_APLATI := 0.4  # le poids est plus profond que large : même volume qu'un cube

# La main
const MARGE_M := 0.014
const VITESSE_REGLAGE_M_S := 0.3
const FEU_PAR_M := 40.0
const RAPPEL_MAIN_S := 15.0
const GLISSE_RAD := 1.2  # au-delà de cet écart, la main glisse sur le volant

var machine := Machine.new()
var prise := Prise.AUCUNE  ## Ce que la main tient.
var survol := Prise.AUCUNE  ## Ce qu'elle prendrait.

var _souris := Vector2.ZERO
var _ecart := 0.0  # entre la souris et la valeur réglée, au moment de la prise
var _angle_souris := 0.0
var _angle_pris := 0.0  # où la main veut amener la manivelle
var _souris_avant := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_physics_process(false)


func basculer() -> void:
	visible = not visible
	set_physics_process(visible)
	get_tree().paused = visible
	get_viewport().disable_3d = visible
	get_viewport().msaa_2d = Viewport.MSAA_4X if visible else Viewport.MSAA_DISABLED
	_lacher()
	if visible:
		_souris_avant = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = _souris_avant
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB and not event.alt_pressed:
			basculer()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R and visible:
			_lacher()
			machine.remettre_a_zero()
	elif not visible:
		return
	elif event is InputEventMouseMotion:
		_souris = _vers_plan(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_souris = _vers_plan(event.position)
		if event.pressed:
			_prendre()
		else:
			_lacher()


func _process(_delta: float) -> void:
	if not visible:
		return
	_cadrer()
	survol = prise if prise else _viser(_souris)
	var curseur := Input.CURSOR_ARROW
	match survol:
		Prise.DIAMETRE, Prise.FEU:
			curseur = Input.CURSOR_VSIZE
		Prise.FOND, Prise.BOUT, Prise.POIDS:
			curseur = Input.CURSOR_HSIZE
		Prise.CALAGE, Prise.JANTE:
			curseur = Input.CURSOR_MOVE
		Prise.VOLANT:
			curseur = Input.CURSOR_POINTING_HAND
	Input.set_default_cursor_shape(curseur)


func _physics_process(delta: float) -> void:
	_tirer(delta)
	machine.avancer(delta)


func _cadrer() -> void:
	var ecran := get_viewport().get_visible_rect().size
	var px_par_m := minf(ecran.x / CADRE.size.x, ecran.y / CADRE.size.y)
	var milieu := CADRE.get_center()
	transform = Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m),
			0.5 * ecran + Vector2(-milieu.x, milieu.y) * px_par_m)


func _vers_plan(pixel: Vector2) -> Vector2:
	_cadrer()
	return transform.affine_inverse() * pixel


# --- Où sont les pièces ---

## Point à cette distance de l'axe, tourné de cet angle. À 0, il est du côté du cylindre.
static func sur_roue(angle_rad: float, rayon_m: float) -> Vector2:
	return Vector2(-cos(angle_rad), sin(angle_rad)) * rayon_m


static func angle_de(point: Vector2) -> float:
	return atan2(point.y, -point.x)


func maneton() -> Vector2:
	return sur_roue(machine.angle_rad, 0.5 * machine.course_m)


## Où la bielle rejoint la tige du piston.
func crosse_x_m() -> float:
	return machine.position_piston_m(machine.angle_rad) - 0.5 * machine.course_m - Machine.BIELLE_M


## La face du piston que la vapeur pousse.
func piston_x_m() -> float:
	return crosse_x_m() - machine.course_m - TIGE_JEU_M


func fond_x_m() -> float:
	return -(1.5 + Machine.VOLUME_MORT) * machine.course_m - Machine.BIELLE_M - TIGE_JEU_M


func bout_x_m() -> float:
	return -0.5 * machine.course_m - Machine.BIELLE_M - TIGE_JEU_M + PISTON_M + 0.01


func lumiere_x_m() -> float:
	return fond_x_m() + 0.5 * LUMIERE_M


func boite_y_m() -> float:
	return 0.5 * machine.diametre_m + PAROI_M + 0.02 + BOITE_DEMI_M


func chaudiere_droite_m() -> float:
	return lumiere_x_m() + ENTREE_M - 0.06


func foyer() -> Rect2:
	return Rect2(chaudiere_droite_m() - Machine.CHAUDIERE_LONGUEUR_M, FOYER_Y_M, Machine.CHAUDIERE_LONGUEUR_M, FOYER_HAUT_M)


func poids() -> Rect2:
	var largeur := _largeur_poids_m()
	var cote := -1.0 if machine.corde_m < 0.0 else 1.0  # la corde passe de l'autre côté du tambour
	return Rect2(TREUIL.x + cote * Machine.TAMBOUR_M - 0.5 * largeur, SOL_Y_M + machine.hauteur_poids_m(),
			largeur, POIDS_APLATI * largeur)


func _largeur_poids_m() -> float:
	return pow(machine.poids_kg / RHO_PLOMB_KG_M3, 1.0 / 3.0)


# --- La main ---

func _viser(p: Vector2) -> Prise:
	var rayon := p.length()
	var demi := 0.5 * machine.diametre_m
	var dans_cylindre := p.x > fond_x_m() - MARGE_M and p.x < bout_x_m() + MARGE_M
	if rayon < DISQUE_CALAGE_M + 0.5 * MARGE_M:
		return Prise.CALAGE
	if poids().grow(MARGE_M).has_point(p):
		return Prise.POIDS
	if dans_cylindre and absf(absf(p.y) - demi) < MARGE_M:
		return Prise.DIAMETRE
	if absf(p.y) < demi and absf(p.x - fond_x_m()) < MARGE_M:
		return Prise.FOND
	if absf(p.y) < demi and absf(p.x - bout_x_m()) < MARGE_M:
		return Prise.BOUT
	if absf(rayon - machine.rayon_volant_m) < MARGE_M:
		return Prise.JANTE
	if rayon < machine.rayon_volant_m:
		return Prise.VOLANT
	if foyer().has_point(p):
		return Prise.FEU
	return Prise.AUCUNE


func _prendre() -> void:
	prise = _viser(_souris)
	_angle_souris = angle_de(_souris)
	_angle_pris = machine.angle_rad
	_ecart = 0.0
	_ecart = _lire_souris() - _valeur()


func _lacher() -> void:
	prise = Prise.AUCUNE
	machine.main_active = false


## La valeur réglée par la pièce tenue.
func _valeur() -> float:
	match prise:
		Prise.DIAMETRE:
			return machine.diametre_m
		Prise.FOND, Prise.BOUT:
			return machine.course_m
		Prise.JANTE:
			return machine.rayon_volant_m
		Prise.POIDS:
			return _largeur_poids_m()
		Prise.FEU:
			return machine.feu
	return 0.0


## La valeur que demande la souris.
func _lire_souris() -> float:
	var valeur := 0.0
	match prise:
		Prise.DIAMETRE:
			valeur = 2.0 * absf(_souris.y)
		Prise.FOND:
			valeur = (-_souris.x - Machine.BIELLE_M - TIGE_JEU_M) / (1.5 + Machine.VOLUME_MORT)
		Prise.BOUT:
			valeur = 2.0 * (-_souris.x - Machine.BIELLE_M - TIGE_JEU_M + PISTON_M + 0.01)
		Prise.JANTE:
			valeur = _souris.length()
		Prise.POIDS:
			valeur = 2.0 * absf(_souris.x - poids().get_center().x)
		Prise.FEU:
			valeur = _souris.y * FEU_PAR_M
	return valeur - _ecart


## Les pièces suivent la main à vitesse limitée : le gaz a le temps d'être comprimé.
func _tirer(delta: float) -> void:
	if prise == Prise.AUCUNE:
		return
	var suivante := move_toward(_valeur(), _lire_souris(), VITESSE_REGLAGE_M_S * delta)
	match prise:
		Prise.DIAMETRE:
			machine.regler_cylindre(suivante, machine.course_m)
		Prise.FOND, Prise.BOUT:
			machine.regler_cylindre(machine.diametre_m, suivante)
		Prise.JANTE:
			machine.regler_volant(suivante)
		Prise.POIDS:
			machine.regler_poids(RHO_PLOMB_KG_M3 * pow(maxf(0.0, suivante), 3.0))
		Prise.FEU:
			machine.feu = clampf(_lire_souris(), 0.0, Machine.FEU_MAX)
		Prise.CALAGE:
			# Le disque tourne avec l'axe : seul compte de combien la main l'a fait glisser.
			var angle := angle_de(_souris)
			machine.calage_rad = wrapf(machine.calage_rad - wrapf(angle - _angle_souris, -PI, PI), -PI, PI)
			_angle_souris = angle
		Prise.VOLANT:
			var vise := angle_de(_souris)
			_angle_pris += wrapf(vise - _angle_souris, -PI, PI)
			_angle_souris = vise
			var retard := clampf(_angle_pris - machine.angle_rad, -GLISSE_RAD, GLISSE_RAD)
			_angle_pris = machine.angle_rad + retard
			machine.main_active = true
			machine.main_vitesse_rad_s = retard * RAPPEL_MAIN_S
