extends CharacterBody3D
## Vue à la première personne. Touches physiques WASD, donc ZQSD sur un clavier français.
## Le joueur traverse les objets : son corps les écraserait contre le sol et les éjecterait.
## Clic gauche : attraper ou poser. E : feu. Échap : libérer la souris.

const Objet := preload("res://monde/objet.gd")
const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")

const VITESSE_M_S := 2.5
const SENSIBILITE := 0.002
const PORTEE_M := 2.2
const DISTANCE_PORT_M := 0.9
const MARGE_POSE_M := 0.03
const VITESSE_PORT_M_S := 2.0
const REACTIVITE_PORT := 12.0
const FORCE_PORT_N := 100.0
const DECALAGE_VISEE_M := 0.01  # le guide du couvercle rattrape cet écart

@export var feu: Feu

var objet_tenu: Objet

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * SENSIBILITE)
		_camera.rotation.x = clampf(_camera.rotation.x - event.relative.y * SENSIBILITE, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif objet_tenu:
			_poser()
		else:
			_attraper()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E and global_position.distance_to(feu.global_position) < PORTEE_M:
			feu.allume = not feu.allume
		elif event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var marche := Vector3.ZERO
	marche.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	marche.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	marche = global_basis * marche.normalized() * VITESSE_M_S
	velocity = Vector3(marche.x, velocity.y, marche.z) + get_gravity() * delta
	move_and_slide()
	if objet_tenu:
		_porter(delta)


func _attraper() -> void:
	var vise := _viser()
	if vise and vise.collider is Objet:
		objet_tenu = vise.collider
		objet_tenu.prendre()


func _poser() -> void:
	objet_tenu.linear_velocity = Vector3.ZERO
	objet_tenu.angular_velocity = Vector3.ZERO
	objet_tenu.lacher()
	objet_tenu = null


## L'objet tenu est amené juste au-dessus de l'endroit regardé, par une force limitée.
## Il reste un corps Jolt : il pousse et cogne ce qu'il rencontre.
func _porter(delta: float) -> void:
	var direction := -_camera.global_basis.z
	var trajet := _camera.global_position + direction * DISTANCE_PORT_M - objet_tenu.global_position
	var vise := _viser()
	if vise:
		var cible: Vector3 = vise.position
		var normale: Vector3 = vise.normal
		if vise.collider is Casserole:
			cible = _viser_ouverture(vise.collider, direction)
			normale = Vector3.UP
		var a_plat := absf(normale.y)
		cible += normale * (lerpf(objet_tenu.rayon_m, objet_tenu.dessous_m, a_plat) + MARGE_POSE_M)
		trajet = cible - objet_tenu.global_position
		# Monter avant d'avancer, avancer avant de descendre : sinon on fauche ce qui est posé.
		if trajet.y > MARGE_POSE_M:
			trajet = Vector3(0.0, trajet.y, 0.0)
		elif trajet.y < 0.0 and Vector2(trajet.x, trajet.z).length() > MARGE_POSE_M:
			trajet.y = 0.0
	var vitesse := (trajet * REACTIVITE_PORT).limit_length(VITESSE_PORT_M_S)
	var impulsion := (vitesse - objet_tenu.linear_velocity) * objet_tenu.mass
	objet_tenu.apply_central_force(-objet_tenu.get_gravity() * objet_tenu.mass)
	objet_tenu.apply_central_impulse(impulsion.limit_length(FORCE_PORT_N * delta))
	# Redresse l'objet, sans changer son orientation autour de la verticale.
	objet_tenu.angular_velocity = objet_tenu.global_basis.y.cross(Vector3.UP) * REACTIVITE_PORT


## Regarder l'intérieur ou le flanc de la casserole, c'est viser son ouverture.
func _viser_ouverture(casserole: Casserole, direction: Vector3) -> Vector3:
	var centre: Vector3 = casserole.global_transform * Vector3(0.0, Casserole.HAUTEUR_BORD_M, 0.0)
	var point: Variant = Plane(Vector3.UP, centre).intersects_ray(_camera.global_position, direction)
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
