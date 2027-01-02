extends RefCounted
## Des plans tout faits, du plus simple au plus compliqué. Les entrées et sorties restent dans la vue de départ.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Etagere := preload("res://sim/etagere.gd")

const CALAGE_RAD := 1.15  # avance de l'excentrique sur la manivelle
const DEPART_RAD := 0.6  # le piston a déjà passé le fond, comme dans machine_vapeur.gd


## De l'eau tombe sur une roue, et la roue allume une lampe.
static func roue_a_eau() -> Plan:
	var plan := Plan.new()
	var roue := plan.poser("roue_pales", 0.0, 0.0, {"rayon_m": 0.25})
	plan.poser("lampe", 0.0, 0.0)
	var chute := plan.poser("trou_chute", 1.1, 0.45)
	plan.relier(chute, "eau", roue, "eau")
	return plan


## Une chaudière, son foyer et ce qu'il faut autour. La vapeur sort en haut à droite.
static func _feu(plan: Plan, x: float, y: float, feu: float) -> String:
	var chaudiere := plan.poser("chaudiere", x, y)
	var foyer := plan.poser("foyer", x, y - 0.1 - 0.5 * Pieces.FOYER_M.y, {"feu": feu})
	plan.relier(foyer, "charbon", plan.poser("trou_charbon", -1.42, y - 0.23), "charbon")
	plan.relier(foyer, "fumee", plan.poser("trou_fumee", x + 0.3, 0.76), "fumee")
	return chaudiere


static func marmite_qui_siffle() -> Plan:
	var plan := Plan.new()
	var chaudiere := _feu(plan, -0.75, 0.0, 4.0)
	plan.relier(plan.poser("soupape", -0.75, 0.1), "entree", chaudiere, "vapeur")
	var robinet := plan.poser("robinet", -0.2, 0.3)
	plan.relier(chaudiere, "vapeur", robinet, "entree")
	plan.relier(robinet, "sortie", plan.poser("sifflet", 0.25, 0.4), "entree")
	return plan


## Le moteur à vapeur le plus simple : un jet sur une roue.
static func roue_a_vapeur() -> Plan:
	var plan := Plan.new()
	var chaudiere := _feu(plan, -0.85, 0.0, 4.0)
	var robinet := plan.poser("robinet", -0.3, 0.35)
	plan.relier(chaudiere, "vapeur", robinet, "entree")
	var roue := plan.poser("roue_pales", 0.4, 0.0)
	plan.poser("lampe", 0.4, 0.0, {"tours": 60.0})
	plan.relier(robinet, "sortie", roue, "jet")
	return plan


## Le moteur à piston soulève un marteau et le lâche.
static func avec_marteau() -> Plan:
	var plan := moteur()
	plan.poser("engrenage", 0.0, 0.0, {"dents": 24.0})
	var y := -72.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.0, y, {"dents": 120.0})
	plan.poser("marteau", 0.0, y)
	return plan


## Chaudière, tiroir, cylindre, manivelle et volant. L'axe est à l'origine.
## Tournée vers « avant » : dans le sens des aiguilles d'une montre.
static func moteur() -> Plan:
	var plan := Plan.new()
	var x := -(0.08 + Machine.BIELLE_M + 1.1 * 0.16 + Pieces.TIGE_M)
	var manivelle := plan.poser("manivelle", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD})
	var excentrique := plan.poser("excentrique", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD + CALAGE_RAD})
	plan.poser("volant", 0.0, 0.0)
	var cylindre := plan.poser("cylindre", x, 0.0)
	var tiroir := plan.poser("tiroir", x + 0.012, 0.098)
	var chaudiere := plan.poser("chaudiere", x - 0.153, 0.5)
	var foyer := plan.poser("foyer", x - 0.153, 0.32)
	var charbon := plan.poser("trou_charbon", -1.42, 0.27)
	var fumee := plan.poser("trou_fumee", x + 0.3, 0.76)
	plan.relier(cylindre, "tige", manivelle, "maneton")
	plan.relier(tiroir, "tige", excentrique, "maneton")
	plan.relier(tiroir, "cylindre", cylindre, "lumiere")
	plan.relier(chaudiere, "vapeur", tiroir, "admission")
	plan.relier(foyer, "charbon", charbon, "charbon")
	plan.relier(foyer, "fumee", fumee, "fumee")
	return plan


