extends RefCounted
## Les blocs de pierre et les filons : quelques modèles taillés d'avance, partagés par tout le monde.
## Chacun a ses morceaux, ses fissures, et de quoi dessiner n'importe quelle partie de lui.
## L'origine est au sol, au milieu. Unités : mètres.

const Decoupe := preload("res://sim/decoupe.gd")
const Roche := preload("res://sim/roche.gd")
const Modeles := preload("res://monde/modeles.gd")

const PIERRES := 4
const FILONS := 3
const NB := PIERRES + FILONS
const MORCEAUX := 34  # de pierre, par bloc
const MAILLE_M := 0.13  # finesse des faces
const BOSSES_M := 0.022

const CROUTE := Color(0.86, 0.86, 0.86)
const FRAIS := Color(1.0, 0.98, 0.95)
const FENTE := Color(0.13, 0.12, 0.13)
const VERT := Color(0.30, 0.80, 0.68)  # le cuivre verdit à l'air, et tache la roche autour
const METAL := Color(1.18, 0.60, 0.36)

static var _modeles: Array = []


static func nom(k: int) -> String:
	return "bloc_%d" % k


static func est_filon(k: int) -> bool:
	return k >= PIERRES


## {morceaux, joints, faces} : faces[i] est la liste des faces du morceau i, prêtes à dessiner.
static func modele(k: int) -> Dictionary:
	if _modeles.is_empty():
		for i in NB:
			_modeles.append(_tailler(i))
			Modeles.ajouter(nom(i), dessiner(neuf(i)))
	return _modeles[k]


static func neuf(k: int) -> Roche:
	var m: Dictionary = _modeles[k] if k < _modeles.size() else modele(k)
	return Roche.nouveau(m.morceaux, m.joints)


static func _tailler(k: int) -> Dictionary:
	var h := RandomNumberGenerator.new()
	h.seed = 100 + k
	var demi := Vector3(h.randf_range(0.38, 0.52), h.randf_range(0.37, 0.49), h.randf_range(0.35, 0.43))
	if est_filon(k):
		demi *= 1.02
	var plans: Array[Plane] = []
	var centre := Vector3(0.0, 0.6 * demi.y, 0.0)
	# Des cassures posées autour d'un oeuf : jamais deux faces d'équerre.
	for i in 17:
		var n := Vector3(h.randfn(), 0.8 * h.randfn(), h.randfn()).normalized()
		plans.append(Plane(n, (n * demi).length() * h.randf_range(0.88, 1.12)))
	demi *= 1.12
	# Les grandes fissures : deux ou trois plans qui traversent le bloc.
	var fissures: Array[Plane] = []
	for i in 3 if k % 2 else 2:
		var a := PI * (i + h.randf_range(-0.2, 0.2)) / 3.0
		fissures.append(Plane(Vector3(cos(a), h.randf_range(-0.35, 0.35), sin(a)).normalized(), h.randf_range(-0.09, 0.09)))
	# Le filon est une lame penchée. Ses morceaux sont petits.
	var lame := Plane(Vector3(h.randfn(), h.randf_range(0.2, 0.6), h.randfn()).normalized(), 0.04)
	var germes := PackedVector3Array()
	var cuivre := {}
	if est_filon(k):
		var u := lame.normal.cross(Vector3.RIGHT).normalized()
		var v := lame.normal.cross(u)
		for i in range(-2, 3):
			for j in 2:
				var g := lame.normal * lame.d + u * 0.10 * (i + h.randf_range(-0.2, 0.2)) + v * (0.10 * (j - 0.5) + 0.05 * sin(i * 1.3 + k))
				if _dedans(plans, demi, g) < -0.02:
					cuivre[germes.size()] = true
					germes.append(g)
					# De la roche de part et d'autre, pour que la lame reste mince.
					for s: float in [-0.08, 0.08]:
						if (i + j) % 2 and _dedans(plans, demi, g + lame.normal * s) < -0.02:
							germes.append(g + lame.normal * s)
		for i in 9:
			var g := lame.normal * lame.d + (u * 0.33 * cos(i * TAU / 9.0) + v * 0.19 * sin(i * TAU / 9.0))
			if _dedans(plans, demi, g) < -0.02:
				germes.append(g)
	# Chaque germe de plus est le mieux écarté des autres parmi quelques tirages : des morceaux de taille voisine.
	while germes.size() < MORCEAUX + cuivre.size():
		var mieux := Vector3.ZERO
		var large := -INF
		for e in 24:
			var g := Vector3(h.randf_range(-1, 1) * demi.x, h.randf_range(-1, 1) * demi.y, h.randf_range(-1, 1) * demi.z)
			if _dedans(plans, demi, g) > -0.05:
				continue
			var l := INF
			for a in germes:
				l = minf(l, a.distance_to(g))
			if l > large:
				large = l
				mieux = g
		germes.append(mieux)
	var cellules := Decoupe.decouper(demi, plans, germes)
	var morceaux: Array[Dictionary] = []
	var joints: Array[Dictionary] = []
	var cote := func(i: int) -> int:
		var c := 0
		for f in fissures.size():
			c |= int(fissures[f].distance_to(germes[i]) > 0.0) << f
		return c
	for i in cellules.size():
		var v := Decoupe.volume(cellules[i])
		var points := PackedVector3Array()
		for f: Dictionary in cellules[i]:
			for p: Vector3 in f.points:
				points.append(p + centre)
		morceaux.append({"centre": Vector3(v.x, v.y, v.z) + centre, "volume_m3": v.w, "matiere": Roche.CUIVRE if i in cuivre else Roche.PIERRE, "points": points})
	var bruit := FastNoiseLite.new()
	bruit.seed = k
	bruit.frequency = 1.7
	var faces := []
	for i in cellules.size():
		var miennes := []
		var aire_sol := 0.0
		for f: Dictionary in cellules[i]:
			var aire := Decoupe.aire_m2(f.points)
			if aire < 1e-5:
				continue
			var pts := PackedVector3Array()
			for p: Vector3 in f.points:
				pts.append(p + centre)
			var joint := -1
			if f.voisin > i:
				var fissure: bool = cote.call(i) != cote.call(f.voisin)
				var g := Roche.FISSURE_J_M2 if fissure else Roche.ROCHE_J_M2
				if (i in cuivre) != (f.voisin in cuivre):
					g = minf(g, Roche.CONTACT_J_M2)
				elif i in cuivre:
					g = Roche.CONTACT_J_M2
				joint = joints.size()
				joints.append({"a": i, "b": f.voisin, "aire": aire, "centre": Decoupe.milieu(pts), "normale": f.normale, "points": pts,
						"solidite_j": g * aire, "fissure": fissure})
			elif f.voisin >= 0:
				for j in joints.size():
					if joints[j].a == f.voisin and joints[j].b == i:
						joint = j
			if f.voisin < 0 and Decoupe.milieu(pts).y < 0.02:
				aire_sol += aire
			miennes.append(_preparer(pts, f.normale, f.voisin, joint, i in cuivre, bruit, centre, lame, est_filon(k), cellules[i]))
		if aire_sol > 1e-3:
			var c: Vector3 = morceaux[i].centre
			c.y = minf(c.y, 0.0)
			joints.append({"a": i, "b": Roche.SOL, "aire": aire_sol, "centre": c, "normale": Vector3.UP,
					"points": PackedVector3Array([c + Vector3(0.05, 0, 0), c + Vector3(-0.03, 0, -0.05), c + Vector3(-0.03, 0, 0.05)]),
					"solidite_j": Roche.TERRE_J_M2 * aire_sol, "fissure": false})
		faces.append(miennes)
	Roche.relier(joints)
	return {"morceaux": morceaux, "joints": joints, "faces": faces}


