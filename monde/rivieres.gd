extends RefCounted
## Les rivières de l'île et des terres du large. Elles ne sont pas dessinées : l'eau de pluie descend de
## case en case jusqu'à la mer, et là où assez de pente se réunit, il y a une rivière.
## Simplifié : une pluie égale partout, rien ne s'évapore, et l'eau ne change pas au cours de la partie.

const Archipel := preload("res://monde/archipel.gd")
const Reglages := preload("res://monde/reglages.gd")

const CASE_ILE_M := 76.0
const CASE_TERRE_M := 190.0
const PAS_M := 8.0
const SOURCE_M2 := 1.5e5  # la pente qu'il faut réunir pour qu'un ruisseau coule toujours
const RIVIERE_M2 := 5.5e5  # et pour qu'une rivière mérite d'être tracée
const PROFOND_M := 0.5  # on traverse partout à pied
const BERGE := 0.5  # pente des rives
const PORTEE_M := 80.0
const MAILLE_M := 80.0
const GORGE_MAX_M := 42.0
const SAUT_M := 0.12  # l'eau passe au ras du sol
const MARE_M := 30.0  # du départ à la mare, jusqu'à dix mètres de plus : de l'eau douce à portée de seau
const MARE_LARGE_M := 3.0  # demi-largeur, au milieu
const MARE_POINTS := 15
const MARE_PAS_M := 0.9
const MARE_LOIN_M := 14.0  # du milieu d'un chemin

## Une rivière : des points est, nord, altitude de l'eau, de la source à l'embouchure, et ses demi-largeurs.
class Riviere:
	var points := PackedVector3Array()
	var larges := PackedFloat32Array()

var liste: Array[Riviere] = []
var mare := Vector2.ZERO  ## Le milieu de la mare, près du départ. Elle est la dernière de la liste.

var _points := PackedVector3Array()
var _larges := PackedFloat32Array()
var _segments: Dictionary[Vector2i, PackedInt32Array] = {}


func tracer(archipel: Archipel, _reglages: Reglages, altitude_en: Callable) -> void:
	var interdit := func(ou: Vector2) -> bool:
		if ou.length() < 330.0 or ou.distance_to(archipel.cale) < 330.0:
			return true
		# Le couloir de la plage reste sec : c'est la route du départ.
		return absf(ou.angle_to(archipel.rivage)) < 0.2 and ou.length() < archipel.cote_m + 200.0
	var jamais := func(_ou: Vector2) -> bool: return false
	var bassins: Array[Array] = [[Vector2.ZERO, 1.28 * Archipel.ILE_M, CASE_ILE_M, 5, interdit]]
	for terre in archipel.terres:
		if terre.milieu != Archipel.FEU:
			bassins.append([terre.ou, minf(1.2 * terre.rayon, 6000.0), CASE_TERRE_M, 4, jamais])
	var trouvees: Array[Array] = []
	trouvees.resize(bassins.size())
	var un := func(i: int) -> void:
		trouvees[i] = _couler(bassins[i][0], bassins[i][1], bassins[i][2], bassins[i][3], altitude_en, bassins[i][4])
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(un, bassins.size(), -1, true))
	else:
		for i in bassins.size():
			un.call(i)
	for rivieres in trouvees:
		for r: Riviere in rivieres:
			liste.append(r)
			_ranger(r)


