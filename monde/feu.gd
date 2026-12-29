extends StaticBody3D
## Brûleur. L'origine du node est au centre du dessus de la grille.

const Feu := preload("res://sim/feu.gd")

const RAYON_FLAMME_M := 0.07
const PORTEE_FLAMME_M := 0.15  # au-dessus de la grille, la chaleur reçue décroît jusque-là

var allume := false


## Puissance reçue par un fond de casserole. Mal centrée ou trop haute, elle chauffe moins.
## Simplification : la part reçue décroît en ligne droite avec le décalage et la hauteur.
func puissance_recue_w(fond: Vector3, rayon_fond_m: float, temperature_k: float) -> float:
	if not allume:
		return 0.0
	var ecart := to_local(fond)
	if ecart.y < -0.02:
		return 0.0
	var decalage_m := Vector2(ecart.x, ecart.z).length()
	var recouvrement := clampf((rayon_fond_m + RAYON_FLAMME_M - decalage_m) / (2.0 * RAYON_FLAMME_M), 0.0, 1.0)
	var proximite := clampf(1.0 - (ecart.y - 0.01) / PORTEE_FLAMME_M, 0.0, 1.0)
	return Feu.puissance_w(temperature_k) * recouvrement * proximite
