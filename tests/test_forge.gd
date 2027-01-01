extends RefCounted
## La forge : la plaque qu'on chauffe, martèle, roule et ferme, puis la paroi sous pression.
## Calculs à la main dans taches/08-forge.md.

const Cuivre := preload("res://sim/cuivre.gd")
const Tole := preload("res://sim/tole.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Paroi := preload("res://sim/paroi.gd")
const Etagere := preload("res://sim/etagere.gd")
const Plan := preload("res://sim/plan.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


## Deux chaudes, 40 coups n'importe où.
static func martelee(graine: int) -> Tole:
	var h := RandomNumberGenerator.new()
	h.seed = graine
	var t := Tole.new(1150.0)
	for i in 40:
		if i == 20:
			t.lieu = Tole.Lieu.FEU
			t.avancer(5.0)
			t.lieu = Tole.Lieu.ENCLUME
		var c := t.cadre()
		t.frapper(c.position + Vector2(h.randf(), h.randf()) * c.size, h.randf_range(50.0, 350.0))
		t.avancer(0.8)
	return t


static func braser(t: Tole, duree_max_s := 60.0) -> void:
	t.lieu = Tole.Lieu.FORME
	while t.roule < 1.0:
		t.rouler(0.1)
	var duree_s := 0.0
	while not t.est_fermee() and duree_s < duree_max_s:
		t.avancer(PAS_S, t.couture((t.brasee.find(0) + 0.5) / Tole.COUTURE_NB))
		duree_s += PAS_S


# --- La matière ---

# Recuit, à 20 °C : 530 MPa x 0,01^0,44 = 69,9 MPa.
# À 1100 K : part = 806,85 / 1064,85 = 0,7577 ; 1 - 0,7577^1,09 = 0,2610 ; donc 18,2 MPa.
func test_resistance_du_cuivre() -> bool:
	var ok := _proche("Recuit, froid (MPa)", Cuivre.contrainte_pa(0.0, 293.15) / 1e6, 69.9, 0.1)
	ok = _proche("Recuit, 1100 K (MPa)", Cuivre.contrainte_pa(0.0, 1100.0) / 1e6, 18.2, 0.1) and ok
	return _proche("Fondu (MPa)", Cuivre.contrainte_pa(0.0, Cuivre.T_FUSION_K) / 1e6, 0.0, 1e-9) and ok


# 2 kg / (8960 x 0,36 x 0,28) = 2,2144 mm.
func test_epaisseur_de_depart() -> bool:
	return _proche("Épaisseur (mm)", Tole.new().epaisseur_m[0] * 1e3, 2.2144, 0.0005)


func test_marteler_ne_cree_rien() -> bool:
	var t := martelee(7)
	var depart_j := Tole.MASSE_KG * Cuivre.C_J_KG_K * (1150.0 - Tole.T_AIR_K)
	var volume := 0.0
	for c in Tole.NB:
		volume += t._aire[c] * t.epaisseur_m[c]
	var ok := _proche("Masse (kg)", t.masse_totale_kg(), Tole.MASSE_KG, 1e-9)
	ok = _proche("Aire x épaisseur (cm³)", volume * 1e6, Tole.MASSE_KG / Cuivre.RHO_KG_M3 * 1e6, 1e-6) and ok
	return _proche("Énergie (J)", t.energie_j(), depart_j + t.chaleur_j, 1e-3) and ok


# Un coup au milieu : l'aire de la plaque grandit de ce que la zone frappée perd en épaisseur.
func test_un_coup_amincit_et_agrandit() -> bool:
	var t := Tole.new(1100.0)
	var milieu := t.case_en(Vector2.ZERO)
	var coin_m := t.epaisseur_m[0]
	var b := t.frapper(Vector2.ZERO, 350.0)
	var aire := 0.0
	var attendue := 0.0
	for c in Tole.NB:
		aire += t._aire[c]
		attendue += t.masse_kg[c] / (Cuivre.RHO_KG_M3 * t.epaisseur_m[c])
	print("       écrasée de %.0f %%, aire de 1008 à %.1f cm²" % [100.0 * b.ecrase, aire * 1e4])
	var ok := _verifier("le milieu est plus mince", t.epaisseur_m[milieu] < 0.85 * coin_m)
	ok = _verifier("la plaque est plus grande", t.cadre().size.x > 0.3601 and t.cadre().size.y > 0.2801) and ok
	ok = _proche("le coin n'a pas changé (mm)", t.epaisseur_m[0] * 1e3, coin_m * 1e3, 0.005) and ok
	return _proche("Aire (cm²)", aire * 1e4, attendue * 1e4, 1e-6) and ok


# 1050 kg/s² de ressort mis à part, l'énergie se partage entre le cuivre et le rebond.
func test_froid_il_rebondit() -> bool:
	var chaud := Tole.new(1100.0).frapper(Vector2.ZERO, 350.0)
	var froid := Tole.new(300.0).frapper(Vector2.ZERO, 350.0)
	var t := Tole.new(300.0)
	for i in 20:
		t.frapper(Vector2.ZERO, 350.0)
	var durci := t.frapper(Vector2.ZERO, 350.0)
	print("       rebond : chaud %.0f J, froid %.0f J, froid et durci %.0f J" % [chaud.rebond_j, froid.rebond_j, durci.rebond_j])
	var ok := _proche("Énergie (J)", froid.absorbe_j + froid.rebond_j, 350.0, 1e-9)
	ok = _verifier("chaud il s'écrase 4 fois plus", chaud.ecrase > 4.0 * froid.ecrase) and ok
	ok = _verifier("froid il durcit", durci.ecrase < 0.3 * froid.ecrase) and ok
	t.lieu = Tole.Lieu.FEU
	t.avancer(20.0)
	return _verifier("le feu le rend tendre", t.ecroui[t.case_en(Vector2.ZERO)] < 0.01) and ok


# À 1000 K, sur l'enclume : rayonnement 0,7 x 5,67e-8 x (1000⁴ - 293⁴) = 39,4 kW/m², air 8,5, enclume
# 40,2 : 88,1 kW/m². La plaque stocke 8960 x 0,0022144 x 420 = 8333 J/(m².K) : 10,6 K par seconde.
func test_refroidit() -> bool:
	var t := Tole.new(1000.0)
	t.avancer(0.4)
	return _proche("Perdu en une seconde (K)", (1000.0 - t.temperature_k[t.case_en(Vector2.ZERO)]) / 0.4, 10.5, 0.2)


## Oubliée dans le feu, elle fond et se perce. Le cuivre tombé est compté.
func test_trop_chauffe_elle_perce() -> bool:
	var t := Tole.new()
	t.lieu = Tole.Lieu.FEU
	var duree_s := 0.0
	while t.coule_kg == 0.0 and duree_s < 200.0:
		t.avancer(1.0)
		duree_s += 1.0
	print("       percée après %.0f s" % duree_s)
	t.avancer(3.0)
	var ok := _verifier("il faut l'oublier", duree_s > 30.0 and duree_s < 120.0)
	ok = _proche("Masse (kg)", t.masse_totale_kg() + t.coule_kg, Tole.MASSE_KG, 1e-9) and ok
	return _proche("Énergie (J)", t.energie_j(), t.chaleur_j, 1e-3) and ok


# --- Rouler, fermer, scanner ---

# Rayon : (0,36 - 0,012) / 2 pi = 55,4 mm.
func test_rouler_et_scanner() -> bool:
	var t := Tole.new(1100.0)
	var ok := _verifier("à plat, rien à scanner", t.scanner() == null)
	braser(t)
	var p := t.scanner()
	ok = _proche("Rayon (mm)", p.rayon_m * 1e3, 55.4, 0.05) and ok
	ok = _proche("Longueur (mm)", p.longueur_m * 1e3, 280.0, 0.01) and ok
	ok = _proche("Épaisseur la plus mince (mm)", p.plus_mince_m() * 1e3, 2.2144, 0.0005) and ok
	return _proche("Fuite (m²)", p.fuite_m2, 0.0, 1e-12) and _verifier("fermée", t.est_fermee()) and ok


func test_epaisse_et_froide_elle_roule_mal() -> bool:
	var chaude := Tole.new(1100.0)
	var froide := Tole.new()
	for t: Tole in [chaude, froide]:
		t.lieu = Tole.Lieu.FORME
	for i in 20:
		froide.ecroui.fill(0.3)
	var a := chaude.rouler(0.1)
	var b := froide.rouler(0.1)
	return _proche("Chaude", a, 0.1, 1e-9) and _verifier("froide et durcie : %.3f" % b, b < 0.6 * a and b > 0.0)


## Le scanner garde le point le plus mince, au même endroit.
func test_le_scanner_ne_triche_pas() -> bool:
	var ok := true
	for graine in 4:
		var t := martelee(20 + graine)
		braser(t)
		var dans := INF  # le plus mince de ce qui fait le tour
		for c in Tole.NB:
			if t.cadre().grow(-0.012).has_point(t.centre(c)):
				dans = minf(dans, t.epaisseur_m[c])
		var p := t.scanner()
		ok = _proche("Le plus mince (mm)", p.plus_mince_m() * 1e3, dans * 1e3, 0.03) and ok
	return ok


func test_sauver_et_relire() -> bool:
	var t := martelee(3)
	braser(t, 1.0)
	var p := t.scanner()
	p.nom = "Ma « bouilloire » n°1"
	p.id = "essai"
	var lue: PieceForgee = PieceForgee.lire(JSON.parse_string(JSON.stringify(p.en_dict(), "", true, true)))
	var ok := _verifier("nom, mesures", lue.nom == p.nom and absf(lue.rayon_m - p.rayon_m) < 1e-9 and absf(lue.fuite_m2 - p.fuite_m2) < 1e-12 and p.fuite_m2 > 0.0)
	ok = _proche("Le plus mince (mm)", lue.plus_mince_m() * 1e3, p.plus_mince_m() * 1e3, 0.0006) and ok
	for abime: Variant in [null, 3, {}, {"id": "a", "nom": "b", "famille": "tube"}, {"id": "a", "nom": "b", "famille": "roue"}]:
		ok = _verifier("fichier abîmé", PieceForgee.lire(abime) == null) and ok
	return ok


# --- Sous pression ---

static func _monter(p: PieceForgee) -> Mecanisme:
	Etagere.ranger(p)
	var plan := Plan.new()
	var id := plan.poser("forgee", 0.0, 0.0, {"forme": p.id})
	var foyer := plan.poser("foyer", 0.0, -p.rayon_m - 0.08, {"feu": 10.0})
	plan.relier(foyer, "fumee", plan.poser("trou_fumee", 0.5, 1.3), "fumee")
	plan.relier(foyer, "charbon", plan.poser("trou_charbon", -2.0, 0.0), "charbon")
	assert(id == "1")
	return Mecanisme.new(plan)


func _chauffer(m: Mecanisme, max_s := 300.0) -> float:
	var duree_s := 0.0
	while not m.chaudieres["1"].eclatee and duree_s < max_s:
		m.avancer(PAS_S)
		duree_s += PAS_S
	return duree_s


func _bilans(m: Mecanisme) -> bool:
	var ok := _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j, 1e-6 * m.chaleur_j + 1e-3)
	return _proche("Eau (kg)", m.eau_kg(), m.depart_eau_kg, 1e-9) and ok


# Le plus haut de K (0,01 + e)^0,44 exp(-2 e) est à e = 0,21 : 530 x 0,22^0,44 x 0,657 = 178,8 MPa.
# Rayon 0,1 m, 0,6 mm : 10,7 bar à froid.
func test_tenue_d_un_anneau() -> bool:
	return _proche("Tenue (bar)", Paroi.tenue_anneau_pa(0.1, 0.0006, 0.0, 293.15) / 1e5, 10.73, 0.02)


## Mêmes dimensions que la chaudière toute faite, qui éclate à 9,6 bar : la forgée doit donner pareil.
func test_comme_la_chaudiere_toute_faite() -> bool:
	var p := PieceForgee.reguliere(0.1, 0.32, 0.0006)
	var m := _monter(p)
	var ok := _proche("Volume (L)", m.chaudieres["1"].chambre.volume_m3 * 1e3, 10.053, 0.001)
	ok = _proche("Eau (kg)", m.chaudieres["1"].chambre.eau_kg, 5.0, 0.03) and ok
	var duree_s := _chauffer(m)
	ok = _proche("Éclate à (bar)", m.chaudieres["1"].paroi.plus_haute_pa / 1e5, 9.6, 0.5) and ok
	ok = _proche("Après (s)", duree_s, 54.5, 5.0) and ok
	for i in 120:
		m.avancer(PAS_S)
	return _bilans(m) and ok


## Elle s'ouvre là où elle est mince, et la fente passe par là.
func test_eclate_la_ou_c_est_mince() -> bool:
	var ok := true
	for ou: Vector2i in [Vector2i(5, 4), Vector2i(22, 15), Vector2i(39, 10)]:
		var p := PieceForgee.reguliere(0.075, 0.36, 0.0014)
		for j in range(-1, 2):
			for i in range(-1, 2):
				p.epaisseur_m[(ou.y + j) * PieceForgee.NT + (ou.x + i + PieceForgee.NT) % PieceForgee.NT] = 0.0005
		var m := _monter(p)
		_chauffer(m)
		var paroi: Paroi = m.chaudieres["1"].paroi
		ok = _verifier("mince en %s, fente autour du rang %d, de %d à %d" % [ou, paroi.fente.x, paroi.fente.y, paroi.fente.z],
				paroi.eclatee and absi(paroi.fente.x - ou.x) <= 1 and paroi.fente.y <= ou.y and paroi.fente.z >= ou.y) and ok
		ok = _verifier("elle a gonflé là (%.2f) et pas en face (%.3f)" % [paroi.gonfle[ou.y * PieceForgee.NT + ou.x], paroi.gonfle[((ou.y + 10) % 20) * PieceForgee.NT + (ou.x + 20) % 40]], paroi.gonfle[ou.y * PieceForgee.NT + ou.x] > 0.3
				and paroi.gonfle[((ou.y + 10) % 20) * PieceForgee.NT + (ou.x + 20) % 40] < 0.03) and ok
		for i in 120:
			m.avancer(PAS_S)
		ok = _bilans(m) and ok
	return ok


## Deux fois plus épaisse, elle tient deux fois plus.
func test_plus_epaisse_elle_tient() -> bool:
	var tenues: Array[float] = []
	for h: float in [0.0005, 0.001]:
		var m := _monter(PieceForgee.reguliere(0.08, 0.3, h))
		_chauffer(m)
		tenues.append(m.chaudieres["1"].paroi.plus_haute_pa / 1e5)
	# Un peu moins que le double : elle est plus chaude, donc plus tendre.
	return _proche("Rapport", tenues[1] / tenues[0], 1.94, 0.06)


func test_mal_fermee_elle_fuit() -> bool:
	var p := PieceForgee.reguliere(0.08, 0.3, 0.001)
	p.fuite_m2 = Tole.FUITE_COUTURE_M * p.longueur_m * 0.5
	var m := _monter(p)
	for i in 600:
		m.avancer(PAS_S)
	var pression: float = (m.chaudieres["1"].chambre.pression_pa() - 101325.0) / 1e5
	return _verifier("elle perd sa vapeur (%.2f bar), sans éclater" % pression, m.gaz.eau_sortie_kg > 0.01 and not m.chaudieres["1"].eclatee) and _bilans(m)


## Le plan garde l'identifiant. Une pièce qui n'existe plus est laissée de côté.
func test_dans_un_plan() -> bool:
	var p := PieceForgee.reguliere(0.08, 0.3, 0.001)
	Etagere.ranger(p)
	var plan := Plan.new()
	var ok := _verifier("sans forme, rien", plan.poser("forgee", 0.0, 0.0) == "" and plan.poser("forgee", 0.0, 0.0, {"forme": "jamais"}) == "")
	var id := plan.poser("forgee", 0.3, 0.2, {"forme": p.id})
	plan.relier(id, "vapeur", plan.poser("soupape", 0.5, 0.25), "entree")
	var copie: Plan = Plan.lire(plan.en_texte())
	ok = _verifier("relu pareil", copie.en_texte() == plan.en_texte() and copie.pieces[id].longueur_m == 0.3) and ok
	var texte := plan.en_texte()
	Etagere.oter(p.id)
	var sans: Plan = Plan.lire(texte)
	return _verifier("sans l'étagère, la pièce et son lien partent", sans.pieces.size() == 1 and sans.liens.is_empty()) and ok
