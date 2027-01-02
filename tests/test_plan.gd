extends RefCounted
## Le plan : des données qu'on change, annule, refait, sauvegarde et recharge.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Exemples := preload("res://sim/exemples.gd")


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


## Une action au hasard. Presque toutes changent quelque chose.
static func action_au_hasard(plan: Plan, h: RandomNumberGenerator) -> void:
	var ids := plan.pieces.keys()
	var types := Pieces.REGLAGES.keys()
	var choix := h.randi_range(0, 9)
	if ids.size() < 3 or choix < 2:
		plan.poser(types[h.randi() % types.size()], h.randf_range(-2.0, 2.0), h.randf_range(-1.3, 1.3))
		return
	var id: String = ids[h.randi() % ids.size()]
	match choix:
		2, 3, 4, 5:
			for essai in 60:
				var a: String = ids[h.randi() % ids.size()]
				var b: String = ids[h.randi() % ids.size()]
				var ports_a: Array = Pieces.ATTACHES.get(plan.pieces[a].type, {}).keys()
				var ports_b: Array = Pieces.ATTACHES.get(plan.pieces[b].type, {}).keys()
				if not ports_a or not ports_b:
					continue
				if h.randf() < 0.02 and plan.ouvrir_tuyau(a, ports_a[0], h.randf(), h.randf()):
					return
				if plan.relier(a, ports_a[h.randi() % ports_a.size()], b, ports_b[h.randi() % ports_b.size()]):
					return
		6, 7:
			var noms: Array = Pieces.REGLAGES[plan.pieces[id].type].keys()
			if noms and choix == 7:
				var bornes: Array = Pieces.REGLAGES[plan.pieces[id].type][noms[0]]
				plan.regler(id, noms[0], h.randf_range(bornes[1], bornes[2]))
			else:
				plan.deplacer(id, h.randf_range(-2.0, 2.0), h.randf_range(-1.3, 1.3))
		8:
			plan.retirer(id)
		9:
			if plan.liens:
				plan.retirer(plan.liens.keys()[h.randi() % plan.liens.size()])


func test_mille_actions_puis_tout_annuler() -> bool:
	var plan := Exemples.avec_pompe()
	plan = Plan.lire(plan.en_texte())  # le même, sans son passé
	var depart := plan.en_texte()
	var h := RandomNumberGenerator.new()
	h.seed = 1000
	for i in 1000:
		action_au_hasard(plan, h)
		if i % 50 == 0:
			plan.annuler()
			plan.refaire()
	var fin := plan.en_texte()
	var nb := 0
	while plan.annuler():
		nb += 1
	var ok := _verifier("%d actions annulées : plan de départ retrouvé" % nb, plan.en_texte() == depart and nb > 800)
	while plan.refaire():
		pass
	return _verifier("Tout refait : plan final retrouvé", plan.en_texte() == fin) and ok


func test_plan_recharge_identique() -> bool:
	var plan := Exemples.avec_treuil(123.456789)
	var h := RandomNumberGenerator.new()
	h.seed = 7
	for i in 300:
		action_au_hasard(plan, h)
	var relu := Plan.lire(plan.en_texte())
	return _verifier("%d pièces, %d liens relus" % [relu.pieces.size(), relu.liens.size()],
			relu.pieces == plan.pieces and relu.liens == plan.liens and plan.liens.size() > 5)


func test_plan_abime_ne_casse_rien() -> bool:
	var ok := true
	for texte: String in ["", "[]", "{", "{\"pieces\": 3}", "{\"pieces\": {\"1\": {\"type\": \"soucoupe\", \"x\": 0, \"y\": 0}}}",
			"{\"pieces\": {\"1\": {\"type\": \"volant\", \"x\": 0}}, \"liens\": {\"2\": {\"de\": \"9\", \"port_de\": \"a\", \"vers\": \"\", \"port_vers\": \"\"}}}"]:
		ok = Plan.lire(texte).pieces.is_empty() and Plan.lire(texte).liens.is_empty() and ok
	var plan := Plan.lire("{\"pieces\": {\"1\": {\"type\": \"volant\", \"x\": 0, \"y\": 0, \"rayon_m\": 1e9}}}")
	return _verifier("Réglage impossible ramené au maximum", plan.pieces["1"].rayon_m == 0.42) and ok


# Tirer une pièce la change cent fois, mais un seul Ctrl+Z la ramène.
func test_un_geste_s_annule_d_un_coup() -> bool:
	var plan := Plan.new()
	var id := plan.poser("volant", 0.0, 0.0)
	plan.commencer_geste()
	for i in 100:
		plan.deplacer(id, 0.01 * i, 0.0)
	plan.finir_geste()
	plan.annuler()
	return _verifier("Volant revenu en 0", plan.pieces[id].x == 0.0)


# Une bielle ne pousse qu'une manivelle : la nouvelle remplace l'ancienne.
func test_liens_compatibles() -> bool:
	var plan := Plan.new()
	var c := plan.poser("cylindre", -1.0, 0.0)
	var a := plan.poser("manivelle", 0.0, 0.0)
	var b := plan.poser("manivelle", 0.0, 0.5)
	plan.relier(c, "tige", a, "maneton")
	plan.relier(c, "tige", b, "maneton")
	return (_verifier("Un seul lien, le dernier", plan.liens.size() == 1 and plan.liens.values()[0].vers == b)
			and _verifier("Vapeur sur une manivelle : refusé", plan.relier(c, "lumiere", a, "maneton") == ""))


## Une pièce a un rang dans la profondeur. Un plan d'avant n'en a pas : tout y est sur la même feuille.
func test_profondeur() -> bool:
	var plan := Plan.new()
	var a := plan.poser("poulie", 0.0, 0.0, {"rang": -3})
	plan.enfoncer(a, 99)
	var ok := _verifier("le rang s'arrête au bord", plan.pieces[a].rang == Pieces.RANG_MAX)
	plan.annuler()
	ok = _verifier("annuler le rend", plan.pieces[a].rang == -3) and ok
	ok = _verifier("il se garde", Plan.lire(plan.en_texte()).pieces == plan.pieces) and ok
	var ancien: Plan = Plan.lire('{"pieces": {"1": {"type": "poulie", "x": 0.0, "y": 0.0, "rayon_m": 0.08}}, "liens": {}}')
	ok = _verifier("un vieux plan est à plat", ancien.pieces["1"].rang == 0) and ok
	# À la main : 3 rangs de 5 cm.
	return _verifier("0,15 m derrière", is_equal_approx(Pieces.profondeur_m(plan.pieces[a]), -0.15)) and ok
