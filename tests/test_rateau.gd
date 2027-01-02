extends RefCounted
## Le râteau, comparé à la main. Calculs dans taches/15-rateau.md.

const Rateau := preload("res://sim/rateau.gd")
const Roulage := preload("res://sim/roulage.gd")
const Poids := preload("res://sim/poids.gd")
const Plan := preload("res://sim/plan.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")
const Exemples := preload("res://sim/exemples.gd")


func _proche(nom: String, vu: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(vu - attendu) <= tolerance
	print("%s %s : %.5f, attendu %.5f" % ["ok    " if ok else "ECART ", nom, vu, attendu])
	return ok


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


## 9,216 kg de poutre, 1,843 kg de dents, 3,6 kg de bras au mètre : 14,659 kg. Le sol en porte 12,859.
## À 9,81 m/s² et 0,8 : il retient 100,92 N.
func test_poids_et_griffe() -> bool:
	var ok := _proche("Un râteau d'un mètre de bras (kg)", Rateau.masse_kg(1.0), 14.6592, 1e-4)
	ok = _proche("Ce que le sol en porte (kg)", Rateau.pose_kg(1.0), 12.8592, 1e-4) and ok
	ok = _proche("Ce qui le retient (N)", Rateau.griffe_n(12.8592 * 9.81, 2.0, 300.0, 1.0 / 60.0), 100.919, 0.01) and ok
	# Presque arrêté : 0,5 x 300 x 0,001 x 60 = 9 N, pas de quoi le faire reculer.
	return _proche("Presque arrêté (N)", Rateau.griffe_n(12.8592 * 9.81, 0.001, 300.0, 1.0 / 60.0), 9.0, 1e-6) and ok


## L'axe des bras à 38 cm du sol, des dents de 32 cm : baissé, asin(-0,06) ; levé de 50 cm, asin(0,44).
func test_angle() -> bool:
	var ok := _proche("Baissé (rad)", Rateau.angle_rad(0.38, 1.0, 1.0), -0.060036, 1e-5)
	return _proche("Levé (rad)", Rateau.angle_rad(0.38, 1.0, 0.0), 0.455599, 1e-5) and ok


func test_devant_ou_derriere() -> bool:
	var plan := Plan.new()
	plan.poser("roue", -0.5, 0.0)
	plan.poser("roue", 0.5, 0.0)
	var gauche := plan.poser("rateau", -0.4, 0.0)
	var droite := plan.poser("rateau", 0.4, 0.0)
	var ok := _dire("Près de la roue de gauche, il va à gauche", Roulage.cote(plan, plan.pieces[gauche]) == -1.0, Roulage.cote(plan, plan.pieces[gauche]))
	return _dire("Près de celle de droite, à droite", Roulage.cote(plan, plan.pieces[droite]) == 1.0, Roulage.cote(plan, plan.pieces[droite])) and ok


func _constats(plan: Plan, id: String) -> Array:
	return Diagnostic.lire(plan, Mecanisme.new(plan)).filter(func(c: Dictionary) -> bool: return c.id == id).map(func(c: Dictionary) -> String: return c.code)


func test_conseils() -> bool:
	var plan := Plan.new()
	var r := plan.poser("rateau", 0.4, 0.0, {"bras_m": 1.0})
	var ok := _dire("Sans roues", _constats(plan, r) == ["rateau_sans_roues"], _constats(plan, r))
	plan.poser("roue", -0.5, 0.0)
	plan.poser("roue", 0.5, 0.0)
	ok = _dire("Bien posé, rien à redire", _constats(plan, r).is_empty(), _constats(plan, r)) and ok
	plan.regler(r, "bras_m", 0.5)
	plan.deplacer(r, 0.1, 0.0)
	ok = _dire("Trop court", _constats(plan, r) == ["rateau_court"], _constats(plan, r)) and ok
	plan.deplacer(r, 0.4, 1.0)
	return _dire("Trop haut", _constats(plan, r) == ["rateau_haut"], _constats(plan, r)) and ok


## La manette du modèle le baisse, et il sort du monde bleu avec la machine.
func test_modele() -> bool:
	var plan := Exemples.tracteur_a_rateau()
	var graves := Diagnostic.lire(plan, Mecanisme.new(plan)).filter(func(c: Dictionary) -> bool: return c.grave and not c.code in ["embrayage_ouvert"])
	var ok := _dire("Rien ne manque", graves.is_empty(), graves)
	var m := MachinePosee.new(plan)
	var id: String = m.plan.pieces.keys().filter(func(i: String) -> bool: return m.plan.pieces[i].type == "rateau")[0]
	ok = _dire("Dehors, il est levé", m.mecanisme.leviers[id].valeur == 0.0, m.mecanisme.leviers[id].valeur) and ok
	m.basculer(m.mecanisme.leviers[id].manettes[0])
	for i in 120:
		m.avancer(1.0 / 60.0)
	ok = _dire("Sa manette le baisse", m.mecanisme.leviers[id].valeur == 1.0, m.mecanisme.leviers[id].valeur) and ok
	return _proche("Il pèse dans la machine (kg)", Poids.masse_kg(plan) - Poids.masse_kg(Exemples.chariot_a_vapeur()), 14.6592 + 0.5, 1e-3) and ok
