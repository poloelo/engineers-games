extends Camera3D
## La vue derrière l'épaule. Fille de l'œil : elle regarde dans le même sens, un peu à droite et en arrière.
## V passe d'une vue à l'autre, le choix suit le joueur d'une partie à l'autre.
## Elle dit aussi ce que montre le viseur : d'ici, le milieu de l'écran n'est pas ce que l'œil a devant lui.

const Preferences := preload("res://monde/preferences.gd")

const RECUL := Vector3(0.55, 0.22, 2.9)
const RECUL_ASSIS := Vector3(0.9, 1.1, 6.5)  # aux commandes, on voit aussi la machine
const BOULE_M := 0.2  # de la place autour d'elle : elle ne rase pas les parois
const RETOUR_M_S := 5.0
const VISEE_M := 15.0  # au-delà, l'œil et la caméra visent presque pareil
const TROP_PRES_M := 0.75  # plus près, elle serait dans le dos du personnage

var _part := 1.0
var _vehicule: Node3D
var _sur_le_vehicule: Array[RID] = []
var _boule := PhysicsShapeQueryParameters3D.new()

@onready var _oeil: Camera3D = get_parent()
@onready var _joueur: Node3D = _oeil.get_parent()


func _ready() -> void:
	var s := SphereShape3D.new()
	s.radius = BOULE_M
	_boule.shape = s
	_boule.collision_mask = 1


## Le corps se voit d'ici sans boucher l'écran.
func montre_le_corps() -> bool:
	return current and position.length() > TROP_PRES_M


func _process(delta: float) -> void:
	# À la forge, une autre caméra a la main : on n'y touche pas.
	var ici := get_viewport().get_camera_3d()
	var voulue: Camera3D = self if Preferences.valeurs.dehors else _oeil
	if ici != voulue and (ici == self or ici == _oeil):
		voulue.make_current()
		_part = 0.0 if voulue == self else 1.0  # elle sort de la tête et recule
	if not current:
		return
	near = _oeil.near
	far = _oeil.far
	fov = _oeil.fov
	h_offset = _oeil.h_offset
	v_offset = _oeil.v_offset
	var recul := RECUL_ASSIS if _joueur.jeu and _joueur.jeu.a_bord else RECUL
	_boule.transform = Transform3D(Basis(), _oeil.global_position)
	_boule.motion = _oeil.global_basis * recul
	_boule.exclude = _joueur.a_ignorer() + _a_bord_de(_joueur.jeu)
	var libre := get_world_3d().direct_space_state.cast_motion(_boule)[0]
	# Contre une paroi elle avance d'un coup, ensuite elle recule doucement.
	_part = minf(libre, move_toward(_part, 1.0, RETOUR_M_S / recul.length() * delta))
	position = recul * _part


## Aux commandes, elle traverse ce qu'on conduit au lieu de buter dedans.
func _a_bord_de(jeu: Node) -> Array[RID]:
	var v: Node3D = (jeu.conduit if jeu.conduit else jeu.bateau) if jeu and jeu.a_bord else null
	if v != _vehicule:
		_vehicule = v
		_sur_le_vehicule.clear()
		if v:
			for n: CollisionObject3D in [v] + v.find_children("*", "CollisionObject3D", true, false):
				_sur_le_vehicule.append(n.get_rid())
	return _sur_le_vehicule


## De l'œil vers ce que montre le viseur : la portée se compte toujours depuis l'œil.
func visee() -> Transform3D:
	var oeil := _oeil.global_transform
	var sens := -global_basis.z
	# Ce qui est entre la caméra et le personnage ne compte pas.
	var debut := global_position + sens * maxf(0.0, (oeil.origin - global_position).dot(sens))
	var rayon := PhysicsRayQueryParameters3D.create(debut, debut + sens * VISEE_M)
	rayon.exclude = _joueur.a_ignorer()
	var vu := get_world_3d().direct_space_state.intersect_ray(rayon)
	var vers: Vector3 = (vu.position if vu else rayon.to) - oeil.origin
	if vers.dot(sens) < 0.3:
		return oeil  # collé à l'œil : la direction partirait de côté
	return Transform3D(Basis.looking_at(vers.normalized(), oeil.basis.y), oeil.origin)
