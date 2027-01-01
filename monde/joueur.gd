extends CharacterBody3D
## Vue à la première personne. Touches physiques WASD, donc ZQSD sur un clavier français.
## Le joueur traverse les objets : son corps les écraserait contre le sol et les éjecterait.
## Le bas est donné par la gravité à l'endroit du joueur, jamais supposé.
## Clic gauche : attraper, poser, donner, couper. Clic droit maintenu : pencher ce qu'on porte.
## E : se servir de ce qu'on regarde. Maj : courir, ou éteindre avec E. B : poser sa machine. X : la démonter.
## H : rentrer à l'atelier. T maintenu : le temps des machines passe plus vite.
## En mode dev, F4 : vol. On va où on regarde, Espace monte, Ctrl descend, Maj va 5 fois plus vite,
## Page haut et Page bas changent la vitesse.

const Objet := preload("res://monde/objet.gd")
const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Preferences := preload("res://monde/preferences.gd")

const VITESSE_M_S := 2.5
const COURSE_M_S := 6.5
const NAGE_M_S := 1.2
const SAUT_M_S := 3.6  # des jambes : environ 60 cm de haut
const REBOND_MIN_M_S := 1.5
const FLOTTE_M := 1.3  # eau au-dessus des pieds quand on nage
const SENSIBILITE := 0.002
const PORTEE_M := 2.2
const DISTANCE_PORT_M := 0.9
const MARGE_POSE_M := 0.03
const VITESSE_PORT_M_S := 2.0
const REACTIVITE_PORT := 12.0
const FORCE_PORT_N := 100.0
const VITESSE_PENCHER_RAD_S := 1.2
const PENCHE_MAX_RAD := 2.1  # environ 120 degrés
const HAUTEUR_VERSER_M := 0.1
const VOL_MIN_M_S := 8.0
const VOL_MAX_M_S := 50000.0
const VOL_MAJ := 5.0
const VOL_FACTEUR := Vector2(0.1, 20.0)  # réglage : minimum, maximum
const VOL_HAUTEUR_MIN_M := 2.0
const VOL_LIBRE := 0.6  # à cette part du rayon de la planète, il n'y a plus ni haut ni bas
const DECALAGE_VISEE_M := 0.01  # le guide du couvercle rattrape cet écart

@export var feu: Feu  ## Le fourneau de monde/atelier.tscn. Rien dans la partie.
@export var planete: Node3D  ## monde/planete.gd

var objet_tenu: Objet
var jeu: Node3D  ## monde/jeu.gd, ou rien : l'atelier marche aussi tout seul.
var en_vol := false
var vol_facteur := 1.0

