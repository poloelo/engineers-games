extends RefCounted
## Récipient chauffé contenant de l'eau, de la vapeur et de l'air. Unités SI.
##
## Simplifications :
## - Une seule température pour l'eau, la vapeur et l'air, une autre pour tout le métal.
## - L'eau et sa vapeur sont toujours à l'équilibre : l'évaporation est instantanée.
## - Air et vapeur sont parfaitement mélangés et s'échappent dans les mêmes proportions.
## - Chaleurs massiques et masse volumique de l'eau constantes. Pas de glace.
## - À l'air libre, l'air ambiant remplace le gaz intérieur à une vitesse constante.
## - L'air qui rentre est sec.
## - Penché, seule la quantité d'eau gardée change : la surface d'échange avec le fond reste la même.

const PRESSION_ATM_PA := 101325.0
const T_REF_K := 373.15  # référence des énergies : eau liquide à 100 °C
const T_ZERO_CELSIUS_K := 273.15
const LN_10 := 2.302585092994046

const C_EAU_J_KG_K := 4186.0
const CP_VAPEUR_J_KG_K := 1880.0
const CP_AIR_J_KG_K := 1005.0
const R_VAPEUR_J_KG_K := 461.5
const R_AIR_J_KG_K := 287.05
const CHALEUR_LATENTE_100C_J_KG := 2.257e6
const RHO_EAU_KG_M3 := 1000.0

# Échange entre le métal et l'eau, ordres de grandeur courants pour l'eau sur de l'acier.
const CONVECTION_EAU_W_M2_K := 600.0
const CONVECTION_GAZ_W_M2_K := 20.0
const EBULLITION_W_M2_K3 := 100.0  # flux = 100 x surchauffe^3 : 100 kW/m² pour 10 K
const FLUX_CRITIQUE_W_M2 := 1.0e6  # au-delà, la vapeur isole le métal
const EPAISSEUR_MOUILLEE_M := 0.0005  # plus fine, l'eau ne couvre plus tout le fond

# Eau versée
const AXE := Vector3.UP  # axe du récipient dans son propre repère, pas la verticale du monde
const REMPLISSAGE_MAX := 0.98  # il reste toujours un peu de gaz
const DEVERSOIR := 0.4  # 2/3 x coefficient de débit 0,6
const GOUTTES_S := 1.0  # le dernier film d'eau s'en va en gouttes

const COEF_DEBIT := 0.6  # orifice à bord vif
const SOUS_PAS_S := 1.0 / 480.0
const FRACTION_GAZ_MAX := 0.5  # part du gaz qui peut s'échapper en un sous-pas

# État
var eau_kg: float
var vapeur_kg: float
var air_kg: float
var temperature_k: float
var temperature_metal_k: float
var volume_m3: float
var energie_recue_j := 0.0
var vapeur_echappee_kg := 0.0
var eau_ajoutee_kg := 0.0
var eau_versee_kg := 0.0

# Entrées, réglées par l'appelant
var puissance_w := 0.0
var ouverture_m2 := 0.0  ## Aire de passage du gaz. À partir de surface_m2 : couvercle retiré.
var temperature_ext_k := 293.15
var pression_ext_pa := PRESSION_ATM_PA
var pertes_w_par_k := 1.5  ## 0 coupe les pertes de chaleur.
var evaporation_active := true
var capacite_metal_j_k := 500.0  ## 1 kg d'acier. 0 : le métal ne stocke rien.
var vitesse_renouvellement_m_s := 0.008  ## Air ambiant qui descend dans l'ouverture. 0 le coupe.

# Sorties du dernier appel à avancer()
var force_couvercle_n := 0.0  ## Moyenne sur le pas, positive vers le haut.
var debit_gaz_kg_s := 0.0  ## Moyenne sur le pas, positif vers l'extérieur.
var puissance_bulles_w := 0.0  ## Chaleur qui passe par des bulles de vapeur au fond.

var surface_m2: float

# Forme intérieure, pour l'eau qui se verse
var rayon_interieur_m := 0.096
var hauteur_interieure_m := 0.104


