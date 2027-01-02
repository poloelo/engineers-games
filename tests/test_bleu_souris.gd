extends RefCounted
## Construire à la souris dans le monde bleu, depuis une feuille vide, comme un joueur : la machine doit tourner à la fin.
## La fenêtre des tests est minuscule : le monde bleu est mis dans une vue de 1152 x 648, la taille par défaut du jeu.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Pieces := preload("res://sim/pieces.gd")

const PAS_S := 1.0 / 60.0

var _vue := SubViewport.new()
var _bleu := MondeBleu.new()
var _en_volume := false  # vrai dans test_bleu_volume.gd : les mêmes gestes, la feuille vue de biais


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


func _ouvrir(arbre: SceneTree) -> void:
	_vue.size = Vector2i(1152, 648)
	arbre.root.add_child(_vue)
	_bleu.fichier = "user://test_souris.json"
	_bleu.plan = MondeBleu.Plan.new()
	_bleu.remettre_a_zero()
	_vue.add_child(_bleu)
	await arbre.process_frame
	_bleu.visible = true
	_bleu.en_volume = _en_volume
	# Le temps avance à la main, sans attendre l'horloge.
	_bleu.set_process(false)


func _fermer() -> bool:
	_vue.free()
	return true


func _image() -> void:
	_bleu._physics_process(PAS_S)
	_bleu.ralenti = 1.0
	_bleu._process(PAS_S)


