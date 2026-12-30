extends RefCounted
## Machine à vapeur à simple effet : la vapeur pousse le piston d'un seul côté, l'air est de l'autre.
## Foyer, chaudière, tuyau, tiroir, cylindre, piston, bielle, manivelle, volant, treuil, poids.
##
## L'angle de la manivelle vaut 0 quand le piston est au fond, là où le volume est le plus petit.
## Il augmente dans le sens « avant ».
##
## Simplifications :
## - Le tuyau ne contient rien : il ne fait que gêner le passage.
## - Piston, bielle et tiroir n'ont pas de masse devant le volant. Le tiroir ne frotte pas.
## - Le tiroir suit exactement un cosinus : sa bielle est supposée très longue.
## - La chaleur des frottements part dans l'air.
## - Une paroi éclatée devient un trou fixe.

const Chambre := preload("res://sim/chambre.gd")
const Feu := preload("res://sim/feu.gd")

const SOUS_PAS_S := 1.0 / 960.0
const PAS_THERMIQUE := 2  # la chaleur avance un sous-pas sur deux, au rythme de recipient.gd

# Chaudière : 10 L, cylindre de cuivre brasé
const CHAUDIERE_RAYON_M := 0.1
const CHAUDIERE_LONGUEUR_M := 0.32
const CHAUDIERE_VOLUME_M3 := PI * CHAUDIERE_RAYON_M * CHAUDIERE_RAYON_M * CHAUDIERE_LONGUEUR_M
const CHAUDIERE_CHAUFFE_M2 := 0.06
const CHAUDIERE_METAL_J_K := 1500.0
const CHAUDIERE_PERTES_W_K := 3.0
const CHAUDIERE_PAROI_M := 0.0006
const EAU_DEPART_KG := 5.0
const T_DEPART_K := 393.15  # déjà chaude : 2 bar

const CYLINDRE_PAROI_M := 0.0004
const CYLINDRE_METAL_J_K := 400.0
const CYLINDRE_PERTES_W_K := 0.5
const VOLUME_MORT := 0.1  # part de la cylindrée qui reste, piston au fond

const TENUE_PA := 1.6e8  # rupture du joint brasé
const T_RAMOLLI_K := 473.15  # au-delà, le métal faiblit
const T_SANS_TENUE_K := 1073.15
const TROU_ECLATE_M2 := 0.004

# Passages de vapeur
const TUYAU_M2 := 1.8e-4  # 15 mm de diamètre
const EXCENTRIQUE_M := 0.03  # demi-course du tiroir
const RECOUVREMENT_M := 0.006  # le tiroir déborde de la lumière de chaque côté
const LUMIERE_PROFONDEUR_M := 0.012
const JEU_PISTON_M := 0.00002
const JOINT_TIENT_PA := 3.5e5  # surpression à partir de laquelle le joint du tuyau s'ouvre
const JOINT_SOUPLESSE_M2_PA := 2.0e-11

# Mécanique
const BIELLE_M := 0.5
const VOLANT_EPAISSEUR_M := 0.04
const RHO_ACIER_KG_M3 := 7800.0
const TAMBOUR_M := 0.03
const REDUCTION := 12.0  # tours de volant pour un tour de treuil
const CORDE_M_PAR_RAD := TAMBOUR_M / REDUCTION
const ALLONGEMENT_CORDE_M := 0.003  # sous le poids, avant qu'il quitte le sol
const HAUTEUR_MAX_M := 0.9
const BUTEE_N_M := 3.0e5
const FROTTEMENT_PALIER_NM := 0.3
const FROTTEMENT_VISQUEUX_NM_S := 0.02
const FROTTEMENT_SEGMENTS_N_M := 400.0  # par mètre de diamètre
const FROTTEMENT_CHARGE := 0.02
const FROTTEMENT_REDUCTEUR := 0.15  # part du couple du treuil perdue dans les engrenages
const FORCE_MAIN_N := 150.0
const RAIDEUR_MAIN_NM_S := 30.0

