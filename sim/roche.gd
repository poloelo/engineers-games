extends RefCounted
## Un bloc de roche fait de morceaux convexes, collés les uns aux autres. Chaque joint a une aire et
## une solidité. Un coup ouvre le joint le plus proche de la pointe. S'il cède, ce qui reste d'énergie
## court aux joints voisins, là où ça cède le plus facilement. Frapper dans une fente ouverte fait coin :
## elle s'enfonce. Ce qui n'est plus relié à rien se détache.
##
## Simplifications :
## - Les morceaux possibles sont fixés d'avance : rien ne casse au milieu d'un morceau.
## - Un joint abîmé garde ce qu'il a reçu, même si on attend.
## - Le poids ne casse pas les joints : un surplomb tient.
## - Une toupie aplatit le morceau qu'elle touche sur toute sa largeur, même à côté d'elle. Ce qu'elle arrache et
##   ce qu'elle dépense sont justes, la forme du trou est à peu près. Un morceau rongé garde ses joints entiers.
## - Dans une grosse masse, chaque coup perd d'abord ecrase_j : la roche serrée s'écrase sous la pointe
##   avant de se fendre. Un petit coup n'y fait presque rien, un gros coup passe presque entier.

const Decoupe := preload("res://sim/decoupe.gd")

const PIERRE := 0
const CUIVRE := 1
const SOL := -2  # voisin d'un joint avec la terre
const RONGE := -3  # voisin d'une face taillée par une toupie
const MIETTE := 0.12  # un morceau rongé jusque-là part avec le reste
const MASSE_VOLUMIQUE_KG_M3: Array[float] = [2500.0, 4500.0]  # le cuivre natif est plein de trous

## Énergie pour ouvrir un mètre carré de joint, poussière et bruit compris.
const FISSURE_J_M2 := 190.0
const ROCHE_J_M2 := 1600.0
const CONTACT_J_M2 := 400.0  # entre cuivre et roche
const TERRE_J_M2 := 250.0

const PORTEE_M := 0.045  # à cette distance, un joint reçoit trois fois moins
const COUP_J := 165.0  # un plein coup de pioche : au-delà, la zone secouée grandit comme la racine cubique de l'énergie
const PERTE := 0.5  # ce que la pointe écrase sur place, même bien placée
const ELAN := 0.85  # part de l'énergie qui passe d'un joint rompu au suivant
const ECRASE_MASSE_J := 100.0
const SE_VOIT := 0.04  # à partir de là, une fente se voit

## Par morceau : {centre, volume_m3, matiere, points, cellule : ses faces autour d'origine}. Commun à tous les blocs taillés pareil.
var morceaux: Array[Dictionary] = []
## {a, b, aire, centre, normale, points, solidite_j, fissure, voisins} : b vaut SOL pour la terre.
## voisins : les joints qui partagent une arête avec lui.
var joints: Array[Dictionary] = []
var recu_j := PackedFloat64Array()  ## Par joint.
var presents: Array[int] = []  ## Les morceaux de ce bloc-ci.
var ecrase_j := 0.0  ## Perdu à chaque coup, avant toute fente.
var departs := {}  ## joint -> le point d'où sa fente est partie.
var ronges := {}  ## Les morceaux qu'une toupie a entamés, à la place de ceux de `morceaux`.


## Remplit `voisins` de chaque joint.
static func relier(joints: Array[Dictionary]) -> void:
	for j in joints:
		j.voisins = []
	var ici := {}
	for i in joints.size():
		for p: Vector3 in joints[i].points:
			var cle := p.snapped(Vector3.ONE * 0.002)
			if cle not in ici:
				ici[cle] = {}
			ici[cle][i] = true
	var sous := range(joints.size()).filter(func(i: int) -> bool: return joints[i].b == SOL)
	for i in joints.size():
		var communs := {}
		for p: Vector3 in joints[i].points:
			for k: int in ici[p.snapped(Vector3.ONE * 0.002)]:
				communs[k] = communs.get(k, 0) + 1
		for k: int in communs:
			if k != i and communs[k] >= 2:
				joints[i].voisins.append(k)
		# Sous le bloc, il suffit de toucher le même morceau.
		for k: int in sous:
			if k != i and joints[i].b != SOL and joints[k].a in [joints[i].a, joints[i].b]:
				joints[i].voisins.append(k)
				joints[k].voisins.append(i)


static func nouveau(p_morceaux: Array[Dictionary], p_joints: Array[Dictionary]) -> RefCounted:
	var r := new()
	r.morceaux = p_morceaux
	r.joints = p_joints
	r.recu_j.resize(p_joints.size())
	r.presents.assign(range(p_morceaux.size()))
	return r


func morceau(i: int) -> Dictionary:
	return ronges.get(i, morceaux[i])


