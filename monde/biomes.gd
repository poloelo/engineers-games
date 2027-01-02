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
const CHAMPI := Archipel.CHAMPI
const SEL := Archipel.SEL
const SOURCES := Archipel.SOURCES
const MARAIS := Archipel.MARAIS
const CORAIL := Archipel.CORAIL
const NB := Archipel.NB

## Après les parts des milieux, ce qui déborde d'un milieu chez ses voisins.
const TOURS := Archipel.NB  # part des tours de pierre, qui sortent aussi de la forêt ou du marais d'à côté
const CREUX := Archipel.NB + 1  # combien le marais abaisse le sol
const PIEDS := Archipel.NB + 2  # combien les chaînes s'effacent autour des tours
## Puis les mêmes parts, mais pour le relief. La couleur change en quelques dizaines de mètres, le relief
## en quelques centaines : un plateau finit en pente, pas en mur au bord de la prairie.
const RELIEF := Archipel.NB + 3
const TOTAL := RELIEF + Archipel.NB

const LISIERE_M := 380.0  # largeur du mélange des reliefs
const LISIERE_POCHE_M := 130.0  # celle des petits milieux, qui n'auraient plus de relief à eux
const POCHES := [SEL, SOURCES, CORAIL, CHAMPI]

const RIEN := -2  # ni une terre, ni un milieu : la mer

const DEPART_CALME_M := Vector2(125.0, 420.0)  # le relief des milieux naît entre ces distances de l'atelier

## Les tours : une par maille, avec une rampe qui monte autour.
const MAILLE_CIEL_M := 210.0
const MAILLE_DESERT_M := 820.0
const RAMPE_M := 10.0

var _bruit: Callable  ## monde/relief.gd, _bruit(x, y, z, fréquence)
var _archipel: Archipel
var _reglages: Reglages
var _tours: Dictionary[Vector2i, Vector4] = {}


func _init(bruit: Callable, archipel: Archipel, reglages: Reglages) -> void:
	_bruit = bruit
	_archipel = archipel
	_reglages = reglages


# --- Où ---

