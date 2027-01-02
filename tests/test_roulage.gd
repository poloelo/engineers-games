extends RefCounted
## Les roues sur le sol, comparées à la main. Calculs dans taches/14-chariot.md.

const Axes := preload("res://sim/axes.gd")
const Roulage := preload("res://sim/roulage.gd")
const Poids := preload("res://sim/poids.gd")
const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")
const Exemples := preload("res://sim/exemples.gd")
const Chambre := preload("res://sim/chambre.gd")

const DT_S := 1.0 / 960.0


func _proche(nom: String, vu: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(vu - attendu) <= tolerance
	print("%s %s : %.5f, attendu %.5f" % ["ok    " if ok else "ECART ", nom, vu, attendu])
	return ok


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


## Une roue de 0,5 m et 2 kg.m², 20 Nm, 100 kg à pousser : elle pèse comme 8 kg de plus. 40 N / 108 kg = 0,370 m/s².
func test_pousser() -> bool:
	var axes := Axes.new()
	var roue := axes.ajouter(2.0)
	var sol := axes.ajouter(100.0)
	axes.poser_roue(roue, sol, 0.5, 600.0)
	axes.assembler()
	for i in 960:
		axes.avancer(PackedFloat64Array([-20.0, 0.0]), PackedFloat64Array([0.0, 0.0]), DT_S)
	var ok := _proche("Après 1 s, vers la droite (m/s)", axes.vitesse_rad_s[sol], 0.37037, 0.0005)
	return _proche("La roue suit le sol (m/s)", axes.vitesse_rad_s[roue] * 0.5 + axes.vitesse_rad_s[sol], 0.0, 1e-6) and ok


## La même, à 200 Nm sur un sol qui ne tient que 100 N : 1 m/s après 1 s, et la roue s'emballe à (200 - 50) / 2 = 75 rad/s.
## Le glissement chauffe : 100 N x (18,75 m de jante - 0,5 m de chemin) = 1825 J.
func test_patiner() -> bool:
	var axes := Axes.new()
	var roue := axes.ajouter(2.0)
	var sol := axes.ajouter(100.0)
	axes.poser_roue(roue, sol, 0.5, 100.0)
	axes.assembler()
	for i in 960:
		axes.avancer(PackedFloat64Array([-200.0, 0.0]), PackedFloat64Array([0.0, 0.0]), DT_S)
	var ok := _proche("Le véhicule (m/s)", axes.vitesse_rad_s[sol], 1.0, 0.002)
	ok = _proche("La roue (rad/s)", axes.vitesse_rad_s[roue], -75.0, 0.1) and ok
	return _proche("Chaleur (J)", axes.frottement_j, 1825.0, 5.0) and ok


## Deux roues libres, lancées à 3 m/s. 125,7 kg, plus 20,4 kg pour lancer les roues (I / r² = m / 2, deux fois).
## Le sol retient 0,04 x 125,7 x 9,81 = 49,3 N, les paliers 2 x 0,3 Nm / 0,3 m = 2 N : 12,81 m.
## L'air (0,72 v²) et l'huile des paliers (0,44 v) en reprennent un peu : 11,868 m, intégré à part, pas à pas.
func test_rouler_sur_son_elan() -> bool:
	var plan := Plan.new()
	plan.poser("roue", -0.5, 0.0)
	plan.poser("roue", 0.5, 0.0)
	var m := Mecanisme.new(plan)
	var masse := Poids.BATI_KG + 2.0 * Roulage.masse_kg(0.3) + Roulage.CONDUCTEUR_KG
	var ok := _proche("Ce qui roule (kg)", m.axes.inertie_kg_m2[m.axe_sol], masse, 1e-6)
	ok = _proche("Deux roues de 30 cm (kg)", Roulage.masse_kg(0.3), 20.36, 0.01) and ok
	m.rouler(3.0, masse, {m.roues_sol.keys()[0]: 0.5 * masse * 9.81, m.roues_sol.keys()[1]: 0.5 * masse * 9.81}, 0.0)
	for r: Dictionary in m.roues_sol.values():
		m.axes.vitesse_rad_s[r.axe] = -3.0 / r.rayon_m
	m.axes.assembler()
	m.depart_j = m.energie_j()
	m.sol_j = 0.0
	for i in 1200:
		m.avancer(1.0 / 60.0)
	ok = _proche("Distance (m)", m.axes.angle_rad[m.axe_sol], 11.868, 0.01) and ok
	ok = _proche("Arrêté (m/s)", m.axes.vitesse_rad_s[m.axe_sol], 0.0, 1e-9) and ok
	return _proche("Énergie (J)", m.energie_j(), m.energie_attendue_j(), 1e-6 * m.depart_j) and ok


## Une pente de 10 % et 100 kg : 98,1 N qui poussent, 39,2 N qui retiennent. Le compte reste juste, poussé du dehors.
func test_pente_et_bilan() -> bool:
	var plan := Plan.new()
	plan.poser("roue", -0.5, 0.0)
	plan.poser("roue", 0.5, 0.0)
	var m := Mecanisme.new(plan)
	var v := 0.0
	for i in 120:
		var charges := {}
		for id: String in m.roues_sol:
			charges[id] = 490.5
		m.rouler(v, 100.0, charges, 98.1)
		m.avancer(1.0 / 60.0)
		v = m.axes.vitesse_rad_s[m.axe_sol]
	# 58,9 N, moins ce que les paliers des roues retiennent (0,3 Nm chacun à peu près), pour 100 kg + 20,4 kg de roues.
	var ok := _proche("Après 2 s (m/s)", v, 2.0 * 58.9 / 120.4, 0.05)
	ok = _proche("Énergie (J)", m.energie_j(), m.energie_attendue_j(), 1e-6) and ok
	m.lever_les_roues()
	m.avancer(1.0)
	ok = _dire("Levées, elles tournent sans pousser", m.roues_sol.values().all(func(r: Dictionary) -> bool: return r.elan_ns == 0.0), m.axes.vitesse_rad_s) and ok
	return _proche("Énergie (J)", m.energie_j(), m.energie_attendue_j(), 1e-6) and ok


## Au repos, les lames plient de 6 cm sous leur part du poids : 50 kg x 9,81 = 490,5 N. Une roue en l'air ne porte rien.
## Adhérence 0,6 x 1000 N : avec 480 N de traction, il reste racine(600² - 480²) = 360 N de côté.
func test_porter_et_tenir() -> bool:
	var ok := _proche("Porte au repos (N)", Roulage.portee_n(0.06, 0.0, 50.0, 9.81), 490.5, 1e-6)
	ok = _proche("En l'air (N)", Roulage.portee_n(-0.01, -1.0, 50.0, 9.81), 0.0, 0.0) and ok
	ok = _proche("De côté (N)", Roulage.travers_n(-1000.0, 480.0, 1000.0), -360.0, 1e-6) and ok
	return _proche("Ce qui retient 2500 N à 2 m/s (N)", Roulage.resistance_n(2500.0, 2.0, 1.2), 102.88, 1e-6) and ok


## Le modèle sous pression : on serre ses embrayages, et il avance vers la gauche, à la vitesse de son axe divisée par 7.
func test_modele() -> bool:
	var plan := Exemples.chariot_a_vapeur()
	var m := Mecanisme.new(plan)
	for c: Dictionary in m.chaudieres.values():
		c.chambre = Chambre.new(c.chambre.volume_m3, 0.05, 6.0, 415.0)
	m = Mecanisme.new(plan, m)
	m.main_piece = plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == "volant")[0]
	m.main_vitesse_rad_s = -8.0
	for i in 120:
		m.avancer(1.0 / 60.0)
	m.main_piece = ""
	for i in 240:
		m.avancer(1.0 / 60.0)
	var axe: int = m.axe_de[plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == "volant")[0]]
	var ok := _dire("Elle tourne, débrayée", m.axes.vitesse_rad_s[axe] < -30.0 and absf(m.axes.vitesse_rad_s[m.axe_sol]) < 0.01, m.axes.vitesse_rad_s)
	for l: Dictionary in m.leviers.values():
		if l.type == "embrayage":
			m.manettes[l.manettes[0]].position = 1.0
	for i in 480:
		m.avancer(1.0 / 60.0)
	var v: float = m.axes.vitesse_rad_s[m.axe_sol]
	ok = _dire("Embrayée, elle roule vers la gauche (m/s)", v < -2.0 and v > -3.0, v) and ok
	ok = _proche("Sans patiner (m/s)", v, m.axes.vitesse_rad_s[axe] / 7.0 * 0.42, 0.01) and ok
	ok = _proche("Énergie (J)", m.energie_j(), m.energie_attendue_j(), 1e-6 * absf(m.energie_j())) and ok
	var constats := Diagnostic.lire(plan, m).filter(func(c: Dictionary) -> bool: return c.code.begins_with("roue_"))
	return _dire("Rien à redire à ses roues", constats.is_empty(), constats) and ok


