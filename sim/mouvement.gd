extends RefCounted
## Ce qui règle un mouvement : embrayage, frein, ressort, cliquet, balancier, régulateur à boules, sirène.
## Chaque loi est séparée de la machine. Calculs à la main dans taches/08-mecanismes-et-electricite.md.

const FREIN_NM := 40.0  # mâchoires serrées à fond
const EMBRAYAGE_NM := 10.0  # disques serrés à fond
const TIENT_NM := 1.0e4  ## Une dent d'acier en butée. Simplification : elle ne casse jamais.

# --- Ressort : une lame d'acier en spirale, un bout sur l'axe, l'autre au bâti ---
const RESSORT_TOURS := 6.0  # au-delà, les spires se touchent
const SPIRES_RAIDES := 20.0  # elles sont alors tant de fois plus raides

const RESSORT_J_KG := 146.0  # ce que l'acier à ressort garde avant de se tordre pour de bon : sigma² / (6 E rho), à 1200 MPa
const RESSORT_LARGE_M := 0.04
const RESSORT_PLEIN := 0.5  # de l'air reste entre les spires

# --- Cliquet ---
const CLIQUET_DENTS := 24

# --- Balancier : il pend à une ancre, posée au-dessus d'une roue dentée ---
const ECHAPPEMENT_DENTS := 30
const ECHAPPEMENT_M := 0.06  ## Rayon de la roue.
const PIVOT_M := ECHAPPEMENT_M * sqrt(2.0)  ## Du centre de la roue à l'ancre. Ses becs tiennent 7 dents et demie, un quart de tour.
const CRAN_RAD := PI / ECHAPPEMENT_DENTS
const CHUTE_RAD := 0.2 * CRAN_RAD  # la dent quitte un bec, et une autre tombe sur l'autre bec
const GLISSE_RAD := CRAN_RAD - CHUTE_RAD  # elle glisse sur le bout du bec, et pousse l'ancre
const LEVEE_RAD := 0.0175  # de part et d'autre du bas : là, la dent pousse. Plus loin, le bec l'arrête
const ANCRE_RAPPORT := GLISSE_RAD / (2.0 * LEVEE_RAD)
const ANCRE_FROTTE := 0.1  # acier huilé
const ANCRE_RENDEMENT := 0.77  # de ce frottement sur la pente du bec
const ANCRE_SERRE := 0.1  # part de l'écart rattrapée à chaque pas quand la dent entre dans le bec
const BALANCIER_KG := 3.0
const BALANCIER_QUALITE := 50.0  # l'air et la suspension prennent 2 pi / 50 de son énergie à chaque aller-retour
const PIVOT_NM := 0.0088  # 3 kg sur un pivot de 2 mm de rayon, frottement 0,15
const BALANCIER_POSE_RAD := 0.15  # posé écarté : il se balance tout de suite
const BALANCIER_BUTEE_RAD := 0.6
const BALANCIER_REBOND := 0.3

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


## Le poids d'acier qu'il faut pour six tours de cette raideur, et la spirale qu'il fait.
static func masse_ressort_kg(raideur_nm_rad: float) -> float:
	return energie_ressort_j(raideur_nm_rad, RESSORT_TOURS * TAU) / RESSORT_J_KG


static func rayon_ressort_m(raideur_nm_rad: float) -> float:
	return sqrt(masse_ressort_kg(raideur_nm_rad) / (7850.0 * PI * RESSORT_LARGE_M * RESSORT_PLEIN))


## Le cliquet : de combien la roue peut encore revenir avant qu'une dent bute contre le doigt.
static func jeu_cliquet_rad(jeu_rad: float, tour_rad: float) -> float:
	return fposmod(jeu_rad + tour_rad, TAU / CLIQUET_DENTS) if tour_rad > 0.0 else maxf(0.0, jeu_rad + tour_rad)


## vers : le côté où il doit aller pour lâcher la dent. avance_rad : ce que la roue a fait depuis la dernière.
## sens : celui où la roue pousse. frein_nm : ce que la dent posée et le pivot lui opposent.
static func balancier_neuf(longueur_m: float, ecart_rad := BALANCIER_POSE_RAD) -> Dictionary:
	return {"longueur_m": longueur_m, "angle_rad": ecart_rad, "vitesse_rad_s": 0.0, "vers": -1.0, "avance_rad": 0.0, "sens": 1.0,
			"frein_nm": PIVOT_NM, "reste_j": 0.0, "tics": 0}


static func energie_balancier_j(b: Dictionary, gravite_m_s2: float) -> float:
	var l: float = b.longueur_m
	return BALANCIER_KG * l * (gravite_m_s2 * (1.0 - cos(b.angle_rad)) + 0.5 * l * b.vitesse_rad_s * b.vitesse_rad_s)


