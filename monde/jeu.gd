extends Node3D
## La partie : ce qu'on ramasse, le dépôt de la plage, les machines posées, la mine, le bateau,
## la lumière, et la sauvegarde.
## Tout est placé en (est, nord, altitude) autour du point de départ, en 64 bits, et suit le recentrage.
##
## Simplifications :
## - Ce qu'on pose reste où on le pose, sans rouler ni s'empiler.
## - Une machine se bâtit avec ce qui traîne autour d'elle. Ce qui reste d'un morceau entamé est posé à côté.
## - La rivière et la mer ne baissent pas quand on y puise. La mine, si.
## - Loin du joueur, une machine et ce qu'elle entraîne sont en pause, comme les objets.
## - Les vagues ramènent le nageur, mais ne poussent pas le bateau.
## - Loin du joueur, un chariot s'arrête où il est.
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
const Chariot := preload("res://monde/chariot.gd")
const Coque := preload("res://sim/coque.gd")
const Reglages := preload("res://monde/reglages.gd")
const Plan := preload("res://sim/plan.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Aspect := preload("res://monde/aspect.gd")
const Forge := preload("res://monde/forge.gd")
const Etagere := preload("res://sim/etagere.gd")
const Cables := preload("res://monde/cables.gd")
const Cordes := preload("res://monde/cordes.gd")
const Pieces := preload("res://sim/pieces.gd")

const PORTEE_M := 3.2
const UNITE_KG := {"bois": 10.0, "pierre": 15.0, "cuivre": 2.0}
const TAS_MAX_KG := 180.0
const TAS_M := 1.1  # plus près, les cailloux vont sur le même tas
const TAS_PIERRES := 12
const SEAU_KG := 1.0
const SEAU_EAU_KG := 10.0
const PEPITE_MINE_KG := 4.0

const REVEIL := Vector3(1.9, 0.0, 6.2)  # devant l'atelier, dans son repère
const REVEIL_VISE := Vector3(0.7, 0.0, 0.0)  # ce qu'on voit en ouvrant les yeux
const DEPOT_RAYON_M := 9.0
const CHANTIER_M := 45.0  # une machine se pose jusque-là d'un dépôt
const AUTOUR_M := 15.0  # sans dépôt, elle prend ce qui traîne jusque-là
const MOUILLAGE_M := 120.0  # du bateau au dépôt de la plage
const MINE := Vector3(-22.0, 2.0, 0.3)  # est, nord, cap
const POMPE_PORTEE_M := 9.0
const LACHE_M := 0.05  # un chariot se pose d'un peu plus haut que le sol
const MACHINES_MAX := 4  # celles qui ont un axe : elles coûtent cher à calculer
const POSTES_MAX := 12  # les autres : lampadaires, relais
const FORGE_M := 8.5  # du départ
const FORGE_DOS := Vector2(0.5, -0.87)  # dos au soleil : il y fait sombre, on voit le métal rougir
const CHUTE_MAX_M := 1000.0  # plus haut que tout ce qui se grimpe
const DISTANCE_ACTIVE_M := 1900.0

const COURANT_M_S := 0.25  # vers la plage
const VAGUES_M_S := 0.9  # sur un nageur seulement
const ABRI_M := 160.0  # autour du rocher de la lumière

const PAS_VITE := 4  # touche T
const PAS_DERIVE := 16  # touche T, en panne au large
const CALCUL_MAX_S := 0.008
const SAUVEGARDE_S := 60.0
const AIR_S := 5.0  # le bateau change d'air, lentement

@export var planete: Planete
@export var joueur: Joueur
@export var bleu: MondeBleu

var fichier := ""  ## Où cette partie se garde. Vide : nulle part. Voir monde/parties.gd.
var nom := ""
var dev := ModeDev.permis: set = _regler_dev  ## Une partie pour essayer, avec les outils de dev. Sinon on part de zéro.
var personnage := Aspect.lire({})  ## Voir monde/aspect.gd.
var en_cours := false

var porte := {}  ## Ce que le joueur a en main : {quoi, kg}, et eau_kg pour un seau.
var poses: Array[Dictionary] = []  ## {quoi, kg, est, nord, alt, noeud}
var arbres: Array[Dictionary] = []
var depots: Array[Dictionary] = []
var machines: Array[Machine] = []
var mine: Mine
var forge: Forge
var bateau: Bateau
var a_bord := false  ## Assis à la barre, du bateau ou d'un chariot.
var conduit: Chariot = null  ## Le chariot qu'il conduit. Rien : à bord, c'est le bateau.
var lumiere_allumee := false
var duree_s := 0.0
var _depuis_air_s := INF
var pose_en_cours := false  ## Le joueur choisit où poser sa machine.
var pose_ici := Vector4.ZERO  ## est, nord, altitude, cap
var pose_a_bord := false
var pas_par_image := 1
var charge_kg := 0.0  ## Ce que le joueur porte ou tire en plus, hors de ce fichier.
var annexes: Dictionary[String, Node] = {}  ## D'autres parties du jeu, gardées avec la partie : vider(), commencer(etat), etat().

var cables := Cables.new()
var cordes := Cordes.new()
var _ancres: Dictionary[Node3D, Vector4] = {}  ## est, nord, altitude, cap
var _sauvee_s := 0.0
var _cale: Node3D


func _ready() -> void:
	joueur.jeu = self
	cables.jeu = self
	add_child(cables)
	annexes.cables = cables
	cordes.jeu = self
	add_child(cordes)
	annexes.cordes = cordes
	planete.recentre.connect(func(_d: Vector3) -> void: _replacer())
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
	return 1.0 / (1.0 + kg / 40.0)


# --- Partie ---

## etat sans joueur : nouvelle partie, dans le monde décrit par etat.monde. Sinon, ce que etat() a rendu.
## etat.dev faux : elle part de zéro, sans rien de ce qu'on a fait ailleurs. Les parties d'avant ne le disent pas.
func commencer(etat: Dictionary) -> void:
	_vider()
	var neuf := not etat.has("joueur")
	if etat.has("monde"):
		planete.refaire(Reglages.lire(etat.monde))
	nom = etat.get("nom", "")
	dev = etat.get("dev", true)
	habiller(etat.get("personnage", {}))
	duree_s = etat.get("duree_s", 0.0)
	lumiere_allumee = etat.get("lumiere_allumee", false)
	_semer(etat)
	_creer_depot("plage", plage(-6.0, 6.0), etat.get("depots", {}).get("plage", {}))
	mine = Mine.new()
	mine.galerie.eau_kg = etat.get("mine_eau_kg", mine.galerie.eau_kg)
	_ancrer(mine, MINE.x, MINE.y, sol_m(MINE.x, MINE.y), MINE.z)
	_creer_phare()
	_creer_cale()
	_creer_forge()
	forge.reprendre(etat.get("forge", {}))
	if neuf:
		_premieres_matieres()
	for p: Dictionary in etat.get("poses", []):
		_poser_au_sol(p, p.est, p.nord, p.alt)
	porte = etat.get("porte", {})
	for m: Dictionary in etat.get("machines", []):
		_creer_machine(Plan.lire(m.plan), m, m.est, m.nord, m.alt, m.cap)
	if etat.get("bateau"):
		_creer_bateau(etat.bateau)
	var de_zero: bool = neuf and not etat.get("dev", true)
	if de_zero or etat.has("etagere"):
		Etagere.vider()
	Etagere.lire(etat.get("etagere"))
	if de_zero or etat.has("plan"):
		bleu.quitter_calque()
		bleu.plan = Plan.lire(etat.plan) if etat.has("plan") else Plan.new()
		bleu.remettre_a_zero()
	var j: Dictionary = etat.get("joueur", _au_reveil())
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
	var au_volant := int(etat.get("conduit", -1))
	var c := chariot_de(machines[au_volant]) if au_volant >= 0 and au_volant < machines.size() else null
	if c:
		_monter(c)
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
	for m in machines:
		if chariot_de(m):
			_retirer(m)
	machines.clear()
	a_bord = false
	conduit = null
	pose_en_cours = false


## En nombres et en textes seulement, pour du JSON.
func etat() -> Dictionary:
	var j := reperer(joueur.global_position)
	var e := {
		"nom": nom, "dev": dev, "personnage": personnage.duplicate(),
		"monde": planete.relief.reglages.en_texte(), "duree_s": duree_s, "lumiere_allumee": lumiere_allumee, "mine_eau_kg": mine.galerie.eau_kg,
		"porte": porte.duplicate(), "a_bord": en_bateau(), "conduit": machines.find(conduit.machine) if conduit else -1,
		"joueur": {"est": j.x, "nord": j.y, "alt": j.z, "cap": joueur.cap_rad(repere(j.x, j.y, j.z).basis), "vol": joueur.en_vol},
		"poses": [], "coupes": {}, "depots": {}, "machines": [], "bateau": null,
	}
	if planete.ici != 0:
		var loin := planete.position_de(joueur.global_position)
		e.joueur.loin = [loin.x_m, loin.y_m, loin.z_m]
	for p in poses:
		var copie := p.duplicate()
		copie.erase("noeud")
		copie.erase("nb")
		e.poses.append(copie)
	for i in arbres.size():
		if arbres[i].coupe:
			e.coupes[str(i)] = 1
	for d in depots:
		e.depots[d.nom] = d.stock.duplicate()
	for m in machines:
		var a := _place_de(m)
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
	e.forge = forge.etat()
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


func teleporter(est: float, nord: float, alt: float, cap := 0.0) -> void:
	joueur.velocity = Vector3.ZERO
	joueur.global_transform = repere(est, nord, alt, cap)
	if joueur.global_position.length() > planete.DISTANCE_RECENTRAGE_M:
		planete.recentrer(joueur.global_position.round())
	planete.choisir_astre()


## La touche de secours : retour à pied sec, au départ. Ce qu'on portait reste sur place.
func rentrer() -> void:
	if conduit:
		_descendre_du_chariot()
	a_bord = false
	if porte:
		_lacher_ici()
	var r := _au_reveil()
	teleporter(r.est, r.nord, r.alt, r.cap)


## Un point du repère de l'atelier, en (est, nord). Il reste debout sur le sol, où qu'il soit.
func pres_de_l_atelier(p: Vector3) -> Vector2:
	var ici := _ancres[forge]
	var q := Vector2(p.x, -p.z).rotated(ici.w)
	return Vector2(ici.x, ici.y) + q


## Où une partie commence : devant l'atelier, tourné vers lui.
func reveil() -> Vector2:
	return pres_de_l_atelier(REVEIL)


func _au_reveil() -> Dictionary:
	var ou := reveil()
	var vers := pres_de_l_atelier(REVEIL_VISE) - ou
	return {"est": ou.x, "nord": ou.y, "alt": sol_m(ou.x, ou.y) + pieds_m() + 0.05, "cap": atan2(-vers.x, vers.y)}


## Le mode dev suit la partie ouverte.
func _regler_dev(oui: bool) -> void:
	dev = oui and ModeDev.permis
	ModeDev.actif = dev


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


## Hors de la mine, du chemin, de l'eau et de la vue vers le large.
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
	for lot: Array in [["pierre", 22, archipel().cale, 12.0, 45.0]]:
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
	# Deux seaux au pied de la rampe de la mine, deux à la cale : là où l'on puise.
	for ou: Vector2 in [Vector2(MINE.x - 1.6, MINE.y - 0.4), Vector2(MINE.x - 1.9, MINE.y + 0.3), plage(-8.0, 10.5), plage(-8.6, 10.3)]:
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
		for gene: Array in [[Vector2(MINE.x, MINE.y), 16.0]]:
			note -= 3.0 * maxf(0.0, gene[1] - essai.distance_to(gene[0]))
		if note > mieux:
			mieux = note
			ou = essai
	_ancrer(forge, ou.x, ou.y, sol_m(ou.x, ou.y), atan2(-ou.x, ou.y))
	forge.fournir = _cuivre_a_la_forge
	forge.faite.connect(func(p: Forge.PieceForgee) -> void:
		forge.sortir()
		bleu.essayer(p))
	forge.cage.faite.connect(bleu.essayer)  # elle reste ouverte dessous : Tab y ramène


## Du cuivre pour l'atelier : le sac et ce qui traîne autour, sinon un dépôt tout près.
func _cuivre_a_la_forge(kg: float) -> bool:
	var ici := reperer(forge.global_position)
	var cout := {"cuivre": kg}
	if matieres_autour(ici.x, ici.y).cuivre + 1e-6 >= kg:
		_prendre_autour(ici.x, ici.y, cout)
		return true
	var d := depot_pres(ici.x, ici.y, CHANTIER_M)
	if not assez(d, cout):
		return false
	_payer(d, cout)
	return true


# --- Dépôt et matières ---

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


## Ce qui traîne autour d'un point et qu'on peut soulever, plus le sac : {quoi: kg}.
func matieres_autour(est: float, nord: float) -> Dictionary:
	var total := {"bois": 0.0, "pierre": 0.0, "cuivre": 0.0}
	for lot in _lots_autour(est, nord):
		for quoi: String in lot.kg:
			total[quoi] += lot.kg[quoi]
	return total


## Chaque chose qui traîne : {kg: {quoi: kg}, prendre: ce qui l'enlève, rendre: où va ce qui n'a pas servi}.
func _lots_autour(est: float, nord: float) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	if "recolte" in annexes:
		lots.append_array(annexes.recolte.lots_autour(point(est, nord, sol_m(est, nord)), AUTOUR_M))
	for p in poses:
		if p.quoi == "seau" or Vector2(p.est - est, p.nord - nord).length() > AUTOUR_M:
			continue
		# Au fond de la mine ou d'une grotte, ce n'est pas sur le chantier.
		if p.alt < sol_m(p.est, p.nord) - 1.0 or mine.dedans(mine.global_transform.affine_inverse() * p.noeud.global_position):
			continue
		lots.append({"kg": {p.quoi: p.kg}, "rendre": etaler.bind(p.est, p.nord), "prendre": func() -> void:
			poses.erase(p)
			_oter(p.noeud)})
	return lots


## Prend ce qu'il faut autour du chantier, les petits morceaux d'abord. Rien ne se perd : le reste est posé à côté.
func _prendre_autour(est: float, nord: float, cout: Dictionary) -> void:
	var lots := _lots_autour(est, nord)
	var total := func(l: Dictionary) -> float: return l.kg.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	lots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return total.call(a) < total.call(b))
	var reste := cout.duplicate()
	for lot in lots:
		if not lot.kg.keys().any(func(q: String) -> bool: return lot.kg[q] > 0.0 and reste.get(q, 0.0) > 1e-9):
			continue
		lot.prendre.call()
		for quoi: String in lot.kg:
			var kg := minf(lot.kg[quoi], reste.get(quoi, 0.0))
			reste[quoi] = reste.get(quoi, 0.0) - kg
			lot.rendre.call({quoi: lot.kg[quoi] - kg})


