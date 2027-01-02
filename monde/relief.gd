extends RefCounted
## L'altitude du sol de toute la planète, selon la direction depuis son centre.
## Affichage et collisions passent par altitude_m(), et par elle seule.
## Après création, rien ne change : plusieurs fils peuvent l'appeler en même temps.

const Archipel := preload("res://monde/archipel.gd")
const Biomes := preload("res://monde/biomes.gd")
const Reglages := preload("res://monde/reglages.gd")
const Grottes := preload("res://monde/grottes.gd")
const Rivieres := preload("res://monde/rivieres.gd")

const RAYON_M := 159155.0  # 1000 km de tour
const RAYON_PLAT_M := 6.0  # sol plat sous l'atelier
const RAYON_RACCORD_M := 120.0  # au-delà, le relief est entier

## Direction de l'atelier, vers 35 degrés de latitude. L'axe de la planète est Y.
const DEPART_X := 0.0
const DEPART_Y := 0.5735764363510461
const DEPART_Z := 0.8191520442889918

const NIVEAU_COTE := 0.02  # valeur du bruit des continents au bord de l'eau
const ARRONDI_CRETE := 0.02
const COTE_TABLE := 64
const MER_GLACE := 3  # Mer.GLACE de monde/astres.gd

var fiche: RefCounted  ## monde/astres.gd, ou rien pour la planète du départ.
var rayon_m := RAYON_M
var niveau_fin := 13  ## Les plus petits morceaux de sol font environ 30 m.
var altitude_depart_m := 0.0  ## Celle du relief naturel à cet endroit, gardée à plat autour.

var reglages: Reglages
var archipel: Archipel
var biomes: Biomes
var grottes := Grottes.new()
var rivieres := Rivieres.new()
## Volcans et cratères des autres planètes : direction x, y, z, rayon, hauteur, niveau du fond.
var bouches: Array[PackedFloat64Array] = []
var geants: Array[Vector2] = []  ## Les arbres géants : est, nord.

var _table := PackedFloat32Array()


## fiche : celle d'une autre planète, voir monde/astres.gd. Rien : celle du départ.
func _init(graine := 8, p_reglages: Reglages = null, p_fiche: RefCounted = null) -> void:
	reglages = p_reglages if p_reglages else Reglages.new(graine)
	fiche = p_fiche
	# Pas de bruit de Godot ici : il arrondit ses coordonnées à 16 mm, ce qui fait des marches
	# dans les pentes, même quand il ne sert qu'aux continents.
	var hasard := RandomNumberGenerator.new()
	hasard.seed = reglages.graine
	_table.resize(COTE_TABLE * COTE_TABLE * COTE_TABLE)
	for i in _table.size():
		_table[i] = hasard.randf_range(-1.0, 1.0)
	if fiche:
		rayon_m = fiche.rayon_m
		# Toujours un sommet par mètre environ, quelle que soit la taille.
		niveau_fin = 13 + roundi(log(rayon_m / RAYON_M) / log(2.0))
		biomes = Biomes.new(_bruit, null, reglages)
		_creuser_bouches(hasard)
		return
	altitude_depart_m = Archipel.PLAINE_M
	archipel = Archipel.new(reglages)
	biomes = Biomes.new(_bruit, archipel, reglages)
	var altitude_en := func(est: float, nord: float) -> float:
		var d := direction(est, nord)
		return _altitude_archipel_m(d[0] * RAYON_M, d[1] * RAYON_M, d[2] * RAYON_M, est, nord)
	archipel.trouver_cale(altitude_en)
	biomes.dresser(altitude_en)
	rivieres.tracer(archipel, reglages, altitude_en)
	biomes.degager(rivieres.ecart_m)
	archipel.tracer_chemins(altitude_en, rivieres.surface_m)
	rivieres.creuser_mare(archipel, func(est: float, nord: float) -> float:
		var d := direction(est, nord)
		return altitude_m(d[0], d[1], d[2]))
	grottes.chercher(archipel, reglages.graine, altitude_en, biomes.sur_une_tour)
	for region in archipel.regions:
		if region.milieu == Archipel.FORET:
			_planter_geant(region.ou, 330.0, 620.0, altitude_en)
	for terre in archipel.terres:
		if terre.milieu == Archipel.FORET:
			for i in 5:
				_planter_geant(terre.ou + Archipel.vers(i * TAU / 5.0) * 0.5 * terre.rayon, 0.0, 300.0, altitude_en)