## Jusqu'où il montera, d'après son énergie.
static func amplitude_rad(b: Dictionary, gravite_m_s2: float) -> float:
	return acos(clampf(1.0 - energie_balancier_j(b, gravite_m_s2) / maxf(1e-9, BALANCIER_KG * b.longueur_m * gravite_m_s2), -1.0, 1.0))


## Jusqu'où l'ancre laisse aller la roue. Hors de la levée, le bec est un arc centré sur le pivot : la dent y est arrêtée net.
static func avance_permise_rad(b: Dictionary) -> float:
	return CHUTE_RAD + GLISSE_RAD * clampf(0.5 + 0.5 * b.vers * b.angle_rad / LEVEE_RAD, 0.0, 1.0)


static func est_en_levee(b: Dictionary) -> bool:
	return absf(b.angle_rad) < LEVEE_RAD


## La force entre la dent et le bec, comptée sur la roue. Le choc est mou : ils repartent ensemble.
static func poussee_ancre_nm(b: Dictionary, vitesse_roue_rad_s: float, inertie_roue_kg_m2: float, dt_s: float) -> float:
	var trop: float = b.avance_rad - avance_permise_rad(b)
	if trop < 0.0:
		return 0.0
	var ancre: float = BALANCIER_KG * b.longueur_m * b.longueur_m / (ANCRE_RAPPORT * ANCRE_RAPPORT)
	var ecart: float = b.sens * vitesse_roue_rad_s - ANCRE_RAPPORT * b.vers * b.vitesse_rad_s + ANCRE_SERRE * trop / dt_s
	return maxf(0.0, ecart) * ancre * inertie_roue_kg_m2 / (ancre + inertie_roue_kg_m2) / dt_s


## Avance d'un pas, poussé par l'ancre. Renvoie ce que l'air, le pivot, la dent posée et les butées ont pris, et le travail reçu.
## Simplification : toute sa masse est au bout.
static func avancer_balancier(b: Dictionary, couple_nm: float, dt_s: float, gravite_m_s2: float) -> Vector2:
	var l: float = b.longueur_m
	var inertie := BALANCIER_KG * l * l
	var propre := sqrt(gravite_m_s2 / l)
	var avant_rad: float = b.angle_rad
	var perdu: float = inertie * propre / BALANCIER_QUALITE * b.vitesse_rad_s * b.vitesse_rad_s * dt_s
	var avant_j := energie_balancier_j(b, gravite_m_s2)
	# Le pas suit la courbe, puis la vitesse est ajustée pour que l'énergie tombe juste.
	var acceleration: float = -gravite_m_s2 / l * sin(avant_rad) + couple_nm / inertie
	b.angle_rad += b.vitesse_rad_s * dt_s + 0.5 * acceleration * dt_s * dt_s
	b.vitesse_rad_s += 0.5 * (acceleration - gravite_m_s2 / l * sin(b.angle_rad) + couple_nm / inertie) * dt_s
	var recu: float = couple_nm * (b.angle_rad - avant_rad)
	var voulue: float = avant_j + recu - perdu + b.reste_j
	var elan_j := voulue - BALANCIER_KG * gravite_m_s2 * l * (1.0 - cos(b.angle_rad))
	if elan_j > 0.0:
		b.vitesse_rad_s = (-1.0 if b.vitesse_rad_s < 0.0 else 1.0) * sqrt(2.0 * elan_j / inertie)
	b.reste_j = voulue - energie_balancier_j(b, gravite_m_s2)
	# Un frottement sec : il ralentit toujours pareil, et finit par tenir le balancier arrêté.
	var lance_j := energie_balancier_j(b, gravite_m_s2)
	b.vitesse_rad_s = move_toward(b.vitesse_rad_s, 0.0, b.frein_nm / inertie * dt_s)
	if absf(b.angle_rad) > BALANCIER_BUTEE_RAD and b.angle_rad * b.vitesse_rad_s > 0.0:
		b.angle_rad = signf(b.angle_rad) * BALANCIER_BUTEE_RAD
		b.vitesse_rad_s *= -BALANCIER_REBOND
	perdu += lance_j - energie_balancier_j(b, gravite_m_s2)
	if b.vers * b.angle_rad > LEVEE_RAD:
		# Le bec a lâché la dent, et l'autre bec est dessous.
		b.vers = -b.vers
		b.avance_rad = maxf(0.0, b.avance_rad - CRAN_RAD)
		b.tics += 1
	return Vector2(perdu, recu)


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
