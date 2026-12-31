extends RefCounted
## Les lois ajoutées pour la partie : machine posée dehors, mine noyée, bateau.

const Galerie := preload("res://sim/galerie.gd")
const Coque := preload("res://sim/coque.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Exemples := preload("res://sim/exemples.gd")


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


# Pleine : 1000 x 1,1 x (1,2 x 1,9 + 1,9² / 0,85) = 7179,76 kg.
# Pompe au bord : 1000 x 9,81 x 0,3 x 0,0038 / (2 pi x 0,6) = 2,96649 N.m.
# 1000 J y montent 1000 x 0,6 / (9,81 x 0,3) = 203,874 kg.
func test_mine_noyee() -> bool:
	var g := Galerie.new()
	var ok := _proche("Eau de la mine pleine (kg)", g.eau_kg, 7179.76, 0.01)
	ok = _proche("Hauteur retrouvée (m)", g.hauteur_m(), 1.9, 1e-9) and ok
	ok = _proche("Couple de la pompe (N.m)", g.couple_pompe_nm(), 2.96649, 1e-4) and ok
	g.avancer(1.0, 1000.0)
	ok = _proche("Eau montée (kg)", g.montee_kg, 203.874, 0.001) and ok
	for i in 600:
		g.avancer(1.0, 100.0 if i < 300 else 0.0)
	ok = _proche("Eau conservée (kg)", g.eau_kg + g.montee_kg - g.venue_kg, 7179.76, 0.01) and ok
	return _proche("Travail utile, 60 % du reçu (J)", g.travail_utile_j, 0.6 * 31000.0, 1e-6) and ok


# 1000 kg sur 4,2 m² d'eau de mer : 1000 / (1025 x 4,2) = 0,232288 m.
# 500 kg : enfoncé de 0,116144 m, résistance 512,5 x (0,12 x 1,4 x 0,116144 + 0,004 x (4,2 + 9,2 x 0,116144)) = 20,8002 v².
# Avec 100 N : 2,19263 m/s.
func test_bateau() -> bool:
	var c := Coque.new()
	c.masse_kg = 1000.0
	var ok := _proche("Enfoncement (m)", c.enfoncement_m(), 0.232288, 1e-6)
	c.masse_kg = 500.0
	var axe_rad_s := 12.0
	var pale_m_s := axe_rad_s / Coque.REDUCTION * Coque.ROUE_M
	for i in 60 * 120:
		c.avancer(1.0 / 60.0, 100.0 * pale_m_s / 60.0, axe_rad_s)
	ok = _proche("Vitesse sous 100 N (m/s)", c.vitesse_m_s, 2.19263, 1e-3) and ok
	ok = _proche("À flot", c.noye, 0.0, 0.0) and ok
	c.masse_kg = 1600.0  # enfoncé de 0,372 m, pour 0,36 m de bord
	for i in 60 * 7:
		c.avancer(1.0 / 60.0, 0.0, 0.0)
	return _proche("Trop chargé, coulé", c.noye, 1.0, 1e-9) and ok


## Le travail livré dehors sort bien de la machine, et l'eau versée y reste ou part en vapeur.
func test_machine_posee_ne_cree_rien() -> bool:
	var plan := Exemples.avec_pompe()
	var chaude := {}
	for id: String in plan.pieces:
		if plan.pieces[id].type == "chaudiere":
			chaude[id] = {"eau_kg": 5.0, "temperature_k": 393.15}
	var m := MachinePosee.new(plan, {"chaudieres": chaude, "bois_kg": 5.0, "eau_kg": 10.0})
	m.allumer()
	m.pousser(-6.0)
	for i in 60 * 40:
		if i == 180:
			m.pousser(0.0)
		m.avancer(1.0 / 60.0, func(w: float) -> float: return 0.15 * w * w)
	print("       %.0f J livrés, %.3f kg de bois" % [m.travail_livre_j, m.bois_brule_kg])
	var ok := m.travail_livre_j > 2000.0
	ok = _proche("Énergie (J)", m.mecanisme.energie_j() + m.travail_livre_j, m.mecanisme.energie_attendue_j(), 1e-5 * m.mecanisme.chaleur_j) and ok
	ok = _proche("Eau (kg)", m.mecanisme.eau_kg() - m.mecanisme.alimentation_kg, m.mecanisme.depart_eau_kg, 1e-9) and ok
	return _proche("Eau versée (kg)", m.eau_kg + m.mecanisme.alimentation_kg, 10.0, 1e-9) and ok
