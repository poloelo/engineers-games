extends RefCounted
## Embrayage, frein, ressort, cliquet, balancier, régulateur, sirène, pile, dynamo, ampoule.
## Calculs à la main dans taches/08-mecanismes-et-electricite.md.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Mouvement := preload("res://sim/mouvement.gd")
const Exemples := preload("res://sim/exemples.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func _bilans(m: Mecanisme) -> bool:
	var passe := m.chaleur_j + m.chute_j + absf(m.travail_main_j) + absf(m.pile_j) + absf(m.depart_j)
	return _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j, 1e-6 * passe + 1e-6)


func _avancer(m: Mecanisme, duree_s: float, pas_s := PAS_S) -> void:
	for i in roundi(duree_s / pas_s):
		m.avancer(pas_s)


# 2 pi racine(0,25 / 9,81) = 1,0030 s, et 0,04 à 0,1 % de plus parce qu'il s'écarte de 5 à 8 degrés.
func test_balancier_periode() -> bool:
	var b := Mouvement.balancier_neuf(0.25)
	var passages := PackedFloat64Array()
	var t := 0.0
	while passages.size() < 21 and t < 20.0:
		var avant: float = b.angle_rad
		Mouvement.avancer_balancier(b, 0.0, 1.0 / 960.0, 9.81)
		t += 1.0 / 960.0
		if avant * b.angle_rad < 0.0:
			passages.append(t)
	return passages.size() == 21 and _proche("Aller-retour (s)", (passages[20] - passages[0]) / 10.0, 1.0037, 0.001)


# Seul, il s'arrête. À chaque passage l'air lui laisse exp(-pi / 100) = 0,969 de son écart, et le pivot lui prend 2 x 0,0088 / 29,25
# = 0,0006 rad. De 0,15 rad à zéro : 69 passages d'une seconde.
func test_balancier_seul_s_arrete() -> bool:
	var b := Mouvement.balancier_neuf(0.994)
	var t := 0.0
	var arret := 0.0
	while t < 120.0:
		Mouvement.avancer_balancier(b, 0.0, 1.0 / 960.0, 9.81)
		t += 1.0 / 960.0
		if b.vitesse_rad_s != 0.0:
			arret = t
	return _proche("Arrêté pour de bon au bout de (s)", arret, 69.0, 1.5)


# Un balancier de 99,4 cm bat la seconde, et la roue a 30 dents : un tour par minute.
func test_horloge() -> bool:
	var plan := Exemples.horloge()
	var m := Mecanisme.new(plan)
	var id: String = m.balanciers.keys()[0]
	_avancer(m, 10.0)
	var depart: float = m.axes.angle_rad[m.axe_de[id]]
	_avancer(m, 60.0)
	var ok := _proche("Un tour par minute, à un cran près (tour)", absf(m.axes.angle_rad[m.axe_de[id]] - depart) / TAU, 1.0, 0.018)
	print("       amplitude %.3f rad" % Mouvement.amplitude_rad(m.balanciers[id], 9.81))
	return _bilans(m) and ok


## Le ressort est presque à bout : la dent pousse trop peu, le balancier rétrécit, puis l'horloge s'arrête.
func test_horloge_a_bout() -> bool:
	var plan := Exemples.horloge()
	for id: String in plan.pieces:
		if plan.pieces[id].type == "ressort":
			plan.regler(id, "remonte_tours", -0.7)
	var m := Mecanisme.new(plan)
	_avancer(m, 120.0)
	var tics: int = m.balanciers.values()[0].tics
	_avancer(m, 10.0)
	print("       arrêtée après %d battements, il reste %.2f tour" % [tics, absf(m.ressorts.values()[0].tordu_rad) / TAU])
	return tics > 20 and m.balanciers.values()[0].tics == tics and _bilans(m)


# 0,6 N.m/rad sur six tours : 426 J. À 146 J par kilo d'acier, 2,92 kg, donc une spirale de 7,7 cm de rayon.
func test_acier_du_ressort() -> bool:
	var ok := _proche("Masse (kg)", Mouvement.masse_ressort_kg(0.6), 2.92, 0.01)
	return _proche("Rayon (m)", Mouvement.rayon_ressort_m(0.6), 0.0769, 0.0002) and ok


