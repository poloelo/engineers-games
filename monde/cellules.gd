extends RefCounted
## Quel milieu à quel endroit : des cellules de Voronoï. Chaque cellule a un centre et un seul milieu, et un
## point appartient au centre le plus proche. Les bords sont fondus et tordus : on ne voit jamais le découpage.
##
## L'eau vient d'abord, le reste en découle. Une cellule sait à combien de cellules elle est du lac le plus
## proche : les forêts et les marais en sont près, les déserts loin. Près du départ, l'ordre est le même sur
## tous les mondes : la forêt d'un côté de la montagne, le désert dans son dos, la prairie devant.
## Simplifié : l'humidité dépend de la distance à l'eau et de la région, pas d'un vrai vent.
## Rien ne change après la création : plusieurs fils peuvent s'en servir.

const Archipel := preload("res://monde/archipel.gd")
const Bruit := preload("res://monde/bruit.gd")
const Reglages := preload("res://monde/reglages.gd")

const PRAIRIE := Archipel.PRAIRIE
const NB := Archipel.NB

## Après les parts des milieux, ce qui déborde d'un milieu chez ses voisins.
const TOURS := NB  # part des tours de pierre, qui sortent aussi de la forêt ou du marais d'à côté
const CREUX := NB + 1  # combien le marais abaisse le sol
const PIEDS := NB + 2  # combien les chaînes s'effacent autour des tours
## Puis les mêmes parts, mais pour le relief. La couleur change en quelques dizaines de mètres, le relief
## en quelques centaines : un plateau finit en pente, pas en mur au bord de la prairie.
const RELIEF := NB + 3
const TOTAL := RELIEF + NB

## Un centre compte d'autant moins qu'il est plus loin que le plus proche : exp(-écart / fondu).
const FONDU_RELIEF_M := 130.0
const FONDU_COULEUR_M := 38.0
const COUPE := 5.0  # fondus au-delà desquels un centre ne compte plus
const BORD_POCHE_M := 130.0
const DEBORD_POCHE_M := 650.0

const DEPART_M := 4600.0  # jusque-là, petites cellules rangées à la main
const CELLULE_DEPART_M := 1000.0
const PAYS_M := 31000.0  # autour : les terres de monde/archipel.gd
const CELLULE_PAYS_M := 1900.0
const CELLULE_M := 4500.0  # partout ailleurs
const PROVINCES := 90

const MAILLE_PAYS_M := 500.0
const MAILLE_M := 3000.0
const PRES_M := 27000.0  # jusque-là, on cherche dans les petites mailles

class Cellule:
	var d := PackedFloat64Array()  ## Son centre, direction.
	var plan := Vector2(INF, INF)  ## Est et nord, pour celles du pays de départ.
	var altitude_m := 0.0
	var eau := false
	var pas_de_l_eau := 99  ## En cellules.
	var milieu := PRAIRIE
	var hasard := 0.0
	var rare := false  ## Elle cache une poche.
	var voisines := PackedInt32Array()

var liste: Array[Cellule] = []
var poches: Array[Archipel.Zone] = []  ## Celles du pays de départ.

var _bruit: Bruit
var _rayon_m: float
var _xs := PackedFloat64Array()
var _ys := PackedFloat64Array()
var _zs := PackedFloat64Array()
var _milieux := PackedInt32Array()
var _pres: Dictionary[Vector2i, PackedInt32Array] = {}
var _loin: Dictionary[Vector3i, PackedInt32Array] = {}
## Une poche est un petit milieu posé dans un grand : un trait épais. Deux bouts, demi-largeur, milieu.
var _poches: Array[PackedFloat64Array] = []
var _poches_pres: Dictionary[Vector2i, PackedInt32Array] = {}
var _poches_loin: Dictionary[Vector3i, PackedInt32Array] = {}