const DIAMETRE_MIN_M := 0.04
const DIAMETRE_MAX_M := 0.2
const COURSE_MIN_M := 0.06
const COURSE_MAX_M := 0.3
const VOLANT_MIN_M := 0.1
const VOLANT_MAX_M := 0.42
const POIDS_MIN_KG := 10.0
const POIDS_MAX_KG := 2000.0
const FEU_MAX := 10.0

# Réglages. Le cylindre, le volant et le poids passent par regler_*().
var diametre_m := 0.1
var course_m := 0.16
var rayon_volant_m := 0.3
var poids_kg := 150.0
var calage_rad := 1.15  ## Angle de manivelle où l'admission est le plus ouverte.
var feu := 4.0  ## Taille du foyer : 1 donne autant que le brûleur de sim/feu.gd.
var gravite_m_s2 := 9.81

# État
var chaudiere: Chambre
var cylindre: Chambre
var angle_rad := 0.0
var vitesse_rad_s := 0.0
var corde_m := 0.0  ## Enroulée depuis que le poids est au sol. Négative : enroulée dans l'autre sens.
var chaudiere_eclatee := false
var cylindre_eclate := false

# La main sur le volant
var main_active := false
var main_vitesse_rad_s := 0.0

# Bilan depuis la remise à zéro
var pertes_j := 0.0
var gaz_sorti_j := 0.0
var travail_piston_j := 0.0  ## Reçu par la manivelle, poussée de l'air extérieur déduite.
var travail_atmosphere_j := 0.0  ## Pris par l'air extérieur que le piston repousse.
var travail_main_j := 0.0  ## Y compris ce que coûte un réglage en marche.
var frottement_j := 0.0
var eau_sortie_kg := 0.0

# Débits du dernier appel à avancer(), vers l'extérieur
var debit_admission_kg_s := 0.0
var debit_echappement_kg_s := 0.0
var debit_fuite_joint_kg_s := 0.0
var debit_fuite_piston_kg_s := 0.0
var debit_trou_kg_s := 0.0
var surpression_echappement_pa := 0.0  ## Moyenne pendant que l'échappement souffle.

var _compte := 0


func _init(temperature_depart_k := T_DEPART_K) -> void:
	remettre_a_zero(temperature_depart_k)


## L'état repart de zéro, les réglages restent.
func remettre_a_zero(temperature_depart_k := T_DEPART_K) -> void:
	chaudiere = Chambre.new(CHAUDIERE_VOLUME_M3, CHAUDIERE_CHAUFFE_M2, EAU_DEPART_KG, temperature_depart_k)
	chaudiere.capacite_metal_j_k = CHAUDIERE_METAL_J_K
	chaudiere.pertes_w_par_k = CHAUDIERE_PERTES_W_K
	angle_rad = 0.6
	vitesse_rad_s = 0.0
	corde_m = 0.0
	cylindre = Chambre.new(volume_m3(angle_rad), PI * diametre_m * course_m, 0.0, temperature_depart_k)
	cylindre.brume = true
	cylindre.capacite_metal_j_k = CYLINDRE_METAL_J_K
	cylindre.pertes_w_par_k = CYLINDRE_PERTES_W_K
	chaudiere_eclatee = false
	cylindre_eclate = false
	main_active = false
	pertes_j = 0.0
	gaz_sorti_j = 0.0
	travail_piston_j = 0.0
	travail_atmosphere_j = 0.0
	travail_main_j = 0.0
	frottement_j = 0.0
	eau_sortie_kg = 0.0
	_compte = 0


func aire_piston_m2() -> float:
	return PI * diametre_m * diametre_m / 4.0


## Distance du piston à son point le plus au fond.
func position_piston_m(angle: float) -> float:
	var r := 0.5 * course_m
	var s := r * sin(angle)
	return r * (1.0 - cos(angle)) + BIELLE_M - sqrt(BIELLE_M * BIELLE_M - s * s)


