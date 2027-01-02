extends RefCounted
## Les blocs de pierre et les filons : quelques modèles taillés d'avance, partagés par tout le monde.
## Chacun a ses morceaux, ses fissures, et de quoi dessiner n'importe quelle partie de lui.
## L'origine est au sol, au milieu. Unités : mètres.
##
## Les gros rochers ont des morceaux de 200 kg. Un morceau détaché et trop gros se recoupe quand on le
## frappe : il devient un modèle de plus, taillé à ce moment-là et toujours pareil (voir `recoupe`).

const Decoupe := preload("res://sim/decoupe.gd")
const Roche := preload("res://sim/roche.gd")
const Modeles := preload("res://monde/modeles.gd")
const Grottes := preload("res://monde/grottes.gd")

const PIERRES := 4
const FILONS := 3
const NB := PIERRES + FILONS
const GROS := 3
const PAROI := NB + GROS  # un filon sorti de la paroi d'un couloir : son dos est à z = 0, son milieu à mi-hauteur
const PAROIS := 2
const BOUCHON := PAROI + PAROIS  # il ferme un couloir de grotte sur toute sa section, z le long du couloir
const TOUS := BOUCHON + 1
const BOUCHON_M := 1.0  # d'épaisseur : plus, et les déblais rempliraient le couloir
const GROS_GERMES := 84
const TROP_GROS_M3 := 0.028  # 70 kg : au-delà, un morceau seul se recoupe
const RECOUPE := 1000  # rang d'un morceau recoupé : RECOUPE x (rang du bloc + 1) + numéro du morceau
const RECOUPE_KG := 20.0  # ce que pèse à peu près chacun de ses morceaux
const MORCEAUX := 34  # de pierre, par bloc
const MAILLE_M := 0.13  # finesse des faces
const BOSSES_M := 0.022

const CROUTE := Color(0.86, 0.86, 0.86)
const FRAIS := Color(1.0, 0.98, 0.95)
const FENTE := Color(0.13, 0.12, 0.13)
const ECRASE := Color(0.93, 0.90, 0.84)
const VERT := Color(0.30, 0.80, 0.68)  # le cuivre verdit à l'air, et tache la roche autour
const METAL := Color(1.18, 0.60, 0.36)

static var _modeles := {}


static func nom(k: int) -> String:
	return "bloc_%d" % k


static func est_filon(k: int) -> bool:
	return k >= PIERRES


static func est_gros(k: int) -> bool:
	return k >= NB and k < RECOUPE


