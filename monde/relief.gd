extends RefCounted
## L'altitude du sol de toute la planète, selon la direction depuis son centre.
## Affichage et collisions passent par altitude_m(), et par elle seule.
## Après création, rien ne change : plusieurs fils peuvent l'appeler en même temps.

const Archipel := preload("res://monde/archipel.gd")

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

var altitude_depart_m := 0.0  ## Celle du relief naturel à cet endroit, gardée à plat autour.

var archipel := Archipel.new()

var _table := PackedFloat32Array()


func _init(graine := 8) -> void:
	# Pas de bruit de Godot ici : il arrondit ses coordonnées à 16 mm, ce qui fait des marches
	# dans les pentes, même quand il ne sert qu'aux continents.
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine
	_table.resize(COTE_TABLE * COTE_TABLE * COTE_TABLE)
	for i in _table.size():
		_table[i] = hasard.randf_range(-1.0, 1.0)
	altitude_depart_m = Archipel.PLAINE_M
	archipel.tracer_chemin(func(est: float, nord: float) -> float:
		var d := direction(est, nord)
		return _altitude_archipel_m(d[0] * RAYON_M, d[1] * RAYON_M, d[2] * RAYON_M, est, nord))


## Direction du point (est, nord) du plan de départ. L'inverse exact du calcul de altitude_m().
static func direction(est: float, nord: float) -> PackedFloat64Array:
	var haut := sqrt(RAYON_M * RAYON_M - est * est - nord * nord)
	return PackedFloat64Array([est / RAYON_M, (DEPART_Y * haut + DEPART_Z * nord) / RAYON_M,
			(DEPART_Z * haut - DEPART_Y * nord) / RAYON_M])


## (x, y, z) : direction de longueur 1. L'océan est au niveau zéro, le fond est négatif.
func altitude_m(x: float, y: float, z: float) -> float:
	# Plan posé au départ : est vers +X, nord vers le pôle +Y.
	var est := x * RAYON_M
	var nord := (y * DEPART_Z - z * DEPART_Y) * RAYON_M
	var ecart_m := INF
	if y * DEPART_Y + z * DEPART_Z > 0.0:
		ecart_m = sqrt(est * est + nord * nord)
	if ecart_m >= Archipel.RACCORD_M:
		return _altitude_naturelle_m(x, y, z)
	var altitude := _altitude_archipel_m(x * RAYON_M, y * RAYON_M, z * RAYON_M, est, nord)
	if ecart_m > Archipel.RAYON_M:
		altitude = lerpf(altitude, _altitude_naturelle_m(x, y, z), smoothstep(Archipel.RAYON_M, Archipel.RACCORD_M, ecart_m))
	if ecart_m < RAYON_RACCORD_M:
		altitude = lerpf(altitude_depart_m, altitude, smoothstep(RAYON_PLAT_M, RAYON_RACCORD_M, ecart_m))
	return altitude


func _altitude_archipel_m(px: float, py: float, pz: float, est: float, nord: float) -> float:
	var grain := 70.0 * _bruit(px, py, pz, 1.0 / 420.0) + 30.0 * _bruit(py, pz, px, 1.0 / 130.0)
	grain += 9.0 * _bruit(pz, px, py, 1.0 / 37.0)
	var large := 220.0 * _bruit(py, pz, px, 1.0 / 1300.0)
	var forme := archipel.forme_m(est, nord, grain, large)
	if forme < -60.0:
		return forme + 0.3 * grain
	# Presque rien sur la plaine et la plage, beaucoup sur les pentes de la montagne.
	var rude := smoothstep(100.0, 500.0, forme)
	var plat := smoothstep(1.0, 20.0, forme)
	var altitude := forme + (0.05 * plat + 0.45 * rude) * grain
	altitude += (0.6 * plat + 2.5 * rude) * _bruit(px, py, pz, 1.0 / 17.0) + 0.12 * _bruit(py, pz, px, 1.0 / 6.0)
	return archipel.tailler_m(est, nord, altitude)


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