static func _dedans(plans: Array[Plane], demi: Vector3, p: Vector3) -> float:
	var d := maxf(absf(p.x) - demi.x, maxf(absf(p.y) - demi.y, absf(p.z) - demi.z))
	for q in plans:
		d = maxf(d, q.distance_to(p))
	return d


## La même bosse pour tous ceux qui partagent ce point : les morceaux s'emboîtent sans trou.
static func _bosse(p: Vector3, b: FastNoiseLite) -> Vector3:
	return p + Vector3(b.get_noise_3dv(p * 2.0), b.get_noise_3dv(p * 2.0 + Vector3(9, 4, 1)), b.get_noise_3dv(p * 2.0 + Vector3(2, 7, 5))) * BOSSES_M * 2.0


static func _preparer(pts: PackedVector3Array, n: Vector3, voisin: int, joint: int, metal: bool, b: FastNoiseLite, centre: Vector3, lame: Plane, filon: bool, cellule: Array) -> Dictionary:
	var c := Decoupe.milieu(pts)
	var bord := PackedVector3Array()
	var cotes := PackedInt32Array()  # de quel côté du polygone vient chaque point
	for i in pts.size():
		var a := pts[i]
		var z := pts[(i + 1) % pts.size()]
		var nb := maxi(1, ceili(a.distance_to(z) / MAILLE_M))
		for q in nb:
			bord.append(a.lerp(z, float(q) / nb))
			cotes.append(i)
	var anneaux := clampi(ceili(sqrt(Decoupe.aire_m2(pts)) / (2.0 * MAILLE_M)), 1, 4)
	var points := PackedVector3Array([c])
	for r in range(1, anneaux + 1):
		for p in bord:
			points.append(c.lerp(p, float(r) / anneaux))
	var bosses := PackedVector3Array()
	for p in points:
		bosses.append(_bosse(p, b))
	var indices := PackedInt32Array()
	var m := bord.size()
	for i in m:
		var s := (i + 1) % m
		indices.append_array([0, 1 + s, 1 + i])
		for r in range(1, anneaux):
			var a := 1 + (r - 1) * m
			var z := a + m
			indices.append_array([a + i, z + s, z + i, a + i, a + s, z + s])
	var normales := PackedVector3Array()
	normales.resize(points.size())
	for t in range(0, indices.size(), 3):
		var w := (bosses[indices[t + 2]] - bosses[indices[t]]).cross(bosses[indices[t + 1]] - bosses[indices[t]])
		for q in 3:
			normales[indices[t + q]] += w
	for i in normales.size():
		normales[i] = normales[i].normalized()
	# Le voisin d'en face, côté par côté : c'est là que courent les fissures visibles.
	var vers := PackedInt32Array()
	for i in pts.size():
		var milieu := 0.5 * (pts[i] + pts[(i + 1) % pts.size()]) - centre
		var v := -1
		for f: Dictionary in cellule:
			if f.voisin >= 0 and f.voisin != voisin and absf(f.normale.dot(milieu - f.points[0])) < 1e-4:
				v = f.voisin
		vers.append(v)
	var croute := PackedColorArray()
	var frais := PackedColorArray()
	for p in points:
		var tache := b.get_noise_3dv(p * 3.0 + Vector3(5, 5, 5))
		var ombre := 0.80 + 0.14 * clampf(p.y / 0.9, 0.0, 1.0) + 0.10 * tache
		var dehors := CROUTE * ombre / 0.86
		var dedans := FRAIS * (0.95 + 0.12 * tache)
		if metal:
			dehors = METAL.lerp(VERT, smoothstep(-0.15, 0.35, tache)) * (0.85 + 0.3 * tache)
			dedans = METAL * (1.0 + 0.25 * tache)
		elif filon:
			var pres := 1.0 - smoothstep(0.03, 0.26 + 0.25 * tache, absf(lame.distance_to(p - centre)))
			dehors = dehors.lerp(VERT * ombre, 0.75 * pres)
			dedans = dedans.lerp(VERT, 0.25 * pres)
		dehors.a = 1.0
		dedans.a = 1.0
		croute.append(dehors)
		frais.append(dedans)
	return {"voisin": voisin, "joint": joint, "normale": n, "points": bosses, "normales": normales, "croute": croute, "frais": frais,
			"indices": indices, "bord": bosses.slice(points.size() - m), "cotes": cotes, "vers": vers, "centre": bosses[0]}


