extends "res://tests/test_bleu_souris.gd"
## Les mêmes gestes, la feuille vue de biais. Et ce qui n'existe qu'en volume : tourner autour, reculer une pièce.


func _init() -> void:
	_en_volume = true


func _molette(cran: float) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if cran > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	e.position = _bleu.souris_px
	_vue.push_input(e, true)
	_image()


func _droit(ou_px: Vector2, appuye: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = appuye
	e.position = ou_px
	_vue.push_input(e, true)
	_image()


func test_regard(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var r := _bleu.regard
	var pire := 0.0
	for lacet: float in [-1.0, 0.0, 0.8]:
		r.lacet_rad = lacet
		for p: Vector3 in [Vector3(0.3, -0.4, 0.2), Vector3(-1.0, 0.6, -0.5)]:
			pire = maxf(pire, r.sur(r.projeter(p), p.z).distance_to(Vector2(p.x, p.y)))
	var ok := _verifier("un point, son pixel, le même point : %.5f m" % pire, pire < 1e-4)
	# À la main : de face, à 2 m, un écran de 600 px ouvert de 0,6 rad. Focale 300 / tan(0,3) = 969,8 px ; 0,5 m fait 242,5 px.
	r.cadre = Rect2(0.0, 0.0, 800.0, 600.0)
	r.cible = Vector3.ZERO
	r.lacet_rad = 0.0
	r.tangage_rad = 0.0
	r.loin_m = 2.0
	ok = _verifier("0,5 m à 2 m", r.projeter(Vector3(0.5, 0.0, 0.0)).distance_to(Vector2(642.5, 300.0)) < 0.1) and ok
	r.recentrer()
	_image()
	var lacet := r.lacet_rad
	var cible := r.cible
	_tirer(Vector2(900.0, 560.0), Vector2(960.0, 560.0))
	ok = _verifier("tirer dans le vide fait tourner", absf(r.lacet_rad - lacet + 0.36) < 0.01 and r.cible == cible) and ok
	_droit(Vector2(900.0, 560.0), true)
	_bouger(Vector2(860.0, 540.0))
	_droit(Vector2(860.0, 540.0), false)
	ok = _verifier("le clic droit tiré glisse la vue", r.cible.distance_to(cible) > 0.05) and ok
	return _fermer() and ok


func test_profondeur_a_la_souris(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var p := _bleu.plan
	var grande := _poser("engrenage", Vector2(0.0, 0.0))
	# Tenue, la molette la recule de trois rangs.
	_bouger(_px(Vector2.ZERO, -0.05))
	_bouton(_px(Vector2.ZERO, -0.05), true)
	for i in 3:
		_molette(1.0)
	_bouton(_bleu.souris_px, false)
	var ok := _verifier("la molette recule la pièce tenue : rang %d" % p.pieces[grande].rang, p.pieces[grande].rang == -3)
	ok = _verifier("elle n'a pas bougé sur la feuille", Pieces.position(p.pieces[grande]).length() < 0.02) and ok
	_bleu.annuler()
	_image()
	ok = _verifier("annuler la ramène d'un coup", p.pieces[grande].rang == 0) and ok
	p.enfoncer(grande, -3)
	_image()
	# Posée contre ses dents, une autre roue se met en face.
	_bleu.rang = 2
	var ecart := 2.0 * Pieces.rayon_m(p.pieces[grande])
	var centre := Pieces.position(p.pieces[grande])
	var petite := _poser_en("engrenage", centre + Vector2(ecart + 0.005, 0.0), -3 * Pieces.RANG_M)
	ok = _verifier("les dents se mettent en face : rang %d" % p.pieces[petite].rang, Pieces.s_engrenent(p.pieces[grande], p.pieces[petite])) and ok
	# Enfilée sur le même axe, elle prend la place libre d'à côté.
	var poulie := _poser_en("poulie", centre, -3 * Pieces.RANG_M)
	ok = _verifier("sur le même axe", Pieces.position(p.pieces[poulie]) == centre and p.pieces[poulie].rang != -3) and ok
	# Une courroie met les deux poulies face à face.
	var autre := _poser_en("poulie", Vector2(-0.5, 0.3), 5 * Pieces.RANG_M)
	p.enfoncer(autre, 5)
	_image()
	_relier(poulie, "gorge", autre, "gorge")
	ok = _verifier("la courroie tourne droit", Pieces.meme_rang(p.pieces[poulie], p.pieces[autre]) and p.liens.size() == 1) and ok
	# Un clic droit sans bouger retire toujours.
	var nb := p.pieces.size()
	var ici := _px(Pieces.position(p.pieces[autre]) + Vector2(0.0, 0.04), Pieces.profondeur_m(p.pieces[autre]) - 0.04)
	_bouger(ici)
	_droit(ici, true)
	_droit(ici, false)
	ok = _verifier("le clic droit retire", p.pieces.size() == nb - 1) and ok
	return _fermer() and ok


func _poser_en(type: String, ici: Vector2, z_m: float) -> String:
	_tirer(_bleu.case_de(type).get_center(), _px(ici, z_m))
	return _bleu.plan.pieces.keys()[-1]


func test_le_foyer_suit_sa_chaudiere(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_bleu.poser_modele("moteur")
	_image()
	var p := _bleu.plan
	var id: String = p.pieces.keys().filter(func(i: String) -> bool: return p.pieces[i].type == "chaudiere")[0]
	_bleu.choisis.assign([id])
	_bleu._enfoncer(-4)
	_image()
	var foyer: String = p.pieces.keys().filter(func(i: String) -> bool: return p.pieces[i].type == "foyer")[0]
	var ok := _verifier("le foyer recule avec elle", p.pieces[id].rang == -4 and p.pieces[foyer].rang == -4)
	ok = _verifier("et la chauffe toujours", _bleu.mecanisme.foyers[foyer].chaudiere == id) and ok
	return _fermer() and ok


## Une fenêtre plus petite que la bande des pièces : la vue garde une taille, et rien ne se bloque.
func test_petite_fenetre(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_vue.size = Vector2i(64, 64)
	_image()
	var ok := _verifier("la vue garde une taille", _bleu.regard.cadre.size.x > 0.0 and _bleu.regard.cadre.size.y > 0.0)
	return _fermer() and ok


func test_banc_d_essai(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	var essai := preload("res://monde/essai.gd").new()
	essai.lancer(_bleu.modele("moteur"))
	OS.delay_msec(300)
	essai.arreter()  # en pleine mesure : il rend la main
	var ok := _verifier("arrêté en route, rien n'est montré", essai.cartes().is_empty())
	essai.lancer(_bleu.modele("roue_a_eau"))
	for i in 100:
		OS.delay_msec(20)
		if essai.avancement()[0] == "":
			break
	essai.arreter()
	ok = _verifier("sans feu, il le dit", essai.cartes().has("plaine") and essai.cartes().plaine.defaut == "sans_moteur") and ok
	return _fermer() and ok
