extends RefCounted
## Fait marcher un plan : axes, vapeur, feu, pompes, treuils.
## Reconstruit quand le plan change ; les pièces qui restent gardent leur état.
##
## Voir la méthode et les simplifications dans taches/06-monde-bleu.md.

const Air := preload("res://sim/air.gd")
const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Axes := preload("res://sim/axes.gd")
const Reseau := preload("res://sim/reseau_gaz.gd")
const Chambre := preload("res://sim/chambre.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Feu := preload("res://sim/feu.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")
const Mouvement := preload("res://sim/mouvement.gd")
const Electricite := preload("res://sim/electricite.gd")
const Cuivre := preload("res://sim/cuivre.gd")
const Etagere := preload("res://sim/etagere.gd")
const Paroi := preload("res://sim/paroi.gd")
const Poids := preload("res://sim/poids.gd")
const Roulage := preload("res://sim/roulage.gd")
const Foreuse := preload("res://sim/foreuse.gd")

const SOUS_PAS_S := Machine.SOUS_PAS_S
const PAS_THERMIQUE := Machine.PAS_THERMIQUE

const CHARBON_KG := 2.0
const CHARBON_J_KG := 1.5e7  # ce qui arrive à la chaudière, la moitié part en fumée
const TIRAGE_SANS_CONDUIT := 0.3

const SOUPAPE_M2 := 1.0e-4
const SOUPAPE_LEVEE_PA := 3.0e4  # de sa pression à sa pleine ouverture

const EAU_FROIDE_K := 288.15
const PUITS_EAU_KG := 60.0
const PUITS_AIRE_M2 := 0.03
const PUITS_RETOUR_S := 60.0
const CHAUDIERE_PLEINE := 0.9

const ROBINET_M2 := 1.5e-3  # grand ouvert, il ne gêne pas
const PALIER_FIN_NM := 0.03
const VISQUEUX_FIN_NM_S := 0.002

const RHO_FONTE_KG_M3 := 7200.0
const EPAISSEUR_DENTS_M := 0.01
const EPAISSEUR_POULIE_M := 0.008
const PESANTEUR_RESSORT_M_S2 := 9.81

var plan: Plan
var gravite_m_s2 := 9.81
var air := Air.new()  ## Se change avec respirer().
var axes := Axes.new()
var gaz := Reseau.new()

# État des pièces, par identifiant. Lu par l'affichage.
var axe_de := {}  ## Pièce tournante -> son axe.
var chaudieres := {}
var cylindres := {}
var tiroirs := {}
var soupapes := {}
var foyers := {}
var treuils := {}
var cordes := {}  ## Les treuils posés dehors, sans leur poids : {axe, tension_n : ce que la charge retient, enroule_m, couple_nm, reste_j}
var pompes := {}
var puits := {}
var robinets := {}
var sifflets := {}
var roues := {}  ## Roues à pales.
var roues_sol := {}  ## Celles qui roulent : {axe, rayon_m, pneu : rang dans axes.courroies, charge_n, elan_ns : donné au véhicule depuis rouler()}
var axe_sol := -1  ## Le véhicule qui avance, en m/s vers la droite du plan. -1 sans roue.
var pousse_sol_n := 0.0  ## Ce que la pente et les cordes ajoutent, vers la droite du plan.
var lampes := {}
var marteaux := {}  ## Voir Recepteurs.marteau_neuf(). vise : son réglage. essai_j : ce que la pierre d'essai a reçu. fendues : combien.
var toupies := {}  ## {axe, tete_m, appui_n : ce qui l'appuie sur la roche, baisse : où en est son bras, arrache_m3 : depuis le début}
var dehors := false  ## Posée : plus de pierres d'essai, la vraie roche vient de monde/casseur.gd.
var freins := {}
var ressorts := {}
var cliquets := {}
var balanciers := {}
var regulateurs := {}
var manettes := {}  ## Au bord de la feuille : {position}. Dehors, le joueur les change sans reconstruire.
var leviers := {}  ## Ce qu'une manette ou des boules manœuvrent. tenue : où la main le laisse. valeur : après les boules.
var sirenes := {}
var piles := {}
var dynamos := {}
var ampoules := {}
var prises := {}  ## {essai_v, courant_a : ce qui entre par le câble, essai_a, recu_j}
var fils: Array[Dictionary] = []  ## Ce qui est relié par des fils : {tension_v, piles, dynamos, ampoules, prises}
var fil_de := {}  ## "pièce/attache" -> rang dans fils.
var tuyaux := {}  ## Lien -> passages du réseau : {passage, joint}
var courroies := {}  ## Lien -> rang dans axes.courroies.

# La main sur une pièce tournante
var main_piece := ""
var main_vitesse_rad_s := 0.0

# Bilan depuis la construction
var depart_j := 0.0
var depart_eau_kg := 0.0
var chaleur_j := 0.0  ## Reçue par les chaudières.
var pertes_j := 0.0
var travail_piston_j := 0.0
var travail_atmosphere_j := 0.0
var travail_main_j := 0.0
var travail_paroi_j := 0.0  ## Pris à la vapeur pour gonfler les pièces forgées.
var travail_pompe_j := 0.0
var eau_montee_kg := 0.0
var travail_utile_pompe_j := 0.0  ## Masse x gravité x hauteur de l'eau montée.
var alimentation_j := 0.0  ## Énergie de l'eau poussée dans les chaudières.
var alimentation_kg := 0.0
var eau_reseau_kg := 0.0  ## Prise au trou d'eau.
var chute_j := 0.0  ## Donnée aux roues par les chutes d'eau.
var choc_marteau_j := 0.0
var bobine_j := 0.0  ## Chaleur perdue dans le fil des dynamos et dans les piles.
var travail_corde_j := 0.0  ## Donné à ce que les cordes tirent dehors, moins ce qui en est revenu.
var sol_j := 0.0  ## Donné au véhicule par la pente, les chocs et les cordes, moins ce qu'il leur a rendu.
var prise_j := 0.0  ## Reçue par les prises, moins ce qu'elles ont donné.
var pile_j := 0.0  ## Donnée par les piles, moins ce qu'on y a renvoyé : elles ne se rechargent pas.
var pertes_balancier_j := 0.0
var lumiere_j := 0.0  ## Rayonnée par les filaments.

var _compte := 0
var _axes_lourds := {}  # axe -> vrai s'il porte autre chose que des pièces légères


func _init(p_plan: Plan, ancien: RefCounted = null) -> void:
	plan = p_plan
	if ancien:
		gravite_m_s2 = ancien.gravite_m_s2
		air = ancien.air
	_monter_leviers()
	_monter_axes(ancien)
	_monter_chambres(ancien)
	_monter_gaz()
	_monter_fils(ancien)
	axes.assembler()
	gaz.assembler()
	for id: String in cylindres:
		_placer_piston(cylindres[id], ancien.cylindres.get(id) if ancien else null)
	for id: String in pompes:
		var p: Dictionary = pompes[id]
		p.course_faite_m = _course_faite(p, _angle(p)) if p.axe >= 0 else p.course_faite_m
		p.contenu_kg = minf(p.contenu_kg, p.aire_m2 * p.course_faite_m * Chambre.RHO_EAU_KG_M3)
	_actionner(true)
	respirer(air)
	depart_j = energie_j()
	depart_eau_kg = eau_kg()


## Change l'air autour de la machine. Ce qui est dedans ne bouge pas : les passages s'en chargent.
## montee_ici : elle vient d'être assemblée, ce qui n'est pas chaud est plein de l'air d'ici.
func respirer(nouveau: Air, montee_ici := false) -> void:
	air = nouveau
	gaz.pression_ext_pa = air.pression_pa
	if montee_ici:
		for c: Dictionary in chaudieres.values() + cylindres.values():
			c.chambre.remplir_d_air(air.pression_pa)
	for c: Dictionary in chaudieres.values() + cylindres.values():
		c.chambre.pression_ext_pa = air.pression_pa
		c.chambre.temperature_ext_k = air.temperature_k


# --- Construction ---

func _monter_leviers() -> void:
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if piece.type == "trou_levier":
			manettes[id] = {"position": piece.position}
		elif Pieces.ATTACHES.get(piece.type, {}).has("levier"):
			var bouts := _au_bout(id, "levier")
			leviers[id] = {"type": piece.type, "reglage": piece[Pieces.COMMANDES[piece.type]], "tenue": 0.0, "valeur": 0.0, "courroies": [],
					"manettes": bouts.filter(func(b: String) -> bool: return plan.pieces[b].type == "trou_levier"),
					"regulateurs": bouts.filter(func(b: String) -> bool: return plan.pieces[b].type == "regulateur")}
	for l: Dictionary in leviers.values():
		_lire_levier(l)


## Plusieurs manettes sur la même pièce : celle qui arrête le plus l'emporte. Les boules ferment, coupent ou freinent.
func _lire_levier(l: Dictionary) -> void:
	var freine: bool = l.type == "frein"
	l.tenue = l.reglage
	if l.manettes:
		var positions: Array = l.manettes.map(func(m: String) -> float: return manettes[m].position)
		l.tenue = positions.max() if freine else positions.min()
	var ferme := 0.0
	for r: String in l.regulateurs:
		ferme = maxf(ferme, regulateurs[r].fermeture if regulateurs.has(r) else 0.0)
	l.valeur = l.tenue + (1.0 - l.tenue) * ferme if freine else l.tenue * (1.0 - ferme)


## Les tringles bougent : ce qu'elles tirent suit aussitôt.
func _actionner(tout := false) -> void:
	for id: String in leviers:
		var l: Dictionary = leviers[id]
		if not tout and l.manettes.is_empty() and l.regulateurs.is_empty():
			continue
		_lire_levier(l)
		match l.type:
			"robinet":
				gaz.aire_m2[robinets[id].passage] = ROBINET_M2 * l.valeur
			"frein":
				freins[id].couple_nm = Mouvement.FREIN_NM * l.valeur
			"embrayage":
				for lien: String in l.courroies:
					axes.courroies[courroies[lien]].prise_n = minf(_prise_n(plan.liens[lien].de), _prise_n(plan.liens[lien].vers))
			"interrupteur":
				if absf(l.valeur - 0.5) > 0.05 and l.ferme != (l.valeur > 0.5):
					_grouper_fils()


func _monter_axes(ancien: RefCounted) -> void:
	var centres: Array[Vector2] = []
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if not piece.type in Pieces.TOURNANTES:
			continue
		var ici := Pieces.position(piece)
		var axe := -1
		for i in centres.size():
			if centres[i].distance_to(ici) < Pieces.MEME_AXE_M:
				axe = i
		if axe < 0:
			centres.append(ici)
			axe = axes.ajouter(0.0)
		var inertie := _inertie_kg_m2(piece)
		if ancien and ancien.axe_de.has(id):
			# Les pièces enfilées sur un même axe finissent à la même vitesse : l'élan se partage.
			var avant: int = ancien.axe_de[id]
			if axes.inertie_kg_m2[axe] == 0.0:
				axes.angle_rad[axe] = ancien.axes.angle_rad[avant]
			axes.vitesse_rad_s[axe] = (axes.vitesse_rad_s[axe] * axes.inertie_kg_m2[axe]
					+ ancien.axes.vitesse_rad_s[avant] * inertie) / (axes.inertie_kg_m2[axe] + inertie)
		else:
			axes.vitesse_rad_s[axe] *= axes.inertie_kg_m2[axe] / (axes.inertie_kg_m2[axe] + inertie)
		axes.inertie_kg_m2[axe] += inertie
		axe_de[id] = axe
		if not piece.type in Pieces.LEGERES:
			_axes_lourds[axe] = true
		match piece.type:
			"roue_pales":
				var chute := Pieces.voisin(plan, id, "eau")
				if chute and plan.pieces[chute[0]].type != "trou_chute":
					chute = []  # deux roues reliées entre elles ne se donnent rien
				roues[id] = {"axe": axe, "rayon_m": piece.rayon_m, "passage": -1, "deja_kg": 0.0, "couple_vapeur_nm": 0.0,
						"couple_eau_nm": 0.0, "chute_m": plan.pieces[chute[0]].hauteur_m if chute else 0.0, "eau_kg_s": 0.0}
			"roue":
				roues_sol[id] = {"axe": axe, "rayon_m": piece.rayon_m, "pneu": -1, "charge_n": 0.0, "elan_ns": 0.0}
			"lampe":
				var avant_k: Dictionary = ancien.lampes[id] if ancien and ancien.lampes.has(id) else {}
				lampes[id] = {"axe": axe, "tours": piece.tours, "couple_nm": 0.0, "grillee": avant_k.get("grillee", false),
						"temperature_k": avant_k.get("temperature_k", Recepteurs.T_AMBIANTE_K)}
			"marteau":
				marteaux[id] = Recepteurs.marteau_neuf(piece.masse_kg)
				if ancien and ancien.marteaux.has(id):
					marteaux[id] = ancien.marteaux[id].duplicate()
					marteaux[id].masse_kg = piece.masse_kg
				marteaux[id].merge({"axe": axe, "vise": piece.vise}, true)
				marteaux[id].merge({"essai_j": 0.0, "fendues": 0})
			"toupie":
				toupies[id] = {"axe": axe, "tete_m": piece.tete_m, "appui_n": piece.appui_n, "baisse": piece.baisse, "arrache_m3": 0.0}
				if ancien and ancien.toupies.has(id):
					toupies[id].merge({"baisse": ancien.toupies[id].baisse, "arrache_m3": ancien.toupies[id].arrache_m3}, true)
			"frein":
				freins[id] = {"axe": axe, "couple_nm": 0.0}
			"ressort":
				# Le régler, c'est le remonter à la main d'autant de tours.
				var tordu: float = piece.remonte_tours * TAU
				if ancien and ancien.ressorts.has(id):
					tordu += ancien.ressorts[id].tordu_rad - ancien.ressorts[id].remonte_rad
				ressorts[id] = {"axe": axe, "raideur_nm_rad": piece.raideur_nm_rad, "couple_nm": 0.0, "reste_j": 0.0, "remonte_rad": piece.remonte_tours * TAU,
						"tordu_rad": clampf(tordu, -Mouvement.RESSORT_TOURS * TAU, Mouvement.RESSORT_TOURS * TAU)}
			"cliquet":
				cliquets[id] = {"axe": axe, "sens": piece.sens, "jeu_rad": 0.0, "clics": 0}
				if ancien and ancien.cliquets.has(id) and ancien.cliquets[id].sens == piece.sens:
					cliquets[id].merge({"jeu_rad": ancien.cliquets[id].jeu_rad, "clics": ancien.cliquets[id].clics}, true)
			"balancier":
				balanciers[id] = ancien.balanciers[id].duplicate() if ancien and ancien.balanciers.has(id) else Mouvement.balancier_neuf(piece.longueur_m)
				balanciers[id].merge({"axe": axe, "longueur_m": piece.longueur_m, "pousse_nm": 0.0, "tenu": false}, true)
			"regulateur":
				regulateurs[id] = {"axe": axe, "contrepoids_kg": piece.contrepoids_kg, "cos": 1.0, "fermeture": 0.0}
				if ancien and ancien.regulateurs.has(id):
					regulateurs[id].merge({"cos": ancien.regulateurs[id].cos, "fermeture": ancien.regulateurs[id].fermeture}, true)
			"dynamo":
				dynamos[id] = {"axe": axe, "v_par_rad_s": Recepteurs.DYNAMO_V_S_PAR_TOUR * piece.tours, "ohm": Recepteurs.FIL_OHM_PAR_TOUR * piece.tours,
						"courant_a": 0.0, "couple_nm": 0.0, "reste_j": 0.0}
		if piece.type == "treuil":
			treuils[id] = {"axe": axe, "poids_kg": piece.poids_kg, "couple_nm": 0.0, "reste_j": 0.0,
					"corde_m": ancien.treuils[id].corde_m if ancien and ancien.treuils.has(id) else 0.0}
	var roues: Array = plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == "engrenage")
	for i in roues.size():
		for j in i:
			var a: Dictionary = plan.pieces[roues[i]]
			var b: Dictionary = plan.pieces[roues[j]]
			if axe_de[roues[i]] != axe_de[roues[j]] and Pieces.s_engrenent(a, b):
				axes.engrener(axe_de[roues[i]], axe_de[roues[j]], a.dents, b.dents)
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		if plan.nature(lien.de, lien.port_de) != "courroie":
			continue
		var a: Dictionary = plan.pieces[lien.de]
		var b: Dictionary = plan.pieces[lien.vers]
		if axe_de[lien.de] == axe_de[lien.vers] or not Pieces.meme_rang(a, b):
			continue  # de travers, la courroie saute des poulies
		courroies[id] = axes.relier_courroie(axe_de[lien.de], axe_de[lien.vers], a.rayon_m, b.rayon_m,
				Pieces.position(a).distance_to(Pieces.position(b)), minf(_prise_n(lien.de), _prise_n(lien.vers)))
		for bout: String in [lien.de, lien.vers]:
			if leviers.has(bout):
				leviers[bout].courroies.append(id)
		if ancien and ancien.courroies.has(id):
			axes.courroies[-1].temperature_k = ancien.axes.courroies[ancien.courroies[id]].temperature_k
	_poser_les_roues(ancien)