## direction_en : d'un lieu (est, nord) à sa direction. plan_en : l'inverse. socle_en : altitude sans relief, d'une direction.
func _init(bruit: Bruit, archipel: Archipel, reglages: Reglages, rayon_m: float, direction_en: Callable, plan_en: Callable, socle_en: Callable) -> void:
	_bruit = bruit
	_rayon_m = rayon_m
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(Vector2i(reglages.graine, 31))
	var taille := reglages.milieux
	_semer_plan(hasard, 0.0, DEPART_M, CELLULE_DEPART_M * taille, direction_en)
	_semer_plan(hasard, DEPART_M, PAYS_M, CELLULE_PAYS_M * taille, direction_en)
	_semer_loin(hasard, CELLULE_M * taille, plan_en)
	for c in liste:
		_xs.append(c.d[0] * rayon_m)
		_ys.append(c.d[1] * rayon_m)
		_zs.append(c.d[2] * rayon_m)
		c.hasard = hasard.randf()
	var un := func(i: int) -> void:
		liste[i].altitude_m = socle_en.call(liste[i].d)
		liste[i].eau = liste[i].altitude_m < 0.0
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(un, liste.size(), -1, true))
	else:
		for i in liste.size():
			un.call(i)
	for i in liste.size():
		_ranger(i, taille)
	_trouver_voisines(taille)
	_arroser()
	_choisir(hasard, archipel, reglages)
	for c in liste:
		_milieux.append(c.milieu)
	for z in archipel.zones:
		if z.poche:
			_poser_poche(z, direction_en)
	# La deuxième île est toute en jardins.
	var ile2 := Archipel.Zone.new(Archipel.CIEL, archipel.ile2, 1.15 * Archipel.ILE2_RAYON_M)
	ile2.allonger(0.0, 10.0)
	_poser_poche(ile2, direction_en)
	_semer_poches(hasard, archipel, reglages, direction_en)


# --- Les centres ---

## Un quinconce secoué, sur l'anneau entre deux distances du départ.
func _semer_plan(hasard: RandomNumberGenerator, de_m: float, a_m: float, pas_m: float, direction_en: Callable) -> void:
	var nb := ceili(a_m / pas_m)
	for j in range(-ceili(nb * 1.16), ceili(nb * 1.16) + 1):
		for i in range(-nb - 1, nb + 2):
			var ou := Vector2(i + 0.5 * (j & 1), j * 0.866) * pas_m
			ou += Vector2.from_angle(hasard.randf_range(0.0, TAU)) * hasard.randf_range(0.0, 0.34) * pas_m
			if ou.length() < de_m or ou.length() >= a_m:
				continue
			var c := Cellule.new()
			c.plan = ou
			c.d = direction_en.call(ou.x, ou.y)
			liste.append(c)


## Une spirale de Fibonacci secouée : des points également répartis sur la sphère.
func _semer_loin(hasard: RandomNumberGenerator, pas_m: float, plan_en: Callable) -> void:
	var nb := int(4.0 * PI * _rayon_m * _rayon_m / (pas_m * pas_m))
	for i in nb:
		var y := 1.0 - 2.0 * (i + 0.5) / nb
		var q := sqrt(1.0 - y * y)
		var a := i * PI * (3.0 - sqrt(5.0))
		var secousse := 0.5 * pas_m / _rayon_m
		var x := q * cos(a) + hasard.randf_range(-secousse, secousse)
		var z := q * sin(a) + hasard.randf_range(-secousse, secousse)
		y += hasard.randf_range(-secousse, secousse)
		var l := sqrt(x * x + y * y + z * z)
		var d := PackedFloat64Array([x / l, y / l, z / l])
		if (plan_en.call(d) as Vector2).length() < PAYS_M:
			continue
		var c := Cellule.new()
		c.d = d
		liste.append(c)


static func _cle(x: float, y: float, z: float) -> Vector3i:
	return Vector3i(floori(x / MAILLE_M), floori(y / MAILLE_M), floori(z / MAILLE_M))


