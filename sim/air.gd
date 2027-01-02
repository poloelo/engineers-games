extends RefCounted
## L'air autour d'une machine : sa pression, sa température, sa part d'oxygène.
##
## Un feu brûle ce que l'air lui apporte : deux fois moins d'oxygène par mètre cube, deux fois moins de feu.
## Un piston pousse contre l'air : en altitude, il pousse contre moins.
##
## Simplifications :
## - Le tirage avale toujours le même volume d'air.
## - Sous OXYGENE_MIN la flamme ne tient plus. Juste au-dessus, elle tient comme les autres.
## - L'eau froide reste liquide : on ne calcule pas le gel.

const PRESSION_PA := 101325.0
const TEMPERATURE_K := 293.15
const OXYGENE := 0.2095
const OXYGENE_MIN := 0.13
const R_J_KG_K := 287.0
const GRADIENT_K_M := 0.0065  # ce que l'air perd en montant d'un mètre

var pression_pa := PRESSION_PA
var temperature_k := TEMPERATURE_K
var oxygene := OXYGENE  ## Part du volume.


func _init(pression := PRESSION_PA, temperature := TEMPERATURE_K, part_oxygene := OXYGENE) -> void:
	pression_pa = pression
	temperature_k = temperature
	oxygene = part_oxygene


## Le même air, plus haut : plus froid, et avec moins d'air au-dessus pour l'appuyer.
func monte_de(hauteur_m: float, gravite_m_s2: float) -> RefCounted:
	var ici_k := maxf(0.5 * temperature_k, temperature_k - GRADIENT_K_M * hauteur_m)
	var pression := pression_pa * exp(-gravite_m_s2 * hauteur_m / (R_J_KG_K * 0.5 * (temperature_k + ici_k)))
	return new(pression, ici_k, oxygene)


## Ce qu'un feu donne ici, comparé au même feu dans la plaine du départ.
func force_du_feu() -> float:
	if oxygene < OXYGENE_MIN:
		return 0.0
	return pression_pa * oxygene / temperature_k / (PRESSION_PA * OXYGENE / TEMPERATURE_K)


func en_liste() -> Array:
	return [pression_pa, temperature_k, oxygene]
