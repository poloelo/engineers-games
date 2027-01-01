extends RefCounted
## Quel milieu à quel endroit, et le relief propre à chacun.
## Autour du départ, les régions sont dessinées. Ailleurs, elles viennent de la température et de l'humidité.
## Rien ne change après la création : plusieurs fils peuvent s'en servir.
##
## Le relief reste une hauteur par endroit : les arches, les grottes et les surplombs sont des pièces
## posées par monde/semis.gd. Chaque forme haute a une montée naturelle à pied : une rampe qui tourne
## autour des tours, des terrasses qui se fondent par endroits en pente douce.

const Archipel := preload("res://monde/archipel.gd")

const Reglages := preload("res://monde/reglages.gd")

const FORET := Archipel.FORET
const ROUGE := Archipel.ROUGE
const CIEL := Archipel.CIEL
const FEU := Archipel.FEU
const GLACE := Archipel.GLACE
const NB := Archipel.NB

const DEPART_CALME_M := Vector2(125.0, 420.0)  # le relief des milieux naît entre ces distances de l'atelier

## Les tours : une par maille, avec une rampe qui monte autour.
const MAILLE_CIEL_M := 210.0
const MAILLE_DESERT_M := 820.0
const RAMPE_M := 10.0

var _bruit: Callable  ## monde/relief.gd, _bruit(x, y, z, fréquence)
var _archipel: Archipel
var _reglages: Reglages


func _init(bruit: Callable, archipel: Archipel, reglages: Reglages) -> void:
	_bruit = bruit
	_archipel = archipel
	_reglages = reglages


# --- Où ---

## Les parts des milieux autour du départ.
func parts_dessinees(px: float, py: float, pz: float, est: float, nord: float) -> PackedFloat32Array:
	var parts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var flou: float = 0.30 * _bruit.call(px, py, pz, 1.0 / 480.0) + 0.12 * _bruit.call(py, pz, px, 1.0 / 150.0)
	var ici := Vector2(est, nord)
	if ici.length_squared() < 4200.0 * 4200.0:
		var somme := 0.0
		for region in _archipel.regions:
			var e: float = ici.distance_to(region.ou) / region.rayon
			if e < 1.5:
				var part := smoothstep(0.0, 0.2, 1.0 - e + flou)
				parts[region.milieu] += part
				somme += part
		# La plaine du départ et la plage restent dégagées.
		var laisse := smoothstep(330.0, 620.0, ici.length() + 250.0 * flou)
		laisse *= 1.0 - Archipel.secteur(atan2(est, nord), _archipel.plage_azimut, 0.42, 0.2)
		for i in NB:
			parts[i] *= laisse / maxf(1.0, somme)
		return parts
	for terre in _archipel.terres:
		if ici.distance_to(terre.ou) < 1.45 * terre.rayon:
			parts[terre.milieu] = 1.0
			return parts
	if ici.distance_to(_archipel.ile2) < 1.5 * Archipel.ILE2_RAYON_M:
		parts[CIEL] = smoothstep(-0.1, 0.2, flou + 0.1)
	return parts


## Les parts des milieux partout ailleurs. latitude : sinus de la latitude.
func parts_naturelles(px: float, py: float, pz: float, latitude: float, altitude_m: float) -> PackedFloat32Array:
	var parts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
	var chaud: float = 1.15 - 1.5 * absf(latitude) + 0.45 * _bruit.call(px, py, pz, 1.0 / 31000.0) - altitude_m / 1400.0
	var humide: float = _bruit.call(pz, px, py, 1.0 / 17000.0) + 0.35 * _bruit.call(py, pz, px, 1.0 / 5200.0)
	var feu: float = _bruit.call(py, px, pz, 1.0 / 23000.0) + 0.2 * (_reglages.hostile - 1.0)
	var reste := 1.0
	parts[GLACE] = smoothstep(0.08, -0.05, chaud)
	reste -= parts[GLACE]
	parts[FEU] = reste * smoothstep(0.42, 0.5, feu)
	reste -= parts[FEU]
	parts[ROUGE] = reste * smoothstep(-0.02, -0.12, humide)
	reste -= parts[ROUGE]
	parts[CIEL] = reste * smoothstep(0.30, 0.38, humide) * smoothstep(0.35, 0.5, chaud)
	reste -= parts[CIEL]
	parts[FORET] = reste * smoothstep(0.10, 0.18, humide)
	return parts


## Le relief des milieux s'efface près de l'atelier et de la cale, où l'on construit.
func calme(est: float, nord: float) -> float:
	var ici := Vector2(est, nord)
	return smoothstep(DEPART_CALME_M.x, DEPART_CALME_M.y, ici.length()) * smoothstep(90.0, 420.0, ici.distance_to(_archipel.cale))


# --- Le relief ---

