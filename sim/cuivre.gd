extends RefCounted
## Le cuivre : ce qu'il pèse, comment il chauffe, et l'effort qu'il faut pour le déformer.
##
## Résistance : loi de Hollomon, contrainte = K x déformation^n (cuivre recuit : K = 530 MPa, n = 0,44),
## multipliée par l'adoucissement de Johnson et Cook quand il chauffe (exposant 1,09 pour le cuivre).
##
## Simplifications :
## - Chaleur massique, conductivité et masse volumique constantes.
## - La vitesse de déformation ne change pas la résistance.
## - Écroui, le cuivre durcit, mais il ne se fissure pas ici : sim/ebauche.gd ajoute les fentes du martelage à froid.

const RHO_KG_M3 := 8960.0
const C_J_KG_K := 420.0  # moyenne entre 20 et 900 °C
const CONDUCTIVITE_W_M_K := 350.0
const EMISSIVITE := 0.7  # couvert d'oxyde
const T_FUSION_K := 1358.0
const FUSION_J_KG := 2.05e5
const T_FROID_K := 293.15

const K_PA := 5.3e8
const N := 0.44
const DEFORMATION_MIN := 0.01  # recuit, il plie à partir de 70 MPa
const ADOUCISSEMENT := 1.09

const T_RECUIT_K := 650.0  # au-dessus, les grains se reforment : il redevient tendre
const RECUIT_PAR_S := 3.0  # à 350 K au-dessus


## Ce qui reste de la résistance à froid : 1 à 20 °C, 0 au point de fusion.
static func tenue_a_chaud(t_k: float) -> float:
	var part := clampf((t_k - T_FROID_K) / (T_FUSION_K - T_FROID_K), 0.0, 1.0)
	return 1.0 - pow(part, ADOUCISSEMENT)


## Contrainte qui déforme un cuivre déjà déformé d'autant (en déformation logarithmique).
static func contrainte_pa(deformation: float, t_k: float) -> float:
	return K_PA * pow(DEFORMATION_MIN + deformation, N) * tenue_a_chaud(t_k)


static func recuit_par_s(t_k: float) -> float:
	var part := maxf(0.0, t_k - T_RECUIT_K) / 350.0
	return RECUIT_PAR_S * part * part