## Les parts des milieux autour du départ. Chaque milieu a une avance, en mètres : le plus avancé gagne,
## et la largeur du mélange change d'un endroit à l'autre. Les bords sont tordus par trois tailles de bruit.
func parts_dessinees(px: float, py: float, pz: float, est: float, nord: float) -> PackedFloat32Array:
	var parts := PackedFloat32Array()
	parts.resize(TOTAL)
	var r2 := est * est + nord * nord
	var zones: Array[Archipel.Zone]
	var fond := RIEN
	if r2 < 4200.0 * 4200.0:
		zones = _archipel.zones
	else:
		for terre in _archipel.terres:
			var ex: float = est - terre.ou.x
			var ey: float = nord - terre.ou.y
			if ex * ex + ey * ey < 2.1 * terre.rayon * terre.rayon:
				fond = terre.milieu
				zones = terre.zones
				break
		if fond == RIEN:
			if Vector2(est, nord).distance_to(_archipel.ile2) < 1.5 * Archipel.ILE2_RAYON_M:
				var flou: float = 0.30 * _bruit.call(px, py, pz, 1.0 / 480.0) + 0.12 * _bruit.call(py, pz, px, 1.0 / 150.0)
				parts[CIEL] = smoothstep(-0.1, 0.2, flou + 0.1)
				parts[TOURS] = parts[CIEL]
				parts[PIEDS] = parts[CIEL]
				parts[RELIEF + CIEL] = parts[CIEL]
			return parts
	var moyen: float = _bruit.call(px, py, pz, 1.0 / 240.0)
	var fin: float = _bruit.call(pz, px, py, 1.0 / 66.0)
	var x: float = est + 640.0 * _bruit.call(px, py, pz, 1.0 / 640.0) + 270.0 * moyen + 50.0 * fin
	var y: float = nord + 640.0 * _bruit.call(py, pz, px, 1.0 / 640.0) + 270.0 * (_bruit.call(pz, py, px, 1.0 / 240.0) as float) - 50.0 * fin
	# Des îlots d'un milieu chez l'autre, près des bords.
	var ilot: float = 75.0 * _bruit.call(py, px, pz, 1.0 / 105.0)
	var avance := PackedFloat32Array()
	avance.resize(NB)
	avance.fill(-1e4)
	var base := 0.0
	if fond == RIEN:
		# La plaine du départ et la plage restent dégagées.
		var laisse := smoothstep(330.0, 640.0, sqrt(r2) + 90.0 * moyen)
		laisse *= 1.0 - Archipel.secteur(atan2(est, nord) + 0.5 * moyen, _archipel.plage_azimut, 0.36, 0.2)
		base = 1500.0 * (1.0 - laisse)
	elif fond != Archipel.PRAIRIE:
		avance[fond] = 0.0
		base = -1e4
	var tete := maxf(base, 0.0)
	for z in zones:
		var s := z.dedans_m(x, y) + (ilot if z.milieu & 1 else -ilot)
		if z.milieu == Archipel.PRAIRIE:
			base = maxf(base, s)
			tete = maxf(tete, s)
		elif s > avance[z.milieu]:
			avance[z.milieu] = s
			tete = maxf(tete, s)
	var large := lerpf(45.0, 170.0, smoothstep(-0.05, 0.45, _bruit.call(pz, px, py, 1.0 / 560.0) as float))
	var somme := smoothstep(-large, 0.0, base - tete)
	for i in NB:
		if avance[i] > tete - large:
			parts[i] = smoothstep(-large, 0.0, avance[i] - tete)
			somme += parts[i]
	for i in NB:
		parts[i] /= somme
	parts[TOURS] = smoothstep(-250.0, -150.0, avance[CIEL] - tete)
	parts[PIEDS] = smoothstep(-560.0, -200.0, avance[CIEL] - tete)
	parts[CREUX] = smoothstep(-620.0, -15.0, avance[MARAIS] - tete)
	var poche := -1e4
	for i: int in POCHES:
		poche = maxf(poche, avance[i] - tete)
	var lisiere := lerpf(LISIERE_M, LISIERE_POCHE_M, smoothstep(-260.0, 0.0, poche))
	somme = smoothstep(-lisiere, 0.0, base - tete)
	for i in NB:
		parts[RELIEF + i] = smoothstep(-lisiere, 0.0, avance[i] - tete)
		somme += parts[RELIEF + i]
	for i in NB:
		parts[RELIEF + i] /= somme
	# Les coulées sortent du champ de lave et traversent ce qu'elles rencontrent.
	var langue := smoothstep(-420.0, -260.0, avance[FEU] - tete)
	if langue > 0.0 and langue * parts[FEU] < 1.0 and _reglages.hostile > 0.0:
		langue *= smoothstep(0.105, 0.065, lit_de_lave(px, py, pz)) * (1.0 - parts[MARAIS])
		for i in NB:
			parts[i] = lerpf(parts[i], 1.0 if i == FEU else 0.0, langue)
	return parts


