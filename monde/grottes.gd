extends RefCounted
## Les grottes : des couloirs qui s'enfoncent dans une pente raide, jusqu'à une salle.
## Le terrain n'est qu'une hauteur par endroit : on y taille une entrée, on perce ses triangles à cet
## endroit, et le couloir est un tube à part, sous le sol.
##
## Des filons sortent des parois tout du long, et un bouchon de roche ferme le passage avant la salle :
## ce sont des blocs qui se cassent (monde/blocs.gd).

const Archipel := preload("res://monde/archipel.gd")

const PAS_M := 1.6
const LARGE_M := 1.75  # demi-largeur du couloir
const HAUT_M := 3.2
const TOIT_M := 5.0  # de roche, au moins, au-dessus du couloir
const ESSAIS := 900
const TOUR := 18
const ENTAILLE_M := 13.0  # demi-largeur du terrain retouché devant l'entrée
const SALLE_PAS := 14  # les derniers points, où le couloir s'ouvre
const MILIEU_Y := 0.42  # le plus large du couloir, en part de sa hauteur
const PAROI := 1.45  # pente de la paroi au-dessus de l'entrée

## {ou, sens, sol_m, points, salle_m, milieu} : points en est, nord, altitude du sol.
var liste: Array[Dictionary] = []


## altitude_en : altitude du terrain sans grotte.
func chercher(archipel: Archipel, graine: int, altitude_en: Callable, sur_une_tour: Callable) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(Vector2i(graine, 77))
	var lieux: Array[Array] = [[archipel.sommet * 0.6, 480.0, -1]]
	for region in archipel.regions:
		lieux.append([region.ou, 0.85 * region.rayon, region.milieu])
	for lieu in lieux:
		for i in ESSAIS:
			var ou: Vector2 = lieu[0] + Vector2.from_angle(hasard.randf_range(0.0, TAU)) * lieu[1] * sqrt(hasard.randf())
			if sur_une_tour.call(ou):
				continue  # l'entrée couperait la rampe
			var g := _essayer(ou, hasard, archipel, altitude_en)
			if g:
				g.milieu = lieu[2]
				var eviter := PackedVector2Array()
				for autre in liste:
					for p: Vector3 in autre.points:
						eviter.append(Vector2(p.x, p.y))
				# Son propre sentier n'arrive pas par-dessus le couloir : il en creuserait le toit.
				for k in range(26, g.points.size()):
					eviter.append(Vector2(g.points[k].x, g.points[k].y))
				if archipel.relier(g.ou - g.sens * 7.0, g.sol_m, altitude_en, eviter):
					liste.append(g)
					break


func _essayer(ou: Vector2, hasard: RandomNumberGenerator, archipel: Archipel, altitude_en: Callable) -> Dictionary:
	var h: float = altitude_en.call(ou.x, ou.y)
	if h < 6.0 or archipel.ecart_chemin_m(ou) < 20.0:
		return {}
	var montee := Vector2(altitude_en.call(ou.x + 9.0, ou.y) - h, altitude_en.call(ou.x, ou.y + 9.0) - h)
	if montee.length() < 5.0:
		return {}
	var u := montee.normalized()
	var mur: float = altitude_en.call(ou.x + 13.0 * u.x, ou.y + 13.0 * u.y)
	var devant: float = altitude_en.call(ou.x - 9.0 * u.x, ou.y - 9.0 * u.y)
	if mur - h < 9.0 or absf(devant - h) > 3.0:
		return {}
	var nb := hasard.randi_range(34, 60)
	var salle := hasard.randf_range(8.0, 12.0)
	var descente := clampf((h - 2.0) / (nb * PAS_M), 0.0, hasard.randf_range(0.05, 0.2))
	var courbe := hasard.randf_range(-0.03, 0.03)
	var points := PackedVector3Array()
	var p := ou - u * 2.0
	var sens := u
	for i in nb:
		var sol := h - descente * PAS_M * maxf(0.0, i - 6.0)
		points.append(Vector3(p.x, p.y, sol))
		if i > 8:
			var toit := HAUT_M if i < nb - 14 else salle
			if altitude_en.call(p.x, p.y) < sol + toit + TOIT_M:
				return {}
			if i >= nb - 14:
				for cote in [-1.0, 1.0]:
					var q: Vector2 = p + sens.orthogonal() * cote * salle
					if altitude_en.call(q.x, q.y) < sol + 0.6 * salle + TOIT_M:
						return {}
			sens = sens.rotated(courbe + 0.05 * sin(i * 0.55))
		p += sens * PAS_M
	for autre in liste:
		if (autre.ou as Vector2).distance_to(ou) < 300.0:
			return {}
	return {"ou": ou, "sens": u, "sol_m": h, "points": points, "salle_m": salle}


## Une place plate devant l'entrée, puis une paroi régulière où l'on peut percer.
func tailler_m(est: float, nord: float, altitude: float) -> float:
	for g in liste:
		var e := Vector2(est, nord) - (g.ou as Vector2)
		if absf(e.x) > 30.0 or absf(e.y) > 30.0:
			continue
		var s: float = e.dot(g.sens)
		var t := absf(e.cross(g.sens))
		if t > ENTAILLE_M or s < -12.0:
			continue
		var force := (1.0 - smoothstep(4.5, ENTAILLE_M, t)) * smoothstep(-12.0, -5.0, s)
		var sol: float = g.sol_m
		var voulu := sol if s < 0.0 else minf(altitude, sol + PAROI * s)
		if s >= 0.0 and s < 5.0:
			voulu = sol + PAROI * s  # jamais moins haut que l'entrée elle-même
		altitude = lerpf(altitude, voulu, force)
	return altitude