## La même machine, rangée en profondeur : la chaudière et son feu sont derrière le cylindre, la dynamo à côté du volant.
## Elle tient sur la moitié de la largeur.
static func moteur_serre() -> Plan:
	var plan := Plan.new()
	var x := -(0.08 + Machine.BIELLE_M + 1.1 * 0.16 + Pieces.TIGE_M)
	var manivelle := plan.poser("manivelle", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD})
	var excentrique := plan.poser("excentrique", 0.0, 0.0, {"phase_rad": PI - DEPART_RAD + CALAGE_RAD})
	plan.poser("volant", 0.0, 0.0, {"rang": -1})
	var cylindre := plan.poser("cylindre", x, 0.0)
	var tiroir := plan.poser("tiroir", x + 0.012, 0.098)
	var derriere := -9
	var chaudiere := plan.poser("chaudiere", x + 0.3, 0.05, {"rang": derriere})
	var foyer := plan.poser("foyer", x + 0.3, -0.13, {"rang": derriere})
	var charbon := plan.poser("trou_charbon", x + 0.02, -0.02, {"rang": derriere})
	var fumee := plan.poser("trou_fumee", x + 0.54, 0.3, {"rang": derriere})
	plan.relier(cylindre, "tige", manivelle, "maneton")
	plan.relier(tiroir, "tige", excentrique, "maneton")
	plan.relier(tiroir, "cylindre", cylindre, "lumiere")
	plan.relier(chaudiere, "vapeur", tiroir, "admission")
	plan.relier(foyer, "charbon", charbon, "charbon")
	plan.relier(foyer, "fumee", fumee, "fumee")
	plan.poser("engrenage", 0.0, 0.0, {"dents": 60.0, "rang": 2})
	var y := 45.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.0, y, {"dents": 30.0, "rang": 2})
	var dynamo := plan.poser("dynamo", 0.0, y, {"tours": 60.0, "rang": 4})
	var ampoule := plan.poser("ampoule", 0.0, 0.42, {"rang": 4})
	plan.relier(dynamo, "fil", ampoule, "fil")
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


## Un balancier d'un mètre bat la seconde, et sa roue fait un tour par minute : elle porte l'aiguille des secondes.
## Le ressort la pousse, et s'épuise en une dizaine de minutes. L'aiguille des minutes est sur une roue cinq fois plus lente que lui.
static func horloge() -> Plan:
	var plan := Plan.new()
	var y := 0.3
	plan.poser("ressort", 0.0, y, {"raideur_nm_rad": 0.12, "remonte_tours": -2.0})
	plan.poser("engrenage", 0.0, y, {"dents": 144.0})
	plan.poser("engrenage", 0.0, y, {"dents": 24.0})
	var secondes := 78.0 * Pieces.MODULE_M
	plan.poser("engrenage", secondes, y, {"dents": 12.0})
	plan.poser("balancier", secondes, y, {"longueur_m": 0.994})
	plan.poser("aiguille", secondes, y, {"rayon_m": 0.13})
	var minutes := -72.0 * Pieces.MODULE_M
	plan.poser("engrenage", minutes, y, {"dents": 120.0})
	plan.poser("aiguille", minutes, y, {"rayon_m": 0.13})
	return plan


