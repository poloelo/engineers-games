extends RefCounted
## Le treuil dans le vrai monde, avec Jolt : il traîne un vrai rondin. L'affichage du paysage est coupé.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Recolte := preload("res://monde/recolte.gd")
const Bois := preload("res://monde/bois.gd")
const Exemples := preload("res://sim/exemples.gd")
const Pieces := preload("res://sim/pieces.gd")
const Tronc := preload("res://sim/tronc.gd")
const Corde := preload("res://sim/corde.gd")
const Reperes := preload("res://vue/reperes.gd")

var scene: Node
var jeu: Jeu
var recolte: Recolte
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_treuil.json"
	scene.get_node("MondeBleu").fichier = "user://test_treuil_plan.json"
	await arbre.process_frame
	arbre.root.add_child(scene)
	recolte = scene.get_node("Recolte")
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


## Aller à cet endroit (est, nord) et regarder un point du monde.
func _regarder_de(est: float, nord: float, p: Vector3) -> void:
	var ou := jeu.reperer(p)
	jeu.teleporter(est, nord, jeu.sol_m(est, nord) + 0.87)
	await _attendre(3)
	p = jeu.point(ou.x, ou.y, ou.z)
	var haut: Vector3 = jeu.joueur.up_direction
	var v: Vector3 = p - jeu.joueur.oeil().origin
	jeu.joueur.global_basis = Basis.looking_at((v - haut * v.dot(haut)).normalized(), haut)
	jeu.joueur.get_node("Camera").rotation.x = asin(clampf(v.normalized().dot(haut), -0.99, 0.99))
	await _attendre(1)


## La machine réglée, sous pression et lancée.
func _machine(est: float, nord: float) -> Machine:
	var plan := Exemples.treuil_a_vapeur()
	var ch := {}
	for id: String in plan.pieces:
		if plan.pieces[id].type == "chaudiere":
			ch[id] = {"eau_kg": 8.0, "temperature_k": 410.0}
	jeu._creer_machine(plan, {"chaudieres": ch, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true, "vitesses": [-25.0]}, est, nord, jeu.sol_m(est, nord), 0.0)
	return jeu.machines[-1]


func _manette(m: Machine, type: String) -> String:
	for id: String in m.posee.plan.pieces:
		if m.posee.plan.pieces[id].type == type:
			return Pieces.voisin(m.posee.plan, id, "levier")[0]
	return ""


func _milieu(b: RigidBody3D) -> Vector3:
	return b.global_transform * b.center_of_mass


