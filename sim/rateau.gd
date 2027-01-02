extends RefCounted
## Un râteau au bout de deux bras, devant ou derrière des roues : où sont ses dents, ce qu'il pèse, ce qu'il griffe.
## Calculs à la main dans taches/15-rateau.md.
##
## Simplifications :
## - Dehors il fait toute la largeur LARGE_M, quelle que soit sa profondeur sur le plan.
## - Ses dents vont par groupes, et chaque groupe suit le sol sans effort, dans la limite de JEU_M.
## - Le sol est partout le même. Il ne garde pas de trace, et il n'y a pas d'herbe à couper.
## - Le lever est un travail de bras, environ 60 J, que le conducteur donne avec la manette.

const LARGE_M := 2.4
const DENTS_M := 0.32  # sous le bout des bras
const GROUPES := 8
const DENTS := 24
const JEU_M := 0.12
const LEVE_M := 0.5  # le bas des dents, une fois levées
const PENTE_MAX := 0.9  # sinus de l'angle des bras
const GRIFFE := 0.8  # part de ce qui pèse sur les dents qui les retient, dans l'herbe

const RHO_BOIS_KG_M3 := 600.0
const BRAS_M2 := 0.05 * 0.06  # section d'un bras
const POUTRE_M2 := 0.08 * 0.08
const DENT_M2 := 0.02 * 0.02


static func poutre_kg() -> float:
	return RHO_BOIS_KG_M3 * (LARGE_M * POUTRE_M2 + DENTS * DENTS_M * DENT_M2)


static func masse_kg(bras_m: float) -> float:
	return poutre_kg() + 2.0 * RHO_BOIS_KG_M3 * BRAS_M2 * bras_m


## Ce que le sol porte quand il est baissé : tout le bout, et la moitié des bras.
static func pose_kg(bras_m: float) -> float:
	return 0.5 * (masse_kg(bras_m) + poutre_kg())


## De quel côté vont les bras : vers l'extérieur des roues. -1 à gauche, 1 à droite.
static func cote(plan: RefCounted, piece: Dictionary) -> float:
	var x := Vector2(INF, -INF)
	for p: Dictionary in plan.pieces.values():
		if p.type == "roue":
			x = Vector2(minf(x.x, p.x), maxf(x.y, p.x))
	return -1.0 if x.x < INF and piece.x < 0.5 * (x.x + x.y) else 1.0


## Le sol, sur le plan : le bas des roues. Sans roues, il est juste à portée.
static func sol_m(plan: RefCounted, piece: Dictionary) -> float:
	var bas := INF
	for p: Dictionary in plan.pieces.values():
		if p.type == "roue":
			bas = minf(bas, p.y - p.rayon_m)
	return bas if bas < INF else piece.y - DENTS_M


## L'angle des bras au-dessus de l'horizontale. pivot_m : hauteur de leur axe sur le sol. baisse : 1, les dents par terre, 0 levées.
static func angle_rad(pivot_m: float, bras_m: float, baisse: float) -> float:
	return asin(clampf((DENTS_M + LEVE_M * (1.0 - baisse) - pivot_m) / bras_m, -PENTE_MAX, PENTE_MAX))


## Le bout des bras, depuis leur axe.
static func bout_m(plan: RefCounted, piece: Dictionary, baisse: float) -> Vector2:
	var a := angle_rad(piece.y - sol_m(plan, piece), piece.bras_m, baisse)
	return piece.bras_m * Vector2(cote(plan, piece) * cos(a), sin(a))


## La forme d'une dent, de la poutre à sa pointe, qui revient un peu vers les roues.
static func dent(cote_: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.0, 0.04), Vector2(0.03 * cote_, -0.14), Vector2(0.02 * cote_, -0.24), Vector2(-0.04 * cote_, -DENTS_M)])


## Baissé, touche-t-il par terre ?
static func touche(plan: RefCounted, piece: Dictionary) -> bool:
	return piece.y - sol_m(plan, piece) + bout_m(plan, piece, 1.0).y - DENTS_M < JEU_M


## Ce qui retient des dents qui traînent, sans jamais les faire repartir en arrière pendant ce pas.
static func griffe_n(charge_n: float, vitesse_m_s: float, masse_kg_: float, duree_s: float) -> float:
	return minf(GRIFFE * charge_n, 0.5 * masse_kg_ * vitesse_m_s / duree_s)
