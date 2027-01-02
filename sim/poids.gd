extends RefCounted
## De quoi chaque pièce est faite, et combien elle pèse une fois dehors.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Etagere := preload("res://sim/etagere.gd")
const Roulage := preload("res://sim/roulage.gd")
const Rateau := preload("res://sim/rateau.gd")
const Plateau := preload("res://sim/plateau.gd")
const Foreuse := preload("res://sim/foreuse.gd")

const BATI_KG := 10.0


## Matières en kg. Ce qui tourne lourd est en pierre, ce qui tient la pression en cuivre.
static func matieres_kg(piece: Dictionary) -> Dictionary:
	match piece.type:
		"foyer":
			return {"pierre": 15.0}
		"chaudiere":
			return {"cuivre": 12.0 * TAU * piece.rayon_m * (Pieces.longueur_chaudiere_m(piece) + piece.rayon_m)}
		"forgee":
			return {"cuivre": Etagere.prendre(piece.forme).masse_kg()}
		"cylindre":
			return {"cuivre": 30.0 * PI * piece.diametre_m * piece.course_m}
		"tiroir", "soupape", "robinet", "sifflet", "sirene", "cliquet", "regulateur", "frein", "trou_levier":
			return {"cuivre": 0.5}
		"dynamo", "lampe":
			return {"cuivre": 0.5 + 0.01 * piece.tours}
		"ampoule", "interrupteur", "trou_fil":
			return {"cuivre": 0.2}
		"pile":
			return {"cuivre": 0.05 * piece.etages}
		"volant":
			return {"pierre": Machine.RHO_ACIER_KG_M3 * PI * piece.rayon_m * piece.rayon_m * Machine.VOLANT_EPAISSEUR_M}
		"treuil":
			return {"bois": 6.0}  # le tambour, et une corde de fibres tressées
		"roue":
			return {"bois": Roulage.masse_kg(piece.rayon_m)}
		"rateau":
			return {"bois": Rateau.masse_kg(piece.bras_m)}
		"plateau":
			return {"bois": Plateau.masse_kg(piece.longueur_m)}
		"toupie":
			return Foreuse.matieres_kg(piece)
		"marteau":
			return {"bois": 3.0, "pierre": piece.masse_kg}  # une tête de pierre dans un cadre de bois
		"engrenage", "poulie", "embrayage", "manivelle", "excentrique", "roue_pales":
			return {"bois": 0.5 + 100.0 * pow(Pieces.rayon_m(piece), 2.0)}
	return {}


static func _kg(piece: Dictionary) -> float:
	var total := 0.0
	for kg: float in matieres_kg(piece).values():
		total += kg
	return total


static func masse_kg(plan: Plan) -> float:
	var total := BATI_KG
	for piece: Dictionary in plan.pieces.values():
		total += _kg(piece)
	return total


## Le centre de gravité, dans le repère du plan. Simplification : le bâti est réparti comme les pièces.
static func centre(plan: Plan) -> Vector3:
	var somme := Vector3.ZERO
	var total := 0.0
	for piece: Dictionary in plan.pieces.values():
		var kg := _kg(piece)
		somme += kg * Vector3(piece.x, piece.y, Pieces.profondeur_m(piece))
		if piece.type == "rateau":
			somme.x += Rateau.pose_kg(piece.bras_m) * Roulage.cote(plan, piece) * piece.bras_m  # il pèse au bout de ses bras
		elif piece.type == "plateau":
			somme.x += Roulage.cote(plan, piece) * (kg * 0.5 * piece.longueur_m + Plateau.rampe_kg() * 0.5 * piece.longueur_m)  # sa rampe est au bout
		elif piece.type == "toupie":
			# Le rouleau au bout du bras, qu'on prend à plat et sorti. Le contrepoids est à l'axe.
			somme.x += (Foreuse.rouleau_kg(piece.tete_m) + 0.5 * Foreuse.BRAS_KG_M * piece.bras_m) * Roulage.cote(plan, piece) * piece.bras_m
		total += kg
	return somme / total if total > 0.0 else Vector3.ZERO
