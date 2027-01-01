extends RefCounted
## Des plans tout faits : la machine de l'étape 1, avec un treuil ou avec une pompe.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Etagere := preload("res://sim/etagere.gd")

const DEPART_RAD := 0.6  # le piston a déjà passé le fond, comme dans machine_vapeur.gd


## Chaudière, tiroir, cylindre, manivelle et volant. L'axe est à l'origine.
## Tournée vers « avant » : dans le sens des aiguilles d'une montre.
static func moteur() -> Plan:
	var plan := Plan.new()
	var x := -(0.08 + Machine.BIELLE_M + 1.1 * 0.16 + Pieces.TIGE_M)
	var manivelle := plan.poser("manivelle", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD})
	var excentrique := plan.poser("excentrique", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD + 1.15})
	plan.poser("volant", 0.0, 0.0)
	var cylindre := plan.poser("cylindre", x, 0.0)
	var tiroir := plan.poser("tiroir", x + 0.012, 0.098)
	var chaudiere := plan.poser("chaudiere", x - 0.153, 0.5)
	var foyer := plan.poser("foyer", x - 0.153, 0.32)
	var charbon := plan.poser("trou_charbon", Pieces.AIRE.position.x, 0.27)
	var fumee := plan.poser("trou_fumee", x + 0.3, Pieces.AIRE.end.y)
	plan.relier(cylindre, "tige", manivelle, "maneton")
	plan.relier(tiroir, "tige", excentrique, "maneton")
	plan.relier(tiroir, "cylindre", cylindre, "lumiere")
	plan.relier(chaudiere, "vapeur", tiroir, "admission")
	plan.relier(foyer, "charbon", charbon, "charbon")
	plan.relier(foyer, "fumee", fumee, "fumee")
	return plan


## La machine de l'étape 1 : pignon, roue et treuil.
static func avec_treuil(poids_kg := 150.0) -> Plan:
	var plan := moteur()
	plan.poser("engrenage", 0.0, 0.0, {"dents": 12.0})
	var x := 78.0 * Pieces.MODULE_M
	plan.poser("engrenage", x, 0.0, {"dents": 144.0})
	plan.poser("treuil", x, 0.0, {"poids_kg": poids_kg})
	return plan


## Le plan d'exemple : la même machine vide un puits.
static func avec_pompe() -> Plan:
	var plan := moteur()
	plan.poser("engrenage", 0.0, 0.0, {"dents": 24.0})
	var y := -60.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.0, y, {"dents": 96.0})
	var manivelle := plan.poser("manivelle", 0.0, y, {"rayon_m": 0.06})
	var pompe := plan.poser("pompe", 0.75, -0.75)
	var puits := plan.poser("puits", 0.85, -1.0)
	plan.relier(pompe, "tige", manivelle, "maneton")
	plan.relier(pompe, "aspiration", puits, "eau")
	return plan


## Un banc d'essai pour une pièce forgée : un foyer dessous, son charbon et sa fumée. Renvoie la pièce.
static func sur_le_feu(plan: Plan, piece: Etagere.PieceForgee, x: float, y: float) -> String:
	plan.commencer_geste()
	var id := plan.poser("forgee", x, y, {"forme": piece.id})
	var foyer := plan.poser("foyer", x, y - piece.rayon_m - 0.5 * Pieces.FOYER_M.y, {"feu": 10.0})
	plan.relier(foyer, "charbon", plan.poser("trou_charbon", Pieces.AIRE.position.x, y - 0.3), "charbon")
	plan.relier(foyer, "fumee", plan.poser("trou_fumee", x + 0.5 * piece.longueur_m + 0.18, Pieces.AIRE.end.y), "fumee")
	plan.finir_geste()
	return id


## Trois cylindres en étoile sur la même manivelle, à 120° l'un de l'autre.
static func en_etoile(tourne_rad := 0.0) -> Plan:
	var plan := Plan.new()
	var manivelle := plan.poser("manivelle", 0.0, 0.0, {"phase_rad": tourne_rad})
	var excentrique := plan.poser("excentrique", 0.0, 0.0, {"phase_rad": tourne_rad + 1.15})
	plan.poser("volant", 0.0, 0.0)
	var chaudiere := plan.poser("chaudiere", -1.3, 0.9)
	plan.poser("foyer", -1.3, 0.72)
	for i in 3:
		var ou := Vector2.from_angle(PI + i * TAU / 3.0) * 0.816
		var cylindre := plan.poser("cylindre", ou.x, ou.y)
		plan.relier(cylindre, "tige", manivelle, "maneton")
		var u := Pieces.direction(plan, cylindre)
		var boite := ou + u * 0.012 + Pieces.dessus(u) * 0.098
		var tiroir := plan.poser("tiroir", boite.x, boite.y)
		plan.relier(tiroir, "cylindre", cylindre, "lumiere")
		plan.relier(tiroir, "tige", excentrique, "maneton")
		plan.relier(chaudiere, "vapeur", tiroir, "admission")
	return plan


## La plus petite machine où cette pièce sert à quelque chose. Elle marche pour de vrai : on n'y triche sur rien.
static func demonstration(type: String) -> Plan:
	match type:
		"soupape":
			# Un grand feu sous une chaudière fermée : sans elle, la pression monterait jusqu'à l'éclatement.
			var plan := Plan.new()
			var chaudiere := plan.poser("chaudiere", 0.0, 0.0)
			var foyer := plan.poser("foyer", 0.0, -0.18, {"feu": 10.0})
			plan.relier(chaudiere, "vapeur", plan.poser("soupape", 0.17, 0.07, {"pression_pa": 1.0e5}), "entree")
			plan.relier(foyer, "charbon", plan.poser("trou_charbon", -0.4, -0.23), "charbon")
			plan.relier(foyer, "fumee", plan.poser("trou_fumee", 0.3, 0.3), "fumee")
			return plan
		"pompe", "puits", "engrenage", "exemple":
			return avec_pompe()
		"treuil":
			return avec_treuil()
		"trou_eau":
			# Une petite pompe sur le même axe tire l'eau de la ville.
			var plan := moteur()
			var pompe := plan.poser("pompe", 0.55, -0.3, {"diametre_m": 0.03, "course_m": 0.06})
			plan.relier(pompe, "tige", plan.poser("manivelle", 0.0, 0.0, {"rayon_m": 0.03}), "maneton")
			plan.relier(pompe, "aspiration", plan.poser("trou_eau", 0.8, -0.6), "eau")
			return plan
		"poulie":
			var plan := moteur()
			var menante := plan.poser("poulie", 0.0, 0.0, {"rayon_m": 0.05})
			var menee := plan.poser("poulie", 0.55, 0.0, {"rayon_m": 0.2})
			plan.poser("treuil", 0.55, 0.0, {"poids_kg": 40.0})
			plan.relier(menante, "gorge", menee, "gorge")
			return plan
		"trou_axe":
			var plan := moteur()
			plan.poser("trou_axe", 0.0, 0.0)
			return plan
	return moteur()
