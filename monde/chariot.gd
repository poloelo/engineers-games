extends RigidBody3D
## Une machine posée sur ses roues. Jolt porte et fait tomber le châssis ; les roues sont dans sim/roulage.gd,
## et ce qui les fait tourner dans la machine elle-même, qui sent tout le véhicule au bout de son axe.
## L'origine est celle de la machine : au milieu du bas, le plan debout, sa droite vers +X.
##
## Simplifications :
## - Chaque roue touche le sol en un point, droit sous elle. Elle ne cogne pas une pierre de face : elle monte dessus.
## - Les lames qui portent les roues n'ont pas de poids.
## - Le bois et l'eau sont comptés au milieu de leur soute, l'eau de la chaudière avec le reste de la machine.
## - Une roue directrice pivote sans effort pour le conducteur.
## - Les bras d'un râteau ne cognent rien, seules ses dents poussent.
## - Renversé, il ne perd ni son eau ni son feu. X le démonte.
## - Rechargé, il est remis debout et arrêté.

const Machine := preload("res://monde/machine.gd")
const Formes := preload("res://monde/formes.gd")
const Pieces := preload("res://sim/pieces.gd")
const Poids := preload("res://sim/poids.gd")
const Roulage := preload("res://sim/roulage.gd")
const Rateau := preload("res://sim/rateau.gd")

const VOIE_MIN_M := 1.0  # d'une roue à l'autre, pour ne pas verser
const ECART_M := 0.1  # de la machine à ses roues
const SOUTE_M := 0.2  # le bois et l'eau, juste devant la machine
const SIEGE_M := 0.35  # du bord de la machine au conducteur, entre les roues de derrière
const PLANCHER_M := 0.35  # au-dessus du bas des roues
const BARRE_S := 0.5  # du milieu à fond
const BAISSE := 0.95  # un râteau dont les dents sont par terre
const GARDE_M := 0.04  # elles frôlent le sol, sans s'y coincer
const REPOS_M_S := 0.01
const REPOS_S := 1.0

var machine: Machine
var roues: Array[Dictionary] = []  ## Deux par roue du plan : {id, place, rayon_m, directrice, plie_m, braque_rad, charge_n}
var rateaux: Array[Dictionary] = []  ## {id, pivot, cote, bras_m, angle_rad, leve_m, groupes : [{forme, z, bas_m}]}
var avant := 1.0  ## Le côté du plan où il va : celui des roues directrices, 1 à droite, -1 à gauche.
var siege: StaticBody3D
var barre := 0.0  ## Où le conducteur tient la direction : -1 à gauche, 1 à droite.
var vitesse_m_s := 0.0  ## Vers la droite du plan.
var conducteur := false

var _direction := 0.0  # où elle en est
var _pivot := 0.0  # autour de quoi il tourne, le long du plan
var _centre := Vector3.ZERO
var _tire := Vector3.ZERO  # par les cordes, pendant ce pas
var _calme_s := 0.0
var _attend := false


static func a_des_roues(plan: Machine.Plan) -> bool:
	return plan.pieces.values().any(func(p: Dictionary) -> bool: return p.type == "roue")


