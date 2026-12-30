extends RefCounted
## L'atelier posé sur la planète, avec Jolt. Ces tests ont besoin de pas de physique.

const Atelier := preload("res://monde/atelier.tscn")
const Planete := preload("res://monde/planete.gd")

const SAUT_MAX_M := 0.0002  # deux fois l'arrondi d'un Vector3 à 1500 m


func _ouvrir(arbre: SceneTree) -> Node3D:
	var atelier: Node3D = Atelier.instantiate()
	await arbre.process_frame
	arbre.root.add_child(atelier)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Le couvercle sur la casserole : c'est l'assemblage le plus fragile.
	var casserole := atelier.get_node("Casserole") as Node3D
	var couvercle := atelier.get_node("Couvercle") as Node3D
	couvercle.global_transform = casserole.global_transform.translated_local(Vector3(0.0, 0.111, 0.0))
	await _attendre(arbre, 90)
	return atelier


func _attendre(arbre: SceneTree, pas: int) -> void:
	for i in pas:
		await arbre.physics_frame


## Place de chaque corps dans le repère de l'atelier.
func _places(planete: Planete) -> Dictionary[Node3D, Vector3]:
	var repere := planete.repere_depart().affine_inverse()
	var places: Dictionary[Node3D, Vector3] = {}
	for noeud in planete._tous():
		places[noeud] = repere * noeud.global_position
	return places


func _pire_saut_m(avant: Dictionary[Node3D, Vector3], apres: Dictionary[Node3D, Vector3]) -> float:
	var pire_m := 0.0
	for noeud in avant:
		pire_m = maxf(pire_m, avant[noeud].distance_to(apres[noeud]))
	return pire_m


func _verifier(nom: String, saut_m: float) -> bool:
	print("  %s : %.4f mm" % [nom, saut_m * 1000.0])
	return saut_m <= SAUT_MAX_M


func test_recentrage_sans_saut_d_objet(arbre: SceneTree) -> bool:
	var atelier := await _ouvrir(arbre)
	var planete: Planete = atelier.get_node("Planete")
	var ok: bool = atelier.get_node("Casserole").couvercle_pose
	var avant := _places(planete)
	planete.recentrer(Vector3(-1100.0, 700.0, 650.0))
	ok = _verifier("saut au recentrage", _pire_saut_m(avant, _places(planete))) and ok
	await _attendre(arbre, 60)
	ok = _verifier("écart une seconde après", _pire_saut_m(avant, _places(planete))) and ok
	ok = atelier.get_node("Casserole").couvercle_pose and ok
	atelier.free()
	return ok


func test_objets_retrouves_apres_un_long_voyage(arbre: SceneTree) -> bool:
	var atelier := await _ouvrir(arbre)
	var planete: Planete = atelier.get_node("Planete")
	var joueur: Node3D = atelier.get_node("Joueur")
	var avant := _places(planete)
	joueur.en_vol = true
	var chemin := planete.repere_depart().basis * Vector3(0.0, 900.0, 3000.0)
	for sens in [1.0, -1.0]:
		for i in 40:  # 125 km aller, puis retour
			joueur.global_position += chemin * sens
			await _attendre(arbre, 1)
			if joueur.global_position.length() > 4000.0:
				print("  joueur à %.0f m de l'origine" % joueur.global_position.length())
				return false
		if sens > 0.0 and atelier.get_node("Casserole").process_mode != Node.PROCESS_MODE_DISABLED:
			return false
	await _attendre(arbre, 60)
	avant.erase(joueur)
	var ok := _verifier("écart au retour", _pire_saut_m(avant, _places(planete)))
	ok = atelier.get_node("Casserole").process_mode != Node.PROCESS_MODE_DISABLED and ok
	atelier.free()
	return ok
