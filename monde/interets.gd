extends RefCounted
## Où seront les futurs points d'intérêt de la planète du départ. Pour l'instant, rien n'y est construit :
## vue/cubes.gd y montre un cube, pour juger des distances.
## Sur l'île et les terres autour, les lieux qui existent déjà. Ailleurs, une cellule sur quelques-unes :
## jamais deux voisines, et toujours une pas loin. Une cellule qui cache un milieu rare passe d'abord.

const Archipel := preload("res://monde/archipel.gd")
const Cellules := preload("res://monde/cellules.gd")

const ECART_M := 450.0  # entre deux lieux de l'île


## Des directions depuis le centre de la planète. direction_en : d'un lieu (est, nord) à sa direction.
static func chercher(archipel: Archipel, cellules: Cellules, grottes: Array[Dictionary], direction_en: Callable) -> Array[PackedFloat64Array]:
	var lieux := PackedVector2Array([archipel.sommet, archipel.phare])
	for z in archipel.zones:
		lieux.append(z.coeur)
	for g in grottes:
		lieux.append(g.ou)
	lieux.append(archipel.isthme)
	lieux.append(archipel.ile2)
	var gardes := PackedVector2Array()
	for ou in lieux:
		var libre := true
		for autre in gardes:
			libre = libre and ou.distance_to(autre) > ECART_M
		if libre:
			gardes.append(ou)
	var liste: Array[PackedFloat64Array] = []
	for ou in gardes:
		liste.append(direction_en.call(ou.x, ou.y))

	var ordre: Array[int] = []
	for i in cellules.liste.size():
		var c := cellules.liste[i]
		if not c.eau and not (is_finite(c.plan.x) and c.plan.length() < Cellules.DEPART_M + 1500.0):
			ordre.append(i)
	ordre.sort_custom(func(a: int, b: int) -> bool:
		var ca := cellules.liste[a]
		var cb := cellules.liste[b]
		return ca.rare and not cb.rare if ca.rare != cb.rare else ca.hasard < cb.hasard)
	var pris: Dictionary[int, bool] = {}
	for i in ordre:
		var libre := true
		for j in cellules.liste[i].voisines:
			libre = libre and j not in pris
		if libre:
			pris[i] = true
			liste.append(cellules.liste[i].d)
	return liste
