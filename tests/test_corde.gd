extends RefCounted
## Le treuil posé dehors. Calculs à la main dans taches/13-treuil.md.

const Plan := preload("res://sim/plan.gd")
const Exemples := preload("res://sim/exemples.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Corde := preload("res://sim/corde.gd")
const Pieces := preload("res://sim/pieces.gd")

const PAS_S := 1.0 / 60.0
const G := 9.81


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


## lance_j : l'élan donné au départ, que la machine ne sait pas d'où il vient.
func _bilan(m: Mecanisme, lance_j := 0.0) -> bool:
	var passe := m.chaleur_j + absf(m.travail_main_j) + absf(m.pile_j) + absf(m.prise_j) + absf(m.travail_corde_j) + absf(m.depart_j)
	return _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j + lance_j, 1e-6 * passe + 1e-6)


## Une charge qui glisse sur le sol, tirée par la corde : {x, v, corde}. x : du tambour à elle.
func _traine(x: float) -> Dictionary:
	return {"x": x, "v": 0.0, "corde": Corde.new(x), "enroule": 0.0}


func _tirer(p: MachinePosee, c: Dictionary, masse_kg: float, adherence: float, duree_s: float, cable := Callable()) -> void:
	var k: Dictionary = p.mecanisme.cordes.values()[0]
	for i in roundi(duree_s / PAS_S):
		var avale: float = absf(k.enroule_m) - c.enroule
		c.enroule = absf(k.enroule_m)
		k.tension_n = c.corde.tendre(c.x, k.enroule_m, c.v + avale / PAS_S, masse_kg)
		if cable.is_valid():
			cable.call()
		p.avancer(PAS_S)
		var frein := adherence * masse_kg * G * PAS_S / masse_kg
		c.v -= k.tension_n / masse_kg * PAS_S
		c.v = move_toward(c.v, 0.0, frein)
		c.x += c.v * PAS_S


## Dehors, le poids du plan ne compte plus : rien ne retient l'axe tant que rien n'est accroché.
func test_le_poids_reste_dans_le_bleu() -> bool:
	var plan := Plan.new()
	plan.poser("treuil", 0.0, 0.0, {"poids_kg": 2000.0})
	plan.poser("volant", 0.0, 0.0)
	var p := MachinePosee.new(plan, {"vitesses": [5.0]})
	var elan_j := p.mecanisme.axes.energie_cinetique_j()
	p.avancer(0.5)
	return p.mecanisme.treuils.is_empty() and p.mecanisme.cordes.size() == 1 and _proche("Vitesse gardée (rad/s)", p.vitesse_rad_s(), 5.0, 0.2) and _bilan(p.mecanisme, elan_j)


# L'élan d'un volant avale de la corde tendue à 200 N : 6 Nm, et 15 % de plus perdus. Le volant a 0,5 J w² = 200 x 1,15 x d, plus les paliers.
func test_l_elan_avale_la_corde() -> bool:
	var plan := Plan.new()
	plan.poser("treuil", 0.0, 0.0)
	plan.poser("volant", 0.0, 0.0)
	var p := MachinePosee.new(plan, {"vitesses": [10.0]})
	var elan_j := p.mecanisme.axes.energie_cinetique_j()
	var k: Dictionary = p.mecanisme.cordes.values()[0]
	k.tension_n = 200.0
	var loin := 0.0
	for i in 600:
		p.avancer(PAS_S)
		loin = maxf(loin, absf(k.enroule_m))
	var paliers_j := p.mecanisme.axes.frottement_j
	print("       élan %.2f J, frottements %.2f J, à l'arrêt à %.3f m" % [elan_j, paliers_j, loin])
	return loin > 0.9 * elan_j / (200.0 * 1.15) * 0.8 and loin < elan_j / (200.0 * 1.15) and _bilan(p.mecanisme, elan_j)


# La main tourne le tambour à 5 rad/s : 0,15 m/s de corde. 200 kg qui frottent à 0,45 : 882,9 N, une fois l'à-coup passé.
func test_trainer_un_tronc() -> bool:
	var plan := Plan.new()
	plan.poser("treuil", 0.0, 0.0)
	plan.poser("volant", 0.0, 0.0, {"rayon_m": 0.42})
	var p := MachinePosee.new(plan)
	p.pousser(5.0)
	var c := _traine(10.0)
	_tirer(p, c, 200.0, 0.45, 20.0)
	print("       tronc à %.3f m/s, axe à %.2f rad/s" % [-c.v, p.mecanisme.axes.vitesse_rad_s[0]])
	var ok := _proche("Tension (N)", c.corde.tension_n, 882.9, 5.0)
	ok = _proche("Le tronc suit la corde (m/s)", -c.v, 0.03 * absf(p.mecanisme.axes.vitesse_rad_s[0]), 0.002) and ok
	ok = _proche("Et rien ne glisse (J)", c.corde.glisse_j, 0.0, 1e-9) and ok
	return _bilan(p.mecanisme) and c.x < 8.5 and ok


# Accrochée à plus lourd qu'elle : la corde glisse à 4000 N, le tronc ne bouge pas, rien ne s'affole.
func test_la_corde_glisse() -> bool:
	var plan := Plan.new()
	plan.poser("treuil", 0.0, 0.0)
	plan.poser("volant", 0.0, 0.0, {"rayon_m": 0.42})
	var p := MachinePosee.new(plan, {"vitesses": [60.0]})
	var elan_j := p.mecanisme.axes.energie_cinetique_j()
	var c := _traine(10.0)
	_tirer(p, c, 5000.0, 1.0, 20.0)
	return _proche("Le rocher n'a pas bougé (m)", c.x, 10.0, 1e-9) and c.corde.tension_n <= Corde.GLISSE_N and c.corde.glisse_j > 0.0 and _bilan(p.mecanisme, elan_j)


## Le modèle : la machine tourne, on serre l'embrayage, et un tronc de 150 kg fait 5 m en moins d'une minute.
func test_treuil_a_vapeur() -> bool:
	var plan := Exemples.treuil_a_vapeur()
	var ch := {}
	var manette := ""
	for id: String in plan.pieces:
		if plan.pieces[id].type == "chaudiere":
			ch[id] = {"eau_kg": 8.0, "temperature_k": 410.0}
		elif plan.pieces[id].type == "embrayage":
			manette = Pieces.voisin(plan, id, "levier")[0]
	var p := MachinePosee.new(plan, {"chaudieres": ch, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true, "vitesses": [-25.0]})
	var lance_j := p.mecanisme.axes.energie_cinetique_j()
	var c := _traine(15.0)
	_tirer(p, c, 150.0, 0.45, 5.0)
	var ok := _proche("Débrayé, le tronc attend (m)", c.x, 15.0, 1e-9)
	p.basculer(manette)
	for s in 5:
		_tirer(p, c, 150.0, 0.45, 10.0)
		print("       %2d s : tronc à %.2f m, %.3f m/s, %.0f N, axe à %.1f rad/s, %.2f bar" % [10 * s + 10, c.x, -c.v, c.corde.tension_n, p.mecanisme.axes.vitesse_rad_s[0], p.surpression_pa() / 1e5])
	return c.x < 10.0 and _bilan(p.mecanisme, lance_j) and ok
