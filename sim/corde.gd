extends RefCounted
## La corde d'un treuil posé dehors, entre le tambour et ce qu'on y a accroché.
## Calculs à la main dans taches/13-treuil.md.
##
## Simplifications :
## - Elle va tout droit et ne pèse rien. Elle ne s'use pas et ne casse pas.
## - Trop tendue, elle glisse sur le tambour au lieu de casser. Ce que ce glissement prend devient de la chaleur.
## - Sa tension est la même pendant un pas de jeu, pour le treuil comme pour la charge.

const RAIDEUR_N_M := 5000.0  # 20 cm d'allongement pour 1000 N
const AMORTI := 0.4  # part de l'amortissement qui l'empêche de rebondir
const GLISSE_N := 4000.0
const MAX_M := 40.0
const MIN_M := 0.5  # le crochet arrive au tambour

var libre_m := 0.0  ## Sa longueur sans effort, du tambour au crochet, quand rien n'est encore enroulé.
var tension_n := 0.0
var glisse_j := 0.0


func _init(longueur_m: float) -> void:
	libre_m = longueur_m


## enroule_m : ce que le tambour a avalé depuis l'accrochage, dans un sens ou dans l'autre.
func longueur_m(enroule_m: float) -> float:
	return maxf(MIN_M, libre_m - absf(enroule_m))


## distance_m : du tambour à la charge. ecarte_m_s : vitesse à laquelle la corde s'allonge. masse_kg : ce qu'elle tire.
func tendre(distance_m: float, enroule_m: float, ecarte_m_s: float, masse_kg: float) -> float:
	var allonge := distance_m - longueur_m(enroule_m)
	if allonge <= 0.0:
		tension_n = 0.0
		return 0.0
	var trop := allonge - GLISSE_N / RAIDEUR_N_M
	if trop > 0.0:
		libre_m += trop
		glisse_j += GLISSE_N * trop
		allonge -= trop
	tension_n = clampf(RAIDEUR_N_M * allonge + 2.0 * AMORTI * sqrt(RAIDEUR_N_M * masse_kg) * ecarte_m_s, 0.0, GLISSE_N)
	return tension_n
