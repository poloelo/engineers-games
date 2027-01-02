extends RefCounted
## Le départ posé sur la planète, avec Jolt. Ces tests ont besoin de pas de physique.

const Atelier := preload("res://monde/depart.tscn")
const Planete := preload("res://monde/planete.gd")

const SAUT_MAX_M := 0.0002  # deux fois l'arrondi d'un Vector3 à 1500 m


func _ouvrir(arbre: SceneTree) -> Node3D:
	var atelier: Node3D = Atelier.instantiate()
	await arbre.process_frame
	arbre.root.add_child(atelier)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Un plateau mince sur une caisse fixe, comme l'était la casserole sur son fourneau.
	# Une caisse libre, posée sur le terrain, se retasse d'un dixième de millimètre après un recentrage :
	# ce serait mesurer le sol, pas le recentrage.
	var planete: Planete = atelier.get_node("Planete")
	for lot: Array in [["Caisse", Vector3(0.5, 0.4, 0.5), 0.21], ["Plateau", Vector3(0.3, 0.02, 0.3), 0.425]]:
		var corps := RigidBody3D.new()
		var forme := CollisionShape3D.new()
		forme.shape = BoxShape3D.new()
		forme.shape.size = lot[1]
		corps.name = lot[0]
		corps.add_child(forme)
		corps.freeze = lot[0] == "Caisse"
		atelier.add_child(corps)
		corps.global_transform = planete.repere_depart() * Transform3D(Basis(), Vector3(0.9, lot[2], 0.0))
		planete.objets.append(corps)
	await _attendre(arbre, 90)
	return atelier


## Le plateau repose sur la caisse, à l'épaisseur des deux près.
func _plateau_pose(atelier: Node3D) -> bool:
	var ecart: Vector3 = atelier.get_node("Plateau").global_position - atelier.get_node("Caisse").global_position
	return absf(ecart.length() - 0.21) < 0.005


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
	var ok := _plateau_pose(atelier)
	var avant := _places(planete)
	planete.recentrer(Vector3(-1100.0, 700.0, 650.0))
	ok = _verifier("saut au recentrage", _pire_saut_m(avant, _places(planete))) and ok
	await _attendre(arbre, 60)
	ok = _verifier("écart une seconde après", _pire_saut_m(avant, _places(planete))) and ok
	ok = _plateau_pose(atelier) and ok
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
		if sens > 0.0 and atelier.get_node("Caisse").process_mode != Node.PROCESS_MODE_DISABLED:
			return false
	await _attendre(arbre, 60)
	avant.erase(joueur)
	var ok := _verifier("écart au retour", _pire_saut_m(avant, _places(planete)))
	ok = atelier.get_node("Caisse").process_mode != Node.PROCESS_MODE_DISABLED and ok
	atelier.free()
	return ok


func _touche(code: Key, bas: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = bas
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Au sol, à quelques centaines de mètres près, c'est l'air écrit sur la fiche de la planète.
func _verifier_air(nom: String, air: Planete.Astres.Air) -> bool:
	var ecrit := Planete.Astres.air_de(nom)
	print("  %s : %.0f hPa, %.0f K, un feu à %.0f %%" % [nom, air.pression_pa / 100.0, air.temperature_k, 100.0 * air.force_du_feu()])
	return air.oxygene == ecrit.oxygene and air.pression_pa <= ecrit.pression_pa and air.pression_pa > 0.75 * ecrit.pression_pa


## On vole vers chaque planète en la visant, on s'y pose, on tient debout dessus, et on revient.
func test_voyage_vers_les_autres_planetes(arbre: SceneTree) -> bool:
	var atelier := await _ouvrir(arbre)
	var planete: Planete = atelier.get_node("Planete")
	var joueur: CharacterBody3D = atelier.get_node("Joueur")
	var camera: Camera3D = joueur.get_node("Camera")
	var ok := true
	var avant := _places(planete)
	var depart := planete.position_de(joueur.global_position)
	var base := joueur.global_basis
	for i in range(1, planete.astres.size()):
		var f := planete.astres[i]
		# Toujours depuis l'atelier : d'une autre planète, celle-ci peut être sous l'horizon.
		joueur.global_transform = Transform3D(base, planete.point_de(depart))
		planete.recentrer(joueur.global_position.round())
		planete.choisir_astre()
		joueur.en_vol = true
		_touche(KEY_W, true)
		var pas := 0
		var pire_rotation := 0.0
		while pas < 60 * 240:
			if pas % 20 == 0:
				# Le joueur vise la planète, comme avec la souris.
				var vers := (planete.point_de(Planete.Position.new(f.x_m, f.y_m, f.z_m)) - camera.global_position).normalized()
				var devant := (vers - joueur.global_basis.y * vers.dot(joueur.global_basis.y))
				if devant.length() > 0.05:
					joueur.global_basis = Basis.looking_at(devant.normalized(), joueur.global_basis.y)
				camera.rotation.x = clampf(asin(clampf(vers.dot(joueur.global_basis.y), -1.0, 1.0)), -1.5, 1.5)
			var regard := -camera.global_basis.z
			joueur._physics_process(1.0 / 60.0)
			planete._physics_process(1.0 / 60.0)
			pire_rotation = maxf(pire_rotation, regard.angle_to(-camera.global_basis.z))
			pas += 1
			if planete.ici == i and planete.altitude_m(joueur.global_position) - maxf(0.0, planete.altitude_sol_m(joueur.global_position)) < 3.0:
				break
		_touche(KEY_W, false)
		# Il tombe de dix mètres : sa gravité se lit dans la vitesse gagnée, une fois le sol calculé.
		joueur.global_position += joueur.up_direction * 10.0
		joueur.en_vol = false
		joueur.velocity = Vector3.ZERO
		var air := planete.air_en(joueur.global_position)
		ok = _verifier_air(f.nom, air) and ok
		while joueur.velocity.length() < 0.5:
			await arbre.physics_frame
		var vitesse_m_s := joueur.velocity
		await _attendre(arbre, 10)
		var g := (joueur.velocity - vitesse_m_s) * Engine.physics_ticks_per_second / 10.0
		for k in 900:
			await arbre.physics_frame
			if joueur.is_on_floor() or planete.altitude_m(joueur.global_position) < 0.0:
				break
		# Cette scène n'a pas de poussée de l'eau : on regarde l'instant où il touche le sol ou le liquide.
		var haut := planete.altitude_m(joueur.global_position)
		var sol := maxf(0.0, planete.altitude_sol_m(joueur.global_position))
		print("  %s : %.0f s de vol, sol à %.0f m, corps à %.2f m, %.2f m/s2, regard tourné de %.3f rad au pire" % [f.nom, pas / 60.0, sol, haut - sol, g.length(), pire_rotation])
		ok = planete.ici == i and pas < 60 * 120 and absf(g.length() / (f.g_m_s2 * pow(f.rayon_m / (f.rayon_m + haut), 2.0)) - 1.0) < 0.01 and ok
		ok = joueur.up_direction.dot(planete.haut_en(joueur.global_position)) > 0.9999 and haut - sol > -1.0 and haut - sol < 4.0 and pire_rotation < 0.1 and ok
	joueur.global_transform = Transform3D(base, planete.point_de(depart))
	planete.recentrer(joueur.global_position.round())
	planete.choisir_astre()
	await _attendre(arbre, 90)
	avant.erase(joueur)
	ok = _verifier("écart au retour", _pire_saut_m(avant, _places(planete))) and planete.ici == 0 and ok
	atelier.free()
	return ok
