extends RefCounted
## Le catalogue des pièces : réglages, attaches, dimensions, et où elles se trouvent sur le plan.

const Machine := preload("res://sim/machine_vapeur.gd")
const Etagere := preload("res://sim/etagere.gd")
const Mouvement := preload("res://sim/mouvement.gd")

## Réglages : [valeur de départ, minimum, maximum]
const REGLAGES := {
	"foyer": {"feu": [4.0, 0.0, 10.0]},
	"chaudiere": {"rayon_m": [0.1, 0.05, 0.2]},
	"cylindre": {"diametre_m": [0.1, 0.04, 0.2], "course_m": [0.16, 0.06, 0.3]},
	"tiroir": {},
	"soupape": {"pression_pa": [4.0e5, 0.5e5, 1.2e6]},
	"robinet": {"ouverture": [1.0, 0.0, 1.0]},
	"sifflet": {"longueur_m": [0.12, 0.04, 0.3]},
	"roue_pales": {"rayon_m": [0.2, 0.08, 0.35]},
	"manivelle": {"rayon_m": [0.08, 0.03, 0.15], "phase_rad": [0.0, -PI, PI]},
	"excentrique": {"phase_rad": [0.0, -PI, PI]},
	"volant": {"rayon_m": [0.3, 0.1, 0.42]},
	"roue": {"rayon_m": [0.3, 0.12, 0.45], "directrice": [0.0, 0.0, 1.0]},
	"rateau": {"bras_m": [1.0, 0.5, 1.5], "baisse": [1.0, 0.0, 1.0]},
	"plateau": {"longueur_m": [1.6, 0.6, 2.5], "baisse": [0.0, 0.0, 1.0]},
	"toupie": {"bras_m": [1.1, 0.7, 1.6], "tete_m": [0.2, 0.1, 0.3], "appui_n": [400.0, 50.0, 2000.0], "baisse": [1.0, 0.0, 1.0]},
	"engrenage": {"dents": [48.0, 12.0, 160.0]},
	"poulie": {"rayon_m": [0.08, 0.02, 0.25]},
	"embrayage": {"rayon_m": [0.08, 0.02, 0.25], "serrage": [1.0, 0.0, 1.0]},
	"frein": {"serrage": [1.0, 0.0, 1.0]},
	"ressort": {"raideur_nm_rad": [0.6, 0.1, 2.0], "remonte_tours": [3.0, -6.0, 6.0]},
	"cliquet": {"sens": [-1.0, -1.0, 1.0]},
	"balancier": {"longueur_m": [0.25, 0.06, 1.0]},
	"regulateur": {"contrepoids_kg": [4.0, 0.0, 20.0]},
	"treuil": {"poids_kg": [150.0, 10.0, 2000.0]},
	"marteau": {"masse_kg": [20.0, 2.0, 200.0], "vise": [0.0, -1.0, 1.0]},  # 0 : en bas, -1 : à gauche, 1 : à droite
	"lampe": {"tours": [100.0, 20.0, 400.0]},
	"sirene": {"trous": [24.0, 4.0, 48.0]},
	"pile": {"etages": [20.0, 1.0, 60.0]},
	"dynamo": {"tours": [100.0, 20.0, 400.0]},
	"ampoule": {},
	"interrupteur": {"ferme": [1.0, 0.0, 1.0]},
	"pompe": {"diametre_m": [0.08, 0.03, 0.15], "course_m": [0.12, 0.06, 0.3]},
	"puits": {"profondeur_m": [30.0, 2.0, 60.0]},
	"trou_charbon": {},
	"trou_eau": {},
	"trou_fumee": {},
	"trou_chute": {"hauteur_m": [5.0, 0.5, 20.0]},
	"trou_axe": {},
	"trou_levier": {"position": [1.0, 0.0, 1.0]},
	"trou_fil": {"essai_v": [0.0, 0.0, 60.0]},
	"aiguille": {"rayon_m": [0.1, 0.05, 0.3]},
	"forgee": {},  # faite par le joueur : sa forme vient de l'atelier, elle ne se règle pas ici
}