# Trois tours à 0,6 N.m/rad : 0,5 x 0,6 x 18,85² = 106,6 J.
func test_ressort() -> bool:
	var plan := Plan.new()
	plan.poser("ressort", 0.0, 0.0)
	plan.poser("volant", 0.0, 0.0)
	var m := Mecanisme.new(plan)
	var ok := _proche("Énergie remontée (J)", m.energie_j(), 106.6, 0.1)
	var plus_vite := 0.0
	for i in 1200:
		m.avancer(PAS_S)
		plus_vite = maxf(plus_vite, m.axes.energie_cinetique_j())
	# Les paliers en prennent un peu : 0,3 N.m sur 18,85 rad, et 0,02 N.m.s.
	ok = plus_vite > 90.0 and plus_vite < 101.0 and ok
	print("       %.1f J dans le volant" % plus_vite)
	return _bilans(m) and ok


func test_remonter_le_ressort() -> bool:
	var plan := Plan.new()
	var id := plan.poser("ressort", 0.0, 0.0, {"remonte_tours": 1.0})
	plan.poser("cliquet", 0.0, 0.0, {"sens": 1.0})
	var m := Mecanisme.new(plan)
	plan.regler(id, "remonte_tours", 2.0)
	m = Mecanisme.new(plan, m)
	var ok := _proche("Un tour de clé de plus (rad)", m.ressorts[id].tordu_rad, 2.0 * TAU, 1e-9)
	m.main_piece = id
	m.main_vitesse_rad_s = 3.0
	_avancer(m, 1.0)
	m.main_piece = ""
	# Il a 24 dents : la roue revient jusqu'à la dernière dent passée, pas plus.
	var ici: float = m.ressorts[id].tordu_rad - fposmod(m.ressorts[id].tordu_rad, TAU / 24.0)
	_avancer(m, 5.0)
	ok = ici > 2.0 * TAU + 1.0 and _proche("Le cliquet le garde (rad)", m.ressorts[id].tordu_rad, ici, 0.01) and ok
	return _bilans(m) and ok


# Un volant de 30 cm : 4 kg.m². À 10 rad/s, 20 N.m de mâchoires et 0,3 à 0,5 de palier l'arrêtent en 1,96 s.
func test_frein() -> bool:
	var plan := Plan.new()
	plan.poser("volant", 0.0, 0.0)
	plan.poser("frein", 0.0, 0.0, {"serrage": 0.5})
	var m := Mecanisme.new(plan)
	m.axes.vitesse_rad_s[0] = 10.0
	m.axes.assembler()
	m.depart_j = m.energie_j()
	var t := 0.0
	while absf(m.axes.vitesse_rad_s[0]) > 0.0 and t < 10.0:
		m.avancer(PAS_S)
		t += PAS_S
	return _proche("Arrêté en (s)", t, m.axes.inertie_kg_m2[0] * 10.0 / 20.4, 0.03) and _bilans(m)


## Une manette tire le levier du frein, et la même tire un embrayage, un robinet ou un interrupteur, sans rien reconstruire.
func test_manettes() -> bool:
	var plan := Plan.new()
	plan.poser("volant", 0.0, 0.0)
	var frein := plan.poser("frein", 0.0, 0.0, {"serrage": 1.0})
	var manette := plan.poser("trou_levier", -1.0, 0.0, {"position": 0.0})
	plan.relier(manette, "tringle", frein, "levier")
	var inter := plan.poser("interrupteur", 1.0, 0.0)
	plan.relier(manette, "tringle", inter, "levier")
	var pile := plan.poser("pile", 0.8, 0.0)
	plan.relier(pile, "fil", inter, "gauche")
	plan.relier(inter, "droite", plan.poser("ampoule", 1.2, 0.0), "fil")
	var m := Mecanisme.new(plan)
	m.axes.vitesse_rad_s[0] = 10.0
	m.axes.assembler()
	m.depart_j = m.energie_j()
	_avancer(m, 1.0)
	var ok := _proche("Lâché, il ne freine pas (rad/s)", m.axes.vitesse_rad_s[0], 9.9, 0.1)
	ok = _proche("Courant coupé (A)", m.piles[pile].courant_a, 0.0, 0.0) and ok
	m.manettes[manette].position = 0.5
	ok = _proche("À moitié (N.m)", _frein_nm(m, frein), 20.0, 1e-9) and ok
	m.manettes[manette].position = 1.0
	_avancer(m, 2.0)
	ok = _proche("Serré, il l'arrête (rad/s)", m.axes.vitesse_rad_s[0], 0.0, 0.0) and ok
	return _proche("Et le courant passe (A)", m.piles[pile].courant_a, 2.5, 1e-9) and _bilans(m) and ok