## Le sol est un axe de plus, qui va tout droit. Dans le monde bleu, les roues tournent sur un rouleau
## aussi lourd à lancer que la machine et son conducteur : elle y roule comme elle roulerait dehors, à plat.
func _poser_les_roues(ancien: RefCounted) -> void:
	if roues_sol.is_empty():
		return
	var masse := Poids.masse_kg(plan) + Roulage.CONDUCTEUR_KG
	axe_sol = axes.ajouter(masse)
	if ancien and ancien.axe_sol >= 0:
		axes.vitesse_rad_s[axe_sol] = ancien.axes.vitesse_rad_s[ancien.axe_sol]
		axes.angle_rad[axe_sol] = ancien.axes.angle_rad[ancien.axe_sol]
	for r: Dictionary in roues_sol.values():
		r.charge_n = masse * gravite_m_s2 / roues_sol.size()
		r.pneu = axes.poser_roue(r.axe, axe_sol, r.rayon_m, Roulage.ADHERENCE * r.charge_n)


## Dehors : la vitesse du véhicule, ce qu'il pèse, ce que chaque roue porte, et ce qui le pousse en plus.
func rouler(vitesse_m_s: float, masse_kg: float, charges_n: Dictionary, pousse_n: float) -> void:
	var avant_j := 0.5 * axes.inertie_kg_m2[axe_sol] * pow(axes.vitesse_rad_s[axe_sol], 2.0)
	axes.imposer_sol(axe_sol, masse_kg, vitesse_m_s)
	sol_j += 0.5 * masse_kg * vitesse_m_s * vitesse_m_s - avant_j
	pousse_sol_n = pousse_n
	for id: String in roues_sol:
		var r: Dictionary = roues_sol[id]
		r.charge_n = charges_n.get(id, 0.0)
		r.elan_ns = 0.0
		axes.courroies[r.pneu].prise_n = Roulage.ADHERENCE * r.charge_n