## Pose des matières par terre, en tas de ce que pèse un morceau.
func etaler(kg: Dictionary, est: float, nord: float) -> void:
	var rang := 0
	for quoi: String in kg:
		var reste: float = kg[quoi]
		while reste > 1e-6:
			var ou := Vector2(est, nord) + Vector2.from_angle(rang * 2.4) * 0.45 * sqrt(rang)
			_poser_au_sol({"quoi": quoi, "kg": minf(reste, UNITE_KG[quoi])}, ou.x, ou.y, sol_m(ou.x, ou.y))
			reste -= UNITE_KG[quoi]
			rang += 1


## Des cailloux qui tombent ici : sur le premier tas pas encore plein, en s'éloignant, sinon à la première place libre.
## Entre quatre murs pleins, le tas le plus proche grossit encore.
func entasser(quoi: String, kg: float, ou: Vector3) -> void:
	var ici := reperer(ou)
	var proche := {}
	for k in 19:
		var la := Vector2(ici.x, ici.y) + Vector2.from_angle(2.4 * k) * TAS_M * 0.75 * sqrt(k)
		var dessus := point(la.x, la.y, ici.z)
		if k and _premier_fixe(ou, dessus):
			continue  # un mur
		var libre := true
		for p in poses:
			if p.quoi in UNITE_KG and absf(p.alt - ici.z) < 2.5 and Vector2(p.est, p.nord).distance_to(la) < 0.9 * TAS_M:
				if p.quoi == quoi and p.kg < TAS_MAX_KG:
					_grossir(p, kg)
					return
				if p.quoi == quoi and not proche:
					proche = p
				libre = false
		if libre:
			var sol := _premier_fixe(dessus, point(la.x, la.y, ici.z - 4.0))
			_poser_au_sol({"quoi": quoi, "kg": kg}, la.x, la.y, reperer(sol.position).z if sol else sol_m(la.x, la.y))
			return
	if proche:
		_grossir(proche, kg)
	else:
		_poser_au_sol({"quoi": quoi, "kg": kg}, ici.x, ici.y, ici.z)


