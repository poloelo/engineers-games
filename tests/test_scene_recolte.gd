extends RefCounted
## La récolte dans le vrai monde, avec Jolt et le décor. L'affichage du paysage est coupé.

const Recolte := preload("res://monde/recolte.gd")
const Jeu := preload("res://monde/jeu.gd")
const Bois := preload("res://monde/bois.gd")
const Bloc := preload("res://monde/bloc.gd")
const Blocs := preload("res://monde/blocs.gd")
const Outil := preload("res://sim/outil.gd")
const Grottes := preload("res://monde/grottes.gd")
const Arbres := preload("res://monde/arbres.gd")
const Exemples := preload("res://sim/exemples.gd")
const Tronc := preload("res://sim/tronc.gd")

var scene: Node
var jeu: Jeu
var recolte: Recolte
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_recolte.json"
	scene.get_node("MondeBleu").fichier = "user://test_recolte_plan.json"
	await arbre.process_frame
	arbre.root.add_child(scene)
	recolte = scene.get_node("Recolte")
	scene.get_node("Planete").set_process(false)
	scene.get_node("Decor").portee_m = 250.0
	jeu.commencer({"monde": {"graine": 8}})
	scene.get_node("Menu")._fermer()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _attendre(30)


func _fermer() -> void:
	arbre.paused = false
	scene.free()


func _attendre(pas: int) -> void:
	for i in pas:
		await arbre.physics_frame


func _regarder(p: Vector3) -> void:
	var haut: Vector3 = jeu.joueur.up_direction
	var v: Vector3 = p - jeu.joueur.oeil().origin
	jeu.joueur.global_basis = Basis.looking_at((v - haut * v.dot(haut)).normalized(), haut)
	jeu.joueur.get_node("Camera").rotation.x = asin(clampf((p - jeu.joueur.oeil().origin).normalized().dot(haut), -0.99, 0.99))


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


## L'entaille choisit la chute, quel que soit le côté, pour les trois arbres et trois tailles.
## Ici et pas dans test_recolte.gd : lire un modèle demande le fil principal.
func test_l_arbre_tombe_du_cote_de_l_entaille(_arbre: SceneTree) -> bool:
	var pire := 0.0
	var coups := []
	for nom: String in Arbres.COUPABLES:
		for taille: float in [0.8, 1.0, 1.3]:
			for k in 8:
				var vers := Vector2.from_angle(k * TAU / 8.0)
				var t := Arbres.tronc(nom, taille)
				var n := 0
				var p := {"effort": 0.0}
				while p.effort < 1.0 and n < 8 * 60:
					n += 1
					t.frapper(1.0, vers, 165.0 / 8.0)
					p = t.pire_debout(Arbres.couronne(nom, taille))
				pire = maxf(pire, absf(rad_to_deg(vers.angle_to(p.pli))))
				if k == 0:
					coups.append(ceili(n / 8.0))
	print("       coups pour abattre : ", coups)
	return _dire("Pire écart entre entaille et chute (degrés)", pire < 25.0, pire)


