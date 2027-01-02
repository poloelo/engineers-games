extends RefCounted
## Les arbres qu'on peut couper. Le modèle du décor est séparé en deux : le tronc, mesuré puis
## refait pour pouvoir l'entailler, et la couronne, gardée telle quelle.

const Modeles := preload("res://monde/modeles.gd")
const Tronc := preload("res://sim/tronc.gd")

const COUPABLES := ["prairie_arbre_a", "prairie_arbre_b", "prairie_arbre_c"]
const FEUILLAGE_KG_M3 := 2.0  # branches et feuilles, air compris
const PENCHE := 0.12
const SOUS_TERRE_M := 0.5
const PAS_M := 0.3
const COTES := 40

const ECORCE := Color(0.40, 0.29, 0.21)
const ECORCE_TOUR := 2.0  # combien de fois l'image de l'écorce fait le tour
const ECORCE_M := 0.54  # et combien de fois par mètre de haut

static var _especes := {}


## {profil, axe, couronne (mesh), centre, rayon_m, kg} pour un arbre de taille 1.
static func espece(nom: String) -> Dictionary:
	if nom not in _especes:
		_especes[nom] = _separer(Modeles.mesh(nom))
		Modeles.ajouter(nom + "_couronne", _especes[nom].couronne)
	return _especes[nom]


static func tronc(nom: String, taille: float) -> Tronc:
	var e := espece(nom)
	var p := PackedVector2Array()
	var x := PackedVector2Array()
	for i in e.profil.size():
		p.append(e.profil[i] * taille)
		x.append(e.axe[i] * taille)
	return Tronc.new(p, [], x)


## La couronne d'un arbre de cette taille : (x, y, z, kg).
## Un arbre pousse en équilibre : ses grosses branches rattrapent ce que le feuillage a de travers.
## On ne garde donc qu'une petite part du décalage qu'on voit. L'entaille décide, le penché corrige.
static func couronne(nom: String, taille: float) -> Vector4:
	var e := espece(nom)
	var pied: Vector2 = e.axe[3]
	var c := Vector3(lerpf(pied.x, e.centre.x, PENCHE), e.centre.y, lerpf(pied.y, e.centre.z, PENCHE)) * taille
	return Vector4(c.x, c.y, c.z, e.kg * pow(taille, 3.0))


