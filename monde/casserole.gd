extends "res://monde/objet.gd"
## Relie la simulation du récipient aux corps Jolt : casserole, couvercle, pierres.
## L'origine du node est au centre du fond, à l'extérieur.
##
## Simplifications : l'eau ne clapote pas, et les secousses de la casserole
## ne secouent pas le couvercle posé. Le poids du couvercle posé n'appuie pas sur elle.

const Recipient := preload("res://sim/recipient.gd")
const SimCouvercle := preload("res://sim/couvercle.gd")
const Objet := preload("res://monde/objet.gd")
const Couvercle := preload("res://monde/couvercle.gd")
const Feu := preload("res://monde/feu.gd")
const Jet := preload("res://monde/jet.gd")

const VOLUME_M3 := 0.003
const EAU_KG := 0.3
const MASSE_VIDE_KG := 1.0
const ECART_MASSE_KG := 0.005  # Jolt n'est prévenu qu'au-delà
const TEMPERATURE_K := 293.15
const SURFACE_COUVERCLE_M2 := PI * 0.1 * 0.1

const RAYON_INTERIEUR_M := 0.096
const RAYON_EXTERIEUR_M := 0.101
const FOND_M := 0.005
const HAUTEUR_BORD_M := 0.109  # 3 L à l'intérieur
const NB_PAROIS := 16

const HAUTEUR_LIBRE_M := 0.005  # plus haut, le couvercle redevient un corps Jolt
const DECALAGE_POSE_M := 0.008
const ALIGNEMENT_POSE := 0.998  # cosinus de l'inclinaison, environ 3,6 degrés
const APLOMB_MIN := 0.9  # cosinus : plus penchée, elle perd son couvercle
const VITESSE_PIERRE_POSEE_M_S := 0.5

@export var feu: Feu
@export var couvercle: Couvercle
@export var pierres: Array[Objet]

var recipient := Recipient.new(VOLUME_M3, SURFACE_COUVERCLE_M2, EAU_KG, TEMPERATURE_K)
var sim_couvercle := SimCouvercle.new(recipient)
var couvercle_pose := false
var jet := Jet.new()  ## Eau qui coule par-dessus le bord.
var debit_gaz_kg_s := 0.0
var force_couvercle_n := 0.0
var poids_couvercle_n := 0.0  ## Le long de l'axe de la casserole, pierres comprises.

## Un support par objet posé : il suit la casserole et entraîne l'objet.
## Ceux des pierres sont enfants de celui du couvercle, donc elles bougent avec lui.
var _supports: Dictionary[Node, RemoteTransform3D] = {}


func _ready() -> void:
	_creer_parois()
	recipient.rayon_interieur_m = RAYON_INTERIEUR_M
	recipient.hauteur_interieure_m = HAUTEUR_BORD_M - FOND_M
	sim_couvercle.retirer()
	couvercle.attrape.connect(_liberer_couvercle)
	for pierre in pierres:
		pierre.attrape.connect(_on_pierre_attrapee.bind(pierre))


func _physics_process(delta: float) -> void:
	recipient.puissance_w = feu.puissance_recue_w(global_position, RAYON_EXTERIEUR_M, recipient.temperature_paroi_k())
	jet.couper()
	if couvercle_pose:
		_avancer_couvercle_pose(delta)
	else:
		_verser(delta)
		_avancer_couvercle_libre(delta)
	var masse_kg := MASSE_VIDE_KG + recipient.eau_kg
	if absf(masse_kg - mass) > ECART_MASSE_KG:
		mass = masse_kg


## Eau d'un filet qui arrive à cet endroit : elle n'entre que par l'ouverture.
func recevoir_filet(ou: Vector3, masse_kg: float, temperature_k: float) -> void:
	var place := to_local(ou)
	if not couvercle_pose and _est_droite() and Vector2(place.x, place.z).length() < RAYON_INTERIEUR_M:
		recipient.ajouter_eau(masse_kg, temperature_k)