func _grossir(p: Dictionary, kg: float) -> void:
	p.kg += kg
	_montrer_tas(p)


## Ce qui arrête un rayon, sans compter ce qui roule ou se détache.
func _premier_fixe(de: Vector3, a: Vector3) -> Dictionary:
	var r := PhysicsRayQueryParameters3D.create(de, a, Formes.SOLIDE)
	for essai in 6:
		var v := get_world_3d().direct_space_state.intersect_ray(r)
		if v.is_empty() or not v.collider is RigidBody3D:
			return v
		r.exclude = r.exclude + [v.rid]
	return {}


## Un tas montre une pierre par charge de deux bras, jusqu'à TAS_PIERRES.
func _montrer_tas(p: Dictionary) -> void:
	var nb := clampi(ceili(p.kg / UNITE_KG[p.quoi] - 1e-6), 1, TAS_PIERRES)
	if p.get("nb", 1) == nb:
		return
	p.nb = nb
	for n: Node in p.noeud.get_children():
		n.free()
	for i in nb:
		# Trois couches, de plus en plus serrées.
		var couche := 0 if i < 7 else 1 if i < 11 else 2
		var rang: int = i - [0, 7, 11][couche]
		var r: float = [0.34, 0.2, 0.0][couche] * (0.0 if i == 0 else 1.0)
		var n := Node3D.new()
		n.transform = Transform3D(Basis(Vector3.UP, 2.4 * i), Vector3(r * cos(1.05 * rang + couche), 0.15 * couche, r * sin(1.05 * rang + couche)))
		p.noeud.add_child(n)
		Formes.objet(n, p.quoi)
	var boite := BoxShape3D.new()
	boite.size = Vector3(0.5, 0.25, 0.5) if nb < 4 else Vector3(0.95, 0.4, 0.95)
	Formes.solide(p.noeud, boite, Transform3D(Basis(), Vector3(0.0, 0.5 * boite.size.y, 0.0)))