## Remplit les creux depuis la mer : chaque case sait alors où part son eau.
func _couler(centre: Vector2, demi_m: float, case_m: float, combien: int, altitude_en: Callable, interdit: Callable) -> Array[Riviere]:
	var trouvees: Array[Riviere] = []
	var n := 2 * ceili(demi_m / case_m) + 1
	var coin := centre - Vector2.ONE * 0.5 * (n - 1) * case_m
	var sol := PackedFloat32Array()
	sol.resize(n * n)
	var bas := PackedInt32Array()  # la case d'en dessous, ou -1 : mer, -2 : pas encore vue
	bas.resize(n * n)
	bas.fill(-2)
	const SEAUX := 1600  # un par mètre d'altitude
	var seaux: Array[PackedInt32Array] = []
	seaux.resize(SEAUX)
	var niveau := PackedFloat32Array()
	niveau.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			var ou := coin + Vector2(i, j) * case_m
			sol[k] = altitude_en.call(ou.x, ou.y)
			if sol[k] < 0.0:
				bas[k] = -1
				seaux[0].append(k)
			elif interdit.call(ou):
				bas[k] = -3
	var ordre := PackedInt32Array()
	for seau in SEAUX:
		var tete := 0
		while tete < seaux[seau].size():
			var k := seaux[seau][tete]
			tete += 1
			ordre.append(k)
			var i := k % n
			var j := k / n
			for v: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var a := i + v.x
				var b := j + v.y
				if a < 0 or b < 0 or a >= n or b >= n or bas[b * n + a] != -2:
					continue
				var q := b * n + a
				bas[q] = k
				niveau[q] = maxf(sol[q], niveau[k])
				seaux[clampi(int(niveau[q]), seau, SEAUX - 1)].append(q)
	# La pluie, des cases du haut vers celles du bas. Il pleut plus en altitude.
	var eau := PackedFloat32Array()
	eau.resize(n * n)
	var amonts: Dictionary[int, PackedInt32Array] = {}
	for r in range(ordre.size() - 1, -1, -1):
		var k := ordre[r]
		if bas[k] < 0:
			continue
		eau[k] += case_m * case_m * (1.0 + clampf(sol[k] / 250.0, 0.0, 2.0))
		eau[bas[k]] += eau[k]
		var l: PackedInt32Array = amonts.get(bas[k], PackedInt32Array())
		l.append(k)
		amonts[bas[k]] = l
	# Les plus grosses embouchures d'abord, puis leurs affluents.
	var debuts: Array[int] = []
	for k in n * n:
		if bas[k] >= 0 and bas[bas[k]] == -1 and eau[k] > RIVIERE_M2:
			debuts.append(k)
	debuts.sort_custom(func(a: int, b: int) -> bool: return eau[a] > eau[b])
	var faites := 0
	var file: Array[int] = debuts.slice(0, combien)
	while not file.is_empty() and faites < 2 * combien:
		var k: int = file.pop_front()
		var cases: Array[int] = [bas[k], k]
		while eau[k] > SOURCE_M2 and k in amonts:
			var fort := -1
			for a in amonts[k]:
				if fort < 0 or eau[a] > eau[fort]:
					fort = a
			for a in amonts[k]:
				if a != fort and eau[a] > 0.8 * RIVIERE_M2:
					file.append(a)
			k = fort
			cases.append(k)
		if cases.size() < 7:
			continue
		cases.reverse()
		var passages := PackedVector2Array()
		var debits := PackedFloat32Array()
		for c in cases:
			passages.append(coin + Vector2(c % n, c / n) * case_m)
			debits.append(eau[c])
		var r := _poser(passages, debits, altitude_en)
		if r:
			trouvees.append(r)
			faites += 1
	return trouvees