## Les embrayages et les freins qui ne servent qu'à un treuil. Aucun si les roues tournent avec le tambour.
func levage() -> Array[String]:
	var vus: Array[int] = []
	var reste: Array[int] = []
	for t: Dictionary in treuils.values() + cordes.values():
		reste.append(t.axe)
	var trouves: Array[String] = []
	while reste:
		var axe: int = reste.pop_back()
		if axe in vus:
			continue
		vus.append(axe)
		for id: String in axe_de:
			if axe_de[id] != axe:
				continue
			var piece: Dictionary = plan.pieces[id]
			match piece.type:
				"roue":
					return []
				"frein":
					trouves.append(id)
				"engrenage":
					for autre: String in axe_de:
						if plan.pieces[autre].type == "engrenage" and autre != id and Pieces.s_engrenent(piece, plan.pieces[autre]):
							reste.append(axe_de[autre])
		for id: String in courroies:
			var bouts := [plan.liens[id].de, plan.liens[id].vers]
			if not axe in bouts.map(func(b: String) -> int: return axe_de[b]):
				continue
			var lachent := bouts.filter(func(b: String) -> bool: return plan.pieces[b].type == "embrayage")
			if lachent:
				trouves.append_array(lachent)
			else:
				reste.append_array(bouts.map(func(b: String) -> int: return axe_de[b]))
	return trouves


## Rien sous les roues : elles tournent dans le vide.
func lever_les_roues() -> void:
	if axe_sol >= 0:
		rouler(0.0, axes.inertie_kg_m2[axe_sol], {}, 0.0)


func _prise_n(id: String) -> float:
	return leviers[id].valeur * Mouvement.EMBRAYAGE_NM / plan.pieces[id].rayon_m if leviers.has(id) else INF


func _inertie_kg_m2(piece: Dictionary) -> float:
	var r := Pieces.rayon_m(piece)
	match piece.type:
		"volant":
			return 0.5 * Machine.RHO_ACIER_KG_M3 * PI * pow(r, 4.0) * Machine.VOLANT_EPAISSEUR_M
		"roue":
			return 0.5 * Roulage.masse_kg(r) * r * r
		"engrenage":
			return 0.5 * RHO_FONTE_KG_M3 * PI * pow(r, 4.0) * EPAISSEUR_DENTS_M
		"poulie":
			return 0.5 * RHO_FONTE_KG_M3 * PI * pow(r, 4.0) * EPAISSEUR_POULIE_M + 1e-5
		"treuil":
			return piece.poids_kg * r * r
		"manivelle":
			return 0.5 * r * r + 1e-4
		"roue_pales":
			return 0.5 * Machine.RHO_ACIER_KG_M3 * PI * pow(r, 4.0) * Recepteurs.TOLE_M
		"embrayage":
			return 0.5 * RHO_FONTE_KG_M3 * PI * pow(r, 4.0) * EPAISSEUR_POULIE_M + 3e-3
		"ressort":
			return 0.25 * Mouvement.masse_ressort_kg(piece.raideur_nm_rad) * r * r + 1e-4  # seule sa moitié du dedans suit l'axe
		"balancier", "sirene":
			return 1e-3
		"frein":
			return 3e-3
		"regulateur":
			# Simplification : les boules sont comptées à mi-chemin. L'énergie qui les écarte, 1 J, est négligée.
			return 2.0 * Mouvement.BOULE_KG * pow(0.5 * Mouvement.BRAS_M, 2.0)
		"lampe", "marteau", "dynamo":
			return 2e-3
		"toupie":
			return 0.5 * Foreuse.rouleau_kg(piece.tete_m) * piece.tete_m * piece.tete_m
	return 2e-4


func _monter_chambres(ancien: RefCounted) -> void:
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		match piece.type:
			"chaudiere", "forgee":
				chaudieres[id] = _monter_chaudiere(piece, ancien.chaudieres.get(id) if ancien else null)
			"cylindre":
				cylindres[id] = _monter_bielle(id, piece)
			"pompe":
				var pompe := _monter_bielle(id, piece)
				pompe.contenu_kg = 0.0
				if ancien and ancien.pompes.has(id):
					pompe.contenu_kg = ancien.pompes[id].contenu_kg
					pompe.course_faite_m = minf(piece.course_m, ancien.pompes[id].course_faite_m)
				pompe.source = Pieces.voisin(plan, id, "aspiration")
				pompe.cible = Pieces.voisin(plan, id, "refoulement")
				pompe.debit_kg = 0.0
				pompes[id] = pompe
			"puits":
				puits[id] = {"eau_kg": ancien.puits[id].eau_kg if ancien and ancien.puits.has(id) else PUITS_EAU_KG,
						"profondeur_m": piece.profondeur_m, "venue_kg": 0.0}
			"foyer":
				foyers[id] = {"feu": piece.feu, "puissance_w": 0.0, "chaudiere": "",
						"charbon_kg": ancien.foyers[id].charbon_kg if ancien and ancien.foyers.has(id) else CHARBON_KG,
						"alimente": _mene_a(id, "charbon"), "tirage": 1.0 if _mene_a(id, "fumee") else TIRAGE_SANS_CONDUIT}
	for id: String in foyers:
		for c: String in chaudieres:
			if foyers[id].chaudiere == "" and Pieces.chauffe(plan.pieces[id], plan.pieces[c]):
				foyers[id].chaudiere = c


func _mene_a(id: String, port: String) -> bool:
	var bout := Pieces.voisin(plan, id, port)
	return not bout.is_empty() and plan.pieces[bout[0]].type.begins_with("trou_")


func _monter_chaudiere(piece: Dictionary, ancienne: Variant) -> Dictionary:
	var taille: float = piece.rayon_m / Machine.CHAUDIERE_RAYON_M
	var volume := Machine.CHAUDIERE_VOLUME_M3 * pow(taille, 3.0)
	var depart_kg := Machine.EAU_DEPART_KG * pow(taille, 3.0)
	var flanc := taille * taille  # rapport des surfaces avec la chaudière d'origine
	var metal := Machine.CHAUDIERE_METAL_J_K * flanc
	var paroi: Paroi = null
	if piece.type == "forgee":
		# La même chaudière, mais sa paroi est celle que le joueur a martelée, et elle pèse ce qu'elle pèse.
		var forme := Etagere.prendre(piece.forme)
		paroi = ancienne.paroi if ancienne else Paroi.new(forme)
		volume = paroi.volume_m3
		depart_kg = 0.5 * forme.volume_m3() * Chambre.RHO_EAU_KG_M3
		flanc = forme.rayon_m * forme.longueur_m / (Machine.CHAUDIERE_RAYON_M * Machine.CHAUDIERE_LONGUEUR_M)
		metal = forme.masse_kg() * Cuivre.C_J_KG_K
	var c: Chambre
	if ancienne:
		c = ancienne.chambre
		# Une chaudière plus petite que son eau : le trop-plein est retiré à la main.
		var trop_kg := c.eau_kg - CHAUDIERE_PLEINE * volume * Chambre.RHO_EAU_KG_M3
		if trop_kg > 0.0 or absf(volume / c.volume_m3 - 1.0) > 0.2:
			c = _chambre_neuve(volume, minf(c.eau_kg, 0.5 * volume * Chambre.RHO_EAU_KG_M3), c.temperature_k)
		else:
			c.changer_volume(volume)
	else:
		c = _chambre_neuve(volume, depart_kg, Machine.T_DEPART_K)
	c.surface_m2 = Machine.CHAUDIERE_CHAUFFE_M2 * flanc
	c.capacite_metal_j_k = metal
	c.pertes_w_par_k = Machine.CHAUDIERE_PERTES_W_K * flanc
	return {"chambre": c, "rayon_m": piece.rayon_m, "eclatee": ancienne.eclatee if ancienne else false, "trou": -1, "paroi": paroi}


