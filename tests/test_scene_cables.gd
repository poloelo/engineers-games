extends RefCounted
## Tirer un câble d'une machine à l'autre, dans le vrai monde. L'affichage du paysage est coupé.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Plan := preload("res://sim/plan.gd")
const Exemples := preload("res://sim/exemples.gd")
const Cablage := preload("res://sim/cablage.gd")
const Reperes := preload("res://vue/reperes.gd")

var scene: Node
var jeu: Jeu
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_cables.json"
	scene.get_node("MondeBleu").fichier = "user://test_cables_plan.json"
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


func _machine(plan: Plan, est: float, nord: float) -> Machine:
	jeu._creer_machine(plan, {}, est, nord, jeu.sol_m(est, nord), 0.0)
	return jeu.machines[-1]


## La source : une pile et sa prise.
func _pile() -> Plan:
	var plan := Plan.new()
	plan.relier(plan.poser("pile", 0.0, 0.0), "fil", plan.poser("trou_fil", 0.3, 0.0), "fil")
	return plan


func _prise(m: Machine) -> Node3D:
	return m.get_children().filter(func(n: Node) -> bool: return n.has_meta("prise"))[0]


## Aller devant la prise d'une machine et la regarder.
func _devant(m: Machine) -> void:
	var prise := _prise(m)
	var p := jeu.reperer(prise.global_position + m.global_basis.z * 1.3)
	jeu.teleporter(p.x, p.y, jeu.sol_m(p.x, p.y) + 0.87)
	await _attendre(3)
	var haut: Vector3 = jeu.joueur.up_direction
	var v: Vector3 = prise.global_position - jeu.joueur.oeil().origin
	jeu.joueur.global_basis = Basis.looking_at((v - haut * v.dot(haut)).normalized(), haut)
	jeu.joueur.get_node("Camera").rotation.x = asin(clampf(v.normalized().dot(haut), -0.99, 0.99))
	await _attendre(1)


func _cuivre_kg() -> float:
	return jeu.poses.reduce(func(s: float, p: Dictionary) -> float: return s + (p.kg if p.quoi == "cuivre" else 0.0), 0.0)


