extends RefCounted
## Une machine du monde bleu posée dehors : les mêmes pièces, mais elle coûte de la matière,
## brûle le bois et boit l'eau qu'on lui apporte. Son axe entraîne ce qu'on veut.
##
## Simplifications :
## - La réserve de bois et d'eau descend seule dans le foyer et la chaudière.
## - Quand l'eau manque, le registre du foyer se ferme : la chaudière ne chauffe jamais à sec.
## - Un treuil perd son poids : il tire ce qu'on accroche à sa corde (sim/corde.gd).
## - Puits, pompes, marteaux et chutes d'eau du plan restent dans le monde bleu : dehors, la charge est réelle.
## - Ressorts, balanciers et aiguilles aussi : personne ne peut encore les remonter dehors.
## - Le verre d'une ampoule, le zinc d'une pile et les aimants d'une dynamo se paient en cuivre : on ne les trouve pas encore.
## - Une prise du plan perd son courant d'essai : dehors, seul un câble la nourrit (sim/cablage.gd).
## - Le capot est fermé : un frein, un robinet ou un embrayage sans manette reste comme il a été réglé.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Chambre := preload("res://sim/chambre.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Etagere := preload("res://sim/etagere.gd")

const RESTENT_AU_BLEU := ["puits", "pompe", "trou_eau", "trou_charbon", "trou_chute", "marteau",
		"ressort", "balancier", "aiguille"]
const BOIS_J_KG := 8.0e6  # bois sec : 16 MJ/kg, la moitié part en fumée
const FOYER_BOIS_KG := 0.5
const NIVEAU_VOULU := 0.5
const NIVEAU_SEC := 0.1
const EAU_K := 288.15
const ALIMENTATION_KG_S := 2.0
const RESERVE_MAX_KG := 80.0
const NB_PAS_CHARGE := 4
const MANETTE_S := 0.6  # pour aller d'un bout à l'autre

var plan: Plan
var mecanisme: Mecanisme
var sortie := ""  ## La pièce dont l'axe entraîne le dehors.
var bois_kg := 0.0
var eau_kg := 0.0
var voulues := {}  ## Où le joueur veut chaque manette : 0 ou 1.
var allumee := false
var travail_livre_j := 0.0
var bois_brule_kg := 0.0


func _init(p_plan: Plan, etat := {}) -> void:
	plan = alleger(p_plan)
	mecanisme = Mecanisme.new(plan)
	for id: String in mecanisme.chaudieres:
		var c: Dictionary = mecanisme.chaudieres[id]
		var e: Dictionary = etat.get("chaudieres", {}).get(id, {})
		c.chambre = Chambre.new(c.chambre.volume_m3, 0.05, e.get("eau_kg", 0.0), e.get("temperature_k", EAU_K))
		c.eclatee = e.get("eclatee", false)
		if c.paroi and e.has("gonfle"):
			c.paroi.reprendre(e)
	for f: Dictionary in mecanisme.foyers.values():
		f.charbon_kg = 0.0
	for id: String in etat.get("piles_c", {}):
		if mecanisme.piles.has(id):
			mecanisme.piles[id].reste_c = etat.piles_c[id]
	for id: String in etat.get("grillees", []):
		if _filaments().has(id):
			_filaments()[id].grillee = true
	mecanisme = Mecanisme.new(plan, mecanisme)
	for a in mecanisme.axes.vitesse_rad_s.size():
		if etat.has("vitesses") and a < etat.vitesses.size():
			mecanisme.axes.vitesse_rad_s[a] = etat.vitesses[a]
	mecanisme.axes.assembler()
	mecanisme.lacher_les_poids()
	for p: Dictionary in mecanisme.prises.values():
		p.essai_v = 0.0  # dehors, il n'y a que ce qu'un câble apporte
	sortie = _trouver_sortie()
	bois_kg = etat.get("bois_kg", 0.0)
	eau_kg = etat.get("eau_kg", 0.0)
	allumee = etat.get("allumee", false)
	for id: String in mecanisme.manettes:
		mecanisme.manettes[id].position = etat.get("manettes", {}).get(id, mecanisme.manettes[id].position)
		voulues[id] = mecanisme.manettes[id].position


## Ce qui brille : les ampoules, et les lampes à bobine.
func _filaments() -> Dictionary:
	return mecanisme.ampoules.merged(mecanisme.lampes)