func _chambre_neuve(volume_m3: float, eau: float, temperature_k: float) -> Chambre:
	return Chambre.new(volume_m3, 0.05, eau, temperature_k)


## Cylindre ou pompe : un piston, une bielle, une manivelle.
func _monter_bielle(id: String, piece: Dictionary) -> Dictionary:
	var c := {"axe": -1, "phase_rad": 0.0, "r_m": 0.0, "bielle_m": 1.0, "impossible": false,
			"diametre_m": piece.diametre_m, "course_m": piece.course_m,
			"aire_m2": PI * piece.diametre_m * piece.diametre_m / 4.0,
			"course_faite_m": 0.0, "couple_nm": 0.0}
	var bout := Pieces.voisin(plan, id, "tige")
	if bout.is_empty():
		return c
	var roue: Dictionary = plan.pieces[bout[0]]
	var vers := Pieces.position(piece) - Pieces.position(roue)
	c.axe = axe_de[bout[0]]
	c.r_m = Pieces.rayon_m(roue)
	c.phase_rad = roue.phase_rad - vers.angle()
	c.bielle_m = vers.length() - c.r_m - 1.1 * piece.course_m - Pieces.TIGE_M
	if c.bielle_m < 1.05 * c.r_m:
		# La bielle ne peut pas faire le tour : tout se coince.
		c.impossible = true
		c.bielle_m = 1.05 * c.r_m
		axes.bloquer(c.axe)
	return c


func _placer_piston(c: Dictionary, ancien: Variant) -> void:
	if c.axe >= 0:
		c.course_faite_m = _course_faite(c, _angle(c))
	elif ancien:
		c.course_faite_m = minf(c.course_m, ancien.course_faite_m)
	var volume := _volume_m3(c)
	c.eclate = ancien.eclate if ancien else false
	var chambre: Chambre = ancien.chambre if ancien else null
	if chambre and absf(volume / chambre.volume_m3 - 1.0) < 0.2:
		chambre.changer_volume(volume)
	else:
		# Neuf, ou démonté à la main : il se remplit d'air.
		var metal_k := chambre.temperature_metal_k if chambre else Machine.T_DEPART_K
		chambre = _chambre_neuve(volume, 0.0, metal_k)
		chambre.brume = true
		chambre.capacite_metal_j_k = Machine.CYLINDRE_METAL_J_K
		chambre.pertes_w_par_k = Machine.CYLINDRE_PERTES_W_K
	chambre.surface_m2 = PI * c.diametre_m * c.course_m
	c.chambre = chambre
	gaz.remplacer_chambre(c.noeud, chambre)


func _monter_gaz() -> void:
	var noeuds := {}
	for id: String in chaudieres:
		noeuds[id + "/vapeur"] = gaz.ajouter_noeud(chaudieres[id].chambre)
	for id: String in cylindres:
		# La vraie chambre vient dans _placer_piston, quand les axes ont leur angle.
		cylindres[id].noeud = gaz.ajouter_noeud(Chambre.new(1e-3, 0.01, 0.0, 300.0))
		noeuds[id + "/lumiere"] = cylindres[id].noeud
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if piece.type == "tiroir":
			for port: String in ["admission", "cylindre", "echappement"]:
				# Une attache de tiroir que rien ne prolonge donne à l'air libre.
				var pris := _est_pris(id, port)
				noeuds[id + "/" + port] = gaz.ajouter_noeud() if pris else Reseau.AIR_LIBRE
			tiroirs[id] = _monter_tiroir(id)
		elif piece.type in ["soupape", "sifflet", "sirene"]:
			noeuds[id + "/entree"] = gaz.ajouter_noeud()
		elif piece.type == "roue_pales":
			noeuds[id + "/jet"] = gaz.ajouter_noeud()
		elif piece.type == "robinet":
			for port: String in ["entree", "sortie"]:
				noeuds[id + "/" + port] = gaz.ajouter_noeud() if _est_pris(id, port) else Reseau.AIR_LIBRE
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		if not lien.has("aire_m2"):
			continue
		var a: int = noeuds[lien.de + "/" + lien.port_de]
		var b: int = noeuds[lien.vers + "/" + lien.port_vers] if lien.vers != "" else Reseau.AIR_LIBRE
		var bride := Pieces.est_bride(plan, lien)
		tuyaux[id] = {"passage": gaz.ajouter_passage(a, b, 1.0 if bride else lien.aire_m2), "bride": bride, "joints": []}
		for bout: String in [lien.de, lien.vers]:
			if chaudieres.has(bout) and not bride:
				tuyaux[id].joints.append({"chaudiere": bout, "passage": gaz.ajouter_passage(noeuds[bout + "/vapeur"], Reseau.AIR_LIBRE)})
	for id: String in tiroirs:
		tiroirs[id].admission = gaz.ajouter_passage(noeuds[id + "/admission"], noeuds[id + "/cylindre"])
		tiroirs[id].echappement = gaz.ajouter_passage(noeuds[id + "/cylindre"], noeuds[id + "/echappement"])
	for id: String in plan.pieces:
		if plan.pieces[id].type == "soupape":
			var bout := Pieces.voisin(plan, id, "entree")
			soupapes[id] = {"pression_pa": plan.pieces[id].pression_pa, "noeud": noeuds[bout[0] + "/" + bout[1]] if bout else 0,
					"passage": gaz.ajouter_passage(noeuds[id + "/entree"], Reseau.AIR_LIBRE)}
		elif plan.pieces[id].type == "sifflet":
			sifflets[id] = {"passage": gaz.ajouter_passage(noeuds[id + "/entree"], Reseau.AIR_LIBRE, Recepteurs.SIFFLET_M2)}
		elif plan.pieces[id].type == "sirene":
			sirenes[id] = {"axe": axe_de[id], "trous": plan.pieces[id].trous,
					"passage": gaz.ajouter_passage(noeuds[id + "/entree"], Reseau.AIR_LIBRE, Mouvement.SIRENE_M2)}
		elif plan.pieces[id].type == "robinet":
			robinets[id] = {"passage": gaz.ajouter_passage(noeuds[id + "/entree"], noeuds[id + "/sortie"])}
	for id: String in roues:
		roues[id].passage = gaz.ajouter_passage(noeuds[id + "/jet"], Reseau.AIR_LIBRE, Recepteurs.BUSE_VAPEUR_M2)
	for id: String in cylindres:
		var c: Dictionary = cylindres[id]
		c.fuite = gaz.ajouter_passage(c.noeud, Reseau.AIR_LIBRE)
		c.trou = gaz.ajouter_passage(c.noeud, Reseau.AIR_LIBRE)
	for id: String in chaudieres:
		chaudieres[id].trou = gaz.ajouter_passage(noeuds[id + "/vapeur"], Reseau.AIR_LIBRE)


## Toutes les pièces accrochées à cette attache.
func _au_bout(id: String, port: String) -> Array[String]:
	var trouvees: Array[String] = []
	for lien: Dictionary in plan.liens.values():
		if lien.de == id and lien.port_de == port:
			trouvees.append(lien.vers)
		elif lien.vers == id and lien.port_vers == port:
			trouvees.append(lien.de)
	return trouvees


func _monter_fils(ancien: RefCounted) -> void:
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		match piece.type:
			"pile":
				piles[id] = {"etages": piece.etages, "courant_a": 0.0,
						"reste_c": ancien.piles[id].reste_c if ancien and ancien.piles.has(id) else Electricite.PILE_CHARGE_C}
			"ampoule":
				var avant: Dictionary = ancien.ampoules[id] if ancien and ancien.ampoules.has(id) else {}
				ampoules[id] = {"grillee": avant.get("grillee", false), "temperature_k": avant.get("temperature_k", Recepteurs.T_AMBIANTE_K)}
			"trou_fil":
				prises[id] = {"essai_v": piece.essai_v, "courant_a": 0.0, "essai_a": 0.0, "recu_j": 0.0}
	_grouper_fils()


## Ce que des fils ou des interrupteurs fermés relient ne fait qu'un.
func _grouper_fils() -> void:
	fils.clear()
	fil_de.clear()
	for id: String in plan.pieces:
		var ports: Dictionary = Pieces.ATTACHES.get(plan.pieces[id].type, {})
		for port: String in ports:
			if ports[port] == "fil":
				fil_de[id + "/" + port] = fil_de.size()
	for lien: Dictionary in plan.liens.values():
		if plan.nature(lien.de, lien.port_de) == "fil":
			_joindre(lien.de + "/" + lien.port_de, lien.vers + "/" + lien.port_vers)
	for id: String in plan.pieces:
		if plan.pieces[id].type == "interrupteur":
			leviers[id].ferme = leviers[id].valeur > 0.5
			if leviers[id].ferme:
				_joindre(id + "/gauche", id + "/droite")
	var rangs := {}
	for bout: String in fil_de:
		if not rangs.has(fil_de[bout]):
			rangs[fil_de[bout]] = fils.size()
			fils.append({"tension_v": 0.0, "piles": [], "dynamos": [], "ampoules": [], "prises": []})
		fil_de[bout] = rangs[fil_de[bout]]
		var id := bout.get_slice("/", 0)
		for table: String in ["piles", "dynamos", "ampoules", "prises"]:
			if get(table).has(id):
				fils[fil_de[bout]][table].append(id)