func _verser(delta: float) -> void:
	var gravite := get_gravity()
	var versee_kg := recipient.verser(delta, global_basis.inverse() * gravite)
	if versee_kg <= 0.0:
		return
	jet.couler(get_world_3d().direct_space_state, versee_kg / delta, _point_bas_du_bord(gravite), gravite, [get_rid(), couvercle.get_rid()])
	if jet.touche is Feu:
		jet.touche.recevoir_eau(jet.fin, versee_kg, recipient.temperature_k)


func _point_bas_du_bord(gravite: Vector3) -> Vector3:
	var cote := global_basis.inverse() * gravite
	cote.y = 0.0
	cote = Vector3.BACK if cote.length() < 1e-3 else cote.normalized()
	return to_global(cote * (RAYON_EXTERIEUR_M + 0.005) + Vector3(0.0, HAUTEUR_BORD_M, 0.0))


## Le couvercle posé et les pierres dessus.
func objets_poses() -> Array[Node]:
	return _supports.keys()


func _avancer_couvercle_pose(delta: float) -> void:
	for pierre in pierres:
		if _est_posee(pierre):
			_poser_pierre(pierre)
	var gravite_locale := global_basis.inverse() * get_gravity()
	sim_couvercle.avancer(delta, gravite_locale)
	poids_couvercle_n = -gravite_locale.dot(Recipient.AXE) * sim_couvercle.masse_kg
	debit_gaz_kg_s = sim_couvercle.debit_gaz_kg_s
	force_couvercle_n = (recipient.pression_pa() - Recipient.PRESSION_ATM_PA) * recipient.surface_m2
	_supports[couvercle].position.y = HAUTEUR_BORD_M + sim_couvercle.hauteur_m
	if sim_couvercle.vitesse_choc_m_s > 0.0:
		couvercle.choc.emit(sim_couvercle.vitesse_choc_m_s)
	if sim_couvercle.hauteur_m > HAUTEUR_LIBRE_M or not _est_droite():
		_liberer_couvercle()


func _avancer_couvercle_libre(delta: float) -> void:
	var place := global_transform.affine_inverse() * couvercle.global_transform
	var ecart_m := place.origin.y - HAUTEUR_BORD_M
	var decalage_m := Vector2(place.origin.x, place.origin.z).length()
	var au_dessus := ecart_m > -0.02 and decalage_m < RAYON_EXTERIEUR_M

	# Couvercle de travers ou décalé : le gaz passe aussi par le croissant découvert.
	recipient.ouverture_m2 = recipient.surface_m2
	if au_dessus:
		recipient.ouverture_m2 = minf(recipient.surface_m2,
				sim_couvercle.ouverture_m2(ecart_m) + 2.0 * RAYON_EXTERIEUR_M * decalage_m)
	recipient.avancer(delta)
	poids_couvercle_n = 0.0
	debit_gaz_kg_s = recipient.debit_gaz_kg_s
	force_couvercle_n = recipient.force_couvercle_n if au_dessus else 0.0
	if au_dessus and not couvercle.tenu:
		couvercle.apply_central_force(couvercle.global_basis.y * force_couvercle_n)

	if (not couvercle.tenu and absf(ecart_m) < HAUTEUR_LIBRE_M and decalage_m < DECALAGE_POSE_M
			and place.basis.y.y > ALIGNEMENT_POSE and _est_droite()):
		_poser_couvercle(place, ecart_m)


func _est_droite() -> bool:
	return global_basis.y.dot(haut()) > APLOMB_MIN


func _poser_couvercle(place: Transform3D, ecart_m: float) -> void:
	var vitesse_m_s := (couvercle.linear_velocity - linear_velocity).dot(global_basis.y)
	sim_couvercle.masse_kg = couvercle.mass
	sim_couvercle.poser(ecart_m, vitesse_m_s)
	couvercle_pose = true
	var tour := atan2(-place.basis.x.z, place.basis.x.x)
	var a_plat := Transform3D(Basis(Vector3.UP, tour),
			Vector3(place.origin.x, HAUTEUR_BORD_M + sim_couvercle.hauteur_m, place.origin.z))
	_attacher(couvercle, self, a_plat)