## Le gaz de départ est à la pression atmosphérique, saturé de vapeur s'il y a de l'eau.
func _init(p_volume_m3: float, p_surface_m2: float, p_eau_kg: float, p_temperature_k: float) -> void:
	assert(p_volume_m3 > p_eau_kg / RHO_EAU_KG_M3)
	volume_m3 = p_volume_m3
	surface_m2 = p_surface_m2
	temperature_k = p_temperature_k
	temperature_metal_k = p_temperature_k
	vapeur_kg = _vapeur_equilibre_kg(p_eau_kg, temperature_k)
	eau_kg = p_eau_kg - vapeur_kg
	var pression_vapeur_pa := vapeur_kg * R_VAPEUR_J_KG_K * temperature_k / _volume_gaz_m3()
	air_kg = maxf(0.0, PRESSION_ATM_PA - pression_vapeur_pa) * _volume_gaz_m3() / (R_AIR_J_KG_K * temperature_k)


## Loi d'Antoine, coefficients usuels (mmHg, °C) pour 1 à 100 °C.
## Extrapolée au-delà : à moins de 1 % des tables à 120 °C.
static func pression_saturante_pa(t_k: float) -> float:
	var t_c := maxf(t_k - T_ZERO_CELSIUS_K, -200.0)
	return 133.322 * pow(10.0, 8.07131 - 1730.63 / (233.426 + t_c))


## Température à laquelle l'eau bout sous cette pression : Antoine, à l'envers.
static func temperature_ebullition_k(p_pa: float) -> float:
	return 1730.63 / (8.07131 - log(p_pa / 133.322) / log(10.0)) - 233.426 + T_ZERO_CELSIUS_K


## Gaz parfaits : pression de l'air + pression de la vapeur.
func pression_pa() -> float:
	return (air_kg * R_AIR_J_KG_K + vapeur_kg * R_VAPEUR_J_KG_K) * temperature_k / _volume_gaz_m3()


## Température de ce que touche la flamme.
func temperature_paroi_k() -> float:
	return temperature_metal_k if capacite_metal_j_k > 0.0 else temperature_k


## Énergie interne du contenu, sans le métal, comptée à partir de l'eau liquide à 100 °C.
func energie_interne_j() -> float:
	return _energie_j(eau_kg, vapeur_kg, temperature_k)


## Une paroi a bougé. Le gaz qui se détend fournit un travail p x dV, pris sur son énergie.
func changer_volume(nouveau_m3: float) -> void:
	var travail_j := pression_pa() * (nouveau_m3 - volume_m3)
	if travail_j == 0.0:
		return
	var energie_j := energie_interne_j() - travail_j
	volume_m3 = nouveau_m3
	_equilibrer(energie_j)


## Verse de l'eau dedans : les deux énergies s'additionnent.
func ajouter_eau(masse_kg: float, temperature_eau_k: float) -> void:
	if masse_kg <= 0.0:
		return
	# Un trop-plein brutal ne peut pas entrer : il déborde aussitôt.
	var place_kg := maxf(0.0, 0.5 * (1.0 + REMPLISSAGE_MAX) * volume_m3 * RHO_EAU_KG_M3 - eau_kg - vapeur_kg)
	var entree_kg := minf(masse_kg, place_kg)
	var energie_j := energie_interne_j() + entree_kg * C_EAU_J_KG_K * (temperature_eau_k - T_REF_K)
	eau_kg += entree_kg
	eau_ajoutee_kg += masse_kg
	eau_versee_kg += masse_kg - entree_kg
	_equilibrer(energie_j)


## Volume d'eau que le récipient peut garder. La gravité est donnée dans son repère.
## La surface de l'eau est perpendiculaire à la gravité et passe par le point le plus bas du bord.
func volume_garde_m3(gravite_m_s2: Vector3) -> float:
	var plein_m3 := REMPLISSAGE_MAX * volume_m3
	if gravite_m_s2.is_zero_approx():
		return plein_m3
	var aplomb := -gravite_m_s2.normalized().dot(AXE)
	if aplomb < 1e-6:
		return 0.0
	var pente := sqrt(maxf(0.0, 1.0 - aplomb * aplomb)) / aplomb
	var r := rayon_interieur_m
	var h := hauteur_interieure_m
	if 2.0 * r * pente <= h:
		return minf(plein_m3, PI * r * r * (h - r * pente))
	# L'eau ne couvre plus tout le fond : elle forme un coin, à partir de x0.
	var x0 := r - h / pente
	var demi_corde := sqrt(maxf(0.0, r * r - x0 * x0))
	var aire := r * r * acos(clampf(x0 / r, -1.0, 1.0)) - x0 * demi_corde
	return clampf((h - r * pente) * aire + pente * 2.0 / 3.0 * pow(demi_corde, 3.0), 0.0, plein_m3)