## Sur l'endroit le plus plat trouvé autour, hors de l'eau et des chemins.
func _planter_geant(autour: Vector2, mini_m: float, maxi_m: float, altitude_en: Callable) -> void:
	var mieux := INF
	var place := Vector2.ZERO
	for i in 40:
		var ou := autour + Vector2.from_angle(i * 2.4 + reglages.graine) * lerpf(mini_m, maxi_m, i / 40.0)
		var d := direction(ou.x, ou.y)
		var h: float = altitude_en.call(ou.x, ou.y)
		if h < 8.0 or h > 300.0 or archipel.ecart_chemin_m(ou) < 16.0 or rivieres.ecart_m(ou.x, ou.y) < 22.0 or milieux_en(d[0], d[1], d[2], h)[Archipel.FORET] < 0.7:
			continue
		var ecart := 0.0
		for k in 6:
			var q := ou + Vector2.from_angle(k * TAU / 6.0) * 9.0
			ecart = maxf(ecart, absf(altitude_en.call(q.x, q.y) - h))
		if ecart < mieux:
			mieux = ecart
			place = ou
	if mieux < 6.0:
		geants.append(place)


## Est et nord d'une direction, dans le plan du départ. Infini de l'autre côté de la planète.
static func plan(d: PackedFloat64Array) -> Vector2:
	if d[1] * DEPART_Y + d[2] * DEPART_Z <= 0.0:
		return Vector2(INF, INF)
	return Vector2(d[0] * RAYON_M, (d[1] * DEPART_Z - d[2] * DEPART_Y) * RAYON_M)


## Les plantes se groupent en taches d'une cinquantaine de mètres.
func bosquet(d: PackedFloat64Array, decalage := 0.0) -> bool:
	return _bruit(d[1] * rayon_m, d[2] * rayon_m, d[0] * rayon_m, 1.0 / 58.0) + decalage > 0.08


## Comme plan(), mais rien sur une autre planète : pas d'atelier, pas de chemins, pas de rivières.
func place(d: PackedFloat64Array) -> Vector2:
	return Vector2(INF, INF) if fiche else plan(d)


## De la lave ici ? 0 : non, 1 : en plein milieu d'une coulée ou dans le cratère.
func lave(d: PackedFloat64Array, altitude: float) -> float:
	var large := 0.030 * reglages.hostile
	var force := smoothstep(large + 0.008, large, biomes.lit_de_lave(d[0] * rayon_m, d[1] * rayon_m, d[2] * rayon_m)) if large > 0.0 and altitude > 7.0 else 0.0
	var ou := place(d)
	for b in bouches:
		if b[5] > 0.0 and b[0] * d[0] + b[1] * d[1] + b[2] * d[2] > 1.0 - 0.5 * pow(0.3 * b[3] / rayon_m, 2.0):
			return 1.0 if altitude < b[5] + 1.0 else 0.0
	if is_finite(ou.x):
		if biomes.calme(ou.x, ou.y) < 0.98 or archipel.montagne_m(ou.x, ou.y, 0.0) > 60.0:
			force = 0.0
		force *= smoothstep(5.0, 11.0, archipel.ecart_chemin_m(ou)) * smoothstep(3.0, 9.0, rivieres.ecart_m(ou.x, ou.y))
		for terre in archipel.terres:
			if terre.milieu == Archipel.FEU and ou.distance_to(terre.ou) < 1.3 * Archipel.CRATERE_M:
				return 1.0 if altitude < Archipel.LAC_DE_LAVE_M + 2.0 else 0.0
	return force


## L'eau d'une source en gradins, à cet endroit. part : celle du milieu.
func bassin(d: PackedFloat64Array, altitude: float) -> float:
	var ou := place(d)
	if altitude < 7.0 or (is_finite(ou.x) and (archipel.ecart_chemin_m(ou) < 12.0 or archipel.montagne_m(ou.x, ou.y, 0.0) > 60.0)):
		return 0.0
	return biomes.bassin(d[0] * rayon_m, d[1] * rayon_m, d[2] * rayon_m)