## Ce que les milieux ajoutent au sol. est et nord : infinis loin du départ.
## Les places sont données en trois nombres : un Vector3 est en 32 bits et ferait des marches de 15 mm.
func relief_m(px: float, py: float, pz: float, parts: PackedFloat32Array, est: float, nord: float, grand: bool) -> float:
	var total := 0.0
	var prairie := 1.0 - parts[FORET] - parts[ROUGE] - parts[CIEL] - parts[FEU] - parts[GLACE]
	if prairie > 0.0:
		total += prairie * _prairie_m(px, py, pz)
	if parts[FORET] > 0.0:
		total += parts[FORET] * _foret_m(px, py, pz)
	if parts[ROUGE] > 0.0:
		total += parts[ROUGE] * _desert_m(px, py, pz, est, nord, grand)
	if parts[CIEL] > 0.0:
		total += parts[CIEL] * _ciel_m(px, py, pz, est, nord)
	if parts[FEU] > 0.0:
		total += parts[FEU] * _feu_m(px, py, pz)
	if parts[GLACE] > 0.0:
		total += parts[GLACE] * _glace_m(px, py, pz)
	return total


## Des marches de haut_m. net : 1, des falaises entre des replats ; 0, une pente régulière.
static func _terrasses(hauteur: float, haut_m: float, net: float, bord := 0.86) -> float:
	var t := hauteur / haut_m
	var bas := floorf(t)
	var f := t - bas
	return haut_m * (bas + lerpf(f, smoothstep(bord, 1.0, f) + 0.12 * f * (1.0 - f), net))


## Collines, et de petits ressauts de roche à hauteur d'homme.
func _prairie_m(px: float, py: float, pz: float) -> float:
	var h: float = 17.0 * _bruit.call(px, py, pz, 1.0 / 290.0) + 7.0 * _bruit.call(py, pz, px, 1.0 / 95.0)
	var net := smoothstep(0.1, 0.35, _bruit.call(pz, py, px, 1.0 / 210.0) as float)
	return 6.0 + _terrasses(h, 5.0, net, 0.8)


## Des bosses serrées, coupées par des ravins profonds au fond praticable.
func _foret_m(px: float, py: float, pz: float) -> float:
	var h: float = 30.0 * _bruit.call(px, py, pz, 1.0 / 230.0) + 11.0 * _bruit.call(py, pz, px, 1.0 / 70.0)
	var net := smoothstep(-0.1, 0.2, _bruit.call(pz, py, px, 1.0 / 160.0) as float)
	h = 24.0 + _terrasses(h, 9.0, 0.9 * net, 0.75)
	var ravin := absf(_bruit.call(py, px, pz, 1.0 / 310.0) + 0.2 * _bruit.call(px, pz, py, 1.0 / 85.0))
	return lerpf(h - 26.0, h, smoothstep(0.02, 0.13, ravin))


## Un sol plat pour rouler, des plateaux en terrasses, des canyons au fond plat, des buttes isolées.
func _desert_m(px: float, py: float, pz: float, est: float, nord: float, grand: bool) -> float:
	var sol: float = 1.1 * _bruit.call(px, py, pz, 1.0 / 60.0) + 2.5 * _bruit.call(pz, px, py, 1.0 / 260.0)
	var haut := 110.0 if grand else 78.0
	var echelle := 2.3 if grand else 1.0
	var champ: float = (0.7 * _bruit.call(px, py, pz, 1.0 / (430.0 * echelle)) + 0.3 * _bruit.call(py, pz, px, 1.0 / (170.0 * echelle))
			+ 0.05 * _bruit.call(pz, px, py, 1.0 / 42.0))
	# Peu de plateaux dans le grand désert : l'essentiel se roule à fond.
	var debut := 0.06 if grand else -0.34
	var plateau := haut * smoothstep(debut, debut + 0.34, champ)
	if plateau > 0.0:
		var net := smoothstep(-0.22, 0.0, _bruit.call(pz, py, px, 1.0 / 370.0) as float)
		plateau = _terrasses(plateau, 19.5, net, 0.9)
		var gorge := absf(_bruit.call(py, px, pz, 1.0 / (330.0 * echelle)) + 0.22 * _bruit.call(px, pz, py, 1.0 / (88.0 * echelle)))
		plateau *= smoothstep(0.045, 0.088, gorge)
	if grand and is_finite(est):
		plateau = maxf(plateau, _tours_m(est, nord, MAILLE_DESERT_M, 3))
	return sol + plateau


## Une forêt de tours de pierre au-dessus d'un sol doux. Leurs sommets touchent les jardins suspendus.
func _ciel_m(px: float, py: float, pz: float, est: float, nord: float) -> float:
	var sol: float = 9.0 * _bruit.call(px, py, pz, 1.0 / 140.0) + 2.0 * _bruit.call(py, pz, px, 1.0 / 40.0)
	if is_finite(est):
		return sol + _tours_m(est, nord, MAILLE_CIEL_M, 2)
	return sol + 75.0 * smoothstep(0.38, 0.47, _bruit.call(pz, px, py, 1.0 / 95.0) as float)