## Un ressort remonté, retenu par un frein. Desserré, il lève un marteau.
static func marteau_a_ressort() -> Plan:
	var plan := Plan.new()
	plan.poser("ressort", 0.2, 0.0, {"raideur_nm_rad": 2.0, "remonte_tours": -5.0})
	plan.poser("engrenage", 0.2, 0.0, {"dents": 120.0})
	var x := 0.2 - 75.0 * Pieces.MODULE_M
	plan.poser("engrenage", x, 0.0, {"dents": 30.0})
	plan.poser("volant", x, 0.0, {"rayon_m": 0.12})
	plan.poser("marteau", x, 0.0, {"masse_kg": 2.0})
	plan.relier(plan.poser("trou_levier", -0.4, -0.25), "tringle", plan.poser("frein", x, 0.0), "levier")  # sur l'axe rapide, où l'effort est quatre fois plus petit
	return plan


## Le moteur à vapeur, avec des boules qui ferment sa vapeur quand il s'emballe.
## contrepoids_kg : plus lourd, elle tourne plus vite. soupape : pour celles qui attendent sous pression.
static func machine_reglee(contrepoids_kg := 2.0, soupape := false) -> Plan:
	var plan := moteur()
	var tiroir := ""
	var chaudiere := ""
	for id: String in plan.pieces:
		tiroir = id if plan.pieces[id].type == "tiroir" else tiroir
		chaudiere = id if plan.pieces[id].type == "chaudiere" else chaudiere
	for id: String in plan.liens.keys():
		if plan.liens[id].de == chaudiere:
			plan.retirer(id)
	var robinet := plan.poser("robinet", -0.3, 0.45)
	plan.relier(chaudiere, "vapeur", robinet, "entree")
	plan.relier(robinet, "sortie", tiroir, "admission")
	plan.relier(plan.poser("regulateur", 0.0, 0.0, {"contrepoids_kg": contrepoids_kg}), "bras", robinet, "levier")
	plan.relier(plan.poser("trou_levier", -0.3, 0.76), "tringle", robinet, "levier")
	if soupape:
		plan.relier(chaudiere, "vapeur", plan.poser("soupape", -1.1, 0.72), "entree")
	return plan


## La vapeur lance une roue, la roue fait tourner un disque percé, et le disque hache un autre jet de vapeur.
static func sirene() -> Plan:
	var plan := Plan.new()
	var chaudiere := _feu(plan, -0.85, 0.0, 6.0)
	plan.relier(plan.poser("soupape", -0.85, 0.1), "entree", chaudiere, "vapeur")
	var robinet := plan.poser("robinet", -0.3, 0.4)
	plan.relier(chaudiere, "vapeur", robinet, "entree")
	var roue := plan.poser("roue_pales", 0.35, 0.0)
	var disque := plan.poser("sirene", 0.35, 0.0, {"trous": 40.0})
	plan.relier(robinet, "sortie", roue, "jet")
	plan.relier(robinet, "sortie", disque, "entree")
	return plan


## Une pile fait tourner un moteur, qui soulève un poids.
static func pile_et_moteur() -> Plan:
	var plan := Plan.new()
	var inter := plan.poser("interrupteur", -0.4, 0.4)
	plan.relier(plan.poser("pile", -0.8, 0.0, {"etages": 30.0}), "fil", inter, "gauche")
	var moteur_ := plan.poser("dynamo", 0.0, 0.2)
	plan.relier(inter, "droite", moteur_, "fil")
	plan.poser("engrenage", 0.0, 0.2, {"dents": 12.0})
	var x := 78.0 * Pieces.MODULE_M
	plan.poser("engrenage", x, 0.2, {"dents": 144.0})
	plan.poser("treuil", x, 0.2, {"poids_kg": 40.0})
	return plan


## L'eau fait tourner une dynamo. Le courant part au loin : une lampe, et un moteur qui lève un marteau.
static func courant_au_loin() -> Plan:
	var plan := Plan.new()
	var roue := plan.poser("roue_pales", -0.9, 0.0, {"rayon_m": 0.25})
	var dynamo := plan.poser("dynamo", -0.9, 0.0, {"tours": 200.0})
	plan.relier(plan.poser("trou_chute", 0.0, 0.5, {"hauteur_m": 7.0}), "eau", roue, "eau")
	var inter := plan.poser("interrupteur", 0.1, -0.35)
	plan.relier(dynamo, "fil", inter, "gauche")
	plan.relier(inter, "droite", plan.poser("ampoule", 0.45, 0.1), "fil")
	var moteur_ := plan.poser("dynamo", 0.7, 0.0)
	plan.relier(inter, "droite", moteur_, "fil")
	plan.poser("engrenage", 0.7, 0.0, {"dents": 20.0})
	var y := -70.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.7, y, {"dents": 120.0})
	plan.poser("marteau", 0.7, y, {"masse_kg": 5.0})
	return plan


