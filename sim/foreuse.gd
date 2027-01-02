extends RefCounted
## Ce qui casse la roche au bout d'une machine : la toupie, un rouleau de bois hérissé de dents au bout d'un bras,
## et la pierre d'essai que le marteau frappe dans le monde bleu.
## Calculs à la main dans taches/19-casser-la-roche.md.
##
## Les dents arrachent la roche par cailloux. Chaque caillou a une surface, et l'ouvrir coûte la même énergie
## que sous la pioche (sim/roche.gd). Rien d'autre ne dit à quelle vitesse elle creuse.
##
## Simplifications :
## - Le bras est équilibré par un contrepoids : le lever ou le baisser ne coûte rien.
## - Il coulisse, et un long ressort pousse toujours aussi fort. Sa courroie se tend seule.
## - Les dents ne s'usent pas. Elles arrachent autant à toutes les vitesses, pour un même travail.
## - Dehors la toupie fait LARGE_M de large, quelle que soit sa place sur le plan.

const Roche := preload("res://sim/roche.gd")
const Roulage := preload("res://sim/roulage.gd")

const LARGE_M := 0.8
const COURSE_M := 0.4  # de combien le bras rentre
const DENTS_M := 0.035  # elles dépassent du rouleau
const CAILLOU_M := 0.12
const MORD := 0.5  # ce qu'il faut pour traîner les dents, pour chaque newton qui les appuie
const EFFLEURE_N := 120.0  # moins appuyées, elles glissent sur la roche sans l'entamer
const RENDEMENT := 1.0 / (1.0 + Roche.PERTE)  # celui d'une pointe bien placée
const BAISSE_SOL_M := 0.04  # baissée, ce qui reste entre ses dents et le sol
const LEVE_RAD := 0.9  # levée : l'angle du bras au-dessus de l'horizontale
const PENTE_MAX := 0.9
const LEVE_S := 5.0  # du bas jusqu'en haut

const RHO_BOIS_KG_M3 := 600.0
const DENTS_KG := 5.0  # en cuivre durci
const BRAS_KG_M := 6.0
const CONTREPOIDS := 0.5  # part du rouleau, de l'autre côté de l'axe : l'axe du bras est loin derrière lui

## La pierre d'essai du marteau, posée sur l'enclume : un moellon qui se fend en deux.
const ESSAI_KG := 50.0
const ESSAI_M2 := 0.09  # 30 cm de côté
const ESSAI_J := ESSAI_M2 * Roche.ROCHE_J_M2
const ESSAI_ECRASE_J := Roche.ECRASE_MASSE_J  # la même peine que sur un gros rocher


## Arracher un mètre cube en cailloux cubiques : trois faces chacun, les autres sont à leurs voisins.
static func arracher_j_m3() -> float:
	return 3.0 / CAILLOU_M * Roche.ROCHE_J_M2


static func arracher_j_kg() -> float:
	return arracher_j_m3() / Roche.MASSE_VOLUMIQUE_KG_M3[Roche.PIERRE]


## Le couple qui retient la toupie, appuyée avec cette force.
static func couple_nm(appui_n: float, tete_m: float) -> float:
	return MORD * maxf(0.0, appui_n) * tete_m


## La part de ce travail qui arrache. Le reste chauffe.
static func part_utile(appui_n: float) -> float:
	return RENDEMENT * maxf(0.0, appui_n - EFFLEURE_N) / appui_n if appui_n > 0.0 else 0.0


## Le volume arraché avec ce travail sur l'axe.
static func arrache_m3(travail_j: float, appui_n: float) -> float:
	return travail_j * part_utile(appui_n) / arracher_j_m3()


static func rouleau_kg(tete_m: float) -> float:
	return RHO_BOIS_KG_M3 * PI * tete_m * tete_m * LARGE_M + DENTS_KG


## Le bras, le rouleau et le contrepoids de pierre.
static func matieres_kg(piece: Dictionary) -> Dictionary:
	return {"bois": rouleau_kg(piece.tete_m) - DENTS_KG + BRAS_KG_M * piece.bras_m, "cuivre": DENTS_KG,
			"pierre": CONTREPOIDS * rouleau_kg(piece.tete_m)}


## Entre les deux positions de sa manette : 0 levée, 1 baissée. pivot_m : hauteur de l'axe du bras sur le sol.
static func angle_rad(pivot_m: float, piece: Dictionary, baisse: float) -> float:
	var bas := asin(clampf((piece.tete_m + DENTS_M + BAISSE_SOL_M - pivot_m) / piece.bras_m, -PENTE_MAX, PENTE_MAX))
	return lerpf(LEVE_RAD, bas, baisse)


## Du pivot vers le rouleau, sur le plan. Sans roues, le sol est juste assez bas pour que le bras soit à plat.
static func sens(plan: RefCounted, piece: Dictionary, baisse: float) -> Vector2:
	var a := angle_rad(piece.y - Roulage.sol_m(plan, piece, piece.tete_m + DENTS_M + BAISSE_SOL_M), piece, baisse)
	return Vector2(Roulage.cote(plan, piece) * cos(a), sin(a))


## Un coup de marteau sur la pierre d'essai : ce qui sert à la fendre.
static func coup_utile_j(energie_j: float) -> float:
	return maxf(0.0, energie_j - ESSAI_ECRASE_J) * RENDEMENT