# --- Objets portés ---

func _poser_au_sol(o: Dictionary, est: float, nord: float, alt: float) -> void:
	var noeud := Formes.corps("objet", Formes.VISABLE)
	Formes.objet(noeud, o.quoi, true)
	var p := {"quoi": o.quoi, "kg": o.kg, "est": est, "nord": nord, "alt": alt, "noeud": noeud}
	if o.has("eau_kg"):
		p.eau_kg = o.eau_kg
	poses.append(p)
	_ancrer(noeud, est, nord, alt, fposmod(est * 7.0 + nord * 3.0, TAU))
	if UNITE_KG.has(o.quoi):
		_montrer_tas(p)


func _prendre(p: Dictionary) -> void:
	if p.kg > 1.5 * UNITE_KG.get(p.quoi, INF):
		# Un tas : on n'en prend que ce que deux bras portent.
		porte = {"quoi": p.quoi, "kg": UNITE_KG[p.quoi]}
		p.kg -= UNITE_KG[p.quoi]
		_montrer_tas(p)
		evenement.emit("prise")
		return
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
	if porte.quoi == "seau" and _puiser(ici):
		evenement.emit("pose")
		return
	var d := depot_pres(ici.x, ici.y, DEPOT_RAYON_M)
	if ici.z < -1.0:
		# Au large, la mer le rapporte sur la plage : rien ne se perd.
		d = depots[0]
		if porte.quoi == "seau":
			ici = Vector3(plage(-8.0, 10.5).x, plage(-8.0, 10.5).y, sol_m(plage(-8.0, 10.5).x, plage(-8.0, 10.5).y))
	if d and porte.quoi != "seau":
		_ranger(d, porte.quoi, porte.kg)
	else:
		_poser_au_sol(porte, ici.x, ici.y, ici.z)
	porte = {}
	evenement.emit("pose")


