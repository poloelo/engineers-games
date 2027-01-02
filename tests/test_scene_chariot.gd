extends RefCounted
## Le chariot dans le vrai monde, avec Jolt : on monte, on roule, on tourne, on s'arrête. L'affichage du paysage est coupé.

const Jeu := preload("res://monde/jeu.gd")
const Chariot := preload("res://monde/chariot.gd")
const Exemples := preload("res://sim/exemples.gd")
const Roulage := preload("res://sim/roulage.gd")

var scene: Node
var jeu: Jeu
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_chariot.json"
	scene.get_node("MondeBleu").fichier = "user://test_chariot_plan.json"
	await arbre.process_frame
	arbre.root.add_child(scene)
	scene.get_node("Planete").set_process(false)
	scene.get_node("Decor").portee_m = 250.0
	jeu.commencer({"monde": {"graine": 8}})
	scene.get_node("Menu")._fermer()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _attendre(30)


func _attendre(pas: int) -> void:
	for i in pas:
		await arbre.physics_frame


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


## Le modèle, sous pression et lancé, à cet endroit.
func _chariot(est: float, nord: float, cap := 0.0) -> Chariot:
	var plan := Exemples.chariot_a_vapeur()
	var ch := {}
	for id: String in plan.pieces:
		if plan.pieces[id].type == "chaudiere":
			ch[id] = {"eau_kg": 8.0, "temperature_k": 415.0}
	jeu._creer_machine(plan, {"chaudieres": ch, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true, "vitesses": [-25.0]}, est, nord, jeu.sol_m(est, nord), cap)
	return jeu.chariot_de(jeu.machines[-1])


func _etat(c: Chariot) -> String:
	var ou := jeu._place_de(c.machine)
	return "est %.2f nord %.2f sol+%.3f cap %.2f v %.2f pente %.3f penche %.3f charges %s axe %.1f" % [ou.x, ou.y, ou.z - jeu.sol_m(ou.x, ou.y), ou.w, c.vitesse_m_s,
			c.global_basis.x.dot(jeu.joueur.up_direction), c.global_basis.z.dot(jeu.joueur.up_direction), c.roues.map(func(r: Dictionary) -> int: return int(r.charge_n)), c.machine.posee.vitesse_rad_s()]