## Garde de ce morceau ce qui est du côté n . p <= d.
func _trancher(i: int, n: Vector3, d: float) -> void:
	var m := morceau(i)
	var faces := Decoupe.couper(m.cellule, n, d - n.dot(m.origine), RONGE)
	if faces == m.cellule:
		return
	var v := Decoupe.volume(faces) if faces.size() > 3 else Vector4.ZERO
	var points := PackedVector3Array()
	for f in faces:
		for p: Vector3 in f.points:
			points.append(p + m.origine)
	# Un morceau recoupé pèse un peu plus que sa forme (voir monde/blocs.gd) : il garde cette différence.
	var entier: float = m.get("geometrie_m3", Decoupe.volume(m.cellule).w)
	ronges[i] = {"centre": Vector3(v.x, v.y, v.z) + m.origine, "volume_m3": m.volume_m3 * v.w / entier, "matiere": m.matiere, "points": points, "cellule": faces,
			"origine": m.origine, "geometrie_m3": v.w, "entier_m3": m.get("entier_m3", m.volume_m3)}


## Une toupie qui avance dans ce sens a arraché ce volume au morceau. Renvoie ce qu'il a vraiment perdu : un peu plus
## ou un peu moins, et tout ce qui restait si c'est une miette.
func ronger(i: int, sens: Vector3, volume_m3: float) -> float:
	var m := morceau(i)
	var avant: float = m.volume_m3
	if avant - volume_m3 < MIETTE * float(m.get("entier_m3", avant)):
		presents.erase(i)
		ronges.erase(i)
		return avant
	var pres := INF
	var loin := -INF
	for p: Vector3 in m.points:
		pres = minf(pres, sens.dot(p))
		loin = maxf(loin, sens.dot(p))
	var bas := pres
	var haut := loin
	var entier: float = m.get("geometrie_m3", Decoupe.volume(m.cellule).w)
	for k in 9:
		var t := 0.5 * (bas + haut)
		var faces := Decoupe.couper(m.cellule, -sens, -t + sens.dot(m.origine), RONGE)
		var reste := Decoupe.volume(faces).w / entier * avant if faces.size() > 3 else 0.0
		if avant - reste < volume_m3:
			bas = t
		else:
			haut = t
	_trancher(i, -sens, -bas)
	return avant - morceau(i).volume_m3


## Ce qu'une toupie a laissé à chaque morceau entamé, à garder avec la partie : {morceau: [[nx, ny, nz, d], ...]}.
func tailles() -> Dictionary:
	var t := {}
	for i: int in ronges:
		if i in presents:
			t[i] = []
			for f: Dictionary in ronges[i].cellule:
				if f.voisin == RONGE:
					t[i].append([f.normale.x, f.normale.y, f.normale.z, f.normale.dot(f.points[0] + ronges[i].origine)])
	return t


func retailler(i: int, plans: Array) -> void:
	for p: Array in plans:
		_trancher(i, Vector3(p[0], p[1], p[2]), p[3])


## Les mêmes tailles, sur un bloc entier : un morceau entamé qu'on recoupe. Sa masse est conservée.
func retailler_tout(plans: Array, volume_m3: float) -> void:
	for i in presents.duplicate():
		retailler(i, plans)
		if morceau(i).volume_m3 < 1e-5:
			presents.erase(i)
			ronges.erase(i)
	var total := 0.0
	for i in presents:
		total += morceau(i).volume_m3
	for i in presents:
		ronges[i] = morceau(i).duplicate()
		ronges[i].volume_m3 *= volume_m3 / total


func rompu(j: int) -> bool:
	return recu_j[j] >= joints[j].solidite_j


## De 0, intact, à 1, rompu.
func usure(j: int) -> float:
	return clampf(recu_j[j] / joints[j].solidite_j, 0.0, 1.0)


func tient(j: int) -> bool:
	return not rompu(j) and joints[j].a in presents and (joints[j].b == SOL or joints[j].b in presents)


func au_sol() -> bool:
	for j in joints.size():
		if joints[j].b == SOL and tient(j):
			return true
	return false


## Les joints qui tiennent encore. Avec ouverts : aussi ceux qui ont cédé, entre deux morceaux toujours là.
func vivants(ouverts := false) -> Array[int]:
	var la := {SOL: true}
	for i in presents:
		la[i] = true
	var liste: Array[int] = []
	for j in joints.size():
		if (ouverts or recu_j[j] < joints[j].solidite_j) and joints[j].a in la and joints[j].b in la:
			liste.append(j)
	return liste


## Le joint le plus proche de ce point, et à quelle distance : {joint, distance_m}. Vide s'il n'y en a plus.
func plus_proche(p: Vector3, parmi: Array[int]) -> Dictionary:
	var mieux := {}
	for j in parmi:
		if mieux and p.distance_to(joints[j].centre) - _rayon_m(j) >= mieux.distance_m:
			continue
		var d := _distance_m(j, p)
		if not mieux or d < mieux.distance_m:
			mieux = {"joint": j, "distance_m": d}
	return mieux


static func portee_m(energie_j: float) -> float:
	return PORTEE_M * maxf(1.0, pow(energie_j / COUP_J, 1.0 / 3.0))


