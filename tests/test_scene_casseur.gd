extends RefCounted
## La foreuse et le chariot à marteau devant un vrai rocher, avec Jolt. Calculs à la main dans taches/19-casser-la-roche.md.

const Jeu := preload("res://monde/jeu.gd")
const Recolte := preload("res://monde/recolte.gd")
const Chariot := preload("res://monde/chariot.gd")
const Bloc := preload("res://monde/bloc.gd")
const Blocs := preload("res://monde/blocs.gd")
const Roche := preload("res://sim/roche.gd")
const Exemples := preload("res://sim/exemples.gd")

const PIOCHE_KG_MIN := 36.0  # 40 coups de 165 J par minute sur un gros rocher, toujours dans la fente la plus mûre

var scene: Node
var jeu: Jeu
var recolte: Recolte
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_casseur.json"
	scene.get_node("MondeBleu").fichier = "user://test_casseur_plan.json"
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


## Sous pression et lancé, à cet endroit, l'avant vers l'ouest.
func _chariot(est: float, nord: float, plan: Chariot.Machine.Plan) -> Chariot:
	var ch := {}
	for id: String in plan.pieces:
		if plan.pieces[id].type == "chaudiere":
			ch[id] = {"eau_kg": 8.0, "temperature_k": 415.0}
	jeu._creer_machine(plan, {"chaudieres": ch, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true, "vitesses": [-25.0]}, est, nord, jeu.sol_m(est, nord), 0.0)
	return jeu.chariot_de(jeu.machines[-1])


## Toute la roche : les blocs de ce rang, debout ou à terre, et les tas de cailloux.
func _roche_kg() -> float:
	var total := 0.0
	for b: Node in recolte.vivants:
		if b is Bloc:
			total += b.sim.masse_kg()
	for p in jeu.poses:
		if p.quoi in ["pierre", "cuivre"]:
			total += p.kg
	return total


func _etat(c: Chariot) -> String:
	var ou := jeu._place_de(c.machine)
	var m := c.machine.posee.mecanisme
	return "est %.2f sol+%.3f v %.2f penche %.3f axe %.1f bar %.2f" % [ou.x, ou.z - jeu.sol_m(ou.x, ou.y), c.vitesse_m_s, c.global_basis.x.dot(jeu.joueur.up_direction),
			c.machine.posee.vitesse_rad_s(), c.machine.posee.surpression_pa() / 1e5]


## On la conduit contre un gros rocher : elle y mord bien plus vite qu'une pioche, et rien ne se perd.
func test_foreuse(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var c := _chariot(0.5, 14.0, Exemples.foreuse(1.0))
	var b: Bloc = recolte.poser_bloc(-4.2, 14.0, "gros")
	await _attendre(60)
	var avant := _roche_kg()
	jeu._monter(c)
	c.commander(true)
	var ronge := [0.0, 0]
	recolte.ronge.connect(func(_o: Vector3, _v: Vector3, kg: float, _m: String) -> void:
		ronge[0] += kg
		ronge[1] += 1)
	var t: Dictionary = c.machine.casseur.toupies[0]
	await _attendre(400)
	print("       ", _etat(c), " touche ", t.touche, " ", ronge)
	var ok := _dire("Elle touche", t.touche, t.sort_m)
	var de: float = ronge[0]
	await _attendre(1200)
	var kg_min: float = 3.0 * (ronge[0] - de)
	print("       ", _etat(c), " sort ", t.sort_m, " ", ronge)
	ok = _dire("Au moins sept fois une pioche (kg/min)", kg_min > 7.0 * PIOCHE_KG_MIN, kg_min) and ok
	ok = _dire("Il en reste (kg)", b.sim.masse_kg() > 40000.0, b.sim.masse_kg()) and ok
	ok = _dire("Masse de toute la roche (kg)", absf(_roche_kg() - avant) < 1e-4 * avant, [avant, _roche_kg()]) and ok
	var tas := jeu.poses.filter(func(p: Dictionary) -> bool: return p.quoi in ["pierre", "cuivre"] and Vector2(p.est, p.nord).distance_to(Vector2(-3.0, 14.0)) < 4.0)
	ok = _dire("En un ou deux tas (kg)", tas.size() in [1, 2], tas.map(func(p: Dictionary) -> float: return p.kg)) and ok
	# On en prend une charge, le reste attend.
	var gros_tas: Dictionary = tas[0]
	de = gros_tas.kg
	jeu._prendre(gros_tas)
	ok = _dire("Une charge de deux bras (kg)", jeu.porte.kg == 15.0 and is_equal_approx(gros_tas.kg, de - 15.0), [jeu.porte, gros_tas.kg]) and ok
	scene.free()
	return ok


## On s'arrête contre lui et le marteau tape seul, jusqu'à ce qu'un gros morceau tombe.
func test_chariot_a_marteau(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var c := _chariot(0.5, 14.0, Exemples.chariot_a_marteau())
	recolte.poser_bloc(-4.0, 14.0, "gros")
	await _attendre(60)
	var avant := _roche_kg()
	var la := recolte.vivants.size()
	jeu._monter(c)
	c.commander(true)
	await _attendre(300)
	c.commander(false)
	var coups: Array[float] = []
	recolte.coup.connect(func(i: Dictionary) -> void:
		if i.matiere != "autre":
			coups.append(i.energie_j))
	var pas := 0
	while recolte.vivants.size() == la and pas < 7200:
		await _attendre(60)
		pas += 60
	print("       ", _etat(c), " ", coups.slice(-3), " en ", pas / 60, " s")
	var ok := _dire("Un morceau est tombé, en coups", recolte.vivants.size() > la, coups.size())
	ok = _dire("Coups (J)", coups.all(func(j: float) -> bool: return j > 200.0 and j < 290.0), coups[-1]) and ok
	ok = _dire("Masse de toute la roche (kg)", absf(_roche_kg() - avant) < 1e-4 * avant, [avant, _roche_kg()]) and ok
	scene.free()
	return ok


## Mille kilos de cailloux au même endroit : des tas côte à côte, rien de perdu.
func test_tas(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var avant := _roche_kg()
	for i in 100:
		jeu.entasser("pierre", 9.0, jeu.point(-3.0, 14.0, jeu.sol_m(-3.0, 14.0) + 0.5))
		jeu.entasser("cuivre", 1.0, jeu.point(-3.0, 14.0, jeu.sol_m(-3.0, 14.0) + 0.5))
	var tas := jeu.poses.filter(func(p: Dictionary) -> bool: return p.quoi in ["pierre", "cuivre"] and Vector2(p.est, p.nord).distance_to(Vector2(-3.0, 14.0)) < 6.0)
	var ok := _dire("Masse (kg)", absf(_roche_kg() - avant - 1000.0) < 1e-6, _roche_kg() - avant)
	ok = _dire("Tas", tas.size() in [6, 7, 8], tas.map(func(p: Dictionary) -> Array: return [p.quoi, p.kg, snappedf(p.est, 0.1), snappedf(p.nord, 0.1), snappedf(p.alt - jeu.sol_m(p.est, p.nord), 0.01)])) and ok
	var serres := 0
	for a in tas.size():
		for b in a:
			if Vector2(tas[a].est - tas[b].est, tas[a].nord - tas[b].nord).length() < 0.8:
				serres += 1
	ok = _dire("Tas l'un dans l'autre", serres == 0, serres) and ok
	scene.free()
	return ok
