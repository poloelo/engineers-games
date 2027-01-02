extends RefCounted
## Une roue sur le sol : ce qu'elle porte, ce qu'elle accroche, ce qui la freine.
## Calculs à la main dans taches/14-chariot.md.
##
## Simplifications :
## - Une roue du plan en est deux dehors, une de chaque côté, sur le même axe. Le sol est le même sous les deux.
## - Une roue accroche jusqu'à une part de ce qu'elle porte, puis elle patine. C'est pareil dans tous les sens.
## - Le sol est partout le même : une herbe ferme. Il ne se creuse pas.
## - Dans un virage, les deux roues d'un axe tournent à la même vitesse sans que ça coûte rien.

const ADHERENCE := 0.6  # bois cerclé de fer sur de la terre
const ROULEMENT := 0.04  # part du poids qui freine
const TRAINEE_M2 := 1.2  # surface de face x coefficient de forme
const JANTE_M := 0.06  # épaisseur d'une roue
const RHO_BOIS_KG_M3 := 600.0
const CONDUCTEUR_KG := 75.0
const BRAQUAGE_RAD := 0.5

const DEBAT_M := 0.06  # de combien les lames plient sous le poids
const AMORTI := 0.5
const BUTEE := 6.0  # pliées deux fois plus que ça, elles sont bien plus dures


## Les deux roues d'un axe.
static func masse_kg(rayon_m: float) -> float:
	return 2.0 * RHO_BOIS_KG_M3 * PI * rayon_m * rayon_m * JANTE_M


## Ce qui retient un véhicule qui roule : le sol qui s'écrase, et l'air.
static func resistance_n(charge_n: float, vitesse_m_s: float, rho_air_kg_m3: float) -> float:
	return ROULEMENT * charge_n + 0.5 * rho_air_kg_m3 * TRAINEE_M2 * vitesse_m_s * vitesse_m_s


## Ce qu'une roue porte quand ses lames sont pliées de tant, et plient à cette vitesse. part_kg : sa part du véhicule.
static func portee_n(plie_m: float, plie_m_s: float, part_kg: float, gravite_m_s2: float) -> float:
	if plie_m <= 0.0:
		return 0.0
	var raideur := part_kg * gravite_m_s2 / DEBAT_M
	var trop := maxf(0.0, plie_m - 2.0 * DEBAT_M)
	return maxf(0.0, raideur * (plie_m + BUTEE * trop) + 2.0 * AMORTI * sqrt(raideur * part_kg) * plie_m_s)


## La force qui empêche une roue de glisser de côté, dans ce que l'adhérence lui laisse.
static func travers_n(voulue_n: float, traction_n: float, charge_n: float) -> float:
	var reste := sqrt(maxf(0.0, pow(ADHERENCE * charge_n, 2.0) - traction_n * traction_n))
	return clampf(voulue_n, -reste, reste)


## De quel côté s'étend un râteau ou un plateau : vers l'extérieur des roues. -1 à gauche, 1 à droite.
static func cote(plan: RefCounted, piece: Dictionary) -> float:
	var x := Vector2(INF, -INF)
	for p: Dictionary in plan.pieces.values():
		if p.type == "roue":
			x = Vector2(minf(x.x, p.x), maxf(x.y, p.x))
	return -1.0 if x.x < INF and piece.x < 0.5 * (x.x + x.y) else 1.0


## Le sol, sur le plan : le bas des roues. Sans roues, il est à cette distance sous la pièce.
static func sol_m(plan: RefCounted, piece: Dictionary, sous_m: float) -> float:
	var bas := INF
	for p: Dictionary in plan.pieces.values():
		if p.type == "roue":
			bas = minf(bas, p.y - p.rayon_m)
	return bas if bas < INF else piece.y - sous_m