func _joindre(a: String, b: String) -> void:
	var garde: int = fil_de[a]
	var change: int = fil_de[b]
	for bout: String in fil_de:
		if fil_de[bout] == change:
			fil_de[bout] = garde


func _est_pris(id: String, port: String) -> bool:
	for lien: Dictionary in plan.liens.values():
		if Plan._touche(lien, id, port):
			return true
	return false


func _monter_tiroir(id: String) -> Dictionary:
	var t := {"axe": -1, "phase_rad": 0.0, "r_m": 0.0}
	var bout := Pieces.voisin(plan, id, "tige")
	if bout:
		var roue: Dictionary = plan.pieces[bout[0]]
		t.axe = axe_de[bout[0]]
		t.r_m = minf(Pieces.rayon_m(roue), 0.05)  # la boîte n'est pas plus longue que ça
		t.phase_rad = roue.phase_rad - (-Pieces.direction(plan, id)).angle()
	return t


# --- Géométrie des bielles ---

func _angle(c: Dictionary) -> float:
	return axes.angle_rad[c.axe] + c.phase_rad


## Distance du piston à son point le plus au fond.
static func _course_faite(c: Dictionary, angle: float) -> float:
	var r: float = c.r_m
	var l: float = c.bielle_m
	var s := r * sin(angle)
	return r * (1.0 - cos(angle)) + l - sqrt(l * l - s * s)


static func _levier_m(c: Dictionary, angle: float) -> float:
	var r: float = c.r_m
	var l: float = c.bielle_m
	var s := r * sin(angle)
	return s + s * r * cos(angle) / sqrt(l * l - s * s)


static func _volume_m3(c: Dictionary) -> float:
	return c.aire_m2 * (Machine.VOLUME_MORT * c.course_m + c.course_faite_m)


## Déplacement du tiroir : positif, il découvre l'admission.
func tiroir_m(id: String) -> float:
	var t: Dictionary = tiroirs[id]
	return t.r_m * cos(axes.angle_rad[t.axe] + t.phase_rad) if t.axe >= 0 else 0.0


func tenue_chaudiere_pa(id: String) -> float:
	var c: Dictionary = chaudieres[id]
	if c.paroi:
		return c.paroi.tenue_pa(c.chambre.temperature_metal_k)
	return Machine.tenue_pa(c.rayon_m, Machine.CHAUDIERE_PAROI_M, c.chambre.temperature_metal_k)


func tenue_cylindre_pa(id: String) -> float:
	var c: Dictionary = cylindres[id]
	return Machine.tenue_pa(0.5 * c.diametre_m, Machine.CYLINDRE_PAROI_M, c.chambre.temperature_metal_k)


func hauteur_poids_m(id: String) -> float:
	return maxf(0.0, absf(treuils[id].corde_m) - Machine.ALLONGEMENT_CORDE_M)


## Profondeur où la pompe trouve l'eau : elle descend quand le puits se vide.
func hauteur_puits_m(id: String) -> float:
	var p: Dictionary = puits[id]
	return p.profondeur_m + (PUITS_EAU_KG - p.eau_kg) / (Chambre.RHO_EAU_KG_M3 * PUITS_AIRE_M2)


# --- Bilans ---

func energie_j() -> float:
	var total := axes.energie_cinetique_j() + axes.energie_courroies_j()
	for c: Dictionary in chaudieres.values() + cylindres.values():
		total += c.chambre.energie_totale_j()
	for t: Dictionary in treuils.values():
		total += _energie_corde_j(t, t.corde_m)
	for m: Dictionary in marteaux.values():
		total += Recepteurs.energie_marteau_j(m, _pesanteur_marteau(m))
	for l: Dictionary in lampes.values() + ampoules.values():
		total += Recepteurs.FILAMENT_J_K * l.temperature_k
	for r: Dictionary in ressorts.values():
		total += Mouvement.energie_ressort_j(r.raideur_nm_rad, r.tordu_rad)
	for b: Dictionary in balanciers.values():
		total += Mouvement.energie_balancier_j(b, gravite_m_s2) + b.reste_j
	for d: Dictionary in dynamos.values():
		total -= d.reste_j
	return total


## Énergie du poids soulevé, de la corde tendue et de la butée.
func _energie_corde_j(t: Dictionary, corde_m: float) -> float:
	var tire_m := absf(corde_m)
	var tendue_m := minf(tire_m, Machine.ALLONGEMENT_CORDE_M)
	var trop_m := maxf(0.0, tire_m - Machine.HAUTEUR_MAX_M)
	return (t.poids_kg * gravite_m_s2 * (0.5 * tendue_m * tendue_m / Machine.ALLONGEMENT_CORDE_M + tire_m - tendue_m)
			+ 0.5 * Machine.BUTEE_N_M * trop_m * trop_m)


## Ce que energie_j() devrait valoir : le départ, plus ce qui est entré, moins ce qui est sorti.
func energie_attendue_j() -> float:
	return (depart_j + chaleur_j + travail_main_j + alimentation_j - pertes_j - gaz.energie_sortie_j
			- travail_atmosphere_j - travail_pompe_j - travail_paroi_j - axes.frottement_j - axes.refroidi_j
			+ chute_j + pile_j + prise_j + sol_j - travail_corde_j - choc_marteau_j - bobine_j - lumiere_j - pertes_balancier_j)


## Eau et vapeur dans la machine et les puits, plus celle qui est partie, moins celle qui est venue.
func eau_kg() -> float:
	var total := gaz.eau_sortie_kg + eau_montee_kg - eau_reseau_kg
	for c: Dictionary in chaudieres.values() + cylindres.values():
		total += c.chambre.eau_kg + c.chambre.vapeur_kg
	for p: Dictionary in pompes.values():
		total += p.contenu_kg
	for p: Dictionary in puits.values():
		total += p.eau_kg - p.venue_kg
	return total


# --- Un pas ---

func avancer(duree_s: float) -> void:
	var nb := maxi(1, ceili(duree_s / SOUS_PAS_S - 1e-9))
	var dt_s := duree_s / nb
	gaz.vider_debits()
	for p: Dictionary in pompes.values():
		p.debit_kg = 0.0
	for r: Dictionary in roues.values():
		r.deja_kg = 0.0
	for c: Dictionary in chaudieres.values():
		if c.paroi:
			_gonfler(c, duree_s)
	for i in nb:
		if _compte % PAS_THERMIQUE == 0:
			_chauffer(dt_s * PAS_THERMIQUE)
		_compte += 1
		_actionner()
		_ouvrir_passages()
		gaz.couler(dt_s)
		_tourner(dt_s)
		for id: String in chaudieres:
			var c: Dictionary = chaudieres[id]
			if c.paroi == null:
				c.eclatee = c.eclatee or c.chambre.pression_pa() - air.pression_pa > tenue_chaudiere_pa(id)
		for id: String in cylindres:
			var c: Dictionary = cylindres[id]
			c.eclate = c.eclate or c.chambre.pression_pa() - air.pression_pa > tenue_cylindre_pa(id)


## La paroi cède lentement devant un sous-pas : elle avance une fois par appel.
func _gonfler(c: Dictionary, duree_s: float) -> void:
	var chambre: Chambre = c.chambre
	var surpression := chambre.pression_pa() - air.pression_pa
	if c.paroi.avancer(surpression, chambre.temperature_metal_k, duree_s):
		var avant_j := chambre.energie_interne_j()
		chambre.changer_volume(c.paroi.volume_m3)
		travail_paroi_j += avant_j - chambre.energie_interne_j()
	c.eclatee = c.paroi.eclatee


func _chauffer(dt_s: float) -> void:
	for c: Dictionary in chaudieres.values():
		c.chambre.puissance_w = 0.0
	for f: Dictionary in foyers.values():
		var chambre: Chambre = chaudieres[f.chaudiere].chambre if f.chaudiere else null
		f.puissance_w = f.feu * f.tirage * air.force_du_feu() * Feu.puissance_w(chambre.temperature_paroi_k() if chambre else Feu.T_FROID_K)
		if not f.alimente:
			f.puissance_w = minf(f.puissance_w, f.charbon_kg * CHARBON_J_KG / dt_s)
			f.charbon_kg = maxf(0.0, f.charbon_kg - f.puissance_w * dt_s / CHARBON_J_KG)
		if chambre:
			chambre.puissance_w += f.puissance_w
	for c: Dictionary in chaudieres.values() + cylindres.values():
		var chambre: Chambre = c.chambre
		chaleur_j += chambre.puissance_w * dt_s
		pertes_j += chambre.pertes_w_par_k * (chambre.temperature_paroi_k() - chambre.temperature_ext_k) * dt_s
		chambre.avancer(dt_s)
	for p: Dictionary in puits.values():
		var venue: float = (PUITS_EAU_KG - p.eau_kg) * minf(1.0, dt_s / PUITS_RETOUR_S)
		p.eau_kg += venue
		p.venue_kg += venue