## Les parts des milieux partout ailleurs. latitude : sinus de la latitude.
func parts_naturelles(px: float, py: float, pz: float, latitude: float, altitude_m: float) -> PackedFloat32Array:
	var parts := PackedFloat32Array()
	parts.resize(TOTAL)
	var chaud: float = 1.38 - 1.5 * absf(latitude) + 0.45 * _bruit.call(px, py, pz, 1.0 / 31000.0) - altitude_m / 1400.0
	var humide: float = _bruit.call(pz, px, py, 1.0 / 17000.0) + 0.35 * _bruit.call(py, pz, px, 1.0 / 5200.0)
	var feu: float = _bruit.call(py, px, pz, 1.0 / 23000.0) + 0.2 * (_reglages.hostile - 1.0)
	var reste := 1.0
	parts[GLACE] = smoothstep(0.08, -0.05, chaud)
	reste -= parts[GLACE]
	parts[FEU] = reste * smoothstep(0.48, 0.56, feu)
	reste -= parts[FEU]
	parts[ROUGE] = reste * smoothstep(-0.12, -0.22, humide)
	reste -= parts[ROUGE]
	parts[CIEL] = reste * smoothstep(0.0, 0.08, humide - 0.70 + 0.15 * _reglages.etrange) * smoothstep(0.35, 0.5, chaud)
	reste -= parts[CIEL]
	parts[FORET] = reste * smoothstep(0.10, 0.18, humide)
	# À l'intérieur des grands milieux classiques, de rares taches d'un milieu bizarre.
	var veine: float = _bruit.call(px, pz, py, 1.0 / 2300.0) + 0.3 * _bruit.call(pz, py, px, 1.0 / 560.0)
	var rare := 0.54 - 0.13 * _reglages.etrange if _reglages.etrange > 0.0 else INF
	for i in NB:
		parts[RELIEF + i] = parts[i]
	var source := smoothstep(0.53, 0.50, feu) * signf(_reglages.etrange)
	for debut: int in [0, RELIEF]:
		var flou := 0.0 if debut == 0 else 0.10
		var bande := smoothstep(rare - flou, rare + 0.03 + 0.5 * flou, veine)
		_ceder(parts, debut + ROUGE, debut + SEL, bande)
		_ceder(parts, debut + FORET, debut + CHAMPI, bande)
		_ceder(parts, debut + CIEL, debut + CORAIL, bande)
		_ceder(parts, debut + FEU, debut + SOURCES, source)
		_ceder(parts, debut + FORET, debut + CIEL, smoothstep(-rare - 0.04 + flou, -rare - 0.07 - 0.5 * flou, veine))
	return parts


## roche : près d'un volcan ou d'un cratère, le premier milieu de la liste l'emporte.
## Une autre planète : ses milieux se disputent le sol, chacun avec son avance. Le marais ne prend que les basses terres.
func parts_de(avances: Dictionary, px: float, py: float, pz: float, altitude: float, roche := 0.0) -> PackedFloat32Array:
	var parts := PackedFloat32Array()
	parts.resize(TOTAL)
	var echelle := 1.0 / (5200.0 * _reglages.milieux)
	var tx: float = px + 700.0 * _bruit.call(py, pz, px, 1.0 / 1500.0) + 150.0 * _bruit.call(pz, px, py, 1.0 / 330.0)
	var ty: float = py + 700.0 * _bruit.call(pz, px, py, 1.0 / 1500.0) + 150.0 * _bruit.call(px, py, pz, 1.0 / 330.0)
	var notes := {}
	var mieux := -INF
	for i: int in avances:
		var note: float = avances[i] + 0.75 * _bruit.call(tx + 9000.0 * i, ty, pz - 7000.0 * i, echelle)
		if notes.is_empty():
			note += roche
		if i == MARAIS:
			note -= 1.2 * (smoothstep(8.0, 46.0, altitude) + smoothstep(-25.0, -70.0, altitude))
		notes[i] = note
		mieux = maxf(mieux, note)
	var large: float = 0.05 + 0.05 * _bruit.call(pz, py, px, 1.0 / 800.0) + 0.02
	var total := 0.0
	for i: int in notes:
		var p := maxf(0.0, 1.0 - (mieux - notes[i]) / large)
		parts[i] = p * p
		total += p * p
	for i: int in notes:
		parts[i] /= total
	total = 0.0
	for i: int in notes:
		var p := smoothstep(-FLOU_LOIN, 0.0, notes[i] - mieux)
		parts[RELIEF + i] = p
		total += p
	for i: int in notes:
		parts[RELIEF + i] /= total
	if notes.has(MARAIS):
		parts[CREUX] = smoothstep(-FLOU_LOIN, -0.03, notes[MARAIS] - mieux)
	return parts


const FLOU_LOIN := 0.34  # mélange des reliefs sur une autre planète, en avance d'un milieu sur l'autre


static func _ceder(parts: PackedFloat32Array, de: int, a: int, part: float) -> void:
	parts[a] += parts[de] * part
	parts[de] *= 1.0 - part