## Laisse couler l'eau en trop, et renvoie la masse versée.
## Débit d'un déversoir, plus une chute libre par l'ouverture quand le récipient est retourné.
## Simplification : hauteur d'eau au-dessus du bord = volume en trop / aire du fond.
func verser(duree_s: float, gravite_m_s2: Vector3) -> float:
	var trop_m3 := eau_kg / RHO_EAU_KG_M3 - volume_garde_m3(gravite_m_s2)
	if trop_m3 <= 0.0:
		return 0.0
	var g := gravite_m_s2.length()
	var aplomb := -gravite_m_s2.normalized().dot(AXE)
	var aire_m2 := PI * rayon_interieur_m * rayon_interieur_m
	var charge_m := trop_m3 / aire_m2
	# Droit, l'eau déborde sur tout le tour. Penché, elle passe par un bec large comme le rayon.
	var largeur_m := rayon_interieur_m * lerpf(TAU, 1.0, clampf((1.0 - aplomb) / 0.01, 0.0, 1.0))
	var debit_m3_s := DEVERSOIR * largeur_m * sqrt(2.0 * g) * pow(charge_m, 1.5) + trop_m3 / GOUTTES_S
	debit_m3_s += COEF_DEBIT * aire_m2 * sqrt(2.0 * g * charge_m) * maxf(0.0, -aplomb)
	var versee_kg := minf(eau_kg, minf(trop_m3, debit_m3_s * duree_s) * RHO_EAU_KG_M3)
	eau_kg -= versee_kg
	eau_versee_kg += versee_kg
	_equilibrer(energie_interne_j())
	return versee_kg


func avancer(duree_s: float) -> void:
	var nb := maxi(1, ceili(duree_s / SOUS_PAS_S - 1e-9))
	var dt_s := duree_s / nb
	var impulsion_n_s := 0.0
	var gaz_sorti_kg := 0.0
	for i in nb:
		_chauffer(dt_s)
		gaz_sorti_kg += _echanger_gaz(dt_s)
		impulsion_n_s += (pression_pa() - pression_ext_pa) * surface_m2 * dt_s
	force_couvercle_n = impulsion_n_s / duree_s
	debit_gaz_kg_s = gaz_sorti_kg / duree_s


func _chauffer(dt_s: float) -> void:
	var recue_j := puissance_w * dt_s
	energie_recue_j += recue_j
	var pertes_j := pertes_w_par_k * (temperature_paroi_k() - temperature_ext_k) * dt_s
	var vers_contenu_j := recue_j - pertes_j
	if capacite_metal_j_k > 0.0:
		vers_contenu_j = _flux_metal_w() * dt_s
		temperature_metal_k += (recue_j - pertes_j - vers_contenu_j) / capacite_metal_j_k
	var energie_j := energie_interne_j() + vers_contenu_j
	_equilibrer(energie_j + _renouveler_air(dt_s))


## Chaleur que le fond donne au contenu : convection, plus les bulles
## dès que le métal dépasse la température d'ébullition.
func _flux_metal_w() -> float:
	var ecart_k := temperature_metal_k - temperature_k
	var mouille := clampf(eau_kg / RHO_EAU_KG_M3 / surface_m2 / EPAISSEUR_MOUILLEE_M, 0.0, 1.0)
	var convection := lerpf(CONVECTION_GAZ_W_M2_K, CONVECTION_EAU_W_M2_K, mouille)
	puissance_bulles_w = 0.0
	if mouille > 0.0 and evaporation_active:
		var surchauffe_k := maxf(0.0, temperature_metal_k - temperature_ebullition_k(pression_pa()))
		puissance_bulles_w = mouille * surface_m2 * minf(FLUX_CRITIQUE_W_M2, EBULLITION_W_M2_K3 * pow(surchauffe_k, 3.0))
	return convection * surface_m2 * ecart_k + puissance_bulles_w


