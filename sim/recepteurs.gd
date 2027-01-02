extends RefCounted
## Ce qu'un jet, un axe ou un tuyau peut faire marcher : roue à pales, lampe, marteau, sifflet.
## Chaque loi est séparée de la machine. Calculs à la main dans taches/07-monde-bleu-facile.md.

const Chambre := preload("res://sim/chambre.gd")

# --- Roue à pales ---
const BUSE_VAPEUR_M2 := 3.0e-5  # 6 mm de diamètre
const BUSE_EAU_M2 := 3.0e-4  # 2 cm
const TOLE_M := 0.0045  # le disque et ses pales, étalés sur tout le rond
const RHO_VAPEUR_AIR_LIBRE := 0.6  # kg/m³

# --- Lampe : une petite dynamo et son ampoule ---
const DYNAMO_V_S_PAR_TOUR := 0.003
const FILAMENT_OHM := 6.0
const FIL_OHM_PAR_TOUR := 0.005
const FILAMENT_J_K := 0.01
const FILAMENT_M2 := 2.3e-5
const EMISSIVITE := 0.35
const STEFAN := 5.67e-8
const T_AMBIANTE_K := 293.15
const T_GRILLE_K := 3400.0

# --- Marteau : une came à deux dents le lève et le lâche ---
const CAME_PAS_RAD := PI
const CAME_LEVE_RAD := 1.6
const CAME_RAYON_M := 0.075
const MARTEAU_HAUT_M := CAME_LEVE_RAD * CAME_RAYON_M

# --- Sifflet ---
const SIFFLET_M2 := 1.5e-5
const SON_VAPEUR_M_S := 473.0  # racine(1,3 x 461,5 x 373)


## Vitesse d'un jet de vapeur à la sortie de la buse.
## Au mieux celle d'une détente sans perte. Si un robinet l'étrangle avant, le débit la limite.
## Simplification : la vapeur part à la température où l'eau bout sous cette pression.
static func jet_vapeur_m_s(surpression_pa: float, debit_kg_s: float, air_pa := Chambre.PRESSION_ATM_PA) -> float:
	if surpression_pa <= 0.0 or debit_kg_s <= 0.0:
		return 0.0
	var p := air_pa + surpression_pa
	var k := (Chambre.GAMMA - 1.0) / Chambre.GAMMA
	var t := Chambre.temperature_ebullition_k(p)
	var libre := sqrt(2.0 / k * Chambre.R_VAPEUR_J_KG_K * t * (1.0 - pow(air_pa / p, k)))
	return minf(libre, debit_kg_s / (RHO_VAPEUR_AIR_LIBRE * Chambre.COEF_DEBIT * BUSE_VAPEUR_M2))


## Une eau qui tombe de cette hauteur, sans perte.
static func jet_eau_m_s(hauteur_m: float, gravite_m_s2: float) -> float:
	return sqrt(2.0 * gravite_m_s2 * maxf(0.0, hauteur_m))


## Des pales plates arrêtent le jet : il repart à leur vitesse. Elles prennent au mieux la moitié de son énergie.
## Plus rapides que le jet, elles ne reçoivent rien.
static func force_jet_n(debit_kg_s: float, jet_m_s: float, pale_m_s: float) -> float:
	return debit_kg_s * maxf(0.0, jet_m_s - pale_m_s)


## Couple d'une dynamo par rad/s : elle freine d'autant plus qu'elle tourne vite.
static func frein_dynamo_nm_s(tours: float) -> float:
	var k := DYNAMO_V_S_PAR_TOUR * tours
	return k * k / (FILAMENT_OHM + FIL_OHM_PAR_TOUR * tours)


## La part de la puissance qui arrive au filament. Le reste chauffe la bobine.
static func part_filament(tours: float) -> float:
	return FILAMENT_OHM / (FILAMENT_OHM + FIL_OHM_PAR_TOUR * tours)