func test_tirer_un_cable(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var source := _machine(_pile(), 0.5, 12.0)
	var lampe := _machine(Exemples.lampadaire(), 24.5, 12.0)
	await _attendre(3)
	var ampoule: String = lampe.posee.mecanisme.ampoules.keys()[0]
	await _devant(source)
	var ok := _dire("On vise la prise", jeu.role_vise() == "prise", jeu.role_vise())
	jeu.utiliser()
	ok = _dire("Le câble est en main", not jeu.cables.en_main.is_empty(), jeu.cables.en_main) and ok
	for i in 2:
		await arbre.process_frame
	ok = _dire("Et on le voit", scene.get_node("Partie").get_children().any(func(n: Node) -> bool:
		return n.get_script() == preload("res://vue/cables.gd") and n._tenu.visible and n._tenu.mesh != null), "") and ok
	# Sans cuivre autour, il ne se branche pas et reste en main.
	await _devant(lampe)
	for p in jeu.poses.duplicate():
		if p.quoi == "cuivre" and Vector2(p.est - 24.0, p.nord - 12.0).length() < 40.0:
			jeu.poses.erase(p)
			jeu._oter(p.noeud)
	jeu.utiliser()
	ok = _dire("Sans cuivre, rien ne se branche", jeu.cables.liste.is_empty() and not jeu.cables.en_main.is_empty(), jeu.cables.liste.size()) and ok
	jeu.etaler({"cuivre": 2.0}, 24.0, 14.0)
	var avant := _cuivre_kg()
	jeu.utiliser()
	ok = _dire("Avec du cuivre, il est branché", jeu.cables.liste.size() == 1 and jeu.cables.en_main.is_empty(), jeu.cables.liste.size()) and ok
	if not ok:
		scene.free()
		return false
	var c := jeu.cables.liste[0]
	var kg := Cablage.masse_kg(c.longueur_m)
	ok = _dire("Longueur pour 24 m à vol d'oiseau (m)", c.longueur_m > 23.5 and c.longueur_m < 27.0, c.longueur_m) and ok
	ok = _dire("Cuivre payé (kg)", absf(avant - _cuivre_kg() - kg) < 1e-4, avant - _cuivre_kg()) and ok
	await _attendre(240)
	# 20 V, 2 + 6 ohms et le câble : 2,4 à 2,5 A, environ 3000 K.
	var k: float = lampe.posee.mecanisme.ampoules[ampoule].temperature_k
	ok = _dire("La lampe éclaire (K)", k > 2950.0 and k < 3011.0, k) and ok
	ok = _dire("Courant (A)", absf(c.courant_a - 20.0 / (8.0 + Cablage.ohm(c.longueur_m))) < 1e-3, c.courant_a) and ok
	# Sauver, recharger : il est toujours là, et la lampe aussi.
	var garde: Dictionary = JSON.parse_string(JSON.stringify(jeu.etat(), "", true, true))
	jeu.commencer(garde)
	await _attendre(240)
	ok = _dire("Après un rechargement", jeu.cables.liste.size() == 1 and absf(jeu.cables.liste[0].longueur_m - c.longueur_m) < 1e-6, jeu.cables.liste.size()) and ok
	lampe = jeu.machines[1]
	k = lampe.posee.mecanisme.ampoules[ampoule].temperature_k
	ok = _dire("Elle éclaire encore (K)", k > 2950.0, k) and ok
	# Débrancher rend le cuivre et coupe le courant.
	await _devant(lampe)
	avant = _cuivre_kg()
	jeu.demonter()
	ok = _dire("Débranché, le cuivre revient (kg)", absf(_cuivre_kg() - avant - kg) < 1e-4 and jeu.cables.liste.is_empty() and jeu.machines.size() == 2, _cuivre_kg() - avant) and ok
	await _attendre(5)
	ok = _dire("Plus de courant", not is_equal_approx(k, 0.0) and lampe.posee.mecanisme.fils[0].tension_v == 0.0, lampe.posee.mecanisme.fils[0].tension_v) and ok
	scene.free()
	return ok


## Démonter une machine emporte ses câbles, et ce qu'on lit sous le viseur suit.
func test_demonter_avec_ses_cables(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var lampes: Array[Machine] = []
	for i in 3:
		lampes.append(_machine(Exemples.lampadaire() if i else _pile(), 6.0 * i, 12.0))
	await _attendre(3)
	for i in 2:
		jeu.cables._creer(lampes[i], _prise(lampes[i]).get_meta("prise"), lampes[i + 1], _prise(lampes[i + 1]).get_meta("prise"), 7.0)
	await _attendre(120)
	await _devant(lampes[1])
	var reperes: Reperes = scene.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is Reperes)[0]
	var ok := _dire("Ce qu'on lit", reperes._ce_qu_on_regarde(jeu)[0] == "Prise, sous tension", reperes._ce_qu_on_regarde(jeu))
	jeu.utiliser()
	ok = _dire("Et avec le câble en main", reperes._ce_qu_on_regarde(jeu) == ["Prise", "Celle-ci ne va pas : il en faut une autre"], reperes._ce_qu_on_regarde(jeu)) and ok
	jeu.demonter()
	ok = _dire("X le lâche sans rien démonter", jeu.cables.en_main.is_empty() and jeu.cables.liste.size() == 2 and jeu.machines.size() == 3, jeu.cables.liste.size()) and ok
	# Viser le mât, au-dessus de la prise : la machine part.
	var cuivre := _cuivre_kg()
	jeu.joueur.get_node("Camera").rotation.x += 0.25
	await _attendre(1)
	ok = _dire("On vise le bâti", jeu.role_vise() == "machine", jeu.role_vise()) and ok
	jeu.demonter()
	ok = _dire("Ses deux câbles partent avec elle", jeu.cables.liste.is_empty() and jeu.machines.size() == 2, jeu.cables.liste.size()) and ok
	var rendu := _cuivre_kg() - cuivre
	var attendu: float = 2.0 * Cablage.masse_kg(7.0) + lampes[1].cout_kg.cuivre
	ok = _dire("Tout le cuivre revient (kg, attendu %.3f)" % attendu, absf(rendu - attendu) < 1e-4, rendu) and ok
	await _attendre(5)
	scene.free()
	return ok