## Direction du point (est, nord) du plan de départ. L'inverse exact du calcul de altitude_m().
static func direction(est: float, nord: float) -> PackedFloat64Array:
	var haut := sqrt(RAYON_M * RAYON_M - est * est - nord * nord)
	return PackedFloat64Array([est / RAYON_M, (DEPART_Y * haut + DEPART_Z * nord) / RAYON_M,
			(DEPART_Z * haut - DEPART_Y * nord) / RAYON_M])


## (x, y, z) : direction de longueur 1. L'océan est au niveau zéro, le fond est négatif.
## trouvees : reçoit les parts des milieux si on les a calculées en chemin, pour milieux_en().
func altitude_m(x: float, y: float, z: float, trouvees: Array = []) -> float:
	if fiche:
		return _altitude_autre_m(x, y, z, trouvees)
	# Plan posé au départ : est vers +X, nord vers le pôle +Y.
	var est := x * RAYON_M
	var nord := (y * DEPART_Z - z * DEPART_Y) * RAYON_M
	var ecart_m := INF
	if y * DEPART_Y + z * DEPART_Z > 0.0:
		ecart_m = sqrt(est * est + nord * nord)
	if ecart_m >= Archipel.RACCORD_M:
		return _altitude_naturelle_m(x, y, z)
	var altitude := _altitude_archipel_m(x * RAYON_M, y * RAYON_M, z * RAYON_M, est, nord, trouvees)
	if ecart_m > Archipel.RAYON_M:
		altitude = lerpf(altitude, _altitude_naturelle_m(x, y, z), smoothstep(Archipel.RAYON_M, Archipel.RACCORD_M, ecart_m))
	if ecart_m < RAYON_RACCORD_M:
		altitude = lerpf(altitude_depart_m, altitude, smoothstep(RAYON_PLAT_M, RAYON_RACCORD_M, ecart_m))
		altitude = rivieres.creuser_m(est, nord, altitude)  # la mare, dans la plaine déjà aplanie
	elif ecart_m < 1.3 * Archipel.ILE_M:
		altitude = grottes.tailler_m(est, nord, altitude)
	return altitude


func _altitude_archipel_m(px: float, py: float, pz: float, est: float, nord: float, trouvees: Array = []) -> float:
	var grain := 70.0 * _bruit(px, py, pz, 1.0 / 420.0) + 30.0 * _bruit(py, pz, px, 1.0 / 130.0)
	grain += 9.0 * _bruit(pz, px, py, 1.0 / 37.0)
	var large := 220.0 * _bruit(py, pz, px, 1.0 / 1300.0)
	var forme := archipel.forme_m(est, nord, grain, large)
	if forme < -60.0:
		return forme + 0.3 * grain
	var parts := biomes.parts_dessinees(px, py, pz, est, nord)
	trouvees.append(parts)
	var creux := parts[Biomes.CREUX] if forme > 0.4 else 0.0
	forme = lerpf(forme, 0.4, creux)
	# Presque rien sur la plaine et la plage, beaucoup sur les pentes de la montagne.
	var rude := smoothstep(100.0, 500.0, forme)
	var plat := smoothstep(1.0, 20.0, forme)
	var altitude := forme + (0.05 * plat + 0.45 * rude) * grain
	altitude += (0.6 * plat + 2.5 * rude) * _bruit(px, py, pz, 1.0 / 17.0) + 0.12 * _bruit(py, pz, px, 1.0 / 6.0)
	# L'île 2 garde sa grande plaque lisse : c'est sa silhouette qu'on vise depuis le sommet.
	var sur_ile2 := Vector2(est, nord).distance_to(archipel.ile2) < 2.0 * Archipel.ILE2_RAYON_M
	# Des arêtes et des couloirs sur la montagne.
	if not sur_ile2:
		altitude += rude * (190.0 * (0.33 - absf(_bruit(pz, px, py, 1.0 / 310.0))) + 50.0 * (0.33 - absf(_bruit(py, px, pz, 1.0 / 105.0)))) * smoothstep(60.0, 260.0, Vector2(est, nord).distance_to(archipel.sommet))
	var place := smoothstep(4.0, 24.0, forme) * biomes.calme(est, nord)
	if est * est + nord * nord < 9.0e6:
		place *= 1.0 - smoothstep(60.0, 320.0, archipel.montagne_m(est, nord, 0.0))
	elif parts[Archipel.FEU] > 0.0:
		place *= 1.0 - 0.75 * smoothstep(120.0, 420.0, forme)
	if sur_ile2:
		place *= 0.25
	if place > 0.0:
		altitude += place * reglages.relief * biomes.relief_m(px, py, pz, parts, est, nord, est * est + nord * nord > 2.5e7)
	if creux > 0.0:
		altitude += creux * biomes.marais_m(px, py, pz)
	if est * est + nord * nord >= RAYON_RACCORD_M * RAYON_RACCORD_M:
		altitude = rivieres.creuser_m(est, nord, altitude)
	return archipel.tailler_m(est, nord, altitude)