## Le relief des milieux s'efface près de l'atelier et de la cale, où l'on construit.
func calme(est: float, nord: float) -> float:
	var ici := Vector2(est, nord)
	return smoothstep(DEPART_CALME_M.x, DEPART_CALME_M.y, ici.length()) * smoothstep(90.0, 420.0, ici.distance_to(_archipel.cale))


# --- Le relief ---

## Ce que chaque milieu garde des grandes chaînes. Le sel et le marais n'en ont pas : ce sont des poches.
const CHAINES := {FORET: 1.0, ROUGE: 0.55, CIEL: 0.6, FEU: 0.6, GLACE: 0.9, CHAMPI: 0.75, SEL: 0.0, SOURCES: 0.3, MARAIS: 0.0, CORAIL: 0.5}


## L'ossature : des chaînes de collines et de falaises qui se rejoignent et enferment des plaines.
## Elles suivent les lignes où un bruit change de signe : ce sont des boucles. Des cols s'y ouvrent partout.
func chaines_m(px: float, py: float, pz: float, parts: PackedFloat32Array, grand: bool) -> float:
	# Les tours ont besoin d'un sol calme : leur rampe part du pied.
	var garde := 1.0 - parts[PIEDS]
	var domine := 0.0
	var reste := 1.0
	for i in NB:
		garde -= (1.0 - parts[PIEDS]) * parts[RELIEF + i] * (1.0 - (CHAINES[i] as float))
		domine = maxf(domine, parts[RELIEF + i])
		reste -= parts[RELIEF + i]
	# D'un milieu à l'autre, les chaînes s'abaissent : on passe par des collines.
	garde *= lerpf(0.4, 1.0, smoothstep(0.5, 0.95, maxf(domine, reste)))
	garde = (garde - 0.01) / 0.99
	if garde <= 0.0:
		return 0.0
	var echelle := 1.7 if grand else 1.0
	var ligne: float = (_bruit.call(py, pz, px, 1.0 / (690.0 * echelle)) + 0.22 * _bruit.call(px, py, pz, 1.0 / (230.0 * echelle))
			+ 0.08 * _bruit.call(pz, px, py, 1.0 / 71.0) + 0.03 * _bruit.call(px, pz, py, 1.0 / 27.0))
	var ecart := absf(ligne)
	if ecart > 0.30:
		return 0.0
	# Un flanc raide d'un côté, doux de l'autre ; le côté change le long de la chaîne.
	var large := 0.30 if (ligne > 0.0) else 0.19
	var haut: float = 92.0 + 130.0 * _bruit.call(pz, py, px, 1.0 / (560.0 * echelle))
	var col := smoothstep(0.02, 0.24, absf(_bruit.call(px, pz, py, 1.0 / (380.0 * echelle)) as float))
	haut = 12.0 + 0.5 * (haut - 12.0 + sqrt((haut - 12.0) * (haut - 12.0) + 400.0))  # au moins 12 m, sans cassure
	var h := haut * echelle * lerpf(0.12, 1.0, col) * smoothstep(large, 0.02, ecart)
	var net := 0.95 * smoothstep(-0.2, 0.1, _bruit.call(py, px, pz, 1.0 / 260.0) as float)
	return garde * _terrasses(h, 13.0, net, 0.5)