## Un filament chaud ou une pile qui se vide : il se passe encore quelque chose, même à l'arrêt.
func courant_passe() -> bool:
	return (mecanisme.piles.values().any(func(p: Dictionary) -> bool: return absf(p.courant_a) > 1e-3)
			or mecanisme.prises.values().any(func(p: Dictionary) -> bool: return absf(p.courant_a) > 1e-3)
			or _filaments().values().any(func(f: Dictionary) -> bool: return f.temperature_k > Mecanisme.Recepteurs.T_AMBIANTE_K + 10.0))


## Ce qu'il faut pour la refaire pareille. Seule la vapeur en route est oubliée.
func etat() -> Dictionary:
	var c := {}
	for id: String in mecanisme.chaudieres:
		var chaudiere: Dictionary = mecanisme.chaudieres[id]
		c[id] = {"eau_kg": chaudiere.chambre.eau_kg, "temperature_k": chaudiere.chambre.temperature_k, "eclatee": chaudiere.eclatee}
		if chaudiere.paroi:
			c[id].merge(chaudiere.paroi.etat())
	var restant := 0.0
	for f: Dictionary in mecanisme.foyers.values():
		restant += f.charbon_kg * Mecanisme.CHARBON_J_KG / BOIS_J_KG
	var piles_c := {}
	for id: String in mecanisme.piles:
		piles_c[id] = mecanisme.piles[id].reste_c
	var grillees := _filaments().keys().filter(func(id: String) -> bool: return _filaments()[id].grillee)
	return {"piles_c": piles_c, "grillees": grillees, "plan": plan.en_texte(), "bois_kg": bois_kg + restant, "eau_kg": eau_kg, "allumee": allumee,
			"manettes": voulues.duplicate(), "chaudieres": c, "vitesses": Array(mecanisme.axes.vitesse_rad_s)}


static func alleger(p: Plan) -> Plan:
	var copie: Plan = Plan.lire(p.en_texte())
	for id: String in copie.pieces.keys():
		if copie.pieces[id].type in RESTENT_AU_BLEU:
			copie.retirer(id)
	for id: String in copie.pieces.keys():
		if copie.pieces[id].type == "trou_levier" and Pieces.voisin(copie, id, "tringle").is_empty():
			copie.retirer(id)  # ce qu'elle manœuvrait est resté dans le bleu
	return copie


## Matières pour construire, en kg. Ce qui tourne lourd est en pierre, ce qui tient la pression en cuivre.
static func cout_kg(p: Plan) -> Dictionary:
	var c := {"bois": 10.0, "pierre": 0.0, "cuivre": 0.0}
	for piece: Dictionary in alleger(p).pieces.values():
		match piece.type:
			"foyer":
				c.pierre += 15.0
			"chaudiere":
				c.cuivre += 12.0 * TAU * piece.rayon_m * (Pieces.longueur_chaudiere_m(piece) + piece.rayon_m)
			"forgee":
				c.cuivre += Etagere.prendre(piece.forme).masse_kg()
			"cylindre":
				c.cuivre += 30.0 * PI * piece.diametre_m * piece.course_m
			"tiroir", "soupape", "robinet", "sifflet", "sirene", "cliquet", "regulateur", "frein", "trou_levier":
				c.cuivre += 0.5
			"dynamo", "lampe":
				c.cuivre += 0.5 + 0.01 * piece.tours
			"ampoule", "interrupteur", "trou_fil":
				c.cuivre += 0.2
			"pile":
				c.cuivre += 0.05 * piece.etages
			"volant":
				c.pierre += Machine.RHO_ACIER_KG_M3 * PI * piece.rayon_m * piece.rayon_m * Machine.VOLANT_EPAISSEUR_M
			"treuil":
				c.bois += 6.0  # le tambour, et une corde de fibres tressées
			"engrenage", "poulie", "embrayage", "manivelle", "excentrique", "roue_pales":
				c.bois += 0.5 + 100.0 * pow(Pieces.rayon_m(piece), 2.0)
	return c


func _trouver_sortie() -> String:
	for type: String in ["trou_axe", "volant"] + Pieces.TOURNANTES:
		for id: String in plan.pieces:
			if plan.pieces[id].type == type:
				return id
	return ""


func vitesse_rad_s() -> float:
	return mecanisme.axes.vitesse_rad_s[mecanisme.axe_de[sortie]] if sortie else 0.0


func angle_rad() -> float:
	return mecanisme.axes.angle_rad[mecanisme.axe_de[sortie]] if sortie else 0.0