## Chaque attache a une nature. Voir COMPATIBLES.
const ATTACHES := {
	"foyer": {"charbon": "charbon", "fumee": "fumee"},
	"chaudiere": {"vapeur": "gaz", "eau": "eau"},
	"forgee": {"vapeur": "gaz", "eau": "eau"},
	"cylindre": {"lumiere": "gaz", "tige": "pousse"},
	"tiroir": {"admission": "gaz", "cylindre": "gaz", "echappement": "gaz", "tige": "pousse"},
	"soupape": {"entree": "gaz"},
	"robinet": {"entree": "gaz", "sortie": "gaz", "levier": "levier"},
	"sifflet": {"entree": "gaz"},
	"roue_pales": {"jet": "gaz", "eau": "chute"},
	"manivelle": {"maneton": "tourne"},
	"excentrique": {"maneton": "tourne"},
	"poulie": {"gorge": "courroie"},
	"embrayage": {"gorge": "courroie", "levier": "levier"},
	"frein": {"levier": "levier"},
	"rateau": {"levier": "levier"},
	"toupie": {"levier": "levier"},
	"plateau": {"levier": "levier"},
	"regulateur": {"bras": "bras"},
	"sirene": {"entree": "gaz"},
	"pile": {"fil": "fil"},
	"dynamo": {"fil": "fil"},
	"ampoule": {"fil": "fil"},
	"interrupteur": {"gauche": "fil", "droite": "fil", "levier": "levier"},
	"pompe": {"tige": "pousse", "aspiration": "eau", "refoulement": "eau"},
	"puits": {"eau": "eau"},
	"trou_charbon": {"charbon": "charbon"},
	"trou_eau": {"eau": "eau"},
	"trou_fumee": {"fumee": "fumee"},
	"trou_chute": {"eau": "chute"},
	"trou_levier": {"tringle": "bras"},
	"trou_fil": {"fil": "fil"},
}
const COMPATIBLES := {"gaz": "gaz", "eau": "eau", "pousse": "tourne", "tourne": "pousse",
		"courroie": "courroie", "charbon": "charbon", "fumee": "fumee", "chute": "chute",
		"bras": "levier", "levier": "bras", "fil": "fil"}
## Une seule chose à la fois sur ces attaches.
const EXCLUSIVES := ["pousse"]

const TOURNANTES := ["manivelle", "excentrique", "volant", "engrenage", "poulie", "treuil", "roue_pales", "marteau", "lampe", "trou_axe",
		"embrayage", "frein", "ressort", "cliquet", "balancier", "regulateur", "sirene", "dynamo", "aiguille", "roue", "toupie"]
## Des pièces légères : seules sur leur axe, elles tournent sur des pivots fins.
const LEGERES := ["engrenage", "roue_pales", "marteau", "lampe", "frein", "ressort", "cliquet", "balancier", "regulateur", "sirene", "dynamo", "aiguille"]
const LEVIER_ECART_M := 0.045  # du bord de la pièce à son levier
const LEVIER_COURSE_M := 0.1
const MANETTE_PIED_M := 0.03
const PILE_BAS_M := 0.06  # sous le milieu de la pièce
const ENTIERS := ["dents", "tours", "trous", "etages", "ferme", "directrice", "baisse", "vise"]
## Un clic les fait passer d'un bout à l'autre de ce réglage.
const COMMANDES := {"robinet": "ouverture", "embrayage": "serrage", "frein": "serrage", "cliquet": "sens", "interrupteur": "ferme", "trou_levier": "position", "roue": "directrice", "rateau": "baisse", "plateau": "baisse", "toupie": "baisse"}
const TROUS := ["trou_charbon", "trou_eau", "trou_fumee", "trou_chute", "trou_axe", "trou_levier", "trou_fil"]

const AIRE := Rect2(-2.0, -1.3, 4.0, 2.6)
## La profondeur : chaque pièce a un rang, de l'arrière vers l'avant. Tous les axes traversent la feuille tout droit,
## donc deux pièces au même endroit sont sur le même axe, quel que soit leur rang.
const RANG_M := 0.05
const RANG_MAX := 12
const MODULE_M := 0.0026  # rayon d'une roue dentée = dents x module / 2
const TIGE_M := 0.06  # de la course du piston à la bielle
const BRIDE_M := 0.03
const FOYER_M := Vector2(0.32, 0.16)
const FOYER_PROFOND_M := 0.3
const CONTACT_M := 0.03
const MEME_AXE_M := 0.001
const DENTS_TOUCHENT_M := 0.002
const SOUPAPE_HAUT_M := 0.08
const TUYAU_M2 := Machine.TUYAU_M2
const TUYAU_MIN_M2 := 1.0e-5
const TUYAU_MAX_M2 := 1.5e-3


static func reglages_de_depart(type: String) -> Dictionary:
	var valeurs := {}
	for nom: String in REGLAGES[type]:
		valeurs[nom] = REGLAGES[type][nom][0]
	return valeurs


## Ramène un réglage dans ses bornes. Un angle fait le tour, un nombre de dents est entier.
static func borner(type: String, nom: String, valeur: float) -> float:
	var bornes: Array = REGLAGES[type][nom]
	if not is_finite(valeur):
		return bornes[0]
	if nom == "phase_rad":
		return arrondir(wrapf(valeur, -PI, PI))
	if nom == "sens":
		return -1.0 if valeur < 0.0 else 1.0
	return arrondir(clampf(roundf(valeur) if nom in ENTIERS else valeur, bornes[1], bornes[2]))