func _codes(plan: Plan) -> Array:
	return Diagnostic.lire(plan, Mecanisme.new(plan)).map(func(c: Dictionary) -> String: return c.code)


func test_conseils() -> bool:
	var plan := Plan.new()
	var a := plan.poser("roue", 0.0, 0.0)
	var ok := _dire("Seule", "roue_seule" in _codes(plan), _codes(plan))
	var b := plan.poser("roue", 1.0, 0.0)
	ok = _dire("Aucune ne tourne à gauche ou à droite", "roue_tout_droit" in _codes(plan) and not "roue_seule" in _codes(plan), _codes(plan)) and ok
	plan.regler(b, "directrice", 1.0)
	ok = _dire("Bien posées", _codes(plan).is_empty(), _codes(plan)) and ok
	plan.regler(a, "rayon_m", 0.2)
	ok = _dire("L'une ne touche pas", "roue_haute" in _codes(plan), _codes(plan)) and ok
	plan.regler(a, "rayon_m", 0.3)
	plan.poser("volant", 0.5, 0.0, {"rayon_m": 0.35})
	ok = _dire("Le volant frotte", "roue_frotte" in _codes(plan), _codes(plan)) and ok
	var cout := MachinePosee.cout_kg(plan)
	return _proche("Elles se paient en bois (kg)", cout.bois, Poids.BATI_KG + 2.0 * Roulage.masse_kg(0.3), 1e-9) and ok