## Roche noire et cassante, coulées de lave dans leur lit, gradins de basalte.
func _feu_m(px: float, py: float, pz: float) -> float:
	var h: float = 26.0 * _bruit.call(px, py, pz, 1.0 / 210.0) + 9.0 * _bruit.call(py, pz, px, 1.0 / 64.0)
	var net := smoothstep(-0.1, 0.25, _bruit.call(pz, py, px, 1.0 / 190.0) as float)
	h = 20.0 + _terrasses(h, 7.0, net, 0.82)
	h += 3.2 * (1.0 - absf(_bruit.call(py, px, pz, 1.0 / 23.0))) ** 3
	var large := 0.030 * _reglages.hostile
	return h - 7.0 * signf(large) * smoothstep(large + 0.045, large + 0.005, lit_de_lave(px, py, pz))


## Distance au milieu d'une coulée, sans unité : la lave est en dessous de 0,03 pour une hostilité normale.
func lit_de_lave(px: float, py: float, pz: float) -> float:
	return absf(_bruit.call(pz, px, py, 1.0 / 420.0) + 0.16 * _bruit.call(px, py, pz, 1.0 / 110.0))


## Un glacier : longues vagues de neige, crevasses, marches de glace.
func _glace_m(px: float, py: float, pz: float) -> float:
	var h: float = 34.0 * _bruit.call(px, py, pz, 1.0 / 520.0) + 5.0 * _bruit.call(py, pz, px, 1.0 / 120.0)
	var net := smoothstep(0.0, 0.2, _bruit.call(pz, py, px, 1.0 / 300.0) as float)
	h = _terrasses(h, 12.0, net, 0.9) + 0.5 * _bruit.call(px, pz, py, 1.0 / 14.0)
	# Les crevasses se referment par endroits : on en ressort à pied.
	var fente := absf(_bruit.call(py, px, pz, 1.0 / 260.0) + 0.1 * _bruit.call(px, pz, py, 1.0 / 50.0))
	var fond := 30.0 * smoothstep(-0.25, 0.3, _bruit.call(pz, px, py, 1.0 / 170.0) as float)
	return h - minf(1.5, _reglages.hostile) * fond * smoothstep(0.05, 0.022, fente)


# --- Les tours ---

## La tour de cette maille : est, nord, rayon du sommet, hauteur. Hauteur nulle : pas de tour.
func tour(maille: Vector2i, cote_m: float) -> Vector4:
	var h := hash(Vector4i(maille.x, maille.y, int(cote_m), _reglages.graine))
	var a := float(h & 0xff) / 255.0
	var b := float((h >> 8) & 0xff) / 255.0
	var c := float((h >> 16) & 0xff) / 255.0
	var d := float((h >> 24) & 0xff) / 255.0
	var place := (Vector2(maille) + Vector2(0.3 + 0.4 * a, 0.3 + 0.4 * b)) * cote_m
	if cote_m == MAILLE_CIEL_M:
		return Vector4(place.x, place.y, 11.0 + 17.0 * c, 30.0 + 85.0 * d * d if c < 0.45 + 0.45 * _reglages.etrange else 0.0)
	return Vector4(place.x, place.y, 55.0 + 95.0 * c, 75.0 + 85.0 * d if c < 0.8 else 0.0)


func _tours_m(est: float, nord: float, cote_m: float, tours_max: int) -> float:
	var ici := Vector2i(floori(est / cote_m), floori(nord / cote_m))
	var plus_haut := 0.0
	for i in range(-1, 2):
		for j in range(-1, 2):
			var t := tour(ici + Vector2i(i, j), cote_m)
			if t.w <= 0.0:
				continue
			var e := Vector2(est - t.x, nord - t.y)
			var r := e.length()
			if r < t.z + RAMPE_M * (tours_max + 1.5) + 30.0:
				plus_haut = maxf(plus_haut, _tour_m(e, r, t))
	return plus_haut


## Un sommet plat, puis une rampe qui descend en tournant. Entre deux spires, la paroi est à pic.
static func _tour_m(e: Vector2, r: float, t: Vector4) -> float:
	var angle := e.angle()
	# Contour irrégulier, le même à toutes les hauteurs.
	var creux := 1.0 + 0.10 * sin(3.0 * angle + t.z) + 0.05 * sin(7.0 * angle + t.w)
	var u := maxf(0.0, (r / creux - t.z) / RAMPE_M) + angle / TAU + 0.5
	# Une spire par tranche de hauteur, pour que la rampe ne dépasse jamais 15 degrés.
	var spires := maxf(1.0, t.w / (0.25 * TAU * (t.z + RAMPE_M)))
	# u < 1 : le sommet. Son bord recule d'une largeur de rampe en un tour, et c'est là qu'elle arrive.
	var k := floorf(u)
	var tourne := 0.5 - angle / TAU
	var descente := 0.0 if k < 1.0 else k - 1.0 + tourne
	var suivante := k + tourne
	# Le sol a un sommet par mètre : la paroi prend trois mètres.
	descente = lerpf(descente, suivante, smoothstep(0.66, 0.98, u - k))
	return maxf(0.0, t.w * (1.0 - descente / spires))
