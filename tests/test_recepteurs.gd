extends RefCounted
## Roue à pales, lampe, marteau, sifflet, robinet. Calculs à la main dans taches/07-monde-bleu-facile.md.

const Plan := preload("res://sim/plan.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func _bilans(m: Mecanisme) -> bool:
	var passe := m.chaleur_j + m.chute_j + absf(m.travail_main_j)
	var ok := _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j, 1e-6 * passe + 1e-6)
	return _proche("Eau (kg)", m.eau_kg(), m.depart_eau_kg, 1e-9) and ok


func _avancer(m: Mecanisme, duree_s: float) -> void:
	for i in roundi(duree_s / PAS_S):
		m.avancer(PAS_S)


func test_jet_d_eau() -> bool:
	var v := Recepteurs.jet_eau_m_s(5.0, 9.81)
	var debit := 1000.0 * Recepteurs.BUSE_EAU_M2 * v
	var ok := _proche("Jet de 5 m (m/s)", v, 9.9045, 1e-3)
	ok = _proche("Poussée, roue arrêtée (N)", Recepteurs.force_jet_n(debit, v, 0.0), 29.43, 1e-2) and ok
	ok = _proche("Puissance au mieux (W)", Recepteurs.force_jet_n(debit, v, 0.5 * v) * 0.5 * v, 72.87, 0.05) and ok
	return _proche("Roue plus rapide que l'eau (N)", Recepteurs.force_jet_n(debit, v, 12.0), 0.0, 0.0) and ok


func test_jet_de_vapeur() -> bool:
	var ok := _proche("Jet à 2 atmosphères (m/s)", Recepteurs.jet_vapeur_m_s(101325.0, 1.0), 482.0, 3.0)
	# Étranglé : 0,54 g/s dans 0,3 cm² à 0,6 kg/m³ et 0,6 de débit.
	return _proche("Jet étranglé (m/s)", Recepteurs.jet_vapeur_m_s(101325.0, 5.4e-4), 50.0, 1e-6) and ok


func test_lampe() -> bool:
	var ok := _proche("Frein à 100 tours (N.m.s)", Recepteurs.frein_dynamo_nm_s(100.0), 0.013846, 1e-6)
	return _proche("Lumière à 2693 K (W)", Recepteurs.rayonnement_w(2693.0), 24.0, 0.05) and ok


func test_sifflet() -> bool:
	return _proche("12 cm (Hz)", Recepteurs.sifflet_hz(0.12), 985.4, 0.1)


# La roue et la lampe : 5,886 - 0,11885 w = 0,03 + 0,002 w + 0,013846 w, donc 43,5 rad/s et 24,2 W au filament.
func test_chute_roue_lampe() -> bool:
	var plan := Plan.new()
	var roue := plan.poser("roue_pales", 0.0, 0.0)
	var lampe := plan.poser("lampe", 0.0, 0.0)
	plan.relier(plan.poser("trou_chute", 2.0, 0.5), "eau", roue, "eau")
	var m := Mecanisme.new(plan)
	_avancer(m, 20.0)
	var ok := _proche("Vitesse (rad/s)", m.axes.vitesse_rad_s[0], -43.48, 0.1)
	ok = _proche("Filament (K)", m.lampes[lampe].temperature_k, 2699.0, 10.0) and ok
	return _bilans(m) and ok and not m.lampes[lampe].grillee


func test_lampe_grille() -> bool:
	var plan := Plan.new()
	var roue := plan.poser("roue_pales", 0.0, 0.0)
	var lampe := plan.poser("lampe", 0.0, 0.0, {"tours": 200.0})
	plan.relier(plan.poser("trou_chute", 2.0, 0.5, {"hauteur_m": 15.0}), "eau", roue, "eau")
	var m := Mecanisme.new(plan)
	_avancer(m, 20.0)
	return m.lampes[lampe].grillee and m.lampes[lampe].temperature_k < 1500.0 and _bilans(m)


static func marmite(avec: String, ouverture := 1.0) -> Plan:
	var plan := Plan.new()
	var chaudiere := plan.poser("chaudiere", -1.0, 0.0)
	var foyer := plan.poser("foyer", -1.0, -0.18, {"feu": 6.0})
	plan.relier(foyer, "charbon", plan.poser("trou_charbon", -2.0, 0.0), "charbon")
	plan.relier(foyer, "fumee", plan.poser("trou_fumee", 0.0, 1.3), "fumee")
	var robinet := plan.poser("robinet", -0.5, 0.3, {"ouverture": ouverture})
	plan.relier(chaudiere, "vapeur", robinet, "entree")
	var bout := plan.poser(avec, 0.0, 0.0)
	plan.relier(robinet, "sortie", bout, "jet" if avec == "roue_pales" else "entree")
	return plan


func test_roue_a_vapeur() -> bool:
	var plan := marmite("roue_pales")
	var lampe := plan.poser("lampe", 0.0, 0.0, {"tours": 60.0})
	var m := Mecanisme.new(plan)
	_avancer(m, 30.0)
	print("       %.1f rad/s, filament à %.0f K" % [m.axes.vitesse_rad_s[0], m.lampes[lampe].temperature_k])
	return m.axes.vitesse_rad_s[0] < -20.0 and m.bobine_j + m.lumiere_j < 0.1 * m.chaleur_j and _bilans(m)


func test_robinet_ferme() -> bool:
	var ferme := Mecanisme.new(marmite("sifflet", 0.0))
	var ouvert := Mecanisme.new(marmite("sifflet", 1.0))
	_avancer(ferme, 2.0)
	_avancer(ouvert, 2.0)
	var ok := _proche("Fermé, rien ne sort (kg)", ferme.gaz.eau_sortie_kg, 0.0, 1e-12)
	return ouvert.gaz.eau_sortie_kg > 1e-3 and _bilans(ouvert) and ok


# Un tour à 20 kg : deux coups de 20 x 9,81 x 0,12 = 23,54 J, à racine(2 x 9,81 x 0,12) = 1,534 m/s.
func test_marteau() -> bool:
	var plan := Plan.new()
	var marteau := plan.poser("marteau", 0.0, 0.0)
	plan.poser("volant", 0.0, 0.0)
	var m := Mecanisme.new(plan)
	var vitesse := 0.0
	while m.marteaux[marteau].coups < 4:
		m.main_piece = marteau if m.axes.angle_rad[0] < 30.0 else ""
		m.main_vitesse_rad_s = 4.0
		m.avancer(PAS_S / 16.0)
		vitesse = maxf(vitesse, m.marteaux[marteau].choc_m_s)
		if absf(m.axes.angle_rad[0]) > 20.0:
			return false
	var ok := _proche("Quatre coups (J)", m.choc_marteau_j, 94.18, 0.3)
	ok = _proche("Vitesse du choc (m/s)", vitesse, 1.534, 0.015) and ok
	return _bilans(m) and ok


## À l'envers, et trop vite pour que le marteau ait le temps de retomber.
func test_marteau_trop_vite() -> bool:
	var plan := Plan.new()
	var marteau := plan.poser("marteau", 0.0, 0.0, {"masse_kg": 2.0})
	plan.poser("volant", 0.0, 0.0)
	var m := Mecanisme.new(plan)
	m.main_piece = marteau
	m.main_vitesse_rad_s = -30.0
	_avancer(m, 30.0)
	var dents := absf(m.axes.angle_rad[0]) / PI
	return m.marteaux[marteau].coups > 10 and m.marteaux[marteau].coups < 0.9 * dents and _bilans(m)