## Une machine réglée qui fait du courant. Ses boules tiennent la vitesse, donc la tension, que la ligne demande beaucoup ou rien.
## L'ampoule dit qu'elle donne.
static func centrale() -> Plan:
	var plan := machine_reglee(4.0, true)
	plan.poser("engrenage", 0.0, 0.0, {"dents": 60.0, "rang": 2})
	var y := -45.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.0, y, {"dents": 30.0, "rang": 2})
	var dynamo := plan.poser("dynamo", 0.0, y, {"tours": 80.0, "rang": 4})
	plan.relier(dynamo, "fil", plan.poser("ampoule", 0.4, 0.42, {"rang": 4}), "fil")
	plan.relier(dynamo, "fil", plan.poser("trou_fil", 0.45, 0.0, {"rang": 4}), "fil")
	return plan


## Une ampoule en haut, sa manette en bas. Il lui faut un câble pour éclairer.
static func lampadaire() -> Plan:
	var plan := Plan.new()
	var prise := plan.poser("trou_fil", -0.12, -0.55, {"essai_v": 15.0})
	var inter := plan.poser("interrupteur", 0.0, -0.45)
	plan.relier(prise, "fil", inter, "gauche")
	plan.relier(plan.poser("trou_levier", 0.0, -0.75), "tringle", inter, "levier")
	plan.relier(inter, "droite", plan.poser("ampoule", 0.0, 0.75), "fil")
	return plan


## La machine réglée tourne sans arrêt. L'embrayage, à sa manette, la met au travail sur le tambour.
## Dehors, sa corde traîne ce que deux bras ne bougent pas.
static func treuil_a_vapeur() -> Plan:
	var plan := machine_reglee(4.0, true)
	# L'embrayage est du côté rapide : il y passe cinq fois moins d'effort que sur le tambour.
	var menante := plan.poser("poulie", 0.0, 0.0, {"rang": 2})
	var menee := plan.poser("embrayage", 0.5, 0.0, {"serrage": 0.0, "rang": 2})
	plan.relier(menante, "gorge", menee, "gorge")
	plan.relier(plan.poser("trou_levier", 0.3, -0.35, {"position": 0.0}), "tringle", menee, "levier")
	plan.poser("engrenage", 0.5, 0.0, {"dents": 20.0, "rang": 4})
	var x := 0.5 + 60.0 * Pieces.MODULE_M
	plan.poser("engrenage", x, 0.0, {"dents": 100.0, "rang": 4})
	plan.poser("treuil", x, 0.0, {"poids_kg": 80.0, "rang": 6})
	return plan