## Avance du piston par radian de manivelle. C'est aussi le bras de levier de la bielle.
func levier_m(angle: float) -> float:
	var r := 0.5 * course_m
	var s := r * sin(angle)
	return s + s * r * cos(angle) / sqrt(BIELLE_M * BIELLE_M - s * s)


func volume_m3(angle: float) -> float:
	return aire_piston_m2() * (VOLUME_MORT * course_m + position_piston_m(angle))


func inertie_kg_m2() -> float:
	var masse_kg := RHO_ACIER_KG_M3 * PI * rayon_volant_m * rayon_volant_m * VOLANT_EPAISSEUR_M
	return 0.5 * masse_kg * rayon_volant_m * rayon_volant_m + poids_kg * CORDE_M_PAR_RAD * CORDE_M_PAR_RAD


## Déplacement du tiroir. Positif : il découvre l'admission. Négatif : l'échappement.
func tiroir_m() -> float:
	return EXCENTRIQUE_M * cos(angle_rad - calage_rad)


func admission_m2() -> float:
	return LUMIERE_PROFONDEUR_M * maxf(0.0, tiroir_m() - RECOUVREMENT_M)


func echappement_m2() -> float:
	return LUMIERE_PROFONDEUR_M * maxf(0.0, -tiroir_m() - RECOUVREMENT_M)


func fuite_joint_m2() -> float:
	return JOINT_SOUPLESSE_M2_PA * maxf(0.0, surpression_chaudiere_pa() - JOINT_TIENT_PA)


func surpression_chaudiere_pa() -> float:
	return chaudiere.pression_pa() - Chambre.PRESSION_ATM_PA


func surpression_cylindre_pa() -> float:
	return cylindre.pression_pa() - Chambre.PRESSION_ATM_PA


## Un tube sous pression casse quand pression x rayon / épaisseur dépasse ce que tient le métal.
static func tenue_pa(rayon_m: float, paroi_m: float, temperature_k: float) -> float:
	var force := clampf((T_SANS_TENUE_K - temperature_k) / (T_SANS_TENUE_K - T_RAMOLLI_K), 0.0, 1.0)
	return TENUE_PA * force * paroi_m / rayon_m


func tenue_chaudiere_pa() -> float:
	return tenue_pa(CHAUDIERE_RAYON_M, CHAUDIERE_PAROI_M, chaudiere.temperature_metal_k)


func tenue_cylindre_pa() -> float:
	return tenue_pa(0.5 * diametre_m, CYLINDRE_PAROI_M, cylindre.temperature_metal_k)


func hauteur_poids_m() -> float:
	return maxf(0.0, absf(corde_m) - ALLONGEMENT_CORDE_M)


func energie_cinetique_j() -> float:
	return 0.5 * inertie_kg_m2() * vitesse_rad_s * vitesse_rad_s


## Énergie du poids soulevé, de la corde tendue et de la butée.
func energie_treuil_j() -> float:
	var tire_m := absf(corde_m)
	var poids_n := poids_kg * gravite_m_s2
	var trop_m := maxf(0.0, tire_m - HAUTEUR_MAX_M)
	var tendue_m := minf(tire_m, ALLONGEMENT_CORDE_M)
	return (poids_n * (0.5 * tendue_m * tendue_m / ALLONGEMENT_CORDE_M + tire_m - tendue_m)
			+ 0.5 * BUTEE_N_M * trop_m * trop_m)


## Tout ce qui est stocké dans la machine.
func energie_j() -> float:
	return chaudiere.energie_totale_j() + cylindre.energie_totale_j() + energie_cinetique_j() + energie_treuil_j()


## Tout ce qui est entré, moins tout ce qui est sorti. Doit suivre energie_j().
func energie_entree_j() -> float:
	return chaudiere.energie_recue_j + travail_main_j - pertes_j - gaz_sorti_j - travail_atmosphere_j - frottement_j


