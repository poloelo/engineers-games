extends RefCounted
## Les lois de la récolte : le coup d'outil, le tronc entaillé, la roche fissurée.

const Outil := preload("res://sim/outil.gd")
const Tronc := preload("res://sim/tronc.gd")
const Roche := preload("res://sim/roche.gd")
const Decoupe := preload("res://sim/decoupe.gd")
const Blocs := preload("res://monde/blocs.gd")
const Bloc := preload("res://monde/bloc.gd")


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


# 110 N sur 1,5 m : 165 J. Pioche de 2,6 kg : racine(2 x 165 / 2,6) = 11,2660 m/s, atteints en
# racine(2 x 1,5 x 2,6 / 110) = 0,26629 s.
func test_coup_d_outil() -> bool:
	var o := Outil.pioche()
	o.lever()
	for i in 1000:
		o.avancer(0.001)
	o.abattre()
	o.avancer(0.001)
	var n := 0
	while not o.avancer(0.001):
		n += 1
	var ok := _proche("Énergie d'un coup plein (J)", o.energie_j(), 165.0, 1e-6)
	ok = _proche("Vitesse de la tête (m/s)", o.vitesse_m_s, 11.2660, 1e-3) and ok
	return _proche("Durée de la frappe (s)", n * 0.001, 0.26629, 0.003) and ok


func _cylindre(r: float, long: float) -> Tronc:
	return Tronc.new(PackedVector2Array([Vector2(0.0, r), Vector2(long, r)]))


# 150 J / 7500 J/m² = 0,02 m² de bois tranché, sur pi x 0,2² = 0,125664 m².
func test_entaille() -> bool:
	var t := _cylindre(0.2, 3.0)
	var ok := _proche("Section entière (m²)", Tronc.aire_m2(t.section(1.0)), 0.125664, 1e-6)
	t.frapper(1.0, Vector2.RIGHT, 150.0)
	ok = _proche("Après un coup (m²)", Tronc.aire_m2(t.section(1.0)), 0.105664, 1e-5) and ok
	t.frapper(1.05, Vector2(0.95, 0.2).normalized(), 150.0)
	ok = _proche("Un deuxième au même endroit creuse la même entaille", t.entailles.size(), 1, 0.0) and ok
	t.frapper(1.0, Vector2.LEFT, 150.0)
	return _proche("De l'autre côté, c'en est une autre", t.entailles.size(), 2, 0.0) and ok


# Demi-disque de rayon 0,2 : centre à 4R/3pi = 0,0848826 m, moment R^4 (pi/8 - 8/9pi) = 1,75611e-4 m4.
# 1000 N et 100 N.m : 1000 / 0,0628319 + 100 x 0,0848826 / 1,75611e-4 = 64 251 Pa, soit 0,0053543 de 12 MPa.
func test_bois_entame() -> bool:
	var poly := Tronc.couper(_cylindre(0.2, 3.0).section(1.0), Vector2.RIGHT, 0.0)
	var ok := _proche("Centre du demi-disque (m)", Tronc.centre(poly).x, -0.0848826, 2e-4)
	ok = _proche("Moment (m4)", Tronc.moments_m4(poly).x, 1.75611e-4, 1.5e-6) and ok
	return _proche("Part de la résistance", Tronc.effort(poly, 1000.0, Vector2(100.0, 0.0)), 0.0053543, 5e-5) and ok


# Cylindre de 3 m : 0,125664 x 400 = 50,2655 kg/m. Au milieu, w L² / 8 = 493,104 x 9 / 8 = 554,74 N.m.
# Coupé au tiers, les deux bouts font 50,2655 et 100,531 kg.
func test_tronc_couche() -> bool:
	var t := _cylindre(0.2, 3.0)
	var ok := _proche("Moment au milieu (N.m)", t.moment_couche_nm(1.5), 554.74, 0.01)
	var bouts := t.separer(1.0)
	ok = _proche("Premier bout (kg)", bouts[0].masse(0.0, 1.0).w, 50.2655, 1e-3) and ok
	return _proche("Deuxième bout (kg)", bouts[1].masse(1.0, 3.0).w, 100.531, 1e-3) and ok


