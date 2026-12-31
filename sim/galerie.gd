extends RefCounted
## Le creux noyé de la mine : un fond plat entre deux pentes, rempli par les infiltrations.
## Une pompe entraînée par une machine en sort l'eau.
##
## Simplifications : l'eau reste à plat, et les infiltrations grandissent avec le vide laissé.

const LARGE_M := 1.1
const FOND_LONG_M := 1.2
const PENTE := 0.85
const HAUTEUR_M := 1.9  # noyée jusqu'au bord
const INFILTRATION_KG_S_M := 6.0  # par mètre d'eau en moins
const REJET_M := 0.3  # la pompe recrache un peu au-dessus du bord
const RHO := 1000.0

const TOUR_M3 := 0.0038  # eau poussée par tour d'axe
const RENDEMENT := 0.6

var eau_kg := masse_kg(HAUTEUR_M)
var gravite_m_s2 := 9.81
var montee_kg := 0.0
var venue_kg := 0.0
var travail_utile_j := 0.0


static func masse_kg(hauteur_m: float) -> float:
	return RHO * LARGE_M * (FOND_LONG_M * hauteur_m + hauteur_m * hauteur_m / PENTE)


func hauteur_m() -> float:
	var aire := eau_kg / RHO / LARGE_M
	return 0.5 * PENTE * (sqrt(FOND_LONG_M * FOND_LONG_M + 4.0 * aire / PENTE) - FOND_LONG_M)


func releve_m() -> float:
	return HAUTEUR_M - hauteur_m() + REJET_M


## Ce que la pompe oppose à l'axe : le même effort à toutes les vitesses, plus grand quand l'eau est basse.
func couple_pompe_nm() -> float:
	return RHO * gravite_m_s2 * releve_m() * TOUR_M3 / (TAU * RENDEMENT) if eau_kg > 1.0 else 0.0


## travail_j : ce que l'axe a donné à la pompe pendant ce temps.
func avancer(duree_s: float, travail_j: float) -> void:
	var venue := minf(INFILTRATION_KG_S_M * (HAUTEUR_M - hauteur_m()) * duree_s, masse_kg(HAUTEUR_M) - eau_kg)
	eau_kg += venue
	venue_kg += venue
	var releve := releve_m()
	var montee := minf(eau_kg, travail_j * RENDEMENT / (gravite_m_s2 * releve))
	eau_kg -= montee
	montee_kg += montee
	travail_utile_j += montee * gravite_m_s2 * releve