func _touche(quoi: Key, enfoncee: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = quoi
	e.keycode = quoi
	e.pressed = enfoncee
	Input.parse_input_event(e)


## Le chemin fait depuis ce point, vers l'avant du chariot.
func _fait(c: Chariot, de: Vector3) -> float:
	var ici := jeu.reperer(c.global_position)
	return Vector2(ici.x - de.x, ici.y - de.y).length()


func test_rouler(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var c := _chariot(0.5, 14.0)
	await _attendre(60)
	var de := jeu.reperer(c.global_position)
	await _attendre(90)
	var ok := _dire("Posé, il ne bouge pas (m)", _fait(c, de) < 0.01 and c.linear_velocity.length() < 0.02, _fait(c, de))
	var porte := 0.0
	for r in c.roues:
		porte += r.charge_n
	ok = _dire("Ses roues portent son poids (N)", absf(porte - c.mass * 9.81) < 0.03 * c.mass * 9.81, [porte, c.mass * 9.81]) and ok
	jeu._monter(c)
	await _attendre(30)
	c.commander(true)
	await _attendre(600)
	print("       ", _etat(c))
	ok = _dire("En 10 s il a roulé, chaudière devant (m)", _fait(c, de) > 12.0 and _fait(c, de) < 26.0 and jeu.reperer(c.global_position).x < de.x, _fait(c, de)) and ok
	ok = _dire("Le conducteur est sur son plancher (m)", jeu.joueur.global_position.distance_to(c.siege.global_position + jeu.joueur.up_direction * 0.85) < 0.1, jeu.joueur.global_position.distance_to(c.siege.global_position)) and ok
	ok = _dire("Le temps ne s'accélère pas pour lui", jeu._un_chariot_roule(), c.vitesse_m_s) and ok
	de = jeu.reperer(c.global_position)
	c.commander(false)
	await _attendre(240)
	print("       ", _etat(c))
	ok = _dire("Embrayages lâchés, frein serré, il s'arrête (m)", absf(c.vitesse_m_s) < 0.03 and _fait(c, de) < 4.0, _fait(c, de)) and ok
	ok = _dire("La machine, elle, tourne toujours (rad/s)", absf(c.machine.posee.vitesse_rad_s()) > 30.0, c.machine.posee.vitesse_rad_s()) and ok
	scene.free()
	return ok


func test_tourner(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var c := _chariot(0.5, 14.0)
	jeu._monter(c)
	_touche(KEY_W, true)
	await _attendre(2)
	_touche(KEY_W, false)
	await _attendre(148)
	var cap := jeu._place_de(c.machine).w
	_touche(KEY_D, true)
	await _attendre(150)
	_touche(KEY_D, false)
	var tour := wrapf(jeu._place_de(c.machine).w - cap, -PI, PI)
	print("       ", _etat(c))
	var ok := _dire("Barre à droite, il tourne à droite (rad)", tour < -0.4, tour)
	ok = _dire("Et reste sur ses roues", c.global_basis.y.dot(jeu.joueur.up_direction) > 0.95, c.global_basis.y.dot(jeu.joueur.up_direction)) and ok
	scene.free()
	return ok


## E sur le plancher : monter, descendre. La partie gardée le retrouve. X le démonte et rend tout.
func test_monter(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var c := _chariot(0.5, 14.0)
	await _attendre(60)
	var s := jeu.reperer(c.siege.global_position)
	jeu.teleporter(s.x + 1.4, s.y, jeu.sol_m(s.x + 1.4, s.y) + 0.87, 0.5 * PI)
	await _attendre(3)
	var reperes: Node = scene.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() == preload("res://vue/reperes.gd"))[0]
	var ok := _dire("On vise le plancher", jeu.role_vise() == "siege", reperes._ce_qu_on_regarde(jeu))
	if not scene.get_node("Recolte").utiliser():
		jeu.utiliser()
	await _attendre(3)
	ok = _dire("Monté", jeu.a_bord and jeu.conduit == c and not jeu.en_bateau(), reperes._ce_qu_on_regarde(jeu)) and ok
	c.commander(true)
	await _attendre(60)
	var ici := jeu._place_de(c.machine)
	var garde: Dictionary = JSON.parse_string(JSON.stringify(jeu.etat()))
	jeu.commencer(garde)
	await _attendre(30)
	c = jeu.chariot_de(jeu.machines[0])
	var la := jeu._place_de(c.machine)
	ok = _dire("Rechargé, il est là et on le conduit toujours", jeu.conduit == c and Vector2(la.x - ici.x, la.y - ici.y).length() < 1.5 and absf(la.w - ici.w) < 0.1, [ici, la]) and ok
	jeu._descendre_du_chariot()
	await _attendre(30)
	ok = _dire("Descendu, à côté (m)", not jeu.a_bord and jeu.joueur.global_position.distance_to(c.siege.global_position) < 3.0, jeu.joueur.global_position.distance_to(c.siege.global_position)) and ok
	ok = _dire("Pas de câble à un chariot", not jeu.tient_en_place(c.machine) and jeu.machine_de_la_pompe() == null, "") and ok
	jeu._retirer(jeu.machines.pop_back())
	await _attendre(3)
	ok = _dire("Démonté, il ne reste rien", jeu.planete.objets.all(func(o: Node) -> bool: return not o is Chariot), jeu.machines.size()) and ok
	scene.free()
	return ok


## Froid et freiné, il ne coûte plus rien. Une corde qui tire le réveille, et le tire.
func test_froid_et_tire(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	jeu._creer_machine(Exemples.chariot_a_vapeur(), {}, 0.5, 14.0, jeu.sol_m(0.5, 14.0), 0.0)
	var c: Chariot = jeu.chariot_de(jeu.machines[-1])
	for k: Dictionary in c.machine.posee.mecanisme.cylindres.values():
		k.chambre.temperature_k = k.chambre.temperature_ext_k  # une machine neuve arrive tiède : on n'attend pas
		k.chambre.temperature_metal_k = k.chambre.temperature_ext_k
	c.commander(false)
	await _attendre(240)
	var ok := _dire("Froid et freiné, il dort", c.freeze, _etat(c))
	c.commander(true)
	var de := jeu.reperer(c.global_position)
	# 400 N vers l'avant pendant 1 s. Il faut aussi lancer ses roues et la machine qui y est embrayée : il part moins vite qu'un bloc.
	for i in 60:
		c.tirer(c.global_basis.x * c.avant * 400.0, c.global_transform * c.center_of_mass)
		await arbre.physics_frame
	var v := c.linear_velocity.length()
	var bloc := (400.0 - Roulage.ROULEMENT * c.mass * 9.81) / c.mass
	print("       %.2f m/s, un bloc ferait %.2f m/s, %s" % [v, bloc, _etat(c)])
	ok = _dire("Tiré, il roule (m/s)", v > 0.02 and v < bloc, v) and ok
	scene.free()
	return ok


## Une vraie côte de la prairie.
func test_cote(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	# La première pente régulière de 10 à 15 %, sur 18 m, dans une direction ou une autre.
	var ou := Vector3.INF
	for i in 6000:
		var p := Vector2.from_angle(i * 2.4) * (12.0 + 0.05 * i)
		var cap := i * 0.7
		var u := -Vector2.from_angle(cap)
		var z := range(4).map(func(k: int) -> float: return jeu.sol_m(p.x + 6.0 * k * u.x, p.y + 6.0 * k * u.y))
		if z[0] > 2.0 and range(3).all(func(k: int) -> bool: return z[k + 1] - z[k] > 0.6 and z[k + 1] - z[k] < 0.9):
			ou = Vector3(p.x, p.y, cap)
			break
	if not _dire("Une côte", ou.is_finite(), ou):
		scene.free()
		return false
	jeu.teleporter(ou.x, ou.y + 3.0, jeu.sol_m(ou.x, ou.y + 3.0) + 0.9)
	await _attendre(20)
	var c := _chariot(ou.x, ou.y, ou.z)
	c.commander(false)
	await _attendre(90)
	var de := jeu.reperer(c.global_position)
	await _attendre(120)
	var ok := _dire("Freiné dans la côte, il tient (m)", _fait(c, de) < 0.03, _fait(c, de))
	jeu._monter(c)
	c.commander(true)
	for i in 4:
		await _attendre(120)
		print("       ", _etat(c))
	ok = _dire("En 8 s il monte, et prend encore de la vitesse (m)", jeu.reperer(c.global_position).z - de.z > 0.5 and absf(c.vitesse_m_s) > 0.9, jeu.reperer(c.global_position).z - de.z) and ok
	scene.free()
	return ok