func _init(m: Machine) -> void:
	machine = m
	m.chariot = true
	# Le regard la touche, et ses manettes. Jolt ne cogne que le châssis : elle est fixe, elle le retiendrait.
	for corps: Node in [m] + m.get_children():
		if corps is CollisionObject3D:
			corps.collision_layer = Formes.VISABLE
	collision_layer = Formes.SOLIDE
	collision_mask = Formes.SOLIDE
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.0
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.6
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var plan := m.posee.plan
	var milieu_z := 0.5 * (m.profond.x + m.profond.y)
	var demi_voie := 0.5 * maxf(VOIE_MIN_M, m.profond.y - m.profond.x + 2.0 * ECART_M)
	var fixes: Array[float] = []
	var tournent: Array[float] = []
	var bas := INF
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if piece.type != "roue":
			continue
		var x := m.place(Pieces.position(piece)).x
		(tournent if piece.directrice > 0.5 else fixes).append(x)
		bas = minf(bas, m.place(Pieces.position(piece)).y - piece.rayon_m)
		for cote: float in [-1.0, 1.0]:
			roues.append({"id": id, "place": m.place(Pieces.position(piece), milieu_z + cote * demi_voie), "rayon_m": piece.rayon_m,
					"directrice": piece.directrice > 0.5, "plie_m": Roulage.DEBAT_M, "braque_rad": 0.0, "charge_n": 0.0})
	_pivot = _moyenne(fixes if fixes else tournent)
	avant = -1.0 if tournent and _moyenne(tournent) < _pivot else 1.0
	m.cote_soute = avant
	# Le châssis, sans ses roues : trop bas, il frotte.
	var sans_roues: Machine.Plan = Machine.Plan.lire(plan.en_texte())
	for id: String in sans_roues.pieces.keys():
		if sans_roues.pieces[id].type in ["roue", "rateau"]:
			sans_roues.retirer(id)
	var cadre := Machine.cadre_de(sans_roues) if sans_roues.pieces else Rect2(Pieces.position(plan.pieces[roues[0].id]) - Vector2(0.3, 0.05), Vector2(0.6, 0.1))
	var boite := BoxShape3D.new()
	boite.size = Vector3(cadre.size.x - 0.02, cadre.size.y - 0.02, m.profond.y - m.profond.x - 0.02)
	Formes.solide(self, boite, Transform3D(Basis(), m.place(cadre.get_center(), milieu_z)))
	# Ce qu'on vise de la machine s'arrête là aussi : entre les roues de derrière, il y a le conducteur.
	var visee := BoxShape3D.new()
	visee.size = boite.size + Vector3.ONE * 0.04
	var forme: CollisionShape3D = m.get_child(0)
	forme.shape = visee
	forme.position = m.place(cadre.get_center(), milieu_z)
	siege = Formes.corps("siege", Formes.VISABLE)
	m.plancher_m = bas + PLANCHER_M - 0.1
	siege.position = Vector3(m.place(cadre.get_center()).x - avant * (0.5 * cadre.size.x + SIEGE_M), bas + PLANCHER_M, milieu_z)
	var marche := BoxShape3D.new()
	marche.size = Vector3(0.6, 1.3, 0.8)
	Formes.solide(siege, marche, Transform3D(Basis(), Vector3(0.0, 0.65, 0.0)))
	add_child(siege)
	for id: String in plan.pieces:
		if plan.pieces[id].type == "rateau":
			_atteler(id, plan, bas, milieu_z)
	add_child(m)
	_centre = Poids.centre(plan)
	_centre = m.place(Vector2(_centre.x, _centre.y), _centre.z)
	_peser()


## Les dents d'un râteau : chaque groupe est une planche à part, que le sol soulève.
func _atteler(id: String, plan: Machine.Plan, bas: float, milieu_z: float) -> void:
	var piece: Dictionary = plan.pieces[id]
	var r := {"id": id, "pivot": machine.place(Pieces.position(piece), milieu_z), "cote": Rateau.cote(plan, piece), "bras_m": piece.bras_m,
			"angle_rad": 0.0, "groupes": []}
	for i in Rateau.GROUPES:
		var boite := BoxShape3D.new()
		boite.size = Vector3(0.05, Rateau.DENTS_M, Rateau.LARGE_M / Rateau.GROUPES - 0.01)
		var forme := CollisionShape3D.new()
		forme.shape = boite
		add_child(forme)
		r.groupes.append({"forme": forme, "z": milieu_z + Rateau.LARGE_M * ((i + 0.5) / Rateau.GROUPES - 0.5), "bas_m": bas})
	rateaux.append(r)
	_placer_dents(r, bas, machine.posee.mecanisme.leviers[id].valeur)


## sol_m : le sol sous ses dents, en moyenne, dans le repère du chariot.
func _placer_dents(r: Dictionary, sol_m: float, baisse: float) -> void:
	r.angle_rad = Rateau.angle_rad(r.pivot.y - sol_m, r.bras_m, baisse)
	var bout: Vector3 = r.pivot + r.bras_m * Vector3(r.cote * cos(r.angle_rad), sin(r.angle_rad), 0.0)
	for g: Dictionary in r.groupes:
		var bas: float = bout.y - Rateau.DENTS_M
		if baisse > BAISSE:
			bas = clampf(g.bas_m, bas - Rateau.JEU_M, bas + Rateau.JEU_M)
		var ou := Vector3(bout.x, bas + GARDE_M + 0.5 * Rateau.DENTS_M, g.z)
		if g.forme.position.distance_to(ou) > 0.004:  # Jolt refait le châssis à chaque fois
			g.forme.position = ou


