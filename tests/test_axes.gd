extends RefCounted
## Axes, engrenages et courroies. Calculs à la main dans taches/06-monde-bleu.md.

const Axes := preload("res://sim/axes.gd")

const DT_S := 1.0 / 960.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 6)])
	return ok


func _pousser(a: Axes, couples: Array, freins: Array, duree_s: float) -> void:
	for i in roundi(duree_s / DT_S):
		a.avancer(PackedFloat64Array(couples), PackedFloat64Array(freins), DT_S)


# 0,01 + 1,44 / 12² = 0,02 kg.m² vus du pignon : 1 N.m pendant 1 s donne 50 et -4,1667 rad/s.
func test_engrenage_vitesse_et_couple() -> bool:
	var a := Axes.new()
	a.ajouter(0.01)
	a.ajouter(1.44)
	a.engrener(0, 1, 12.0, 144.0)
	a.assembler()
	_pousser(a, [1.0, 0.0], [0.0, 0.0], 1.0)
	var ok := _proche("Pignon (rad/s)", a.vitesse_rad_s[0], 50.0, 1e-6)
	ok = _proche("Roue (rad/s)", a.vitesse_rad_s[1], -4.166667, 1e-6) and ok
	ok = _proche("Travail = énergie cinétique (J)", a.energie_cinetique_j(), 1.0 * a.angle_rad[0], 1e-6) and ok

	# 1 N.m sur le pignon est tenu par 12 N.m sur la roue, dans le même sens : elle tourne à l'envers.
	var b := Axes.new()
	b.ajouter(0.01)
	b.ajouter(1.44)
	b.engrener(0, 1, 12.0, 144.0)
	b.assembler()
	_pousser(b, [1.0, 12.0], [0.0, 0.0], 1.0)
	return _proche("Couples équilibrés (rad/s)", b.vitesse_rad_s[0], 0.0, 1e-9) and ok


# 50 J au départ, 25 J à la fin, 25 J de chaleur, en 0,569 s.
func test_courroie_qui_glisse_garde_l_energie() -> bool:
	var a := Axes.new()
	a.ajouter(1.0, 0.0, 10.0)
	a.ajouter(1.0)
	a.relier_courroie(0, 1, 0.1, 0.1, 0.5)
	a.assembler()
	var ok := _proche("Force maximale (N)", Axes.force_max_n(PI, 293.15), 87.8, 0.1)
	var courroies_j := a.energie_courroies_j()
	var duree_s := 0.0
	while a.vitesse_rad_s[0] - a.vitesse_rad_s[1] > 1e-6 and duree_s < 2.0:
		_pousser(a, [0.0, 0.0], [0.0, 0.0], DT_S)
		duree_s += DT_S
	ok = _proche("Durée du glissement (s)", duree_s, 0.569, 0.003) and ok
	ok = _proche("Vitesse commune (rad/s)", a.vitesse_rad_s[1], 5.0, 1e-6) and ok
	ok = _proche("Chaleur (J)", a.glissement_j, 25.0, 1e-6) and ok
	var total := a.energie_cinetique_j() + a.energie_courroies_j() - courroies_j + a.refroidi_j
	return _proche("Énergie totale (J)", total, 50.0, 1e-6) and ok


# 20 N.m contre un axe freiné, avec une courroie qui tient 8,78 N.m : le moteur s'emballe à 56 rad/s
# (20 - 0,2 x 56 = 8,78). Elle glisse à 5,6 m/s : 492 W, soit 3,3 K/s au début. Elle chauffe et lâche.
func test_courroie_surchargee_chauffe() -> bool:
	var a := Axes.new()
	a.ajouter(0.1)
	a.ajouter(0.1)
	a.relier_courroie(0, 1, 0.1, 0.1, 0.5)
	a.assembler()
	var depart := a.energie_courroies_j()
	var force_froide := Axes.force_max_n(PI, 293.15)
	for i in 960 * 60:
		a.avancer(PackedFloat64Array([20.0 - 0.2 * a.vitesse_rad_s[0], 0.0]), PackedFloat64Array([0.0, 50.0]), DT_S)
	var chaude: float = a.courroies[0].temperature_k
	print("       courroie à %.0f K, force maximale %.1f N" % [chaude, Axes.force_max_n(PI, chaude)])
	return (a.vitesse_rad_s[1] == 0.0 and chaude > 360.0 and Axes.force_max_n(PI, chaude) < force_froide
			and _proche("Chaleur gardée + rendue (J)", a.energie_courroies_j() - depart + a.refroidi_j, a.glissement_j, 1e-6 * a.glissement_j))


# Lancé à 1 rad/s contre un ressort raide, avec du frottement : il rebondit et finit par s'arrêter.
# Un frottement n'a jamais le droit de rendre de l'énergie, même quand l'axe change de sens.
func test_frottement_ne_rend_rien() -> bool:
	var a := Axes.new()
	a.ajouter(0.001, 0.0, 1.0)
	a.assembler()
	var pire := 0.0
	var travail := 0.0
	for i in 2000:
		var avant := a.frottement_j
		var couple := -30.0 * (a.angle_rad[0] + 0.5 * a.vitesse_rad_s[0] * DT_S)
		var tours := a.avancer(PackedFloat64Array([couple]), PackedFloat64Array([0.005]), DT_S)
		travail += couple * tours[0]
		pire = minf(pire, a.frottement_j - avant)
	return (_proche("Plus petit travail du frottement (J)", pire, 0.0, 1e-15) and a.vitesse_rad_s[0] == 0.0
			and _proche("Bilan (J)", a.energie_cinetique_j() + a.frottement_j - travail, 0.0005, 1e-12))


func test_triangle_de_roues_se_bloque() -> bool:
	var a := Axes.new()
	for i in 3:
		a.ajouter(0.01, 0.0, 5.0)
	a.engrener(0, 1, 40.0, 40.0)
	a.engrener(1, 2, 40.0, 40.0)
	a.engrener(2, 0, 40.0, 40.0)
	a.assembler()
	_pousser(a, [1000.0, 0.0, 0.0], [0.0, 0.0, 0.0], 1.0)
	return (a.est_bloque(0) and _proche("Vitesse bloquée", a.vitesse_rad_s[0], 0.0, 0.0)
			and _proche("Énergie perdue au blocage (J)", a.choc_j, 0.375, 1e-9) and is_finite(a.angle_rad[2]))


# Quatre roues en carré : le tour est cohérent, elles tournent.
func test_carre_de_roues_tourne() -> bool:
	var a := Axes.new()
	for i in 4:
		a.ajouter(0.01)
	for i in 4:
		a.engrener(i, (i + 1) % 4, [30.0, 50.0, 40.0, 70.0][i], [30.0, 50.0, 40.0, 70.0][(i + 1) % 4])
	a.assembler()
	_pousser(a, [1.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], 0.1)
	return not a.est_bloque(0) and _proche("Rapport 0 / 2", a.vitesse_rad_s[2] / a.vitesse_rad_s[0], 0.75, 1e-9)
