extends RefCounted
## Un carré de sol : ses sommets, calculés d'après le relief. Sert à l'affichage et aux collisions.
## calculer() peut tourner dans un autre fil.

const Cube := preload("res://monde/cube.gd")
const Relief := preload("res://monde/relief.gd")
const Position := preload("res://monde/position.gd")

const COTES := 32  # carreaux par côté
const POINTS := COTES + 1
const NIVEAU_FIN := 13  # morceaux d'environ 30 m, un sommet par mètre
const JUPE := 8.0  # en carreaux : assez pour un voisin trois niveaux plus grossier
const TAILLE_FACE_M := 0.5 * PI * Relief.RAYON_M

## Triangles du carré, puis de la jupe. Les mêmes pour tous les morceaux.
static var indices_sol := _creer_indices_sol()
static var indices := _creer_indices()

var id: Vector4i  ## Face, niveau, colonne, ligne.
var taille_m := 0.0
var centre := Position.new()  ## Point du sol au milieu du morceau.
var plus_haut_m := -INF
var sommets := PackedVector3Array()  ## Relatifs au centre. Le sol, puis la jupe.
var normales := PackedVector3Array()
var altitudes := PackedVector2Array()  ## Altitude en x, au format des coordonnées de texture.
var mer := PackedVector3Array()  ## Le même carré au niveau zéro. Vide si tout est hors de l'eau.
var normales_mer := PackedVector3Array()


func _init(p_id: Vector4i) -> void:
	id = p_id
	taille_m = TAILLE_FACE_M / (1 << id.y)


func calculer(relief: Relief) -> void:
	var n: Vector3i = Cube.FACES[id.x][0]
	var a: Vector3i = Cube.FACES[id.x][1]
	var b: Vector3i = Cube.FACES[id.x][2]
	var nb := COTES << id.y
	var us := PackedFloat64Array()
	var vs := PackedFloat64Array()
	for i in range(-1, POINTS + 1):
		us.append(Cube.coordonnee(id.z * COTES + i, nb))
		vs.append(Cube.coordonnee(id.w * COTES + i, nb))

	var milieu := 1 + COTES / 2
	var mx := n.x + us[milieu] * a.x + vs[milieu] * b.x
	var my := n.y + us[milieu] * a.y + vs[milieu] * b.y
	var mz := n.z + us[milieu] * a.z + vs[milieu] * b.z
	var ml := sqrt(mx * mx + my * my + mz * mz)
	var mr := (Relief.RAYON_M + relief.altitude_m(mx / ml, my / ml, mz / ml)) / ml
	var cx := mx * mr
	var cy := my * mr
	var cz := mz * mr
	centre = Position.new(cx, cy, cz)

	# Un rang de plus de chaque côté, pour que la lumière soit continue d'un morceau à l'autre.
	var large := POINTS + 2
	var points := PackedVector3Array()
	points.resize(large * large)
	var hauts := PackedVector3Array()
	hauts.resize(large * large)
	var h := PackedFloat64Array()
	h.resize(large * large)
	var plus_bas := INF
	for j in large:
		var v := vs[j]
		for i in large:
			var u := us[i]
			var x := n.x + u * a.x + v * b.x
			var y := n.y + u * a.y + v * b.y
			var z := n.z + u * a.z + v * b.z
			var l := sqrt(x * x + y * y + z * z)
			x /= l
			y /= l
			z /= l
			var altitude := relief.altitude_m(x, y, z)
			var r := Relief.RAYON_M + altitude
			var k := j * large + i
			points[k] = Vector3(x * r - cx, y * r - cy, z * r - cz)
			hauts[k] = Vector3(x, y, z)
			h[k] = altitude
			plus_bas = minf(plus_bas, altitude)
			plus_haut_m = maxf(plus_haut_m, altitude)

	var total := POINTS * POINTS + 4 * POINTS
	sommets.resize(total)
	normales.resize(total)
	altitudes.resize(total)
	var baigne := plus_bas < 0.0
	if baigne:
		mer.resize(total)
		normales_mer.resize(total)
	for j in POINTS:
		for i in POINTS:
			var k := (j + 1) * large + i + 1
			var s := j * POINTS + i
			sommets[s] = points[k]
			normales[s] = (points[k + 1] - points[k - 1]).cross(points[k + large] - points[k - large]).normalized()
			altitudes[s] = Vector2(h[k], 0.0)
			if baigne:
				# Le même point, ramené au niveau zéro.
				var haut := hauts[k]
				mer[s] = points[k] - haut * h[k]
				normales_mer[s] = haut
	_ajouter_jupe(sommets, normales, hauts[large * milieu + milieu])
	for c in 4 * POINTS:
		altitudes[POINTS * POINTS + c] = altitudes[_bord(c)]
	if baigne:
		_ajouter_jupe(mer, normales_mer, hauts[large * milieu + milieu])


## Triangles pour Jolt, sans la jupe.
func faces_collision() -> PackedVector3Array:
	var faces := PackedVector3Array()
	faces.resize(indices_sol.size())
	for i in indices_sol.size():
		faces[i] = sommets[indices_sol[i]]
	return faces


## La jupe descend du bord vers le centre de la planète. Elle ferme les fentes entre deux
## niveaux de détail : le voisin plus grossier passe tout droit là où celui-ci a un sommet.
func _ajouter_jupe(points: PackedVector3Array, directions: PackedVector3Array, haut: Vector3) -> void:
	var profondeur_m := JUPE * taille_m / COTES
	for c in 4 * POINTS:
		points[POINTS * POINTS + c] = points[_bord(c)] - haut * profondeur_m
		directions[POINTS * POINTS + c] = directions[_bord(c)]


## Sommet du sol au-dessus du sommet c de la jupe. On tourne autour du carré, côté par côté.
static func _bord(c: int) -> int:
	var i := c % POINTS
	match c / POINTS:
		0: return i
		1: return i * POINTS + COTES
		2: return COTES * POINTS + COTES - i
		_: return (COTES - i) * POINTS


static func _creer_indices_sol() -> PackedInt32Array:
	var liste := PackedInt32Array()
	for j in COTES:
		for i in COTES:
			var k := j * POINTS + i
			liste.append_array([k, k + POINTS, k + 1, k + 1, k + POINTS, k + POINTS + 1])
	return liste


static func _creer_indices() -> PackedInt32Array:
	var liste := _creer_indices_sol()
	for cote in 4:
		for i in COTES:
			var c := cote * POINTS + i
			var bas := POINTS * POINTS + c
			liste.append_array([_bord(c), _bord(c + 1), bas, _bord(c + 1), bas + 1, bas])
	return liste