## Dans chaque maille, tous les centres qui peuvent compter pour un de ses points.
func _ranger(i: int, taille: float) -> void:
	var coupe := COUPE * FONDU_RELIEF_M
	var plan := liste[i].plan
	var pas := CELLULE_M if not is_finite(plan.x) else (CELLULE_PAYS_M if plan.length() > DEPART_M else CELLULE_DEPART_M)
	_inscrire_loin(_loin, i, _xs[i], _ys[i], _zs[i], 0.8 * (pas if pas < CELLULE_M and plan.length() < 0.8 * PAYS_M else CELLULE_M) * taille + coupe)
	if is_finite(plan.x):
		_inscrire_pres(_pres, i, plan, 0.75 * (CELLULE_PAYS_M if plan.length() > DEPART_M - 1700.0 else CELLULE_DEPART_M) * taille + coupe)


static func _inscrire_pres(mailles: Dictionary[Vector2i, PackedInt32Array], i: int, ou: Vector2, portee_m: float) -> void:
	var p := portee_m + 0.71 * MAILLE_PAYS_M
	for a in range(floori((ou.x - portee_m) / MAILLE_PAYS_M), floori((ou.x + portee_m) / MAILLE_PAYS_M) + 1):
		for b in range(floori((ou.y - portee_m) / MAILLE_PAYS_M), floori((ou.y + portee_m) / MAILLE_PAYS_M) + 1):
			var m := Vector2i(a, b)
			if ou.distance_squared_to((Vector2(m) + Vector2(0.5, 0.5)) * MAILLE_PAYS_M) < p * p:
				if m not in mailles:
					mailles[m] = PackedInt32Array()
				mailles[m].append(i)


func _inscrire_loin(mailles: Dictionary[Vector3i, PackedInt32Array], i: int, x: float, y: float, z: float, portee_m: float) -> void:
	var p := portee_m + 0.87 * MAILLE_M
	var bas := _cle(x - portee_m, y - portee_m, z - portee_m)
	var haut := _cle(x + portee_m, y + portee_m, z + portee_m)
	for a in range(bas.x, haut.x + 1):
		for b in range(bas.y, haut.y + 1):
			for c in range(bas.z, haut.z + 1):
				var dx := (a + 0.5) * MAILLE_M
				var dy := (b + 0.5) * MAILLE_M
				var dz := (c + 0.5) * MAILLE_M
				if absf(sqrt(dx * dx + dy * dy + dz * dz) - _rayon_m) > 0.87 * MAILLE_M + 600.0:
					continue  # aucune place du sol n'est dans cette maille
				dx -= x
				dy -= y
				dz -= z
				if dx * dx + dy * dy + dz * dz < p * p:
					var m := Vector3i(a, b, c)
					if m not in mailles:
						mailles[m] = PackedInt32Array()
					mailles[m].append(i)


func _trouver_voisines(taille: float) -> void:
	for i in liste.size():
		var c := liste[i]
		var plan := c.plan
		var pas := CELLULE_M if not is_finite(plan.x) else (CELLULE_PAYS_M if plan.length() > DEPART_M else CELLULE_DEPART_M)
		var portee := 1.45 * pas * taille
		for j in _loin.get(_cle(_xs[i], _ys[i], _zs[i]), PackedInt32Array()):
			var dx := _xs[j] - _xs[i]
			var dy := _ys[j] - _ys[i]
			var dz := _zs[j] - _zs[i]
			if j != i and dx * dx + dy * dy + dz * dz < portee * portee:
				if j not in c.voisines:
					c.voisines.append(j)
				if i not in liste[j].voisines:
					liste[j].voisines.append(i)


# --- Les milieux ---

## De l'eau vers les terres, cellule par cellule. Une montagne arrête la pluie : elle compte pour deux.
func _arroser() -> void:
	var file := PackedInt32Array()
	for i in liste.size():
		if liste[i].eau:
			liste[i].pas_de_l_eau = 0
			file.append(i)
	var tete := 0
	while tete < file.size():
		var c := liste[file[tete]]
		tete += 1
		for j in c.voisines:
			var pas := c.pas_de_l_eau + (2 if liste[j].altitude_m > 450.0 else 1)
			if pas < liste[j].pas_de_l_eau:
				liste[j].pas_de_l_eau = pas
				file.append(j)