func _ouvrir_passages() -> void:
	for id: String in tiroirs:
		var t: Dictionary = tiroirs[id]
		var ecart := tiroir_m(id)
		gaz.aire_m2[t.admission] = Machine.LUMIERE_PROFONDEUR_M * clampf(ecart - Machine.RECOUVREMENT_M, 0.0, 0.024)
		gaz.aire_m2[t.echappement] = Machine.LUMIERE_PROFONDEUR_M * clampf(-ecart - Machine.RECOUVREMENT_M, 0.0, 0.024)
	for s: Dictionary in soupapes.values():
		var chambre := gaz.chambres[s.noeud]
		var trop: float = (chambre.pression_pa() - air.pression_pa - s.pression_pa) if chambre else 0.0
		gaz.aire_m2[s.passage] = SOUPAPE_M2 * clampf(trop / SOUPAPE_LEVEE_PA, 0.0, 1.0)
	for t: Dictionary in tuyaux.values():
		for j: Dictionary in t.joints:
			var surpression: float = chaudieres[j.chaudiere].chambre.pression_pa() - air.pression_pa
			gaz.aire_m2[j.passage] = Machine.JOINT_SOUPLESSE_M2_PA * maxf(0.0, surpression - Machine.JOINT_TIENT_PA)
	for c: Dictionary in cylindres.values():
		# Le jeu du piston, plus tout le tour quand il sort du cylindre.
		gaz.aire_m2[c.fuite] = PI * c.diametre_m * (Machine.JEU_PISTON_M + maxf(0.0, c.course_faite_m - c.course_m))
		gaz.aire_m2[c.trou] = Machine.TROU_ECLATE_M2 if c.eclate else 0.0
	for c: Dictionary in chaudieres.values():
		if c.paroi:
			gaz.aire_m2[c.trou] = c.paroi.trou_m2
		else:
			gaz.aire_m2[c.trou] = Machine.TROU_ECLATE_M2 if c.eclatee else 0.0


## Même calcul que dans machine_vapeur.gd : chaque piston pousse son axe, et ce que le gaz perd
## est exactement ce que l'axe et l'air extérieur reçoivent.
func _tourner(dt_s: float) -> void:
	var nb := axes.angle_rad.size()
	if nb == 0:
		_pousser_dynamos(PackedFloat64Array(), dt_s)  # une pile et une ampoule marchent sans axe
		return
	var couples := PackedFloat64Array()
	var frottements := PackedFloat64Array()
	var retenues := PackedFloat64Array()
	couples.resize(nb)
	frottements.resize(nb)
	retenues.resize(2 * nb)
	for a in nb:
		var lourd := _axes_lourds.has(a)
		frottements[a] = ((Machine.FROTTEMENT_PALIER_NM if lourd else PALIER_FIN_NM)
				+ (Machine.FROTTEMENT_VISQUEUX_NM_S if lourd else VISQUEUX_FIN_NM_S) * absf(axes.vitesse_rad_s[a]))
	if axe_sol >= 0:
		var charge_n := 0.0
		for r: Dictionary in roues_sol.values():
			charge_n += r.charge_n
		frottements[axe_sol] = Roulage.resistance_n(charge_n, axes.vitesse_rad_s[axe_sol], air.pression_pa / (Air.R_J_KG_K * air.temperature_k))
		couples[axe_sol] = pousse_sol_n

	for c: Dictionary in cylindres.values():
		if c.axe < 0:
			continue
		var milieu := _angle(c) + 0.5 * axes.vitesse_rad_s[c.axe] * dt_s
		var chambre: Chambre = c.chambre
		var gaz_m3 := chambre.volume_m3 - chambre.eau_kg / Chambre.RHO_EAU_KG_M3
		var volume_milieu: float = c.aire_m2 * (Machine.VOLUME_MORT * c.course_m + _course_faite(c, milieu))
		var dilate := gaz_m3 / maxf(0.1 * gaz_m3, gaz_m3 + volume_milieu - chambre.volume_m3)
		var pression := chambre.pression_pa() * pow(dilate, chambre.indice_detente())
		var bras: float = c.aire_m2 * _levier_m(c, milieu)
		c.couple_nm = pression * bras
		c.couple_air_nm = -air.pression_pa * bras
		var total: float = c.couple_nm + c.couple_air_nm
		couples[c.axe] += total
		frottements[c.axe] += (Machine.FROTTEMENT_SEGMENTS_N_M * c.diametre_m * absf(bras / c.aire_m2)
				+ Machine.FROTTEMENT_CHARGE * absf(total))

	for t: Dictionary in treuils.values():
		# Effort moyen sur le pas : l'énergie que la corde prend, divisée par ce qu'elle parcourt.
		# Juste même quand elle se tend ou touche la butée au milieu du pas.
		var trajet_m := axes.vitesse_rad_s[t.axe] * dt_s * Machine.TAMBOUR_M
		var tension_n := 0.0
		if absf(trajet_m) > 1e-7:
			tension_n = (_energie_corde_j(t, t.corde_m + trajet_m) - _energie_corde_j(t, t.corde_m)) / trajet_m
		else:
			tension_n = (_energie_corde_j(t, t.corde_m + 1e-7) - _energie_corde_j(t, t.corde_m - 1e-7)) / 2e-7
		t.couple_nm = -tension_n * Machine.TAMBOUR_M
		couples[t.axe] += t.couple_nm
		frottements[t.axe] += Machine.FROTTEMENT_REDUCTEUR * absf(t.couple_nm)

	for c: Dictionary in cordes.values():
		# Le tambour enroule dans les deux sens. L'effort moyen sur le pas, comme au-dessus.
		var trajet_m := axes.vitesse_rad_s[c.axe] * dt_s * Machine.TAMBOUR_M
		c.couple_nm = 0.0
		if c.tension_n > 0.0:
			var tire := signf(c.enroule_m)
			if absf(trajet_m) > 1e-9:
				tire = (absf(c.enroule_m + trajet_m) - absf(c.enroule_m)) / trajet_m
			c.couple_nm = -c.tension_n * tire * Machine.TAMBOUR_M
			couples[c.axe] += c.couple_nm
			frottements[c.axe] += Machine.FROTTEMENT_REDUCTEUR * absf(c.couple_nm)

	for p: Dictionary in pompes.values():
		if p.axe < 0:
			continue
		var milieu := _angle(p) + 0.5 * axes.vitesse_rad_s[p.axe] * dt_s
		var levier := _levier_m(p, milieu)
		p.pression_pa = _pression_refoulement_pa(p)
		p.retenue_nm = 0.0
		# Pleine, elle retient le piston qui rentre, même à l'arrêt : l'eau ne se comprime pas.
		# Dans l'autre sens les clapets s'ouvrent, elle ne pousse jamais.
		if p.contenu_kg >= p.aire_m2 * _course_faite(p, milieu) * Chambre.RHO_EAU_KG_M3:
			p.retenue_nm = -p.pression_pa * p.aire_m2 * levier
		retenues[2 * p.axe + (0 if p.retenue_nm > 0.0 else 1)] += absf(p.retenue_nm)
		frottements[p.axe] += Machine.FROTTEMENT_SEGMENTS_N_M * p.diametre_m * absf(levier)

	_pousser_recepteurs(couples, dt_s)
	_pousser_regleurs(couples, frottements, retenues, dt_s)
	_pousser_dynamos(couples, dt_s)
	for t: Dictionary in toupies.values():
		frottements[t.axe] += Foreuse.couple_nm(t.appui_n, t.tete_m)
	for m: Dictionary in marteaux.values():
		m.retenue_nm = Recepteurs.retenue_marteau_nm(m, _pesanteur_marteau(m))
		retenues[2 * m.axe + (0 if m.retenue_nm > 0.0 else 1)] += absf(m.retenue_nm)

	var axe_main: int = axe_de.get(main_piece, -1)
	var couple_main := 0.0
	if axe_main >= 0:
		var limite := Machine.FORCE_MAIN_N * maxf(0.05, Pieces.rayon_m(plan.pieces[main_piece]))
		couple_main = clampf(Machine.RAIDEUR_MAIN_NM_S * (main_vitesse_rad_s - axes.vitesse_rad_s[axe_main]), -limite, limite)
		couples[axe_main] += couple_main

	var angles := axes.angle_rad.duplicate() if marteaux else PackedFloat64Array()
	var tours := axes.avancer(couples, frottements, dt_s, retenues)

	if axe_main >= 0:
		travail_main_j += couple_main * tours[axe_main]
	if axe_sol >= 0:
		sol_j += pousse_sol_n * tours[axe_sol]
		for r: Dictionary in roues_sol.values():
			r.elan_ns += axes.courroies[r.pneu].force_n * dt_s
	for c: Dictionary in cylindres.values():
		if c.axe < 0:
			continue
		var tour := tours[c.axe]
		travail_piston_j += (c.couple_nm + c.couple_air_nm) * tour
		travail_atmosphere_j -= c.couple_air_nm * tour
		c.course_faite_m = _course_faite(c, _angle(c))
		c.chambre.detendre(_volume_m3(c), c.couple_nm * tour)
	for t: Dictionary in treuils.values():
		# L'axe n'a pas tourné exactement comme prévu : la différence est reprise sur son élan.
		var avant_j := _energie_corde_j(t, t.corde_m)
		t.corde_m += tours[t.axe] * Machine.TAMBOUR_M
		t.reste_j += _energie_corde_j(t, t.corde_m) - avant_j + t.couple_nm * tours[t.axe]
		if t.reste_j != 0.0:
			t.reste_j = axes.prendre_elan(t.axe, t.reste_j)
	for c: Dictionary in cordes.values():
		var avant_m: float = absf(c.enroule_m)
		c.enroule_m += tours[c.axe] * Machine.TAMBOUR_M
		var donne_j: float = c.tension_n * (absf(c.enroule_m) - avant_m)
		travail_corde_j += donne_j
		c.reste_j += donne_j + c.couple_nm * tours[c.axe]
		if c.reste_j != 0.0:
			c.reste_j = axes.prendre_elan(c.axe, c.reste_j)
	for p: Dictionary in pompes.values():
		if p.axe >= 0:
			var travail := axes.retenue_exercee_nm(p.axe, p.retenue_nm) * tours[p.axe]
			axes.frottement_j -= travail  # compté comme un frein par axes.gd, mais il monte de l'eau
			_pomper(p, travail)
	_bilan_recepteurs(angles, tours, dt_s)
	_bilan_regleurs(tours, dt_s)
	_bilan_dynamos(tours)