func test_trainer_un_rondin(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var m := _machine(0.5, 16.0)
	var id: String = m.posee.mecanisme.cordes.keys()[0]
	# Un rondin de 1,6 m, trop lourd pour deux bras, couché à 6,5 m devant le treuil.
	var b: Bois = Bois.creer(Tronc.new(PackedVector2Array([Vector2(0.0, 0.25), Vector2(1.6, 0.24)])), "prairie_arbre_b", 1.0, false, false)
	var ici := jeu.reperer(jeu.cordes.tambour(m, id))
	recolte._ajouter(b, jeu.repere(ici.x - 0.8, ici.y - 6.5, jeu.sol_m(ici.x, ici.y - 6.5) + 0.3) * Transform3D(Basis(Vector3.BACK, -0.5 * PI), Vector3.ZERO))
	await _attendre(60)
	var ok := _dire("Le rondin pèse plus que deux bras ne soulèvent (kg)", b.mass * 9.81 > Recolte.FORCE_N, b.mass)
	var reperes: Reperes = scene.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is Reperes)[0]
	await _regarder_de(ici.x, ici.y - 1.9, m.global_transform * m.place_crochet(id))
	ok = _dire("On vise le crochet", jeu.role_vise() == "crochet", reperes._ce_qu_on_regarde(jeu)) and ok
	jeu.utiliser()
	ok = _dire("Il est en main", not jeu.cordes.en_main.is_empty(), jeu.cordes.en_main.size()) and ok
	var p := jeu.reperer(_milieu(b))
	await _regarder_de(p.x, p.y - 1.6, _milieu(b))
	ok = _dire("On vise le rondin", jeu.viser().get("collider") == b, reperes._ce_qu_on_regarde(jeu)) and ok
	# Par la touche E de la récolte d'abord, comme au clavier : elle doit laisser passer.
	if not recolte.utiliser():
		jeu.utiliser()
	ok = _dire("Accroché", jeu.cordes.tient(b) and recolte.tenu == null, reperes._ce_qu_on_regarde(jeu)) and ok
	if not ok:
		scene.free()
		return false
	await _attendre(60)
	var depart := _milieu(b).distance_to(jeu.cordes.tambour(m, id))
	m.posee.basculer(_manette(m, "embrayage"))
	var force := 0.0
	for i in 12:
		await _attendre(60)
		force = maxf(force, jeu.cordes.liste[0].corde.tension_n)
	var la := _milieu(b).distance_to(jeu.cordes.tambour(m, id))
	print("       de %.2f à %.2f m, %.0f N au plus, axe à %.1f rad/s" % [depart, la, force, m.posee.vitesse_rad_s()])
	ok = _dire("En 12 s, il a avancé (m)", depart - la > 1.2 and depart - la < 3.5, depart - la) and ok
	# Jusqu'au bout : il bute contre la machine, la corde tire fort, et rien ne s'envole.
	for i in 20:
		await _attendre(60)
	la = _milieu(b).distance_to(jeu.cordes.tambour(m, id))
	var v := b.linear_velocity.length()
	print("       au bout : %.2f m, %.3f m/s, %.0f N, axe à %.1f rad/s" % [la, v, jeu.cordes.liste[0].corde.tension_n, m.posee.vitesse_rad_s()])
	ok = _dire("Il est arrivé, calme (m)", la < 3.0 and v < 0.6, la) and ok
	# X sur le rondin le décroche.
	p = jeu.reperer(_milieu(b))
	await _regarder_de(p.x, p.y - 1.6, _milieu(b))
	jeu.demonter()
	ok = _dire("Décroché", not jeu.cordes.tient(b) and jeu.machines.size() == 1 and m.posee.mecanisme.cordes[id].tension_n == 0.0, jeu.cordes.liste.size()) and ok
	scene.free()
	return ok


## Ce qui tient au sol ne s'accroche pas, le rondin coupé fait tomber la corde, et la machine démontée l'emporte.
func test_ce_qui_lache(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var m := _machine(0.5, 16.0)
	var id: String = m.posee.mecanisme.cordes.keys()[0]
	var b: Bois = Bois.creer(Tronc.new(PackedVector2Array([Vector2(0.0, 0.1), Vector2(1.0, 0.1)])), "prairie_arbre_b", 1.0, false, false)
	recolte._ajouter(b, jeu.repere(0.5, 10.0, jeu.sol_m(0.5, 10.0) + 0.3) * Transform3D(Basis(Vector3.BACK, -0.5 * PI), Vector3.ZERO))
	await _attendre(10)
	var ok := _dire("Un arbre debout ne s'accroche pas", not jeu.cordes.peut_tenir(jeu.arbres[0].noeud) and jeu.cordes.peut_tenir(b), "")
	jeu.cordes.prendre(m, id)
	jeu.cordes.accrocher(b, _milieu(b))
	await _attendre(5)
	recolte._oublier(b)
	await _attendre(5)
	ok = _dire("Le rondin disparu, la corde tombe", jeu.cordes.liste.is_empty() and m.posee.mecanisme.cordes[id].tension_n == 0.0, jeu.cordes.liste.size()) and ok
	# Trop loin, le crochet échappe.
	jeu.cordes.prendre(m, id)
	jeu.teleporter(0.5, 16.0 - Corde.MAX_M - 5.0, jeu.sol_m(0.5, 16.0 - Corde.MAX_M - 5.0) + 0.9)
	await _attendre(3)
	ok = _dire("Trop loin, le crochet rentre", jeu.cordes.en_main.is_empty(), jeu.cordes.en_main.size()) and ok
	jeu.cordes.prendre(m, id)
	jeu.cordes.quitter(m)
	ok = _dire("La machine partie, la main est vide", jeu.cordes.en_main.is_empty(), "") and ok
	await _attendre(5)
	scene.free()
	return ok
