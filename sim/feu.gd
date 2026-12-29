extends RefCounted
## Foyer : chauffe le récipient, et peut être éteint par de l'eau.
##
## Simplifications :
## - Puissance donnée au récipient proportionnelle à l'écart entre la flamme et lui.
## - Le foyer est un bloc à une seule température. Tant que de l'eau le couvre, la flamme est étouffée.
## - Il ne garde qu'un peu d'eau, le reste coule à côté. Éteint, il s'égoutte en quelques secondes.

const PUISSANCE_A_FROID_W := 3000.0
const T_FLAMME_K := 1473.15
const T_FROID_K := 293.15

const CAPACITE_J_K := 500.0
const T_FOYER_ALLUME_K := 873.15
const T_EXTINCTION_K := 573.15
const T_AMBIANTE_K := 293.15
const T_EBULLITION_K := 373.15
const RECHAUFFEMENT_S := 5.0
const REFROIDISSEMENT_S := 120.0
const EGOUTTAGE_S := 4.0

const C_EAU_J_KG_K := 4186.0
const CHALEUR_LATENTE_J_KG := 2.257e6
const ECHANGE_EAU_W_K := 250.0
const EAU_RETENUE_MAX_KG := 0.1
const MOUILLE_KG := 0.0005  # en dessous, le foyer est considéré comme sec

var allume := false
var temperature_k := T_AMBIANTE_K
var eau_kg := 0.0  ## Eau posée sur le foyer.
var vapeur_produite_kg := 0.0

# Sortie du dernier appel à avancer()
var debit_vapeur_kg_s := 0.0

var _chaleur_restante_j := 0.0  # pour chauffer puis évaporer toute l'eau posée


## Puissance donnée à un récipient dont le fond est à cette température.
static func puissance_w(temperature_fond_k: float) -> float:
	return maxf(0.0, PUISSANCE_A_FROID_W * (T_FLAMME_K - temperature_fond_k) / (T_FLAMME_K - T_FROID_K))


func est_mouille() -> bool:
	return eau_kg > MOUILLE_KG


## La flamme brûle et rien ne l'étouffe.
func chauffe() -> bool:
	return allume and not est_mouille()


## Allume ou éteint. Mouillé, il ne prend pas.
func basculer() -> void:
	allume = not allume and not est_mouille()


## Renvoie la masse gardée, le reste coule à côté.
func recevoir_eau(masse_kg: float, temperature_eau_k: float) -> float:
	var gardee_kg := clampf(EAU_RETENUE_MAX_KG - eau_kg, 0.0, masse_kg)
	eau_kg += gardee_kg
	_chaleur_restante_j += gardee_kg * (C_EAU_J_KG_K * maxf(0.0, T_EBULLITION_K - temperature_eau_k) + CHALEUR_LATENTE_J_KG)
	return gardee_kg


func avancer(duree_s: float) -> void:
	debit_vapeur_kg_s = 0.0
	if eau_kg > 0.0:
		_evaporer(duree_s)
	if allume and est_mouille() and temperature_k < T_EXTINCTION_K:
		allume = false
	if chauffe():
		temperature_k += (T_FOYER_ALLUME_K - temperature_k) * (1.0 - exp(-duree_s / RECHAUFFEMENT_S))
	elif not allume:
		temperature_k += (T_AMBIANTE_K - temperature_k) * (1.0 - exp(-duree_s / REFROIDISSEMENT_S))
		_retirer_eau(eau_kg * (1.0 - exp(-duree_s / EGOUTTAGE_S)))


func _evaporer(duree_s: float) -> void:
	# Solution exacte sur le pas, pour ne jamais passer sous 100 °C.
	var disponible_j := CAPACITE_J_K * maxf(0.0, temperature_k - T_EBULLITION_K)
	var prise_j := minf(_chaleur_restante_j, disponible_j * (1.0 - exp(-ECHANGE_EAU_W_K * duree_s / CAPACITE_J_K)))
	if prise_j <= 0.0:
		return
	var evaporee_kg := eau_kg * prise_j / _chaleur_restante_j
	temperature_k -= prise_j / CAPACITE_J_K
	_retirer_eau(evaporee_kg)
	vapeur_produite_kg += evaporee_kg
	debit_vapeur_kg_s = evaporee_kg / duree_s


func _retirer_eau(masse_kg: float) -> void:
	if eau_kg <= 0.0:
		return
	_chaleur_restante_j *= 1.0 - masse_kg / eau_kg
	eau_kg = maxf(0.0, eau_kg - masse_kg)