## Au milliardième : la lecture d'un fichier perd parfois le dernier chiffre d'un nombre, pas ceux-là.
static func arrondir(valeur: float) -> float:
	return roundf(valeur * 1e9) / 1e9


static func profondeur_m(piece: Dictionary) -> float:
	return RANG_M * piece.get("rang", 0)


static func meme_rang(a: Dictionary, b: Dictionary) -> bool:
	return a.get("rang", 0) == b.get("rang", 0)


static func position(piece: Dictionary) -> Vector2:
	return Vector2(piece.x, piece.y)


## Rayon du bord d'une pièce tournante.
static func rayon_m(piece: Dictionary) -> float:
	match piece.type:
		"engrenage":
			return 0.5 * MODULE_M * piece.dents
		"excentrique":
			return Machine.EXCENTRIQUE_M
		"treuil":
			return Machine.TAMBOUR_M
		"trou_axe":
			return 0.02
		"lampe", "marteau":
			return 0.045
		"cliquet", "regulateur", "toupie":
			return 0.05
		"ressort":
			return Mouvement.rayon_ressort_m(piece.raideur_nm_rad)
		"balancier":
			return Mouvement.ECHAPPEMENT_M
		"dynamo":
			return 0.06
		"frein", "sirene":
			return 0.08
	return piece.get("rayon_m", 0.0)


## L'angle d'une manette : penchée à gauche, à l'arrêt, puis à droite, en marche.
static func manette_rad(position: float) -> float:
	return deg_to_rad(130.0 - 80.0 * position)


## Un étage de pile fait 4 mm.
static func hauteur_pile_m(piece: Dictionary) -> float:
	return 0.03 + 0.004 * piece.etages


static func longueur_chaudiere_m(piece: Dictionary) -> float:
	return piece.get("longueur_m", 3.2 * piece.rayon_m)


## Fermée et creuse, elle tient la pression : toute faite, ou forgée par le joueur.
static func est_chaudiere(piece: Dictionary) -> bool:
	return piece.type in ["chaudiere", "forgee"]


## Une pièce faite par le joueur : son identifiant sur l'étagère, et ses dimensions. Vide si elle n'existe pas.
static func forgee(forme: Variant) -> Dictionary:
	var p: Etagere.PieceForgee = Etagere.prendre(forme) if forme is String else null
	return {"forme": forme, "rayon_m": arrondir(p.rayon_m), "longueur_m": arrondir(p.longueur_m)} if p else {}


## L'autre bout du premier lien accroché à cette attache : [pièce, attache], ou rien.
static func voisin(plan: RefCounted, id: String, port: String) -> Array:
	for lien: Dictionary in plan.liens.values():
		if lien.de == id and lien.port_de == port and lien.vers != "":
			return [lien.vers, lien.port_vers]
		if lien.vers == id and lien.port_vers == port:
			return [lien.de, lien.port_de]
	return []


## Un cylindre ou une pompe se tourne vers son axe. Un tiroir s'aligne sur son cylindre.
static func direction(plan: RefCounted, id: String) -> Vector2:
	var piece: Dictionary = plan.pieces[id]
	if piece.type == "tiroir":
		var cylindre := voisin(plan, id, "cylindre")
		if cylindre and plan.pieces[cylindre[0]].type == "cylindre":
			return direction(plan, cylindre[0])
	if piece.type in ["cylindre", "pompe", "tiroir"]:
		var axe := voisin(plan, id, "tige")
		if axe:
			var vers := position(plan.pieces[axe[0]]) - position(piece)
			if vers.length() > 1e-4:
				return vers.normalized()
	return Vector2.RIGHT


## Le côté « haut » d'une pièce tournée de cette façon.
static func dessus(u: Vector2) -> Vector2:
	return Vector2(-u.y, u.x) if u.x >= 0.0 else Vector2(u.y, -u.x)


