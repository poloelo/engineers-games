extends RefCounted
## Un tronc ou un rondin qu'on entaille : combien il reste de bois, ce que ce bois supporte, et de
## quel côté il plie. Son axe est y. Une section est un polygone convexe autour de cet axe.
##
## Simplifications :
## - Une entaille est un V à fond plat, droit comme celui d'une hache. Rien ne fend dans la longueur.
## - Le bois casse quand la fibre la plus chargée atteint sa résistance, d'un coup.
## - Bois tendre, trois fois plus facile à trancher qu'un pin : un arbre moyen demande une dizaine de coups.

const MASSE_VOLUMIQUE_KG_M3 := 400.0
const RESISTANCE_PA := 12.0e6
const YOUNG_PA := 6.0e9
const COUPE_J_M2 := 7500.0  # pour trancher un mètre carré de section, copeaux compris
const PENTE := 1.1  # ouverture du V : recul du fond par mètre le long du tronc
const MEME_ENTAILLE_M := 0.13
const MEME_COTE := 0.7  # cosinus
const COTES := 32
const ARRACHE_M2 := 0.0004  # moins de bois que ça ne retient rien

var profil := PackedVector2Array()  ## (hauteur, rayon), de bas en haut.
var axe := PackedVector2Array()  ## Décalage (x, z) du cœur aux mêmes hauteurs : un arbre n'est jamais bien droit.
var entailles: Array[Dictionary] = []  ## {y, sens, fond} : il reste le bois où point . sens <= fond.
var bas_m := 0.0
var haut_m := 0.0


func _init(p_profil := PackedVector2Array(), p_entailles: Array[Dictionary] = [], p_axe := PackedVector2Array()) -> void:
	profil = p_profil
	axe = p_axe
	if axe.size() != profil.size():
		axe.resize(profil.size())
	entailles = p_entailles
	if profil:
		bas_m = profil[0].x
		haut_m = profil[-1].x


func _entre(y: float) -> Vector2:
	for i in range(1, profil.size()):
		if y <= profil[i].x:
			return Vector2(i, clampf(inverse_lerp(profil[i - 1].x, profil[i].x, y), 0.0, 1.0))
	return Vector2(profil.size() - 1, 1.0)


func rayon_m(y: float) -> float:
	var q := _entre(y)
	return lerpf(profil[int(q.x) - 1].y, profil[int(q.x)].y, q.y)


func axe_en(y: float) -> Vector2:
	var q := _entre(y)
	return axe[int(q.x) - 1].lerp(axe[int(q.x)], q.y)


## Les plans qui limitent le bois à cette hauteur : (sens, fond).
func plans(y: float) -> Array[Vector3]:
	var liste: Array[Vector3] = []
	var r := rayon_m(y)
	for e in entailles:
		var fond: float = e.fond + PENTE * absf(y - e.y)
		if fond < r:
			liste.append(Vector3(e.sens.x, e.sens.y, fond))
	return liste


func section(y: float) -> PackedVector2Array:
	var r := rayon_m(y)
	var poly := PackedVector2Array()
	# Le rayon du polygone qui a la même aire que le disque.
	var rp := r * sqrt(TAU / (COTES * sin(TAU / COTES)))
	for i in COTES:
		poly.append(Vector2.from_angle(TAU * i / COTES) * rp)
	for p in plans(y):
		poly = couper(poly, Vector2(p.x, p.y), p.z)
	return poly


## Garde le côté où point . sens <= fond.
static func couper(poly: PackedVector2Array, sens: Vector2, fond: float) -> PackedVector2Array:
	var reste := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := a.dot(sens) - fond
		var db := b.dot(sens) - fond
		if da <= 0.0:
			reste.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			reste.append(a.lerp(b, da / (da - db)))
	return reste


static func aire_m2(poly: PackedVector2Array) -> float:
	var total := 0.0
	for i in poly.size():
		total += poly[i].cross(poly[(i + 1) % poly.size()])
	return 0.5 * total


static func centre(poly: PackedVector2Array) -> Vector2:
	var total := Vector2.ZERO
	var aire := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var c := a.cross(b)
		aire += c
		total += (a + b) * c
	return total / (3.0 * aire) if aire > 1e-9 else Vector2.ZERO


## Moments de la section autour de son centre : somme de x², de z² et de x z, en m4.
static func moments_m4(poly: PackedVector2Array) -> Vector3:
	var c := centre(poly)
	var m := Vector3.ZERO
	for i in poly.size():
		var a := poly[i] - c
		var b := poly[(i + 1) % poly.size()] - c
		var k := a.cross(b) / 12.0
		m += Vector3(a.x * a.x + a.x * b.x + b.x * b.x, a.y * a.y + a.y * b.y + b.y * b.y,
				0.5 * (2.0 * a.x * a.y + a.x * b.y + b.x * a.y + 2.0 * b.x * b.y)) * k
	return m


## Courbure de la section sous un moment, en 1/m, dans le sens où le haut part.
## moment : poids x décalage, donc dirigé vers le côté où ça penche.
static func courbure(poly: PackedVector2Array, moment_nm: Vector2) -> Vector2:
	var m := moments_m4(poly)
	var det := m.x * m.y - m.z * m.z
	if det < 1e-16:
		return moment_nm.normalized() * 1e3
	return Vector2(m.y * moment_nm.x - m.z * moment_nm.y, m.x * moment_nm.y - m.z * moment_nm.x) / det / YOUNG_PA