var _penche_rad := 0.0
var _cap_bateau := NAN

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_object_local(Vector3.UP, -event.relative.x * SENSIBILITE * Preferences.valeurs.souris)
		_camera.rotation.x = clampf(_camera.rotation.x - event.relative.y * SENSIBILITE * Preferences.valeurs.souris, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			cliquer()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			if jeu and event.shift_pressed:
				jeu.eteindre()
			elif jeu and jeu.utiliser():
				pass
			elif feu and global_position.distance_to(feu.global_position) < PORTEE_M:
				feu.sim.basculer()
		elif jeu and event.physical_keycode == KEY_B:
			jeu.preparer_machine()
		elif jeu and event.physical_keycode == KEY_X:
			jeu.demonter()
		elif jeu and event.physical_keycode == KEY_H:
			if objet_tenu:
				poser()
			jeu.rentrer()
		elif event.physical_keycode == KEY_F4 and ModeDev.actif:
			voler(not en_vol)
		elif event.physical_keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and en_vol:
			regler_vol(vol_facteur * (1.5 if event.physical_keycode == KEY_PAGEUP else 1.0 / 1.5))
		elif event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func cliquer() -> void:
	if objet_tenu:
		poser()
	elif not jeu or not jeu.cliquer():
		_attraper()


func voler(oui: bool) -> void:
	if objet_tenu:
		poser()
	en_vol = oui
	velocity = Vector3.ZERO


func regler_vol(facteur: float) -> void:
	vol_facteur = clampf(facteur, VOL_FACTEUR.x, VOL_FACTEUR.y)


func oeil() -> Transform3D:
	return _camera.global_transform


func regarder_droit() -> void:
	_camera.rotation.x = -0.05


## De combien le regard monte ou descend.
func hausse_rad() -> float:
	return _camera.rotation.x


func hausser(angle_rad: float) -> void:
	_camera.rotation.x = clampf(angle_rad, -1.5, 1.5)


## Vers où il regarde, 0 au nord, dans le repère donné.
func cap_rad(base: Basis) -> float:
	var devant := base.inverse() * -global_basis.z
	return atan2(-devant.x, -devant.z)


## Assis dans quelque chose qui avance et qui tourne.
func accompagner(ou: Vector3, cap: float) -> void:
	velocity = Vector3.ZERO
	global_position = ou + up_direction * 0.85
	rotate_object_local(Vector3.UP, wrapf(cap - _cap_bateau, -PI, PI) if is_finite(_cap_bateau) else 0.0)
	_cap_bateau = cap


func _physics_process(delta: float) -> void:
	if en_vol:
		_s_orienter(delta)
	else:
		_se_redresser()
	var marche := Vector3.ZERO
	marche.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	marche.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if en_vol:
		_voler(marche, delta)
		return
	if jeu and jeu.a_bord:
		return
	_cap_bateau = NAN
	if not planete.sol_pret(self):
		return  # on attend le sol plutôt que de passer au travers
	var eau_m: float = jeu.immersion_m() if jeu else 0.0
	var vitesse_m_s := COURSE_M_S if Input.is_physical_key_pressed(KEY_SHIFT) and jeu else VITESSE_M_S
	if jeu:
		vitesse_m_s *= jeu.lenteur()
	if eau_m > 0.3:
		vitesse_m_s = minf(vitesse_m_s, lerpf(VITESSE_M_S, NAGE_M_S, clampf(eau_m / FLOTTE_M, 0.0, 1.0)))
	marche = global_basis * marche.normalized() * vitesse_m_s
	velocity = marche + velocity.project(up_direction) + planete.gravite_en(global_position) * delta
	if eau_m > FLOTTE_M - 0.1:
		# Il flotte : le corps remonte jusqu'à ce que la tête dépasse, et l'eau l'emporte.
		velocity = marche + up_direction * clampf(3.0 * (eau_m - FLOTTE_M), -1.0, 1.5) + jeu.pousser_nageur()
	var saute := Input.is_physical_key_pressed(KEY_SPACE) and jeu != null
	if saute and is_on_floor() and eau_m < 0.6:
		velocity += up_direction * SAUT_M_S
	var avant := velocity
	move_and_slide()
	_rebondir(avant, saute)
	if objet_tenu:
		_porter(delta)


## Un chapeau de champignon rend une part de la vitesse de chute. Pousser des jambes au bon moment en ajoute.
func _rebondir(avant: Vector3, saute: bool) -> void:
	for i in get_slide_collision_count():
		var choc := get_slide_collision(i)
		var corps := choc.get_collider() as StaticBody3D
		if not corps or not corps.physics_material_override or choc.get_normal().dot(up_direction) < 0.5:
			continue
		var chute := -avant.dot(choc.get_normal())
		if chute > REBOND_MIN_M_S:
			velocity = avant + choc.get_normal() * (chute * (1.0 + corps.physics_material_override.bounce) + (SAUT_M_S if saute else 0.0))
			return


## Plus on est haut, plus on va vite : le tour de la planète prend une minute ou deux.
func _voler(sens: Vector3, delta: float) -> void:
	var hauteur_m: float = planete.altitude_m(global_position) - maxf(0.0, planete.altitude_sol_m(global_position))
	var vitesse_m_s := clampf(hauteur_m, VOL_MIN_M_S, VOL_MAX_M_S) * vol_facteur
	if Input.is_physical_key_pressed(KEY_SHIFT):
		vitesse_m_s *= VOL_MAJ
	var montee := float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
	var direction := _camera.global_basis * sens + global_basis.y * montee
	global_position += direction.limit_length(1.0) * vitesse_m_s * delta
	var plancher_m: float = maxf(0.0, planete.altitude_sol_m(global_position)) + VOL_HAUTEUR_MIN_M
	global_position += planete.haut_en(global_position) * maxf(0.0, plancher_m - planete.altitude_m(global_position))


## En vol, le corps se remet debout peu à peu en approchant d'une planète. Le regard ne bouge pas.
func _s_orienter(delta: float) -> void:
	var haut: Vector3 = planete.haut_en(global_position)
	var part := 1.0 - smoothstep(0.3 * VOL_LIBRE, VOL_LIBRE, planete.altitude_m(global_position) / planete.sol.rayon_m)
	if part <= 0.0:
		return
	var ecart := global_basis.y.angle_to(haut)
	var pas := minf(ecart, 3.0 * part * delta) if ecart > 0.02 else ecart
	if pas < 1e-7:
		return
	up_direction = haut
	var regard := -_camera.global_basis.z
	var axe := global_basis.y.cross(haut)
	axe = axe.normalized() if axe.length() > 1e-6 else global_basis.x
	var debout := Basis(axe, pas) * global_basis
	var devant := regard - debout.y * regard.dot(debout.y)
	if devant.length() > 0.05:
		debout = Basis.looking_at(devant.normalized(), debout.y)
	global_basis = debout.orthonormalized()
	_camera.rotation.x = clampf(asin(clampf(regard.dot(global_basis.y), -1.0, 1.0)), -1.5, 1.5)


## Garde les pieds vers le bas, sans changer la direction du regard.
func _se_redresser() -> void:
	var gravite: Vector3 = planete.gravite_en(global_position)
	up_direction = -gravite.normalized()
	var debout := Basis(Quaternion(global_basis.y.normalized(), up_direction)) * global_basis
	global_basis = debout.orthonormalized()


func _attraper() -> void:
	var vise := _viser()
	if vise and vise.collider is Objet:
		objet_tenu = vise.collider
		objet_tenu.prendre()
		_penche_rad = 0.0


func poser() -> void:
	objet_tenu.linear_velocity = Vector3.ZERO
	objet_tenu.angular_velocity = Vector3.ZERO
	objet_tenu.lacher()
	objet_tenu = null


## L'objet tenu est amené juste au-dessus de l'endroit regardé, par une force limitée.
## Il reste un corps Jolt : il pousse et cogne ce qu'il rencontre.
func _porter(delta: float) -> void:
	var penche := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	_penche_rad = move_toward(_penche_rad, PENCHE_MAX_RAD if penche else 0.0, VITESSE_PENCHER_RAD_S * delta)
	var direction := -_camera.global_basis.z
	var trajet := _camera.global_position + direction * DISTANCE_PORT_M - objet_tenu.global_position
	var vise := _viser()
	if vise:
		var cible: Vector3 = vise.position
		var normale: Vector3 = vise.normal
		if vise.collider is Casserole:
			cible = _viser_ouverture(vise.collider, direction)
			normale = up_direction
		var a_plat := absf(normale.dot(up_direction))
		cible += normale * (lerpf(objet_tenu.rayon_m, objet_tenu.dessous_m, a_plat) + MARGE_POSE_M)
		# Penché, son flanc descend plus bas que son dessous. Un peu plus haut, on voit l'eau couler.
		cible += up_direction * (objet_tenu.rayon_m + HAUTEUR_VERSER_M) * sin(minf(_penche_rad, PI / 2.0))
		trajet = cible - objet_tenu.global_position
		# Monter avant d'avancer, avancer avant de descendre : sinon on fauche ce qui est posé.
		var montee_m := trajet.dot(up_direction)
		var a_niveau := trajet - montee_m * up_direction
		if montee_m > MARGE_POSE_M:
			trajet = montee_m * up_direction
		elif montee_m < 0.0 and a_niveau.length() > MARGE_POSE_M:
			trajet = a_niveau
	var vitesse := (trajet * REACTIVITE_PORT).limit_length(VITESSE_PORT_M_S)
	var impulsion := (vitesse - objet_tenu.linear_velocity) * objet_tenu.mass
	objet_tenu.apply_central_force(-objet_tenu.get_gravity() * objet_tenu.mass)
	objet_tenu.apply_central_impulse(impulsion.limit_length(FORCE_PORT_N * delta))
	# Redresse l'objet, ou le penche vers la gauche, sans le faire tourner autour de son axe.
	# Vers l'avant, il cacherait l'eau qui coule.
	var axe_vise := up_direction.rotated(global_basis.z.normalized(), _penche_rad)
	objet_tenu.angular_velocity = objet_tenu.global_basis.y.cross(axe_vise) * REACTIVITE_PORT


## Regarder l'intérieur ou le flanc de la casserole, c'est viser son ouverture.
func _viser_ouverture(casserole: Casserole, direction: Vector3) -> Vector3:
	var centre: Vector3 = casserole.global_transform * Vector3(0.0, Casserole.HAUTEUR_BORD_M, 0.0)
	var point: Variant = Plane(up_direction, centre).intersects_ray(_camera.global_position, direction)
	if point == null:
		return centre
	return centre + (point - centre).limit_length(DECALAGE_VISEE_M)


func _viser() -> Dictionary:
	var debut := _camera.global_position
	var rayon := PhysicsRayQueryParameters3D.create(debut, debut - _camera.global_basis.z * PORTEE_M)
	var ignores: Array[RID] = [get_rid()]
	if objet_tenu:
		ignores.append(objet_tenu.get_rid())
	if objet_tenu is Casserole:
		for objet in objet_tenu.objets_poses():
			ignores.append(objet.get_rid())
	rayon.exclude = ignores
	return get_world_3d().direct_space_state.intersect_ray(rayon)