## Le dessin d'un bloc dans son état : faces visibles, et un trait sombre le long des fissures.
static func dessiner(r: Roche) -> ArrayMesh:
	var faces: Array = _modeles[_rang(r)].faces
	var points := PackedVector3Array()
	var normales := PackedVector3Array()
	var couleurs := PackedColorArray()
	var indices := PackedInt32Array()
	var la := {}
	for i in r.presents:
		la[i] = true
	var par_couple := {}
	for j in r.joints.size():
		par_couple[Vector2i(r.joints[j].a, r.joints[j].b)] = j
		par_couple[Vector2i(r.joints[j].b, r.joints[j].a)] = j
	for i in r.presents:
		for f: Dictionary in faces[i]:
			var dehors: bool = f.voisin < 0
			if not dehors and f.voisin in la and not r.rompu(f.joint):
				continue
			var base := points.size()
			points.append_array(f.points)
			normales.append_array(f.normales)
			couleurs.append_array(f.croute if dehors else f.frais)
			for q: int in f.indices:
				indices.append(base + q)
			_tracer(r, i, f, la, par_couple, points, normales, couleurs, indices)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = points
	t[Mesh.ARRAY_NORMAL] = normales
	t[Mesh.ARRAY_COLOR] = couleurs
	t[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return mesh


static func _rang(r: Roche) -> int:
	for k in _modeles.size():
		if is_same(_modeles[k].morceaux, r.morceaux):
			return k
	return 0


## Chaque morceau dessine sa moitié de la fente. Elle s'élargit avec ce que le joint a reçu.
static func _tracer(r: Roche, i: int, f: Dictionary, la: Dictionary, par_couple: Dictionary, points: PackedVector3Array, normales: PackedVector3Array, couleurs: PackedColorArray, indices: PackedInt32Array) -> void:
	var bord: PackedVector3Array = f.bord
	var m := bord.size()
	for q in m:
		var v: int = f.vers[f.cotes[q]]
		if v < 0 or v not in la:
			continue
		var j: int = par_couple.get(Vector2i(i, v), -1)
		if j < 0:
			continue
		var usure := r.usure(j)
		var large := 0.0
		if r.joints[j].fissure:
			large = 0.006 + 0.012 * usure
		elif usure > 0.04:
			large = 0.002 + 0.013 * usure
		if large == 0.0:
			continue
		var a := bord[q]
		var z := bord[(q + 1) % m]
		var n: Vector3 = f.normale
		var s := points.size()
		for p: Vector3 in [a, z]:
			# Irrégulière, mais pareille aux deux bouts qui se touchent.
			var l := large * (0.55 + 0.9 * fposmod(sin(p.x * 91.7 + p.y * 47.3 + p.z * 63.1) * 437.5, 1.0))
			points.append(p + n * 0.004)
			points.append(p.move_toward(f.centre, l) + n * 0.004)
			for w in 2:
				normales.append(n)
				couleurs.append(FENTE)
		indices.append_array([s, s + 3, s + 2, s, s + 1, s + 3])
