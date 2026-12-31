extends RefCounted
## La planète : altitude, cube projeté en sphère, morceaux.

const Cube := preload("res://monde/cube.gd")
const Morceau := preload("res://monde/morceau.gd")
const Relief := preload("res://monde/relief.gd")


## Des directions bien réparties sur la sphère.
func _direction(i: int, nb: int) -> PackedFloat64Array:
	var y := 1.0 - 2.0 * (i + 0.5) / nb
	var q := sqrt(1.0 - y * y)
	var angle := i * PI * (3.0 - sqrt(5.0))
	return PackedFloat64Array([q * cos(angle), y, q * sin(angle)])


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	if absf(valeur - attendu) <= tolerance:
		return true
	print("  %s : %.9f au lieu de %.9f (tolérance %.9f)" % [nom, valeur, attendu, tolerance])
	return false


func test_tour_de_1000_km() -> bool:
	# 2 pi x 159 155 = 1 000 000,3 m.
	return _proche("tour", TAU * Relief.RAYON_M, 1000000.0, 1.0)


func test_altitude_identique_a_chaque_appel() -> bool:
	var a := Relief.new(8)
	var b := Relief.new(8)
	var autre := Relief.new(9)
	var differences := 0
	for i in 2000:
		var d := _direction(i, 2000)
		var h := a.altitude_m(d[0], d[1], d[2])
		if h != a.altitude_m(d[0], d[1], d[2]) or h != b.altitude_m(d[0], d[1], d[2]):
			return false
		differences += int(h != autre.altitude_m(d[0], d[1], d[2]))
	return differences > 1900  # une autre graine donne une autre planète


## Les 12 arêtes du cube : les sommets du bord existent aussi sur la face voisine, au même endroit.
func test_continuite_entre_les_faces() -> bool:
	var relief := Relief.new()
	var bords: Array[Dictionary] = []
	for face in 6:
		var m := Morceau.new(Vector4i(face, 0, 0, 0))
		m.calculer(relief)
		var points := {}
		for c in 4 * Morceau.POINTS:
			var s := m.sommets[Morceau._bord(c)]
			points[Morceau._bord(c)] = PackedFloat64Array([m.centre.x_m + s.x, m.centre.y_m + s.y, m.centre.z_m + s.z])
		bords.append(points)
	for face in 6:
		for k: int in bords[face]:
			var p: PackedFloat64Array = bords[face][k]
			var trouves := 0
			for autre in 6:
				if autre == face:
					continue
				for q: PackedFloat64Array in bords[autre].values():
					var ecart := sqrt((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2)
					# Sommets en 32 bits, à 160 km du centre du morceau : 16 mm par axe.
					if ecart < 0.05:
						trouves += 1
						break
			var au_coin := k in [0, Morceau.COTES, Morceau.COTES * Morceau.POINTS, Morceau.POINTS * Morceau.POINTS - 1]
			if trouves != (2 if au_coin else 1):
				print("  face %d, sommet %d : %d voisin(s)" % [face, k, trouves])
				return false
	return true


## De part et d'autre d'une arête, 1 mm d'écart ne change presque pas l'altitude.
func test_altitude_continue_a_travers_les_aretes() -> bool:
	var relief := Relief.new()
	for i in 500:
		var t := Cube.coordonnee(i + 0.5, 500)
		var e := 1e-3 / Relief.RAYON_M
		var l := sqrt(2.0 + t * t)
		var avant := relief.altitude_m((1.0 + e) / l, 1.0 / l, t / l)
		var apres := relief.altitude_m(1.0 / l, (1.0 + e) / l, t / l)
		if not _proche("arête %d" % i, avant, apres, 0.01):
			return false
	return true


func test_morceau_contient_sa_direction() -> bool:
	for i in 2000:
		var d := _direction(i, 2000)
		var id := Cube.trouver(d[0], d[1], d[2], 13)
		var m := Vector3i(Cube.FACES[id.x][0])
		var a := Vector3i(Cube.FACES[id.x][1])
		var b := Vector3i(Cube.FACES[id.x][2])
		var u := Cube.coordonnee(id.z + 0.5, 1 << 13)
		var v := Cube.coordonnee(id.w + 0.5, 1 << 13)
		var x := m.x + u * a.x + v * b.x
		var y := m.y + u * a.y + v * b.y
		var z := m.z + u * a.z + v * b.z
		var l := sqrt(x * x + y * y + z * z)
		var ecart_m := Relief.RAYON_M * sqrt((x / l - d[0]) ** 2 + (y / l - d[1]) ** 2 + (z / l - d[2]) ** 2)
		if ecart_m > Morceau.TAILLE_FACE_M / (1 << 13):  # au plus une demi-diagonale
			print("  direction %d : centre du morceau à %.1f m" % [i, ecart_m])
			return false
	return true


## Une marche se voit comme une cassure : l'altitude change d'un coup entre deux points voisins.
## Tous les centimètres, sur du relief accidenté, la pente ne doit pas changer d'un coup.
## Avec le bruit de Godot seul, la cassure vaut 1,7 mm et plus de la moitié des pas sont plats.
func test_pas_de_marches_dans_le_petit_relief() -> bool:
	var relief := Relief.new()
	var pire_m := 0.0
	var essais := 0
	for i in 400:
		var d := _direction(i, 400)
		if relief.altitude_m(d[0], d[1], d[2]) < 5.0:
			continue
		essais += 1
		var avant := 0.0
		var pente := 0.0
		for k in 200:
			var x := d[0] + k * 0.006 / Relief.RAYON_M
			var y := d[1] - k * 0.008 / Relief.RAYON_M
			var l := sqrt(x * x + y * y + d[2] * d[2])
			var h := relief.altitude_m(x / l, y / l, d[2] / l)
			if k > 1:
				pire_m = maxf(pire_m, absf(h - avant - pente))
			pente = h - avant
			avant = h
	return essais > 100 and _proche("pire cassure", pire_m, 0.0, 0.0005)


## Entre deux niveaux de détail, le bord fin s'écarte du bord grossier. La jupe doit couvrir l'écart.
func test_jupe_couvre_les_fentes() -> bool:
	var relief := Relief.new()
	for i in 40:
		var d := _direction(i, 40)
		for niveau in [2, 5, 8, 11, 13]:
			var fin := Morceau.new(Cube.trouver(d[0], d[1], d[2], niveau))
			fin.calculer(relief)
			var profondeur_m := Morceau.JUPE * fin.taille_m / Morceau.COTES
			for c in range(1, 4 * Morceau.POINTS, 1):
				var rang := c % Morceau.POINTS
				if rang % 2 == 0:
					continue
				var milieu := (fin.sommets[Morceau._bord(c - 1)] + fin.sommets[Morceau._bord(c + 1)]) / 2.0
				var fente_m := milieu.distance_to(fin.sommets[Morceau._bord(c)])
				if fente_m > profondeur_m:
					print("  niveau %d : fente de %.1f m, jupe de %.1f m" % [niveau, fente_m, profondeur_m])
					return false
	return true


## Du plan de départ à la planète, et retour : à 22 km, moins d'un millimètre d'écart.
func test_plan_de_depart_aller_retour() -> bool:
	var d := Relief.direction(9500.0, -19800.0)
	var est := d[0] * Relief.RAYON_M
	var nord := (d[1] * Relief.DEPART_Z - d[2] * Relief.DEPART_Y) * Relief.RAYON_M
	return (_proche("longueur", d[0] ** 2 + d[1] ** 2 + d[2] ** 2, 1.0, 1e-9)
			and _proche("est", est, 9500.0, 0.001) and _proche("nord", nord, -19800.0, 0.001))