## Par une ouverture, du gaz humide s'en va et de l'air sec prend sa place :
## c'est ce qui fait fumer l'eau chaude. La vapeur des bulles, en sortant, repousse cet air.
## L'air qui entre se dilate et s'humidifie : il en entre moins qu'il ne sort de gaz.
## Renvoie l'énergie gagnée par le contenu.
func _renouveler_air(dt_s: float) -> float:
	var volume_gaz := _volume_gaz_m3()
	var gaz_kg := air_kg + vapeur_kg
	if gaz_kg <= 0.0:
		return 0.0
	var bulles_m3_s := (puissance_bulles_w / CHALEUR_LATENTE_100C_J_KG
			* R_VAPEUR_J_KG_K * temperature_k / pression_ext_pa)
	var sortie_m3 := maxf(0.0, vitesse_renouvellement_m_s * ouverture_m2 - bulles_m3_s) * dt_s
	var part := minf(FRACTION_GAZ_MAX, sortie_m3 / volume_gaz)
	var part_air := air_kg * R_AIR_J_KG_K / (air_kg * R_AIR_J_KG_K + vapeur_kg * R_VAPEUR_J_KG_K)
	var vapeur_sortie_kg := part * vapeur_kg
	var air_sorti_kg := part * air_kg
	var air_entre_kg := part * volume_gaz * part_air * pression_ext_pa / (R_AIR_J_KG_K * temperature_k)
	vapeur_kg -= vapeur_sortie_kg
	vapeur_echappee_kg += vapeur_sortie_kg
	air_kg += air_entre_kg - air_sorti_kg
	return (air_entre_kg * _enthalpie_air_j_kg(temperature_ext_k)
			- air_sorti_kg * _enthalpie_air_j_kg(temperature_k)
			- vapeur_sortie_kg * _enthalpie_vapeur_j_kg(temperature_k))


## Débit d'orifice : Cd x aire x racine(2 x rho x écart de pression), dans les deux sens.
## Simplification : formule incompressible, sans blocage sonique. Elle surestime le débit
## quand la pression intérieure dépasse environ deux atmosphères.
## Renvoie la masse de gaz sortie (négative si de l'air rentre).
func _echanger_gaz(dt_s: float) -> float:
	var ecart_pa := pression_pa() - pression_ext_pa
	if ouverture_m2 <= 0.0 or ecart_pa == 0.0:
		return 0.0
	var sens := signf(ecart_pa)
	var gaz_kg := air_kg + vapeur_kg
	var rho_kg_m3 := gaz_kg / _volume_gaz_m3()
	if sens < 0.0:
		rho_kg_m3 = pression_ext_pa / (R_AIR_J_KG_K * temperature_ext_k)

	# Le gaz réagit bien plus vite qu'un sous-pas. On mesure donc de combien la pression
	# change par kg échangé (eau qui s'évapore comprise), puis on résout exactement
	# d(écart)/dt = -k x racine(écart) : l'écart rejoint zéro sans jamais osciller.
	var eau_0 := eau_kg
	var vapeur_0 := vapeur_kg
	var air_0 := air_kg
	var echappee_0 := vapeur_echappee_kg
	var t_0 := temperature_k
	var essai_kg := 0.01 * gaz_kg
	_deplacer_gaz(sens * essai_kg)
	var pa_par_kg := sens * (ecart_pa - (pression_pa() - pression_ext_pa)) / essai_kg
	eau_kg = eau_0
	vapeur_kg = vapeur_0
	air_kg = air_0
	vapeur_echappee_kg = echappee_0
	temperature_k = t_0

	var masse_kg := FRACTION_GAZ_MAX * gaz_kg
	if pa_par_kg > 0.0:
		var k := pa_par_kg * COEF_DEBIT * ouverture_m2 * sqrt(2.0 * rho_kg_m3)
		var racine := maxf(0.0, sqrt(absf(ecart_pa)) - 0.5 * k * dt_s)
		masse_kg = minf(masse_kg, (absf(ecart_pa) - racine * racine) / pa_par_kg)
	_deplacer_gaz(sens * masse_kg)
	return sens * masse_kg


## Fait sortir (masse > 0) du mélange intérieur ou rentrer (masse < 0) de l'air extérieur.
## Le gaz emporte son enthalpie.
func _deplacer_gaz(masse_kg: float) -> void:
	var energie_j := energie_interne_j()
	if masse_kg > 0.0:
		var part_vapeur := vapeur_kg / (air_kg + vapeur_kg)
		var vapeur_sortie_kg := masse_kg * part_vapeur
		var air_sorti_kg := masse_kg - vapeur_sortie_kg
		energie_j -= vapeur_sortie_kg * _enthalpie_vapeur_j_kg(temperature_k)
		energie_j -= air_sorti_kg * _enthalpie_air_j_kg(temperature_k)
		vapeur_kg -= vapeur_sortie_kg
		vapeur_echappee_kg += vapeur_sortie_kg
		air_kg -= air_sorti_kg
	else:
		energie_j -= masse_kg * _enthalpie_air_j_kg(temperature_ext_k)
		air_kg -= masse_kg
	_equilibrer(energie_j)