# --- Roues à pales, lampes, marteaux ---

## Les deux jets poussent la roue dans le sens des aiguilles d'une montre.
func _pousser_recepteurs(couples: PackedFloat64Array, dt_s: float) -> void:
	for r: Dictionary in roues.values():
		var pale: float = -axes.vitesse_rad_s[r.axe] * r.rayon_m
		var masse: float = gaz.debit_kg[r.passage] - r.deja_kg
		r.deja_kg = gaz.debit_kg[r.passage]
		var debit := masse / dt_s
		r.couple_vapeur_nm = -r.rayon_m * Recepteurs.force_jet_n(debit, Recepteurs.jet_vapeur_m_s(gaz.surpression_pa[r.passage], debit, air.pression_pa), pale)
		var jet := Recepteurs.jet_eau_m_s(r.chute_m, gravite_m_s2)
		r.eau_kg_s = Chambre.RHO_EAU_KG_M3 * Recepteurs.BUSE_EAU_M2 * jet
		r.couple_eau_nm = -r.rayon_m * Recepteurs.force_jet_n(r.eau_kg_s, jet, pale)
		couples[r.axe] += r.couple_vapeur_nm + r.couple_eau_nm
	for l: Dictionary in lampes.values():
		l.couple_nm = 0.0 if l.grillee else -Recepteurs.frein_dynamo_nm_s(l.tours) * axes.vitesse_rad_s[l.axe]
		couples[l.axe] += l.couple_nm


func _bilan_recepteurs(angles: PackedFloat64Array, tours: PackedFloat64Array, dt_s: float) -> void:
	for r: Dictionary in roues.values():
		# Ce que la roue a pris au jet ne part plus avec la vapeur.
		gaz.energie_sortie_j -= r.couple_vapeur_nm * tours[r.axe]
		chute_j += r.couple_eau_nm * tours[r.axe]
	for l: Dictionary in lampes.values():
		var courant_j: float = -l.couple_nm * tours[l.axe]
		var filament_j := courant_j * Recepteurs.part_filament(l.tours)
		bobine_j += courant_j - filament_j
		_eclairer(l, filament_j, dt_s)
	for m: Dictionary in marteaux.values():
		var travail_j := axes.retenue_exercee_nm(m.axe, m.retenue_nm) * tours[m.axe]
		axes.frottement_j -= travail_j  # compté comme un frein par axes.gd, mais il lève le marteau
		var angle: float = angles[m.axe] - 0.5 * PI * m.vise  # couché, son taquet est un quart de tour plus loin
		choc_marteau_j += Recepteurs.avancer_marteau(m, angle, tours[m.axe], travail_j, dt_s, _pesanteur_marteau(m))
		if m.coup_j > 0.0 and not dehors:
			m.essai_j += Foreuse.coup_utile_j(m.coup_j)
			if m.essai_j >= Foreuse.ESSAI_J:
				m.essai_j = 0.0
				m.fendues += 1
	for id: String in toupies:
		var t: Dictionary = toupies[id]
		# Simplification : au pas où elle s'arrête, tout le frottement compte comme du travail. C'est moins d'un joule.
		t.arrache_m3 += Foreuse.arrache_m3(Foreuse.couple_nm(t.appui_n, t.tete_m) * absf(tours[t.axe]), t.appui_n)
		t.baisse = move_toward(t.baisse, leviers[id].valeur, dt_s / Foreuse.LEVE_S)


## Debout, le marteau tombe. Couché, un ressort le pousse, aussi fort que son poids sur la première planète.
func _pesanteur_marteau(m: Dictionary) -> float:
	return gravite_m_s2 if m.vise == 0.0 else PESANTEUR_RESSORT_M_S2


## Ce qui touche un marteau avant le bout de sa course. Le véhicule qui avance le repousse : ce travail vient du dehors.
func buter_marteau(id: String, butee_m: float) -> void:
	var m: Dictionary = marteaux[id]
	Recepteurs.buter_marteau(m, butee_m)
	if m.hauteur_m < m.butee_m:
		var avant_j := Recepteurs.energie_marteau_j(m, _pesanteur_marteau(m))
		m.hauteur_m = m.butee_m
		chute_j += Recepteurs.energie_marteau_j(m, _pesanteur_marteau(m)) - avant_j


func _eclairer(l: Dictionary, filament_j: float, dt_s: float) -> void:
	var lumiere := Recepteurs.rayonnement_w(l.temperature_k) * dt_s
	lumiere_j += lumiere
	l.temperature_k += (filament_j - lumiere) / Recepteurs.FILAMENT_J_K
	l.grillee = l.grillee or l.temperature_k > Recepteurs.T_GRILLE_K


# --- Freins, ressorts, cliquets, balanciers, régulateurs ---

func _pousser_regleurs(couples: PackedFloat64Array, frottements: PackedFloat64Array, retenues: PackedFloat64Array, dt_s: float) -> void:
	for f: Dictionary in freins.values():
		frottements[f.axe] += f.couple_nm
	for r: Dictionary in ressorts.values():
		# Effort moyen sur le pas, comme la corde d'un treuil.
		var tour := axes.vitesse_rad_s[r.axe] * dt_s
		var de: float = r.tordu_rad - (1e-7 if absf(tour) < 1e-7 else 0.0)
		var a: float = r.tordu_rad + (1e-7 if absf(tour) < 1e-7 else tour)
		r.couple_nm = -(Mouvement.energie_ressort_j(r.raideur_nm_rad, a) - Mouvement.energie_ressort_j(r.raideur_nm_rad, de)) / (a - de)
		couples[r.axe] += r.couple_nm
	for c: Dictionary in cliquets.values():
		# Il retient la roue si elle arrive sur une dent pendant ce pas.
		if c.jeu_rad + minf(0.0, c.sens * axes.vitesse_rad_s[c.axe]) * dt_s <= 0.0:
			retenues[2 * c.axe + (0 if c.sens < 0.0 else 1)] += Mouvement.TIENT_NM
	for b: Dictionary in balanciers.values():
		b.pousse_nm = 0.0
		b.tenu = b.avance_rad >= Mouvement.avance_permise_rad(b) and not Mouvement.est_en_levee(b) or b.avance_rad >= Mouvement.CRAN_RAD
		if b.tenu:
			retenues[2 * b.axe + (0 if b.sens > 0.0 else 1)] += Mouvement.TIENT_NM
		else:
			b.pousse_nm = Mouvement.poussee_ancre_nm(b, axes.vitesse_rad_s[b.axe], axes.inertie_sentie_kg_m2(b.axe), dt_s)
			couples[b.axe] -= b.sens * b.pousse_nm
	for r: Dictionary in regulateurs.values():
		r.cos = Mouvement.cos_boules(axes.vitesse_rad_s[r.axe], r.contrepoids_kg, gravite_m_s2)
		r.fermeture += (Mouvement.fermeture(r.cos) - r.fermeture) * minf(1.0, dt_s / Mouvement.REGULATEUR_S)