func _choisir(hasard: RandomNumberGenerator, archipel: Archipel, reglages: Reglages) -> void:
	# De grandes provinces, elles aussi en cellules, plus ou moins humides. Quelques-unes sont volcaniques.
	var provinces: Array[Array] = []
	for i in PROVINCES:
		var v := Vector3(hasard.randfn(0.0, 1.0), hasard.randfn(0.0, 1.0), hasard.randfn(0.0, 1.0)).normalized()
		provinces.append([v, hasard.randf(), hasard.randf_range(-0.14, 0.14), i < roundi(6.0 * reglages.hostile)])
	for c in liste:
		if is_finite(c.plan.x):
			c.milieu = _milieu_depart(c, archipel, hasard) if c.plan.length() < DEPART_M else _milieu_pays(c, archipel, reglages)
			continue
		var v := Vector3(c.d[0], c.d[1], c.d[2])
		var province: Array = provinces[0]
		for p in provinces:
			if v.dot(p[0]) > v.dot(province[0]):
				province = p
		var chaud: float = 1.38 - 1.42 * absf(c.d[1]) + province[2] - maxf(0.0, c.altitude_m) / 1400.0
		var humide: float = 0.5 * province[1] + 0.5 * exp(-(c.pas_de_l_eau - 1.0) / 2.2) + 0.2 * (c.hasard - 0.5)
		if chaud < -0.02:
			c.milieu = Archipel.GLACE
		elif province[3] and c.pas_de_l_eau >= 2 and c.hasard < 0.75:
			c.milieu = Archipel.FEU
		elif humide < 0.30 and chaud > 0.35 and c.pas_de_l_eau >= 2:
			c.milieu = Archipel.ROUGE
		elif c.pas_de_l_eau == 1 and humide > 0.66 and c.altitude_m < 60.0 and c.hasard < 0.3:
			c.milieu = Archipel.MARAIS
		elif humide > 0.58 or chaud < 0.16:
			c.milieu = Archipel.FORET


## Autour de l'atelier, en tournant depuis la montagne : le désert dans son dos, la forêt, le marais, la plage.
func _milieu_depart(c: Cellule, a: Archipel, _hasard: RandomNumberGenerator) -> int:
	var r := c.plan.length()
	var angle := wrapf(atan2(c.plan.x, c.plan.y) - a.sommet_azimut(), -PI, PI) * a.cote_foret
	if angle < -0.9:
		angle += TAU  # on compte du désert vers la forêt, jusqu'à la plage et au-delà
	if r < 850.0:
		return PRAIRIE
	if absf(angle) < 0.62:
		return Archipel.ROUGE if r > 1650.0 else PRAIRIE
	if angle > 0.0 and angle < 0.53 * a.ouverture:
		return Archipel.FORET
	return PRAIRIE


## Une terre a son milieu, et quelques cellules de ses voisins naturels. Entre les terres : des prairies et des bois.
func _milieu_pays(c: Cellule, a: Archipel, reglages: Reglages) -> int:
	for t in a.terres:
		var loin: float = c.plan.distance_to(t.ou)
		if loin > 1.08 * t.rayon:
			continue
		var voisins: Array = Archipel.VOISINS[t.milieu]
		if loin < 0.45 * t.rayon or c.hasard > 0.38 * voisins.size() / 3.0:
			return t.milieu
		var m: int = voisins[int(c.hasard * 1e4) % voisins.size()]
		if (m == Archipel.FEU and reglages.hostile <= 0.2) or (m == Archipel.MARAIS and c.pas_de_l_eau > 2):
			return t.milieu
		return m
	if c.pas_de_l_eau <= 1 and c.hasard < 0.07:
		return Archipel.MARAIS
	return Archipel.FORET if c.hasard > (0.55 if c.pas_de_l_eau <= 1 else 0.72) else PRAIRIE


# --- Les poches ---