## Plonge le seau ici, s'il y a de l'eau : rivière, mer, ou creux de la mine.
## Simplification : l'eau de mer vaut l'eau douce.
func _puiser(ici: Vector3) -> bool:
	var manque: float = SEAU_EAU_KG - porte.eau_kg
	if manque <= 0.0:
		return false
	if mine.immersion_m(mine.global_transform.affine_inverse() * point(ici.x, ici.y, ici.z)) > 0.05:
		manque = minf(manque, mine.galerie.eau_kg)
		mine.galerie.eau_kg -= manque
	elif ici.z > -0.05 and planete.relief.rivieres.ecart_m(ici.x, ici.y) >= 0.3:
		return false
	porte.eau_kg += manque
	return true


func _toucher(debut: Vector3, trajet: Vector3) -> Dictionary:
	var rayon := PhysicsRayQueryParameters3D.create(debut, debut + trajet)
	rayon.exclude = [joueur.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(rayon)


func viser() -> Dictionary:
	return _toucher(joueur.oeil().origin, -joueur.oeil().basis.z * PORTEE_M)


## La machine visée, ou celle dont on vise une manette, une prise ou le crochet.
static func _machine_de(v: Dictionary) -> Machine:
	var corps: Node = v.collider if v else null
	if corps and corps.get_meta("role", "") == "siege":
		return (corps.get_parent() as Chariot).machine
	return (corps.get_parent() if corps and ["manette", "prise", "crochet"].any(corps.has_meta) else corps) as Machine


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
	if tire_un_fil():
		_finir_fil(v)
		return true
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
		"machine", "manette", "prise", "crochet", "siege":
			var m: MachinePosee = _machine_de(v).posee
			if porte.quoi == "bois" and m.bois_kg + porte.kg <= MachinePosee.RESERVE_MAX_KG:
				m.bois_kg += porte.kg
				porte = {}
				pris = true
			elif porte.quoi == "seau":
				var eau := minf(porte.eau_kg, MachinePosee.RESERVE_MAX_KG - m.eau_kg)
				m.eau_kg += eau
				porte.eau_kg -= eau
				pris = eau > 0.0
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
	elif role in ["", "objet"] or role == "mine" and porte.quoi == "seau":
		_lacher_ici(v)
	else:
		evenement.emit("refus")


# --- Machines ---

func preparer_machine() -> void:
	if porte or a_bord:
		evenement.emit("refus")
		return
	pose_en_cours = not pose_en_cours
	_viser_pose()


## Le plan du monde bleu, même si on n'y est pas encore allé.
func plan_voulu() -> Plan:
	if bleu.mecanisme == null:
		bleu._ouvrir()
	return bleu.plan


## Ce qui paierait la machine ici : le dépôt de la plage, ou ce qui traîne autour.
func depot_payeur() -> Dictionary:
	var d := depot_pres(pose_ici.x, pose_ici.y, MOUILLAGE_M if pose_a_bord else CHANTIER_M)
	return d if d or pose_a_bord else {"stock": matieres_autour(pose_ici.x, pose_ici.y)}


func peut_poser() -> bool:
	if pose_a_bord:
		if bateau.machine:
			return false
	elif pose_ici.z < 0.3 or trop_de_machines(plan_voulu()):
		return false
	if MachinePosee.alleger(plan_voulu()).pieces.is_empty():
		return false  # une feuille vide ne fait pas une machine
	return assez(depot_payeur(), MachinePosee.cout_kg(plan_voulu()))


func trop_de_machines(plan: Plan) -> bool:
	var tourne := _a_un_axe(plan)
	var pareilles := machines.filter(func(m: Machine) -> bool: return _a_un_axe(m.posee.plan) == tourne).size()
	return pareilles >= (MACHINES_MAX if tourne else POSTES_MAX)


static func _a_un_axe(plan: Plan) -> bool:
	return plan.pieces.values().any(func(p: Dictionary) -> bool: return p.type in Pieces.TOURNANTES)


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
	var d := depot_payeur()
	if d.has("noeud"):
		_payer(d, MachinePosee.cout_kg(plan))
	else:
		_prendre_autour(pose_ici.x, pose_ici.y, MachinePosee.cout_kg(plan))
	if pose_a_bord:
		bateau.poser_machine(Machine.new(plan))
	else:
		_creer_machine(plan, {}, pose_ici.x, pose_ici.y, pose_ici.z, pose_ici.w)
	evenement.emit("construit")


func _creer_machine(plan: Plan, e: Dictionary, est: float, nord: float, alt: float, cap: float) -> void:
	var m := Machine.new(plan, e)
	machines.append(m)
	if Chariot.a_des_roues(m.posee.plan):
		var c := Chariot.new(m)
		c.transform = repere(est, nord, alt + LACHE_M, cap)
		add_child(c)
		planete.objets.append(c)
	else:
		_ancrer(m, est, nord, alt, cap)
	m.respirer(planete.air_en(m.global_position))


static func chariot_de(m: Machine) -> Chariot:
	return m.get_parent() as Chariot


## Posée pour de bon : ni dans le bateau, ni sur des roues.
func tient_en_place(m: Machine) -> bool:
	return m in machines and chariot_de(m) == null


## est, nord, altitude, cap.
func _place_de(m: Machine) -> Vector4:
	var c := chariot_de(m)
	if c == null:
		return _ancres[m]
	var ou := reperer(c.global_position)
	var droite := repere(ou.x, ou.y, ou.z).basis.inverse() * c.global_basis.x
	return Vector4(ou.x, ou.y, ou.z, atan2(-droite.z, droite.x))


func _retirer(m: Machine) -> void:
	var c := chariot_de(m)
	if c == null:
		_oter(m)
		return
	if conduit == c:
		_descendre_du_chariot()
	planete.oublier(c)
	c.queue_free()


## Ce qui est accroché à une corde se décroche, un câble branché à la prise visée se débranche. Sinon la machine part, avec tous les siens.
## Tout revient, au kilo près : au dépôt s'il est près, sinon par terre.
func demonter() -> void:
	if tire_un_fil():
		cables.lacher()
		cordes.lacher()
		return
	var v := viser()
	if v and cordes.tient(v.collider):
		cordes.decrocher(v.collider)
		evenement.emit("pose")
		return
	if not _machine_de(v):
		return
	var m := _machine_de(v)
	var prise: String = v.collider.get_meta("prise", "")
	if prise and cables.est_branchee(m, prise):
		cables.debrancher(m, prise)
		evenement.emit("construit")
		return
	var ou := reperer(m.global_position)
	var d := depot_pres(ou.x, ou.y, MOUILLAGE_M)
	var a_bord_du_bateau := bateau and bateau.machine == m
	if d:
		_rendre(m, d)
	elif a_bord_du_bateau:
		evenement.emit("refus")
		return
	else:
		var kg := m.cout_kg.duplicate()
		kg.bois += m.posee.etat().bois_kg
		etaler(kg, ou.x, ou.y)
	cables.debrancher(m)
	cordes.quitter(m)
	if a_bord_du_bateau:
		bateau.machine = null
		m.queue_free()
	else:
		machines.erase(m)
		_retirer(m)
	evenement.emit("construit")


## Des matières qui reviennent ici (est, nord) : au dépôt s'il est près, sinon par terre.
func rendre(kg: Dictionary, ici: Vector3, rayon_m: float) -> void:
	var d := depot_pres(ici.x, ici.y, rayon_m)
	if d.is_empty():
		etaler(kg, ici.x, ici.y)
		return
	for quoi: String in kg:
		_ranger(d, quoi, kg[quoi])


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
		if m.posee.sortie and chariot_de(m) == null and e < distance:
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
	if bateau or not assez(depots[0], Bateau.COUT):
		evenement.emit("refus")
		return
	_payer(depots[0], Bateau.COUT)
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
			depots[0].stock[c.quoi] += c.kg
	bateau.cargaison.clear()
	if bateau.machine:
		_rendre(bateau.machine, depots[0])
		bateau.machine.queue_free()
		bateau.machine = null
	_montrer_stock(depots[0])
	if en_bateau():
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


# --- Chariots ---

func en_bateau() -> bool:
	return a_bord and conduit == null


func _monter(c: Chariot) -> void:
	a_bord = true
	conduit = c
	c.conducteur = true
	c.add_collision_exception_with(joueur)
	joueur.global_basis = Basis.looking_at(c.global_basis.x * c.avant, c.global_basis.y)
	joueur.regarder_droit()
	_suivre_chariot()


func _descendre_du_chariot() -> void:
	var c := conduit
	a_bord = false
	conduit = null
	c.conducteur = false
	c.barre = 0.0
	c.remove_collision_exception_with(joueur)
	# Sur le côté, devant les manettes.
	var ou := reperer(c.global_transform * (c.place_conducteur() + Vector3(0.0, 0.0, 0.5 * c.machine.profond.y + 1.2)))
	teleporter(ou.x, ou.y, sol_m(ou.x, ou.y) + pieds_m() + 0.1, joueur.cap_rad(repere(ou.x, ou.y, ou.z).basis))


func _suivre_chariot() -> void:
	joueur.accompagner(conduit.global_transform * conduit.place_conducteur(), _place_de(conduit.machine).w)


func manier_outil() -> void:
	if conduit and conduit.manier_outil():
		evenement.emit("prise")


## Dehors, le temps des machines ne passe plus vite que si aucun véhicule ne bouge.
func _un_chariot_roule() -> bool:
	return machines.any(func(m: Machine) -> bool: return chariot_de(m) != null and chariot_de(m).roule())


# --- Touche E ---

## Renvoie false si rien n'est à portée.
func utiliser() -> bool:
	var v := viser()
	var corps: Node = v.collider if v else null
	if tire_un_fil():
		_finir_fil(v)
		return true
	match corps.get_meta("role", "") if corps else "":
		"machine":
			(corps as Machine).utiliser()
			return true
		"siege":
			if not a_bord:
				_monter(corps.get_parent() as Chariot)
				return true
		"prise":
			evenement.emit("prise" if cables.tirer(corps.get_parent() as Machine, corps.get_meta("prise")) else "refus")
			return true
		"crochet":
			evenement.emit("prise" if cordes.prendre(corps.get_parent() as Machine, corps.get_meta("crochet")) else "refus")
			return true
		"manette":
			(corps.get_parent() as Machine).posee.basculer(corps.get_meta("manette"))
			return true
		"forge":
			pose_en_cours = false
			forge.entrer(joueur)
			return true
		"cage":
			pose_en_cours = false
			forge.cage.entrer(joueur)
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
	if conduit:
		_descendre_du_chariot()
		return true
	if a_bord:
		_descendre()
		return true
	return false


## Un câble ou un crochet dans la main : pas de place pour autre chose.
func tire_un_fil() -> bool:
	return not (cables.en_main.is_empty() and cordes.en_main.is_empty())


## Le câble se branche si on vise une autre prise, le crochet s'accroche à un tronc ou à un rocher. Sinon on lâche.
func _finir_fil(v: Dictionary) -> void:
	var corps: Node = v.collider if v else null
	var role: String = corps.get_meta("role", "") if corps else ""
	if cordes.en_main:
		if corps and cordes.accrocher(corps, v.position):
			evenement.emit("construit")
		elif role in ["bois", "bloc", "arbre"]:
			evenement.emit("refus")  # encore tenu au sol
		else:
			cordes.lacher()
			evenement.emit("pose")
	elif role != "prise":
		cables.lacher()
		evenement.emit("pose")
	elif cables.brancher(corps.get_parent() as Machine, corps.get_meta("prise")):
		evenement.emit("construit")
	else:
		evenement.emit("refus")


func eteindre() -> void:
	var v := viser()
	if _machine_de(v):
		_machine_de(v).posee.eteindre()


# --- Le temps ---

func _physics_process(delta: float) -> void:
	if not en_cours:
		return
	duree_s += delta
	_sauvee_s += delta
	if _sauvee_s > SAUVEGARDE_S:
		sauvegarder()
	var gaffe := 0.0
	if conduit:
		var veut := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		if veut:
			conduit.commander(veut > 0.0)
		conduit.barre = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	elif a_bord:
		gaffe = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		bateau.barre = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	pas_par_image = 1
	if Input.is_physical_key_pressed(KEY_T) and not cordes.tire() and not _un_chariot_roule():
		var en_panne := en_bateau() and (not bateau.machine or absf(bateau.machine.posee.vitesse_rad_s()) < 0.1 and not bateau.machine.posee.allumee)
		pas_par_image = PAS_DERIVE if en_panne else PAS_VITE
	var debut := Time.get_ticks_usec()
	for i in pas_par_image:
		_avancer(delta, gaffe)
		if (Time.get_ticks_usec() - debut) * 1e-6 > CALCUL_MAX_S and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
			break  # trop de machines pour aller plus vite
	if bateau:
		_placer_bateau()
	if conduit:
		_suivre_chariot()
	elif a_bord:
		_suivre_bateau()
	if pose_en_cours:
		_viser_pose()


func _avancer(duree: float, gaffe: float) -> void:
	var entraine := machine_de_la_pompe()
	var travail_pompe_j := 0.0
	var actives: Array[Machine] = []
	actives.assign(machines.filter(func(m: Machine) -> bool: return m.global_position.distance_to(joueur.global_position) <= DISTANCE_ACTIVE_M))
	cables.avancer(duree, actives)
	cordes.avancer(duree)
	_depuis_air_s += duree
	var change_d_air := _depuis_air_s > AIR_S
	if change_d_air:
		_depuis_air_s = 0.0
	for m in actives:
		var c := chariot_de(m)
		if m.casseur and "recolte" in annexes and (c == null or planete.sol_pret(c) and c.can_process()):
			m.casseur.avancer(duree, annexes.recolte, 1.0 / pas_par_image)
		if c:
			if change_d_air:
				m.respirer(planete.air_en(c.global_position))
			if planete.sol_pret(c) and c.can_process():
				c.avancer(duree, planete.gravite_en(c.global_position), 1.0 / pas_par_image)
			else:
				c.attendre()
		elif m == entraine:
			var couple := mine.galerie.couple_pompe_nm()
			travail_pompe_j = m.avancer(duree, func(_w: float) -> float: return couple)
			mine.angle_pompe_rad = fposmod(mine.angle_pompe_rad + m.posee.vitesse_rad_s() * duree, TAU)
		else:
			m.avancer(duree)
	if mine.global_position.distance_to(joueur.global_position) < DISTANCE_ACTIVE_M:
		mine.galerie.avancer(duree, travail_pompe_j)
	if bateau and (en_bateau() or bateau.global_position.distance_to(joueur.global_position) < DISTANCE_ACTIVE_M):
		if bateau.machine and change_d_air:
			bateau.machine.respirer(planete.air_en(bateau.global_position))
		if en_bateau():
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