## Les parts des milieux : voir monde/archipel.gd. La suite de la liste vient de monde/biomes.gd.
func milieux_en(x: float, y: float, z: float, altitude: float, trouvees: Array = []) -> PackedFloat32Array:
	if fiche:
		if trouvees.is_empty():
			_altitude_autre_m(x, y, z, trouvees)
		return trouvees[0]
	var est := x * RAYON_M
	var nord := (y * DEPART_Z - z * DEPART_Y) * RAYON_M
	var ecart_m := INF
	if y * DEPART_Y + z * DEPART_Z > 0.0:
		ecart_m = sqrt(est * est + nord * nord)
	var px := x * RAYON_M
	var py := y * RAYON_M
	var pz := z * RAYON_M
	if ecart_m >= Archipel.RACCORD_M:
		return biomes.parts_naturelles(px, py, pz, y, altitude)
	var ici_parts: PackedFloat32Array = trouvees[0] if trouvees else biomes.parts_dessinees(px, py, pz, est, nord)
	# Une ceinture d'arbres sur les flancs de la montagne, et des arbres le long des rivières du désert.
	if altitude > 90.0 and ecart_m < 3000.0:
		var ceinture := smoothstep(90.0, 130.0, altitude) * smoothstep(400.0, 300.0, altitude)
		if ceinture > 0.0 and archipel.montagne_m(est, nord, 0.0) > 60.0:
			for i in [Archipel.ROUGE, Archipel.CORAIL, Archipel.CHAMPI]:
				ici_parts[i] *= 1.0 - ceinture
			var reste := 1.0
			for i in Archipel.NB:
				reste -= ici_parts[i]
			ici_parts[Archipel.FORET] += reste * ceinture
	var rive := rivieres.rive(est, nord)
	if rive > 0.0:
		for i in [Archipel.ROUGE, Archipel.SEL]:
			ici_parts[Archipel.FORET] += 0.75 * rive * ici_parts[i]
			ici_parts[i] *= 1.0 - rive
	if ecart_m > Archipel.RAYON_M:
		var loin := biomes.parts_naturelles(px, py, pz, y, altitude)
		var melange := smoothstep(Archipel.RAYON_M, Archipel.RACCORD_M, ecart_m)
		for i in ici_parts.size():
			ici_parts[i] = lerpf(ici_parts[i], loin[i], melange)
	return ici_parts


