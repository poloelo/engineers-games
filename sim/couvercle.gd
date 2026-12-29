extends RefCounted
## Couvercle posé sur un récipient : il monte et descend tout droit, poussé par la pression.
## Il avance dans les mêmes sous-pas que le gaz.
##
## Simplifications :
## - Il reste parallèle au bord et centré : seule la gravité le long de l'axe compte. Ce qui est posé dessus fait bloc avec lui.
## - La pression pousse toute la surface de façon uniforme, même entrouvert.
## - Ni frottement de l'air, ni force de réaction sur le récipient.

const Recipient := preload("res://sim/recipient.gd")

const AXE := Vector3.UP  # axe du récipient dans son propre repère, pas la verticale du monde
const FUITE_M2 := 20e-6  # le bord n'est jamais étanche
const REBOND := 0.3  # part de la vitesse rendue par un choc
const VITESSE_REPOS_M_S := 0.005  # en dessous, le choc ne rebondit plus
const SOUS_PAS_S := 1.0 / 1920.0

var masse_kg := 0.5  ## Couvercle et tout ce qui est posé dessus.
var hauteur_m := 0.0
var vitesse_m_s := 0.0

# Sorties du dernier appel à avancer()
var hauteur_max_m := 0.0
var vitesse_choc_m_s := 0.0  ## Choc le plus rapide, 0 sans choc.
var debit_gaz_kg_s := 0.0  ## Moyenne, positif vers l'extérieur.

var _recipient: Recipient
var _volume_ferme_m3: float
var _perimetre_m: float


func _init(recipient: Recipient) -> void:
	_recipient = recipient
	_volume_ferme_m3 = recipient.volume_m3
	_perimetre_m = 2.0 * sqrt(PI * recipient.surface_m2)


## Place le couvercle à cette hauteur, avec cette vitesse.
func poser(p_hauteur_m: float, p_vitesse_m_s: float) -> void:
	hauteur_m = maxf(0.0, p_hauteur_m)
	vitesse_m_s = p_vitesse_m_s
	_recipient.changer_volume(_volume_ferme_m3 + _recipient.surface_m2 * hauteur_m)


## Le couvercle s'en va : le récipient est grand ouvert.
func retirer() -> void:
	hauteur_m = 0.0
	vitesse_m_s = 0.0
	_recipient.changer_volume(_volume_ferme_m3)
	_recipient.ouverture_m2 = _recipient.surface_m2


## Aire de passage du gaz pour un couvercle à cette hauteur au-dessus du bord.
func ouverture_m2(p_hauteur_m: float) -> float:
	return minf(_recipient.surface_m2, FUITE_M2 + _perimetre_m * maxf(0.0, p_hauteur_m))


## Fait avancer ensemble le gaz et le couvercle.
## La gravité est donnée dans le repère du récipient. Elle peut pointer n'importe où.
func avancer(duree_s: float, gravite_m_s2: Vector3) -> void:
	var nb := maxi(1, ceili(duree_s / SOUS_PAS_S - 1e-9))
	var dt_s := duree_s / nb
	var gravite_axe_m_s2 := gravite_m_s2.dot(AXE)
	var gaz_sorti_kg := 0.0
	hauteur_max_m = hauteur_m
	vitesse_choc_m_s = 0.0
	for i in nb:
		_recipient.ouverture_m2 = ouverture_m2(hauteur_m)
		_recipient.avancer(dt_s)
		gaz_sorti_kg += _recipient.debit_gaz_kg_s * dt_s
		_bouger(dt_s, gravite_axe_m_s2)
		hauteur_max_m = maxf(hauteur_max_m, hauteur_m)
	debit_gaz_kg_s = gaz_sorti_kg / duree_s


func _bouger(dt_s: float, gravite_axe_m_s2: float) -> void:
	var acceleration_m_s2 := _recipient.force_couvercle_n / masse_kg + gravite_axe_m_s2
	if hauteur_m <= 0.0 and vitesse_m_s <= 0.0 and acceleration_m_s2 <= 0.0:
		vitesse_m_s = 0.0
		return
	vitesse_m_s += acceleration_m_s2 * dt_s
	hauteur_m += vitesse_m_s * dt_s
	if hauteur_m <= 0.0:
		hauteur_m = 0.0
		if vitesse_m_s < 0.0:
			vitesse_choc_m_s = maxf(vitesse_choc_m_s, -vitesse_m_s)
			vitesse_m_s = -REBOND * vitesse_m_s if vitesse_m_s < -VITESSE_REPOS_M_S else 0.0
	_recipient.changer_volume(_volume_ferme_m3 + _recipient.surface_m2 * hauteur_m)