## Y a-t-il une fente sous la pointe ? Elle cède bien plus vite que la roche pleine.
func fente_en(p: Vector3) -> bool:
	var m := plus_proche(p, vivants(true))
	return not m.is_empty() and m.distance_m < PORTEE_M and (joints[m.joint].fissure or usure(m.joint) > SE_VOIT)


func _rayon_m(j: int) -> float:
	if "rayon" not in joints[j]:
		var r := 0.0
		for p: Vector3 in joints[j].points:
			r = maxf(r, p.distance_to(joints[j].centre))
		joints[j].rayon = r
	return joints[j].rayon


func masses_kg() -> Array[float]:
	var total: Array[float] = [0.0, 0.0]
	for i in presents:
		total[morceaux[i].matiere] += morceau(i).volume_m3 * MASSE_VOLUMIQUE_KG_M3[morceaux[i].matiere]
	return total


func masse_kg() -> float:
	var m := masses_kg()
	return m[0] + m[1]


## La pointe frappe en `ou` avec cette énergie. Renvoie {rompus, atteints}.
func frapper(ou: Vector3, energie_j: float) -> Dictionary:
	var rompus: Array[int] = []
	var atteints: Array[int] = []
	var reste := energie_j - ecrase_j
	var tous := vivants(true)
	if reste <= 0.0 or tous.is_empty():
		return {"rompus": rompus, "atteints": atteints}
	# La pointe ouvre ce qui est sous elle. Plus elle tombe loin d'un joint, plus elle écrase pour rien.
	var premier := plus_proche(ou, tous)
	var w := exp(-premier.distance_m / portee_m(energie_j))
	var choisi: int = premier.joint
	var rendement := w / (w + PERTE)
	var fente := {}  # les joints au bord de ce qui vient de s'ouvrir
	var tiennent := {}
	for j in tous:
		if not rompu(j):
			tiennent[j] = true
	if rompu(choisi):
		# La pointe est dans une fente ouverte : elle pousse au fond, sur tout le bord de ce qui est déjà ouvert.
		var ouverte := [choisi]
		var vus := {choisi: true}
		for j: int in ouverte:
			for v: int in joints[j].voisins:
				if v in tiennent:
					fente[v] = true
				elif v not in vus and rompu(v) and v in tous:
					vus[v] = true
					ouverte.append(v)
		choisi = _moins_solide(fente)
		rendement *= ELAN
	while choisi >= 0:
		atteints.append(choisi)
		if choisi not in departs:
			departs[choisi] = ou
		var besoin: float = (joints[choisi].solidite_j - recu_j[choisi]) / maxf(rendement, 1e-6)
		if besoin > reste:
			recu_j[choisi] += reste * rendement
			break
		recu_j[choisi] = joints[choisi].solidite_j
		rompus.append(choisi)
		tiennent.erase(choisi)
		fente.erase(choisi)
		reste = (reste - besoin) * ELAN
		for v: int in joints[choisi].voisins:
			if v in tiennent:
				fente[v] = true
		if reste <= 0.5:
			break
		# La fente court : au bout, rien ne s'écrase, et elle prend le chemin le moins solide.
		rendement = 1.0
		choisi = _moins_solide(fente)
	return {"rompus": rompus, "atteints": atteints}


func _moins_solide(parmi: Dictionary) -> int:
	var choisi := -1
	var moins := INF
	for j: int in parmi:
		if joints[j].solidite_j - recu_j[j] < moins:
			moins = joints[j].solidite_j - recu_j[j]
			choisi = j
	return choisi


## Distance d'un point à un joint : un polygone convexe et plat.
func _distance_m(j: int, p: Vector3) -> float:
	var pts: PackedVector3Array = joints[j].points
	var n: Vector3 = joints[j].normale
	var h := n.dot(p - pts[0])
	var q := p - n * h
	var dedans := true
	var bord := INF
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if n.cross(b - a).dot(q - a) < 0.0:
			dedans = false
		bord = minf(bord, p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)))
	return absf(h) if dedans else bord


## Les groupes de morceaux encore reliés.
func groupes() -> Array[Array]:
	var voisins := {}
	for i in presents:
		voisins[i] = []
	for j in vivants():
		if joints[j].b != SOL:
			voisins[joints[j].a].append(joints[j].b)
			voisins[joints[j].b].append(joints[j].a)
	var vus := {}
	var liste: Array[Array] = []
	for i in presents:
		if i in vus:
			continue
		var groupe := [i]
		vus[i] = true
		var k := 0
		while k < groupe.size():
			for v: int in voisins[groupe[k]]:
				if v not in vus:
					vus[v] = true
					groupe.append(v)
			k += 1
		liste.append(groupe)
	return liste


## Le même bloc, réduit à ces morceaux.
func extraire(groupe: Array) -> RefCounted:
	var r := nouveau(morceaux, joints)
	r.recu_j = recu_j.duplicate()
	r.presents.assign(groupe)
	r.ecrase_j = ecrase_j
	r.departs = departs.duplicate()
	r.ronges = ronges.duplicate()
	return r
