extends RefCounted
## Les mondes tirés au hasard : mêmes réglages, même monde, et tout se rejoint à pied.
## Les arbres et les rochers ne comptent pas : on ne regarde que le sol.

const Relief := preload("res://monde/relief.gd")
const Archipel := preload("res://monde/archipel.gd")
const Biomes := preload("res://monde/biomes.gd")
const Reglages := preload("res://monde/reglages.gd")
const Grottes := preload("res://monde/grottes.gd")
const Semis := preload("res://monde/semis.gd")
const Cube := preload("res://monde/cube.gd")

const PAS_M := 4.0
const PENTE_MAX := 0.9  # 42 degrés, un peu moins que les 45 que le joueur sait monter
const ESSAIS_MAX := 60000


func _sol(relief: Relief, ou: Vector2) -> float:
	var d := Relief.direction(ou.x, ou.y)
	return relief.altitude_m(d[0], d[1], d[2])


## Cherche un trajet à pied de a à b, sans nager. Renvoie le nombre de cases visitées, ou -1.
func _marcher(relief: Relief, a: Vector2, b: Vector2, arrivee_m := 7.0) -> int:
	var hauteurs := {}
	var haut := func(c: Vector2i) -> float:
		if c not in hauteurs:
			hauteurs[c] = _sol(relief, Vector2(c) * PAS_M)
		return hauteurs[c]
	var debut := Vector2i((a / PAS_M).round())
	# Des files par distance au but : la plus prometteuse d'abord.
	var files: Array[Array] = []
	files.resize(4096)
	var vus := {debut: true}
	files[0] = [debut]
	var rang := 0
	var visites := 0
	while rang < files.size() and visites < ESSAIS_MAX:
		if files[rang].is_empty():
			rang += 1
			continue
		var c: Vector2i = files[rang].pop_back()
		visites += 1
		if (Vector2(c) * PAS_M).distance_to(b) < arrivee_m:
			return visites
		for i in range(-1, 2):
			for j in range(-1, 2):
				var n := c + Vector2i(i, j)
				if n in vus:
					continue
				var long := PAS_M * Vector2(i, j).length()
				if haut.call(n) < -0.5 or absf(haut.call(n) - haut.call(c)) > PENTE_MAX * long:
					continue
				# Un mur mince entre deux cases ?
				var milieu := _sol(relief, 0.5 * PAS_M * Vector2(c + n))
				if absf(milieu - haut.call(c)) > PENTE_MAX * 0.5 * long + 0.3 or absf(milieu - haut.call(n)) > PENTE_MAX * 0.5 * long + 0.3:
					continue
				vus[n] = true
				var k := clampi(int((Vector2(n) * PAS_M).distance_to(b) / PAS_M), 0, files.size() - 1)
				if files[k] == null:
					files[k] = []
				files[k].append(n)
				rang = mini(rang, k)
	return -1


func _tout_accessible(graine: int) -> bool:
	var relief := Relief.new(graine)
	var ok := true
	var a := relief.archipel
	var buts := {"cale": a.cale, "sommet": a.sommet}
	for i in a.regions.size():
		buts["milieu %d" % i] = a.traces[1 + i][-1]
	for i in relief.grottes.liste.size():
		buts["grotte %d" % i] = relief.grottes.liste[i].ou - relief.grottes.liste[i].sens * 6.0
	for i in relief.geants.size():
		if relief.geants[i].length() < Archipel.ILE_M:
			buts["arbre géant %d" % i] = relief.geants[i]
	# Le sommet de trois tours par région de piliers.
	for region in a.regions:
		if region.milieu != Archipel.CIEL:
			continue
		var maille := Vector2i((region.ou / Biomes.MAILLE_CIEL_M).floor())
		for k in 3:
			var t := relief.biomes.tour(maille + Vector2i(k - 1, k % 2), Biomes.MAILLE_CIEL_M)
			if t.w > 0.0:
				buts["tour de %.0f m, %d" % [t.w, k]] = Vector2(t.x, t.y)
	for nom: String in buts:
		var but: Vector2 = buts[nom] if buts[nom] is Vector2 else Vector2(buts[nom].x, buts[nom].y)
		# À partir du but : s'il est enfermé, on le sait tout de suite.
		if _marcher(relief, but, Vector2(20.0, 0.0), 12.0) < 0:
			print("  graine %d : %s inaccessible, en %s, à %.0f m d'altitude" % [graine, nom, but, _sol(relief, but)])
			ok = false
	return ok


func test_tout_accessible_monde_8() -> bool:
	return _tout_accessible(8)


func test_tout_accessible_monde_21() -> bool:
	return _tout_accessible(21)


func test_tout_accessible_monde_1234() -> bool:
	return _tout_accessible(1234)


func test_tout_accessible_monde_777() -> bool:
	return _tout_accessible(777)


## Chaque monde a la plage, la montagne, ses milieux et les terres du large, sans qu'elles se touchent.
func test_regles_de_chaque_monde() -> bool:
	var ok := true
	for graine in 200:
		var a := Archipel.new(Reglages.new(graine))
		for region in a.regions:
			if absf(wrapf(atan2(region.ou.x, region.ou.y) - a.plage_azimut, -PI, PI)) < 0.7:
				print("  graine %d : un milieu devant la plage" % graine)
				ok = false
		var liste := a.terres.duplicate()
		liste.append({"ou": Vector2.ZERO, "rayon": 1.1 * Archipel.ILE_M})
		liste.append({"ou": a.ile2, "rayon": Archipel.ILE2_RAYON_M})
		for i in liste.size():
			for j in i:
				var libre: float = (liste[i].ou as Vector2).distance_to(liste[j].ou) - 1.17 * (liste[i].rayon + liste[j].rayon)
				if libre < 0.0:
					print("  graine %d : deux terres se touchent, %.0f m" % [graine, libre])
					ok = false
	return ok