## La chaudière la moins remplie : 0 vide, 1 pleine.
func niveau() -> float:
	var bas := INF
	for c: Dictionary in mecanisme.chaudieres.values():
		bas = minf(bas, c.chambre.eau_kg / 1000.0 / c.chambre.volume_m3)
	return bas if is_finite(bas) else 0.0


func surpression_pa() -> float:
	var p := 0.0
	for c: Dictionary in mecanisme.chaudieres.values():
		p = maxf(p, c.chambre.pression_pa() - mecanisme.air.pression_pa)
	return p


func allumer() -> void:
	allumee = bois_kg > 0.0 and niveau() > NIVEAU_SEC


func eteindre() -> void:
	allumee = false


func basculer(manette: String) -> void:
	voulues[manette] = 0.0 if voulues[manette] > 0.5 else 1.0


func manettes_bougent() -> bool:
	return mecanisme.manettes.keys().any(func(id: String) -> bool: return mecanisme.manettes[id].position != voulues[id])


## La main lance le volant.
func pousser(vitesse: float) -> void:
	mecanisme.main_piece = sortie if vitesse != 0.0 else ""
	mecanisme.main_vitesse_rad_s = vitesse


## couple_nm : ce que la charge oppose à une vitesse donnée. Renvoie le travail qu'elle a vraiment reçu.
func avancer(duree_s: float, couple_nm := Callable()) -> float:
	_alimenter(duree_s)
	for id: String in mecanisme.manettes:
		mecanisme.manettes[id].position = move_toward(mecanisme.manettes[id].position, voulues[id], duree_s / MANETTE_S)
	var livre_j := 0.0
	var dt_s := duree_s / NB_PAS_CHARGE
	for i in NB_PAS_CHARGE:
		mecanisme.avancer(dt_s)
		if sortie and couple_nm.is_valid():
			var w := vitesse_rad_s()
			var demande_j: float = absf(couple_nm.call(w) * w) * dt_s
			livre_j += demande_j - mecanisme.axes.prendre_elan(mecanisme.axe_de[sortie], demande_j)
	travail_livre_j += livre_j
	return livre_j


func _alimenter(duree_s: float) -> void:
	for id: String in mecanisme.foyers:
		var f: Dictionary = mecanisme.foyers[id]
		var sec: bool = f.chaudiere != "" and _niveau_de(f.chaudiere) < NIVEAU_SEC
		f.feu = plan.pieces[id].feu if allumee and not sec else 0.0
		var manque: float = FOYER_BOIS_KG - f.charbon_kg * Mecanisme.CHARBON_J_KG / BOIS_J_KG
		if f.feu > 0.0 and manque > 0.0:
			var pris := minf(manque, bois_kg)
			bois_kg -= pris
			bois_brule_kg += pris
			f.charbon_kg += pris * BOIS_J_KG / Mecanisme.CHARBON_J_KG
	if allumee and bois_kg <= 0.0 and mecanisme.foyers.values().all(func(f: Dictionary) -> bool: return f.charbon_kg <= 0.0):
		allumee = false
	for id: String in mecanisme.chaudieres:
		var c: Chambre = mecanisme.chaudieres[id].chambre
		var kg := minf(minf(ALIMENTATION_KG_S * duree_s, eau_kg), (NIVEAU_VOULU - _niveau_de(id)) * c.volume_m3 * 1000.0)
		if kg > 0.0 and not mecanisme.chaudieres[id].eclatee:
			# L'eau pousse contre la pression : l'axe paie ce travail, ou la main s'il est arrêté.
			var travail_j := maxf(0.0, c.pression_pa() - mecanisme.air.pression_pa) * kg / 1000.0
			var a_la_main_j := travail_j
			if sortie:
				a_la_main_j = mecanisme.axes.prendre_elan(mecanisme.axe_de[sortie], travail_j)
			var energie_j := kg * Chambre.C_EAU_J_KG_K * (EAU_K - Chambre.T_REF_K) + travail_j
			c.recevoir_eau(kg, energie_j)
			mecanisme.alimentation_j += energie_j - travail_j + a_la_main_j
			mecanisme.alimentation_kg += kg
			eau_kg -= kg


func _niveau_de(id: String) -> float:
	var c: Chambre = mecanisme.chaudieres[id].chambre
	return c.eau_kg / 1000.0 / c.volume_m3