## Le râteau touche le sol, qui le porte et le griffe.
func _ratisser(duree_s: float, gravite: Vector3) -> void:
	var b := global_basis.orthonormalized()
	var com := global_transform * center_of_mass
	for r in rateaux:
		var baisse: float = machine.posee.mecanisme.leviers[r.id].valeur
		var total := 0.0
		var nb := 0
		var x: float = r.pivot.x + r.cote * r.bras_m * cos(r.angle_rad)
		var contacts: Array[Dictionary] = []
		for g: Dictionary in r.groupes:
			var v := _sol_sous(global_transform * Vector3(x, r.pivot.y + 0.5, g.z), -b.y)
			if v:
				g.bas_m = (global_transform.affine_inverse() * (v.position as Vector3)).y
				total += g.bas_m
				nb += 1
				contacts.append(v)
		if nb:
			_placer_dents(r, total / nb, baisse)
		if baisse <= BAISSE:
			continue
		for v in contacts:
			var charge := Rateau.pose_kg(r.bras_m) * gravite.length() / Rateau.GROUPES
			var vitesse := linear_velocity + angular_velocity.cross(v.position - com)
			vitesse -= v.normal * vitesse.dot(v.normal)
			apply_force(v.normal * charge, v.position - global_position)
			tirer(-vitesse.normalized() * Rateau.griffe_n(charge, vitesse.length(), mass / Rateau.GROUPES, duree_s), v.position)


## Le sol ou le rocher fixe qui est là-dessous, pas ce qui traîne dessus.
func _sol_sous(d_ou: Vector3, bas: Vector3) -> Dictionary:
	var rayon := PhysicsRayQueryParameters3D.create(d_ou, d_ou + 2.5 * bas, Formes.SOLIDE, [get_rid()])
	for i in 4:
		var v := get_world_3d().direct_space_state.intersect_ray(rayon)
		if v.is_empty() or v.normal.dot(bas) > -0.3:
			return {}
		if not v.collider is RigidBody3D:
			return v
		rayon.exclude = rayon.exclude + [v.rid]
	return {}


## Le conducteur baisse ou lève ce qu'il peut, avec leurs manettes. Renvoie false s'il n'y a rien.
func manier_rateau() -> bool:
	var fait := false
	for r in rateaux:
		for id: String in machine.posee.mecanisme.leviers[r.id].manettes:
			machine.posee.basculer(id)
			fait = true
	return fait


func rateau_baisse() -> bool:
	return rateaux.any(func(r: Dictionary) -> bool: return machine.posee.mecanisme.leviers[r.id].valeur > 0.5)


static func _moyenne(xs: Array[float]) -> float:
	var total := 0.0
	for x in xs:
		total += x
	return total / xs.size()


## Le plancher où se tient le conducteur.
func place_conducteur() -> Vector3:
	return siege.position


## Ce qu'il pèse, et où. La réserve est dans la soute, le conducteur derrière.
func _peser() -> void:
	var soute_kg := machine.posee.bois_kg + machine.posee.eau_kg
	var homme_kg := Roulage.CONDUCTEUR_KG if conducteur else 0.0
	var total := machine.masse_kg() + homme_kg
	var ou := (_centre * (total - soute_kg - homme_kg)
			+ Vector3(avant * (0.5 * machine.cadre.size.x + SOUTE_M), siege.position.y, siege.position.z) * soute_kg
			+ (siege.position + Vector3.UP) * homme_kg) / total
	if absf(total - mass) > 0.5 or ou.distance_to(center_of_mass) > 0.005:
		mass = total
		center_of_mass = ou


## Avancer : le conducteur pousse ce qui met la machine au travail et lâche les freins. Sinon l'inverse.
## Ce sont les manettes du plan, comme si on les basculait une par une.
func commander(avancer_veut: bool) -> void:
	var leviers := machine.posee.mecanisme.leviers
	# Sans embrayage ni frein à tirer, il ne reste que la vapeur à couper.
	var coupe_tout := not leviers.values().any(func(l: Dictionary) -> bool: return l.manettes and l.type in ["embrayage", "frein"])
	for id: String in machine.posee.voulues:
		for l: Dictionary in leviers.values():
			if id in l.manettes and l.type != "rateau" and (avancer_veut or coupe_tout or l.type in ["embrayage", "frein"]):
				machine.posee.voulues[id] = float(avancer_veut != (l.type == "frein"))