static func _separer(mesh: Mesh) -> Dictionary:
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	var surfaces := []  # une matière chacune : l'écorce, les feuilles
	var debuts := PackedInt32Array()
	for s in mesh.get_surface_count():
		var t := mesh.surface_get_arrays(s)
		var base := points.size()
		surfaces.append(t)
		debuts.append(base)
		points.append_array(t[Mesh.ARRAY_VERTEX])
		for i: int in t[Mesh.ARRAY_INDEX]:
			indices.append(base + i)
	# Le tronc est la partie d'un seul tenant qui descend le plus bas.
	var chef := range(points.size())
	var tete := func(i: int) -> int:
		while chef[i] != i:
			chef[i] = chef[chef[i]]
			i = chef[i]
		return i
	var memes := {}
	for i in points.size():
		var cle := points[i].snapped(Vector3.ONE * 0.001)
		if cle in memes:
			chef[tete.call(i)] = tete.call(memes[cle])
		memes[cle] = i
	for i in range(0, indices.size(), 3):
		chef[tete.call(indices[i])] = tete.call(indices[i + 1])
		chef[tete.call(indices[i + 2])] = tete.call(indices[i + 1])
	var plus_bas := 0
	for i in points.size():
		if points[i].y < points[plus_bas].y:
			plus_bas = i
	var bois: int = tete.call(plus_bas)
	# Monter le long du tronc en suivant son cœur, jusqu'à la fourche.
	var aretes: Array[PackedVector3Array] = []
	for i in range(0, indices.size(), 3):
		if tete.call(indices[i]) == bois:
			for k in 3:
				aretes.append(PackedVector3Array([points[indices[i + k]], points[indices[i + (k + 1) % 3]]]))
	var profil := PackedVector2Array()
	var axe := PackedVector2Array()
	var coeur := Vector2.ZERO
	var rayon := 0.0
	var y := 0.15
	while y < 8.0:
		var coupe := PackedVector2Array()
		for a in aretes:
			if (a[0].y - y) * (a[1].y - y) < 0.0:
				var p := a[0].lerp(a[1], (y - a[0].y) / (a[1].y - a[0].y))
				var q := Vector2(p.x, p.z)
				if rayon == 0.0 or q.distance_to(coeur) < 1.5 * rayon:
					coupe.append(q)
		if coupe.size() < 6:
			break
		var boite := Rect2(coupe[0], Vector2.ZERO)
		for q in coupe:
			boite = boite.expand(q)
		var c := boite.get_center()
		var r := 0.0
		for q in coupe:
			r += q.distance_to(c) / coupe.size()
		if rayon > 0.0 and (r > 1.25 * rayon or r < 0.6 * rayon):
			break  # la fourche
		coeur = c
		rayon = r
		profil.append(Vector2(y, r))
		axe.append(c)
		y += PAS_M
	profil.insert(0, Vector2(-SOUS_TERRE_M, profil[0].y * 1.12))
	axe.insert(0, axe[0])
	var haut: float = profil[-1].x
	# La couronne : les feuilles, et ce qui reste du bois au-dessus ou loin du tronc.
	var mesure: Tronc = Tronc.new(profil, [], axe)
	var gardes := []
	for s in surfaces.size():
		gardes.append(PackedInt32Array())
	var boules := AABB(Vector3(coeur.x, haut + 1.0, coeur.y), Vector3.ZERO)
	for i in range(0, indices.size(), 3):
		var m := (points[indices[i]] + points[indices[i + 1]] + points[indices[i + 2]]) / 3.0
		if tete.call(indices[i]) != bois:
			boules = boules.expand(m)
		elif m.y < haut - 0.05 and Vector2(m.x, m.z).distance_to(mesure.axe_en(m.y)) < 1.5 * mesure.rayon_m(m.y) + 0.05:
			continue
		var s := debuts.bsearch(indices[i], false) - 1
		for k in 3:
			gardes[s].append(indices[i + k] - debuts[s])
	var dessin := ArrayMesh.new()
	for s in surfaces.size():
		if gardes[s].is_empty():
			continue
		surfaces[s][Mesh.ARRAY_INDEX] = gardes[s]
		dessin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[s])
		dessin.surface_set_material(dessin.get_surface_count() - 1, mesh.surface_get_material(s))
	var r3 := 0.5 * boules.size
	return {"profil": profil, "axe": axe, "couronne": dessin, "centre": boules.get_center(), "rayon_m": (r3.x + r3.y + r3.z) / 3.0,
			"kg": FEUILLAGE_KG_M3 * TAU * 2.0 / 3.0 * r3.x * r3.y * r3.z}


## Le tronc et ses entailles. pli : ce dont le haut penche déjà au-dessus de la hauteur pli_y, en radians.
static func dessiner(t: Tronc, pli_y := 0.0, pli := Vector2.ZERO) -> ArrayMesh:
	var hauteurs: Array[float] = []
	var nb := maxi(2, ceili((t.haut_m - t.bas_m) / 0.3))
	for i in nb + 1:
		hauteurs.append(lerpf(t.bas_m, t.haut_m, float(i) / nb))
	for e in t.entailles:
		var creux := maxf(0.02, (t.rayon_m(e.y) - e.fond) / Tronc.PENTE)
		for i in range(-7, 8):
			var y: float = e.y + signf(i) * pow(absf(i) / 7.0, 1.0) * (creux + 0.004)
			if y > t.bas_m and y < t.haut_m:
				hauteurs.append(y)
	hauteurs.sort()
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var avant := PackedVector3Array()
	var avant_creux := PackedFloat32Array()
	var dernier := -INF
	var bascule := Basis(Vector3(pli.y, 0.0, -pli.x).normalized(), pli.length()) if pli.length() > 1e-5 else Basis()
	var pivot := t.axe_en(pli_y)
	for rang in hauteurs.size():
		var y := hauteurs[rang]
		if y - dernier < 0.002:
			continue
		dernier = y
		var poly := t.section(y)
		var c := Tronc.centre(poly)
		var plans := t.plans(y)
		var r := t.rayon_m(y)
		var axe := t.axe_en(y)
		var anneau := PackedVector3Array()
		var creux := PackedFloat32Array()  # de combien l'écorce est entamée
		var coins := _coins(plans, r)
		for k in COTES:
			var d := Vector2.from_angle(TAU * k / COTES)
			# Jusqu'à l'écorce, ou jusqu'au fond d'une entaille si elle est plus près.
			var cd := c.dot(d)
			var s := -cd + sqrt(maxf(0.0, cd * cd - c.length_squared() + r * r))
			var ecorce := s
			for p in plans:
				var n := Vector2(p.x, p.y)
				if d.dot(n) > 1e-4:
					var q := maxf(0.0, (p.z - c.dot(n)) / d.dot(n))
					s = minf(s, q)
			var q2 := c + d * s
			var profond := ecorce - s
			# Le point le plus proche d'une arête s'y pose : le bord de l'entaille est net.
			for coin in coins:
				if absf((coin - c).angle_to(d)) <= PI / COTES:
					q2 = coin
					profond = 0.0
			q2 += axe
			var point := Vector3(q2.x, y, q2.y)
			if y > pli_y and pli != Vector2.ZERO:
				var p0 := Vector3(pivot.x, pli_y, pivot.y)
				point = p0 + bascule * (point - p0)
			anneau.append(point)
			creux.append(profond)
		if avant:
			for k in COTES:
				var l := (k + 1) % COTES
				_carre(outil, [avant[k], avant[l], anneau[l], anneau[k]], [avant_creux[k], avant_creux[l], creux[l], creux[k]], r, axe, k)
		else:
			_bout(outil, anneau, false)
		avant = anneau
		avant_creux = creux
	_bout(outil, avant, true)
	outil.generate_normals()
	return outil.commit()