static func rayonnement_w(temperature_k: float) -> float:
	return EMISSIVITE * STEFAN * FILAMENT_M2 * (pow(temperature_k, 4.0) - pow(T_AMBIANTE_K, 4.0))


## Un tuyau bouché d'un côté sonne sur un quart d'onde.
static func sifflet_hz(longueur_m: float) -> float:
	return SON_VAPEUR_M_S / (4.0 * longueur_m)


static func marteau_neuf(masse_kg: float) -> Dictionary:
	return {"masse_kg": masse_kg, "prise": 0, "butee_m": 0.0, "coup_j": 0.0, "dernier_j": 0.0, "hauteur_m": 0.0, "chute_m_s": 0.0, "coups": 0, "choc_m_s": 0.0, "retenue_nm": 0.0}


## Ce qui l'arrête avant le bout de sa course : il ne peut pas descendre plus bas. Ce qui le touche le soulève sans effort.
static func buter_marteau(m: Dictionary, butee_m: float) -> void:
	m.butee_m = clampf(butee_m, 0.0, MARTEAU_HAUT_M)


static func energie_marteau_j(m: Dictionary, gravite_m_s2: float) -> float:
	return m.masse_kg * (gravite_m_s2 * m.hauteur_m + 0.5 * m.chute_m_s * m.chute_m_s)


## Le couple que le marteau oppose à la came qui le lève. Positif : contre le sens positif.
static func retenue_marteau_nm(m: Dictionary, gravite_m_s2: float) -> float:
	return m.prise * m.masse_kg * gravite_m_s2 * CAME_RAYON_M


## L'axe a tourné. angle_rad est sa position d'avant, travail_j ce qu'il a donné pour lever le marteau.
## Renvoie l'énergie perdue dans un choc.
## Simplifications : le marteau quitte la dent sans élan, et une dent qui arrive pendant qu'il tombe le rate.
## Il retient la came mais ne la pousse jamais : s'il redescend avec elle, cette énergie est perdue.
static func avancer_marteau(m: Dictionary, angle_rad: float, tour_rad: float, travail_j: float, dt_s: float, gravite_m_s2: float) -> float:
	m.choc_m_s = 0.0
	m.coup_j = 0.0
	if m.prise != 0:
		m.hauteur_m += travail_j / (m.masse_kg * gravite_m_s2)
		if m.hauteur_m >= MARTEAU_HAUT_M:
			m.prise = 0
		if tour_rad * m.prise >= 0.0:
			return 0.0
		var descente_m := minf(maxf(0.0, m.hauteur_m - m.butee_m), absf(tour_rad) * CAME_RAYON_M)
		m.hauteur_m -= descente_m
		if m.hauteur_m <= m.butee_m:
			m.prise = 0
		return m.masse_kg * gravite_m_s2 * descente_m
	if m.hauteur_m > m.butee_m:
		var energie := energie_marteau_j(m, gravite_m_s2)
		m.hauteur_m -= m.chute_m_s * dt_s + 0.5 * gravite_m_s2 * dt_s * dt_s
		m.chute_m_s += gravite_m_s2 * dt_s
		if m.hauteur_m > m.butee_m:
			return 0.0
		m.choc_m_s = m.chute_m_s
		m.hauteur_m = m.butee_m
		m.chute_m_s = 0.0
		m.coups += 1
		m.coup_j = energie - energie_marteau_j(m, gravite_m_s2)
		m.dernier_j = m.coup_j
		return m.coup_j
	# Une dent passe-t-elle sous le marteau, dans un sens ou dans l'autre ?
	var ici := wrapf(angle_rad, -0.5 * CAME_PAS_RAD, 0.5 * CAME_PAS_RAD)
	# Retenu plus haut, il est touché plus tard.
	var bord: float = 0.5 * CAME_LEVE_RAD - m.butee_m / CAME_RAYON_M
	if ici < -bord and ici + tour_rad >= -bord:
		m.prise = 1
	elif ici > bord and ici + tour_rad <= bord:
		m.prise = -1
	return 0.0