## Ce qui peut se cacher dans un milieu : [milieu, chances sur une cellule].
const CACHES := {
	Archipel.FORET: [[Archipel.CHAMPI, 0.10], [Archipel.CIEL, 0.06]],
	Archipel.ROUGE: [[Archipel.SEL, 0.16]],
	Archipel.FEU: [[Archipel.SOURCES, 0.35]],
	Archipel.CIEL: [[Archipel.CORAIL, 0.2]],
	PRAIRIE: [[Archipel.CIEL, 0.03], [Archipel.CORAIL, 0.02]],
}


func _semer_poches(hasard: RandomNumberGenerator, archipel: Archipel, reglages: Reglages, direction_en: Callable) -> void:
	for c in liste:
		var pays := is_finite(c.plan.x)
		if c.eau or (pays and c.plan.length() < DEPART_M) or c.milieu not in CACHES:
			continue
		# Les cellules du pays de départ sont plus petites, leurs poches aussi.
		var tirage := hasard.randf() * (1.0 if pays else 0.5)
		for cache: Array in CACHES[c.milieu]:
			tirage -= cache[1] * reglages.etrange * 0.5
			if tirage > 0.0:
				continue
			c.rare = true
			var rayon := hasard.randf_range(200.0, 480.0) * Archipel.poche(reglages) * reglages.milieux
			if not pays:
				rayon *= 2.0
			var long := hasard.randf_range(0.5, 2.2) * rayon
			if pays:
				var z := Archipel.Zone.new(cache[0], c.plan, rayon)
				z.allonger(hasard.randf_range(0.0, TAU), long)
				_poser_poche(z, direction_en)
			else:
				var v := Vector3(c.d[0], c.d[1], c.d[2])
				var t := v.cross(Vector3(hasard.randfn(0.0, 1.0), hasard.randfn(0.0, 1.0), hasard.randfn(0.0, 1.0))).normalized() * 0.5 * long
				_inscrire_poche(PackedFloat64Array([c.d[0] * _rayon_m - t.x, c.d[1] * _rayon_m - t.y, c.d[2] * _rayon_m - t.z,
						c.d[0] * _rayon_m + t.x, c.d[1] * _rayon_m + t.y, c.d[2] * _rayon_m + t.z, rayon, cache[0]]), long)
			break


func _poser_poche(z: Archipel.Zone, direction_en: Callable) -> void:
	var a: PackedFloat64Array = direction_en.call(z.points[0].x, z.points[0].y)
	var b: PackedFloat64Array = direction_en.call(z.points[1].x, z.points[1].y)
	poches.append(z)
	var long := z.points[0].distance_to(z.points[1])
	_inscrire_poche(PackedFloat64Array([a[0] * _rayon_m, a[1] * _rayon_m, a[2] * _rayon_m,
			b[0] * _rayon_m, b[1] * _rayon_m, b[2] * _rayon_m, z.rayon, z.milieu]), long)
	_inscrire_pres(_poches_pres, _poches.size() - 1, z.ou, 0.5 * long + z.rayon + DEBORD_POCHE_M)


func _inscrire_poche(p: PackedFloat64Array, long_m: float) -> void:
	_poches.append(p)
	_inscrire_loin(_poches_loin, _poches.size() - 1, 0.5 * (p[0] + p[3]), 0.5 * (p[1] + p[4]), 0.5 * (p[2] + p[5]), 0.5 * long_m + p[6] + DEBORD_POCHE_M)


# --- Les parts ---