## Les entrées assez proches pour trouer un morceau de sol.
func entrees_pres(est: float, nord: float, rayon_m: float) -> Array[Dictionary]:
	var pres: Array[Dictionary] = []
	for g in liste:
		if (g.ou as Vector2).distance_to(Vector2(est, nord)) < rayon_m + 8.0:
			pres.append(g)
	return pres


## Ce point du terrain bouche-t-il l'entrée ?
static func perce(g: Dictionary, est: float, nord: float, altitude: float) -> bool:
	var e := Vector2(est, nord) - (g.ou as Vector2)
	var s: float = e.dot(g.sens)
	return s > 0.02 and s < 6.0 and absf(e.cross(g.sens)) < LARGE_M - 0.15 and altitude < g.sol_m + HAUT_M - 0.1


## Le rang du point où le couloir est bouché.
static func bouchon(g: Dictionary) -> int:
	return g.points.size() - SALLE_PAS - 4


## Le sens du couloir et sa droite à ce rang, en est et nord.
static func cap(g: Dictionary, i: int) -> Vector2:
	var avant: Vector3 = g.points[mini(i + 1, g.points.size() - 1)] - g.points[maxi(i - 1, 0)]
	return Vector2(avant.x, avant.y).normalized()


## De combien la paroi est cabossée, à cet angle du tour. Elle est lisse autour du bouchon : il la touche partout.
static func bosse(g: Dictionary, i: int, k: int) -> float:
	var a := TAU * k / TOUR
	var fort := 0.16 * clampf(absf(i - bouchon(g)) - 1.0, 0.0, 1.0) if i > 2 else 0.0
	return 1.0 + fort * sin(i * 1.7 + k * 2.3 + sin(k * 5.1 + i * 0.6)) * clampf(sin(a) + 0.72, 0.0, 1.0)


## Les filons du couloir : {rang, cote}. cote : 1 à droite, -1 à gauche. Jamais contre un cristal.
static func filons(g: Dictionary) -> Array[Dictionary]:
	var liste_: Array[Dictionary] = []
	for i in range(5, bouchon(g) - 1):
		if i % 7 == 5:
			liste_.append({"rang": i, "cote": 1.0})
		elif i % 7 == 0:
			liste_.append({"rang": i, "cote": -1.0})
	return liste_


## Le tube, vu de dedans. en(est, nord, altitude) donne un point dans le repère voulu.
static func tube(g: Dictionary, en: Callable) -> ArrayMesh:
	var m := maillage(g, en)
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in m.indices:
		outil.set_color(m.couleurs[i])
		outil.add_vertex(m.sommets[i])
	outil.generate_normals()
	return outil.commit()


## {sommets, couleurs, indices} : ce que le tube a dans le ventre, sans rien demander à l'affichage.
static func maillage(g: Dictionary, en: Callable) -> Dictionary:
	var points: PackedVector3Array = g.points
	var nb := points.size()
	var sommets := PackedVector3Array()
	var couleurs := PackedColorArray()
	var indices := PackedInt32Array()
	for i in nb:
		var p := points[i]
		var avant := points[mini(i + 1, nb - 1)] - points[maxi(i - 1, 0)]
		var cote := Vector2(avant.x, avant.y).orthogonal().normalized()
		# Le couloir s'ouvre en salle sur les derniers mètres, puis se referme.
		var t := clampf(float(i - (nb - SALLE_PAS)) / (SALLE_PAS - 1.0), 0.0, 1.0)
		var gonfle := sqrt(maxf(0.0, sin(PI * (0.12 + 0.88 * t)))) if t > 0.0 else 0.0
		var large := maxf(LARGE_M if i < nb - 1 else 0.3, g.salle_m * gonfle)
		var haut := maxf(HAUT_M if i < nb - 1 else 0.3, g.salle_m * 0.85 * gonfle)
		for k in TOUR:
			var a := TAU * k / TOUR
			var x := large * cos(a)
			var y := MILIEU_Y * haut + (1.0 - MILIEU_Y) * haut * sin(a)
			# Les parois sont cabossées, le sol reste plat.
			if sin(a) > -0.72:
				x *= bosse(g, i, k)
				y = maxf(0.0, y) * bosse(g, i, k)
			else:
				y = 0.0
			sommets.append(en.call(p.x + cote.x * x, p.y + cote.y * x, p.z + y))
			# De plus en plus sombre vers le fond : le ciel n'éclaire que l'entrée.
			var jour := exp(-float(i) / 7.0)
			couleurs.append(Color(0.9, 0.9, 0.9, 0.06 + 0.94 * jour))
	for i in nb - 1:
		for k in TOUR:
			var a := i * TOUR + k
			var b := i * TOUR + (k + 1) % TOUR
			indices.append_array([a, a + TOUR, b, b, a + TOUR, b + TOUR])  # la face est dedans
	return {"sommets": sommets, "couleurs": couleurs, "indices": indices}