## Abattu à la hache par le joueur, l'arbre se couche du côté entaillé, et tout le bois est encore là.
func test_abattre_debiter_porter(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	recolte.donner_outils()
	recolte.choisir("hache")
	var b := recolte.poser_arbre(3.0, 30.0, "prairie_arbre_b", 0.9)
	var total_kg: float = b.masse_bois_kg()
	jeu.teleporter(3.0, 28.2, jeu.sol_m(3.0, 28.2) + 0.87)
	await _attendre(5)
	# Le tronc n'est pas droit : viser son axe à un mètre, pas l'aplomb du pied.
	var axe: Vector2 = b.sim.axe_en(1.0)
	var vise: Vector3 = b.global_transform * Vector3(axe.x, 1.0, axe.y)
	var vers: Vector3 = jeu.joueur.global_position - vise
	var coups := 0
	var nb := recolte.vivants.size()
	while recolte.vivants.size() == nb and coups < 30:
		_regarder(vise)
		recolte.appuyer()
		await _attendre(28)
		recolte.relacher()
		await _attendre(28)
		coups += 1
	var ok := _dire("Coups pour l'abattre", coups >= 4 and coups <= 12, coups)
	var tronc: Bois = recolte.vivants[-1]
	# La direction se lit en pleine chute : au sol, l'arbre roule sur ses branches et pivote.
	var haut: Vector3 = jeu.joueur.up_direction
	for i in 400:
		if tronc.global_basis.y.angle_to(haut) > deg_to_rad(50.0):
			break
		await _attendre(1)
	var chute := tronc.global_basis.y - haut * tronc.global_basis.y.dot(haut)
	var angle := rad_to_deg(chute.angle_to(vers - haut * vers.dot(haut)))
	ok = _dire("Écart entre la chute et le côté d'où on frappe (degrés)", angle < 25.0, angle) and ok
	await _attendre(360)
	ok = _dire("Branches cassées", tronc.couronne.w == 0.0, tronc._casse_j) and ok
	var reste := b.mass + tronc.mass
	ok = _dire("Bois perdu en copeaux (kg sur %.0f)" % total_kg, total_kg - reste > 0.0 and total_kg - reste < 0.12 * total_kg, total_kg - reste) and ok
	_fermer()
	return ok


## 27 kg se soulèvent. 400 kg ne quittent pas le sol. Le dépôt reçoit exactement ce qu'on lui donne.
func test_mains_et_depot(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var place := jeu.repere(0.5, 9.0, jeu.sol_m(0.5, 9.0) + 0.05)
	var entier := Blocs.neuf(1)
	var leger := Bloc.creer(entier.extraire([3]), 1, false, Color.WHITE)
	recolte._ajouter(leger, place)
	await _attendre(60)
	jeu.teleporter(0.5, 7.6, jeu.sol_m(0.5, 7.6) + 0.87)
	await _attendre(3)
	var centre := func(v: RigidBody3D) -> Vector3: return v.global_transform * v.center_of_mass
	_regarder(centre.call(leger))
	recolte.saisir(leger, centre.call(leger))
	_regarder(jeu.joueur.oeil().origin - jeu.joueur.global_basis.z)
	await _attendre(60)
	var haut_m: float = jeu.reperer(centre.call(leger)).z - jeu.sol_m(0.5, 9.0)
	var ok := _dire("Un morceau de %.0f kg monte à hauteur des yeux (m)" % leger.mass, recolte.tenu == leger and haut_m > 1.2, haut_m)
	jeu._creer_depot("essai", Vector2(5.0, 1.0), {})
	var d := jeu.depots[-1]
	var avant: float = d.stock.pierre
	var kg := leger.mass
	var tas: Node3D = d.tas.pierre
	jeu.teleporter(jeu.reperer(tas.global_position).x, jeu.reperer(tas.global_position).y - 1.7, jeu.sol_m(d.est, d.nord) + 0.87)
	_regarder(tas.global_position)
	leger.global_position += jeu.joueur.oeil().origin - jeu.joueur.oeil().basis.z * 1.0 - centre.call(leger)
	await _attendre(1)
	recolte.appuyer()
	ok = _dire("Reçu au dépôt (kg sur %.3f)" % kg, absf(d.stock.pierre - avant - kg) < 1e-3, d.stock.pierre - avant) and ok
	var lourd := Bloc.creer(entier.extraire(range(14)), 1, false, Color.WHITE)
	recolte._ajouter(lourd, place)
	await _attendre(60)
	jeu.teleporter(0.5, 7.4, jeu.sol_m(0.5, 7.4) + 0.87)
	await _attendre(3)
	var y0: float = jeu.reperer(centre.call(lourd)).z
	recolte.saisir(lourd, centre.call(lourd))
	await _attendre(60)
	ok = _dire("Un bloc de %.0f kg se soulève de (m)" % lourd.mass, jeu.reperer(centre.call(lourd)).z - y0 < 0.15, jeu.reperer(centre.call(lourd)).z - y0) and ok
	_fermer()
	return ok


## Un arbre du décor prend vie au premier coup, disparaît du décor, et la partie s'en souvient.
func test_decor_coupable_et_sauvegarde(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	recolte.donner_outils()
	recolte.choisir("hache")
	var decor: Node3D = scene.get_node("Decor")
	while decor.occupe():
		await _attendre(5)
	var cible := {}
	for c: Object in decor.cellules.values():
		for piece: Array in c.pieces:
			if piece[0] == "prairie_arbre_b" and cible.is_empty():
				cible = {"id": c.id, "numero": piece[-1], "ou": jeu.reperer(jeu.planete.point_de(c.centre) + piece[1].origin)}
	var ok := _dire("Des blocs remplacent les rochers", decor.cellules.values().any(func(c: Object) -> bool: return c.pieces.any(func(p: Array) -> bool: return p[0].begins_with("bloc_"))), true)
	jeu.teleporter(cible.ou.x, cible.ou.y - 1.5, jeu.sol_m(cible.ou.x, cible.ou.y - 1.5) + 0.87)
	await _attendre(90)
	while decor.occupe():
		await _attendre(5)
	await _attendre(5)
	_regarder(jeu.point(cible.ou.x, cible.ou.y, cible.ou.z + 1.1))
	await _attendre(2)
	var nb := recolte.vivants.size()
	recolte.appuyer()
	await _attendre(28)
	recolte.relacher()
	await _attendre(28)
	ok = _dire("L'arbre du décor est entaillé", recolte.vivants.size() == nb + 1 and recolte.vivants[-1] is Bois and recolte.vivants[-1].sim.entailles.size() == 1, recolte.vivants.size() - nb) and ok
	var absent := func() -> bool: return cible.id in decor.cellules and not decor.cellules[cible.id].pieces.any(func(p: Array) -> bool: return p[-1] == cible.numero)
	ok = _dire("Il n'est plus dans le décor", absent.call(), absent.call()) and ok
	# La même cellule existe sur les autres planètes : rien n'y est coupé.
	jeu.planete.ici = 1
	var ailleurs: bool = recolte._cle(cible.id) not in recolte._enleves
	jeu.planete.ici = 0
	ok = _dire("Toujours là sur la planète voisine", ailleurs and recolte._cle(cible.id) in recolte._enleves, ailleurs) and ok
	# Une partie gardée avec « 0: » devant les cellules de la première planète.
	var ancien: Dictionary = recolte.etat().enleves
	var sans := {}
	for cle: String in ancien:
		sans["0:" + cle] = ancien[cle]
	var texte := JSON.stringify(jeu.etat(), "", true, true)
	var vieux: Dictionary = JSON.parse_string(texte)
	vieux.recolte.enleves = JSON.parse_string(JSON.stringify(sans))
	jeu.commencer(vieux)
	ok = _dire("Partie avec l'autre écriture : ce qui est coupé le reste", recolte._enleves == ancien, recolte._enleves == ancien) and ok
	var ou: Vector3 = recolte.vivants[-1].global_position
	var fond: float = recolte.vivants[-1].sim.entailles[0].fond
	jeu.commencer(JSON.parse_string(texte))
	await _attendre(10)
	while decor.occupe():
		await _attendre(5)
	var b: RigidBody3D = recolte.vivants[-1]
	ok = _dire("Retrouvé au même endroit, avec son entaille", b is Bois and b.global_position.distance_to(ou) < 0.001 and is_equal_approx(b.sim.entailles[0].fond, fond), b.global_position.distance_to(ou)) and ok
	ok = _dire("Toujours absent du décor", absent.call(), absent.call()) and ok
	# Une nouvelle partie dans le même monde le fait repousser.
	jeu.commencer({"monde": {"graine": 8}})
	await _attendre(10)
	ok = _dire("Nouvelle partie : rien de coupé", recolte._enleves.is_empty() and recolte.possedes.is_empty(), recolte.vivants.size()) and ok
	_fermer()
	return ok


## Au départ, il ne reste que le neuf : la forge, la mare, les arbres, les outils et les blocs de roche.
func test_depart_sans_vieux_objets(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var roles := {}
	for n: Node3D in jeu._ancres:
		var a: Vector4 = jeu._ancres[n]
		if Vector2(a.x, a.y).length() < 60.0:
			roles[n.get_meta("role", "")] = true
	var ok := _dire("Ce qui entoure le départ", roles.keys().all(func(r: String) -> bool: return r in ["arbre", "forge", "", "objet"]), roles.keys())
	var poses := jeu.poses.filter(func(p: Dictionary) -> bool: return Vector2(p.est, p.nord).length() < 60.0 and p.quoi != "seau")
	ok = _dire("Rien de semé par terre", poses.is_empty(), poses.size()) and ok
	_fermer()
	return ok


## La machine se paie avec ce qui traîne autour : au kilo près, et démontée, tout est rendu.
func test_chantier_paye_avec_ce_qui_traine(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var ou := Vector2(-12.0, -6.0)
	var loin := Blocs.neuf(1)
	# Un bloc ancré et un morceau trop lourd ne comptent pas.
	recolte._ajouter(Bloc.creer(loin, 1, true, Color.WHITE), jeu.repere(ou.x, ou.y + 3.0, jeu.sol_m(ou.x, ou.y + 3.0)))
	recolte._ajouter(Bloc.creer(loin.extraire(range(14)), 1, false, Color.WHITE), jeu.repere(ou.x + 3.0, ou.y, jeu.sol_m(ou.x + 3.0, ou.y)))
	var ok := _dire("Lourd ou ancré ne compte pas (kg)", jeu.matieres_autour(ou.x, ou.y).pierre == 0.0, jeu.matieres_autour(ou.x, ou.y).pierre)
	var leger := Bloc.creer(loin.extraire([3]), 1, false, Color.WHITE)
	recolte._ajouter(leger, jeu.repere(ou.x - 2.0, ou.y, jeu.sol_m(ou.x - 2.0, ou.y) + 0.05))
	recolte.sac = {"cuivre": 7.0, "pierre": 1.5}
	jeu.etaler({"bois": 23.0}, ou.x, ou.y)
	var avant := jeu.matieres_autour(ou.x, ou.y)
	ok = _dire("Compté : morceau, sac et bûches (kg)", absf(avant.pierre - leger.mass - 1.5) < 1e-4 and absf(avant.bois - 23.0) < 1e-9 and avant.cuivre == 7.0, avant) and ok
	var cout := {"bois": 11.0, "pierre": 4.0, "cuivre": 2.5}
	jeu._prendre_autour(ou.x, ou.y, cout)
	var apres := jeu.matieres_autour(ou.x, ou.y)
	var pire := 0.0
	for quoi: String in cout:
		pire = maxf(pire, absf(avant[quoi] - cout[quoi] - apres[quoi]))
	ok = _dire("Écart sur ce qui reste (kg)", pire < 1e-4, pire) and ok
	_fermer()
	return ok


## Un rondin se donne à la machine, même en visant sa manette.
func test_rondin_donne_par_la_manette(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	jeu._creer_machine(Exemples.machine_reglee(), {}, 0.5, 9.0, jeu.sol_m(0.5, 9.0), 0.0)
	await _attendre(3)
	var machine := jeu.machines[-1]
	var manette: Node3D = machine.get_children().filter(func(n: Node) -> bool: return n.has_meta("manette"))[0]
	var p := jeu.reperer(manette.global_position + machine.global_basis.z * 1.5)
	jeu.teleporter(p.x, p.y, jeu.sol_m(p.x, p.y) + 0.87)
	await _attendre(3)
	_regarder(manette.global_position)
	var ok := _dire("C'est bien la manette qu'on vise", jeu.role_vise() == "manette", jeu.role_vise())
	var b: Bois = Bois.creer(Tronc.new(PackedVector2Array([Vector2(0.0, 0.06), Vector2(0.5, 0.06)])), "prairie_arbre_b", 1.0, false, false)
	var oeil := jeu.joueur.oeil()
	recolte._ajouter(b, Transform3D(oeil.basis, oeil.origin - oeil.basis.z * 0.8))
	var kg := b.masse_bois_kg()
	recolte.saisir(b, b.global_transform * b.center_of_mass)
	recolte.appuyer()
	ok = _dire("Reçu dans le foyer (kg sur %.3f)" % kg, recolte.tenu == null and absf(machine.posee.bois_kg - kg) < 1e-6, machine.posee.bois_kg) and ok
	_fermer()
	return ok


## Le seau se remplit dans la mare, à deux pas du départ. Sur l'herbe, il se pose.
func test_seau_dans_la_mare(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var rivieres := jeu.planete.relief.rivieres
	var bord := jeu.au_bord_de_la_mare()
	var ok := _dire("À moins de 45 m du réveil (m)", bord.distance_to(jeu.reveil()) < 45.0, bord)
	var fond: float = rivieres.surface_m(rivieres.mare.x, rivieres.mare.y) - jeu.sol_m(rivieres.mare.x, rivieres.mare.y)
	ok = _dire("Profondeur (m)", fond > 0.35 and fond < 0.7, fond) and ok
	ok = _dire("Le bord est au sec", rivieres.surface_m(bord.x, bord.y) < jeu.sol_m(bord.x, bord.y), jeu.sol_m(bord.x, bord.y)) and ok
	ok = _dire("Deux seaux y attendent", jeu.poses.filter(func(p: Dictionary) -> bool: return p.quoi == "seau" and Vector2(p.est, p.nord).distance_to(bord) < 2.0).size() == 2, bord) and ok
	jeu.porte = {"quoi": "seau", "kg": 1.0, "eau_kg": 4.0}
	jeu.teleporter(bord.x, bord.y, jeu.sol_m(bord.x, bord.y) + 0.87)
	await _attendre(2)
	var vers := bord + (rivieres.mare - bord).normalized() * 2.0
	_regarder(jeu.point(vers.x, vers.y, jeu.sol_m(vers.x, vers.y)))
	await _attendre(1)
	jeu.cliquer()
	ok = _dire("Eau dans le seau (kg)", absf(jeu.porte.get("eau_kg", 0.0) - jeu.SEAU_EAU_KG) < 1e-9, jeu.porte) and ok
	jeu.teleporter(0.5, 2.0, jeu.sol_m(0.5, 2.0) + 0.87)
	_regarder(jeu.point(0.5, 3.2, jeu.sol_m(0.5, 3.2)))
	await _attendre(1)
	jeu.cliquer()
	ok = _dire("Sur l'herbe, il se pose", jeu.porte.is_empty(), jeu.porte) and ok
	_fermer()
	return ok


## Les bouts coupés d'un rondin se voient du dehors : leurs faces regardent vers l'extérieur.
func test_bouts_du_rondin(_arbre: SceneTree) -> bool:
	var mesh := Arbres.dessiner(Tronc.new(PackedVector2Array([Vector2(0.0, 0.1), Vector2(1.0, 0.1)])))
	var sommets: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var ok := true
	for i in sommets.size():
		ok = ok and (absf(normales[i].y) < 0.9 or normales[i].y * (sommets[i].y - 0.5) > 0.0)
	print("%s Les deux bouts regardent dehors" % ("ok    " if ok else "ECART "))
	return ok


## Une grotte : un filon de paroi donne son cuivre, le bouchon arrête le joueur, puis s'ouvre, et rien ne tombe hors du couloir.
func test_grotte_filons_et_bouchon(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	recolte.donner_outils()
	recolte.choisir("pioche")
	var g: Dictionary = jeu.planete.relief.grottes.liste[0]
	var b := Grottes.bouchon(g)
	var devant: Vector3 = g.points[b - 2]
	var derriere: Vector3 = g.points[b + 2]
	jeu.teleporter(devant.x, devant.y, devant.z + 0.95)
	var decor: Node3D = scene.get_node("Decor")
	# Le sol et le bouchon arrivent quand leurs calculs sont finis, plus ou moins vite selon l'ordinateur.
	for i in 2400:
		await _attendre(1)
		jeu.teleporter(devant.x, devant.y, devant.z + 0.95)
		var a_hauteur := jeu.point(devant.x, devant.y, devant.z + 1.3)
		if jeu._toucher(a_hauteur, -3.0 * jeu.joueur.up_direction) and jeu._toucher(a_hauteur, jeu.point(derriere.x, derriere.y, derriere.z + 1.3) - a_hauteur):
			break
		OS.delay_msec(10)
	await _attendre(30)
	var oeil: Vector3 = jeu.joueur.oeil().origin
	var but := jeu.point(derriere.x, derriere.y, derriere.z + 1.3)
	var v := jeu._toucher(oeil, (but - oeil) * 1.2)
	var t: Array = decor.piece_touchee(v.collider, v.shape) if v and v.collider.get_meta("role", "") == "decor" else []
	var ok := _dire("Le couloir est bouché", t and t[0].pieces[t[1]][0] == Blocs.nom(Blocs.BOUCHON), t[0].pieces[t[1]][0] if t else "")
	# Une machine qui frappe à 3000 J : le bouchon finit par tomber en morceaux.
	var gros := Outil.pioche()
	var coups := 0
	var ecartes := 0
	var h := RandomNumberGenerator.new()
	h.seed = 1
	var ouvert := false
	while coups + ecartes < 400 and not ouvert:
		var vise := but + jeu.joueur.up_direction * h.randf_range(-0.9, 1.2) + jeu.joueur.global_basis.x * h.randf_range(-1.0, 1.0)
		v = jeu._toucher(oeil, (vise - oeil) * 1.2)
		if v and v.collider is Bloc and not v.collider.ancre and v.collider.mass < 49.0:
			# Ce que deux bras soulèvent, on l'écarte derrière soi au lieu de taper dedans.
			var loin: Vector3 = g.points[b - 5]
			v.collider.global_position += jeu.point(loin.x, loin.y, loin.z + 1.0) - v.collider.global_transform * v.collider.center_of_mass
			v.collider.linear_velocity = Vector3.ZERO
			ecartes += 1
		elif v:
			_regarder(vise)
			gros.vitesse_m_s = sqrt(2.0 * 3000.0 / gros.tete_kg)
			recolte.frapper(gros, v)
			coups += 1
		await _attendre(3)
		# Les gros déblais restent par terre : on regarde si l'on peut passer par-dessus.
		ouvert = jeu._toucher(oeil + 0.5 * jeu.joueur.up_direction, but - oeil).is_empty()
	await _attendre(240)
	ok = _dire("Ouvert en coups de 3000 J, et cailloux écartés", ouvert, [coups, ecartes]) and ok
	var libres := recolte.vivants.filter(func(r: RigidBody3D) -> bool: return not r.ancre and r is Bloc and r.rang >= Blocs.BOUCHON)
	var perdus := libres.filter(func(r: RigidBody3D) -> bool: return jeu.reperer(r.global_transform * r.center_of_mass).z < derriere.z - 0.6)
	ok = _dire("Morceaux tombés sous le sol, sur %d" % libres.size(), perdus.is_empty() and libres.size() > 3, perdus.size()) and ok
	# Un caillou poussé à travers le sol, comme sous un gros bloc : il ressort, entier.
	var caillou: Bloc = libres.reduce(func(x: Bloc, y: Bloc) -> Bloc: return x if x.mass < y.mass else y)
	var haut := jeu.joueur.up_direction
	var kg := caillou.mass
	var sol := jeu._toucher(jeu.point(devant.x, devant.y, devant.z + 1.0), -3.0 * haut)
	caillou.global_position += sol.position + 0.1 * haut - caillou.global_transform * caillou.center_of_mass
	caillou.linear_velocity = Vector3.ZERO
	caillou.sleeping = false
	await _attendre(2)
	caillou.global_position -= 0.25 * haut
	caillou.linear_velocity = -6.0 * haut
	await _attendre(60)
	var dessus: float = (caillou.global_transform * caillou.center_of_mass - sol.position).dot(haut)
	ok = _dire("Poussé sous le sol, un caillou ressort (m)", dessus > -0.1 and caillou.mass == kg, dessus) and ok
	_fermer()
	return ok
