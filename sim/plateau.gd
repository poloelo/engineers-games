extends RefCounted
## Un plateau pour transporter, avec une rampe au bout : où il est, ce qu'il pèse.
## Calculs à la main dans taches/16-plateau.md.
##
## Simplifications :
## - Dehors il fait toute la largeur LARGE_M, quelle que soit sa profondeur sur le plan.
## - Il ne plie pas et ne casse pas, quelle que soit la charge.
## - Lever la rampe est un travail de bras, environ 50 J, que le conducteur donne avec la manette.

const LARGE_M := 1.3
const PLANCHE_M := 0.02
const RIDELLE_M := 0.35  # devant et sur les côtés
const RAMPE_M := 1.3
const SEUIL_M := -0.02  # du bout de la rampe au sol : il s'y appuie et s'y enfonce un peu
const LEVEE_RAD := 1.45  # la rampe fermée, presque debout

const RHO_BOIS_KG_M3 := 600.0


static func rampe_kg() -> float:
	return RHO_BOIS_KG_M3 * PLANCHE_M * LARGE_M * RAMPE_M


## Le fond, les deux côtés, le devant et la rampe.
static func masse_kg(longueur_m: float) -> float:
	return RHO_BOIS_KG_M3 * PLANCHE_M * (LARGE_M * longueur_m + RIDELLE_M * (2.0 * longueur_m + LARGE_M)) + rampe_kg()


## L'angle de la rampe au-dessus de l'horizontale. haut_m : le fond, au-dessus du sol. baisse : 1, son bout est par terre.
static func rampe_rad(haut_m: float, baisse: float) -> float:
	return lerpf(LEVEE_RAD, -asin(clampf((haut_m - SEUIL_M) / RAMPE_M, 0.0, 0.9)), baisse)