## Part de la résistance employée par la fibre la plus chargée. À 1, ça casse.
## moment_nm est pris par rapport au centre de la section.
static func effort(poly: PackedVector2Array, charge_n: float, moment_nm: Vector2) -> float:
	var aire := aire_m2(poly)
	if aire < ARRACHE_M2:
		return INF
	var c := centre(poly)
	var k := courbure(poly, moment_nm) * YOUNG_PA
	var pire := 0.0
	for p in poly:
		pire = maxf(pire, absf(charge_n / aire + k.dot(p - c)))
	return pire / RESISTANCE_PA


## Un coup de tranchant à la hauteur y, venu du côté `sens`. Renvoie {entaille, aire_m2, profondeur_m}.
func frapper(y: float, sens: Vector2, energie_j: float) -> Dictionary:
	var e := {}
	for autre in entailles:
		if absf(autre.y - y) < MEME_ENTAILLE_M and autre.sens.dot(sens) > MEME_COTE and (e.is_empty() or absf(autre.y - y) < absf(e.y - y)):
			e = autre
	if e.is_empty():
		var bord := -INF
		for p in section(y):
			bord = maxf(bord, p.dot(sens))
		e = {"y": y, "sens": sens, "fond": bord}
		entailles.append(e)
	var avant := section(e.y)
	var vise := aire_m2(avant) - energie_j / COUPE_J_M2
	var r := rayon_m(e.y)
	var bas := -r * 1.05
	var haut: float = e.fond
	for i in 16:
		var m := 0.5 * (bas + haut)
		if aire_m2(couper(avant, e.sens, m)) > vise:
			haut = m
		else:
			bas = m
	var profondeur: float = e.fond - haut
	e.fond = haut
	return {"entaille": e, "aire_m2": aire_m2(avant) - aire_m2(section(e.y)), "profondeur_m": profondeur}


func volume_m3(de: float, a: float) -> float:
	return _somme(de, a).w


## Centre du bois entre deux hauteurs, en (x, y, z), et son volume en w.
func _somme(de: float, a: float) -> Vector4:
	var nb := clampi(ceili((a - de) / 0.04), 1, 200)
	var total := Vector4.ZERO
	for i in nb:
		var y := lerpf(de, a, (i + 0.5) / nb)
		var poly := section(y)
		var v := aire_m2(poly) * (a - de) / nb
		var c := centre(poly) + axe_en(y)
		total += Vector4(c.x * v, y * v, c.y * v, v)
	return total


## Masse et centre de gravité du bois entre deux hauteurs : (x, y, z, kg).
func masse(de: float, a: float) -> Vector4:
	var s := _somme(de, a)
	if s.w <= 0.0:
		return Vector4(0.0, 0.5 * (de + a), 0.0, 0.0)
	return Vector4(s.x / s.w, s.y / s.w, s.z / s.w, s.w * MASSE_VOLUMIQUE_KG_M3)


## Moment du poids dans un tronc couché, posé sur ses deux bouts, à la hauteur y.
func moment_couche_nm(y: float) -> float:
	var poids_n_m := masse(bas_m, haut_m).w * 9.81 / (haut_m - bas_m)
	return 0.5 * poids_n_m * maxf(0.0, y - bas_m) * maxf(0.0, haut_m - y)


## Les deux morceaux, de part et d'autre de la hauteur y. Chacun garde sa moitié d'entaille.
func separer(y: float) -> Array:
	var bouts := []
	for bornes: Vector2 in [Vector2(bas_m, y), Vector2(y, haut_m)]:
		var p := PackedVector2Array([Vector2(bornes.x, rayon_m(bornes.x))])
		var x := PackedVector2Array([axe_en(bornes.x)])
		for i in profil.size():
			if profil[i].x > bornes.x + 0.01 and profil[i].x < bornes.y - 0.01:
				p.append(profil[i])
				x.append(axe[i])
		p.append(Vector2(bornes.y, rayon_m(bornes.y)))
		x.append(axe_en(bornes.y))
		var gardees: Array[Dictionary] = []
		for e in entailles:
			if e.y > bornes.x - 0.3 and e.y < bornes.y + 0.3:
				gardees.append(e.duplicate())
		bouts.append(_neuf(p, gardees, x))
	return bouts


static func _neuf(p: PackedVector2Array, e: Array[Dictionary], x: PackedVector2Array) -> RefCounted:
	return new(p, e, x)


## La section la plus proche de casser : {y, effort, pli}. pli est la courbure, dirigée vers où le haut part.
## Debout, elle porte tout ce qui est au-dessus, plus dessus : (x, y, z, kg), la couronne.
func pire_debout(dessus: Vector4) -> Dictionary:
	var pire := {"y": 0.0, "effort": 0.0, "pli": Vector2.ZERO}
	for e in entailles:
		var poly := section(e.y)
		var m := masse(e.y, haut_m)
		var kg := m.w + dessus.w
		var ou := (Vector2(m.x, m.z) * m.w + Vector2(dessus.x, dessus.z) * dessus.w) / kg
		var moment := (ou - axe_en(e.y) - centre(poly)) * kg * 9.81
		var t := effort(poly, kg * 9.81, moment)
		if t > pire.effort:
			pire = {"y": e.y, "effort": t, "pli": courbure(poly, moment)}
	return pire


## Couché, il plie sous son propre poids. bas : la direction du sol, vue dans la section.
func pire_couche(bas: Vector2) -> Dictionary:
	var pire := {"y": 0.0, "effort": 0.0, "pli": Vector2.ZERO}
	for e in entailles:
		if e.y <= bas_m + 0.02 or e.y >= haut_m - 0.02:
			continue
		var t := effort(section(e.y), 0.0, bas * moment_couche_nm(e.y))
		if t > pire.effort:
			pire = {"y": e.y, "effort": t, "pli": bas}
	return pire
