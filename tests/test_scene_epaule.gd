extends RefCounted
## La vue derrière l'épaule dans le vrai jeu : elle vise juste, ne traverse pas les murs, et V la prend ou la quitte.

const Jeu := preload("res://monde/jeu.gd")
const Formes := preload("res://monde/formes.gd")
const Preferences := preload("res://monde/preferences.gd")
const Personnage := preload("res://vue/personnage.gd")
const Allure := preload("res://vue/allure.gd")

const DOSSIER := "user://test_epaule/"

var scene: Node
var jeu: Jeu
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	Preferences.fichier = DOSSIER + "preferences.cfg"
	Preferences.valeurs.dehors = false
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = DOSSIER + "partie.json"
	scene.get_node("Menu").parties.dossier = DOSSIER
	scene.get_node("MondeBleu").fichier = DOSSIER + "plan.json"
	await arbre.process_frame
	arbre.root.add_child(scene)
	scene.get_node("Planete").set_process(false)
	jeu.commencer({"monde": {"graine": 8}})
	scene.get_node("Menu")._fermer()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _attendre(30)


func _fermer() -> void:
	arbre.paused = false
	Preferences.valeurs.dehors = false
	scene.free()
	for f in DirAccess.get_files_at(DOSSIER):
		DirAccess.remove_absolute(DOSSIER + f)
	DirAccess.remove_absolute(DOSSIER)


func _attendre(pas: int) -> void:
	for i in pas:
		await arbre.physics_frame
		await arbre.process_frame


func _taper(code: Key) -> void:
	for bas: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = bas
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _attendre(1)


## Une plaque devant l'œil, à cette distance.
func _plaque(loin_m: float, recul := false) -> StaticBody3D:
	var n := StaticBody3D.new()
	n.collision_layer = Formes.SOLIDE | Formes.VISABLE
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6.0, 6.0, 0.1)
	c.shape = b
	n.add_child(c)
	scene.add_child(n)
	var oeil: Node3D = jeu.joueur.get_node("Camera")
	n.global_transform = oeil.global_transform.translated_local(Vector3(0.0, 0.0, loin_m if recul else -loin_m))
	return n


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


func test_la_touche_change_de_vue(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var oeil: Camera3D = jeu.joueur.get_node("Camera")
	var ok := _dire("Au départ, par ses yeux", oeil.current, oeil.current)
	await _taper(KEY_V)
	await _attendre(60)
	var epaule: Camera3D = jeu.joueur.epaule
	ok = _dire("V : derrière l'épaule, le corps se voit", epaule.current and epaule.montre_le_corps(), epaule.position) and ok
	var garde := ConfigFile.new()
	garde.load(Preferences.fichier)
	ok = _dire("Le choix est gardé", garde.get_value("reglages", "dehors", false), Preferences.valeurs.dehors) and ok
	await _taper(KEY_V)
	ok = _dire("V encore : par ses yeux", oeil.current, oeil.current) and ok
	_fermer()
	return ok


## Ce que le milieu de l'écran montre est ce que l'œil touche, à deux centimètres près, près comme loin.
func test_le_viseur_dit_vrai(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	jeu.joueur.regarder_droit()
	Preferences.valeurs.dehors = true
	await _attendre(60)
	var epaule: Camera3D = jeu.joueur.epaule
	var ok := true
	for loin_m: float in [0.9, 1.5, 2.6]:
		var plaque := _plaque(loin_m)
		await _attendre(2)
		var v := jeu.viser()
		var ecart_m := INF
		if v and v.collider == plaque:
			var d: Vector3 = v.position - epaule.global_position
			ecart_m = d.cross(-epaule.global_basis.z).length()
		ok = _dire("Écart entre le viseur et le point touché à %.1f m (m)" % loin_m, ecart_m < 0.02, ecart_m) and ok
		plaque.free()
	_fermer()
	return ok


## Un mur à un mètre dans le dos : la caméra reste devant. Le mur parti, elle reprend sa place.
func test_elle_ne_traverse_pas_les_murs(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	jeu.joueur.regarder_droit()
	Preferences.valeurs.dehors = true
	await _attendre(60)
	var epaule: Camera3D = jeu.joueur.epaule
	var mur := _plaque(1.0, true)
	await _attendre(3)
	var ok := _dire("Recul contre un mur à 1 m (m)", epaule.position.z < 0.95 - epaule.BOULE_M + 0.02, epaule.position.z)
	mur.free()
	await _attendre(120)
	ok = _dire("Recul une fois le mur parti (m)", epaule.position.z > 0.9 * epaule.RECUL.z, epaule.position.z) and ok
	_fermer()
	return ok


## Un pied posé recule à la vitesse du sol, en marche comme en course : le personnage ne patine pas.
## Et la main tient le manche, même loin du corps.
func test_les_pieds_ne_glissent_pas(p_arbre: SceneTree) -> bool:
	var p := Personnage.new()
	p_arbre.root.add_child(p)
	await p_arbre.process_frame
	var os := p.squelette()
	var ok := true
	for v: float in [1.2, 2.5, 6.5]:
		var a := Allure.new(os)
		a.vitesse = Vector3(0.0, 0.0, -v)
		for i in 120:
			a.avancer(1.0 / 60.0)
		var pire := 0.0
		var poses := 0
		var avant := 0.0
		for i in 240:
			var p0 := a.phase
			a.avancer(1.0 / 240.0)
			var z := os.get_bone_global_pose(os.find_bone("RightFoot")).origin.z
			if p0 > 0.0 and a.phase > p0 and a.phase < 0.6 * Allure.appui(v):
				if poses:
					pire = maxf(pire, absf((z - avant) * 240.0 - v))
				poses += 1
			else:
				poses = 0
			avant = z
		ok = _dire("Glissement du pied posé à %.1f m/s (m/s)" % v, pire < 0.05 * v, pire) and ok
	var b := Allure.new(os)
	var manche := Vector3(0.1, 0.6, -0.6).normalized()
	b.mains.Right = {"ou": Vector3(0.25, 1.15, -0.35), "manche": manche}
	for i in 60:
		b.avancer(1.0 / 60.0)
	var ecart_m: float = b.paumes.Right.distance_to(b.mains.Right.ou)
	ok = _dire("De la paume au manche (m)", ecart_m < 0.02, ecart_m) and ok
	p.free()
	return ok
