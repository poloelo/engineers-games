extends RefCounted
## Ce qui règle un mouvement : embrayage, frein, ressort, cliquet, balancier, régulateur à boules, sirène.
## Chaque loi est séparée de la machine. Calculs à la main dans taches/08-mecanismes-et-electricite.md.

const FREIN_NM := 40.0  # mâchoires serrées à fond
const EMBRAYAGE_NM := 10.0  # disques serrés à fond
const TIENT_NM := 1.0e4  ## Une dent d'acier en butée. Simplification : elle ne casse jamais.

# --- Ressort : une lame d'acier en spirale, un bout sur l'axe, l'autre au bâti ---
const RESSORT_TOURS := 6.0  # au-delà, les spires se touchent
const SPIRES_RAIDES := 20.0  # elles sont alors tant de fois plus raides

# --- Balancier : une ancre laisse passer la roue d'un demi-cran à chaque passage en bas ---
const ECHAPPEMENT_DENTS := 30
const CRAN_RAD := PI / ECHAPPEMENT_DENTS
const BALANCIER_KG := 3.0
const BALANCIER_QUALITE := 50.0  # il perd 2 pi / 50 de son énergie à chaque aller-retour
const BALANCIER_POSE_RAD := 0.15  # posé écarté : il se balance tout de suite
const BALANCIER_MIN_RAD := 0.04  # plus petit, l'ancre ne se lève plus
const BALANCIER_BUTEE_RAD := 0.6
const BALANCIER_REBOND := 0.3
const ANCRE_NM_S := 0.2  # la dent pousse l'ancre d'autant plus fort qu'elle va vite

# --- Régulateur : deux boules que la vitesse écarte ---
const BOULE_KG := 0.5
const BRAS_M := 0.1
const COS_OUVERT := 0.95  # les boules commencent à fermer le robinet
const COS_FERME := 0.75
const REGULATEUR_S := 0.15  # le temps que le levier suive

# --- Sirène ---
const SIRENE_M2 := 2.0e-5


## Énergie d'un ressort tordu de cet angle.
static func energie_ressort_j(raideur_nm_rad: float, tordu_rad: float) -> float:
	var trop := maxf(0.0, absf(tordu_rad) - RESSORT_TOURS * TAU)
	return 0.5 * raideur_nm_rad * (tordu_rad * tordu_rad + SPIRES_RAIDES * trop * trop)


static func balancier_neuf(longueur_m: float, ecart_rad := BALANCIER_POSE_RAD) -> Dictionary:
	return {"longueur_m": longueur_m, "angle_rad": ecart_rad, "vitesse_rad_s": 0.0, "reste_rad": 0.0, "reste_j": 0.0, "tics": 0}


static func energie_balancier_j(b: Dictionary, gravite_m_s2: float) -> float:
	var l: float = b.longueur_m
	return BALANCIER_KG * l * (gravite_m_s2 * (1.0 - cos(b.angle_rad)) + 0.5 * l * b.vitesse_rad_s * b.vitesse_rad_s)


## Jusqu'où il montera, d'après son énergie.
static func amplitude_rad(b: Dictionary, gravite_m_s2: float) -> float:
	return acos(clampf(1.0 - energie_balancier_j(b, gravite_m_s2) / maxf(1e-9, BALANCIER_KG * b.longueur_m * gravite_m_s2), -1.0, 1.0))


## La roue a tourné de tour_rad et donné travail_j à l'ancre. Renvoie ce que l'air, le pivot et les butées ont pris.
## Simplification : toute sa masse est au bout, et la dent le pousse toujours dans le sens où il va.
static func avancer_balancier(b: Dictionary, tour_rad: float, travail_j: float, dt_s: float, gravite_m_s2: float) -> float:
	var l: float = b.longueur_m
	var inertie := BALANCIER_KG * l * l
	var propre := sqrt(gravite_m_s2 / l)
	var avant_rad: float = b.angle_rad
	var perdu: float = inertie * propre / BALANCIER_QUALITE * b.vitesse_rad_s * b.vitesse_rad_s * dt_s
	var voulue: float = energie_balancier_j(b, gravite_m_s2) + travail_j - perdu + b.reste_j
	# Le pas suit la courbe, puis la vitesse est ajustée pour que l'énergie tombe juste.
	var acceleration := -gravite_m_s2 / l * sin(avant_rad)
	b.angle_rad += b.vitesse_rad_s * dt_s + 0.5 * acceleration * dt_s * dt_s
	b.vitesse_rad_s += 0.5 * (acceleration - gravite_m_s2 / l * sin(b.angle_rad)) * dt_s
	var elan_j := voulue - BALANCIER_KG * gravite_m_s2 * l * (1.0 - cos(b.angle_rad))
	if elan_j > 0.0:
		b.vitesse_rad_s = (-1.0 if b.vitesse_rad_s < 0.0 else 1.0) * sqrt(2.0 * elan_j / inertie)
	b.reste_j = voulue - energie_balancier_j(b, gravite_m_s2)
	if absf(b.angle_rad) > BALANCIER_BUTEE_RAD and b.angle_rad * b.vitesse_rad_s > 0.0:
		var choc := energie_balancier_j(b, gravite_m_s2)
		b.angle_rad = signf(b.angle_rad) * BALANCIER_BUTEE_RAD
		b.vitesse_rad_s *= -BALANCIER_REBOND
		perdu += choc - energie_balancier_j(b, gravite_m_s2)
	b.reste_rad -= absf(tour_rad)
	if avant_rad * b.angle_rad <= 0.0 and avant_rad != b.angle_rad and absf(b.vitesse_rad_s) > BALANCIER_MIN_RAD * propre:
		# Il passe en bas : la dent est libre. Si elle a dépassé son cran, le suivant est plus court.
		b.reste_rad = minf(b.reste_rad, 0.0) + CRAN_RAD
		b.tics += 1
	return perdu


## Cosinus de l'angle des bras. Le poids du manchon s'ajoute à celui des boules (régulateur de Porter).
static func cos_boules(vitesse_rad_s: float, contrepoids_kg: float, gravite_m_s2: float) -> float:
	var w2 := maxf(1e-9, vitesse_rad_s * vitesse_rad_s)
	return minf(1.0, gravite_m_s2 * (1.0 + contrepoids_kg / BOULE_KG) / (w2 * BRAS_M))


## Ce que les boules ferment du robinet : 0 rien, 1 tout. Le manchon monte avec le cosinus.
static func fermeture(cos_bras: float) -> float:
	return clampf((COS_OUVERT - cos_bras) / (COS_OUVERT - COS_FERME), 0.0, 1.0)


## Chaque trou qui passe devant le jet fait un souffle.
static func sirene_hz(trous: float, vitesse_rad_s: float) -> float:
	return trous * absf(vitesse_rad_s) / TAU
