extends RefCounted
## Les machines construites pièce par pièce. Calculs à la main dans taches/06-monde-bleu.md.

const Plan := preload("res://sim/plan.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Pieces := preload("res://sim/pieces.gd")
const Exemples := preload("res://sim/exemples.gd")
const Machine := preload("res://sim/machine_vapeur.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


static func trouver(plan: Plan, type: String) -> String:
	for id: String in plan.pieces:
		if plan.pieces[id].type == type:
			return id
	return ""


## Lance le volant une seconde à la main, dans le sens des aiguilles d'une montre.
func _lancer(m: Mecanisme, duree_s: float, lance := true) -> void:
	for i in roundi(duree_s / PAS_S):
		m.main_piece = trouver(m.plan, "volant") if lance and i < 60 else ""
		m.main_vitesse_rad_s = -8.0
		m.avancer(PAS_S)


func _bilans(m: Mecanisme) -> bool:
	var ok := _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j, 1e-6 * m.chaleur_j + 1e-3)
	return _proche("Eau (kg)", m.eau_kg(), m.depart_eau_kg, 1e-9) and ok


# --- La vapeur ---

func test_deux_chaudieres_trois_cylindres() -> bool:
	var plan := Exemples.en_etoile()
	var chaudiere := plan.poser("chaudiere", 1.3, 0.9)
	plan.poser("foyer", 1.3, 0.72, {"feu": 9.0})
	for id: String in plan.pieces:
		if plan.pieces[id].type == "tiroir":
			plan.relier(chaudiere, "vapeur", id, "admission")
	plan.relier(chaudiere, "vapeur", trouver(plan, "chaudiere"), "vapeur")
	var m := Mecanisme.new(plan)
	_lancer(m, 20.0, false)
	return m.travail_piston_j > 1000.0 and m.gaz.eau_sortie_kg > 0.05 and _bilans(m)


func _bouillir(soupape: bool, tuyau: bool) -> Mecanisme:
	var plan := Plan.new()
	var chaudiere := plan.poser("chaudiere", 0.0, 0.0)
	var foyer := plan.poser("foyer", 0.0, -0.18, {"feu": 10.0})
	plan.relier(foyer, "charbon", plan.poser("trou_charbon", -2.0, 0.0), "charbon")
	plan.relier(foyer, "fumee", plan.poser("trou_fumee", 0.0, 1.3), "fumee")
	if soupape:
		plan.relier(chaudiere, "vapeur", plan.poser("soupape", 0.17, 0.07), "entree")
	if tuyau:
		plan.ouvrir_tuyau(chaudiere, "vapeur", 0.5, 0.5)
	return Mecanisme.new(plan)


# 1,42 MJ à 26,1 kW : 54,5 s.
func test_chaudiere_fermee_eclate() -> bool:
	var m := _bouillir(false, false)
	var id := trouver(m.plan, "chaudiere")
	var duree_s := 0.0
	while not m.chaudieres[id].eclatee and duree_s < 200.0:
		m.avancer(PAS_S)
		duree_s += PAS_S
	var ok := _proche("Éclate après (s)", duree_s, 54.5, 2.7)
	_lancer(m, 10.0, false)
	return _bilans(m) and ok


func test_soupape_empeche_l_eclatement() -> bool:
	var m := _bouillir(true, false)
	var id := trouver(m.plan, "chaudiere")
	var ouverte_a := 0.0
	var plus_haut := 0.0
	for i in 200 * 60:
		m.avancer(PAS_S)
		var surpression: float = m.chaudieres[id].chambre.pression_pa() - 101325.0
		plus_haut = maxf(plus_haut, surpression)
		if ouverte_a == 0.0 and m.gaz.debit_kg[m.soupapes.values()[0].passage] > 0.0:
			ouverte_a = surpression
	var ok := _proche("S'ouvre à (bar)", ouverte_a / 1e5, 4.0, 0.02)
	return _proche("Pression la plus haute (bar)", plus_haut / 1e5, 4.15, 0.15) and not m.chaudieres[id].eclatee and _bilans(m) and ok


# 0,0336 kg/s au départ. Mesuré sur un seul pas, avant que la pression baisse.
func test_tuyau_ouvert_fuit() -> bool:
	var m := _bouillir(false, true)
	m.avancer(PAS_S)
	var debit := m.gaz.debit_kg[m.tuyaux.values()[0].passage] / PAS_S
	return _proche("Débit (kg/s)", debit, 0.0336, 0.0005) and _bilans(m)


# --- Même machine que machine_vapeur.gd ---

func _comparer_a_la_reference(poids_kg: float) -> bool:
	var reference := Machine.new()
	reference.regler_poids(poids_kg)
	var angle := reference.angle_rad
	reference.main_active = true
	reference.main_vitesse_rad_s = 8.0
	for i in 3600:
		if i == 60:
			reference.main_active = false
		reference.avancer(PAS_S)
	var m := Mecanisme.new(Exemples.avec_treuil(poids_kg))
	_lancer(m, 60.0)
	var vitesse := (reference.angle_rad - angle) / 60.0
	print("       %d kg, comme machine_vapeur.gd à 2 %% près :" % poids_kg)
	var ok := _proche("Vitesse moyenne (rad/s)", -m.axes.angle_rad[0] / 60.0, vitesse, 0.02 * vitesse)
	ok = _proche("Vapeur (kg)", m.gaz.eau_sortie_kg, reference.eau_sortie_kg, 0.02 * reference.eau_sortie_kg) and ok
	return _proche("Travail (J)", m.travail_piston_j, reference.travail_piston_j, 0.02 * reference.travail_piston_j) and _bilans(m) and ok


func test_comme_la_reference() -> bool:
	return _comparer_a_la_reference(150.0)


func test_comme_la_reference_plus_lourd() -> bool:
	return _comparer_a_la_reference(600.0)


func test_cale_avec_800_kg() -> bool:
	var reference := Machine.new()
	reference.regler_poids(800.0)
	reference.main_active = true
	reference.main_vitesse_rad_s = 8.0
	var m := Mecanisme.new(Exemples.avec_treuil(800.0))
	var haut := 0.0
	for i in 3600:
		reference.main_active = i < 60
		reference.avancer(PAS_S)
		m.main_piece = trouver(m.plan, "volant") if i < 60 else ""
		m.main_vitesse_rad_s = -8.0
		m.avancer(PAS_S)
		haut = maxf(haut, m.hauteur_poids_m(trouver(m.plan, "treuil")))
	# Un tour de volant lève de 1,6 cm : 5 cm, c'est l'élan donné à la main.
	print("       poids monté de %.3f m au plus, référence à %.3f m" % [haut, reference.hauteur_poids_m()])
	return haut < 0.1 and reference.hauteur_poids_m() < 0.1


func test_trois_cylindres_demarrent_seuls() -> bool:
	var ok := true
	var plus_lente := INF
	for i in 12:
		var m := Mecanisme.new(Exemples.en_etoile(i * TAU / 12.0))
		_lancer(m, 3.0, false)
		plus_lente = minf(plus_lente, absf(m.axes.angle_rad[0]))
	print("       le plus lent des 12 départs : %.1f tours en 3 s" % (plus_lente / TAU))
	return plus_lente > 2.0 * TAU and ok


# --- Pompe et puits ---

func test_pompe_dix_minutes() -> bool:
	var m := Mecanisme.new(Exemples.avec_pompe())
	_lancer(m, 60.0)
	var plus_lent := INF
	for minute in 9:
		var montee := m.eau_montee_kg
		_lancer(m, 60.0, false)
		plus_lent = minf(plus_lent, m.eau_montee_kg - montee)
	print("       %.0f kg montés en 10 min, au moins %.1f kg par minute, %.2f kg d'eau dans la chaudière"
			% [m.eau_montee_kg, plus_lent, m.chaudieres.values()[0].chambre.eau_kg])
	return (plus_lent > 5.0 and m.travail_pompe_j >= m.travail_utile_pompe_j * (1.0 - 1e-9)
			and _bilans(m))


# Diamètre 80 mm, course 120 mm : 0,603 L par tour, à 30 m : 0,603 x 9,81 x 30 = 177,5 J.
func test_pompe_travail_par_tour() -> bool:
	var plan := Plan.new()
	var manivelle := plan.poser("manivelle", 0.0, 0.0, {"rayon_m": 0.06})
	plan.poser("volant", 0.0, 0.0, {"rayon_m": 0.42})
	var pompe := plan.poser("pompe", 0.8, 0.0)
	var trou := plan.poser("puits", 0.8, -0.3)
	plan.relier(pompe, "tige", manivelle, "maneton")
	plan.relier(pompe, "aspiration", trou, "eau")
	var m := Mecanisme.new(plan)
	m.main_piece = trouver(plan, "volant")
	m.main_vitesse_rad_s = 12.0
	while m.axes.angle_rad[0] < TAU * 3.0:
		m.avancer(PAS_S)
	var travail := m.travail_pompe_j
	var masse := m.eau_montee_kg
	while m.axes.angle_rad[0] < TAU * 13.0:
		m.avancer(PAS_S)
		m.puits[trou].venue_kg += Mecanisme.PUITS_EAU_KG - m.puits[trou].eau_kg
		m.puits[trou].eau_kg = Mecanisme.PUITS_EAU_KG  # niveau constant, pour le calcul à la main
	return (_proche("Eau par tour (kg)", (m.eau_montee_kg - masse) / 10.0, 0.603, 0.006)
			and _proche("Travail par tour (J)", (m.travail_pompe_j - travail) / 10.0, 177.5, 2.0) and _bilans(m))


# Une pompe reliée au trou d'eau remplit une chaudière sous pression.
func test_pompe_alimente_la_chaudiere() -> bool:
	var plan := Exemples.avec_pompe()
	var pompe := trouver(plan, "pompe")
	plan.retirer(trouver(plan, "puits"))
	plan.regler(pompe, "diametre_m", 0.03)
	plan.relier(pompe, "aspiration", plan.poser("trou_eau", 2.0, -0.8), "eau")
	plan.relier(pompe, "refoulement", trouver(plan, "chaudiere"), "eau")
	var m := Mecanisme.new(plan)
	_lancer(m, 20.0)
	return m.alimentation_kg > 0.1 and m.travail_pompe_j > 0.0 and _bilans(m)


# --- Changer le plan en marche ---

func test_changer_en_marche_garde_l_etat() -> bool:
	var plan := Exemples.avec_treuil()
	var m := Mecanisme.new(plan)
	_lancer(m, 5.0)
	var vitesse := m.axes.vitesse_rad_s[0]
	plan.regler(trouver(plan, "foyer"), "feu", 6.0)
	m = Mecanisme.new(plan, m)
	var ok := _proche("Vitesse gardée (rad/s)", m.axes.vitesse_rad_s[0], vitesse, 1e-9)
	plan.regler(trouver(plan, "cylindre"), "diametre_m", 0.103)
	m = Mecanisme.new(plan, m)
	_lancer(m, 5.0, false)
	plan.retirer(trouver(plan, "volant"))
	m = Mecanisme.new(plan, m)
	_lancer(m, 5.0, false)
	return _bilans(m) and ok


func test_bielle_trop_courte_se_coince() -> bool:
	var plan := Exemples.avec_treuil()
	var cylindre := trouver(plan, "cylindre")
	plan.deplacer(cylindre, -0.3, 0.0)
	var m := Mecanisme.new(plan)
	_lancer(m, 3.0)
	return m.cylindres[cylindre].impossible and _proche("Vitesse", m.axes.vitesse_rad_s[0], 0.0, 0.0) and _bilans(m)


# Manivelle plus grande que le cylindre : le piston sort, la vapeur s'en va par le bout.
func test_piston_qui_sort_fuit() -> bool:
	var fuites: Array[float] = []
	for rayon: float in [0.08, 0.12]:
		var plan := Exemples.avec_treuil()
		plan.regler(trouver(plan, "manivelle"), "rayon_m", rayon)
		var m := Mecanisme.new(plan)
		var fuite := 0.0
		for i in 600:
			_lancer(m, PAS_S, i < 60)
			fuite += m.gaz.debit_kg[m.cylindres.values()[0].fuite]
		fuites.append(fuite)
	print("       fuite du piston en 10 s : %.4f kg, puis %.4f kg avec la grande manivelle" % fuites)
	return fuites[1] > 3.0 * fuites[0]


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


## Même axe à toute profondeur. Mais des dents, une courroie ou un feu ne servent qu'en face l'un de l'autre.
func test_profondeur_des_liaisons() -> bool:
	var plan := Plan.new()
	var a := plan.poser("engrenage", 0.0, 0.0, {"dents": 40.0})
	var b := plan.poser("engrenage", 60.0 * Pieces.MODULE_M, 0.0, {"dents": 80.0})
	var volant := plan.poser("volant", 0.0, 0.0, {"rang": 6})
	var pa := plan.poser("poulie", 0.0, 0.0, {"rang": 3})
	var pc := plan.poser("poulie", 0.0, 0.8, {"rang": 3})
	plan.relier(pa, "gorge", pc, "gorge")
	var chaudiere := plan.poser("chaudiere", -1.0, 0.0)
	var foyer := plan.poser("foyer", -1.0, -0.18)
	var m := Mecanisme.new(plan)
	m.main_piece = a
	m.main_vitesse_rad_s = 4.0
	for i in 30:
		m.avancer(0.01)
	var w := func(id: String, de: Mecanisme) -> float: return de.axes.vitesse_rad_s[de.axe_de[id]]
	var ok := _verifier("le volant est sur le même axe, six rangs devant", m.axe_de[a] == m.axe_de[volant])
	# À la main : 40 dents contre 80, deux fois moins vite et dans l'autre sens.
	ok = _verifier("en face, les dents entraînent", absf(w.call(b, m) + 0.5 * w.call(a, m)) < 1e-6 and absf(w.call(a, m)) > 0.3) and ok
	ok = _verifier("et la courroie aussi", absf(w.call(pc, m)) > 0.3) and ok
	ok = _verifier("le foyer chauffe", m.foyers[foyer].chaudiere == chaudiere) and ok
	plan.enfoncer(b, 1)
	plan.enfoncer(pc, 4)
	plan.enfoncer(foyer, -3)
	m = Mecanisme.new(plan)
	m.main_piece = a
	m.main_vitesse_rad_s = 4.0
	for i in 30:
		m.avancer(0.01)
	ok = _verifier("un rang plus loin, elles ne se touchent plus", w.call(b, m) == 0.0) and ok
	ok = _verifier("de travers, la courroie est tombée", w.call(pc, m) == 0.0 and m.courroies.is_empty()) and ok
	return _verifier("15 cm derrière, le foyer ne chauffe plus", m.foyers[foyer].chaudiere == "") and ok