## Eau et vapeur, dedans et parties.
func eau_totale_kg() -> float:
	return chaudiere.eau_kg + chaudiere.vapeur_kg + cylindre.eau_kg + cylindre.vapeur_kg + eau_sortie_kg


## Régler en marche demande un effort : la main paie la différence d'énergie.
func regler_cylindre(nouveau_diametre_m: float, nouvelle_course_m: float) -> void:
	var avant_j := energie_j()
	var volume_avant_m3 := cylindre.volume_m3
	diametre_m = clampf(nouveau_diametre_m, DIAMETRE_MIN_M, DIAMETRE_MAX_M)
	course_m = clampf(nouvelle_course_m, COURSE_MIN_M, COURSE_MAX_M)
	cylindre.surface_m2 = PI * diametre_m * course_m
	var volume := volume_m3(angle_rad)
	cylindre.changer_volume(volume)
	var pousse_j := Chambre.PRESSION_ATM_PA * (volume - volume_avant_m3)
	travail_atmosphere_j += pousse_j
	travail_main_j += energie_j() - avant_j + pousse_j


func regler_volant(nouveau_rayon_m: float) -> void:
	var avant_j := energie_j()
	var cinetique_j := energie_cinetique_j()
	rayon_volant_m = clampf(nouveau_rayon_m, VOLANT_MIN_M, VOLANT_MAX_M)
	# Même énergie : un volant qu'on agrandit ralentit.
	vitesse_rad_s = signf(vitesse_rad_s) * sqrt(2.0 * cinetique_j / inertie_kg_m2())
	travail_main_j += energie_j() - avant_j


func regler_poids(nouveau_poids_kg: float) -> void:
	var avant_j := energie_j()
	poids_kg = clampf(nouveau_poids_kg, POIDS_MIN_KG, POIDS_MAX_KG)
	travail_main_j += energie_j() - avant_j


func avancer(duree_s: float) -> void:
	debit_admission_kg_s = 0.0
	debit_echappement_kg_s = 0.0
	debit_fuite_joint_kg_s = 0.0
	debit_fuite_piston_kg_s = 0.0
	debit_trou_kg_s = 0.0
	surpression_echappement_pa = 0.0
	var nb := maxi(1, ceili(duree_s / SOUS_PAS_S - 1e-9))
	var dt_s := duree_s / nb
	for i in nb:
		if _compte % PAS_THERMIQUE == 0:
			_chauffer(dt_s * PAS_THERMIQUE)
		_compte += 1
		_couler(dt_s, duree_s)
		_tourner(dt_s)
		if surpression_chaudiere_pa() > tenue_chaudiere_pa():
			chaudiere_eclatee = true
		if surpression_cylindre_pa() > tenue_cylindre_pa():
			cylindre_eclate = true
	if debit_echappement_kg_s > 0.0:
		surpression_echappement_pa /= debit_echappement_kg_s


func _chauffer(dt_s: float) -> void:
	chaudiere.puissance_w = feu * Feu.puissance_w(chaudiere.temperature_paroi_k())
	for chambre: Chambre in [chaudiere, cylindre]:
		pertes_j += chambre.pertes_w_par_k * (chambre.temperature_paroi_k() - chambre.temperature_ext_k) * dt_s
		chambre.avancer(dt_s)


func _couler(dt_s: float, duree_s: float) -> void:
	var admission := admission_m2()
	if admission > 0.0:
		# Deux passages à la suite, le tuyau puis la lumière : le plus petit commande.
		var aire := 1.0 / sqrt(1.0 / (admission * admission) + 1.0 / (TUYAU_M2 * TUYAU_M2))
		debit_admission_kg_s += chaudiere.echanger(cylindre, aire, dt_s)[0] / duree_s
	var avant_pa := surpression_cylindre_pa()
	var souffle := _vers_dehors(cylindre, echappement_m2(), dt_s) / duree_s
	debit_echappement_kg_s += souffle
	surpression_echappement_pa += maxf(0.0, avant_pa * souffle)
	debit_fuite_joint_kg_s += _vers_dehors(chaudiere, fuite_joint_m2(), dt_s) / duree_s
	debit_fuite_piston_kg_s += _vers_dehors(cylindre, PI * diametre_m * JEU_PISTON_M, dt_s) / duree_s
	if chaudiere_eclatee:
		debit_trou_kg_s += _vers_dehors(chaudiere, TROU_ECLATE_M2, dt_s) / duree_s
	if cylindre_eclate:
		debit_trou_kg_s += _vers_dehors(cylindre, TROU_ECLATE_M2, dt_s) / duree_s