## Où se trouve une attache qui ne bouge pas. Un maneton tourne : voir angle_rad.
static func attache(plan: RefCounted, id: String, port: String, angle_rad := 0.0) -> Vector2:
	var piece: Dictionary = plan.pieces[id]
	var ici := position(piece)
	var u := direction(plan, id)
	var n := dessus(u)
	match [piece.type, port]:
		["foyer", "charbon"]:
			return ici + Vector2(-0.5 * FOYER_M.x, -0.05)
		["foyer", "fumee"]:
			return ici + Vector2(0.5 * FOYER_M.x, 0.04)
		["chaudiere", "vapeur"], ["forgee", "vapeur"]:
			return ici + Vector2(0.5 * longueur_chaudiere_m(piece), 0.6 * piece.rayon_m)
		["chaudiere", "eau"], ["forgee", "eau"]:
			return ici + Vector2(-0.5 * longueur_chaudiere_m(piece), -0.5 * piece.rayon_m)
		["cylindre", "lumiere"]:
			return ici + u * 0.012 + n * (0.5 * piece.diametre_m + 0.028)
		["pompe", "aspiration"]:
			return ici + u * 0.012 - n * (0.5 * piece.diametre_m + 0.02)
		["pompe", "refoulement"]:
			return ici + u * 0.012 + n * (0.5 * piece.diametre_m + 0.02)
		["cylindre", "tige"], ["pompe", "tige"]:
			return ici + u * (1.1 * piece.course_m + TIGE_M)
		["tiroir", "cylindre"]:
			return ici - n * 0.02
		["tiroir", "admission"]:
			return ici + u * 0.055 + n * 0.02
		["tiroir", "echappement"]:
			return ici - u * 0.065 - n * 0.06
		["tiroir", "tige"]:
			return ici + u * 0.3
		["soupape", "entree"], ["sifflet", "entree"]:
			return ici
		["robinet", "entree"]:
			return ici + Vector2(-0.04, 0.0)
		["robinet", "sortie"]:
			return ici + Vector2(0.04, 0.0)
		["roue_pales", "jet"]:
			return ici + Vector2(-0.1, piece.rayon_m - 0.01)
		["roue_pales", "eau"]:
			return ici + Vector2(piece.rayon_m - 0.01, 0.1)
		["robinet", "levier"]:
			return ici + Vector2(0.0, 0.055)
		["frein", "levier"]:
			return ici + Vector2(-rayon_m(piece) - LEVIER_ECART_M, -0.5 * LEVIER_COURSE_M - 0.03)
		["embrayage", "levier"]:
			return ici + Vector2(piece.rayon_m + LEVIER_ECART_M, -0.5 * LEVIER_COURSE_M - 0.03)
		["rateau", "levier"], ["plateau", "levier"], ["toupie", "levier"]:
			return ici + Vector2(0.0, 0.1)
		["interrupteur", "levier"]:
			return ici + Vector2(0.0, -0.045)
		["trou_levier", "tringle"]:
			return ici + Vector2(0.0, -MANETTE_PIED_M - 0.02)
		["trou_fil", "fil"]:
			return ici + Vector2(0.0, -0.05)
		["regulateur", "bras"]:
			return ici + Vector2(0.075, 0.065)
		["sirene", "entree"]:
			return ici + Vector2(-0.1, 0.065)
		["pile", "fil"]:
			return ici + Vector2(0.0, hauteur_pile_m(piece) - PILE_BAS_M + 0.015)
		["dynamo", "fil"]:
			return ici + Vector2(0.065, -0.065)
		["ampoule", "fil"]:
			return ici + Vector2(0.0, -0.07)
		["interrupteur", "gauche"]:
			return ici + Vector2(-0.05, 0.0)
		["interrupteur", "droite"]:
			return ici + Vector2(0.05, 0.0)
		["puits", "eau"]:
			return ici
		["manivelle", "maneton"], ["excentrique", "maneton"]:
			return ici + Vector2.from_angle(angle_rad + piece.phase_rad) * rayon_m(piece)
	return ici


## Un tuyau très court est une bride.
static func est_bride(plan: RefCounted, lien: Dictionary) -> bool:
	return lien.vers != "" and meme_rang(plan.pieces[lien.de], plan.pieces[lien.vers]) and attache(plan, lien.de, lien.port_de).distance_to(attache(plan, lien.vers, lien.port_vers)) < BRIDE_M


## Le foyer est juste sous la chaudière.
static func chauffe(foyer: Dictionary, chaudiere: Dictionary) -> bool:
	var ecart_y: float = chaudiere.y - chaudiere.rayon_m - foyer.y - 0.5 * FOYER_M.y
	return absf(ecart_y) < CONTACT_M and absf(profondeur_m(chaudiere) - profondeur_m(foyer)) < 0.5 * FOYER_PROFOND_M and absf(chaudiere.x - foyer.x) < 0.5 * longueur_chaudiere_m(chaudiere)


static func s_engrenent(a: Dictionary, b: Dictionary) -> bool:
	return meme_rang(a, b) and se_font_face(a, b)


## Leurs dents se toucheraient, si elles étaient au même rang.
static func se_font_face(a: Dictionary, b: Dictionary) -> bool:
	return absf(position(a).distance_to(position(b)) - rayon_m(a) - rayon_m(b)) < DENTS_TOUCHENT_M