## Une autre planète : ses continents, ses montagnes, ses volcans ou ses cratères, puis ses milieux.
func _altitude_autre_m(x: float, y: float, z: float, trouvees: Array) -> float:
	# Autant de continents que sur la planète du départ, quelle que soit la taille.
	var cx := x * RAYON_M
	var cy := y * RAYON_M
	var cz := z * RAYON_M
	var px := x * rayon_m
	var py := y * rayon_m
	var pz := z * rayon_m
	var terre: float = (0.55 * _bruit(0.8 * cx + 0.6 * cy, 0.8 * cy - 0.6 * cx, cz, 1.0 / 95000.0)
			+ 0.27 * _bruit(cx, 0.8 * cy + 0.6 * cz, 0.8 * cz - 0.6 * cy, 1.0 / 43000.0)
			+ 0.13 * _bruit(0.6 * cx + 0.8 * cz, cy, 0.6 * cz - 0.8 * cx, 1.0 / 19000.0)
			+ 0.06 * _bruit(cy, cz, cx, 1.0 / 8000.0)) - fiche.cote
	var altitude: float = terre * (fiche.continents_m if terre > 0.0 else 3000.0)
	var sec := smoothstep(-0.02, 0.04, terre)
	altitude += sec * (34.0 * _bruit(px, py, pz, 1.0 / 1300.0) + 14.0 * _bruit(py, pz, px, 1.0 / 420.0))
	if terre > 0.02:
		var crete := _crete(_bruit(px, py, pz, 1.0 / 9000.0))
		var montagne := crete * crete
		crete = _crete(_bruit(py, pz, px, 1.0 / 3600.0))
		montagne *= 1.0 + 0.5 * crete * crete
		crete = _crete(_bruit(pz, px, py, 1.0 / 1500.0))
		montagne *= 1.0 + 0.2 * crete * crete
		altitude += fiche.montagnes_m * reglages.relief * smoothstep(0.02, 0.26, terre) * maxf(0.0, montagne - 0.55)
	# Le fond d'un cratère de lave est plat et nu : pas de relief par-dessus.
	var calme := 1.0
	var roche := 0.0
	for b in bouches:
		var proche := b[0] * x + b[1] * y + b[2] * z
		var limite := b[3] / rayon_m
		if proche < 1.0 - 0.5 * limite * limite:
			continue
		var r := sqrt(maxf(0.0, 2.0 * (1.0 - proche))) / limite
		r += 0.035 * _bruit(px, py, pz, 1.0 / 900.0) * smoothstep(0.0, 0.3, r) * smoothstep(1.0, 0.8, r)
		roche = maxf(roche, 1.0 - smoothstep(0.55, 1.0, r))
		if b[5] > 0.0:
			# Un volcan : les flancs se redressent vers le bord, puis le cratère et son lac.
			var flanc := b[4] * pow(1.0 - smoothstep(0.16, 1.0, r), 1.7)
			altitude = maxf(altitude, 0.0) + flanc if altitude > 0.0 else altitude + flanc
			altitude = lerpf(b[5] - 6.0, altitude, smoothstep(0.10, 0.19, r))
			calme = minf(calme, lerpf(0.12, 1.0, smoothstep(0.2, 0.8, r)) * smoothstep(0.12, 0.2, r))
		else:
			# Un choc : un fond plat, un rebord, et la matière retombée autour.
			altitude += b[4] * (smoothstep(1.0, 0.62, r) * smoothstep(0.44, 0.60, r) - 1.3 * smoothstep(0.58, 0.40, r))
	if fiche.mer == MER_GLACE:
		# La mer a gelé jusqu'au fond : une banquise, et ses rides.
		var bord := altitude - 3.0
		altitude = 3.0 + 0.5 * (bord + sqrt(bord * bord + 36.0))
	var parts: PackedFloat32Array = biomes.parts_de(fiche.milieux, px, py, pz, altitude, 0.9 * roche)
	trouvees.append(parts)
	if altitude > 1.0:
		altitude += calme * smoothstep(1.0, 24.0, altitude) * reglages.relief * biomes.relief_m(px, py, pz, parts, INF, INF, true)
	var marais := parts[Archipel.MARAIS]
	if marais > 0.0:
		altitude = lerpf(altitude, 0.4 + biomes.marais_m(px, py, pz), marais)
	if fiche.mer == MER_GLACE and altitude < 8.0:
		var creux := altitude - 2.0
		altitude = 2.0 + 0.5 * (creux + sqrt(creux * creux + 16.0)) - 0.5 * (sqrt(52.0) - 6.0) * smoothstep(2.0, 8.0, altitude)  # jamais sous la banquise
	return altitude


## Tire la place des volcans ou des cratères.
func _creuser_bouches(hasard: RandomNumberGenerator) -> void:
	var feu: bool = fiche.volcans > 0
	for i in maxi(fiche.volcans, fiche.crateres):
		var y := hasard.randf_range(-0.95, 0.95)
		var a := hasard.randf_range(0.0, TAU)
		var q := sqrt(1.0 - y * y)
		var large := (hasard.randf_range(3200.0, 8500.0) if feu else 700.0 * pow(9.0, hasard.randf())) * sqrt(rayon_m / (86000.0 if feu else 27000.0))
		var haut := (0.24 if feu else 0.13) * large * reglages.relief * (1.0 if feu else 0.5)
		var d := PackedFloat64Array([q * cos(a), y, q * sin(a), large, haut, 0.0])
		if feu:
			var libre := true
			for b in bouches:
				libre = libre and acos(clampf(b[0] * d[0] + b[1] * d[1] + b[2] * d[2], -1.0, 1.0)) * rayon_m > 1.1 * (b[3] + large)
			if not libre:
				continue
			d[5] = maxf(40.0, 0.72 * haut)
		bouches.append(d)


