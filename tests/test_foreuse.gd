extends RefCounted
## La toupie, le marteau couché et la pierre d'essai, comparés à la main. Calculs dans taches/19-casser-la-roche.md.

const Foreuse := preload("res://sim/foreuse.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Plan := preload("res://sim/plan.gd")
const Exemples := preload("res://sim/exemples.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")

const PAS_S := 1.0 / 60.0


func _proche(cas: String, obtenu: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(obtenu - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", cas, String.num(attendu, 5), String.num(obtenu, 5), String.num(tolerance, 9)])
	return ok


func _bilans(m: Mecanisme) -> bool:
	return _proche("Énergie (J)", m.energie_j() - m.energie_attendue_j(), 0.0, 1e-3 * maxf(1.0, absf(m.travail_main_j)))


# Un caillou de 12 cm : 3 faces de 0,0144 m² x 1600 J/m² = 69,12 J pour 1,728 L, soit 40 000 J/m³ et 16 J/kg.
# Appuyée de 500 N : 0,5 x 500 x 0,2 = 50 N.m. Utile : 2/3 x (500 - 120) / 500 = 0,5067.
# Un tour : 2 pi x 50 = 314,2 J, dont 159,2 J arrachent 9,949 kg.
func test_loi_de_la_toupie() -> bool:
	var ok := _proche("Arracher un kilo (J)", Foreuse.arracher_j_kg(), 16.0, 1e-9)
	ok = _proche("Couple (N.m)", Foreuse.couple_nm(500.0, 0.2), 50.0, 1e-9) and ok
	ok = _proche("Un tour (kg)", 2500.0 * Foreuse.arrache_m3(TAU * 50.0, 500.0), 9.949, 0.001) and ok
	return _proche("Trop peu appuyée, elle effleure (m³)", Foreuse.arrache_m3(1000.0, 110.0), 0.0, 0.0) and ok


func _toupie_lancee(appui_n: float, tours: float) -> Mecanisme:
	var plan := Plan.new()
	plan.poser("toupie", 0.0, 0.0, {"appui_n": appui_n})
	plan.poser("volant", 0.0, 0.0)
	var m := Mecanisme.new(plan)
	while absf(m.axes.angle_rad[0]) < tours * TAU:
		_tourner(m, 3.0, PAS_S)
	return m


## Un gros moteur tient l'axe à cette vitesse. Ce qu'il donne est compté comme la main.
func _tourner(m: Mecanisme, vitesse_rad_s: float, duree_s: float) -> void:
	m.travail_main_j -= m.axes.imposer_vitesse(0, vitesse_rad_s)
	m.avancer(duree_s)


# Dix tours à 200 N sur l'axe : 10 x 2 pi x 20 N.m = 1257 J, utile à 2/3 x 80 / 200 = 0,2667, donc 335 J et 20,94 kg.
func test_la_toupie_arrache() -> bool:
	var m := _toupie_lancee(200.0, 10.0)
	var t: Dictionary = m.toupies.values()[0]
	var ok := _proche("Dix tours (kg)", 2500.0 * t.arrache_m3, 20.94 * absf(m.axes.angle_rad[0]) / (10.0 * TAU), 0.05)
	return _bilans(m) and ok


## Son bras met cinq secondes à descendre, et une manette le commande.
func test_le_bras() -> bool:
	var plan := Plan.new()
	var t := plan.poser("toupie", 0.0, 0.0, {"baisse": 0.0})
	var manette := plan.poser("trou_levier", 0.3, 0.3, {"position": 0.0})
	plan.relier(manette, "tringle", t, "levier")
	var m := Mecanisme.new(plan)
	m.manettes[manette].position = 1.0
	for i in 150:
		m.avancer(PAS_S)
	var ok := _proche("À mi-course après 2,5 s", m.toupies[t].baisse, 0.5, 0.01)
	# Axe à 0,6 m du sol, bras de 1 m, rouleau de 0,2 m : asin((0,2 + 0,035 + 0,04 - 0,6) / 1) = -0,3310 rad.
	return _proche("Angle en bas (rad)", Foreuse.angle_rad(0.6, {"bras_m": 1.0, "tete_m": 0.2}, 1.0), -0.3310, 1e-4) and ok


## Un tour, deux coups. Retenu à mi-course, chacun vaut la moitié : 20 x 9,81 x 0,06 = 11,77 J.
## Couché, c'est un ressort qui pousse : pareil sur une planète où tout pèse cinq fois moins.
func test_marteau_bute_et_couche() -> bool:
	var ok := true
	for cas: Array in [["à mi-course", 0.0, 9.81, 0.06, 11.77], ["couché, sur une petite planète", 1.0, 2.0, 0.0, 23.54], ["couché à gauche, à mi-course", -1.0, 2.0, 0.06, 11.77]]:
		var plan := Plan.new()
		var id := plan.poser("marteau", 0.0, 0.0, {"vise": cas[1]})
		plan.poser("volant", 0.0, 0.0)
		var m := Mecanisme.new(plan)
		m.gravite_m_s2 = cas[2]
		m.buter_marteau(id, cas[3])
		var avant_j := m.choc_marteau_j
		while m.marteaux[id].coups < 4:
			_tourner(m, 3.0, PAS_S / 16.0)
			if absf(m.axes.angle_rad[0]) > 20.0:
				return false
		ok = _proche("Un coup, " + cas[0] + " (J)", (m.choc_marteau_j - avant_j) / 4.0, cas[4], 0.15) and ok
		ok = _bilans(m) and ok
	return ok


# La pierre d'essai : 0,09 m² x 1600 = 144 J. Un coup de 200 kg : 235,4 J, moins 100 J écrasés, x 2/3 = 90,3 J : deux coups.
# Un coup de 20 kg, 23,5 J, ne fait que l'écraser.
func test_pierre_essai() -> bool:
	var ok := _proche("Coup utile à 200 kg (J)", Foreuse.coup_utile_j(200.0 * 9.81 * 0.12), 90.29, 0.01)
	for cas: Array in [[200.0, 2], [20.0, 0]]:
		var plan := Plan.new()
		var id := plan.poser("marteau", 0.0, 0.0, {"masse_kg": cas[0]})
		plan.poser("volant", 0.0, 0.0)
		var m := Mecanisme.new(plan)
		for i in 2000:
			_tourner(m, 6.0, PAS_S / 8.0)
			if m.marteaux[id].coups >= 4:
				break
		ok = _proche("Pierres fendues en quatre coups, à %d kg" % cas[0], m.marteaux[id].fendues, cas[1], 0.0) and ok
	return ok


# Rouleau : 600 x pi x 0,2² x 0,8 = 60,32 kg de bois et 5 kg de dents. Bras : 6,6 kg. Contrepoids : 32,66 kg de pierre.
func test_ce_qu_elle_pese() -> bool:
	var kg := Foreuse.matieres_kg({"bras_m": 1.1, "tete_m": 0.2})
	return _proche("Bois (kg)", kg.bois, 66.92, 0.01) and _proche("Pierre (kg)", kg.pierre, 32.66, 0.01) and _proche("Cuivre (kg)", kg.cuivre, 5.0, 0.0)


## Trente secondes de foreuse, chaudière déjà chaude : elle arrache plus en appuyant plus, et cale si on exagère.
func _forer(appui_n: float) -> Dictionary:
	var plan := Exemples.foreuse(1.0)
	var m := MachinePosee.new(plan)
	var chaudes := {}
	for id: String in m.mecanisme.chaudieres:
		chaudes[id] = {"eau_kg": 500.0 * m.mecanisme.chaudieres[id].chambre.volume_m3, "temperature_k": 415.0}
	m = MachinePosee.new(plan, {"bois_kg": 30.0, "eau_kg": 30.0, "allumee": true, "chaudieres": chaudes})
	m.pousser(-12.0)
	var t: Dictionary = m.mecanisme.toupies.values()[0]
	for i in 20 * 60:
		if i == 5 * 60:
			m.pousser(0.0)
			t.appui_n = appui_n
		m.avancer(PAS_S)
	return {"kg_min": 2500.0 * t.arrache_m3 * 4.0, "rad_s": absf(m.mecanisme.axes.vitesse_rad_s[t.axe])}


func test_trouver_le_bon_appui() -> bool:
	var peu := _forer(200.0)
	var bien := _forer(600.0)
	var trop := _forer(2000.0)
	print("kg par minute : ", peu, bien, trop)
	return bien.kg_min > 3.0 * peu.kg_min and trop.rad_s < 0.5 and trop.kg_min < 0.3 * bien.kg_min


func test_modeles_sans_reproche() -> bool:
	var ok := true
	for plan: Plan in [Exemples.foreuse(), Exemples.chariot_a_marteau()]:
		var graves := Diagnostic.lire(plan, Mecanisme.new(plan)).filter(func(c: Dictionary) -> bool: return c.grave and c.code != "embrayage_ouvert")
		print(graves)
		ok = ok and graves.is_empty()
	return ok