func _vers_dehors(chambre: Chambre, aire_m2: float, dt_s: float) -> float:
	var eau_avant_kg := chambre.eau_kg + chambre.vapeur_kg
	var sorti := chambre.echanger(null, aire_m2, dt_s)
	gaz_sorti_j += sorti[1]
	eau_sortie_kg += eau_avant_kg - chambre.eau_kg - chambre.vapeur_kg
	return sorti[0]


## La pression pousse le piston, la bielle en fait un couple, le volant l'intègre.
## Ce que le gaz perd est exactement ce que la manivelle et l'air extérieur reçoivent.
func _tourner(dt_s: float) -> void:
	# Tout est pris au milieu du pas : sinon un ressort de gaz gagnerait un peu à chaque rebond.
	var angle_milieu := angle_rad + 0.5 * vitesse_rad_s * dt_s
	var gaz_m3 := cylindre.volume_m3 - cylindre.eau_kg / Chambre.RHO_EAU_KG_M3
	var dilate := gaz_m3 / maxf(0.1 * gaz_m3, gaz_m3 + volume_m3(angle_milieu) - cylindre.volume_m3)
	var pression := cylindre.pression_pa() * pow(dilate, cylindre.indice_detente())
	var levier := levier_m(angle_milieu)
	var couple_gaz := pression * aire_piston_m2() * levier
	var couple_air := -Chambre.PRESSION_ATM_PA * aire_piston_m2() * levier

	var enroulee_m := corde_m + 0.5 * vitesse_rad_s * dt_s * CORDE_M_PAR_RAD
	var tire_m := absf(enroulee_m)
	var tension_n := poids_kg * gravite_m_s2 * minf(1.0, tire_m / ALLONGEMENT_CORDE_M)
	tension_n += BUTEE_N_M * maxf(0.0, tire_m - HAUTEUR_MAX_M)
	var couple_treuil := -signf(enroulee_m) * tension_n * CORDE_M_PAR_RAD

	var couple_main := 0.0
	if main_active:
		var limite := FORCE_MAIN_N * rayon_volant_m
		couple_main = clampf(RAIDEUR_MAIN_NM_S * (main_vitesse_rad_s - vitesse_rad_s), -limite, limite)

	var inertie := inertie_kg_m2()
	var libre := vitesse_rad_s + (couple_gaz + couple_air + couple_treuil + couple_main) * dt_s / inertie
	var frein := (FROTTEMENT_PALIER_NM + FROTTEMENT_VISQUEUX_NM_S * absf(vitesse_rad_s)
			+ FROTTEMENT_SEGMENTS_N_M * diametre_m * absf(levier)
			+ FROTTEMENT_CHARGE * absf(couple_gaz + couple_air) + FROTTEMENT_REDUCTEUR * absf(couple_treuil))
	var suivante := move_toward(libre, 0.0, frein * dt_s / inertie)
	var tour := 0.5 * (vitesse_rad_s + suivante) * dt_s

	frottement_j += (libre - suivante) * inertie / dt_s * tour
	travail_main_j += couple_main * tour
	travail_piston_j += (couple_gaz + couple_air) * tour
	travail_atmosphere_j -= couple_air * tour
	vitesse_rad_s = suivante
	angle_rad += tour
	corde_m += tour * CORDE_M_PAR_RAD
	cylindre.detendre(volume_m3(angle_rad), couple_gaz * tour)
