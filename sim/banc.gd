extends RefCounted
## Un banc d'essai : il tient la machine à une vitesse et sa chaudière à une pression, et compte.
## Combien d'énergie sort sur l'axe, combien de chaleur il faut pour tenir.
##
## La machine essayée est celle qui sortirait du monde bleu, calculée avec les mêmes lois, pas à pas.
##
## Simplifications :
## - Le frein du banc est parfait : il tient la vitesse à chaque pas, et prend ou rend ce qu'il faut.
## - La chaudière est tenue par le banc, pas par son feu. Son métal est donc à la température de l'eau.
## - Le métal des cylindres met des minutes à chauffer. On part d'une bonne estimation au lieu d'attendre.

const Plan := preload("res://sim/plan.gd")
const Air := preload("res://sim/air.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Chambre := preload("res://sim/chambre.gd")

const PAS_S := 1.0 / 240.0
const CHAUFFE_S := 1.0
const CHAUFFE_TOURS := 2.0
const MESURE_S := 1.0
const MESURE_TOURS := 2.0


## Renvoie {puissance_w : ce que l'axe donne, chaleur_w : ce que la chaudière demande, eau_kg_s}.
static func mesurer(plan: Plan, air: Air, surpression_pa: float, vitesse_rad_s: float) -> Dictionary:
	var posee := MachinePosee.new(plan)
	var m := posee.mecanisme
	m.respirer(air)
	m.marteaux.clear()  # on mesure ce que la machine peut donner, pas ce que son marteau prend
	var axe: int = m.axe_de[posee.sortie]
	var vapeur_k := Chambre.temperature_ebullition_k(air.pression_pa + surpression_pa)
	var tenues: Array[Dictionary] = []
	for c: Dictionary in m.chaudieres.values():
		var volume: float = c.chambre.volume_m3
		var chaude := Chambre.new(volume, c.chambre.surface_m2, MachinePosee.NIVEAU_VOULU * volume * 1000.0, vapeur_k)
		c.chambre.eau_kg = chaude.eau_kg
		c.chambre.vapeur_kg = chaude.vapeur_kg
		c.chambre.air_kg = 0.0
		c.chambre.temperature_k = vapeur_k
		c.chambre.temperature_metal_k = vapeur_k
		tenues.append({"chambre": c.chambre, "masse_kg": chaude.eau_kg + chaude.vapeur_kg, "energie_j": c.chambre.energie_interne_j()})
	for c: Dictionary in m.cylindres.values():
		c.chambre.temperature_metal_k = lerpf(Chambre.temperature_ebullition_k(air.pression_pa), vapeur_k, 0.5)
	m.axes.imposer_vitesse(axe, vitesse_rad_s)
	var tour_s := TAU / absf(vitesse_rad_s)
	_tenir(m, axe, vitesse_rad_s, vapeur_k, tenues, maxf(CHAUFFE_S, CHAUFFE_TOURS * tour_s))
	# Un nombre entier de tours : sinon on compte une moitié de coup de piston.
	var duree_s := maxf(MESURE_TOURS, ceilf(MESURE_S / tour_s)) * tour_s
	var pris := _tenir(m, axe, vitesse_rad_s, vapeur_k, tenues, duree_s)
	return {"puissance_w": pris.travail_j / duree_s, "chaleur_w": pris.chaleur_j / duree_s, "eau_kg_s": pris.eau_kg / duree_s}


static func _tenir(m: Mecanisme, axe: int, vitesse: float, vapeur_k: float, tenues: Array[Dictionary], duree_s: float) -> Dictionary:
	var pris := {"travail_j": 0.0, "chaleur_j": 0.0, "eau_kg": 0.0}
	var nb := ceili(duree_s / PAS_S)
	for i in nb:
		m.avancer(duree_s / nb)
		pris.travail_j += m.axes.imposer_vitesse(axe, vitesse)
		for t in tenues:
			var c: Chambre = t.chambre
			var manque_kg: float = t.masse_kg - c.eau_kg - c.vapeur_kg
			var manque_j: float = t.energie_j - c.energie_interne_j()
			pris.eau_kg += manque_kg
			pris.chaleur_j += (manque_j - manque_kg * Chambre.C_EAU_J_KG_K * (MachinePosee.EAU_K - Chambre.T_REF_K)
					+ c.capacite_metal_j_k * (vapeur_k - c.temperature_metal_k))
			c.recevoir_eau(manque_kg, manque_j)
			c.temperature_metal_k = vapeur_k
	return pris