## {morceaux, joints, faces, couples, rayon_m} : faces[i] est la liste des faces du morceau i, prêtes à dessiner.
static func modele(k: int) -> Dictionary:
	if _modeles.is_empty():
		# Chacun sur son fil : ils ne partagent rien.
		var tailles := []
		tailles.resize(TOUS)
		var travail := WorkerThreadPool.add_group_task(func(i: int) -> void:
			tailles[i] = _tailler(i) if i < NB else _tailler_gros(i) if i < PAROI else _tailler_paroi(i) if i < BOUCHON else _tailler_bouchon(), TOUS, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(travail)
		for i in TOUS:
			_modeles[i] = tailles[i]
			Modeles.ajouter(nom(i), dessiner(neuf(i), i))
	if k not in _modeles:
		_modeles[k] = _recouper(k)
	return _modeles[k]


static func neuf(k: int) -> Roche:
	var m: Dictionary = _modeles[k] if k in _modeles else modele(k)
	var r := Roche.nouveau(m.morceaux, m.joints)
	r.ecrase_j = Roche.ECRASE_MASSE_J if est_gros(k) else 0.0
	return r


## Le rang de ce morceau une fois recoupé, ou -1 s'il est assez petit.
static func recoupe(k: int, morceau: int) -> int:
	return RECOUPE * (k + 1) + morceau if k < RECOUPE and modele(k).morceaux[morceau].volume_m3 > TROP_GROS_M3 else -1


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
	return _assembler({"cellules": Decoupe.decouper(demi, plans, germes), "germes": germes, "cuivre": cuivre, "centre": centre, "fissures": fissures,
			"lame": lame, "filon": est_filon(k), "graine": k, "maille_m": MAILLE_M, "sol": func(c: Vector3, _n: Vector3) -> bool: return c.y < 0.02})


## Trois à cinq mètres, à moitié enterré. Le minerai y court en ruban, à fleur de roche.
static func _tailler_gros(k: int) -> Dictionary:
	var h := RandomNumberGenerator.new()
	h.seed = 500 + k
	var demi: Vector3 = [Vector3(1.75, 1.45, 1.5), Vector3(2.3, 1.3, 1.6), Vector3(1.6, 2.1, 1.5)][k - NB]
	var plans: Array[Plane] = []
	var centre := Vector3(0.0, 0.62 * demi.y, 0.0)
	for i in 20:
		var n := Vector3(h.randfn(), 0.8 * h.randfn(), h.randfn()).normalized()
		plans.append(Plane(n, (n * demi).length() * h.randf_range(0.88, 1.08)))
	plans.append(Plane(Vector3.DOWN, centre.y + 0.25))
	demi *= 1.1
	var fissures: Array[Plane] = []
	for i in 4:
		var a := PI * (i + h.randf_range(-0.2, 0.2)) / 4.0
		fissures.append(Plane(Vector3(cos(a), h.randf_range(-0.5, 0.5), sin(a)).normalized(), h.randf_range(-0.5, 0.5)))
	var lame := Plane(Vector3(h.randfn(), h.randf_range(0.7, 1.4), h.randfn()).normalized(), h.randf_range(0.0, 0.25))
	var germes := PackedVector3Array()
	var cuivre := {}
	_semer_ruban(h, plans, demi, lame, germes, cuivre)
	_semer(h, plans, demi, germes, germes.size() + GROS_GERMES, 0.1)
	return _assembler({"cellules": Decoupe.decouper(demi, plans, germes), "germes": germes, "cuivre": cuivre, "centre": centre, "fissures": fissures,
			"lame": lame, "filon": true, "graine": k, "maille_m": 0.2, "sol": func(c: Vector3, n: Vector3) -> bool: return c.y < -0.2 and n.y < -0.5})


## Une lentille de roche et de minerai qui sort de la paroi.
static func _tailler_paroi(k: int) -> Dictionary:
	var h := RandomNumberGenerator.new()
	h.seed = 700 + k
	var demi := Vector3(1.5, 0.95, 0.42)
	var plans: Array[Plane] = [Plane(Vector3.FORWARD, 0.06)]
	for i in 16:
		var n := Vector3(h.randfn(), h.randfn(), 0.25 + absf(h.randfn())).normalized()
		plans.append(Plane(n, (n * demi).length() * h.randf_range(0.88, 1.06)))
	var fissures: Array[Plane] = []
	for i in 3:
		fissures.append(Plane(Vector3(1.0, h.randf_range(-0.6, 0.6), 0.0).normalized(), 0.55 * (i - 1)))
	var lame := Plane(Vector3(h.randf_range(-0.25, 0.25), 1.0, h.randf_range(-0.2, 0.2)).normalized(), h.randf_range(-0.15, 0.15))
	var germes := PackedVector3Array()
	var cuivre := {}
	# La veine court sur toute la longueur, à fleur de paroi.
	var x := -0.9 * demi.x
	while x < 0.9 * demi.x:
		var g := Vector3(x, (lame.d - lame.normal.x * x) / lame.normal.y, 0.6)
		while g.z > 0.1 and _dedans(plans, demi, g) > -0.09:
			g.z -= 0.02
		if _dedans(plans, demi, g) < -0.05:
			cuivre[germes.size()] = true
			germes.append(g)
			for s: float in [-0.07, 0.07]:
				germes.append(g + lame.normal * s)
		x += h.randf_range(0.22, 0.34)
	_semer(h, plans, demi, germes, germes.size() + 22, 0.06)
	return _assembler({"cellules": Decoupe.decouper(demi, plans, germes), "germes": germes, "cuivre": cuivre, "centre": Vector3.ZERO, "fissures": fissures,
			"lame": lame, "filon": true, "graine": k, "maille_m": 0.2, "tient_j_m2": Roche.CONTACT_J_M2, "sol": func(_c: Vector3, n: Vector3) -> bool: return n.z < -0.9})


## Un pan de montagne tombé dans le couloir. Il tient par les parois.
static func _tailler_bouchon() -> Dictionary:
	var h := RandomNumberGenerator.new()
	h.seed = 900
	var haut := Grottes.HAUT_M
	var bas := Grottes.MILIEU_Y * haut
	var demi := Vector3(1.05 * Grottes.LARGE_M, 1.03 * (haut - bas), 0.5 * BOUCHON_M)
	var plans: Array[Plane] = [Plane(Vector3.DOWN, bas + 0.02)]
	# Le tour du couloir, à peine plus grand : pas de jour entre le bouchon et la paroi.
	for i in range(-2, 12):
		var a := TAU * i / 18.0
		var ici := Vector3(Grottes.LARGE_M * cos(a), (haut - bas) * sin(a), 0.0)
		var n := Vector3(cos(a) / Grottes.LARGE_M, sin(a) / (haut - bas), 0.0).normalized()
		plans.append(Plane(n, n.dot(ici) * 1.03))
	# Deux faces irrégulières.
	for cote: float in [-1.0, 1.0]:
		for i in 4:
			var n := Vector3(h.randf_range(-0.3, 0.3), h.randf_range(-0.3, 0.3), cote).normalized()
			plans.append(Plane(n, 0.5 * BOUCHON_M * h.randf_range(0.85, 1.0)))
	var fissures: Array[Plane] = []
	for i in 4:
		var a := PI * (i + h.randf_range(-0.2, 0.2)) / 4.0
		fissures.append(Plane(Vector3(cos(a), sin(a), h.randf_range(-0.3, 0.3)).normalized(), h.randf_range(-0.4, 0.4)))
	var lame := Plane(Vector3(0.4, 1.0, 0.1).normalized(), 0.1)
	var germes := PackedVector3Array()
	var cuivre := {}
	_semer_ruban(h, plans, demi, lame, germes, cuivre)
	_semer(h, plans, demi, germes, germes.size() + 46, 0.1)
	return _assembler({"cellules": Decoupe.decouper(demi, plans, germes), "germes": germes, "cuivre": cuivre, "centre": Vector3(0.0, bas, 0.0), "fissures": fissures,
			"lame": lame, "filon": true, "graine": 90, "maille_m": 0.2, "tient_j_m2": Roche.CONTACT_J_M2, "sol": func(_c: Vector3, n: Vector3) -> bool: return absf(n.z) < 0.5})


## Le minerai suit la lame, juste sous la surface, et s'interrompt par endroits. De la roche de part et d'autre : il reste mince.
static func _semer_ruban(h: RandomNumberGenerator, plans: Array[Plane], demi: Vector3, lame: Plane, germes: PackedVector3Array, cuivre: Dictionary) -> void:
	var u := lame.normal.cross(Vector3.RIGHT).normalized()
	var v := lame.normal.cross(u)
	var a := h.randf_range(0.0, TAU)
	var fin := a + TAU - 0.3
	var trou := h.randf_range(0.0, TAU)
	while a < fin:
		var sens := u * cos(a) + v * sin(a)
		var loin := 0.0
		while _dedans(plans, demi, lame.normal * lame.d + sens * (loin + 0.05)) < 0.0:
			loin += 0.05
		a += 0.36 / maxf(0.5, loin) * h.randf_range(0.85, 1.15)
		if sin(a * 2.0 + trou) > 0.1:
			continue
		var g := lame.normal * lame.d + sens * (loin - 0.14)
		cuivre[germes.size()] = true
		germes.append(g)
		for s: float in [-0.06, 0.06]:
			if _dedans(plans, demi, g + lame.normal * s) < -0.02:
				germes.append(g + lame.normal * s)
		germes.append(g - sens * 0.24)


## Un gros morceau taillé à son tour. Il garde sa place et ses faces : rien ne bouge quand il se recoupe.
static func _recouper(k: int) -> Dictionary:
	@warning_ignore("integer_division")
	var mere := modele(k / RECOUPE - 1)
	var morceau: Dictionary = mere.morceaux[k % RECOUPE]
	var centre: Vector3 = morceau.centre
	var h := RandomNumberGenerator.new()
	h.seed = k
	var plans: Array[Plane] = []
	var dehors := {}  # le plan de chaque face qui était dehors, pour lui garder sa croûte
	for f: Dictionary in mere.faces[k % RECOUPE]:
		plans.append(Plane(f.normale, f.normale.dot(f.plat - centre)))
		dehors[plans.size() - 1] = f.voisin < 0
	var demi := Vector3.ZERO
	for p: Vector3 in morceau.points:
		demi = demi.max((p - centre).abs() + Vector3.ONE * 0.01)
	var germes := PackedVector3Array()
	_semer(h, plans, demi, germes, clampi(roundi(morceau.volume_m3 * Roche.MASSE_VOLUMIQUE_KG_M3[morceau.matiere] / RECOUPE_KG), 3, 16), 0.02)
	return _assembler({"cellules": Decoupe.decouper(demi, plans, germes), "germes": germes, "cuivre": {}, "centre": centre, "fissures": [] as Array[Plane],
			"lame": Plane(Vector3.UP, 100.0), "filon": false, "graine": 0, "maille_m": MAILLE_M, "sol": func(_c: Vector3, _n: Vector3) -> bool: return false,
			"plans": plans, "dehors": dehors, "volume_m3": morceau.volume_m3})


## Chaque germe de plus est le mieux écarté des autres parmi quelques tirages : des morceaux de taille voisine.
static func _semer(h: RandomNumberGenerator, plans: Array[Plane], demi: Vector3, germes: PackedVector3Array, nb: int, bord_m: float) -> void:
	var rates := 0
	while germes.size() < nb and rates < 200:
		var mieux := Vector3.ZERO
		var large := -INF
		for e in 24:
			var g := Vector3(h.randf_range(-1, 1) * demi.x, h.randf_range(-1, 1) * demi.y, h.randf_range(-1, 1) * demi.z)
			if _dedans(plans, demi, g) > -bord_m:
				continue
			var l := INF
			for a in germes:
				l = minf(l, a.distance_to(g))
			if l > large:
				large = l
				mieux = g
		if large > -INF:
			germes.append(mieux)
		else:
			rates += 1
			bord_m *= 0.8


## Des cellules aux morceaux, aux joints et aux faces à dessiner.
static func _assembler(t: Dictionary) -> Dictionary:
	var cellules: Array = t.cellules
	var germes: PackedVector3Array = t.germes
	var cuivre: Dictionary = t.cuivre
	var centre: Vector3 = t.centre
	var fissures: Array[Plane] = t.fissures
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
		morceaux.append({"centre": Vector3(v.x, v.y, v.z) + centre, "volume_m3": v.w, "matiere": Roche.CUIVRE if i in cuivre else Roche.PIERRE, "points": points,
				"cellule": cellules[i], "origine": centre})
	if t.has("volume_m3"):
		# La taille perd parfois un éclat trop mince pour faire une face : les autres se le partagent.
		var total := 0.0
		for m in morceaux:
			total += m.volume_m3
		for m in morceaux:
			m.volume_m3 *= t.volume_m3 / total
	var bruit := FastNoiseLite.new()
	bruit.seed = t.graine
	bruit.frequency = 1.7
	var faces := []
	var couples := {}  # les deux morceaux -> leur joint
	var rayon := 0.0
	for i in cellules.size():
		var miennes := []
		var aire_sol := 0.0
		var assise := PackedVector3Array()  # la plus grande face qui tient à la montagne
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
				couples[Vector2i(i, f.voisin)] = joint
				couples[Vector2i(f.voisin, i)] = joint
				joints.append({"a": i, "b": f.voisin, "aire": aire, "centre": Decoupe.milieu(pts), "normale": f.normale, "points": pts,
						"solidite_j": g * aire, "fissure": fissure})
			elif f.voisin >= 0:
				joint = couples.get(Vector2i(i, f.voisin), -1)
			if f.voisin < 0 and t.sol.call(Decoupe.milieu(pts), f.normale):
				aire_sol += aire
				if assise.is_empty() or aire > Decoupe.aire_m2(assise):
					assise = pts
			var frais := false  # une face née d'une cassure, quand le morceau vient d'un plus gros
			if f.voisin < 0 and t.has("dehors"):
				for q: int in t.dehors:
					if f.normale.dot(t.plans[q].normal) > 0.9999 and not t.dehors[q]:
						frais = true
			miennes.append(_preparer(pts, f.normale, f.voisin, joint, i in cuivre, bruit, centre, t, cellules[i], frais))
			for p in pts:
				rayon = maxf(rayon, p.length())
		if aire_sol > 1e-3:
			var c: Vector3 = morceaux[i].centre
			c.y = minf(c.y, 0.0)
			if t.has("tient_j_m2"):
				joints.append({"a": i, "b": Roche.SOL, "aire": aire_sol, "centre": Decoupe.milieu(assise), "normale": Decoupe.normale(assise), "points": assise,
						"solidite_j": t.tient_j_m2 * aire_sol, "fissure": false})
				faces.append(miennes)
				continue
			joints.append({"a": i, "b": Roche.SOL, "aire": aire_sol, "centre": c, "normale": Vector3.UP,
					"points": PackedVector3Array([c + Vector3(0.05, 0, 0), c + Vector3(-0.03, 0, -0.05), c + Vector3(-0.03, 0, 0.05)]),
					"solidite_j": Roche.TERRE_J_M2 * aire_sol, "fissure": false})
		faces.append(miennes)
	Roche.relier(joints)
	return {"morceaux": morceaux, "joints": joints, "faces": faces, "couples": couples, "rayon_m": rayon}


static func _dedans(plans: Array[Plane], demi: Vector3, p: Vector3) -> float:
	var d := maxf(absf(p.x) - demi.x, maxf(absf(p.y) - demi.y, absf(p.z) - demi.z))
	for q in plans:
		d = maxf(d, q.distance_to(p))
	return d


## La même bosse pour tous ceux qui partagent ce point : les morceaux s'emboîtent sans trou.
static func _bosse(p: Vector3, b: FastNoiseLite) -> Vector3:
	return p + Vector3(b.get_noise_3dv(p * 2.0), b.get_noise_3dv(p * 2.0 + Vector3(9, 4, 1)), b.get_noise_3dv(p * 2.0 + Vector3(2, 7, 5))) * BOSSES_M * 2.0


static func _preparer(pts: PackedVector3Array, n: Vector3, voisin: int, joint: int, metal: bool, b: FastNoiseLite, centre: Vector3, taille: Dictionary, cellule: Array, casse: bool) -> Dictionary:
	var lame: Plane = taille.lame
	var maille: float = taille.maille_m
	var c := Decoupe.milieu(pts)
	var bord := PackedVector3Array()
	var cotes := PackedInt32Array()  # de quel côté du polygone vient chaque point
	for i in pts.size():
		var a := pts[i]
		var z := pts[(i + 1) % pts.size()]
		var nb := maxi(1, ceili(a.distance_to(z) / maille))
		for q in nb:
			bord.append(a.lerp(z, float(q) / nb))
			cotes.append(i)
	var anneaux := clampi(ceili(sqrt(Decoupe.aire_m2(pts)) / (2.0 * maille)), 1, 4)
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
		elif taille.filon:
			var pres := 1.0 - smoothstep(0.03, 0.26 + 0.25 * tache, absf(lame.distance_to(p - centre)))
			dehors = dehors.lerp(VERT * ombre, 0.75 * pres)
			dedans = dedans.lerp(VERT, 0.25 * pres)
		dehors.a = 1.0
		dedans.a = 1.0
		croute.append(dedans if casse else dehors)
		frais.append(dedans)
	return {"voisin": voisin, "joint": joint, "normale": n, "points": bosses, "normales": normales, "croute": croute, "frais": frais,
			"indices": indices, "bord": bosses.slice(points.size() - m), "cotes": cotes, "vers": vers, "centre": bosses[0], "plat": c}


## Le dessin d'un bloc dans son état : faces visibles, et un trait sombre le long des fissures.
static func dessiner(r: Roche, k: int) -> ArrayMesh:
	var faces: Array = _modeles[k].faces
	var usure_de := _avancee(r)
	var points := PackedVector3Array()
	var normales := PackedVector3Array()
	var couleurs := PackedColorArray()
	var indices := PackedInt32Array()
	var la := {}
	for i in r.presents:
		la[i] = true
	for i in r.presents:
		if i in r.ronges:
			_facettes(r.ronges[i], points, normales, couleurs, indices)
			continue
		for f: Dictionary in faces[i]:
			var dehors: bool = f.voisin < 0
			if not dehors and f.voisin in la and not r.rompu(f.joint) and not f.voisin in r.ronges:
				continue
			var base := points.size()
			points.append_array(f.points)
			normales.append_array(f.normales)
			couleurs.append_array(f.croute if dehors else f.frais)
			for q: int in f.indices:
				indices.append(base + q)
			_tracer(r, i, f, la, _modeles[k].couples, usure_de, points, normales, couleurs, indices)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = points
	t[Mesh.ARRAY_NORMAL] = normales
	t[Mesh.ARRAY_COLOR] = couleurs
	t[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return mesh


## Un morceau rongé par une toupie : ses faces plates, la roche fraîche là où les dents sont passées.
static func _facettes(m: Dictionary, points: PackedVector3Array, normales: PackedVector3Array, couleurs: PackedColorArray, indices: PackedInt32Array) -> void:
	for f: Dictionary in m.cellule:
		var couleur := METAL if m.matiere == Roche.CUIVRE else FRAIS if f.voisin == Roche.RONGE else FRAIS * 0.92
		couleur.a = 1.0
		var base := points.size()
		for p: Vector3 in f.points:
			points.append(p + m.origine)
			normales.append(f.normale)
			couleurs.append(couleur * (0.94 + 0.08 * fposmod(sin(p.x * 31.7 + p.y * 47.3 + p.z * 23.1) * 437.5, 1.0)))
		for q in range(1, f.points.size() - 1):
			indices.append_array([base, base + q + 1, base + q])


## Jusqu'où chaque fente commencée a couru : {joint: [départ, longueur]}.
static func _avancee(r: Roche) -> Dictionary:
	var d := {}
	for j: int in r.departs:
		var loin := 0.0
		for p: Vector3 in r.joints[j].points:
			loin = maxf(loin, p.distance_to(r.departs[j]))
		d[j] = [r.departs[j], lerpf(0.10, loin + 0.03, r.usure(j))]
	return d


## Chaque morceau dessine sa moitié de la fente. Elle part d'où la pointe a frappé, et s'allonge avec ce
## que le joint a reçu : quand elle en a fait le tour, il cède.
static func _tracer(r: Roche, i: int, f: Dictionary, la: Dictionary, couples: Dictionary, avancee: Dictionary, points: PackedVector3Array, normales: PackedVector3Array, couleurs: PackedColorArray, indices: PackedInt32Array) -> void:
	var bord: PackedVector3Array = f.bord
	var m := bord.size()
	for q in m:
		var v: int = f.vers[f.cotes[q]]
		if v < 0 or v not in la:
			continue
		var j: int = couples.get(Vector2i(i, v), -1)
		if j < 0:
			continue
		var usure := r.usure(j)
		var large := 0.0
		if usure > Roche.SE_VOIT and j in avancee:
			if (0.5 * (bord[q] + bord[(q + 1) % m])).distance_to(avancee[j][0]) < avancee[j][1]:
				large = 0.008 + 0.014 * usure
		elif usure > Roche.SE_VOIT:
			large = 0.002 + 0.013 * usure
		if r.joints[j].fissure:
			large = maxf(large, 0.006)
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


static var _etoile: ArrayMesh


## Une étoile claire à sept branches inégales, d'un mètre de rayon, à plat.
static func etoile() -> ArrayMesh:
	if _etoile:
		return _etoile
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	outil.set_normal(Vector3.UP)
	outil.set_color(ECRASE)
	var bord := PackedVector3Array()
	for i in 14:
		var l := [1.0, 0.36, 0.7, 0.30, 0.86, 0.40, 0.62][i % 7] as float if i % 2 == 0 else 0.34
		bord.append(Vector3(cos(i * TAU / 14.0), 0.0, sin(i * TAU / 14.0)) * l)
	for i in 14:
		for p: Vector3 in [Vector3.ZERO, bord[i], bord[(i + 1) % 14]]:
			outil.add_vertex(p)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	outil.set_material(m)
	_etoile = outil.commit()
	return _etoile
