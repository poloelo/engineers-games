extends RefCounted
## Découpe un volume convexe en cellules convexes autour de germes : chaque point va au germe le plus
## proche. Une cellule est une liste de faces {points, voisin, normale} : voisin est le numéro de la
## cellule d'en face, ou DEHORS.

const DEHORS := -1


static func boite(demi: Vector3) -> Array[Dictionary]:
	var faces: Array[Dictionary] = []
	for axe in 3:
		for s: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[axe] = s
			var u := Vector3.ZERO
			u[(axe + 1) % 3] = demi[(axe + 1) % 3]
			var v := n.cross(u.normalized()) * demi[(axe + 2) % 3]
			var c := n * demi[axe]
			faces.append({"points": PackedVector3Array([c - u - v, c + u - v, c + u + v, c - u + v]), "voisin": DEHORS, "normale": n})
	return faces


## Garde ce qui est du côté n . p <= d. La coupe devient une face, tournée vers `voisin`.
static func couper(faces: Array[Dictionary], n: Vector3, d: float, voisin: int) -> Array[Dictionary]:
	var reste: Array[Dictionary] = []
	var bord := PackedVector3Array()
	var touche := false
	for f in faces:
		var pts: PackedVector3Array = f.points
		var gardes := PackedVector3Array()
		var nb := pts.size()
		for i in nb:
			var a := pts[i]
			var b := pts[(i + 1) % nb]
			var da := n.dot(a) - d
			var db := n.dot(b) - d
			if da <= 0.0:
				gardes.append(a)
			else:
				touche = true
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
				var p := a.lerp(b, da / (da - db))
				gardes.append(p)
				bord.append(p)
		if gardes.size() >= 3:
			reste.append({"points": gardes, "voisin": f.voisin, "normale": f.normale})
	if not touche:
		return faces
	if bord.size() >= 3:
		var c := Vector3.ZERO
		for p in bord:
			c += p
		c /= bord.size()
		var u := (bord[0] - c).normalized()
		var v := n.cross(u)
		var tries := Array(bord)
		tries.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - c).dot(v), (a - c).dot(u)) < atan2((b - c).dot(v), (b - c).dot(u)))
		var propres := PackedVector3Array()
		for p: Vector3 in tries:
			if propres.is_empty() or (propres[-1].distance_to(p) > 1e-5 and propres[0].distance_to(p) > 1e-5):
				propres.append(p)
		if propres.size() >= 3:
			reste.append({"points": propres, "voisin": voisin, "normale": n})
	return reste


## plans : (normale, distance) qui taillent le dehors du bloc.
static func decouper(demi: Vector3, plans: Array[Plane], germes: PackedVector3Array) -> Array:
	var entier := boite(demi)
	for p in plans:
		entier = couper(entier, p.normal, p.d, DEHORS)
	var cellules := []
	for i in germes.size():
		var faces := entier
		var g := germes[i]
		var autres := range(germes.size())
		autres.sort_custom(func(a: int, b: int) -> bool: return g.distance_squared_to(germes[a]) < g.distance_squared_to(germes[b]))
		for j: int in autres:
			if j == i:
				continue
			var ecart := germes[j] - g
			var loin := 0.0
			for f in faces:
				for p: Vector3 in f.points:
					loin = maxf(loin, g.distance_squared_to(p))
			if 0.25 * ecart.length_squared() > loin:
				break  # plus loin, plus rien ne coupe
			var n := ecart.normalized()
			faces = couper(faces, n, n.dot(0.5 * (g + germes[j])), j)
		cellules.append(faces)
	return cellules


static func aire_m2(points: PackedVector3Array) -> float:
	var total := Vector3.ZERO
	for i in range(1, points.size() - 1):
		total += (points[i] - points[0]).cross(points[i + 1] - points[0])
	return 0.5 * total.length()


static func normale(points: PackedVector3Array) -> Vector3:
	var total := Vector3.ZERO
	for i in range(1, points.size() - 1):
		total += (points[i] - points[0]).cross(points[i + 1] - points[0])
	return total.normalized()


static func milieu(points: PackedVector3Array) -> Vector3:
	var total := Vector3.ZERO
	for p in points:
		total += p
	return total / points.size()


## Centre (x, y, z) et volume (w) d'une cellule.
static func volume(faces: Array[Dictionary]) -> Vector4:
	var o: Vector3 = faces[0].points[0]
	var v := 0.0
	var c := Vector3.ZERO
	for f in faces:
		var pts: PackedVector3Array = f.points
		for i in range(1, pts.size() - 1):
			var t := (pts[0] - o).dot((pts[i] - o).cross(pts[i + 1] - o)) / 6.0
			v += t
			c += t * (o + pts[0] + pts[i] + pts[i + 1]) / 4.0
	return Vector4(c.x / v, c.y / v, c.z / v, v) if v > 1e-12 else Vector4(o.x, o.y, o.z, 0.0)
