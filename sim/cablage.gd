extends RefCounted
## Les câbles tirés dehors, d'une prise à l'autre. À chaque pas, ils trouvent le courant qui passe partout à la fois.
## Calculs à la main dans taches/12-cables.md.
##
## Simplifications :
## - Un seul fil : le courant revient par la terre, sans perte, comme dans les premiers télégraphes.
## - Le câble ne chauffe pas assez pour que ça compte : sa chaleur est perdue, sa résistance ne change pas.
## - Le courant trouvé au début d'un pas de jeu reste le même pendant ce pas. Ce que les machines donnent sans que
##   d'autres le reçoivent chauffe le câble, au joule près : rien ne se crée.

const Mecanisme := preload("res://sim/mecanisme.gd")

const SECTION_M2 := 2.5e-6  # 1,8 mm de diamètre
const RHO_OHM_M := 1.68e-8  # du cuivre
const CUIVRE_KG_M3 := 8960.0
const LONGUEUR_MAX_M := 300.0
const FUITE_S := 1.0e-9  # un fil relié à rien fuit un peu : le calcul a toujours une réponse


static func ohm(longueur_m: float) -> float:
	return RHO_OHM_M * maxf(0.1, longueur_m) / SECTION_M2


static func masse_kg(longueur_m: float) -> float:
	return CUIVRE_KG_M3 * SECTION_M2 * longueur_m


## cables : [{de: [mecanisme, prise], vers: [mecanisme, prise], longueur_m}]. Écrit leur courant_a, de « de » vers « vers »,
## et ce qui entre dans chaque prise. mecanismes : tous ceux qui ont des prises, même sans câble.
static func partager(mecanismes: Array, cables: Array, duree_s: float) -> void:
	for m: Mecanisme in mecanismes:
		for p: Dictionary in m.prises.values():
			p.courant_a = 0.0
	# Deux prises sur le même fil d'une machine sont un seul nœud.
	var noeuds: Array = []  # [mecanisme, rang du fil]
	var bouts: Array[Vector2i] = []
	var tensions := PackedFloat64Array()  # ce que chaque nœud reçoit, en ampères
	var lignes: Array[PackedFloat64Array] = []
	for c: Dictionary in cables:
		var ici := Vector2i()
		for i in 2:
			var bout: Array = c.vers if i else c.de
			var m: Mecanisme = bout[0]
			var noeud := [m, m.fil_de[bout[1] + "/fil"]]
			ici[i] = noeuds.find(noeud)
			if ici[i] < 0:
				ici[i] = noeuds.size()
				noeuds.append(noeud)
				var vue := m.vue_de_la_prise(bout[1], duree_s)
				tensions.append(vue.x / vue.y)
				lignes.append(PackedFloat64Array([FUITE_S + 1.0 / vue.y]))  # d'abord la diagonale seule
		bouts.append(ici)
	var n := noeuds.size()
	for i in n:
		var diagonale := lignes[i][0]
		lignes[i].resize(n)
		lignes[i].fill(0.0)
		lignes[i][i] = diagonale
	for i in cables.size():
		var a := bouts[i].x
		var b := bouts[i].y
		if a != b:
			var g := 1.0 / ohm(cables[i].longueur_m)
			lignes[a][a] += g
			lignes[b][b] += g
			lignes[a][b] -= g
			lignes[b][a] -= g
	_resoudre(lignes, tensions)
	for i in cables.size():
		var c: Dictionary = cables[i]
		c.courant_a = (tensions[bouts[i].x] - tensions[bouts[i].y]) / ohm(c.longueur_m)
		c.de[0].prises[c.de[1]].courant_a -= c.courant_a
		c.vers[0].prises[c.vers[1]].courant_a += c.courant_a


## Élimination de Gauss. La diagonale domine toujours : pas besoin de choisir le pivot. La réponse remplace b.
static func _resoudre(a: Array[PackedFloat64Array], b: PackedFloat64Array) -> void:
	var n := b.size()
	for k in n:
		for i in range(k + 1, n):
			var f := a[i][k] / a[k][k]
			if f == 0.0:
				continue
			for j in range(k, n):
				a[i][j] -= f * a[k][j]
			b[i] -= f * b[k]
	for k in range(n - 1, -1, -1):
		for j in range(k + 1, n):
			b[k] -= a[k][j] * b[j]
		b[k] /= a[k][k]