## La machine réglée sur quatre roues. Une manette serre les embrayages et il part, une autre serre le frein.
## L'engrenage retourne le sens : il avance vers la gauche, la chaudière devant.
static func chariot_a_vapeur(embraye := 0.0) -> Plan:
	var plan := machine_reglee(6.0, true)
	for id: String in plan.pieces:
		if plan.pieces[id].type == "foyer":
			plan.regler(id, "feu", 8.0)
		elif plan.pieces[id].type == "volant":
			plan.regler(id, "rayon_m", 0.22)  # moins lourd à monter dans les côtes
	var manette := plan.poser("trou_levier", 0.86, 0.3, {"position": embraye})
	# Un embrayage seul patinerait dans la moindre côte : trois courroies côte à côte passent le triple.
	for rang: int in [2, 3, 4]:
		var menante := plan.poser("poulie", 0.0, 0.0, {"rayon_m": 0.15, "rang": rang})
		var menee := plan.poser("embrayage", 0.6, 0.0, {"rayon_m": 0.15, "serrage": 0.0, "rang": rang})
		plan.relier(menante, "gorge", menee, "gorge")
		plan.relier(manette, "tringle", menee, "levier")
	plan.poser("engrenage", 0.6, 0.0, {"dents": 20.0, "rang": 6})
	plan.relier(plan.poser("trou_levier", 1.0, 0.3, {"position": 0.0}), "tringle", plan.poser("frein", 0.6, 0.0, {"serrage": 0.0, "rang": 5}), "levier")
	var y := -80.0 * Pieces.MODULE_M
	plan.poser("engrenage", 0.6, y, {"dents": 140.0, "rang": 6})
	plan.poser("roue", 0.6, y, {"rayon_m": 0.42, "rang": 8})
	plan.poser("roue", -1.15, y - 0.42 + 0.26, {"rayon_m": 0.26, "directrice": 1.0, "rang": 8})
	return plan


## Le chariot, avec un râteau devant : le conducteur le voit travailler.
static func tracteur_a_rateau(baisse := 0.0) -> Plan:
	var plan := chariot_a_vapeur(baisse)
	var rateau := plan.poser("rateau", -0.75, -0.25, {"bras_m": 1.0, "rang": 10})
	plan.relier(plan.poser("trou_levier", 0.72, 0.3, {"position": baisse}), "tringle", rateau, "levier")
	return plan


## Le chariot, avec une toupie devant, que le moteur entraîne cinq fois moins vite qu'il ne tourne.
## Le conducteur s'approche, freine, et le ressort du bras pousse la toupie dans la roche.
static func foreuse(baisse := 0.0) -> Plan:
	var plan := chariot_a_vapeur(0.0)
	var toupie := plan.poser("toupie", -1.0, -0.1, {"appui_n": 500.0, "baisse": baisse, "rang": 10})
	plan.relier(plan.poser("trou_levier", 0.72, 0.3, {"position": baisse}), "tringle", toupie, "levier")
	_demultiplier(plan, Vector2(-1.0, -0.1), 100.0)
	return plan


## Le chariot, avec un marteau couché devant : un ressort le lance droit dans la roche.
static func chariot_a_marteau() -> Plan:
	var plan := chariot_a_vapeur(0.0)
	plan.poser("marteau", -1.25, 0.0, {"masse_kg": 240.0, "vise": -1.0, "rang": 10})
	var rapide := _demultiplier(plan, Vector2(-1.25, 0.0), 160.0)
	plan.poser("volant", rapide.x, rapide.y, {"rayon_m": 0.15, "rang": 12})
	return plan


## Du moteur à un axe de devant : deux courroies côte à côte, du côté rapide où l'effort est petit, puis un engrenage.
## Renvoie la place de l'axe rapide.
static func _demultiplier(plan: Plan, axe: Vector2, dents: float) -> Vector2:
	var rapide := axe + Vector2(0.0, 0.5 * (20.0 + dents) * Pieces.MODULE_M)
	for rang: int in [7, 9]:
		plan.relier(plan.poser("poulie", 0.0, 0.0, {"rayon_m": 0.15, "rang": rang}), "gorge", plan.poser("poulie", rapide.x, rapide.y, {"rayon_m": 0.15, "rang": rang}), "gorge")
	plan.poser("engrenage", rapide.x, rapide.y, {"dents": 20.0, "rang": 11})
	plan.poser("engrenage", axe.x, axe.y, {"dents": dents, "rang": 11})
	return rapide