func _frein_nm(m: Mecanisme, frein: String) -> float:
	m.avancer(1e-6)
	return m.freins[frein].couple_nm


## Dehors, la manette va d'un bout à l'autre en 0,6 s, et la partie s'en souvient. Ce qui n'en a pas reste comme il est réglé.
func test_manette_dehors() -> bool:
	var plan := Plan.new()
	plan.poser("volant", 0.0, 0.0)
	var manette := plan.poser("trou_levier", -1.0, 0.0, {"position": 0.0})
	plan.relier(manette, "tringle", plan.poser("frein", 0.0, 0.0), "levier")
	var seule := plan.poser("trou_levier", -1.0, 0.5)  # elle ne manœuvre rien : elle ne sort pas
	var p := MachinePosee.new(plan)
	p.pousser(6.0)
	for i in 180:
		p.avancer(PAS_S)
	p.pousser(0.0)
	var lance := absf(p.vitesse_rad_s())
	p.basculer(manette)
	p.avancer(0.3)
	var ok := _proche("À mi-chemin", p.mecanisme.manettes[manette].position, 0.5, 1e-9)
	for i in 180:
		p.avancer(PAS_S)
	ok = lance > 2.0 and p.vitesse_rad_s() == 0.0 and not p.mecanisme.manettes.has(seule) and ok
	var refaite := MachinePosee.new(plan, p.etat())
	return _proche("Après une sauvegarde", refaite.mecanisme.manettes[manette].position, 1.0, 0.0) and ok


# 10 N.m à fond sur 8 cm : à moitié serré, 62,5 N. La courroie tiendrait 88 N.
func test_embrayage() -> bool:
	var ok := true
	for serrage: float in [0.0, 0.5, 1.0]:
		var plan := Plan.new()
		var menante := plan.poser("poulie", 0.0, 0.0)
		var menee := plan.poser("embrayage", 0.6, 0.0, {"serrage": serrage})
		plan.poser("treuil", 0.6, 0.0, {"poids_kg": 2000.0})
		plan.relier(menante, "gorge", menee, "gorge")
		var m := Mecanisme.new(plan)
		m.main_piece = menante
		m.main_vitesse_rad_s = 20.0
		_avancer(m, 1.0)
		var force: float = absf(m.axes.courroies[0].force_n)
		ok = (force > 70.0 if serrage == 1.0 else _proche("Serré à %.1f (N)" % serrage, force, 125.0 * serrage, 1e-6)) and _bilans(m) and ok
	return ok


# 4 kg de contrepoids, des boules de 0,5 kg, des bras de 10 cm : cos = 9,81 x 9 / (30² x 0,1) = 0,981 à 30 rad/s.
func test_boules() -> bool:
	var ok := _proche("Bras à 30 rad/s (cos)", Mouvement.cos_boules(30.0, 4.0, 9.81), 0.981, 1e-6)
	ok = _proche("Bras à 32 rad/s (cos)", Mouvement.cos_boules(-32.0, 4.0, 9.81), 0.8622, 1e-4) and ok
	ok = _proche("Robinet fermé de", Mouvement.fermeture(0.85), 0.5, 1e-9) and ok
	return _proche("Sirène (Hz)", Mouvement.sirene_hz(24.0, 35.0), 133.69, 0.01) and ok


## La même machine, chargée ou pas : avec le régulateur, sa vitesse change moins.
func test_regulateur() -> bool:
	var vitesses := {}
	for avec: bool in [true, false]:
		for charge: float in [0.0, 1.0]:
			var plan := Exemples.machine_reglee()
			var frein := plan.poser("frein", 0.0, 0.0, {"serrage": charge * 0.1})
			if not avec:
				for id: String in plan.pieces.keys():
					if plan.pieces[id].type == "regulateur":
						plan.retirer(id)
			var m := Mecanisme.new(plan)
			for i in 5400:
				m.main_piece = frein if i < 1200 and absf(m.axes.vitesse_rad_s[m.axe_de[frein]]) < 8.0 else ""
				m.main_vitesse_rad_s = -8.0
				m.avancer(PAS_S)
			vitesses[[avec, charge]] = absf(m.axes.vitesse_rad_s[m.axe_de[frein]])
			if not _bilans(m):
				return false
	print("       ", vitesses)
	var regle: float = vitesses[[true, 0.0]] / vitesses[[true, 1.0]]
	var libre: float = vitesses[[false, 0.0]] / vitesses[[false, 1.0]]
	return regle - 1.0 < (libre - 1.0) / 3.0