## Là où le fond d'une entaille rencontre l'écorce.
static func _coins(plans: Array[Vector3], r: float) -> PackedVector2Array:
	var liste := PackedVector2Array()
	for p in plans:
		var n := Vector2(p.x, p.y)
		var t := sqrt(maxf(0.0, r * r - p.z * p.z))
		for s: float in [-t, t]:
			var q := n * p.z + n.orthogonal() * s
			if plans.all(func(a: Vector3) -> bool: return a == p or q.x * a.x + q.y * a.y <= a.z):
				liste.append(q)
	return liste


## UV.x : profondeur de l'entaille, en mètres. L'affichage peint le bois clair dès qu'elle dépasse l'écorce :
## le bord est net, même entre deux sommets. UV.y : distance au cœur, 1 à l'écorce.
## UV2 : la place dans l'image de l'écorce, comme sur l'arbre entier.
static func _carre(o: SurfaceTool, p: Array, creux: Array, r: float, axe: Vector2, k: int) -> void:
	var taille: bool = creux.max() > 0.004
	for i: int in [0, 1, 2, 0, 2, 3]:
		var q: Vector3 = p[i]
		o.set_smooth_group(0xffffffff if taille else 0)
		var ride := fposmod(sin(atan2(q.z - axe.y, q.x - axe.x) * 9.0 + q.y * 1.3) * 3.7, 1.0)
		o.set_color(Color(ECORCE * (0.85 + 0.25 * ride), 1.0))
		o.set_uv(Vector2(creux[i], Vector2(q.x, q.z).distance_to(axe) / r))
		o.set_uv2(Vector2(ECORCE_TOUR * (k + (1 if i == 1 or i == 2 else 0)) / COTES, 0.85 - ECORCE_M * q.y))
		o.add_vertex(q)


static func _bout(o: SurfaceTool, anneau: PackedVector3Array, haut: bool) -> void:
	var c := Vector3.ZERO
	for p in anneau:
		c += p / anneau.size()
	o.set_smooth_group(0xffffffff)
	for k in anneau.size():
		var a := anneau[k]
		var b := anneau[(k + 1) % anneau.size()]
		for cercle in 3:
			var i0 := cercle / 3.0
			var i1 := (cercle + 1) / 3.0
			var pts := [c.lerp(a, i0), c.lerp(a, i1), c.lerp(b, i1), c.lerp(a, i0), c.lerp(b, i1), c.lerp(b, i0)]
			if not haut:
				pts.reverse()
			for p: Vector3 in pts:
				o.set_color(ECORCE)
				o.set_uv(Vector2(1.0, p.distance_to(c) / maxf(0.01, a.distance_to(c))))
				o.set_uv2(Vector2.ZERO)
				o.add_vertex(p)