func _liberer_couvercle() -> void:
	if not couvercle_pose:
		return
	var vitesse_m_s: float = sim_couvercle.vitesse_m_s
	for pierre in pierres:
		_detacher(pierre, vitesse_m_s)
	_detacher(couvercle, vitesse_m_s)
	couvercle_pose = false
	sim_couvercle.retirer()


## Une pierre est posée si elle touche, à plat et lentement, le couvercle ou une pierre déjà posée.
func _est_posee(pierre: Objet) -> bool:
	if pierre.tenu or pierre in _supports:
		return false
	if (pierre.linear_velocity - linear_velocity).length() > VITESSE_PIERRE_POSEE_M_S:
		return false
	var axe := (pierre.global_basis.inverse() * global_basis.y).abs()
	if axe[axe.max_axis_index()] < ALIGNEMENT_POSE:
		return false
	for corps in pierre.get_colliding_bodies():
		if corps is Objet and corps in _supports:
			var ecart: Vector3 = global_basis.inverse() * (pierre.global_position - corps.global_position)
			if ecart.y > 0.0 and Vector2(ecart.x, ecart.z).length() < corps.rayon_m:
				return true
	return false


## Choc mou : la quantité de mouvement est conservée.
func _poser_pierre(pierre: Objet) -> void:
	var masse_avant_kg: float = sim_couvercle.masse_kg
	var vitesse_pierre_m_s := (pierre.linear_velocity - linear_velocity).dot(global_basis.y)
	sim_couvercle.masse_kg += pierre.mass
	sim_couvercle.vitesse_m_s = ((masse_avant_kg * sim_couvercle.vitesse_m_s + pierre.mass * vitesse_pierre_m_s)
			/ sim_couvercle.masse_kg)
	var support := _supports[couvercle]
	_attacher(pierre, support, support.global_transform.affine_inverse() * pierre.global_transform)


func _on_pierre_attrapee(pierre: Objet) -> void:
	if pierre not in _supports:
		return
	# Les autres pierres redeviennent libres aussi : celle-ci en portait peut-être une.
	for autre in pierres:
		_detacher(autre, sim_couvercle.vitesse_m_s)
	sim_couvercle.masse_kg = couvercle.mass


func _attacher(objet: Objet, parent: Node3D, place: Transform3D) -> void:
	var support := RemoteTransform3D.new()
	parent.add_child(support)
	support.transform = place
	_supports[objet] = support
	objet.freeze = true
	add_collision_exception_with(objet)
	support.remote_path = support.get_path_to(objet)


func _detacher(objet: Objet, vitesse_m_s: float) -> void:
	if objet not in _supports:
		return
	var support := _supports[objet]
	_supports.erase(objet)
	support.remote_path = NodePath()
	support.queue_free()
	remove_collision_exception_with(objet)
	objet.freeze = false
	objet.linear_velocity = linear_velocity + global_basis.y * vitesse_m_s


## Le corps est creux : un anneau de petites boîtes autour du fond.
func _creer_parois() -> void:
	var boite := BoxShape3D.new()
	boite.size = Vector3(RAYON_EXTERIEUR_M - RAYON_INTERIEUR_M, HAUTEUR_BORD_M,
			2.0 * RAYON_EXTERIEUR_M * tan(PI / NB_PAROIS))
	boite.margin = 0.0005  # bords nets, pour bien guider le couvercle
	for i in NB_PAROIS:
		var paroi := CollisionShape3D.new()
		paroi.shape = boite
		var tour := Basis(Vector3.UP, TAU * i / NB_PAROIS)
		paroi.transform = Transform3D(tour,
				tour * Vector3(0.5 * (RAYON_EXTERIEUR_M + RAYON_INTERIEUR_M), 0.5 * HAUTEUR_BORD_M, 0.0))
		add_child(paroi)