func _bilan_regleurs(tours: PackedFloat64Array, dt_s: float) -> void:
	for r: Dictionary in ressorts.values():
		var avant_j := Mouvement.energie_ressort_j(r.raideur_nm_rad, r.tordu_rad)
		r.tordu_rad += tours[r.axe]
		r.reste_j += Mouvement.energie_ressort_j(r.raideur_nm_rad, r.tordu_rad) - avant_j + r.couple_nm * tours[r.axe]
		if r.reste_j != 0.0:
			r.reste_j = axes.prendre_elan(r.axe, r.reste_j)
	for c: Dictionary in cliquets.values():
		var avant: float = c.jeu_rad
		c.jeu_rad = Mouvement.jeu_cliquet_rad(avant, c.sens * tours[c.axe])
		if c.sens * tours[c.axe] > 0.0 and c.jeu_rad < avant:
			c.clics += 1
	for b: Dictionary in balanciers.values():
		var tour: float = b.sens * tours[b.axe]
		b.avance_rad += tour
		b.frein_nm = Mouvement.PIVOT_NM
		if b.tenu:
			b.frein_nm += Mouvement.ANCRE_FROTTE * absf(axes.retenue_exercee_nm(b.axe, b.sens * Mouvement.TIENT_NM))
		if b.avance_rad < 0.0:
			# La roue repart à l'envers. Ses dents sont pointues, l'ancre est la même des deux côtés.
			b.sens = -b.sens
			b.avance_rad = -b.avance_rad
		var couple: float = b.vers * Mouvement.ANCRE_RAPPORT * b.pousse_nm * (Mouvement.ANCRE_RENDEMENT if tour > 0.0 else 1.0)
		var bilan := Mouvement.avancer_balancier(b, couple, dt_s, gravite_m_s2)
		# Ce que la roue a donné et que le balancier n'a pas reçu : le frottement et le choc de la dent.
		pertes_balancier_j += bilan.x + b.pousse_nm * tour - bilan.y


## La main écarte un balancier arrêté.
func pousser_balancier(id: String) -> void:
	var b: Dictionary = balanciers[id]
	var avant_j := Mouvement.energie_balancier_j(b, gravite_m_s2)
	b.angle_rad = Mouvement.BALANCIER_POSE_RAD
	b.vitesse_rad_s = 0.0
	travail_main_j += Mouvement.energie_balancier_j(b, gravite_m_s2) - avant_j


## Dehors, un treuil perd son poids : il ne lui reste que sa corde.
func lacher_les_poids() -> void:
	for id: String in treuils:
		cordes[id] = {"axe": treuils[id].axe, "tension_n": 0.0, "enroule_m": 0.0, "couple_nm": 0.0, "reste_j": 0.0}
	treuils.clear()


# --- Électricité ---

## Ce qu'une prise montre au câble : une tension derrière une résistance, infinie si rien ne mène au bâti.
## Une dynamo sur un axe léger change de vitesse dès qu'elle débite : sa résistance compte ce recul sur la durée donnée.
func vue_de_la_prise(id: String, duree_s: float) -> Vector2:
	var f: Dictionary = fils[fil_de[id + "/fil"]]
	var courant := 0.0
	var conductance := 0.0
	for p: String in f.piles:
		var g: float = 1.0 / (piles[p].etages * Electricite.PILE_OHM)
		courant += g * (piles[p].etages * Electricite.PILE_V if piles[p].reste_c > 0.0 else 0.0)
		conductance += g
	for d: String in f.dynamos:
		var k: float = dynamos[d].v_par_rad_s
		var g: float = 1.0 / (dynamos[d].ohm + k * k * duree_s / axes.inertie_sentie_kg_m2(dynamos[d].axe))
		courant -= g * k * axes.vitesse_rad_s[dynamos[d].axe]
		conductance += g
	for a: String in f.ampoules:
		if not ampoules[a].grillee:
			conductance += 1.0 / Recepteurs.FILAMENT_OHM
	return Vector2(courant / conductance, 1.0 / conductance) if conductance > 0.0 else Vector2(0.0, INF)


func _pousser_dynamos(couples: PackedFloat64Array, dt_s: float) -> void:
	for f: Dictionary in fils:
		var tensions := PackedFloat64Array()
		var resistances := PackedFloat64Array()
		for id: String in f.piles:
			tensions.append(piles[id].etages * Electricite.PILE_V if piles[id].reste_c > 0.0 else 0.0)
			resistances.append(piles[id].etages * Electricite.PILE_OHM)
		for id: String in f.dynamos:
			# Poussée dans le sens des aiguilles d'une montre, elle donne une tension positive.
			tensions.append(-dynamos[id].v_par_rad_s * axes.vitesse_rad_s[dynamos[id].axe])
			resistances.append(dynamos[id].ohm)
		for id: String in f.ampoules:
			if not ampoules[id].grillee:
				tensions.append(0.0)
				resistances.append(Recepteurs.FILAMENT_OHM)
		var entre_a := 0.0
		for id: String in f.prises:
			entre_a += prises[id].courant_a
			if prises[id].essai_v > 0.0:
				tensions.append(prises[id].essai_v)
				resistances.append(Electricite.ESSAI_OHM)
		f.tension_v = Electricite.tension_du_fil_v(tensions, resistances, entre_a)
		for id: String in f.prises:
			var p: Dictionary = prises[id]
			p.essai_a = (p.essai_v - f.tension_v) / Electricite.ESSAI_OHM if p.essai_v > 0.0 else 0.0
			var recu: float = f.tension_v * (p.courant_a + p.essai_a) * dt_s
			p.recu_j += recu
			prise_j += recu
		var i := 0
		for id: String in f.piles:
			var a: float = (tensions[i] - f.tension_v) / resistances[i]
			piles[id].courant_a = a
			piles[id].reste_c = maxf(0.0, piles[id].reste_c - maxf(0.0, a) * dt_s)
			pile_j += tensions[i] * a * dt_s
			bobine_j += resistances[i] * a * a * dt_s
			i += 1
		for id: String in f.dynamos:
			var d: Dictionary = dynamos[id]
			d.courant_a = (tensions[i] - f.tension_v) / resistances[i]
			d.couple_nm = d.v_par_rad_s * d.courant_a
			d.prevu_j = tensions[i] * d.courant_a * dt_s
			couples[d.axe] += d.couple_nm
			bobine_j += resistances[i] * d.courant_a * d.courant_a * dt_s
			i += 1
		for id: String in f.ampoules:
			_eclairer(ampoules[id], 0.0 if ampoules[id].grillee else f.tension_v * f.tension_v / Recepteurs.FILAMENT_OHM * dt_s, dt_s)


## L'axe n'a pas tourné exactement comme prévu : la différence est reprise sur son élan.
func _bilan_dynamos(tours: PackedFloat64Array) -> void:
	for d: Dictionary in dynamos.values():
		d.reste_j += d.prevu_j + d.couple_nm * tours[d.axe]
		if d.reste_j != 0.0:
			d.reste_j = axes.prendre_elan(d.axe, d.reste_j)


# --- Pompes ---

func _pression_refoulement_pa(p: Dictionary) -> float:
	var pression := 0.0
	if p.source and puits.has(p.source[0]):
		pression = Chambre.RHO_EAU_KG_M3 * gravite_m_s2 * hauteur_puits_m(p.source[0])
	if p.cible and chaudieres.has(p.cible[0]):
		pression += maxf(0.0, chaudieres[p.cible[0]].chambre.pression_pa() - air.pression_pa)
	return pression


## Le piston de la pompe a bougé, et l'axe lui a donné ce travail.
func _pomper(p: Dictionary, travail_j: float) -> void:
	var avant: float = p.course_faite_m
	p.course_faite_m = _course_faite(p, _angle(p))
	travail_pompe_j += travail_j
	var place_kg: float = p.aire_m2 * p.course_faite_m * Chambre.RHO_EAU_KG_M3
	if p.course_faite_m > avant:
		var prise: float = minf(p.aire_m2 * (p.course_faite_m - avant) * Chambre.RHO_EAU_KG_M3, maxf(0.0, place_kg - p.contenu_kg))
		if p.source.is_empty():
			return
		if puits.has(p.source[0]):
			prise = minf(prise, puits[p.source[0]].eau_kg)
			puits[p.source[0]].eau_kg -= prise
		elif plan.pieces[p.source[0]].type == "trou_eau":
			eau_reseau_kg += prise
		else:
			return
		p.contenu_kg += prise
		return
	var masse := maxf(0.0, p.contenu_kg - place_kg)
	if p.pression_pa > 0.0:
		# Le travail reçu dit combien d'eau est montée : jamais plus qu'il n'en faut payer.
		masse = minf(masse, maxf(0.0, travail_j) * Chambre.RHO_EAU_KG_M3 / p.pression_pa)
	if masse <= 0.0:
		return
	p.contenu_kg -= masse
	p.debit_kg += masse
	if p.source and puits.has(p.source[0]):
		travail_utile_pompe_j += masse * gravite_m_s2 * hauteur_puits_m(p.source[0])
	if p.cible and chaudieres.has(p.cible[0]):
		var chambre: Chambre = chaudieres[p.cible[0]].chambre
		if chambre.eau_kg + masse < CHAUDIERE_PLEINE * chambre.volume_m3 * Chambre.RHO_EAU_KG_M3:
			var energie := masse * (Chambre.C_EAU_J_KG_K * (EAU_FROIDE_K - Chambre.T_REF_K) + chambre.pression_pa() / Chambre.RHO_EAU_KG_M3)
			chambre.recevoir_eau(masse, energie)
			alimentation_j += energie
			alimentation_kg += masse
			return
	eau_montee_kg += masse  # dehors, ou par le trop-plein d'une chaudière déjà pleine