## Ce que les milieux ajoutent au sol. est et nord : infinis loin du départ.
## Les places sont données en trois nombres : un Vector3 est en 32 bits et ferait des marches de 15 mm.
func relief_m(px: float, py: float, pz: float, parts: PackedFloat32Array, est: float, nord: float, grand: bool) -> float:
	var prairie := 1.0
	for i in NB:
		prairie -= parts[RELIEF + i]
	var total := 0.0
	# Les rochers en mer n'ont aucun milieu : ils gardent leur silhouette.
	if prairie < 0.999 or not is_finite(est) or est * est + nord * nord < 4200.0 * 4200.0:
		total = chaines_m(px, py, pz, parts, grand)
	if prairie > 0.001:
		total += prairie * _prairie_m(px, py, pz)
	if parts[RELIEF + FORET] > 0.0:
		total += parts[RELIEF + FORET] * _foret_m(px, py, pz)
	if parts[RELIEF + ROUGE] > 0.0:
		total += parts[RELIEF + ROUGE] * _desert_m(px, py, pz, est, nord, grand)
	if parts[RELIEF + CIEL] > 0.0:
		total += parts[RELIEF + CIEL] * _ciel_m(px, py, pz, est, nord)
	if parts[FEU] > 0.0:
		total += parts[FEU] * _lit_m(px, py, pz)
	if parts[RELIEF + FEU] > 0.0:
		total += parts[RELIEF + FEU] * _feu_m(px, py, pz)
	if parts[RELIEF + GLACE] > 0.0:
		total += parts[RELIEF + GLACE] * _glace_m(px, py, pz)
	if parts[RELIEF + CHAMPI] > 0.0:
		total += parts[RELIEF + CHAMPI] * _champi_m(px, py, pz)
	if parts[RELIEF + SEL] > 0.0:
		total += parts[RELIEF + SEL] * _sel_m(px, py, pz)
	if parts[RELIEF + SOURCES] > 0.0:
		total += parts[RELIEF + SOURCES] * _gradins(px, py, pz).x
	if parts[RELIEF + CORAIL] > 0.0:
		total += parts[RELIEF + CORAIL] * _corail_m(px, py, pz)
	if parts[TOURS] > 0.0 and is_finite(est):
		total += parts[TOURS] * _tours_m(est, nord, MAILLE_CIEL_M, 2)
	return total


## Des marches de haut_m. net : 1, des falaises entre des replats ; 0, une pente régulière.
static func _terrasses(hauteur: float, haut_m: float, net: float, bord := 0.86) -> float:
	var t := hauteur / haut_m
	var bas := floorf(t)
	var f := t - bas
	return haut_m * (bas + lerpf(f, smoothstep(bord, 1.0, f) + 0.48 * f * f * (1.0 - f) * (1.0 - f), net))


## Collines, et de petits ressauts de roche à hauteur d'homme.
func _prairie_m(px: float, py: float, pz: float) -> float:
	var h: float = 24.0 * _bruit.call(px, py, pz, 1.0 / 260.0) + 9.0 * _bruit.call(py, pz, px, 1.0 / 95.0)
	var net := smoothstep(0.1, 0.35, _bruit.call(pz, py, px, 1.0 / 210.0) as float)
	return 9.0 + _terrasses(h, 5.0, net, 0.8)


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
		return sol  # les tours s'ajoutent à part : elles débordent chez les voisins
	return sol + 75.0 * smoothstep(0.38, 0.47, _bruit.call(pz, px, py, 1.0 / 95.0) as float)


## Roche noire et cassante, coulées de lave dans leur lit, gradins de basalte.
func _feu_m(px: float, py: float, pz: float) -> float:
	var h: float = 26.0 * _bruit.call(px, py, pz, 1.0 / 210.0) + 9.0 * _bruit.call(py, pz, px, 1.0 / 64.0)
	var net := smoothstep(-0.1, 0.25, _bruit.call(pz, py, px, 1.0 / 190.0) as float)
	h = 20.0 + _terrasses(h, 7.0, net, 0.82)
	h += 3.2 * (1.0 - absf(_bruit.call(py, px, pz, 1.0 / 23.0))) ** 3
	return h


## Le lit d'une coulée. Il suit la couleur du milieu, pas son relief : la lave doit toujours couler dans un creux.
func _lit_m(px: float, py: float, pz: float) -> float:
	var large := 0.030 * _reglages.hostile
	return -7.0 * signf(large) * smoothstep(large + 0.045, large + 0.005, lit_de_lave(px, py, pz))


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


## Des creux doux et des buttes rondes, comme un tapis de mousse.
func _champi_m(px: float, py: float, pz: float) -> float:
	var h: float = 15.0 * _bruit.call(px, py, pz, 1.0 / 190.0) + 2.0 * _bruit.call(py, pz, px, 1.0 / 31.0)
	return 12.0 + h + 9.0 * smoothstep(0.08, 0.5, _bruit.call(pz, py, px, 1.0 / 62.0) as float)