## Les parts des milieux en un point du sol. est et nord : infinis loin du départ.
func parts_en(px: float, py: float, pz: float, est: float, nord: float) -> PackedFloat32Array:
	var parts := PackedFloat32Array()
	parts.resize(TOTAL)
	# Les bords ondulent : trois tailles de bruit déplacent le point avant de chercher sa cellule.
	var a := 420.0 * _bruit.en(px, py, pz, 1.0 / 1500.0) + 100.0 * _bruit.en(py, pz, px, 1.0 / 330.0)
	var b := 420.0 * _bruit.en(pz, px, py, 1.0 / 1500.0) + 100.0 * _bruit.en(px, pz, py, 1.0 / 330.0)
	var fin := 26.0 * _bruit.en(py, px, pz, 1.0 / 85.0)
	var x := px + a + fin
	var y := py + b
	var z := pz + 0.7 * (a - b) - fin
	var centres: PackedInt32Array
	var ici: PackedInt32Array
	if est * est + nord * nord < PRES_M * PRES_M:
		# Le même déplacement, vu dans le plan du départ.
		var maille := Vector2i(floori((est + x - px) / MAILLE_PAYS_M), floori((nord + (y - py) * Archipel.DEPART_Z - (z - pz) * Archipel.DEPART_Y) / MAILLE_PAYS_M))
		centres = _pres.get(maille, centres)
		ici = _poches_pres.get(maille, ici)
	else:
		var maille := _cle(x, y, z)
		centres = _loin.get(maille, centres)
		ici = _poches_loin.get(maille, ici)

	var carres := PackedFloat64Array()
	carres.resize(centres.size())
	var mini := INF
	var gagnant := PRAIRIE
	for k in centres.size():
		var i := centres[k]
		var dx := x - _xs[i]
		var dy := y - _ys[i]
		var dz := z - _zs[i]
		var c := dx * dx + dy * dy + dz * dz
		carres[k] = c
		if c < mini:
			mini = c
			gagnant = _milieux[i]
	if mini == INF:
		return parts
	mini = sqrt(mini)
	var limite := mini + COUPE * FONDU_RELIEF_M
	limite *= limite
	var total := 0.0
	var total_net := 0.0
	var seul := true
	for k in centres.size():
		if carres[k] >= limite:
			continue
		var m := _milieux[centres[k]]
		seul = seul and m == gagnant
		var u := (sqrt(carres[k]) - mini) / FONDU_RELIEF_M
		var poids := exp(-u) * (1.0 - smoothstep(COUPE - 1.5, COUPE, u))
		var net := exp(-u * (FONDU_RELIEF_M / FONDU_COULEUR_M))
		total += poids
		total_net += net
		if m >= 0:
			parts[RELIEF + m] += poids
			parts[m] += net
	if seul:
		if gagnant >= 0:
			parts[RELIEF + gagnant] = 1.0
			parts[gagnant] = 1.0
	else:
		for m in NB:
			if parts[RELIEF + m] > 0.0:
				parts[RELIEF + m] /= total
				parts[m] /= total_net
	parts[CREUX] = smoothstep(0.0, 0.85, parts[RELIEF + Archipel.MARAIS])
	parts[TOURS] = smoothstep(0.02, 0.15, parts[RELIEF + Archipel.CIEL])
	parts[PIEDS] = smoothstep(0.003, 0.05, parts[RELIEF + Archipel.CIEL])

	for k in ici:
		var p := _poches[k]
		var ux := p[3] - p[0]
		var uy := p[4] - p[1]
		var uz := p[5] - p[2]
		var t := clampf(((x - p[0]) * ux + (y - p[1]) * uy + (z - p[2]) * uz) / (ux * ux + uy * uy + uz * uz), 0.0, 1.0)
		var dx := x - p[0] - t * ux
		var dy := y - p[1] - t * uy
		var dz := z - p[2] - t * uz
		var dedans: float = p[6] - sqrt(dx * dx + dy * dy + dz * dz)
		if dedans < -DEBORD_POCHE_M:
			continue
		var m := int(p[7])
		if m == Archipel.MARAIS:
			parts[CREUX] = maxf(parts[CREUX], smoothstep(-DEBORD_POCHE_M, -15.0, dedans))
		elif m == Archipel.CIEL:
			parts[TOURS] = maxf(parts[TOURS], smoothstep(-250.0, -150.0, dedans))
			parts[PIEDS] = maxf(parts[PIEDS], smoothstep(-560.0, -200.0, dedans))
		if dedans > -BORD_POCHE_M:
			var part := smoothstep(-BORD_POCHE_M, 0.35 * BORD_POCHE_M, dedans)
			var net := smoothstep(-28.0, 28.0, dedans)
			for j in NB:
				parts[RELIEF + j] *= 1.0 - part
				parts[j] *= 1.0 - net
			parts[RELIEF + m] += part
			parts[m] += net
	return parts
