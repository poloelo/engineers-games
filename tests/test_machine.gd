extends RefCounted
## La machine à vapeur : débits, travail, bilans, calage, sens de rotation, éclatement.

const Chambre := preload("res://sim/chambre.gd")
const Machine := preload("res://sim/machine_vapeur.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 7), String.num(valeur, 7), String.num(tolerance, 7)])
	return ok


## Lance le volant une demi-seconde à la main, puis laisse tourner.
func _lancer(m: Machine, duree_s: float, sens := 1.0) -> void:
	m.main_active = true
	m.main_vitesse_rad_s = 8.0 * sens
	for i in roundi(duree_s / PAS_S):
		if i == 60:
			m.main_active = false
		m.avancer(PAS_S)


# Vapeur à 3 bar et 1,65 kg/m³ vers l'air libre : 1,013 / 3 = 0,34, sous 0,546, donc débit bloqué.
# 0,6 x 1e-4 m² x racine(1,65 x 3e5) x 0,6673 = 0,02817 kg/s.
# Avec la formule de recipient.gd : 0,6 x 1e-4 x racine(2 x 1,65 x 198 675) = 0,0486, 72 % de trop.
func test_debit_bloque_au_dela_de_2_atmospheres() -> bool:
	var bloque := Chambre.debit_orifice_kg_s(1e-4, 3e5, 1.65, 101325.0)
	var vide := Chambre.debit_orifice_kg_s(1e-4, 3e5, 1.65, 0.0)
	return _proche("Débit bloqué (kg/s)", bloque, 0.02817, 0.0001) and _proche("Même débit vers le vide", vide, bloque, 1e-12)


# À faible écart, 1000 Pa, les deux formules doivent se rejoindre :
# 0,6 x 1e-4 x racine(2 x 0,6 x 1000) = 0,002078 kg/s.
func test_debit_faible_ecart() -> bool:
	return _proche("Débit à 1000 Pa (kg/s)", Chambre.debit_orifice_kg_s(1e-4, 102325.0, 0.6, 101325.0), 0.002078, 0.00002)


# Diamètre 100 mm, course 160 mm : 0,007854 m² x 0,16 m = 1,2566 L balayés.
func test_cylindree() -> bool:
	var m := Machine.new()
	return (_proche("Cylindrée (L)", (m.volume_m3(PI) - m.volume_m3(0.0)) * 1000.0, 1.2566, 0.0001)
			and _proche("Volume mort (L)", m.volume_m3(0.0) * 1000.0, 0.12566, 0.0001))


# Le travail reçu par la manivelle doit être la somme des (p - p atmosphère) x dV,
# mesurée de l'extérieur avec les pressions et volumes relevés à chaque sous-pas.
func test_travail_du_piston_egal_p_dv() -> bool:
	var m := Machine.new()
	_lancer(m, 5.0)
	var travail_avant := m.travail_piston_j
	var somme := 0.0
	for i in 9600:
		var p := m.cylindre.pression_pa()
		var v := m.cylindre.volume_m3
		m._couler(Machine.SOUS_PAS_S, Machine.SOUS_PAS_S)
		p = m.cylindre.pression_pa()
		m._tourner(Machine.SOUS_PAS_S)
		somme += (0.5 * (p + m.cylindre.pression_pa()) - Chambre.PRESSION_ATM_PA) * (m.cylindre.volume_m3 - v)
		if i % Machine.PAS_THERMIQUE == 0:
			m._chauffer(Machine.PAS_THERMIQUE * Machine.SOUS_PAS_S)
	var travail := m.travail_piston_j - travail_avant
	return travail > 100.0 and _proche("Travail en 10 s (J)", travail, somme, 0.005 * absf(somme))


# Cylindre fermé, sans échange : le gaz est un ressort, il rend ce qu'on lui donne. Pour de l'air
# à 1005 J/(kg.K), température x volume^0,3998 ne doit pas bouger (287,05 / 717,95 = 0,3998).
func test_ressort_de_gaz_ne_gagne_rien() -> bool:
	var m := Machine.new()
	m.regler_poids(Machine.POIDS_MIN_KG)
	m.gravite_m_s2 = 0.0
	m.cylindre.pertes_w_par_k = 0.0
	m.vitesse_rad_s = 20.0
	var depart_j := m.energie_cinetique_j() + m.frottement_j + m.cylindre.energie_interne_j() + m.travail_atmosphere_j
	var depart := m.cylindre.temperature_k * pow(m.cylindre.volume_m3, 0.3998)
	var angle := m.angle_rad
	while m.angle_rad < angle + 20.0 * TAU:
		m._tourner(Machine.SOUS_PAS_S)
	var fin_j := m.energie_cinetique_j() + m.frottement_j + m.cylindre.energie_interne_j() + m.travail_atmosphere_j
	return (_proche("Énergie totale (J)", fin_j, depart_j, 1e-6 * absf(depart_j) + 1e-6)
			and _proche("T x V^0,4 après 20 tours, rapport", m.cylindre.temperature_k * pow(m.cylindre.volume_m3, 0.3998) / depart, 1.0, 0.005))


func test_energie_conservee() -> bool:
	var m := Machine.new()
	var depart_j := m.energie_j()
	_lancer(m, 30.0)
	m.regler_cylindre(0.13, 0.2)
	m.regler_volant(0.2)
	m.regler_poids(300.0)
	_lancer(m, 30.0)
	return (m.chaudiere.energie_recue_j > 1e5
			and _proche("Bilan d'énergie sur 60 s (J)", m.energie_j() - depart_j, m.energie_entree_j(), 1e-6 * m.chaudiere.energie_recue_j))


func test_masse_d_eau_conservee() -> bool:
	var m := Machine.new()
	var depart_kg := m.eau_totale_kg()
	_lancer(m, 60.0)
	return m.eau_sortie_kg > 0.05 and _proche("Eau (kg)", m.eau_totale_kg(), depart_kg, 1e-9)


# Tout part de la température ambiante : la seule énergie disponible est celle du feu.
# Quatre machines réglées au hasard, une par test pour qu'elles tournent en même temps.
func test_travail_inferieur_a_la_chaleur_1() -> bool:
	return _rendement_possible(1)


func test_travail_inferieur_a_la_chaleur_2() -> bool:
	return _rendement_possible(2)


func test_travail_inferieur_a_la_chaleur_3() -> bool:
	return _rendement_possible(3)


func test_travail_inferieur_a_la_chaleur_4() -> bool:
	return _rendement_possible(4)


func _rendement_possible(graine: int) -> bool:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine
	var m := Machine.new(293.15)
	m.regler_cylindre(hasard.randf_range(0.06, 0.18), hasard.randf_range(0.08, 0.28))
	m.regler_volant(hasard.randf_range(0.15, 0.4))
	m.regler_poids(hasard.randf_range(10.0, 300.0))
	m.calage_rad = hasard.randf_range(0.6, 1.5)
	m.feu = 10.0
	for i in roundi(150.0 / PAS_S):
		m.main_active = i % 600 < 60
		m.main_vitesse_rad_s = 8.0
		m.avancer(PAS_S)
		if m.travail_piston_j > 0.0 and m.travail_piston_j >= m.chaudiere.energie_recue_j:
			print("  %.0f J fournis pour %.0f J reçus" % [m.travail_piston_j, m.chaudiere.energie_recue_j])
			return false
	print("ok     Machine %d : %.0f J fournis pour %.0f J reçus" % [graine, m.travail_piston_j, m.chaudiere.energie_recue_j])
	return m.travail_piston_j > 0.0


func test_sans_feu_ni_chaleur_elle_s_arrete() -> bool:
	var m := Machine.new(293.15)
	m.feu = 0.0
	_lancer(m, 60.0)
	return m.vitesse_rad_s == 0.0 and _proche("Travail fourni à froid (J)", maxf(0.0, m.travail_piston_j), 0.0, 1e-3)


func test_tourne_et_souleve() -> bool:
	var m := Machine.new()
	_lancer(m, 10.0)
	print("       après 10 s : %.0f tr/min, poids à %.2f m, %.2f bar" % [m.vitesse_rad_s * 60.0 / TAU, m.hauteur_poids_m(), m.chaudiere.pression_pa() / 1e5])
	return m.vitesse_rad_s > 3.0 and m.hauteur_poids_m() > 0.1


# Le poids demande 2000 x 9,81 x 0,03 / 12 = 49 N.m. À 1 bar de surpression, le piston donne en
# moyenne au plus 1e5 x 0,007854 x 0,16 / 2 pi = 20 N.m.
func test_cale_si_le_poids_est_trop_lourd() -> bool:
	var m := Machine.new()
	m.regler_poids(2000.0)
	m.feu = 0.5
	_lancer(m, 20.0)
	var plus_haut := 0.0
	var plus_vite := 0.0
	for i in 300:
		m.avancer(PAS_S)
		plus_haut = maxf(plus_haut, m.hauteur_poids_m())
		plus_vite = maxf(plus_vite, absf(m.vitesse_rad_s))
	print("       hauteur %.4f m, vitesse %.3f rad/s" % [plus_haut, plus_vite])
	return plus_vite < 0.5 and plus_haut < 0.05


func _lancer_sans_main(m: Machine, duree_s: float) -> void:
	for i in roundi(duree_s / PAS_S):
		m.avancer(PAS_S)


func test_tourne_a_l_envers_si_le_tiroir_est_cale_a_l_envers() -> bool:
	var m := Machine.new()
	m.calage_rad = -m.calage_rad
	_lancer(m, 10.0, -1.0)
	print("       calage inversé : %.0f tr/min" % (m.vitesse_rad_s * 60.0 / TAU))
	return m.vitesse_rad_s < -3.0


# Tenue : 1,6e8 Pa x 0,6 mm / 100 mm = 9,6 bar.
func test_eclate_et_se_vide() -> bool:
	var ok := _proche("Tenue de la chaudière (Pa)", Machine.tenue_pa(0.1, 0.0006, 400.0), 9.6e5, 1.0)
	var m := Machine.new()
	m.feu = 10.0
	m.calage_rad = PI  # rien n'entre dans le cylindre au repos
	var depart_kg := m.eau_totale_kg()
	var fuite := 0.0
	var duree_s := 0.0
	while not m.chaudiere_eclatee and duree_s < 300.0:
		m.avancer(PAS_S)
		fuite = maxf(fuite, m.debit_fuite_joint_kg_s)
		duree_s += PAS_S
	print("       éclate après %.0f s, le joint fuyait %.1f g/s" % [duree_s, fuite * 1000.0])
	ok = m.chaudiere_eclatee and fuite > 0.0 and ok
	_lancer_sans_main(m, 20.0)
	return _proche("Surpression après (bar)", m.surpression_chaudiere_pa() / 1e5, 0.0, 0.1) and _proche("Eau (kg)", m.eau_totale_kg(), depart_kg, 1e-9) and ok


# Juste à la limite où la dernière goutte s'évapore, l'énergie demandée doit être l'énergie obtenue.
func test_derniere_goutte_sans_energie_perdue() -> bool:
	var pire_j := 0.0
	for i in 400:
		var c := Chambre.new(0.00127456, 0.05, 0.0, 390.7478)
		c.air_kg = 2.88e-6
		c.vapeur_kg = 0.0013004
		var visee_j := 2650.0 + 0.5 * i
		c._equilibrer(visee_j)
		pire_j = maxf(pire_j, absf(c.energie_interne_j() - visee_j))
	return _proche("Pire écart d'énergie (J)", pire_j, 0.0, 1e-5)