## Trouve la température, et le partage eau / vapeur, qui correspondent à cette énergie.
## Newton, encadré par dichotomie : l'énergie croît toujours avec la température.
func _equilibrer(energie_j: float) -> void:
	var eau_totale_kg := eau_kg + vapeur_kg
	if eau_totale_kg + air_kg <= 0.0:
		return
	var bas_k := 1.0
	var haut_k := 1e7
	var t_k := temperature_k
	var volume_libre_m3 := volume_m3 - eau_totale_kg / RHO_EAU_KG_M3
	for i in 100:
		var vapeur := vapeur_kg
		var vapeur_par_k := 0.0
		if evaporation_active:
			# Même calcul que _vapeur_equilibre_kg, avec sa pente.
			vapeur = eau_totale_kg
			var antoine_k := 233.426 + maxf(t_k - T_ZERO_CELSIUS_K, -200.0)
			var rho := pression_saturante_pa(t_k) / (R_VAPEUR_J_KG_K * t_k)
			if rho < RHO_EAU_KG_M3:
				var reste := 1.0 - rho / RHO_EAU_KG_M3
				var saturee := rho * volume_libre_m3 / reste
				if saturee < eau_totale_kg:
					vapeur = saturee
					vapeur_par_k = saturee / reste * (1730.63 * LN_10 / (antoine_k * antoine_k) - 1.0 / t_k)
		var ecart_j := _energie_j(eau_totale_kg - vapeur, vapeur, t_k) - energie_j
		if ecart_j > 0.0:
			haut_k = t_k
		else:
			bas_k = t_k
		var evaporer_j_kg := (_enthalpie_vapeur_j_kg(t_k) - R_VAPEUR_J_KG_K * t_k
				- C_EAU_J_KG_K * (t_k - T_REF_K))
		var pente_j_k := ((eau_totale_kg - vapeur) * C_EAU_J_KG_K
				+ vapeur * (CP_VAPEUR_J_KG_K - R_VAPEUR_J_KG_K)
				+ air_kg * (CP_AIR_J_KG_K - R_AIR_J_KG_K)
				+ vapeur_par_k * evaporer_j_kg)
		var suivant_k := t_k - ecart_j / pente_j_k if pente_j_k > 0.0 else bas_k
		var fini := absf(suivant_k - t_k) < 1e-9 * t_k
		# Quand la dernière goutte s'évapore, la pente change d'un coup et la recherche peut
		# rebondir sans fin entre deux températures : après 10 essais, on coupe en deux une fois sur deux.
		if suivant_k < bas_k or suivant_k > haut_k or (i >= 10 and i % 2 == 0 and not fini):
			suivant_k = 0.5 * (bas_k + haut_k)
			fini = haut_k - bas_k < 1e-12 * t_k
		t_k = suivant_k
		if fini:
			break
	temperature_k = t_k
	if evaporation_active:
		vapeur_kg = _vapeur_equilibre_kg(eau_totale_kg, t_k)
		eau_kg = eau_totale_kg - vapeur_kg


func _energie_j(eau: float, vapeur: float, t_k: float) -> float:
	return (eau * C_EAU_J_KG_K * (t_k - T_REF_K)
			+ vapeur * (_enthalpie_vapeur_j_kg(t_k) - R_VAPEUR_J_KG_K * t_k)
			+ air_kg * (_enthalpie_air_j_kg(t_k) - R_AIR_J_KG_K * t_k))


## Vapeur nécessaire pour saturer le volume laissé libre par l'eau, limitée à l'eau disponible.
func _vapeur_equilibre_kg(eau_totale_kg: float, t_k: float) -> float:
	var rho_kg_m3 := pression_saturante_pa(t_k) / (R_VAPEUR_J_KG_K * t_k)
	if rho_kg_m3 >= RHO_EAU_KG_M3:
		return eau_totale_kg
	var vapeur := rho_kg_m3 * (volume_m3 - eau_totale_kg / RHO_EAU_KG_M3) / (1.0 - rho_kg_m3 / RHO_EAU_KG_M3)
	return minf(eau_totale_kg, vapeur)


func _enthalpie_vapeur_j_kg(t_k: float) -> float:
	return CHALEUR_LATENTE_100C_J_KG + CP_VAPEUR_J_KG_K * (t_k - T_REF_K)


func _enthalpie_air_j_kg(t_k: float) -> float:
	return CP_AIR_J_KG_K * (t_k - T_REF_K)


func _volume_gaz_m3() -> float:
	return volume_m3 - eau_kg / RHO_EAU_KG_M3