## Une mare dans l'endroit le plus plat autour du départ, loin des chemins, qui doivent déjà être tracés. Son eau est plate.
func creuser_mare(archipel: Archipel, altitude_en: Callable) -> void:
	var mieux := INF
	for i in 72:
		var ou := Vector2.from_angle(i * TAU / 24.0) * (MARE_M + 5.0 * (i / 24))
		var bas := INF
		var haut := -INF
		for k in 13:
			var p := ou + (Vector2.from_angle(k * TAU / 12.0) * 8.0 if k else Vector2.ZERO)
			var h: float = altitude_en.call(p.x, p.y)
			bas = minf(bas, h)
			haut = maxf(haut, h)
		var note := haut - bas + 5.0 * maxf(0.0, 0.5 - absf(ou.angle_to(archipel.rivage))) + 0.3 * (i / 24)
		note += maxf(0.0, MARE_LOIN_M - archipel.ecart_chemin_m(ou))
		if note < mieux:
			mieux = note
			mare = ou
	var r := Riviere.new()
	var long := mare.normalized().orthogonal() * MARE_PAS_M
	var eau := INF
	for i in MARE_POINTS:
		var ecart := i - 0.5 * (MARE_POINTS - 1)
		var p := mare + long * ecart + mare.normalized() * 0.035 * ecart * ecart  # un peu courbe
		eau = minf(eau, altitude_en.call(p.x, p.y) - SAUT_M)
		r.points.append(Vector3(p.x, p.y, 0.0))
		r.larges.append(maxf(0.4, MARE_LARGE_M * sqrt(1.0 - pow(2.0 * ecart / (MARE_POINTS - 1), 2.0))))
	for i in r.points.size():
		r.points[i].z = eau
	liste.append(r)
	_ranger(r)


## Lisse le trajet, le fait glisser au fond des creux, puis donne à l'eau une pente qui ne remonte jamais.
func _poser(passages: PackedVector2Array, debits: PackedFloat32Array, altitude_en: Callable) -> Riviere:
	var doux := passages.duplicate()
	for i in range(1, passages.size() - 1):
		doux[i] = 0.25 * passages[i - 1] + 0.5 * passages[i] + 0.25 * passages[i + 1]
	var points := PackedVector2Array()
	var larges := PackedFloat32Array()
	for i in doux.size() - 1:
		var avant := doux[maxi(0, i - 1)]
		var apres := doux[mini(doux.size() - 1, i + 2)]
		var nb := maxi(1, ceili(doux[i].distance_to(doux[i + 1]) / PAS_M))
		for k in nb:
			var t := float(k) / nb
			points.append(doux[i].cubic_interpolate(doux[i + 1], avant, apres, t))
			larges.append(clampf(0.0021 * sqrt(lerpf(debits[i], debits[i + 1], t)), 0.9, 6.0))
	points.append(doux[-1])
	larges.append(larges[-1])
	for passe in 2:
		var bouge := points.duplicate()
		for i in range(1, points.size() - 1):
			var cote := (points[i + 1] - points[i - 1]).orthogonal().normalized() * 11.0
			var g: float = altitude_en.call(points[i].x + cote.x, points[i].y + cote.y)
			var d: float = altitude_en.call(points[i].x - cote.x, points[i].y - cote.y)
			bouge[i] = points[i] - cote * clampf((g - d) / 8.0, -1.0, 1.0)
		for i in range(2, points.size() - 2):
			points[i] = 0.1 * bouge[i - 2] + 0.2 * bouge[i - 1] + 0.4 * bouge[i] + 0.2 * bouge[i + 1] + 0.1 * bouge[i + 2]
	var r := Riviere.new()
	var eau := INF
	for i in points.size():
		var sol: float = altitude_en.call(points[i].x, points[i].y)
		eau = minf(eau, sol - SAUT_M)
		if sol - eau > GORGE_MAX_M:
			return null
		r.points.append(Vector3(points[i].x, points[i].y, maxf(eau, 0.06)))
		r.larges.append(larges[i])
		if eau < 0.0:
			break
	if r.points.size() < 30:
		return null
	return r


func _ranger(r: Riviere) -> void:
	var premier := _points.size()
	_points.append_array(r.points)
	_larges.append_array(r.larges)
	for i in r.points.size() - 1:
		var a := r.points[i]
		for x in range(floori((a.x - PORTEE_M - PAS_M) / MAILLE_M), floori((a.x + PORTEE_M + PAS_M) / MAILLE_M) + 1):
			for y in range(floori((a.y - PORTEE_M - PAS_M) / MAILLE_M), floori((a.y + PORTEE_M + PAS_M) / MAILLE_M) + 1):
				var maille := Vector2i(x, y)
				var l: PackedInt32Array = _segments.get(maille, PackedInt32Array())
				l.append(premier + i)
				_segments[maille] = l