func _altitude_naturelle_m(x: float, y: float, z: float) -> float:
	var px := x * RAYON_M
	var py := y * RAYON_M
	var pz := z * RAYON_M
	# Axes tournés d'une octave à l'autre, pour que la grille du bruit ne se voie pas.
	var terre := (0.55 * _bruit(0.8 * px + 0.6 * py, 0.8 * py - 0.6 * px, pz, 1.0 / 95000.0)
			+ 0.27 * _bruit(px, 0.8 * py + 0.6 * pz, 0.8 * pz - 0.6 * py, 1.0 / 43000.0)
			+ 0.13 * _bruit(0.6 * px + 0.8 * pz, py, 0.6 * pz - 0.8 * px, 1.0 / 19000.0)
			+ 0.06 * _bruit(py, pz, px, 1.0 / 8000.0)) - NIVEAU_COTE
	var altitude := terre * (600.0 if terre > 0.0 else 6000.0)
	if terre > -0.03:
		var cote := smoothstep(-0.03, 0.05, terre)
		altitude += cote * (40.0 * _bruit(px, py, pz, 1.0 / 1300.0) + 18.0 * _bruit(py, pz, px, 1.0 / 420.0)
				+ 6.0 * _bruit(pz, px, py, 1.0 / 130.0) + 1.5 * _bruit(px, py, pz, 1.0 / 37.0)
				+ 0.25 * _bruit(py, pz, px, 1.0 / 9.0))
	if terre > 0.06:
		# Crêtes : là où le bruit change de signe. Chaque octave est plus forte près des crêtes.
		var crete := _crete(_bruit(px, py, pz, 1.0 / 13000.0))
		var montagne := crete * crete
		crete = _crete(_bruit(py, pz, px, 1.0 / 5200.0))
		montagne += 0.4 * montagne * crete * crete
		crete = _crete(_bruit(pz, px, py, 1.0 / 2100.0))
		montagne += 0.18 * montagne * crete * crete
		montagne += 0.07 * montagne * _bruit(px, py, pz, 1.0 / 800.0)
		altitude += 1100.0 * smoothstep(0.06, 0.28, terre) * montagne
	if terre > 0.0 and altitude > 4.0:
		altitude += (reglages.relief * smoothstep(4.0, 30.0, altitude) * (1.0 - 0.8 * smoothstep(300.0, 700.0, altitude))
				* biomes.relief_m(px, py, pz, biomes.parts_naturelles(px, py, pz, y, altitude), INF, INF, true))
	return altitude


## 1 là où le bruit change de signe, moins ailleurs. Le sommet est arrondi, pas cassé.
static func _crete(bruit: float) -> float:
	return 1.0 - sqrt(bruit * bruit + ARRONDI_CRETE * ARRONDI_CRETE)


## Bruit de -1 à 1 : des valeurs au hasard sur une grille, reliées en douceur.
## Tout le calcul est en 64 bits. Il se répète toutes les 64 mailles.
func _bruit(px: float, py: float, pz: float, frequence: float) -> float:
	px *= frequence
	py *= frequence
	pz *= frequence
	var i := floori(px)
	var j := floori(py)
	var k := floori(pz)
	var u := px - i
	var v := py - j
	var w := pz - k
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	w = w * w * (3.0 - 2.0 * w)
	var i1 := (i + 1) & 63
	i &= 63
	var a := ((k & 63) << 12) | ((j & 63) << 6)
	var b := ((k & 63) << 12) | (((j + 1) & 63) << 6)
	var c := (((k + 1) & 63) << 12) | ((j & 63) << 6)
	var d := (((k + 1) & 63) << 12) | (((j + 1) & 63) << 6)
	var va := _table[a | i]
	va += u * (_table[a | i1] - va)
	var vb := _table[b | i]
	vb += u * (_table[b | i1] - vb)
	var vc := _table[c | i]
	vc += u * (_table[c | i1] - vc)
	var vd := _table[d | i]
	vd += u * (_table[d | i1] - vd)
	va += v * (vb - va)
	vc += v * (vd - vc)
	return va + w * (vc - va)