## Une croûte presque plate, pour rouler à fond. Ses plis font des tremplins d'un mètre et demi.
func _sel_m(px: float, py: float, pz: float) -> float:
	var h: float = 1.2 * _bruit.call(px, py, pz, 1.0 / 340.0)
	var pli := absf(_bruit.call(py, px, pz, 1.0 / 260.0) + 0.12 * _bruit.call(px, pz, py, 1.0 / 60.0))
	return h + 1.5 * smoothstep(0.05, 0.0, pli) * smoothstep(-0.1, 0.2, _bruit.call(pz, px, py, 1.0 / 150.0) as float)


const GRADIN_M := 2.6

## Des bassins en escalier : un rebord, un fond creux, puis le mur du bassin au-dessus.
## x : hauteur. y : part d'eau, de 0 à 1. Là où l'escalier s'efface, on monte en pente douce.
func _gradins(px: float, py: float, pz: float) -> Vector2:
	var t: float = (34.0 * _bruit.call(px, py, pz, 1.0 / 270.0) + 9.0 * _bruit.call(py, pz, px, 1.0 / 82.0)
			+ 1.6 * _bruit.call(pz, px, py, 1.0 / 19.0)) / GRADIN_M
	var bas := floorf(t)
	var f := t - bas
	var net := smoothstep(-0.34, -0.14, _bruit.call(pz, py, px, 1.0 / 170.0) as float)
	var fond := smoothstep(0.02, 0.12, f) * (1.0 - smoothstep(0.58, 0.68, f))
	var marche := GRADIN_M * smoothstep(0.66, 1.0, f) - 0.45 * fond
	return Vector2(14.0 + bas * GRADIN_M + lerpf(f * GRADIN_M, marche, net), smoothstep(0.35, 0.6, fond) * smoothstep(0.9, 1.0, net))


## La part d'eau d'une source, à un endroit de ce milieu.
func bassin(px: float, py: float, pz: float) -> float:
	return _gradins(px, py, pz).y


## Un ancien récif : des massifs ronds, et entre eux un dédale de couloirs de sable.
func _corail_m(px: float, py: float, pz: float) -> float:
	var couloir := absf(_bruit.call(px, py, pz, 1.0 / 120.0) + 0.25 * _bruit.call(py, pz, px, 1.0 / 41.0))
	var doux := lerpf(0.09, 0.3, smoothstep(0.0, 0.3, _bruit.call(pz, px, py, 1.0 / 230.0) as float))
	var haut: float = 8.0 + 7.0 * _bruit.call(pz, py, px, 1.0 / 85.0)
	return 5.0 + haut * smoothstep(0.05, 0.05 + doux, couloir)


## Des buttes et des chenaux d'un mètre de part et d'autre du niveau de la mer.
func marais_m(px: float, py: float, pz: float) -> float:
	return 1.9 * _bruit.call(px, py, pz, 1.0 / 58.0) + 0.8 * _bruit.call(py, pz, px, 1.0 / 19.0) + 0.1


# --- Les tours ---

## Dresse les tours du ciel là où leur pied est calme. Ailleurs, un ravin ou une falaise couperait la rampe.
## altitude_en : altitude du sol, encore sans tours.
func dresser(altitude_en: Callable) -> void:
	var lieux: Array[Array] = [[_archipel.ile2, Archipel.ILE2_RAYON_M]]
	var zones: Array = _archipel.zones.duplicate()
	for terre in _archipel.terres:
		if terre.milieu == CIEL:
			lieux.append([terre.ou, 1.3 * terre.rayon])
		zones.append_array(terre.zones)
	for z: Archipel.Zone in zones:
		if z.milieu == CIEL:
			lieux.append([z.ou, z.portee_m])
	for lieu in lieux:
		var nb := ceili(lieu[1] / MAILLE_CIEL_M)
		var centre := Vector2i((lieu[0] / MAILLE_CIEL_M).floor())
		for i in range(-nb, nb + 1):
			for j in range(-nb, nb + 1):
				var maille := centre + Vector2i(i, j)
				var t := _tirer_tour(maille, MAILLE_CIEL_M)
				if t.w > 0.0 and maille not in _tours and _pied_calme(t, altitude_en):
					_tours[maille] = t