func _bouger(ou_px: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = ou_px
	_vue.push_input(e, true)
	_image()


func _bouton(ou_px: Vector2, appuye: bool, avec_maj := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = appuye
	e.position = ou_px
	e.shift_pressed = avec_maj
	_vue.push_input(e, true)
	_image()


func _tirer(de_px: Vector2, vers_px: Vector2) -> void:
	_bouger(de_px)
	_bouton(de_px, true)
	for i in 5:
		_bouger(de_px.lerp(vers_px, (i + 1) / 5.0))
	_bouton(vers_px, false)


func _px(ici: Vector2, z_m := 0.0) -> Vector2:
	return _bleu.toile(ici, z_m) if _en_volume else _bleu.transform * ici


## Prend une pièce dans la bande et la lâche là. Renvoie son nom.
func _poser(type: String, ici: Vector2) -> String:
	_tirer(_bleu.case_de(type).get_center(), _px(ici))
	return _bleu.plan.pieces.keys()[-1]


func _relier(de: String, port_de: String, vers: String, port_vers: String) -> void:
	_tirer(_px(_bleu.place_attache(de, port_de), _bleu.z_attache_m(de, port_de)), _px(_bleu.place_attache(vers, port_vers), _bleu.z_attache_m(vers, port_vers)))


func _nb(type: String) -> int:
	return _bleu.plan.pieces.values().filter(func(p: Dictionary) -> bool: return p.type == type).size()


## Attend la pression, puis fait tourner la roue à la main là où la flèche le montre, et la lâche.
func _lancer() -> float:
	for i in 60 * 120:
		_image()
		if _bleu.elan:
			break
	if _bleu.elan.is_empty():
		return 0.0
	var id: String = _bleu.elan.id
	var sens: float = _bleu.elan.sens
	var centre := Pieces.position(_bleu.plan.pieces[id])
	var r := 0.7 * Pieces.rayon_m(_bleu.plan.pieces[id])
	var angle := 0.4
	var z: float = _bleu.z_poignee_m(id)
	_bouger(_px(centre + Vector2.from_angle(angle) * r, z))
	_bouton(_px(centre + Vector2.from_angle(angle) * r, z), true)
	for i in 90:
		angle += sens * 8.0 * PAS_S
		_bouger(_px(centre + Vector2.from_angle(angle) * r, z))
	_bouton(_px(centre + Vector2.from_angle(angle) * r, z), false)
	for i in 60 * 12:
		_image()
	return sens * _bleu.mecanisme.axes.vitesse_rad_s[_bleu.mecanisme.axe_de[id]]


## Suit le modèle étape par étape, sans jamais viser mieux qu'à 15 pixels.
func _suivre(nom: String) -> bool:
	_bleu.calquer(nom)
	_image()
	var etapes := 0
	while not _bleu.calque_fini() and etapes < 60:
		etapes += 1
		var s := _bleu.suite
		if s.has("piece"):
			var modele: Dictionary = _bleu.calque.pieces[s.piece]
			_tirer(_bleu.case_de(modele.type).get_center(), _px(Pieces.position(modele), Pieces.profondeur_m(modele)) + Vector2(11.0, -10.0))
		else:
			_relier(s.de, s.port_de, s.vers, s.port_vers)
		_image()
	return _verifier("%s : calqué en %d gestes, dernier en attente %s" % [nom, etapes, _bleu.suite], _bleu.calque_fini())


func test_calquer_la_machine_a_vapeur(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	var ok := _suivre("moteur")
	var vitesse := _lancer()
	ok = _verifier("la machine calquée tourne toute seule : %.1f rad/s" % vitesse, vitesse > 10.0) and ok
	return _fermer() and ok


func test_calquer_les_autres(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	var ok := true
	for nom: String in MondeBleu.MODELES:
		if nom != "moteur":
			ok = _suivre(nom) and ok
	return _fermer() and ok


## À main levée, avec les réglages de départ de chaque pièce.
func test_machine_a_main_levee(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var chaudiere := _poser("chaudiere", Vector2(-0.85, 0.45))
	var foyer := _poser("foyer", Vector2(-0.83, 0.26))
	var charbon := _poser("trou_charbon", Vector2(-1.35, 0.25))
	var fumee := _poser("trou_fumee", Vector2(-0.3, 0.7))
	var manivelle := _poser("manivelle", Vector2(0.15, -0.3))
	var cylindre := _poser("cylindre", Vector2(-0.6, -0.3))
	_poser("volant", Vector2(0.16, -0.31))
	var excentrique := _poser("excentrique", Vector2(0.14, -0.29))
	_relier(cylindre, "tige", manivelle, "maneton")
	var tiroir := _poser("tiroir", Pieces.attache(_bleu.plan, cylindre, "lumiere") + Vector2(0.01, 0.03))
	_relier(excentrique, "maneton", tiroir, "tige")
	_relier(chaudiere, "vapeur", tiroir, "admission")
	_relier(charbon, "charbon", foyer, "charbon")
	_relier(foyer, "fumee", fumee, "fumee")
	_image()
	var graves := _bleu.constats.filter(func(c: Dictionary) -> bool: return c.grave).map(func(c: Dictionary) -> String: return c.code)
	var ok := _verifier("rien ne manque : %s" % [graves], graves.is_empty())
	var vitesse := _lancer()
	ok = _verifier("elle tourne toute seule : %.1f rad/s" % vitesse, vitesse > 10.0) and ok
	return _fermer() and ok


func test_choix_copie_annuler(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var volant := _poser("volant", Vector2(0.0, 0.0))
	_poser("manivelle", Vector2(0.01, 0.01))
	var de := _px(Vector2(-0.45, 0.45))
	var a := _px(Vector2(0.45, -0.45))
	_bouger(de)
	_bouton(de, true, true)
	_bouger(a)
	_bouton(a, false)
	var ok := _verifier("Maj et un cadre choisissent les deux pièces", _bleu.choisis.size() == 2)
	_bleu.copier()
	_image()
	ok = _verifier("copier donne quatre pièces", _bleu.plan.pieces.size() == 4) and ok
	_bleu.annuler()
	_image()
	ok = _verifier("annuler enlève toute la copie", _bleu.plan.pieces.size() == 2) and ok
	_bleu.refaire()
	_image()
	ok = _verifier("refaire la remet", _bleu.plan.pieces.size() == 4) and ok
	_bleu.calquer("moteur")
	_image()
	_bleu.annuler()
	_image()
	ok = _verifier("annuler rend la machine d'avant le modèle", _nb("volant") == 2 and _bleu.plan.pieces.has(volant)) and ok
	return _fermer() and ok


func test_robinet_et_refus(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var robinet := _poser("robinet", Vector2(0.0, 0.3))
	var avant: float = _bleu.plan.pieces[robinet].ouverture
	_bouger(_px(Vector2(0.0, 0.3)))
	_bouton(_px(Vector2(0.0, 0.3)), true)
	_bouton(_px(Vector2(0.0, 0.3)), false)
	var ok := _verifier("un clic tourne le robinet", absf(_bleu.plan.pieces[robinet].ouverture - avant) > 0.5)
	var volant := _poser("volant", Vector2(0.6, -0.3))
	_tirer(_px(_bleu.place_attache(robinet, "sortie")), _px(Vector2(0.6, -0.3)))
	ok = _verifier("relier au volant est refusé, et dit pourquoi", _bleu.refus.get("vers", "") == volant) and ok
	_bouger(Vector2(900.0, 600.0))
	_bouton(Vector2(900.0, 600.0), true)
	_bouton(Vector2(900.0, 600.0), false)
	ok = _verifier("le refus s'efface au geste suivant", _bleu.refus.is_empty()) and ok
	return _fermer() and ok


func _cliquer(ou_px: Vector2) -> void:
	_bouger(ou_px)
	_bouton(ou_px, true)
	_bouton(ou_px, false)


## Une pile, un interrupteur, une ampoule. Puis un clic sur chaque chose qui se manœuvre.
func test_electricite_et_leviers(arbre: SceneTree) -> bool:
	await _ouvrir(arbre)
	_image()
	var pile := _poser("pile", Vector2(-0.6, 0.0))
	var inter := _poser("interrupteur", Vector2(-0.2, 0.3))
	var ampoule := _poser("ampoule", Vector2(0.2, 0.0))
	_relier(pile, "fil", inter, "gauche")
	_relier(inter, "droite", ampoule, "fil")
	for i in 60:
		_image()
	var ok := _verifier("la lampe s'allume", _bleu.mecanisme.ampoules[ampoule].temperature_k > 2000.0)
	_cliquer(_px(Vector2(-0.2, 0.0) + Vector2(0.0, 0.33)))
	_image()
	ok = _verifier("un clic coupe le courant", _bleu.plan.pieces[inter].ferme == 0.0 and _bleu.mecanisme.piles[pile].courant_a == 0.0) and ok
	for cas: Array in [["frein", "serrage"], ["embrayage", "serrage"], ["cliquet", "sens"]]:
		var id := _poser(cas[0], Vector2(0.6, -0.4))
		_image()
		var avant: float = _bleu.plan.pieces[id][cas[1]]
		_cliquer(_px(_bleu.poignees(id)[cas[1]]))
		ok = _verifier("un clic manœuvre : " + cas[0], _bleu.plan.pieces[id][cas[1]] != avant) and ok
		_bleu.plan.retirer(id)
	# Une manette tient le levier : cliquer la pièce bascule les deux.
	var frein := _poser("frein", Vector2(0.6, -0.4))
	var manette := _bleu.plan.poser("trou_levier", 0.2, -0.45)
	_bleu.plan.relier(manette, "tringle", frein, "levier")
	_image()
	ok = _verifier("relié, le frein n'a plus de poignée à lui", _bleu.poignees(frein).is_empty()) and ok
	_cliquer(_px(_bleu.poignees(manette).position))
	_image()
	ok = _verifier("un clic bascule la manette et lâche le frein", _bleu.plan.pieces[manette].position == 0.0 and _bleu.mecanisme.freins[frein].couple_nm == 0.0) and ok
	_cliquer(_px(Vector2(0.6, -0.4)))
	_image()
	ok = _verifier("un clic sur le frein les ramène", _bleu.plan.pieces[manette].position == 1.0 and _bleu.mecanisme.freins[frein].couple_nm > 30.0) and ok
	_bleu.plan.retirer(frein)
	_bleu.plan.retirer(manette)
	var balancier := _poser("balancier", Vector2(0.6, 0.4))
	_image()
	_bleu.mecanisme.balanciers[balancier].angle_rad = 0.0
	_bleu.mecanisme.balanciers[balancier].vitesse_rad_s = 0.0
	_cliquer(_px(Vector2(0.6, 0.4) + _bleu.bout_balancier_m(balancier)))
	ok = _verifier("un clic pousse le balancier", absf(_bleu.mecanisme.balanciers[balancier].angle_rad) > 0.1) and ok
	var ressort := _poser("ressort", Vector2(0.2, -0.5))
	_image()
	var cle: Vector2 = _bleu.poignees(ressort).remonte_tours
	_tirer(_px(cle), _px(cle + Vector2(-5.0 * MondeBleu.CLE_M_PAR_TOUR, 0.0)))
	return _verifier("la clé remonte le ressort dans l'autre sens", absf(_bleu.plan.pieces[ressort].remonte_tours + 2.0) < 0.3) and _fermer() and ok
