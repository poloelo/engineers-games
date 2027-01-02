extends RefCounted
## La cage à marteaux-pistons : l'anneau qu'on chauffe, écrase et durcit, et l'élan des marteaux.
## Calculs à la main dans taches/09-cage.md.

const Cuivre := preload("res://sim/cuivre.gd")
const Ebauche := preload("res://sim/ebauche.gd")
const Cage := preload("res://sim/cage.gd")
const Paroi := preload("res://sim/paroi.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


## Lance ces marteaux, attend le choc, et rend les bilans.
func _coup(c: Cage, marteaux: Array) -> Array[Dictionary]:
	for m: int in marteaux:
		c.lancer(m)
	for i in 30:
		c.avancer(PAS_S)
		if not c.chocs.is_empty():
			break
	return c.prendre_chocs()


## Un anneau déjà aminci partout pareil.
func _mince(epaisseur_m: float, t_k: float) -> Ebauche:
	var e := Ebauche.new(t_k)
	var moitie := sqrt(e.epaisseur_m[0] / epaisseur_m)
	for i in Ebauche.NB:
		e.large_m[i] *= moitie
		e.long_m[i] *= moitie
		e._mesurer(i)
	return e


# 3 kg / (8960 x 2 pi x 0,065 x 0,17) = 4,8225 mm.
func test_cage_epaisseur_de_depart() -> bool:
	return _proche("Épaisseur (mm)", Ebauche.new().epaisseur_m[0] * 1e3, 4.8225, 0.0005)


# Élan : v² = 2 x 240 x 0,09 = 43,2. À deux, chacun donne 1/2 x 13 x 43,2 = 280,8 J.
# Seul, contre 30 kg qui reculent : masse réduite 13 x 30 / 43 = 9,07 kg, donc 195,9 J.
# Relancé à mi-course : la moitié de 280,8 J. Les tolérances couvrent le pas de calcul de 1/480 s.
func test_cage_elan() -> bool:
	var c := Cage.new()
	var b := _coup(c, [0, 2])
	var ok := _verifier("Deux marteaux, deux chocs", b.size() == 2)
	ok = _proche("À deux (J)", b[0].energie_j, 280.8, 10.0) and _proche("À deux (J)", b[1].energie_j, 280.8, 10.0) and ok
	ok = _proche("Seul (J)", _coup(Cage.new(), [1])[0].energie_j, 195.9, 7.0) and ok
	c = Cage.new()
	for m in [0, 2]:
		c.course_m[m] = 0.045
	return _proche("À mi-course (J)", _coup(c, [0, 2])[0].energie_j, 140.4, 12.0) and ok


func test_cage_quantite_de_mouvement() -> bool:
	var c := Cage.new()
	c.ebauche = Ebauche.new(400.0)
	c.vitesse_m_s[0] = 6.0
	c._choc(0, Cage.MARTEAU_KG * Cage.NOYAU_KG / (Cage.MARTEAU_KG + Cage.NOYAU_KG), true)
	var apres := Cage.MARTEAU_KG * c.vitesse_m_s[0] - Cage.NOYAU_KG * c.recul_m_s.dot(Cage.SENS[0])
	var ok := _proche("Quantité de mouvement (N.s)", apres, 78.0, 1e-3)
	# Énergie : 1/2 x 13 x 6² = 234 J, moins ce que le cuivre a pris.
	var reste := 0.5 * Cage.MARTEAU_KG * c.vitesse_m_s[0] ** 2 + 0.5 * Cage.NOYAU_KG * c.recul_m_s.length_squared()
	return _proche("Énergie (J)", reste + c.chocs[0].absorbe_j, 234.0, 1e-3) and ok


func test_cage_un_seul_marteau_decale() -> bool:
	var loin := [0.0, 0.0]
	for k in 2:
		var c := Cage.new()
		c.ebauche = Ebauche.new(1200.0)
		for m: int in [[3], [1, 3]][k]:
			c.lancer(m)
		for i in 30:
			c.avancer(PAS_S)
			loin[k] = maxf(loin[k], c.decalage_m.x)
	var ok := _verifier("Seul : %.1f mm de recul, vers la droite" % (loin[0] * 1e3), loin[0] > 0.01 and loin[0] < 0.06)
	return _proche("À deux (mm)", loin[1] * 1e3, 0.0, 1e-6) and ok


func test_cage_ne_cree_rien() -> bool:
	var c := Cage.new()
	c.ebauche = Ebauche.new(1150.0)
	var depart := c.ebauche.energie_j()
	for i in 40:
		c.angle_rad += 0.37
		c.aller(Ebauche.Milieu.FEU if i == 20 else Ebauche.Milieu.CAGE)
		_coup(c, [i % 4, (i + 2) % 4] if i % 3 else [i % 4])
		c.avancer(0.4)
	var e := c.ebauche
	var volume := 0.0
	for i in Ebauche.NB:
		volume += e.large_m[i] * e.long_m[i] * e.epaisseur_m[i]
	var ok := _proche("Masse (kg)", e.masse_totale_kg() + e.coule_kg, 3.0, 1e-9)
	ok = _proche("Volume (cm³)", volume * 1e6, 3.0 / 8960.0 * 1e6, 1e-6) and ok
	return _proche("Énergie (J)", e.energie_j() - depart, e.chaleur_j, 0.01) and ok


# À 1000 K, par m² : air 12 x 706,9 = 8,5 kW, rayonnement 39,4 kW, noyau 75 x 670 = 50,3 kW : 98,1 kW,
# pour 8960 x 0,0048225 x 420 = 18 148 J/K : 5,41 K/s.
func test_cage_refroidissement() -> bool:
	var e := Ebauche.new(1000.0)
	e.avancer(0.1)
	return _proche("Refroidissement (K/s)", (1000.0 - e.temperature_moyenne_k()) / 0.1, 5.41, 0.03)


# Le coup entre dans le cuivre ou revient au marteau : rien ne manque.
# Chaud, le cuivre s'écrase bien plus ; aminci à froid, il rend le coup.
func test_cage_chaud_et_froid() -> bool:
	var chaud := Ebauche.new(1240.0).frapper(0.0, 280.0)
	var froid := Ebauche.new(300.0).frapper(0.0, 280.0)
	var dur := _mince(0.0006, 300.0)
	var dernier := {}
	for i in 12:
		dernier = dur.frapper(0.0, 280.0)
	var ok := _proche("Absorbé + rendu (J)", chaud.absorbe_j + chaud.rebond_j, 280.0, 1e-9)
	ok = _verifier("Chaud %.3f, froid %.3f" % [chaud.ecrase, froid.ecrase], chaud.ecrase > 4.0 * froid.ecrase) and ok
	return _verifier("Mince et froid : %.0f J rendus" % dernier.rebond_j, dernier.rebond_j > 200.0) and ok


# Le sens des nervures : élargir, puis allonger. Écrasé de e, l'anneau gagne 0,7 e d'un côté, 0,3 e de l'autre.
func test_cage_sens_des_nervures() -> bool:
	var ok := true
	for part: float in [Ebauche.PART_LARGE, Ebauche.PART_LONG]:
		var e := Ebauche.new(1200.0)
		var avant := [e.large_m[0], e.long_m[0], e.epaisseur_m[0]]
		e.frapper(0.0, 280.0, part)
		var ecrase := log(avant[2] / e.epaisseur_m[0])
		ok = _proche("Largeur", log(e.large_m[0] / avant[0]) / ecrase, part, 1e-9) and ok
		ok = _proche("Longueur", log(e.long_m[0] / avant[1]) / ecrase, 1.0 - part, 1e-9) and ok
	return ok


# Martelé à froid il tient plus, puis il se fend et tient moins. Le feu rend la douceur, pas ce qui est fendu.
func test_cage_durcir_puis_fendre() -> bool:
	var e := _mince(0.0025, Ebauche.T_AIR_K)
	var depart := e.tenue_pa()
	var mieux := 0.0
	for i in 200:
		e.frapper(i * 0.55, 280.0, Ebauche.PART_LONG)
		mieux = maxf(mieux, e.tenue_pa())
		for k in Ebauche.NB:
			e.temperature_k[k] = Ebauche.T_AIR_K
	var ok := _verifier("De %.1f à %.1f bar, puis %.1f" % [depart / 1e5, mieux / 1e5, e.tenue_pa() / 1e5], mieux > 1.15 * depart and e.tenue_pa() < 0.8 * mieux)
	var fente := e.fente[0]
	e.avancer(12.0, Ebauche.Milieu.FEU)
	ok = _proche("Écroui après le feu", e.ecroui[0], 0.0, 0.01) and ok
	return _verifier("Fente gardée", fente > 0.0 and e.fente[0] == fente) and ok


func test_cage_scanner() -> bool:
	var c := Cage.new()
	c.ebauche = Ebauche.new(1240.0)
	for i in 30:
		c.angle_rad += 0.2
		_coup(c, [i % 2, i % 2 + 2])
		c.avancer(0.35)
	var e := c.ebauche
	var p := e.scanner()
	var ok := _proche("Rayon (m)", p.rayon_m, e.rayon_m(), 1e-12)
	ok = _proche("Longueur : la plus courte (m)", p.longueur_m, Array(e.long_m).min(), 1e-12) and ok
	ok = _proche("Point le plus mince (mm)", Array(p.epaisseur_m).min() * 1e3, Array(e.epaisseur_m).min() * 1e3, 1e-9) and ok
	ok = _verifier("Ce qui dépasse est coupé : %.3f kg sur 3" % p.masse_tole_kg, p.masse_tole_kg < 3.0 and p.masse_tole_kg > 2.0) and ok
	# Relue depuis le fichier de l'étagère, c'est la même pièce.
	p.id = "c1"
	var relue := PieceForgee.lire(JSON.parse_string(JSON.stringify(p.en_dict(), "", true, true)))
	return _proche("Relue (m)", relue.rayon_m, p.rayon_m, 1e-9) and ok


# Trop chauffé, il fond : ce qui manque à l'anneau est tombé.
func test_cage_fondre() -> bool:
	var e := Ebauche.new(1300.0)
	e.avancer(12.0, Ebauche.Milieu.FEU)
	var ok := _verifier("%.2f kg tombés" % e.coule_kg, e.coule_kg > 0.1 and e.epaisseur_m[0] < 0.0047)
	e.scanner()
	return _proche("Masse (kg)", e.masse_totale_kg() + e.coule_kg, 3.0, 1e-9) and ok