## Le chariot avec un plateau derrière, sur deux roues de plus, et un treuil qui y hisse les troncs par la rampe.
static func chariot_a_plateau(baisse := 0.0) -> Plan:
	var plan := chariot_a_vapeur(baisse)
	var sol := -80.0 * Pieces.MODULE_M - 0.42
	plan.poser("roue", 1.95, sol + 0.2, {"rayon_m": 0.2, "rang": 8})  # petites : elles passent dessous
	plan.relier(plan.poser("trou_levier", 0.72, 0.3, {"position": baisse}), "tringle", plan.poser("plateau", 1.8, sol + 0.45, {"longueur_m": 1.6, "rang": 10}), "levier")
	# La même manette freine aussi ces roues-là : au pied de la rampe, un gros tronc tire le chariot autant que lui.
	var frein := plan.poser("frein", 1.95, sol + 0.2, {"serrage": 0.0, "rang": 7})
	for lien: Dictionary in plan.liens.values():
		if lien.vers != frein and plan.pieces[lien.vers].type == "frein":
			plan.relier(lien.de, "tringle", frein, "levier")
			break
	# Le treuil : un embrayage à lui, puis cinq fois plus de force sur le tambour.
	# Poulies assez grandes pour que les disques glissent avant la courroie : elle, elle chaufferait.
	var menante := plan.poser("poulie", 0.0, 0.0, {"rayon_m": 0.12, "rang": 6})
	var menee := plan.poser("embrayage", 0.25, 0.45, {"rayon_m": 0.12, "serrage": 0.0, "rang": 6})
	plan.relier(menante, "gorge", menee, "gorge")
	plan.relier(plan.poser("trou_levier", 0.5, 0.55, {"position": 0.0}), "tringle", menee, "levier")
	plan.poser("engrenage", 0.25, 0.45, {"dents": 20.0, "rang": 8})
	var x := 0.25 - 60.0 * Pieces.MODULE_M
	plan.poser("engrenage", x, 0.45, {"dents": 100.0, "rang": 8})
	plan.poser("treuil", x, 0.45, {"poids_kg": 40.0, "rang": 5})  # dans l'axe du plateau, sinon il tire de travers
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
		"pompe", "puits", "engrenage":
			return avec_pompe()
		"treuil":
			return avec_treuil()
		"roue":
			return chariot_a_vapeur(1.0)
		"rateau":
			return tracteur_a_rateau(1.0)
		"plateau":
			return chariot_a_plateau(1.0)
		"roue_pales", "lampe", "trou_chute":
			return roue_a_eau()
		"robinet", "sifflet":
			return marmite_qui_siffle()
		"toupie":
			return foreuse(1.0)
		"marteau":
			return avec_marteau()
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
		"embrayage":
			var plan := moteur()
			var menante := plan.poser("poulie", 0.0, 0.0, {"rayon_m": 0.05})
			var menee := plan.poser("embrayage", 0.55, 0.0, {"rayon_m": 0.2})
			plan.poser("treuil", 0.55, 0.0, {"poids_kg": 40.0})
			plan.relier(menante, "gorge", menee, "gorge")
			return plan
		"ressort", "cliquet":
			# Le ressort lance le volant. Sans le cliquet, le volant le remonterait dans l'autre sens.
			var plan := Plan.new()
			plan.poser("ressort", 0.0, 0.0)
			plan.poser("volant", 0.0, 0.0, {"rayon_m": 0.2})
			if type == "cliquet":
				plan.poser("cliquet", 0.0, 0.0)
			return plan
		"frein", "trou_levier":
			var plan := marteau_a_ressort()
			for id: String in plan.pieces:
				if plan.pieces[id].type == "trou_levier":
					plan.regler(id, "position", 0.1)
			return plan
		"balancier", "aiguille":
			return horloge()
		"regulateur":
			return machine_reglee()
		"sirene":
			return sirene()
		"pile", "ampoule", "interrupteur":
			var plan := Plan.new()
			var inter := plan.poser("interrupteur", 0.0, 0.15)
			plan.relier(plan.poser("pile", -0.25, 0.0), "fil", inter, "gauche")
			plan.relier(inter, "droite", plan.poser("ampoule", 0.25, 0.1), "fil")
			return plan
		"dynamo":
			return courant_au_loin()
		"trou_fil":
			return lampadaire()
		"trou_axe":
			var plan := moteur()
			plan.poser("trou_axe", 0.0, 0.0)
			return plan
	return moteur()
