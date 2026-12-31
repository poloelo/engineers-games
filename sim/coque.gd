extends RefCounted
## Un bateau en bois à roue à aubes : il s'enfonce selon son poids, l'eau le freine, l'axe le pousse.
##
## Simplifications : il reste à plat, il ne glisse pas de côté, et la mer n'a pas de vagues.
## Le courant est donné par l'appelant : il emporte l'eau et tout ce qui flotte.

const RHO := 1025.0
const LONG_M := 4.6
const LARGE_M := 1.4
const FLOTTAISON_M2 := 4.2
const HAUTEUR_M := 0.36  # au-delà, l'eau passe par-dessus bord
const MASSE_COQUE_KG := 210.0
const CX_AVANT := 0.12
const CX_PEAU := 0.004

const ROUE_M := 0.6
const PALE_M2 := 0.2
const CX_PALE := 1.2
const REDUCTION := 3.5  # tours d'axe pour un tour de roue

const BARRE_RAD_M := 0.16  # barre à fond : radians tournés par mètre parcouru
const GAFFE_N := 160.0
const GAFFE_FOND_M := 2.5
const GAFFE_TOUR_RAD_S := 0.25
const REMPLISSAGE_S := 6.0

var masse_kg := MASSE_COQUE_KG
var vitesse_m_s := 0.0  ## Vers l'avant, par rapport à l'eau.
var noye := 0.0  ## 0 : à flot. 1 : coulé.
var echoue := false


func enfoncement_m() -> float:
	return masse_kg / (RHO * FLOTTAISON_M2)


func resistance_n(v: float) -> float:
	var e := minf(enfoncement_m(), HAUTEUR_M)
	return 0.5 * RHO * v * absf(v) * (CX_AVANT * LARGE_M * e + CX_PEAU * (FLOTTAISON_M2 + 2.0 * LONG_M * e))


## Ce que les pales opposent à l'axe qui tourne à cette vitesse.
func couple_axe_nm(vitesse_axe_rad_s: float) -> float:
	var glisse := absf(vitesse_axe_rad_s) / REDUCTION * ROUE_M - vitesse_m_s
	return 0.5 * RHO * CX_PALE * PALE_M2 * glisse * maxf(0.0, glisse) * ROUE_M / REDUCTION


## travail_axe_j : donné par l'axe pendant ce temps. gaffe : -1 à 1, quand le fond est proche.
func avancer(duree_s: float, travail_axe_j: float, vitesse_axe_rad_s: float, gaffe := 0.0) -> void:
	var pale_m := absf(vitesse_axe_rad_s) / REDUCTION * ROUE_M * duree_s
	var poussee_n := travail_axe_j / pale_m if pale_m > 1e-6 else 0.0
	poussee_n += gaffe * GAFFE_N
	# La résistance est prise à la vitesse d'arrivée : le bateau ne peut pas repartir en arrière.
	var libre := vitesse_m_s + poussee_n * duree_s / masse_kg
	var k := absf(resistance_n(1.0)) * duree_s / masse_kg
	vitesse_m_s = signf(libre) * (sqrt(1.0 + 4.0 * k * absf(libre)) - 1.0) / (2.0 * k)
	if enfoncement_m() > HAUTEUR_M:
		noye = minf(1.0, noye + duree_s / REMPLISSAGE_S)
