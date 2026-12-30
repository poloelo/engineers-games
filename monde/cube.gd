extends RefCounted
## Le cube projeté en sphère. Chaque face est découpée en 4, puis encore en 4, et ainsi de suite.
## Un morceau se désigne par sa face, son niveau de découpe, sa colonne et sa ligne.
## La projection passe par une tangente : les morceaux ont presque tous la même taille.

## Par face : la normale, puis les axes des colonnes et des lignes. colonnes x lignes = normale.
const FACES: Array[Array] = [
	[Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)],
	[Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0)],
	[Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)],
	[Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],
	[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)],
	[Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)],
]


## Coordonnée sur la face, de -1 à 1, pour un rang parmi nb.
static func coordonnee(rang: float, nb: int) -> float:
	return tan((2.0 * rang / nb - 1.0) * PI / 4.0)


## Morceau de ce niveau qui contient la direction (x, y, z), de longueur quelconque.
static func trouver(x: float, y: float, z: float, niveau: int) -> Vector4i:
	var ax := absf(x)
	var ay := absf(y)
	var az := absf(z)
	var face := 0
	if ax >= ay and ax >= az:
		face = 0 if x > 0.0 else 1
	elif ay >= az:
		face = 2 if y > 0.0 else 3
	else:
		face = 4 if z > 0.0 else 5
	var n: Vector3i = FACES[face][0]
	var a: Vector3i = FACES[face][1]
	var b: Vector3i = FACES[face][2]
	var profondeur := x * n.x + y * n.y + z * n.z
	var u := atan((x * a.x + y * a.y + z * a.z) / profondeur) * 4.0 / PI
	var v := atan((x * b.x + y * b.y + z * b.z) / profondeur) * 4.0 / PI
	var nb := 1 << niveau
	return Vector4i(face, niveau, clampi(floori(0.5 * (u + 1.0) * nb), 0, nb - 1), clampi(floori(0.5 * (v + 1.0) * nb), 0, nb - 1))
