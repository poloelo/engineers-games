extends RefCounted
## Un carré de sol : ses sommets, calculés d'après le relief. Sert à l'affichage et aux collisions.
## calculer() peut tourner dans un autre fil.

const Cube := preload("res://monde/cube.gd")
const Relief := preload("res://monde/relief.gd")
const Position := preload("res://monde/position.gd")
const Grottes := preload("res://monde/grottes.gd")
const Archipel := preload("res://monde/archipel.gd")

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
var altitudes := PackedVector2Array()  ## Altitude en x, part de glace en y, au format des coordonnées de texture.
var milieux := PackedColorArray()  ## Parts de forêt, de désert rouge, de ciel et de feu.
var milieux2 := PackedByteArray()  ## Champignons, sel, sources, marais : quatre octets par sommet.
var laves := PackedVector2Array()  ## x : part de lave, ou d'eau de source si c'est négatif. y : part de corail.
var fonds := PackedVector2Array()  ## Pour la mer : altitude du fond, part de marais.
var mer := PackedVector3Array()  ## Le même carré au niveau zéro. Vide si tout est hors de l'eau.
var normales_mer := PackedVector3Array()

var hauteurs := PackedFloat64Array()  ## Altitudes, avec un rang de plus de chaque côté.

var _perces: Dictionary[int, bool] = {}  ## Carreaux ouverts par l'entrée d'une grotte.


func _init(p_id: Vector4i, rayon_m := Relief.RAYON_M) -> void:
	id = p_id
	taille_m = 0.5 * PI * rayon_m / (1 << id.y)


## parent : les hauteurs du morceau deux fois plus grand qui contient celui-ci. Un sommet sur quatre y est déjà.
func calculer(relief: Relief, parent := PackedFloat64Array()) -> void:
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
	var mr := (relief.rayon_m + relief.altitude_m(mx / ml, my / ml, mz / ml)) / ml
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
	var h := hauteurs
	h.resize(large * large)
	# Où commence ce morceau dans la grille de son parent.
	var debut := (id.w & 1) * (COTES / 2) * large + (id.z & 1) * (COTES / 2)
	var plus_bas := INF
	var connues: Array[Array] = []
	connues.resize(large * large)
	for j in large:
		var v := vs[j]
		for i in large:
			var u := us[i]
			var x := n.x + u * a.x + v * b.x
			var y := n.y + u * a.y + v * b.y
			var z := n.z + u * a.z + v * b.z
			var trouvees := []
			var l := sqrt(x * x + y * y + z * z)
			x /= l
			y /= l
			z /= l
			# Au rang i est le sommet i - 1 : les sommets pairs sont aussi ceux du parent.
			var altitude := parent[debut + (j + 1) / 2 * large + (i + 1) / 2] if parent and i & j & 1 else relief.altitude_m(x, y, z, trouvees)
			var r := relief.rayon_m + altitude
			var k := j * large + i
			points[k] = Vector3(x * r - cx, y * r - cy, z * r - cz)
			hauts[k] = Vector3(x, y, z)
			h[k] = altitude
			connues[k] = trouvees
			plus_bas = minf(plus_bas, altitude)
			plus_haut_m = maxf(plus_haut_m, altitude)

	var total := POINTS * POINTS + 4 * POINTS
	sommets.resize(total)
	normales.resize(total)
	altitudes.resize(total)
	milieux.resize(total)
	laves.resize(total)
	milieux2.resize(4 * total)
	var baigne := plus_bas < 0.0
	if baigne:
		mer.resize(total)
		normales_mer.resize(total)
		fonds.resize(total)
	for j in POINTS:
		for i in POINTS:
			var k := (j + 1) * large + i + 1
			var s := j * POINTS + i
			sommets[s] = points[k]
			normales[s] = (points[k + 1] - points[k - 1]).cross(points[k + large] - points[k - large]).normalized()
			if h[k] > -3.0:
				var d := hauts[k]
				var parts := relief.milieux_en(d.x, d.y, d.z, h[k], connues[k])
				altitudes[s] = Vector2(h[k], parts[Archipel.GLACE])
				milieux[s] = Color(parts[Archipel.FORET], parts[Archipel.ROUGE], parts[Archipel.CIEL], parts[Archipel.FEU])
				for i2 in 4:
					milieux2[4 * s + i2] = int(255.0 * parts[Archipel.CHAMPI + i2])
				var fondu := 0.0
				if parts[Archipel.FEU] > 0.5:
					fondu = relief.lave(PackedFloat64Array([d.x, d.y, d.z]), h[k])
				elif parts[Archipel.SOURCES] > 0.8 and parts[Relief.Biomes.RELIEF + Archipel.SOURCES] > 0.6:
					fondu = -relief.bassin(PackedFloat64Array([d.x, d.y, d.z]), h[k])
				laves[s] = Vector2(fondu, parts[Archipel.CORAIL])
			else:
				altitudes[s] = Vector2(h[k], 0.0)
				milieux[s] = Color(0.0, 0.0, 0.0, 0.0)
			if baigne:
				# Le même point, ramené au niveau zéro.
				var haut := hauts[k]
				mer[s] = points[k] - haut * h[k]
				normales_mer[s] = haut
				fonds[s] = Vector2(h[k], milieux2[4 * s + 3] / 255.0)
	_ajouter_jupe(sommets, normales, hauts[large * milieu + milieu])
	for c in 4 * POINTS:
		altitudes[POINTS * POINTS + c] = altitudes[_bord(c)]
		milieux[POINTS * POINTS + c] = milieux[_bord(c)]
		laves[POINTS * POINTS + c] = laves[_bord(c)]
		for i2 in 4:
			milieux2[4 * (POINTS * POINTS + c) + i2] = milieux2[4 * _bord(c) + i2]
		if baigne:
			fonds[POINTS * POINTS + c] = fonds[_bord(c)]
	if id.y >= NIVEAU_FIN - 2 and not relief.fiche:
		_percer(relief, hauts, h, large)
	if baigne:
		_ajouter_jupe(mer, normales_mer, hauts[large * milieu + milieu])


