extends RefCounted
## Le menu et le mode dev dans le vrai jeu, sans fenêtre, avec les touches.

const Aspect := preload("res://monde/aspect.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Preferences := preload("res://monde/preferences.gd")
const Etagere := preload("res://sim/etagere.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")

const DOSSIER := "user://test_dev/"

var scene: Node
var arbre: SceneTree


## en_dev : avec les outils de dev, mais le personnage et le monde d'une nouvelle partie.
func _ouvrir(p_arbre: SceneTree, en_dev := true) -> void:
	arbre = p_arbre
	_nettoyer()
	Preferences.fichier = DOSSIER + "preferences.cfg"
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	scene = load("res://vue/principal.tscn").instantiate()
	scene.get_node("Menu").parties.dossier = DOSSIER
	scene.get_node("MondeBleu").fichier = DOSSIER + "plan"
	scene.get_node("Planete").set_process(false)  # le paysage ne sert à rien sans fenêtre
	await arbre.process_frame
	arbre.root.add_child(scene)
	scene.get_node("PanneauDev").outils.essai = DOSSIER + "essai.json"
	await arbre.process_frame
	var menu: Node = scene.get_node("Menu")
	menu.nouvelle.pressed.emit()
	menu.choix.nom.text = "Ada"
	menu.choix.nom.text_changed.emit("Ada")
	menu.suite.pressed.emit()
	menu.monde.graine.text = "8"
	menu.creer.pressed.emit()
	scene.get_node("Jeu").dev = en_dev
	await _attendre(5)


func _fermer() -> void:
	scene.free()
	ModeDev.actif = ModeDev.permis
	arbre.paused = false
	_nettoyer()


func _nettoyer() -> void:
	if DirAccess.dir_exists_absolute(DOSSIER):
		for f in DirAccess.get_files_at(DOSSIER):
			DirAccess.remove_absolute(DOSSIER + f)
		DirAccess.remove_absolute(DOSSIER)


func _attendre(pas: int) -> void:
	for i in pas:
		await arbre.physics_frame


func _taper(code: Key) -> void:
	for bas: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = bas
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _attendre(1)


## Chaque forme proposée existe dans le modèle, sinon le choix ne montrerait rien.
## Ici et pas dans test_parties.gd : lire un modèle demande le fil principal.
func test_modele_du_personnage(_arbre: SceneTree) -> bool:
	var scene: Node = (load("res://monde/modeles/personnage.glb") as PackedScene).instantiate()
	var noms := scene.find_children("*", "MeshInstance3D", true, false).map(func(n: Node) -> String: return n.name)
	scene.free()
	for liste: Array in Aspect.FORMES.values():
		for nom: String in liste:
			if nom and nom not in noms:
				print("  il manque ", nom)
				return false
	return true


## Une nouvelle partie commence de zéro : mains, sac, feuille bleue et étagère vides, sans outils de dev, même après
## une partie où l'on avait tout. Le réveil est devant l'atelier, et la hache et la pioche y sont en vue.
func test_partir_de_zero(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre, false)
	var jeu: Node = scene.get_node("Jeu")
	var menu: Node = scene.get_node("Menu")
	var recolte: Node = scene.get_node("Recolte")
	var ok := true
	for tour in 2:
		await _taper(KEY_F1)
		ok = not jeu.dev and not ModeDev.actif and not scene.get_node("PanneauDev")._panneau.visible and ok
		ok = jeu.bleu.plan.pieces.is_empty() and Etagere.ids().is_empty() and jeu.machines.is_empty() and ok
		ok = jeu.porte.is_empty() and recolte.sac_kg() == 0.0 and recolte.possedes.is_empty() and ok
		ok = not jeu.peut_poser() and ok
		var devant: Vector3 = -jeu.joueur.global_basis.z
		for nom: String in recolte.outils_poses:
			var vers: Vector3 = recolte.outils_poses[nom].global_position - jeu.joueur.global_position
			print("  %s à %.1f m, à %.0f degrés du regard" % [nom, vers.length(), rad_to_deg(devant.angle_to(vers))])
			ok = vers.length() < 6.0 and devant.angle_to(vers) < deg_to_rad(40.0) and ok
		var atelier: Vector3 = jeu.forge.global_position - jeu.joueur.global_position
		ok = atelier.length() < 8.0 and devant.angle_to(atelier) < deg_to_rad(30.0) and ok
		if tour == 0:
			# On remplit tout, puis une autre partie.
			recolte.donner_outils()
			recolte.sac.cuivre = 5.0
			jeu.bleu.poser_modele("moteur")
			Etagere.ranger(PieceForgee.reguliere(0.1, 0.3, 0.002))
			menu.ouvrir()
			menu.nouvelle.pressed.emit()
			menu.suite.pressed.emit()
			menu.creer.pressed.emit()
			await _attendre(5)
	_fermer()
	return ok


## Un clic suffit : outils en main, réserve pleine, panneau ouvert. Chaque partie garde son mode, et sa feuille bleue.
func test_partie_en_dev(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre, false)
	var jeu: Node = scene.get_node("Jeu")
	var menu: Node = scene.get_node("Menu")
	var de_zero: String = jeu.fichier
	menu.ouvrir()
	menu.en_dev.pressed.emit()
	await _attendre(5)
	var ok: bool = jeu.dev and ModeDev.actif and not menu.visible and jeu.fichier != de_zero
	ok = scene.get_node("PanneauDev")._panneau.visible and scene.get_node("Recolte").possedes.size() == 2 and jeu.depots[0].stock.bois == 1000.0 and ok
	jeu.bleu.poser_modele("moteur")
	jeu.sauvegarder()
	var en_dev: String = jeu.fichier
	menu._charger(de_zero)
	await _attendre(3)
	await arbre.process_frame
	await arbre.process_frame
	ok = not jeu.dev and not ModeDev.actif and not scene.get_node("PanneauDev").visible and jeu.bleu.plan.pieces.is_empty() and ok
	menu._charger(en_dev)
	await _attendre(3)
	await arbre.process_frame
	await arbre.process_frame
	ok = jeu.dev and ModeDev.actif and not jeu.bleu.plan.pieces.is_empty() and ok
	var modes: Dictionary = {}
	for p: Dictionary in menu.parties.lister():
		modes[p.fichier] = p.dev
	ok = modes == {de_zero: false, en_dev: true} and ok
	_fermer()
	return ok


## Une partie d'avant ne dit pas son mode : elle garde les outils de dev, comme avant.
func test_ancienne_partie_garde_ses_outils(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre, false)
	var jeu: Node = scene.get_node("Jeu")
	var garde: Dictionary = JSON.parse_string(JSON.stringify(jeu.etat(), "", true, true))
	garde.erase("dev")
	jeu.commencer(garde)
	var ok: bool = jeu.dev and ModeDev.actif
	_fermer()
	return ok


## Mode dev coupé : F1, F3 et F4 ne font rien. Rallumé : ils répondent. Recoupé en vol : on redescend.
func test_outils_caches_au_joueur(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var joueur: Node = scene.get_node("Atelier/Joueur")
	var panneau: Node = scene.get_node("PanneauDev")
	var valeurs: Label = scene.get_node("Debug/Texte")
	ModeDev.actif = false
	for touche: Key in [KEY_F1, KEY_F3, KEY_F4]:
		await _taper(touche)
	await arbre.process_frame
	var ok: bool = not joueur.en_vol and not valeurs.visible and not panneau.visible and not panneau._panneau.visible
	ModeDev.actif = true
	await arbre.process_frame
	for touche: Key in [KEY_F1, KEY_F3, KEY_F4]:
		await _taper(touche)
	await arbre.process_frame
	ok = joueur.en_vol and valeurs.visible and panneau.visible and panneau._panneau.visible and ok
	panneau.regler_heure(20.0)
	ModeDev.actif = false
	await arbre.process_frame
	await arbre.process_frame
	ok = not joueur.en_vol and not valeurs.visible and not panneau.visible and is_nan(panneau.heure) and ok
	_fermer()
	return ok


## Le personnage et le nom vont dans la partie. Se donner un autre monde ne touche pas à cette partie.
func test_essai_a_part(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	var outils: RefCounted = scene.get_node("PanneauDev").outils
	var fichier: String = jeu.fichier
	outils.remplir_depots()
	var avant: Dictionary = outils.ou_suis_je()
	outils.refaire(jeu.Reglages.lire({"graine": 21}))
	jeu.sauvegarder()
	var apres: Dictionary = outils.ou_suis_je()
	var ok: bool = jeu.planete.relief.reglages.graine == 21 and absf(avant.est - apres.est) < 0.1 and absf(avant.nord - apres.nord) < 0.1
	var gardee: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fichier))
	ok = gardee.monde.graine == 8.0 and gardee.personnage.nom == "Ada" and gardee.depots.plage.bois == 1000.0 and ok
	ok = jeu.fichier != fichier and jeu.personnage.nom == "Ada" and scene.get_node("Menu").parties.lister().size() == 2 and ok
	_fermer()
	return ok


## Un endroit copié puis collé, même depuis un autre monde, redonne la même place au centimètre et le même regard.
func test_copier_coller_un_endroit(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	var outils: RefCounted = scene.get_node("PanneauDev").outils
	outils.aller(Vector2(5200.0, -3100.0), true)
	jeu.joueur.hausser(-0.4)
	var texte: String = outils.copier_endroit({"images_s": 60})
	var avant: Dictionary = outils.ou_suis_je()
	outils.refaire(jeu.Reglages.lire({"graine": 21}))
	outils.aller_lieu("Départ")
	outils.coller_endroit("voilà : " + texte)
	var apres: Dictionary = outils.ou_suis_je()
	var ecart_m := Vector3(avant.est - apres.est, avant.nord - apres.nord, avant.alt - apres.alt).length()
	print("  écart au retour : %.1f mm" % (1000.0 * ecart_m))
	var ok: bool = ecart_m < 0.02 and absf(avant.cap - apres.cap) < 0.002 and absf(avant.regard - apres.regard) < 0.002
	ok = jeu.planete.relief.reglages.graine == 8 and apres.vol and ok
	_fermer()
	return ok


## Une partie gardée en plein vol reprend en vol. Une ancienne, qui ne le disait pas, ne tombe pas du ciel.
func test_reprendre_en_vol(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	jeu.commencer({"monde": {"graine": 8}})
	jeu.joueur.voler(true)
	jeu.teleporter(400.0, 300.0, 900.0, 0.0)
	var garde: Dictionary = JSON.parse_string(JSON.stringify(jeu.etat(), "", true, true))
	jeu.commencer(garde)
	var ok: bool = jeu.joueur.en_vol and absf(jeu.reperer(jeu.joueur.global_position).z - 900.0) < 1.0
	# Une partie d'avant, gardée à 12 km de haut sans dire qu'on volait : posé au sol.
	garde.joueur.erase("vol")
	garde.joueur.alt = 12491.0
	jeu.commencer(garde)
	var p: Vector3 = jeu.reperer(jeu.joueur.global_position)
	ok = ok and not jeu.joueur.en_vol and absf(p.z - jeu.sol_m(p.x, p.y)) < 2.0
	print("  repris à %.1f m, sol à %.1f m" % [p.z, jeu.sol_m(p.x, p.y)])
	_fermer()
	return ok


## Chaque bouton de biome mène au cœur de ce biome, deux fois de suite à deux endroits ; chaque lieu est hors de l'eau.
func test_aller_partout(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	# Un monde qui a au moins deux coins de chaque milieu rare : celui de la graine 8 n'a qu'un corail.
	jeu.commencer({"monde": {"graine": 21}})
	var outils: RefCounted = scene.get_node("PanneauDev").outils
	var ok := true
	for i: int in outils.MILIEUX.size() + 1:
		var premier := Vector2.ZERO
		for fois in 2:
			var la: bool = outils.aller_milieu(i, true)
			var e: Dictionary = outils.ou_suis_je()
			var ou := Vector2(e.est, e.nord)
			if not la or outils.part_de(i, ou) < 0.8 or ou.distance_to(premier) < 1000.0 and fois:
				print("  milieu %d manqué" % i)
				ok = false
			premier = ou
	for nom: String in outils.lieux():
		outils.aller_lieu(nom)
		var p: Vector3 = jeu.reperer(jeu.joueur.global_position)
		if p.z < 1.0:
			print("  %s est dans l'eau (%.1f m)" % [nom, p.z])
			ok = false
	_fermer()
	return ok


## Chaque bouton de planète pose debout sur la terre ferme, à deux endroits différents. Un endroit copié
## là-bas puis collé depuis l'atelier y ramène, et la carte de la première planète remarche ensuite.
func test_aller_sur_les_planetes(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	var outils: RefCounted = scene.get_node("PanneauDev").outils
	var ok := true
	for i in range(1, outils.PLANETES.size() + 1):
		ok = outils.aller_planete(i, true) and ok
		var premier: Array = outils.ou_suis_je().direction
		ok = outils.aller_planete(i) and ok
		await _attendre(40)
		var ici: Dictionary = outils.ou_suis_je()
		var pieds: float = ici.haut - jeu.pieds_m()
		print("  %s : pieds à %.2f m du sol, debout à %.4f" % [outils.PLANETES[i - 1], pieds, jeu.joueur.up_direction.dot(jeu.planete.haut_en(jeu.joueur.global_position))])
		ok = ici.astre == i and ici.direction != premier and absf(pieds) < 1.0 and ok
		jeu.joueur.hausser(-0.3)
		var la: Vector3 = jeu.joueur.global_position
		var origine: RefCounted = jeu.planete.position_de(la)
		var regard: Vector3 = -jeu.joueur.global_basis.z
		var texte: String = outils.copier_endroit()
		outils.aller_lieu("Départ")
		ok = jeu.planete.ici == 0 and ok
		ok = not outils.coller_endroit(texte).is_empty() and ok
		var ecart_m: float = la.distance_to(jeu.planete.point_de(origine) - jeu.planete.point_de(jeu.planete.position_de(jeu.joueur.global_position)) + la)
		var tourne: float = regard.angle_to(-jeu.joueur.global_basis.z)
		print("  écart au retour : %.1f mm, %.4f rad" % [1000.0 * ecart_m, tourne])
		ok = jeu.planete.ici == i and ecart_m < 0.05 and tourne < 0.002 and absf(jeu.joueur.hausse_rad() + 0.3) < 0.002 and ok
		outils.aller_lieu("Départ")
	ok = jeu.planete.ici == 0 and jeu.reperer(jeu.joueur.global_position).z > 1.0 and ok
	_fermer()
	return ok


## Chaque bouton pose sa machine debout, chaude, avec ses troncs. La suivante la remplace.
func test_poser_une_machine(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var jeu: Node = scene.get_node("Jeu")
	var outils: RefCounted = scene.get_node("PanneauDev").outils
	var vivants: Array = scene.get_node("Recolte").vivants
	var avant := [jeu.machines.size(), vivants.size()]
	var ok := true
	for nom: String in outils.MACHINES:
		ok = outils.poser_machine(nom) and ok
		await _attendre(120)
		var combien: int = outils.MACHINES[nom].size()
		var troncs: int = outils.TRONCS.get(nom, []).size()
		var m: Node3D = jeu.machines[-combien]
		var droite: float = m.global_basis.y.normalized().dot(jeu.joueur.up_direction)
		print("  %s : %d machine(s), %d tronc(s), droite à %.3f, %.1f rad/s, à %.1f m" % [nom, jeu.machines.size() - avant[0], vivants.size() - avant[1], droite,
				m.posee.vitesse_rad_s(), m.global_position.distance_to(jeu.joueur.global_position)])
		ok = jeu.machines.size() == avant[0] + combien and vivants.size() == avant[1] + troncs and droite > 0.95 and absf(m.posee.vitesse_rad_s()) > 5.0 and ok
	_fermer()
	return ok