## Retire les tours qu'une vallée entame. riviere_en : distance à l'eau la plus proche.
func degager(riviere_en: Callable) -> void:
	for maille: Vector2i in _tours.keys():
		var t := _tours[maille]
		for k in 9:
			var q := Vector2(t.x, t.y) + Vector2.from_angle(k * TAU / 9.0) * (t.z + 2.0 * RAMPE_M)
			if is_finite(riviere_en.call(q.x, q.y)):
				_tours.erase(maille)
				break


## Vrai sur une tour du ciel ou sur sa rampe.
func sur_une_tour(ou: Vector2) -> bool:
	var ici := Vector2i((ou / MAILLE_CIEL_M).floor())
	for i in range(-1, 2):
		for j in range(-1, 2):
			var t := tour(ici + Vector2i(i, j), MAILLE_CIEL_M)
			if t.w > 0.0 and ou.distance_to(Vector2(t.x, t.y)) < t.z + 4.0 * RAMPE_M:
				return true
	return false


func _pied_calme(t: Vector4, altitude_en: Callable) -> bool:
	var haut: float = altitude_en.call(t.x, t.y)
	if haut < 3.0 or _archipel.ecart_sentier_m(Vector2(t.x, t.y)) < t.z + 2.0 * RAMPE_M:
		return false
	for k in 9:
		var q := Vector2(t.x, t.y) + Vector2.from_angle(k * TAU / 9.0) * (t.z + RAMPE_M * (1.0 + k % 3))
		if absf(altitude_en.call(q.x, q.y) - haut) > 7.0:
			return false
	return true


## La tour de cette maille : est, nord, rayon du sommet, hauteur. Hauteur nulle : pas de tour.
func tour(maille: Vector2i, cote_m: float) -> Vector4:
	return _tours.get(maille, Vector4.ZERO) if cote_m == MAILLE_CIEL_M else _tirer_tour(maille, cote_m)


func _tirer_tour(maille: Vector2i, cote_m: float) -> Vector4:
	var h := hash(Vector4i(maille.x, maille.y, int(cote_m), _reglages.graine))
	var a := float(h & 0xff) / 255.0
	var b := float((h >> 8) & 0xff) / 255.0
	var c := float((h >> 16) & 0xff) / 255.0
	var d := float((h >> 24) & 0xff) / 255.0
	var place := (Vector2(maille) + (Vector2(0.38 + 0.24 * a, 0.38 + 0.24 * b))) * cote_m  # assez loin l'une de l'autre pour que les rampes ne se coupent pas
	if cote_m == MAILLE_CIEL_M:
		return Vector4(place.x, place.y, 15.0 + 13.0 * c, 30.0 + 85.0 * d * d if c < 0.45 + 0.45 * _reglages.etrange else 0.0)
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
	var creux := 1.0 + 0.07 * sin(3.0 * angle + t.z) + 0.03 * sin(7.0 * angle + t.w)
	var u := maxf(0.0, (r / creux - t.z) / RAMPE_M) + angle / TAU + 0.5
	# Une spire par tranche de hauteur, pour que la rampe ne dépasse jamais 13 degrés.
	var spires := maxf(1.0, t.w / (0.22 * TAU * (t.z + RAMPE_M)))
	# u < 1 : le sommet. Son bord recule d'une largeur de rampe en un tour, et c'est là qu'elle arrive.
	var k := floorf(u)
	var tourne := 0.5 - angle / TAU
	var descente := 0.0 if k < 1.0 else k - 1.0 + tourne
	var suivante := k + tourne
	# Le sol a un sommet par mètre : la paroi prend trois mètres.
	descente = lerpf(descente, suivante, smoothstep(0.66, 0.98, u - k))
	return maxf(0.0, t.w * (1.0 - descente / spires))