# 20 V derrière 2 ohms sur une ampoule de 6 : 2,5 A, 15 V, 37,5 W, donc un filament à 3011 K.
func test_pile_et_ampoule() -> bool:
	var plan := Plan.new()
	var pile := plan.poser("pile", 0.0, 0.0)
	var inter := plan.poser("interrupteur", 0.3, 0.0)
	var ampoule := plan.poser("ampoule", 0.6, 0.0)
	plan.relier(pile, "fil", inter, "gauche")
	plan.relier(inter, "droite", ampoule, "fil")
	var m := Mecanisme.new(plan)
	_avancer(m, 5.0)
	var ok := _proche("Courant (A)", m.piles[pile].courant_a, 2.5, 1e-9)
	ok = _proche("Filament (K)", m.ampoules[ampoule].temperature_k, 3011.0, 2.0) and ok
	ok = _bilans(m) and ok
	plan.regler(inter, "ferme", 0.0)
	m = Mecanisme.new(plan, m)
	_avancer(m, 5.0)
	# 1 / T³ = 1 / 3011³ + 3 x 4,564e-13 / 0,01 x 5 : il met du temps à pâlir.
	ok = _proche("Cinq secondes après (K)", m.ampoules[ampoule].temperature_k, 1115.0, 10.0) and ok
	return _proche("Ouvert, plus de courant (A)", m.piles[pile].courant_a, 0.0, 0.0) and _bilans(m) and ok


# 0,3 x (20 - 0,3 w) / 2,5 = 0,03 + 0,002 w : 62,37 rad/s, dans le sens des aiguilles d'une montre.
func test_pile_et_moteur() -> bool:
	var plan := Plan.new()
	var moteur := plan.poser("dynamo", 0.5, 0.0)
	plan.relier(plan.poser("pile", 0.0, 0.0), "fil", moteur, "fil")
	var m := Mecanisme.new(plan)
	_avancer(m, 5.0)
	return _proche("Vitesse à vide (rad/s)", m.axes.vitesse_rad_s[0], -62.37, 0.01) and _bilans(m)


## Une dynamo en entraîne une autre, qui tourne dans le même sens, moins vite.
func test_dynamo_et_moteur() -> bool:
	var plan := Plan.new()
	var ici := plan.poser("dynamo", 0.0, 0.0)
	var la_bas := plan.poser("dynamo", 1.0, 0.0)
	plan.poser("volant", 1.0, 0.0, {"rayon_m": 0.1})
	plan.relier(ici, "fil", la_bas, "fil")
	var m := Mecanisme.new(plan)
	m.main_piece = ici
	m.main_vitesse_rad_s = 30.0
	_avancer(m, 20.0)
	var a := m.axes.vitesse_rad_s[m.axe_de[ici]]
	var b := m.axes.vitesse_rad_s[m.axe_de[la_bas]]
	print("       %.2f et %.2f rad/s" % [a, b])
	return b > 0.0 and b < a and _bilans(m)


## Une ampoule est un objet du vrai monde : posée dehors avec sa pile, elle éclaire, et la pile s'use pour de bon.
func test_ampoule_dehors() -> bool:
	var plan := Plan.new()
	var pile := plan.poser("pile", 0.0, 0.0, {"etages": 20.0})
	var ampoule := plan.poser("ampoule", 0.4, 0.0, {"rang": 3})
	plan.relier(pile, "fil", ampoule, "fil")
	var m := MachinePosee.new(plan)
	for i in 60:
		m.avancer(0.1)
	# À la main, comme dans le bleu : 2,5 A, donc 15 C en 6 s, et un filament à 3011 K.
	var ok := _proche("Filament dehors (K)", m.mecanisme.ampoules[ampoule].temperature_k, 3011.0, 2.0)
	ok = _proche("Charge partie (C)", 1.0e4 - m.mecanisme.piles[pile].reste_c, 15.0, 0.3) and ok
	ok = m.courant_passe() and ok
	m.mecanisme.ampoules[ampoule].grillee = true
	var e: Dictionary = JSON.parse_string(JSON.stringify(m.etat(), "", true, true))
	var apres := MachinePosee.new(plan, e)
	ok = _proche("Charge gardée (C)", apres.mecanisme.piles[pile].reste_c, m.mecanisme.piles[pile].reste_c, 1e-6) and ok
	return apres.mecanisme.ampoules[ampoule].grillee and ok