# Une boîte de 2 x 2 x 2 coupée en deux par deux germes : 4 m³ chacune, un joint de 4 m².
func test_decoupe() -> bool:
	var c := Decoupe.decouper(Vector3.ONE, [], PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0)]))
	var ok := _proche("Une moitié (m³)", Decoupe.volume(c[0]).w, 4.0, 1e-5)
	ok = _proche("Son centre (m)", Decoupe.volume(c[0]).x, -0.5, 1e-5) and ok
	var joint: Dictionary = c[0].filter(func(f: Dictionary) -> bool: return f.voisin == 1)[0]
	return _proche("Le joint (m²)", Decoupe.aire_m2(joint.points), 4.0, 1e-5) and ok


func _deux_cubes() -> Roche:
	var m: Array[Dictionary] = []
	for i in 2:
		m.append({"centre": Vector3(i * 0.1, 0, 0), "volume_m3": 0.001, "matiere": i, "points": PackedVector3Array()})
	var pts := PackedVector3Array([Vector3(0.05, -0.05, -0.05), Vector3(0.05, 0.05, -0.05), Vector3(0.05, 0.05, 0.05), Vector3(0.05, -0.05, 0.05)])
	var j: Array[Dictionary] = [{"a": 0, "b": 1, "aire": 0.01, "centre": Vector3(0.05, 0, 0), "normale": Vector3.RIGHT, "points": pts, "solidite_j": 1.9, "fissure": true, "voisins": []}]
	return Roche.nouveau(m, j)


# Joint de 0,01 m² à 190 J/m² : 1,9 J. Pointe dessus, il reçoit 1 / (1 + 0,5) de l'énergie : 2 J en donnent 1,33333.
# À 4,5 cm : e^-1 / (e^-1 + 0,5) = 0,423883.
# Un cube de 1 litre : 2,5 kg de pierre, 4,5 kg de cuivre.
func test_roche() -> bool:
	var r := _deux_cubes()
	var ok := _proche("Masse (kg)", r.masse_kg(), 7.0, 1e-9)
	r.frapper(Vector3(0.05, 0, 0), 2.0)
	ok = _proche("Reçu, pointe sur la fente (J)", r.recu_j[0], 1.33333, 1e-5) and ok
	ok = _proche("Encore d'un seul tenant", r.groupes().size(), 1, 0.0) and ok
	r.frapper(Vector3(0.05, 0, 0), 2.0)
	ok = _proche("En deux morceaux", r.groupes().size(), 2, 0.0) and ok
	var loin := _deux_cubes()
	loin.frapper(Vector3(0.095, 0, 0), 2.0)
	return _proche("Reçu, à 4,5 cm de la fente (J)", loin.recu_j[0], 0.847766, 1e-5) and ok


# Dans une fente ouverte, la pointe fait coin : 2 J x 1 / 1,5 x 0,85 = 1,13333 J vont au joint suivant.
# Dans une grosse masse, 100 J s'écrasent sous la pointe : (165 - 100) / 1,5 = 43,3333 J. Un coup de 100 J n'ouvre rien.
func test_coin_et_masse() -> bool:
	var r := _deux_cubes()
	r.joints.append(r.joints[0].duplicate())
	r.joints[1].merge({"solidite_j": 10.0, "centre": Vector3(0.05, 1, 0), "points": PackedVector3Array([Vector3(0.05, 1, 0), Vector3(0.05, 1.1, 0), Vector3(0.05, 1.1, 0.1)])}, true)
	r.joints[0].voisins = [1]
	r.recu_j = PackedFloat64Array([1.9, 0.0])
	r.frapper(Vector3(0.05, 0, 0), 2.0)
	var ok := _proche("Au fond de la fente ouverte (J)", r.recu_j[1], 1.13333, 1e-5)
	var gros := _deux_cubes()
	gros.joints[0].solidite_j = 1000.0
	gros.ecrase_j = Roche.ECRASE_MASSE_J
	gros.frapper(Vector3(0.05, 0, 0), 100.0)
	ok = _proche("Trop faible, rien ne s'ouvre (J)", gros.recu_j[0], 0.0, 0.0) and ok
	gros.frapper(Vector3(0.05, 0, 0), 165.0)
	return _proche("Un coup de pioche dans la masse (J)", gros.recu_j[0], 43.3333, 1e-4) and ok


## Un gros morceau détaché se recoupe en petits, sans rien perdre. Un petit ne se recoupe plus.
func test_recoupe() -> bool:
	var ok := true
	for k in range(Blocs.NB, Blocs.TOUS):
		var r := Blocs.neuf(k)
		ok = ok and r.au_sol() and r.groupes().size() == 1 and r.masses_kg()[1] > 100.0
		for i: int in [3, 60, 90]:
			var q := Blocs.recoupe(k, i) if i < r.morceaux.size() else -1
			if q < 0:
				continue
			var fils := Blocs.neuf(q)
			ok = _proche("Morceau %d du gros rocher %d (kg)" % [i, k], fils.masse_kg(), r.extraire([i]).masse_kg(), 1e-6) and ok
			ok = ok and fils.groupes().size() == 1 and Blocs.recoupe(q, 0) == -1
	return ok


