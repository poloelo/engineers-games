extends Node
## La corde des treuils posés dehors : on prend son crochet, on l'accroche à un tronc abattu ou à un rocher détaché,
## et la machine le traîne. La tension est dans sim/corde.gd, Jolt déplace la charge.
##
## Simplifications :
## - Le tambour se débraye tout seul quand on tire le crochet à la main : la corde suit sans effort.
## - La corde passe à travers le décor et les machines. Lâchée, elle rentre d'un coup.
## - Ce qui était accroché ne l'est plus quand on recharge la partie.
## - Le bateau n'a pas de corde, et elle ne sert pas sur les autres planètes.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Corde := preload("res://sim/corde.gd")

var jeu: Jeu
var liste: Array[Dictionary] = []  ## {machine, treuil, corps, point : dans le repère du corps, corde, enroule}
var en_main := {}  ## Le crochet qu'on tient : {machine, treuil}.


func vider() -> void:
	en_main = {}
	liste.clear()


func commencer(_etat: Dictionary) -> void:
	pass


func etat() -> Dictionary:
	return {}


## Une corde tendue tire sur un vrai objet : le temps ne peut pas passer plus vite pour la machine seule.
func tire() -> bool:
	return liste.any(func(a: Dictionary) -> bool: return a.corde.tension_n > 0.0)


func tient(corps: Node) -> bool:
	return liste.any(func(a: Dictionary) -> bool: return a.corps == corps)


func est_prise(m: Machine, treuil: String) -> bool:
	return liste.any(func(a: Dictionary) -> bool: return a.machine == m and a.treuil == treuil)


## D'où part la corde.
static func tambour(m: Machine, treuil: String) -> Vector3:
	return m.global_transform * m.place_treuil(treuil)


# --- Les gestes ---

func prendre(m: Machine, treuil: String) -> bool:
	if jeu.porte or not m in jeu.machines:
		return false
	for a: Dictionary in liste.duplicate():
		if a.machine == m and a.treuil == treuil:
			_oter(a)
	en_main = {"machine": m, "treuil": treuil}
	return true


func lacher() -> void:
	en_main = {}


static func peut_tenir(corps: Node) -> bool:
	return corps is RigidBody3D and corps.get_meta("role", "") in ["bois", "bloc"] and not corps.ancre


func accrocher(corps: Node, ou: Vector3) -> bool:
	if not peut_tenir(corps):
		return false
	var b := corps as RigidBody3D
	var longueur := tambour(en_main.machine, en_main.treuil).distance_to(ou)
	var k: Dictionary = en_main.machine.posee.mecanisme.cordes[en_main.treuil]
	k.enroule_m = 0.0
	liste.append({"machine": en_main.machine, "treuil": en_main.treuil, "corps": b, "point": b.to_local(ou), "corde": Corde.new(longueur), "enroule": 0.0})
	en_main = {}
	return true


func decrocher(corps: Node) -> void:
	for a: Dictionary in liste.duplicate():
		if a.corps == corps:
			_oter(a)


func quitter(m: Machine) -> void:
	if not en_main.is_empty() and en_main.machine == m:
		en_main = {}
	for a: Dictionary in liste.duplicate():
		if a.machine == m:
			_oter(a)


func _oter(a: Dictionary) -> void:
	liste.erase(a)
	a.machine.posee.mecanisme.cordes[a.treuil].tension_n = 0.0


# --- La traction ---

## Avant que les machines n'avancent.
func avancer(duree_s: float) -> void:
	if not en_main.is_empty() and (jeu.a_bord or jeu.planete.ici != 0
			or tambour(en_main.machine, en_main.treuil).distance_to(jeu.joueur.global_position) > Corde.MAX_M):
		lacher()
		jeu.evenement.emit("refus")
	for a: Dictionary in liste.duplicate():
		# Un tronc qu'on coupe devient deux rondins neufs : la corde tombe avec l'ancien.
		if not is_instance_valid(a.corps) or a.corps.is_queued_for_deletion() or a.corps.ancre:
			_oter(a)
			continue
		var b: RigidBody3D = a.corps
		var k: Dictionary = a.machine.posee.mecanisme.cordes[a.treuil]
		var point := b.global_transform * (a.point as Vector3)
		var vers := tambour(a.machine, a.treuil) - point
		var v := b.linear_velocity + b.angular_velocity.cross(point - b.global_transform * b.center_of_mass)
		var avale: float = absf(k.enroule_m) - a.enroule
		a.enroule = absf(k.enroule_m)
		k.tension_n = a.corde.tendre(vers.length(), k.enroule_m, avale / duree_s - v.dot(vers.normalized()), b.mass)
		if k.tension_n > 0.0:
			b.apply_force(vers.normalized() * k.tension_n, point - b.global_position)
			b.sleeping = false
			var porteur := jeu.chariot_de(a.machine)
			if porteur:
				porteur.tirer(-vers.normalized() * k.tension_n, tambour(a.machine, a.treuil))