## Triangles pour Jolt, sans la jupe.
func faces_collision() -> PackedVector3Array:
	var faces := PackedVector3Array()
	var liste := _sans_trous(indices_sol)
	faces.resize(liste.size())
	for i in liste.size():
		faces[i] = sommets[liste[i]]
	return faces


## Tous les triangles à dessiner, sans ceux qui bouchent une entrée de grotte.
func triangles() -> PackedInt32Array:
	return _sans_trous(indices)


func _sans_trous(liste: PackedInt32Array) -> PackedInt32Array:
	if _perces.is_empty():
		return liste
	var reste := PackedInt32Array()
	for i in range(0, liste.size(), 3):
		if i / 3 not in _perces:
			reste.append_array(liste.slice(i, i + 3))
	return reste


## Un triangle dont un seul point tombe dans le passage est retiré : le cadre de roche cache les bords.
func _percer(relief: Relief, hauts: PackedVector3Array, h: PackedFloat64Array, large: int) -> void:
	var milieu := hauts[large * (1 + COTES / 2) + 1 + COTES / 2]
	var centre_plan := Relief.plan(PackedFloat64Array([milieu.x, milieu.y, milieu.z]))
	if not is_finite(centre_plan.x):
		return
	for g in relief.grottes.entrees_pres(centre_plan.x, centre_plan.y, 0.75 * taille_m):
		for t in indices_sol.size() / 3:
			var q: Array[Vector3] = []
			for k in 3:
				var s := indices_sol[3 * t + k]
				var l := (s / POINTS + 1) * large + s % POINTS + 1
				var ou := Relief.plan(PackedFloat64Array([hauts[l].x, hauts[l].y, hauts[l].z]))
				q.append(Vector3(ou.x, ou.y, h[l]))
			if Vector2(q[0].x, q[0].y).distance_to(g.ou) > 12.0 + taille_m / COTES:
				continue
			for a in 5:
				for b in 5 - a:
					var p := q[0] * (a / 4.0) + q[1] * (b / 4.0) + q[2] * ((4 - a - b) / 4.0)
					if Grottes.perce(g, p.x, p.y, p.z):
						_perces[t] = true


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