## Une toupie entame un morceau : il perd ce qu'elle arrache, le reste du bloc ne bouge pas, et la partie le garde.
## La coupe se cherche en neuf moitiés : à 1/512 de l'épaisseur près. Le morceau fait moins de deux fois sa moyenne au plus large.
func test_ronger() -> bool:
	var ok := true
	for k: int in [0, Blocs.NB, Blocs.PAROI]:
		var r := Blocs.neuf(k)
		var i := 3
		var entier: float = r.morceau(i).volume_m3
		var avant := r.masse_kg()
		var sens := Vector3(0.6, -0.48, 0.64)
		var kg := 0.0
		for n in 3:
			var parti := r.ronger(i, sens, 0.1 * entier)
			ok = _proche("Bloc %d, volume arraché (m3)" % k, parti, 0.1 * entier, 0.008 * entier) and ok
			kg += parti * Roche.MASSE_VOLUMIQUE_KG_M3[r.morceau(i).matiere]
		ok = _proche("Bloc %d, masse (kg)" % k, r.masse_kg() + kg, avant, 1e-6 * avant) and ok
		var b := Bloc.creer(r, k, true, Color.WHITE)
		var relu: Bloc = Bloc.lire(JSON.parse_string(JSON.stringify(b.etat())))
		ok = _proche("Bloc %d relu (kg)" % k, relu.sim.masse_kg(), r.masse_kg(), 1e-6 * avant) and ok
		ok = _proche("Son morceau, au même endroit (m)", relu.sim.morceau(i).centre.distance_to(r.morceau(i).centre), 0.0, 1e-3) and ok
		for n: Bloc in [b, relu]:
			n._dessin.free()
			n.free()
		var tours := 0
		while i in r.presents and tours < 20:
			r.ronger(i, sens, 0.1 * entier)
			tours += 1
		ok = ok and tours in [6, 7]  # il restait sept dixièmes, et le dernier part en miettes
	# Détaché, entamé puis recoupé : la même masse, et aucun bout au-delà de la taille.
	var gros := Blocs.neuf(Blocs.NB)
	var la := 0
	while Blocs.recoupe(Blocs.NB, la) < 0:
		la += 1
	var seul: Roche = gros.extraire([la])
	seul.ronger(la, Vector3.RIGHT, 0.3 * seul.morceau(la).volume_m3)
	var d := Bloc.creer(seul, Blocs.NB, false, Color.WHITE)
	var masse := seul.masse_kg()
	var bord := INF
	for p: Vector3 in seul.morceau(la).points:
		bord = minf(bord, p.x)
	d.recouper()
	ok = _proche("Entamé puis recoupé (kg)", d.sim.masse_kg(), masse, 1e-6 * masse) and ok
	for i: int in d.sim.presents:
		for p: Vector3 in d.sim.morceau(i).points:
			ok = ok and p.x > bord - 0.002
	d.free()
	return ok


## Tous les modèles de blocs : aucune matière perdue à la découpe, et aucun coup ne donne plus qu'il n'a.
func test_blocs() -> bool:
	var ok := true
	for k in Blocs.NB:
		var r := Blocs.neuf(k)
		ok = ok and r.au_sol() and r.groupes().size() == 1 and (r.masses_kg()[1] > 20.0) == Blocs.est_filon(k)
		var donne := 0.0
		var h := RandomNumberGenerator.new()
		h.seed = k
		for i in 40:
			var avant := 0.0
			for e in r.recu_j:
				avant += e
			r.frapper(Vector3(h.randf_range(-0.5, 0.5), h.randf_range(0.0, 0.8), h.randf_range(-0.5, 0.5)), 165.0)
			var apres := 0.0
			for e in r.recu_j:
				apres += e
			donne = maxf(donne, apres - avant)
		ok = ok and donne <= 165.0
		var total := 0.0
		for g in r.groupes():
			total += r.extraire(g).masse_kg()
		ok = _proche("Bloc %d en miettes (kg)" % k, total, Blocs.neuf(k).masse_kg(), 1e-6) and ok
	return ok
