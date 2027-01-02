extends SceneTree
## Un robot joue la partie, du réveil à la lumière, avec les touches et les clics du joueur.
## Il ne triche que sur la marche : il saute d'un endroit à l'autre.
## godot --headless --fixed-fps 60 --path . --script res://tests/partie_auto.gd -- [réglage 0, 1 ou 2] [dossier de captures]
## Sans réglage : les trois parties à la fois, chacune dans son programme. Code de sortie : 0 si tout va au bout.

const Jeu := preload("res://monde/jeu.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Bateau := preload("res://monde/bateau.gd")
const Joueur := preload("res://monde/joueur.gd")
const Mine := preload("res://monde/mine.gd")
const Archipel := preload("res://monde/archipel.gd")
const Preferences := preload("res://monde/preferences.gd")
const Formes := preload("res://monde/formes.gd")
const Recolte := preload("res://monde/recolte.gd")
const Bois := preload("res://monde/bois.gd")
const Bloc := preload("res://monde/bloc.gd")
const Arbres := preload("res://monde/arbres.gd")

const PORTABLE_KG := 46.0
const CHANTIER := Vector2(-19.0, -1.4)  # où la première machine se pose
const REGLAGES := ["départ", "feu fort", "gros cylindre"]

var scene: Node
var jeu: Jeu
var menu: Node
var recolte: Recolte
var joueur: Joueur
var reglage := 0
var captures := ""
var etape := ""
var debut_ms := Time.get_ticks_msec()
var pas := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_les_trois()
		return
	reglage = int(args[0])
	captures = args[1] if args.size() > 1 else ""
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	scene.get_node("MondeBleu").fichier = "user://auto_plan_%d.json" % reglage
	menu = scene.get_node("Menu")
	Preferences.fichier = "user://auto_preferences_%d.cfg" % reglage
	menu.parties.dossier = "user://auto_parties_%d/" % reglage
	_effacer()
	root.add_child(scene)
	recolte = scene.get_node("Recolte")
	joueur = scene.get_node("Atelier/Joueur")
	# Sans fenêtre, inutile de découper le paysage : les parties avec fenêtre le font.
	scene.get_node("Planete").set_process(DisplayServer.get_name() != "headless")
	physics_frame.connect(func() -> void: pas += 1)
	_jouer()


func _les_trois() -> void:
	var tuyaux: Array[Dictionary] = []
	for i in REGLAGES.size():
		tuyaux.append(OS.execute_with_pipe(OS.get_executable_path(), ["--headless", "--fixed-fps", "60",
				"--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/partie_auto.gd", "--", str(i)], false))
	var ouverts := range(REGLAGES.size())
	while ouverts:
		await create_timer(0.2).timeout
		for i: int in ouverts.duplicate():
			var f: FileAccess = tuyaux[i].stdio
			while true:
				var ligne := f.get_line()
				if ligne.is_empty():
					break
				if not ligne.contains("Godot Engine"):
					print("[%s] %s" % [REGLAGES[i], ligne])
			if not OS.is_process_running(tuyaux[i].pid):
				ouverts.erase(i)
	var reussies := 0
	for t in tuyaux:
		reussies += int(OS.get_process_exit_code(t.pid) == 0)
	print("PARTIE AUTOMATIQUE : %d sur %d du début à la fin, en %.0f s" % [reussies, tuyaux.size(), (Time.get_ticks_msec() - debut_ms) / 1000.0])
	quit(0 if reussies == tuyaux.size() else 1)


func _effacer() -> void:
	var fichiers := [scene.get_node("MondeBleu").fichier]
	if DirAccess.dir_exists_absolute(menu.parties.dossier):
		for f in DirAccess.get_files_at(menu.parties.dossier):
			fichiers.append(menu.parties.dossier + f)
	for f: String in fichiers:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


# --- Les gestes ---

func _touche(code: Key, bas := true, maj := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = bas
	e.shift_pressed = maj
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _taper(code: Key, maj := false) -> void:
	_touche(code, true, maj)
	await _attendre(1)
	_touche(code, false)
	await _attendre(1)


func _attendre(nb: int) -> void:
	for i in nb:
		await physics_frame


## Attend une condition, en temps de jeu. Sinon la partie est bloquée ici.
func _jusqu_a(condition: Callable, limite_s: float, quoi: String) -> bool:
	for i in roundi(limite_s * 60.0):
		if condition.call():
			return true
		await physics_frame
	_bloque(quoi)
	return false


func _bloque(quoi: String) -> void:
	print("BLOQUÉ à « %s » : %s (en main %s, visé « %s », joueur en %s)" % [etape, quoi, jeu.porte, jeu.role_vise(), jeu.reperer(joueur.global_position)])
	_photo("bloque")
	quit(1)
	await create_timer(1000.0).timeout


func _verifier(vrai: bool, quoi: String) -> void:
	if not vrai:
		await _bloque(quoi)


func _regarder(point: Vector3) -> void:
	var haut := joueur.up_direction as Vector3
	var a_plat := point - joueur.oeil().origin
	a_plat -= haut * a_plat.dot(haut)
	if a_plat.length() > 0.01:
		joueur.global_basis = Basis.looking_at(a_plat.normalized(), haut)
	var trajet := point - (joueur.get_node("Camera") as Node3D).global_position
	joueur.get_node("Camera").rotation.x = asin(clampf(trajet.normalized().dot(haut), -0.99, 0.99))


## Se poste à côté d'un endroit et le regarde.
func _aller(point: Vector3, recul := 1.2) -> void:
	var ici := jeu.reperer(point)
	jeu.teleporter(ici.x, ici.y - recul, maxf(jeu.sol_m(ici.x, ici.y - recul), -1.2) + 0.9)
	await _attendre(2)
	_regarder(jeu.point(ici.x, ici.y, ici.z))  # le monde a pu être recentré
	await _attendre(1)


func _cliquer() -> void:
	joueur.cliquer()
	await _attendre(1)


func _photo(nom: String) -> void:
	if captures and DisplayServer.get_name() != "headless":
		await _attendre(40)
		await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [captures, nom])


func _dire(nom: String) -> void:
	etape = nom
	print("%5.0f s  %6.0f s de jeu  %s" % [(Time.get_ticks_msec() - debut_ms) / 1000.0, pas / 60.0, nom])


# --- Les tâches ---

func _ramasser(quoi: String, kg: float) -> void:
	var d := jeu.depots[0]
	while d.stock[quoi] < kg:
		var proche: Dictionary = {}
		var distance := 200.0
		for p in jeu.poses:
			var e := Vector2(p.est - d.est, p.nord - d.nord).length()
			if p.quoi == "cuivre" and p.kg > 3.0:
				continue  # celles de la mine, encore sous l'eau
			if p.quoi == quoi and e < distance:
				distance = e
				proche = p
		if proche.is_empty() and quoi == "bois":
			await _couper(Vector2(d.est, d.nord), _au_depot)
			continue
		await _verifier(not proche.is_empty(), "plus de %s" % quoi)
		await _prendre(proche)
		await _deposer()


func _prendre(p: Dictionary) -> void:
	await _aller(p.noeud.global_position + joueur.up_direction * 0.05, 0.8)
	await _cliquer()
	await _verifier(jeu.porte.get("quoi", "") == p.quoi, "impossible de ramasser %s" % p.quoi)


func _deposer() -> void:
	var d := jeu.depots[0]
	await _aller(jeu.point(d.est, d.nord - 2.0, jeu.sol_m(d.est, d.nord - 2.0)))
	await _cliquer()
	await _verifier(jeu.porte.is_empty(), "impossible de poser")


func _outil(nom: String) -> void:
	if nom not in recolte.possedes:
		await _aller(recolte.outils_poses[nom].global_position + joueur.up_direction * 0.5)
		recolte.utiliser()
		await _verifier(nom in recolte.possedes, "impossible de prendre la %s" % nom)
	recolte.choisir(nom)


## Ce que le chantier demande, amené autour de lui : rondins, morceaux de roche et de cuivre.
func _amasser(cout: Dictionary) -> void:
	for quoi: String in cout:
		for essai in 40:
			if jeu.matieres_autour(CHANTIER.x, CHANTIER.y)[quoi] >= cout[quoi]:
				break
			if quoi == "bois":
				await _couper(Vector2.ZERO, _au_chantier)
			else:
				await _casser(quoi, cout[quoi] - jeu.matieres_autour(CHANTIER.x, CHANTIER.y)[quoi], essai)
		await _verifier(jeu.matieres_autour(CHANTIER.x, CHANTIER.y)[quoi] >= cout[quoi], "pas assez de %s" % quoi)


## Un bloc : la pioche dans ses fentes, jusqu'à en détacher assez, puis le chantier.
func _casser(quoi: String, kg: float, tour: int) -> void:
	await _outil("pioche")
	var blocs := recolte.vivants.filter(func(v: RigidBody3D) -> bool: return v is Bloc and v.ancre and Recolte._matieres_kg(v)[quoi] > 5.0)
	await _verifier(not blocs.is_empty(), "plus de bloc de %s" % quoi)
	var avant := recolte.vivants.duplicate()
	var bloc: Bloc = blocs[tour % blocs.size()]  # coincé devant l'un, il passe au suivant
	var libres := func() -> Array: return recolte.vivants.filter(func(v: RigidBody3D) -> bool:
		return v is Bloc and v not in avant and not v.ancre and v.mass < PORTABLE_KG and Recolte._matieres_kg(v)[quoi] > 0.0)
	var poids := func() -> float: return libres.call().reduce(func(a: float, v: RigidBody3D) -> float: return a + Recolte._matieres_kg(v)[quoi], 0.0)
	var coups := 0
	while poids.call() < kg and coups < 20 and is_instance_valid(bloc) and not bloc.is_queued_for_deletion():
		# La fente qui tient encore la mieux en vue, autour d'un morceau de la bonne matière.
		var milieu := jeu.reperer(bloc.global_transform * bloc.center_of_mass)
		var ou := Vector2(milieu.x, milieu.y) + Vector2.from_angle(tour * 2.4) * 1.9
		jeu.teleporter(ou.x, ou.y, jeu.sol_m(ou.x, ou.y) + 0.9)
		await _attendre(3)
		var oeil := joueur.oeil().origin
		var vise := Vector3.INF
		var mieux := 0.12
		for n in bloc.sim.joints.size():
			var fente: Dictionary = bloc.sim.joints[n]
			var utile := [fente.a, fente.b].any(func(m: int) -> bool: return m >= 0 and m in bloc.sim.presents and bloc.sim.morceaux[m].matiere == ["pierre", "cuivre"].find(quoi))
			if not bloc.sim.tient(n):
				continue
			for p: Vector3 in fente.points:
				var loin := bloc.global_transform * p - oeil
				var touche := jeu._toucher(oeil, loin * 1.1)
				var ecart: float = touche.position.distance_to(oeil + loin) + (0.0 if utile else 0.06) if touche and touche.collider == bloc else INF
				if ecart < mieux:
					mieux = ecart
					vise = oeil + loin
		if not vise.is_finite():
			break
		_regarder(vise)
		coups += 1
		await _coup()
	await _attendre(60)
	print("         %s : %.0f kg en %d coups de pioche" % [quoi, poids.call(), coups])
	for v: Bloc in libres.call():
		await _porter(v, _au_chantier)
	recolte.choisir("")


## Il saute avec ce qu'il tient : c'est la marche qu'il ne fait pas.
func _porter(v: RigidBody3D, livrer: Callable) -> void:
	await _aller(v.global_transform * v.center_of_mass, 1.0)
	var avant_kg := recolte.sac_kg()
	recolte.saisir(v, v.global_transform * v.center_of_mass)
	if recolte.sac_kg() > avant_kg:
		return  # un petit morceau, dans le sac
	await _verifier(recolte.tenu == v, "impossible de saisir un morceau")
	recolte.lacher()
	await livrer.call(v)


func _tenir_la(v: RigidBody3D) -> void:
	v.global_position += joueur.oeil().origin - joueur.oeil().basis.z * 1.4 - v.global_transform * v.center_of_mass
	recolte.saisir(v, v.global_transform * v.center_of_mass)
	await _attendre(1)


func _au_chantier(v: RigidBody3D) -> void:
	await _aller(jeu.point(CHANTIER.x, CHANTIER.y, jeu.sol_m(CHANTIER.x, CHANTIER.y)), 3.0)
	await _tenir_la(v)
	recolte.lacher()
	await _attendre(30)


func _au_depot(v: RigidBody3D) -> void:
	var avant_kg: float = jeu.depots[0].stock.bois
	await _aller(jeu.depots[0].tas.bois.global_position, 1.8)
	await _tenir_la(v)
	recolte.appuyer()
	await _verifier(jeu.depots[0].stock.bois > avant_kg + 1.0, "le rondin n'entre pas au dépôt")


## Un arbre : la hache, la chute, le débit en morceaux qu'on peut porter, puis la livraison.
func _couper(centre: Vector2, livrer: Callable) -> void:
	await _outil("hache")
	for a in jeu.arbres:
		if not a.noeud or Vector2(a.est, a.nord).distance_to(centre) > 70.0:
			continue
		var avant := recolte.vivants.duplicate()
		# Le tronc n'est pas droit : viser son axe à un mètre, pas l'aplomb du pied.
		var axe := Arbres.tronc("prairie_arbre_b", a.noeud.get_child(1).scale.x).axe_en(1.0)
		var vise := jeu.reperer(a.noeud.global_transform * Vector3(axe.x, 1.0, axe.y))
		await _aller(jeu.point(vise.x, vise.y, vise.z), 1.6)
		for i in 40:
			_regarder(jeu.point(vise.x, vise.y, vise.z))
			await _coup()
			if recolte.vivants.size() > avant.size() + 1:
				break
		var bois := func() -> Array: return recolte.vivants.filter(func(v: RigidBody3D) -> bool: return v is Bois and not v.ancre and v not in avant)
		await _verifier(bois.call().size() == 1, "l'arbre ne tombe pas")
		await _attendre(360)
		# Débiter par un bout jusqu'à pouvoir tout soulever.
		for essai in 300:
			var lourds: Array = bois.call().filter(func(v: RigidBody3D) -> bool: return v.mass > PORTABLE_KG)
			if lourds.is_empty():
				break
			var b: Bois = lourds[0]
			var t: Object = b.sim
			var y: float = t.bas_m + (t.haut_m - t.bas_m) * minf(0.5, 0.8 * PORTABLE_KG / b.mass)
			var nb := recolte.vivants.size()
			var ou := func() -> Vector3: return b.global_transform * Vector3(t.axe_en(y).x, y, t.axe_en(y).y)
			await _aller(ou.call(), 1.0)
			for i in 20:
				_regarder(ou.call())
				await _coup()
				if recolte.vivants.size() > nb:
					break
			await _verifier(recolte.vivants.size() > nb, "le tronc ne se débite pas")
			await _attendre(60)
		for b: Bois in bois.call():
			await _porter(b, livrer)
		recolte.choisir("")
		return
	await _bloque("plus d'arbres")


func _coup() -> void:
	recolte.appuyer()
	await _attendre(26)
	recolte.relacher()
	await _attendre(26)


## Devant une eau où plonger le seau : le creux de la mine, ou le bord de la mer.
func _au_bord_de_l_eau(mer: bool) -> void:
	if not mer:
		joueur.velocity = Vector3.ZERO
		joueur.global_position = jeu.mine.global_transform * Vector3(0.0, Mine.SEUIL_M + 0.9, -5.6)
		await _attendre(2)
		_regarder(jeu.mine.global_transform * Vector3(0.0, 1.0, -7.1))
		await _attendre(1)
		return
	var ou := jeu.archipel().cale
	while jeu.sol_m(ou.x, ou.y) > -0.5:
		ou += jeu.archipel().rivage * 0.5
	await _aller(jeu.point(ou.x, ou.y, jeu.sol_m(ou.x, ou.y)))


func _apporter_eau(cible: Callable, seaux: int, mer := false) -> void:
	for i in seaux:
		var seau: Dictionary = {}
		for p in jeu.poses:
			if p.quoi == "seau" and (seau.is_empty() or _loin(p.noeud, cible.call()) < _loin(seau.noeud, cible.call())):
				seau = p
		await _prendre(seau)
		await _au_bord_de_l_eau(mer)
		await _cliquer()
		await _verifier(jeu.porte.eau_kg > 9.0, "le seau ne se remplit pas")
		await _aller_machine(cible.call())
		await _cliquer()
		await _verifier(jeu.porte.eau_kg < 1.0, "l'eau n'entre pas dans la machine")
		await _aller(jeu.point(seau.est, seau.nord, seau.alt))
		await _cliquer()
		await _verifier(jeu.porte.is_empty(), "le seau ne se pose pas")


func _loin(noeud: Node3D, m: Node3D) -> float:
	return noeud.global_position.distance_to(m.global_position)


func _apporter_bois(cible: Callable) -> void:
	await _ramasser("bois", 10.0)
	await _prendre_au_tas("bois")
	await _aller_machine(cible.call())
	await _cliquer()
	await _verifier(jeu.porte.is_empty(), "le bois n'entre pas dans la machine")


## Un rondin entier dans le foyer, coupé exprès s'il n'en traîne plus.
func _apporter_rondin(cible: Callable) -> void:
	var rondins := func() -> Array: return recolte.vivants.filter(func(v: RigidBody3D) -> bool: return v is Bois and not v.ancre and v.mass < PORTABLE_KG and _loin(v, cible.call()) < 20.0)
	if rondins.call().is_empty():
		await _couper(Vector2.ZERO, _au_chantier)
	var v: RigidBody3D = rondins.call()[0]
	await _aller_machine(cible.call())
	await _tenir_la(v)
	recolte.appuyer()
	await _verifier(cible.call().posee.bois_kg > 1.0, "le rondin n'entre pas dans la machine")


func _prendre_au_tas(quoi: String) -> void:
	var tas: Node3D = jeu.depots[0].tas[quoi]
	await _aller(tas.global_position + joueur.up_direction * 0.05)
	await _cliquer()
	await _verifier(jeu.porte.get("quoi", "") == quoi, "impossible de prendre au tas")


## Devant la machine, face à elle, où qu'elle soit.
func _aller_machine(m: Node3D) -> void:
	var haut := Vector3.UP * 0.4
	var devant := jeu.reperer(m.global_transform * Vector3(0.0, 0.0, 1.8))
	jeu.teleporter(devant.x, devant.y, maxf(jeu.sol_m(devant.x, devant.y), -1.3) + 0.9)
	await _attendre(2)
	_regarder(m.global_transform * haut)
	await _attendre(1)


func _regler() -> void:
	await _taper(KEY_TAB)
	var bleu := jeu.bleu
	await _verifier(bleu.visible, "le monde bleu ne s'ouvre pas")
	await _verifier(bleu.plan.pieces.is_empty(), "la feuille bleue n'est pas vide au départ")
	(scene.get_node("MondeBleu/Bande/Barre").boutons["poser avec_pompe"] as Button).pressed.emit()
	await _verifier(not bleu.plan.pieces.is_empty(), "le modèle ne se pose pas")
	for id: String in bleu.plan.pieces.keys():
		var piece: Dictionary = bleu.plan.pieces[id]
		match [reglage, piece.type]:
			[1, "foyer"]:
				bleu.plan.regler(id, "feu", 7.0)
			[2, "cylindre"]:
				bleu.plan.regler(id, "diametre_m", 0.12)
			[2, "foyer"]:
				bleu.plan.regler(id, "feu", 5.0)
	await _attendre(60)
	await _photo("02_monde_bleu")
	await _taper(KEY_TAB)
	await _verifier(not bleu.visible, "le monde bleu ne se ferme pas")


func _demarrer(cible: Callable) -> void:
	await _aller_machine(cible.call())
	await _jusqu_a(func() -> bool: return cible.call().posee.niveau() > 0.3, 20.0, "la chaudière ne se remplit pas")
	await _taper(KEY_E)
	await _verifier(cible.call().posee.allumee, "le feu ne prend pas")
	_touche(KEY_T)
	await _jusqu_a(func() -> bool: return cible.call().posee.surpression_pa() > 1.2e5, 200.0, "la pression ne monte pas")
	_touche(KEY_T, false)
	for essai in 4:
		await _aller_machine(cible.call())
		await _taper(KEY_E)
		await _attendre(60 * 8)
		if absf(cible.call().posee.vitesse_rad_s()) > 2.0:
			return
	await _bloque("la machine ne démarre pas")


func _jouer() -> void:
	await _attendre(5)
	menu.nouvelle.pressed.emit()
	menu.suite.pressed.emit()
	menu.monde.graine.text = str([8, 21, 1234][reglage])  # un monde différent par partie
	menu.creer.pressed.emit()
	await _attendre(30)
	await _verifier(jeu.en_cours and not paused, "la partie ne commence pas")
	_dire("réveil")
	await _photo("01_reveil")

	_dire("ramasser")
	await _regler()
	var cout := MachinePosee.cout_kg(jeu.plan_voulu())
	await _amasser(cout)
	await _photo("03_chantier")

	_dire("poser la machine")
	jeu.teleporter(-19.0, -4.0, jeu.sol_m(-19.0, -4.0) + 0.9)
	_regarder(jeu.point(-19.0, 3.0, 30.8))
	var autour := jeu.matieres_autour(CHANTIER.x, CHANTIER.y)
	await _taper(KEY_B)
	await _photo("04_fantome")
	await _cliquer()
	await _verifier(jeu.machines.size() == 1, "la machine ne se pose pas")
	var apres := jeu.matieres_autour(CHANTIER.x, CHANTIER.y)
	for quoi: String in cout:
		await _verifier(absf(autour[quoi] - cout[quoi] - apres[quoi]) < 1e-4, "la machine n'a pas coûté le juste poids de %s" % quoi)
	await _verifier(jeu.machine_de_la_pompe() != null, "la machine est trop loin de la pompe")
	var a_la_mine := func() -> Node3D: return jeu.machines[0]
	await _apporter_rondin(a_la_mine)
	await _apporter_eau(a_la_mine, 2)
	await _demarrer(a_la_mine)
	await _photo("05_machine")

	_dire("vider la mine")
	var avant := jeu.mine.galerie.hauteur_m()
	await _verifier(not await _traverser(), "on entre dans la mine sans la vider")
	await _recharger()
	await _aller_machine(jeu.machines[0])
	if absf(jeu.machines[0].posee.vitesse_rad_s()) < 2.0:
		await _taper(KEY_E)
	_touche(KEY_T)
	await _jusqu_a(func() -> bool: return jeu.mine.galerie.hauteur_m() < 1.35, 400.0, "l'eau ne descend pas assez")
	_touche(KEY_T, false)
	print("         eau de %.2f à %.2f m, machine à %.0f W" % [avant, jeu.mine.galerie.hauteur_m(), jeu.machines[0].posee.travail_livre_j / (pas / 60.0)])
	await _verifier(await _traverser(), "le couloir ne passe pas à pied")
	await _photo("06_mine")

	_dire("prendre le cuivre")
	await _finir(cout)


func _finir(cout: Dictionary) -> void:
	for i in 12:
		var p: Dictionary = jeu.poses.filter(func(o: Dictionary) -> bool: return o.quoi == "cuivre" and o.kg > 3.0)[0]
		_regarder(p.noeud.global_position + joueur.up_direction * 0.04)
		var ici := jeu.mine.global_transform.affine_inverse() * (p.noeud.global_position as Vector3)
		joueur.global_position = jeu.mine.global_transform * Vector3(ici.x * 0.6, Mine.SEUIL_M + 0.9, ici.z + 0.9)
		await _attendre(2)
		_regarder(p.noeud.global_position + joueur.up_direction * 0.04)
		await _attendre(1)
		await _cliquer()
		await _verifier(jeu.porte.get("quoi", "") == "cuivre", "la pépite ne se prend pas")
		await _deposer()
	await _aller_machine(jeu.machines[0])
	var avant_kg: float = jeu.matieres_autour(CHANTIER.x, CHANTIER.y).pierre
	await _taper(KEY_X)
	await _verifier(jeu.machines.is_empty() and absf(jeu.matieres_autour(CHANTIER.x, CHANTIER.y).pierre - avant_kg - cout.pierre) < 1e-4, "le démontage ne rend pas tout")

	await _prendre_la_mer(cout)


func _prendre_la_mer(cout: Dictionary) -> void:
	var bateau_cout: Dictionary = Bateau.COUT
	_dire("construire le bateau")
	for quoi: String in bateau_cout:
		await _ramasser(quoi, bateau_cout[quoi])
	await _aller(jeu._cale.global_position + joueur.up_direction * 0.3, 2.2)
	await _photo("07_cale")
	await _taper(KEY_E)
	await _verifier(jeu.bateau != null, "le bateau ne se construit pas")
	for quoi: String in cout:
		await _ramasser(quoi, cout[quoi])
	await _pres_du_bateau()
	await _taper(KEY_B)
	await _cliquer()
	await _verifier(jeu.bateau.machine != null, "la machine ne va pas dans le bateau")
	var a_bord := func() -> Node3D: return jeu.bateau.machine
	await _apporter_bois(a_bord)
	await _apporter_eau(a_bord, 2, true)
	await _demarrer(a_bord)
	await _photo("08_bateau")

	_dire("traverser")
	await _pres_du_bateau()
	await _taper(KEY_E)
	await _verifier(jeu.a_bord, "on ne monte pas à bord")
	var depart := jeu.duree_s
	_touche(KEY_W)
	await _naviguer()
	_touche(KEY_W, false)
	print("         traversée en %.1f min, %.2f m/s, enfoncé de %.2f m" % [_temps_traversee_s / 60.0, 700.0 / _temps_traversee_s, jeu.bateau.coque.enfoncement_m()])
	await _photo("10_rocher")

	_dire("allumer la lumière")
	_regarder(jeu.bateau.global_transform * Vector3(0.0, 1.5, -20.0))
	await _taper(KEY_E)
	await _verifier(not jeu.a_bord, "on ne descend pas du bateau")
	await _verifier(jeu.reperer(joueur.global_position).z > -1.5, "on descend trop au large")
	var phare: Node3D = null
	for n: Node3D in jeu._ancres:
		if n.get_meta("role", "") == "phare":
			phare = n
	# À pied depuis l'eau jusqu'à la tour, pour de vrai.
	_touche(KEY_W)
	for i in 60 * 120:
		_regarder(phare.global_position + joueur.up_direction * 1.6)
		await _attendre(1)
		if jeu.role_vise() == "phare":
			break
	_touche(KEY_W, false)
	await _verifier(jeu.role_vise() == "phare", "on n'atteint pas la tour à pied")
	await _taper(KEY_E)
	await _verifier(jeu.lumiere_allumee, "la lumière ne s'allume pas")
	await _photo("11_fin")
	await _continuer_apres()
	_dire("FIN : partie finie du début à la fin")
	jeu.en_cours = false
	_effacer()
	quit(0)


var _temps_traversee_s := 0.0


func _naviguer() -> void:
	var b := jeu.bateau
	var photo := true
	_touche(KEY_T)
	for i in 60 * 900:
		var vers := jeu.archipel().phare - Vector2(b.est, b.nord)
		var ecart := b.avant().angle_to(vers)
		_touche(KEY_D, ecart < -0.03)
		_touche(KEY_A, ecart > 0.03)
		await _attendre(1)
		_temps_traversee_s += jeu.pas_par_image / 60.0
		if photo and vers.length() < 400.0:
			photo = false
			await _photo("09_en_mer")
		if b.coque.echoue and vers.length() < 80.0:
			for k: Key in [KEY_D, KEY_A, KEY_T]:
				_touche(k, false)
			return
	await _bloque("le bateau n'arrive pas : il reste %.0f m" % (jeu.archipel().phare - Vector2(b.est, b.nord)).length())


func _pres_du_bateau() -> void:
	var b := jeu.bateau
	var ou := jeu.reperer(b.global_transform * Vector3(2.2, 0.0, 1.9))
	jeu.teleporter(ou.x, ou.y, maxf(jeu.sol_m(ou.x, ou.y), -1.3) + 0.9)
	await _attendre(2)
	_regarder(b.global_transform * Vector3(0.7, 0.3, 1.9))
	await _attendre(1)


## Marche tout droit dans la mine, depuis l'entrée. Vrai si on arrive dans la salle.
func _traverser() -> bool:
	var m := jeu.mine
	joueur.velocity = Vector3.ZERO
	joueur.global_position = m.global_transform * Vector3(0.0, Mine.SEUIL_M + 0.9, -Mine.RAMPE.y - 0.3)
	_touche(KEY_W)
	var arrive := false
	for i in 60 * 14:
		_regarder(m.global_transform * Vector3(0.0, Mine.SEUIL_M + 1.4, -Mine.BOUT))
		await _attendre(1)
		if -(m.global_transform.affine_inverse() * joueur.global_position).z > Mine.SALLE + 0.5:
			arrive = true
			break
	_touche(KEY_W, false)
	return arrive


## Sauvegarde, tout est effacé, puis recharge : la partie est la même.
func _recharger() -> void:
	var avant := jeu.etat()
	jeu.sauvegarder()
	# Ce que le fichier contient : Godot relit certains nombres avec 1 au dernier chiffre (1e-13 kg).
	var ecrit: Dictionary = JSON.parse_string(JSON.stringify(avant, "", true, true))
	jeu.commencer({"monde": {"graine": 99}})  # un autre monde entre-temps
	await _attendre(5)
	await _verifier(jeu.charger(), "la sauvegarde ne se relit pas")
	await _attendre(5)
	var apres := jeu.etat()
	await _verifier(avant.poses.size() == apres.poses.size() and ecrit.depots == apres.depots
			and str(avant.coupes) == str(apres.coupes) and avant.machines.size() == apres.machines.size()
			and avant.plan == apres.plan and absf(avant.mine_eau_kg - apres.mine_eau_kg) < 30.0, "la partie rechargée est différente")


## Après la fin, le jeu continue : on rentre, et on peut encore poser une machine.
func _continuer_apres() -> void:
	await _attendre(60)
	await _taper(KEY_H)
	await _attendre(30)
	await _verifier(jeu.reperer(joueur.global_position).length() < 60.0 and jeu.en_cours, "impossible de rentrer au départ")
	await _photo("12_apres")
	jeu.sauvegarder()
	await _verifier(jeu.charger() and jeu.lumiere_allumee and jeu.bateau != null, "la fin n'est pas gardée")