## Le lit, puis des rives en pente douce qui entaillent ce qui dépasse : l'eau creuse sa vallée.
func creuser_m(est: float, nord: float, altitude: float) -> float:
	var maille := Vector2i(floori(est / MAILLE_M), floori(nord / MAILLE_M))
	if maille not in _segments:
		return altitude
	var proche := INF
	var somme := 0.0
	var large := 0.0
	var poids := 0.0
	for i in _segments[maille]:
		var ax := _points[i].x
		var ay := _points[i].y
		var ux := _points[i + 1].x - ax
		var uy := _points[i + 1].y - ay
		var t := clampf(((est - ax) * ux + (nord - ay) * uy) / (ux * ux + uy * uy), 0.0, 1.0)
		var dx := est - ax - t * ux
		var dy := nord - ay - t * uy
		var d2 := dx * dx + dy * dy
		if d2 < PORTEE_M * PORTEE_M:
			var p := 1.0 - sqrt(d2) / PORTEE_M
			p = p * p / (d2 * d2 + 1.0)
			somme += p * lerpf(_points[i].z, _points[i + 1].z, t)
			large += p * lerpf(_larges[i], _larges[i + 1], t)
			poids += p
			proche = minf(proche, d2)
	if poids <= 0.0:
		return altitude
	proche = sqrt(proche)
	large /= poids
	var eau := somme / poids
	var loin := maxf(0.0, proche - large)
	var rive := eau - PROFOND_M * (1.0 - smoothstep(0.55 * large, large + 0.8, proche)) + BERGE * loin * loin / (loin + 3.0) + 160.0 * smoothstep(45.0, PORTEE_M, loin)
	# Juste au bord, le sol est relevé au niveau de l'eau : elle ne coule jamais à côté de son lit.
	var tenue := 1.0 - smoothstep(large + 1.0, large + 7.0, proche)
	# Le plus bas des deux, arrondi sur quelques mètres : une crête cassée se verrait.
	var e := maxf(0.0, 4.0 - absf(altitude - rive))
	return lerpf(minf(altitude, rive) - e * e / 16.0, rive, tenue)


## Distance au bord de l'eau le plus proche, ou INF au-delà de la portée.
func ecart_m(est: float, nord: float) -> float:
	var mieux := INF
	for i: int in _segments.get(Vector2i(floori(est / MAILLE_M), floori(nord / MAILLE_M)), PackedInt32Array()):
		var a := Vector2(_points[i].x, _points[i].y)
		var b := Vector2(_points[i + 1].x, _points[i + 1].y)
		var q := Vector2(est, nord)
		mieux = minf(mieux, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) - _larges[i])
	return mieux


## 1 au bord de l'eau, 0 à une quarantaine de mètres : là où les arbres trouvent à boire.
func rive(est: float, nord: float) -> float:
	if Vector2i(floori(est / MAILLE_M), floori(nord / MAILLE_M)) not in _segments:
		return 0.0
	return 1.0 - smoothstep(14.0, 38.0, ecart_m(est, nord))


## Altitude de l'eau à cet endroit, ou -INF hors d'une rivière.
func surface_m(est: float, nord: float) -> float:
	for i: int in _segments.get(Vector2i(floori(est / MAILLE_M), floori(nord / MAILLE_M)), PackedInt32Array()):
		var a := Vector2(_points[i].x, _points[i].y)
		var b := Vector2(_points[i + 1].x, _points[i + 1].y)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(est, nord), a, b)
		if q.distance_to(Vector2(est, nord)) < _larges[i]:
			return lerpf(_points[i].z, _points[i + 1].z, a.distance_to(q) / maxf(a.distance_to(b), 0.01))
	return -INF
