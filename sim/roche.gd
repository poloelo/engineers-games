extends RefCounted
## Un bloc de roche fait de morceaux convexes, collés les uns aux autres. Chaque joint a une aire et
## une solidité. Un coup de pioche donne son énergie aux joints, et la fissure court là où ça cède
## le plus facilement. Ce qui n'est plus relié à rien se détache.
##
## Simplifications :
## - Les morceaux possibles sont fixés d'avance : rien ne casse au milieu d'un morceau.
## - Un joint abîmé garde ce qu'il a reçu, même si on attend.
## - Le poids ne casse pas les joints : un surplomb tient.

const Decoupe := preload("res://sim/decoupe.gd")

const PIERRE := 0
const CUIVRE := 1
const SOL := -2  # voisin d'un joint avec la terre
const MASSE_VOLUMIQUE_KG_M3: Array[float] = [2500.0, 4500.0]  # le cuivre natif est plein de trous

## Énergie pour ouvrir un mètre carré de joint, poussière et bruit compris.
const FISSURE_J_M2 := 190.0
const ROCHE_J_M2 := 1600.0
const CONTACT_J_M2 := 400.0  # entre cuivre et roche
const TERRE_J_M2 := 250.0

const PORTEE_M := 0.045  # à cette distance, un joint reçoit trois fois moins
const PERTE := 0.5  # ce que la pointe écrase sur place, même bien placée
const ELAN := 0.85  # part de l'énergie qui passe d'un joint rompu au suivant

## Par morceau : {centre, volume_m3, matiere, points}. Commun à tous les blocs taillés pareil.
var morceaux: Array[Dictionary] = []
## {a, b, aire, centre, normale, points, solidite_j, fissure, voisins} : b vaut SOL pour la terre.
## voisins : les joints qui partagent une arête avec lui.
var joints: Array[Dictionary] = []
var recu_j := PackedFloat64Array()  ## Par joint.
var presents: Array[int] = []  ## Les morceaux de ce bloc-ci.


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


func rompu(j: int) -> bool:
	return recu_j[j] >= joints[j].solidite_j


## De 0, intact, à 1, rompu.
func usure(j: int) -> float:
	return clampf(recu_j[j] / joints[j].solidite_j, 0.0, 1.0)


func tient(j: int) -> bool:
	return not rompu(j) and joints[j].a in presents and (joints[j].b == SOL or joints[j].b in presents)


func au_sol() -> bool:
	return range(joints.size()).any(func(j: int) -> bool: return joints[j].b == SOL and tient(j))


func masses_kg() -> Array[float]:
	var total: Array[float] = [0.0, 0.0]
	for i in presents:
		total[morceaux[i].matiere] += morceaux[i].volume_m3 * MASSE_VOLUMIQUE_KG_M3[morceaux[i].matiere]
	return total


func masse_kg() -> float:
	var m := masses_kg()
	return m[0] + m[1]


## La pointe frappe en `ou` avec cette énergie. Renvoie {rompus, atteints}.
func frapper(ou: Vector3, energie_j: float) -> Dictionary:
	var rompus: Array[int] = []
	var atteints: Array[int] = []
	var reste := energie_j
	var fente := {}  # les joints au bord de ce qui vient de s'ouvrir
	var vivants: Array[int] = []
	for j in joints.size():
		if tient(j):
			vivants.append(j)
	while reste > 0.5 and not vivants.is_empty():
		# Le joint qui demande le moins d'énergie, compte tenu de ce qui se perd en chemin.
		var choisi := -1
		var besoin := INF
		var rendement := 0.0
		for j in vivants:
			# Au bout d'une fente qui court, rien ne s'écrase. Sinon, tout dépend d'où tombe la pointe.
			var r := 1.0
			if j not in fente:
				if not rompus.is_empty():
					continue
				var w := exp(-_distance_m(j, ou) / PORTEE_M)
				r = w / (w + PERTE)
			var b: float = (joints[j].solidite_j - recu_j[j]) / maxf(r, 1e-6)
			if b < besoin:
				besoin = b
				choisi = j
				rendement = r
		if choisi < 0:
			break
		atteints.append(choisi)
		if besoin > reste:
			recu_j[choisi] += reste * rendement
			reste = 0.0
			break
		recu_j[choisi] = joints[choisi].solidite_j
		rompus.append(choisi)
		vivants.erase(choisi)
		reste = (reste - besoin) * ELAN
		for v: int in joints[choisi].voisins:
			fente[v] = true
	return {"rompus": rompus, "atteints": atteints}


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
	for j in joints.size():
		if joints[j].b != SOL and tient(j):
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
	return r
