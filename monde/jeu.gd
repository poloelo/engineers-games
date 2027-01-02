extends Node3D
## La partie : ce qu'on ramasse, les dépôts, la brouette, les machines posées, la mine, le bateau,
## la lumière, et la sauvegarde.
## Tout est placé en (est, nord, altitude) autour de l'atelier, en 64 bits, et suit le recentrage.
##
## Simplifications :
## - Ce qu'on pose reste où on le pose, sans rouler ni s'empiler.
## - Loin du joueur, une machine et ce qu'elle entraîne sont en pause, comme les objets.
## - Les vagues ramènent le nageur, mais ne poussent pas le bateau.
## - Le bateau est à l'ancre quand personne n'est à bord.

signal evenement(nom: String)  ## Pour les sons : prise, pose, coup, chute, refus, construit, lumiere
signal finie
signal aspect_change  ## Le personnage a changé d'allure.

const Planete := preload("res://monde/planete.gd")
const Joueur := preload("res://monde/joueur.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Position := preload("res://monde/position.gd")
const Relief := preload("res://monde/relief.gd")
const Archipel := preload("res://monde/archipel.gd")
const Formes := preload("res://monde/formes.gd")
const Mine := preload("res://monde/mine.gd")
const Machine := preload("res://monde/machine.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Bateau := preload("res://monde/bateau.gd")
const Coque := preload("res://sim/coque.gd")
const Reglages := preload("res://monde/reglages.gd")
const Plan := preload("res://sim/plan.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Aspect := preload("res://monde/aspect.gd")
const Forge := preload("res://monde/forge.gd")
const Etagere := preload("res://sim/etagere.gd")

const PORTEE_M := 3.2
const UNITE_KG := {"bois": 10.0, "pierre": 15.0, "cuivre": 2.0}
const SEAU_KG := 1.0
const SEAU_EAU_KG := 10.0
const PEPITE_MINE_KG := 4.0

const ATELIER := Vector2(5.0, 1.0)
const DEPOT_RAYON_M := 9.0
const CHANTIER_M := 45.0  # une machine se pose jusque-là d'un dépôt
const MOUILLAGE_M := 120.0  # du bateau au dépôt de la plage
const MINE := Vector3(-22.0, 2.0, 0.3)  # est, nord, cap
const POMPE_PORTEE_M := 9.0
const MACHINES_MAX := 4
const FORGE_M := 8.5  # de l'atelier
const FORGE_DOS := Vector2(0.5, -0.87)  # dos au soleil : il y fait sombre, on voit le métal rougir
const BROUETTE_MAX_KG := 150.0
const CHUTE_MAX_M := 1000.0  # plus haut que tout ce qui se grimpe
const DISTANCE_ACTIVE_M := 1900.0

const COURANT_M_S := 0.25  # vers la plage
const VAGUES_M_S := 0.9  # sur un nageur seulement
const ABRI_M := 160.0  # autour du rocher de la lumière

const PAS_VITE := 4  # touche T
const PAS_DERIVE := 16  # touche T, en panne au large
const CALCUL_MAX_S := 0.008
const SAUVEGARDE_S := 60.0

@export var planete: Planete
@export var joueur: Joueur
@export var bleu: MondeBleu

var fichier := ""  ## Où cette partie se garde. Vide : nulle part. Voir monde/parties.gd.
var nom := ""
var personnage := Aspect.lire({})  ## Voir monde/aspect.gd.
var en_cours := false

var porte := {}  ## Ce que le joueur a en main : {quoi, kg}, et eau_kg pour un seau.
var poses: Array[Dictionary] = []  ## {quoi, kg, est, nord, alt, noeud}
var arbres: Array[Dictionary] = []
var depots: Array[Dictionary] = []
var brouette := {}
var pousse_brouette := false
var machines: Array[Machine] = []
var mine: Mine
var forge: Forge
var bateau: Bateau
var a_bord := false
var lumiere_allumee := false
var duree_s := 0.0
var pose_en_cours := false  ## Le joueur choisit où poser sa machine.
var pose_ici := Vector4.ZERO  ## est, nord, altitude, cap
var pose_a_bord := false
var pas_par_image := 1
var charge_kg := 0.0  ## Ce que le joueur porte ou tire en plus, hors de ce fichier.
var annexes: Dictionary[String, Node] = {}  ## D'autres parties du jeu, gardées avec la partie : vider(), commencer(etat), etat().

var _ancres: Dictionary[Node3D, Vector4] = {}  ## est, nord, altitude, cap
var _origine_objets: Array[Dictionary] = []
var _sauvee_s := 0.0
var _cale: Node3D


func _ready() -> void:
	joueur.jeu = self
	planete.recentre.connect(func(_d: Vector3) -> void: _replacer())
	_origine_objets = _etat_objets()
	commencer({})
	en_cours = false


# --- Se repérer ---

## Un point près de la cale : x le long du rivage, y vers l'intérieur des terres.
func plage(x: float, y: float) -> Vector2:
	var a := archipel()
	return a.cale + a.rivage.orthogonal() * x - a.rivage * y


func archipel() -> Archipel:
	return planete.relief.archipel


func point(est: float, nord: float, alt: float) -> Vector3:
	var d := Relief.direction(est, nord)
	var r := Relief.RAYON_M + alt
	return planete.point_de(Position.new(d[0] * r, d[1] * r, d[2] * r))


## Est, nord, altitude d'un point du monde affiché.
func reperer(p: Vector3) -> Vector3:
	var q := planete.position_de(p)
	var r := q.rayon_m()
	return Vector3(q.x_m / r * Relief.RAYON_M, (q.y_m * Relief.DEPART_Z - q.z_m * Relief.DEPART_Y) / r * Relief.RAYON_M, r - Relief.RAYON_M)


func sol_m(est: float, nord: float) -> float:
	var d := Relief.direction(est, nord)
	return planete.relief.altitude_m(d[0], d[1], d[2])


func repere(est: float, nord: float, alt: float, cap := 0.0) -> Transform3D:
	var p := point(est, nord, alt)
	var depart := planete.repere_depart().basis
	var haut := planete.haut_depart_en(p)
	var base := Basis(Quaternion(depart.y, haut)) * depart
	return Transform3D(base.orthonormalized() * Basis(Vector3.UP, cap), p)


func _ancrer(noeud: Node3D, est: float, nord: float, alt: float, cap := 0.0) -> void:
	if noeud.get_parent() == null:
		add_child(noeud)
	_ancres[noeud] = Vector4(est, nord, alt, cap)
	noeud.global_transform = repere(est, nord, alt, cap)


func _oter(noeud: Node3D) -> void:
	_ancres.erase(noeud)
	noeud.queue_free()


func _replacer() -> void:
	for noeud in _ancres:
		var a := _ancres[noeud]
		noeud.global_transform = repere(a.x, a.y, a.z, a.w)
	_placer_bateau()


func pieds_m() -> float:
	return 0.85


## Profondeur d'eau au-dessus des pieds du joueur.
func immersion_m() -> float:
	var pieds := joueur.global_position - joueur.up_direction * pieds_m()
	var m := mine.immersion_m(mine.global_transform.affine_inverse() * pieds)
	if planete.ici != 0:
		return -planete.altitude_m(pieds)
	var ici := reperer(pieds)
	return maxf(maxf(m, -ici.z), planete.relief.rivieres.surface_m(ici.x, ici.y) - ici.z)


## Vitesse de l'eau à cet endroit : elle ramène toujours vers une terre où on peut monter.
func courant(est: float, nord: float, nageur := false) -> Vector2:
	var ici := Vector2(est, nord)
	if sol_m(est, nord) > -1.2:
		return Vector2.ZERO
	var force := COURANT_M_S + (VAGUES_M_S if nageur else 0.0)
	if ici.distance_to(archipel().phare) < ABRI_M:
		return (archipel().phare - ici).normalized() * force if nageur else Vector2.ZERO
	return (archipel().rivage * (archipel().cote_m - 150.0) - ici).normalized() * force


func pousser_nageur() -> Vector3:
	if planete.ici != 0:
		return Vector3.ZERO
	var ici := reperer(joueur.global_position)
	if ici.z > 1.5:
		return Vector3.ZERO  # l'eau de la mine est calme
	var c := courant(ici.x, ici.y, true)
	return repere(ici.x, ici.y, ici.z).basis * Vector3(c.x, 0.0, -c.y)


## Ce que le joueur traîne le ralentit.
func lenteur() -> float:
	var kg: float = porte.get("kg", 0.0) + porte.get("eau_kg", 0.0) + charge_kg
	var facteur := 1.0 / (1.0 + kg / 40.0)
	if pousse_brouette:
		facteur /= 1.0 + masse_brouette_kg() / 300.0
	return facteur


# --- Partie ---

## etat sans joueur : nouvelle partie, dans le monde décrit par etat.monde. Sinon, ce que etat() a rendu.
func commencer(etat: Dictionary) -> void:
	_vider()
	var neuf := not etat.has("joueur")
	if etat.has("monde"):
		planete.refaire(Reglages.lire(etat.monde))
	nom = etat.get("nom", "")
	habiller(etat.get("personnage", {}))
	duree_s = etat.get("duree_s", 0.0)
	lumiere_allumee = etat.get("lumiere_allumee", false)
	_semer(etat)
	for d: Array in [["atelier", ATELIER], ["plage", plage(-6.0, 6.0)]]:
		_creer_depot(d[0], d[1], etat.get("depots", {}).get(d[0], {}))
	mine = Mine.new()
	mine.galerie.eau_kg = etat.get("mine_eau_kg", mine.galerie.eau_kg)
	_ancrer(mine, MINE.x, MINE.y, sol_m(MINE.x, MINE.y), MINE.z)
	_creer_phare()
	_creer_cale()
	_creer_forge()
	for ou: Vector2 in [Vector2(-3.0, 0.5), plage(-9.0, 12.0)]:
		var bassin := Formes.corps("bassin")
		Formes.rond(bassin, 0.8, 0.6, Formes.PIERRE, Formes.en(0.0, 0.3, 0.0))
		Formes.rond(bassin, 0.7, 0.02, Formes.EAU, Formes.en(0.0, 0.61, 0.0), false)
		_ancrer(bassin, ou.x, ou.y, sol_m(ou.x, ou.y))
	if neuf:
		_premieres_matieres()
	for p: Dictionary in etat.get("poses", []):
		_poser_au_sol(p, p.est, p.nord, p.alt)
	porte = etat.get("porte", {})
	_creer_brouette(etat.get("brouette", {"est": 3.0, "nord": 6.0, "cap": 0.5, "contenu": []}))
	for m: Dictionary in etat.get("machines", []):
		_creer_machine(Plan.lire(m.plan), m, m.est, m.nord, m.alt, m.cap)
	if etat.get("bateau"):
		_creer_bateau(etat.bateau)
	_remettre_objets(etat.get("objets", _origine_objets))
	Etagere.lire(etat.get("etagere"))
	if etat.has("plan"):
		bleu.plan = Plan.lire(etat.plan)
		bleu.remettre_a_zero()
	var j: Dictionary = etat.get("joueur", {"est": 0.5, "nord": 6.0, "alt": 30.0 + pieds_m() + 0.05, "cap": -archipel().plage_azimut})
	# Gardée en plein vol, la partie reprend en vol. Si le vol n'est plus permis, ou pour une ancienne partie
	# qui ne le disait pas, on est posé au sol plutôt que de tomber du ciel.
	joueur.en_vol = j.get("vol", false) and ModeDev.actif
	var alt: float = j.alt
	if not joueur.en_vol and not j.has("loin"):
		var sol := maxf(0.0, sol_m(j.est, j.nord)) + pieds_m() + 0.05
		if j.get("vol", false) or alt > sol + CHUTE_MAX_M:
			alt = sol
	teleporter(j.est, j.nord, alt, j.cap)
	if j.has("loin"):
		# Sur une autre planète : sa place en 64 bits, un peu plus haut pour retomber sur le sol.
		joueur.global_position = planete.point_de(Position.new(j.loin[0], j.loin[1], j.loin[2]))
		planete.recentrer(joueur.global_position.round())
		planete.choisir_astre()
		joueur.global_position += planete.haut_en(joueur.global_position) * 0.3
	joueur.regarder_droit()
	a_bord = etat.get("a_bord", false) and bateau != null
	for nom in annexes:
		annexes[nom].commencer(etat.get(nom, {}))
	en_cours = true
	_sauvee_s = 0.0


func _vider() -> void:
	for nom in annexes:
		annexes[nom].vider()
	if forge:
		forge.sortir()
		forge.cage.sortir()
	for noeud: Node3D in _ancres.keys():
		_oter(noeud)
	if bateau:
		bateau.queue_free()
	bateau = null
	poses.clear()
	arbres.clear()
	depots.clear()
	machines.clear()
	pousse_brouette = false
	a_bord = false
	pose_en_cours = false


## En nombres et en textes seulement, pour du JSON.
func etat() -> Dictionary:
	var j := reperer(joueur.global_position)
	var e := {
		"nom": nom, "personnage": personnage.duplicate(),
		"monde": planete.relief.reglages.en_texte(), "duree_s": duree_s, "lumiere_allumee": lumiere_allumee, "mine_eau_kg": mine.galerie.eau_kg,
		"porte": porte.duplicate(), "a_bord": a_bord, "objets": _etat_objets(),
		"joueur": {"est": j.x, "nord": j.y, "alt": j.z, "cap": joueur.cap_rad(repere(j.x, j.y, j.z).basis), "vol": joueur.en_vol},
		"poses": [], "coupes": {}, "depots": {}, "machines": [], "bateau": null,
		"brouette": {"est": brouette.est, "nord": brouette.nord, "cap": brouette.cap, "contenu": brouette.contenu.duplicate(true)},
	}
	if planete.ici != 0:
		var loin := planete.position_de(joueur.global_position)
		e.joueur.loin = [loin.x_m, loin.y_m, loin.z_m]
	for p in poses:
		var copie := p.duplicate()
		copie.erase("noeud")
		e.poses.append(copie)
	for i in arbres.size():
		if arbres[i].coupe:
			e.coupes[str(i)] = 1
	for d in depots:
		e.depots[d.nom] = d.stock.duplicate()
	for m in machines:
		var a := _ancres[m]
		var em := m.etat()
		em.merge({"est": a.x, "nord": a.y, "alt": a.z, "cap": a.w})
		e.machines.append(em)
	if bateau:
		e.bateau = {"est": bateau.est, "nord": bateau.nord, "cap": bateau.cap_rad, "vitesse": bateau.coque.vitesse_m_s,
				"cargaison": bateau.cargaison.duplicate(true), "machine": bateau.machine.etat() if bateau.machine else null}
	if bleu.mecanisme:
		e.plan = bleu.plan.en_texte()
	for nom in annexes:
		e[nom] = annexes[nom].etat()
	e.etagere = Etagere.en_liste()
	return e


func habiller(aspect: Dictionary) -> void:
	personnage = Aspect.lire(aspect)
	aspect_change.emit()


func sauvegarder() -> void:
	if not en_cours or fichier.is_empty():
		return
	_sauvee_s = 0.0
	# D'abord à côté : une coupure pendant l'écriture ne détruit pas la partie.
	var f := FileAccess.open(fichier + ".neuf", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(etat(), "", true, true))
		f.close()
		DirAccess.rename_absolute(fichier + ".neuf", fichier)


func partie_gardee() -> bool:
	return not fichier.is_empty() and FileAccess.file_exists(fichier)


func charger() -> bool:
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(fichier)) if partie_gardee() else null
	if lu is not Dictionary or not lu.has("joueur") or not lu.has("monde"):
		return false
	commencer(lu)
	return true


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		sauvegarder()


func _etat_objets() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for objet in planete.objets:
		if objet.has_meta("annexe"):
			continue
		var p: Position = planete._positions.get(objet, planete.position_de(objet.global_position))
		var q := objet.global_basis.get_rotation_quaternion()
		var e := {"p": [p.x_m, p.y_m, p.z_m], "q": [q.x, q.y, q.z, q.w]}
		if "recipient" in objet:
			e.eau_kg = objet.recipient.eau_kg
			e.temperature_k = objet.recipient.temperature_k
		liste.append(e)
	return liste


func _remettre_objets(etats: Array) -> void:
	if joueur.objet_tenu:
		joueur.poser()
	for i in mini(etats.size(), planete.objets.size()):
		var objet := planete.objets[i]
		var e: Dictionary = etats[i]
		if "recipient" in objet:
			objet._liberer_couvercle()
	for i in mini(etats.size(), planete.objets.size()):
		var objet := planete.objets[i]
		var e: Dictionary = etats[i]
		planete._positions.erase(objet)
		objet.process_mode = Node.PROCESS_MODE_INHERIT
		var place := Transform3D(Basis(Quaternion(e.q[0], e.q[1], e.q[2], e.q[3]).normalized()), planete.point_de(Position.new(e.p[0], e.p[1], e.p[2])))
		objet.global_transform = place
		PhysicsServer3D.body_set_state(objet.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, place)
		objet.linear_velocity = Vector3.ZERO
		objet.angular_velocity = Vector3.ZERO
		if e.has("eau_kg"):
			objet.recipient.ajouter_eau(maxf(0.0, e.eau_kg - objet.recipient.eau_kg), e.temperature_k)


func teleporter(est: float, nord: float, alt: float, cap := 0.0) -> void:
	joueur.velocity = Vector3.ZERO
	joueur.global_transform = repere(est, nord, alt, cap)
	if joueur.global_position.length() > planete.DISTANCE_RECENTRAGE_M:
		planete.recentrer(joueur.global_position.round())
	planete.choisir_astre()


## La touche de secours : retour à pied sec, à l'atelier. Ce qu'on portait reste sur place.
func rentrer() -> void:
	if a_bord:
		a_bord = false
	if pousse_brouette:
		lacher_brouette()
	if porte:
		_lacher_ici()
	teleporter(0.5, 6.0, sol_m(0.5, 6.0) + pieds_m() + 0.05, PI)


# --- Semer le monde ---

func _semer(etat: Dictionary) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 4
	var coupes: Dictionary = etat.get("coupes", {})
	for lieu: Array in [[Vector2.ZERO, 28], [archipel().cale, 34]]:
		var nb := 0
		while nb < lieu[1]:
			var ou: Vector2 = lieu[0] + Vector2.from_angle(hasard.randf_range(0.0, TAU)) * hasard.randf_range(16.0, 58.0)
			if not _libre(ou) or arbres.any(func(a: Dictionary) -> bool: return Vector2(a.est, a.nord).distance_to(ou) < 4.0):
				continue
			nb += 1
			var a := {"est": ou.x, "nord": ou.y, "coupe": str(arbres.size()) in coupes, "noeud": null}
			if not a.coupe:
				var noeud := Formes.corps("arbre")
				Formes.arbre(noeud, hasard.randf_range(0.8, 1.3))
				noeud.set_meta("rang", arbres.size())
				a.noeud = noeud
				_ancrer(noeud, ou.x, ou.y, sol_m(ou.x, ou.y) - 0.1, hasard.randf_range(0.0, TAU))
			else:
				hasard.randf()
				hasard.randf()
			arbres.append(a)


## Hors de l'atelier, de la mine, du chemin, de l'eau et de la vue vers le large.
func _libre(ou: Vector2) -> bool:
	var devant_mine := (ou - Vector2(MINE.x, MINE.y)).rotated(-MINE.z)
	if absf(devant_mine.x) < 6.0 and devant_mine.y > -6.0 and devant_mine.y < Mine.BOUT + 4.0:
		return false
	if ou.length() < 100.0 and absf(ou.angle_to(archipel().rivage)) < 0.16:
		return false
	if ou.distance_to(archipel().cale) < 14.0:
		return false
	return sol_m(ou.x, ou.y) > 1.2


func _premieres_matieres() -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 5
	for lot: Array in [["pierre", 24, Vector2.ZERO, 10.0, 45.0], ["pierre", 22, archipel().cale, 12.0, 45.0], ["cuivre", 8, Vector2.ZERO, 14.0, 50.0]]:
		var nb := 0
		while nb < lot[1]:
			var ou: Vector2 = lot[2] + Vector2.from_angle(hasard.randf_range(0.0, TAU)) * hasard.randf_range(lot[3], lot[4])
			if _libre(ou):
				nb += 1
				_poser_au_sol({"quoi": lot[0], "kg": UNITE_KG[lot[0]]}, ou.x, ou.y, sol_m(ou.x, ou.y))
	for i in 30:
		var p := reperer(mine.global_transform * mine.place_pepite(i))
		_poser_au_sol({"quoi": "cuivre", "kg": PEPITE_MINE_KG}, p.x, p.y, p.z)
	# Un filon au fond de chaque grotte.
	for g in planete.relief.grottes.liste:
		var fond: Vector3 = g.points[-7]
		for i in 10:
			var ou := Vector2(fond.x, fond.y) + Vector2.from_angle(i * 2.4) * (1.0 + 0.3 * i)
			_poser_au_sol({"quoi": "cuivre", "kg": PEPITE_MINE_KG}, ou.x, ou.y, fond.z + 0.02)
	for ou: Vector2 in [Vector2(-3.6, 2.2), Vector2(-3.1, 2.4), plage(-8.0, 10.5), plage(-8.6, 10.3)]:
		_poser_au_sol({"quoi": "seau", "kg": SEAU_KG, "eau_kg": 0.0}, ou.x, ou.y, sol_m(ou.x, ou.y))


func _creer_phare() -> void:
	var p := archipel().phare
	var tour := Formes.corps("phare")
	Formes.rond(tour, 2.6, 82.0, Formes.PIERRE, Formes.en(0.0, 40.0, 0.0), true, 1.4)
	Formes.rond(tour, 2.4, 0.5, Formes.PIERRE, Formes.en(0.0, 80.0, 0.0), false)
	_ancrer(tour, p.x, p.y, sol_m(p.x, p.y))


func _creer_cale() -> void:
	_cale = Formes.corps("cale")
	for i in 5:
		Formes.boite(_cale, Vector3(2.0, 0.15, 0.2), Formes.BOIS, Formes.en(0.0, 0.05, -2.0 + i))
	for x: float in [-0.7, 0.7]:
		Formes.boite(_cale, Vector3(0.12, 0.12, 5.0), Formes.BOIS, Formes.en(x, 0.16, 0.0))
	# Le squelette du bateau à construire.
	for i in 4:
		Formes.boite(_cale, Vector3(1.4, 0.06, 0.06), Formes.BOIS, Formes.en(0.0, 0.3, -1.5 + i), false)
		for x: float in [-0.7, 0.7]:
			Formes.boite(_cale, Vector3(0.06, 0.45, 0.06), Formes.BOIS, Formes.en(x, 0.5, -1.5 + i))
	# Un volume qu'on regarde sans s'y cogner : tout le squelette répond, pas seulement ses planches.
	var volume := Formes.corps("cale", Formes.VISABLE)
	var f := BoxShape3D.new()
	f.size = Vector3(1.5, 0.9, 4.0)
	Formes.solide(volume, f, Formes.en(0.0, 0.45, 0.0))
	_cale.add_child(volume)
	_ancrer(_cale, plage(0.0, 0.0).x, plage(0.0, 0.0).y, sol_m(plage(0.0, 0.0).x, plage(0.0, 0.0).y), -archipel().plage_azimut)


## L'atelier de forge, ouvert vers le point de départ, sans cacher le large ni gêner le reste.
func _creer_forge() -> void:
	forge = Forge.new()
	var ou := Vector2.ZERO
	var mieux := -INF
	for i in 24:
		var essai := Vector2.from_angle(i * TAU / 24.0) * FORGE_M
		var note := -20.0 * absf(sol_m(essai.x, essai.y) - sol_m(0.0, 0.0))
		note += minf(2.0, absf(essai.angle_to(archipel().rivage)))
		note += 1.5 * essai.normalized().dot(FORGE_DOS)
		for gene: Array in [[ATELIER, 7.0], [Vector2(-3.0, 0.5), 5.0], [Vector2(3.0, 6.0), 4.0], [Vector2(MINE.x, MINE.y), 16.0]]:
			note -= 3.0 * maxf(0.0, gene[1] - essai.distance_to(gene[0]))
		if note > mieux:
			mieux = note
			ou = essai
	_ancrer(forge, ou.x, ou.y, sol_m(ou.x, ou.y), atan2(-ou.x, ou.y))
	forge.faite.connect(func(p: Forge.PieceForgee) -> void:
		forge.sortir()
		bleu.essayer(p))
	forge.cage.faite.connect(bleu.essayer)  # elle reste ouverte dessous : Tab y ramène


# --- Dépôts ---

func _creer_depot(nom: String, ou: Vector2, stock: Dictionary) -> void:
	var noeud := Node3D.new()
	var d := {"nom": nom, "est": ou.x, "nord": ou.y, "noeud": noeud, "tas": {},
			"stock": {"bois": stock.get("bois", 0.0), "pierre": stock.get("pierre", 0.0), "cuivre": stock.get("cuivre", 0.0)}}
	_ancrer(noeud, ou.x, ou.y, sol_m(ou.x, ou.y))
	var rang := 0
	for quoi: String in UNITE_KG:
		var tas := Formes.corps("tas", Formes.VISABLE)
		tas.set_meta("quoi", quoi)
		tas.set_meta("depot", depots.size())
		tas.position = Vector3(-1.5 + 1.5 * rang, 0.0, 0.0)
		Formes.boite(tas, Vector3(1.3, 0.1, 1.3), Formes.BOIS, Formes.en(0.0, 0.03, 0.0))
		Formes.boite(tas, Vector3(1.3, 0.12, 0.06), Formes.COULEURS[quoi], Formes.en(0.0, 0.1, 0.68))
		noeud.add_child(tas)
		var dessus := Node3D.new()
		tas.add_child(dessus)
		d.tas[quoi] = dessus
		rang += 1
	depots.append(d)
	_montrer_stock(d)


func _montrer_stock(d: Dictionary) -> void:
	for quoi: String in UNITE_KG:
		var tas: Node3D = d.tas[quoi]
		var nb := mini(40, ceili(d.stock[quoi] / UNITE_KG[quoi] - 1e-6))
		while tas.get_child_count() > nb:
			var dernier := tas.get_child(-1)
			tas.remove_child(dernier)
			dernier.queue_free()
		while tas.get_child_count() < nb:
			var i := tas.get_child_count()
			var o := Node3D.new()
			o.position = Vector3(-0.5 + 0.25 * (i % 5), 0.08 + 0.18 * (i / 10), -0.3 if (i / 5) % 2 else 0.35)
			tas.add_child(o)
			Formes.objet(o, quoi)


func depot_pres(est: float, nord: float, rayon_m: float) -> Dictionary:
	var proche := {}
	for d in depots:
		var e := Vector2(est - d.est, nord - d.nord).length()
		if e < rayon_m:
			rayon_m = e
			proche = d
	return proche


func _ranger(d: Dictionary, quoi: String, kg: float) -> void:
	d.stock[quoi] += kg
	_montrer_stock(d)


func assez(d: Dictionary, cout: Dictionary) -> bool:
	return not d.is_empty() and cout.keys().all(func(q: String) -> bool: return d.stock[q] + 1e-6 >= cout[q])


func _payer(d: Dictionary, cout: Dictionary) -> void:
	for quoi: String in cout:
		d.stock[quoi] = maxf(0.0, d.stock[quoi] - cout[quoi])
	_montrer_stock(d)


# --- Objets portés ---

func _poser_au_sol(o: Dictionary, est: float, nord: float, alt: float) -> void:
	var noeud := Formes.corps("objet", Formes.VISABLE)
	Formes.objet(noeud, o.quoi, true)
	var p := {"quoi": o.quoi, "kg": o.kg, "est": est, "nord": nord, "alt": alt, "noeud": noeud}
	if o.has("eau_kg"):
		p.eau_kg = o.eau_kg
	poses.append(p)
	_ancrer(noeud, est, nord, alt, fposmod(est * 7.0 + nord * 3.0, TAU))


func _prendre(p: Dictionary) -> void:
	porte = {"quoi": p.quoi, "kg": p.kg}
	if p.has("eau_kg"):
		porte.eau_kg = p.eau_kg
	poses.erase(p)
	_oter(p.noeud)
	evenement.emit("prise")


func _lacher_ici(vise := {}) -> void:
	var ici: Vector3
	if vise and vise.normal.dot(joueur.up_direction) > 0.5:
		ici = reperer(vise.position)
	else:
		ici = reperer(joueur.global_position - joueur.global_basis.z * 0.9 + joueur.up_direction * 0.2)
		var dessous := _toucher(point(ici.x, ici.y, ici.z), -joueur.up_direction * 3.0)
		ici.z = reperer(dessous.position).z if dessous else sol_m(ici.x, ici.y)
	if porte.quoi == "seau" and porte.eau_kg < SEAU_EAU_KG and planete.relief.rivieres.ecart_m(ici.x, ici.y) < 0.3:
		porte.eau_kg = SEAU_EAU_KG  # puisé dans la rivière
		evenement.emit("pose")
		return
	var d := depot_pres(ici.x, ici.y, DEPOT_RAYON_M)
	if ici.z < -1.0:
		# Au large, la mer le rapporte sur la plage : rien ne se perd.
		d = depots[1]
		if porte.quoi == "seau":
			ici = Vector3(plage(-8.0, 10.5).x, plage(-8.0, 10.5).y, sol_m(plage(-8.0, 10.5).x, plage(-8.0, 10.5).y))
	if d and porte.quoi != "seau":
		_ranger(d, porte.quoi, porte.kg)
	else:
		_poser_au_sol(porte, ici.x, ici.y, ici.z)
	porte = {}
	evenement.emit("pose")


func _toucher(debut: Vector3, trajet: Vector3) -> Dictionary:
	var rayon := PhysicsRayQueryParameters3D.create(debut, debut + trajet)
	rayon.exclude = [joueur.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(rayon)


func viser() -> Dictionary:
	return _toucher(joueur.oeil().origin, -joueur.oeil().basis.z * PORTEE_M)


func role_vise() -> String:
	var v := viser()
	return v.collider.get_meta("role", "") if v else ""


## Clic gauche. Renvoie false si ça ne concerne pas la partie.
func cliquer() -> bool:
	if pose_en_cours:
		_poser_machine()
		return true
	var v := viser()
	var corps: Node = v.collider if v else null
	var role: String = corps.get_meta("role", "") if corps else ""
	if porte:
		_donner(corps, role, v)
		return true
	match role:
		"objet":
			for p in poses:
				if p.noeud == corps:
					_prendre(p)
					break
		"tas":
			var d := depots[corps.get_meta("depot")]
			var quoi: String = corps.get_meta("quoi")
			if d.stock[quoi] > 0.01:
				porte = {"quoi": quoi, "kg": minf(UNITE_KG[quoi], d.stock[quoi])}
				_ranger(d, quoi, -porte.kg)
				evenement.emit("prise")
		"brouette":
			if brouette.contenu:
				porte = brouette.contenu.pop_back()
				_montrer_brouette()
				evenement.emit("prise")
		"bateau":
			if bateau.cargaison:
				porte = bateau.cargaison.pop_back()
				evenement.emit("prise")
		_:
			return false
	return true


func _donner(corps: Node, role: String, v: Dictionary) -> void:
	var pris := false
	match role:
		"brouette":
			if masse_brouette_kg() + porte.kg + porte.get("eau_kg", 0.0) <= BROUETTE_MAX_KG:
				brouette.contenu.append(porte)
				porte = {}
				_montrer_brouette()
				pris = true
		"machine":
			var m: MachinePosee = (corps as Machine).posee
			if porte.quoi == "bois" and m.bois_kg + porte.kg <= MachinePosee.RESERVE_MAX_KG:
				m.bois_kg += porte.kg
				porte = {}
				pris = true
			elif porte.quoi == "seau":
				var eau := minf(porte.eau_kg, MachinePosee.RESERVE_MAX_KG - m.eau_kg)
				m.eau_kg += eau
				porte.eau_kg -= eau
				pris = eau > 0.0
		"bassin":
			if porte.quoi == "seau":
				porte.eau_kg = SEAU_EAU_KG
				pris = true
		"bateau":
			bateau.cargaison.append(porte)
			porte = {}
			pris = true
		"tas":
			if porte.quoi != "seau":
				_ranger(depots[corps.get_meta("depot")], porte.quoi, porte.kg)
				porte = {}
				pris = true
	if pris:
		evenement.emit("pose")
	elif role in ["", "objet"]:
		_lacher_ici(v)
	else:
		evenement.emit("refus")


# --- Brouette ---

func _creer_brouette(b: Dictionary) -> void:
	var noeud := Formes.corps("brouette", Formes.VISABLE)
	Formes.boite(noeud, Vector3(0.7, 0.06, 0.9), Formes.BOIS, Formes.en(0.0, 0.4, 0.0))
	for x: float in [-0.35, 0.35]:
		Formes.boite(noeud, Vector3(0.05, 0.3, 0.9), Formes.BOIS, Formes.en(x, 0.55, 0.0))
		Formes.boite(noeud, Vector3(0.05, 0.05, 0.8), Formes.BOIS, Formes.en(x, 0.5, 0.8))
		Formes.boite(noeud, Vector3(0.05, 0.4, 0.05), Formes.BOIS, Formes.en(x, 0.2, 0.35), false)
	Formes.rond(noeud, 0.22, 0.08, Formes.PIERRE, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.22, -0.55)))
	var tas := Node3D.new()
	noeud.add_child(tas)
	brouette = {"noeud": noeud, "tas": tas, "contenu": b.contenu, "est": b.est, "nord": b.nord, "cap": b.cap}
	_ancrer(noeud, b.est, b.nord, maxf(sol_m(b.est, b.nord), -0.3), b.cap)
	_montrer_brouette()


func _montrer_brouette() -> void:
	for n in brouette.tas.get_children():
		n.queue_free()
	for i in mini(24, brouette.contenu.size()):
		var o := Node3D.new()
		o.position = Vector3(-0.22 + 0.22 * (i % 3), 0.44 + 0.17 * (i / 6), -0.2 if (i / 3) % 2 else 0.2)
		brouette.tas.add_child(o)
		Formes.objet(o, brouette.contenu[i].quoi)


func masse_brouette_kg() -> float:
	var total := 0.0
	for o: Dictionary in brouette.contenu:
		total += o.kg + o.get("eau_kg", 0.0)
	return total


## Lâchée près d'un dépôt, elle se vide dessus. Les seaux restent dedans.
func lacher_brouette() -> void:
	pousse_brouette = false
	brouette.noeud.collision_layer = Formes.VISABLE
	var d := depot_pres(brouette.est, brouette.nord, DEPOT_RAYON_M)
	if d:
		for o: Dictionary in brouette.contenu.duplicate():
			if o.quoi != "seau":
				_ranger(d, o.quoi, o.kg)
				brouette.contenu.erase(o)
		_montrer_brouette()
	evenement.emit("pose")


func _suivre_brouette() -> void:
	var ici := reperer(joueur.global_position - joueur.global_basis.z * 1.3)
	var alt := sol_m(ici.x, ici.y)
	if alt < -0.6:
		return  # elle ne va pas dans l'eau
	brouette.est = ici.x
	brouette.nord = ici.y
	brouette.cap = joueur.cap_rad(repere(ici.x, ici.y, alt).basis)
	_ancrer(brouette.noeud, ici.x, ici.y, alt, brouette.cap)


# --- Machines ---

func preparer_machine() -> void:
	if porte or pousse_brouette or a_bord:
		evenement.emit("refus")
		return
	pose_en_cours = not pose_en_cours
	_viser_pose()


## Le plan du monde bleu, même si on n'y est pas encore allé.
func plan_voulu() -> Plan:
	if bleu.mecanisme == null:
		bleu._ouvrir()
	return bleu.plan


## Le dépôt qui paierait la machine ici, ou rien.
func depot_payeur() -> Dictionary:
	return depot_pres(pose_ici.x, pose_ici.y, MOUILLAGE_M if pose_a_bord else CHANTIER_M)


func peut_poser() -> bool:
	if pose_a_bord:
		if bateau.machine:
			return false
	elif machines.size() >= MACHINES_MAX or pose_ici.z < 0.3:
		return false
	return assez(depot_payeur(), MachinePosee.cout_kg(plan_voulu()))


func _viser_pose() -> void:
	var v := _toucher(joueur.oeil().origin, -joueur.oeil().basis.z * 6.0)
	pose_a_bord = v and v.collider == bateau
	if pose_a_bord:
		pose_ici = Vector4(bateau.est, bateau.nord, 0.0, bateau.cap_rad)
		return
	var ici := reperer(joueur.global_position - joueur.global_basis.z * 2.6)
	var alt := sol_m(ici.x, ici.y)
	pose_ici = Vector4(ici.x, ici.y, alt, joueur.cap_rad(repere(ici.x, ici.y, alt).basis))


func _poser_machine() -> void:
	_viser_pose()
	if not peut_poser():
		evenement.emit("refus")
		return
	pose_en_cours = false
	var plan: Plan = Plan.lire(plan_voulu().en_texte())
	_payer(depot_payeur(), MachinePosee.cout_kg(plan))
	if pose_a_bord:
		bateau.poser_machine(Machine.new(plan))
	else:
		_creer_machine(plan, {}, pose_ici.x, pose_ici.y, pose_ici.z, pose_ici.w)
	evenement.emit("construit")


func _creer_machine(plan: Plan, e: Dictionary, est: float, nord: float, alt: float, cap: float) -> void:
	var m := Machine.new(plan, e)
	machines.append(m)
	_ancrer(m, est, nord, alt, cap)


## Tout revient, au kilo près. Il faut être près d'un dépôt.
func demonter() -> void:
	var v := viser()
	if not v or v.collider is not Machine:
		return
	var m: Machine = v.collider
	var ou := reperer(m.global_position)
	var d := depot_pres(ou.x, ou.y, MOUILLAGE_M)
	if not d:
		evenement.emit("refus")
		return
	_rendre(m, d)
	if bateau and bateau.machine == m:
		bateau.machine = null
		m.queue_free()
	else:
		machines.erase(m)
		_oter(m)
	evenement.emit("construit")


func _rendre(m: Machine, d: Dictionary) -> void:
	for quoi: String in m.cout_kg:
		d.stock[quoi] += m.cout_kg[quoi]
	d.stock.bois += m.posee.etat().bois_kg
	_montrer_stock(d)


## La machine la plus proche de la pompe l'entraîne, par une courroie.
func machine_de_la_pompe() -> Machine:
	var axe := mine.global_transform * Mine.POMPE
	var proche: Machine = null
	var distance := POMPE_PORTEE_M
	for m in machines:
		var e := (m.global_transform * m.place_sortie()).distance_to(axe)
		if m.posee.sortie and e < distance:
			distance = e
			proche = m
	return proche


# --- Bateau ---

func _creer_bateau(e := {}) -> void:
	bateau = Bateau.new()
	add_child(bateau)
	bateau.est = e.est
	bateau.nord = e.nord
	bateau.cap_rad = e.cap
	bateau.coque.vitesse_m_s = e.get("vitesse", 0.0)
	for c: Dictionary in e.get("cargaison", []):
		bateau.cargaison.append(c)
	if e.get("machine"):
		bateau.poser_machine(Machine.new(Plan.lire(e.machine.plan), e.machine))
	bateau.peser(false)
	_placer_bateau()


## Là où il flotte, juste devant la cale.
func _au_mouillage() -> Vector2:
	var ou := archipel().cale
	while sol_m(ou.x, ou.y) > -0.9:
		ou += archipel().rivage * 0.5
	return ou


func _construire_bateau() -> void:
	if bateau or not assez(depots[1], Bateau.COUT):
		evenement.emit("refus")
		return
	_payer(depots[1], Bateau.COUT)
	var ou := _au_mouillage()
	_creer_bateau({"est": ou.x, "nord": ou.y, "cap": -archipel().plage_azimut})
	evenement.emit("construit")


func _placer_bateau() -> void:
	if not bateau:
		return
	bateau.global_transform = repere(bateau.est, bateau.nord, bateau.hauteur_m(), bateau.cap_rad)


func _naviguer(duree: float, gaffe: float) -> void:
	bateau.peser(a_bord)
	bateau.avancer(duree, gaffe, sol_m, courant(bateau.est, bateau.nord) if a_bord else Vector2.ZERO)
	if bateau.coque.noye >= 1.0:
		_repecher()


## Coulé : la mer rend tout sur la plage, la coque au mouillage, le reste au dépôt.
func _repecher() -> void:
	for c in bateau.cargaison:
		if c.quoi == "seau":
			var sec := plage(-8.0, 10.5)
			_poser_au_sol(c, sec.x, sec.y, sol_m(sec.x, sec.y))
		else:
			depots[1].stock[c.quoi] += c.kg
	bateau.cargaison.clear()
	if bateau.machine:
		_rendre(bateau.machine, depots[1])
		bateau.machine.queue_free()
		bateau.machine = null
	_montrer_stock(depots[1])
	if a_bord:
		_descendre()
	var ou := _au_mouillage()
	bateau.est = ou.x
	bateau.nord = ou.y
	bateau.coque.noye = 0.0
	bateau.coque.vitesse_m_s = 0.0
	_placer_bateau()


func _descendre() -> void:
	a_bord = false
	bateau.barre = 0.0
	bateau.coque.vitesse_m_s = 0.0
	# Du côté où c'est le moins profond.
	var ici := Vector2(bateau.est, bateau.nord)
	var mieux := ici + bateau.avant() * 3.2
	for i in 8:
		var ou := ici + bateau.avant().rotated(i * TAU / 8.0) * 3.2
		if sol_m(ou.x, ou.y) > sol_m(mieux.x, mieux.y):
			mieux = ou
	teleporter(mieux.x, mieux.y, maxf(sol_m(mieux.x, mieux.y), -1.3) + pieds_m() + 0.05, joueur.cap_rad(repere(mieux.x, mieux.y, 0.0).basis))


# --- Touche E ---

## Renvoie false si rien n'est à portée : rien ne répond.
func utiliser() -> bool:
	if pousse_brouette:
		lacher_brouette()
		return true
	var v := viser()
	var corps: Node = v.collider if v else null
	match corps.get_meta("role", "") if corps else "":
		"machine":
			(corps as Machine).utiliser()
			return true
		"forge":
			if joueur.objet_tenu:
				joueur.poser()
			pose_en_cours = false
			forge.entrer(joueur)
			return true
		"cage":
			if joueur.objet_tenu:
				joueur.poser()
			pose_en_cours = false
			forge.cage.entrer(joueur)
			return true
		"brouette":
			if porte:
				return true
			pousse_brouette = true
			corps.collision_layer = 0
			evenement.emit("prise")
			return true
		"cale":
			_construire_bateau()
			return true
		"phare":
			if not lumiere_allumee:
				lumiere_allumee = true
				evenement.emit("lumiere")
				finie.emit()
				sauvegarder()
			return true
		"bateau":
			if not a_bord:
				a_bord = true
				joueur.global_basis = bateau.global_basis.orthonormalized()
				joueur.regarder_droit()
				_suivre_bateau()
				return true
	if a_bord:
		_descendre()
		return true
	return false


func eteindre() -> void:
	var v := viser()
	if v and v.collider is Machine:
		v.collider.posee.eteindre()


# --- Le temps ---

func _physics_process(delta: float) -> void:
	if not en_cours:
		return
	duree_s += delta
	_sauvee_s += delta
	if _sauvee_s > SAUVEGARDE_S:
		sauvegarder()
	var gaffe := 0.0
	if a_bord:
		gaffe = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		bateau.barre = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	pas_par_image = 1
	if Input.is_physical_key_pressed(KEY_T):
		var en_panne := a_bord and (not bateau.machine or absf(bateau.machine.posee.vitesse_rad_s()) < 0.1 and not bateau.machine.posee.allumee)
		pas_par_image = PAS_DERIVE if en_panne else PAS_VITE
	var debut := Time.get_ticks_usec()
	for i in pas_par_image:
		_avancer(delta, gaffe)
		if (Time.get_ticks_usec() - debut) * 1e-6 > CALCUL_MAX_S and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
			break  # trop de machines pour aller plus vite
	if bateau:
		_placer_bateau()
	if a_bord:
		_suivre_bateau()
	elif pousse_brouette:
		_suivre_brouette()
	if pose_en_cours:
		_viser_pose()


func _avancer(duree: float, gaffe: float) -> void:
	var entraine := machine_de_la_pompe()
	var travail_pompe_j := 0.0
	for m in machines:
		if m.global_position.distance_to(joueur.global_position) > DISTANCE_ACTIVE_M:
			continue
		if m == entraine:
			var couple := mine.galerie.couple_pompe_nm()
			travail_pompe_j = m.avancer(duree, func(_w: float) -> float: return couple)
			mine.angle_pompe_rad = fposmod(mine.angle_pompe_rad + m.posee.vitesse_rad_s() * duree, TAU)
		else:
			m.avancer(duree)
	if mine.global_position.distance_to(joueur.global_position) < DISTANCE_ACTIVE_M:
		mine.galerie.avancer(duree, travail_pompe_j)
	if bateau and (a_bord or bateau.global_position.distance_to(joueur.global_position) < DISTANCE_ACTIVE_M):
		if a_bord:
			_naviguer(duree, gaffe)
		else:
			# À l'ancre : la machine peut tourner, le bateau ne bouge pas.
			bateau.peser(false)
			if bateau.machine:
				bateau.machine.avancer(duree, bateau.coque.couple_axe_nm)
				bateau.angle_roue_rad = fposmod(bateau.angle_roue_rad + absf(bateau.machine.posee.vitesse_rad_s()) / Coque.REDUCTION * duree, TAU)
			if bateau.coque.enfoncement_m() > Coque.HAUTEUR_M:
				bateau.coque.noye += duree / Coque.REMPLISSAGE_S
				if bateau.coque.noye >= 1.0:
					_repecher()


## Le joueur est assis à la barre : il tourne avec le bateau et regarde où il veut.
func _suivre_bateau() -> void:
	joueur.accompagner(bateau.global_transform * Bateau.BARREUR, bateau.cap_rad)