func test_meme_graine_meme_decor() -> bool:
	var id := Cube.trouver(0.0, Relief.DEPART_Y, Relief.DEPART_Z, Semis.NIVEAU) + Vector4i(0, 0, 3, 2)
	var a := Semis.new(Relief.new(8)).semer(id)
	var b := Semis.new(Relief.new(8)).semer(id)
	var autre := Semis.new(Relief.new(9)).semer(id)
	return a.pieces.size() > 5 and a.pieces == b.pieces and a.pieces != autre.pieces


## Une grotte reste sous le sol : au moins 3 m de roche au-dessus du couloir, une fois l'entrée passée.
func test_grottes_sous_le_sol() -> bool:
	var ok := true
	for graine in [8, 21, 1234]:
		var relief := Relief.new(graine)
		ok = ok and relief.grottes.liste.size() >= 2
		for g in relief.grottes.liste:
			for i in range(9, g.points.size()):
				var p: Vector3 = g.points[i]
				var roche := _sol(relief, Vector2(p.x, p.y)) - p.z - 3.2
				if roche < 3.0:
					print("  graine %d : %.1f m de roche au point %d" % [graine, roche, i])
					ok = false
	return ok


## On marche dans le couloir : ses faces regardent vers l'intérieur, sinon on passe à travers le sol.
func test_grottes_tournees_vers_l_interieur() -> bool:
	var g: Dictionary = Relief.new(8).grottes.liste[0]
	var m := Grottes.maillage(g, func(est: float, nord: float, altitude: float) -> Vector3: return Vector3(est, altitude, -nord))
	var faces := PackedVector3Array()
	for i: int in m.indices:
		faces.append(m.sommets[i])
	var sols := 0
	for i in range(0, faces.size(), 3):
		# Dans Godot, une face se voit du côté où ses sommets tournent dans le sens des aiguilles.
		var normale := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		if absf(normale.y) > 0.95 and faces[i].y < (g.points[5] as Vector3).z + 0.01 and i < 18 * 6 * 6:
			if normale.y < 0.0:
				return false
			sols += 1
	return sols > 10


## Le levier de chaque jardin : ses ballons portent plus que son poids.
func test_jardins_portes() -> bool:
	# Quatorze ellipsoïdes de 5,54 m de rayon et 13,75 m de haut, comme la poche du modèle.
	# 4/3 pi x 5,54 x 5,54 x 6,875 = 883,9 m3. Air 1,2 kg/m3, hydrogène 0,085 : 1,115 kg portés par m3.
	# 14 x 883,9 x 1,115 = 13 797 kg. Tapis : pi x 12 x 12 x 30 kg/m2 = 13 572 kg.
	var porte_kg := Semis.BALLONS * 4.0 / 3.0 * PI * 5.54 * 5.54 * 6.875 * 1.115
	var poids_kg := PI * 12.0 * 12.0 * 30.0
	print("       jardin : %.0f kg portés, %.0f kg à porter" % [porte_kg, poids_kg])
	return absf(porte_kg - 13797.0) < 100.0 and poids_kg < porte_kg


## L'eau commande : un désert n'est jamais au bord d'un lac, un marais n'en est jamais loin.
func test_milieux_suivent_l_eau() -> bool:
	var relief := Relief.new(8)
	var deserts := 0
	for c in relief.cellules.liste:
		if is_finite(c.plan.x):
			continue
		if c.milieu == Archipel.ROUGE:
			deserts += 1
			if c.pas_de_l_eau < 2:
				return false
		elif c.milieu == Archipel.MARAIS and c.pas_de_l_eau != 1:
			return false
	return deserts > 100


## Un chemin s'arrête au premier qu'il rencontre : deux chemins ne se touchent qu'au bout de l'un d'eux.
func test_chemins_sans_croisement() -> bool:
	var ok := true
	for graine in [8, 21, 777, 1234]:
		var traces := Relief.new(graine).archipel.traces
		for i in traces.size():
			for j in i:
				for a in range(6, traces[i].size() - 7):
					for b in range(6, traces[j].size() - 7):
						var p := traces[i]
						var q := traces[j]
						if absf(p[a].x - q[b].x) > 20.0 or absf(p[a].y - q[b].y) > 20.0:
							continue
						if Geometry2D.segment_intersects_segment(Vector2(p[a].x, p[a].y), Vector2(p[a + 1].x, p[a + 1].y), Vector2(q[b].x, q[b].y), Vector2(q[b + 1].x, q[b + 1].y)) != null:
							print("  graine %d : les chemins %d et %d se croisent en %s" % [graine, j, i, p[a]])
							ok = false
	return ok


## Des points d'intérêt partout sur la terre ferme, jamais deux côte à côte, jamais très loin du suivant.
func test_points_d_interet_bien_repartis() -> bool:
	var relief := Relief.new(8)
	var nus := 0
	var pris := {}
	for d in relief.interets:
		pris[d] = true
	for c in relief.cellules.liste:
		if c.eau or is_finite(c.plan.x):
			continue
		var voisins := 0
		for j in c.voisines:
			voisins += int(relief.cellules.liste[j].d in pris)
		if c.d in pris and voisins > 0:
			print("  deux points d'intérêt dans des cellules voisines")
			return false
		nus += int(c.d not in pris and voisins == 0)
	return relief.interets.size() > 1000 and nus < 20