## Une corde tire sur lui, à cet endroit du monde.
func tirer(force: Vector3, ou: Vector3) -> void:
	if freeze:
		_reveiller()
	_tire += force
	apply_force(force, ou - global_position)


func roule() -> bool:
	return not freeze and absf(vitesse_m_s) > 0.05


## part : ce que ce pas vaut dans le pas de Jolt, quand le temps des machines passe plus vite.
func avancer(duree_s: float, gravite: Vector3, part := 1.0) -> void:
	_direction = move_toward(_direction, barre if conducteur else 0.0, duree_s / BARRE_S)
	_peser()
	if freeze:
		machine.posee.mecanisme.rouler(0.0, mass, {}, 0.0)
		machine.avancer(duree_s)
		if conducteur or _attend or not machine.endormie:
			_reveiller()
		return
	var b := global_basis.orthonormalized()
	var com := global_transform * center_of_mass
	var espace := get_world_3d().direct_space_state
	var touche: Array[Dictionary] = []
	var charges := {}
	var porte := 0.0
	for r in roues:
		var moyeu := global_transform * (r.place as Vector3)
		var rayon := PhysicsRayQueryParameters3D.create(moyeu + 0.5 * r.rayon_m * b.y, moyeu - (r.rayon_m + Roulage.DEBAT_M) * b.y, Formes.SOLIDE, [get_rid()])
		var v := espace.intersect_ray(rayon)
		r.charge_n = 0.0
		r.plie_m = 0.0
		r.braque_rad = -_direction * Roulage.BRAQUAGE_RAD * signf((r.place.x - _pivot) * avant) if r.directrice else 0.0
		if v.is_empty() or v.normal.dot(b.y) < 0.3:
			continue
		r.plie_m = r.rayon_m + Roulage.DEBAT_M - (moyeu - v.position).dot(b.y)
		var vitesse := linear_velocity + angular_velocity.cross(v.position - com)
		r.charge_n = Roulage.portee_n(r.plie_m, -vitesse.dot(v.normal), mass / roues.size(), gravite.length())
		charges[r.id] = charges.get(r.id, 0.0) + r.charge_n
		porte += r.charge_n
		touche.append({"roue": r, "ou": v.position, "normale": v.normal, "vitesse": vitesse})
	vitesse_m_s = linear_velocity.dot(b.x)
	_ratisser(duree_s, gravite)
	var pousse_n := (gravite * mass + _tire).dot(b.x)
	_tire = Vector3.ZERO
	var m := machine.posee.mecanisme
	m.rouler(vitesse_m_s, mass, charges, pousse_n)
	machine.avancer(duree_s)
	var apres: float = m.axes.vitesse_rad_s[m.axe_sol]
	var retenu := (mass * (apres - vitesse_m_s) / duree_s - pousse_n) * part  # ce que le sol et l'air ajoutent à la traction
	for t in touche:
		var r: Dictionary = t.roue
		var n: Vector3 = t.normale
		var cap := (b.x.rotated(b.y, r.braque_rad))
		cap = (cap - n * cap.dot(n)).normalized()
		var cote := n.cross(cap)
		var traction: float = m.roues_sol[r.id].elan_ns / duree_s * part * r.charge_n / charges[r.id] if charges[r.id] > 0.0 else 0.0
		retenu -= traction
		# De côté, chaque roue arrête sa part de la masse.
		var part_kg: float = mass * r.charge_n / porte if porte > 0.0 else 0.0
		var travers := Roulage.travers_n(-part_kg * (0.5 * t.vitesse.dot(cote) / duree_s * part + gravite.dot(cote)), traction, r.charge_n)
		apply_force(n * r.charge_n * part + cap * traction + cote * travers, t.ou - global_position)
	apply_central_force(b.x * retenu)
	_calmer(duree_s)


## Le sol n'est pas encore là, ou il est en pause.
func attendre() -> void:
	freeze = true
	_attend = true


## Arrêté, tenu et froid : plus rien ne changerait, il devient fixe jusqu'à ce qu'on s'en serve.
func _calmer(duree_s: float) -> void:
	var calme := not conducteur and linear_velocity.length() < REPOS_M_S and angular_velocity.length() < REPOS_M_S and machine.endormie
	_calme_s = _calme_s + duree_s if calme else 0.0
	if _calme_s > REPOS_S:
		freeze = true


func _reveiller() -> void:
	freeze = false
	_attend = false
	_calme_s = 0.0
