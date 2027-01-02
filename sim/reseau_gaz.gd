extends RefCounted
## Des chambres et l'air libre, reliés par des passages plus ou moins ouverts.
##
## Un nœud est une chambre, l'air libre, ou un simple raccord qui ne contient rien.
## Le gaz va d'une chambre à l'autre par des chemins, qui traversent des raccords.
##
## Les chemins qui joignent les deux mêmes chambres s'ajoutent : leurs aires font un seul passage.
##
## Simplification : deux chemins qui partagent un passage ne se gênent pas.

const Chambre := preload("res://sim/chambre.gd")

const AIR_LIBRE := 0
const LONGUEUR_MAX := 8  # passages à la suite
const CHEMINS_MAX := 100

var chambres: Array[Chambre] = [null]  # par nœud, null pour l'air libre et les raccords

# Par passage
var pression_ext_pa := Chambre.PRESSION_ATM_PA
var aire_m2 := PackedFloat64Array()
var debit_kg := PackedFloat64Array()  ## Masse passée depuis vider_debits(), du premier nœud vers le second.
var surpression_pa := PackedFloat64Array()  ## Derrière le dernier souffle.

# Bilans de ce qui part à l'air libre
var energie_sortie_j := 0.0
var eau_sortie_kg := 0.0

var _bouts: Array[Vector2i] = []
var _lots: Array[Dictionary] = []  # les chemins qui joignent les deux mêmes chambres
var _nb_chemins := 0


func ajouter_noeud(chambre: Chambre = null) -> int:
	chambres.append(chambre)
	return chambres.size() - 1


func ajouter_passage(a: int, b: int, aire := 0.0) -> int:
	_bouts.append(Vector2i(a, b))
	aire_m2.append(aire)
	debit_kg.append(0.0)
	surpression_pa.append(0.0)
	return _bouts.size() - 1


## Met une autre chambre à la place, même une fois assemblé.
func remplacer_chambre(noeud: int, chambre: Chambre) -> void:
	chambres[noeud] = chambre


## Cherche tous les chemins. À appeler une fois tout ajouté.
func assembler() -> void:
	var voisins: Array[Array] = []
	for i in chambres.size():
		voisins.append([])
	for i in _bouts.size():
		voisins[_bouts[i].x].append(i)
		voisins[_bouts[i].y].append(i)
	for depart in range(1, chambres.size()):
		if chambres[depart]:
			_explorer(voisins, depart, depart, [], {depart: true})


func _explorer(voisins: Array[Array], depart: int, ici: int, passages: Array, vus: Dictionary) -> void:
	for p: int in voisins[ici]:
		if _nb_chemins >= CHEMINS_MAX:
			return
		var suivant := _bouts[p].y if _bouts[p].x == ici else _bouts[p].x
		if vus.has(suivant):
			continue
		var suite := passages + [p]
		if suivant == AIR_LIBRE or chambres[suivant]:
			# Entre deux chambres, le chemin est trouvé deux fois : on garde un seul sens.
			if suivant == AIR_LIBRE or suivant > depart:
				var sens := []
				var noeud := depart
				for q: int in suite:
					sens.append(1.0 if _bouts[q].x == noeud else -1.0)
					noeud = _bouts[q].y if _bouts[q].x == noeud else _bouts[q].x
				_nb_chemins += 1
				_ranger(depart, suivant, {"passages": PackedInt32Array(suite), "sens": sens, "aire_m2": 0.0})
		elif suite.size() < LONGUEUR_MAX:
			var vus_ici := vus.duplicate()
			vus_ici[suivant] = true
			_explorer(voisins, depart, suivant, suite, vus_ici)


## Ce qui souffle à l'air libre en ce moment : [masse depuis vider_debits(), surpression moyenne].
func souffle() -> PackedFloat64Array:
	var masse := 0.0
	var pression := 0.0
	for p in _bouts.size():
		var sort := debit_kg[p] if _bouts[p].y == AIR_LIBRE else (-debit_kg[p] if _bouts[p].x == AIR_LIBRE else 0.0)
		if sort > 0.0:
			masse += sort
			pression += sort * surpression_pa[p]
	return PackedFloat64Array([masse, pression / maxf(1e-12, masse)])


func _ranger(de: int, vers: int, chemin: Dictionary) -> void:
	for lot in _lots:
		if lot.de == de and lot.vers == vers:
			lot.chemins.append(chemin)
			return
	_lots.append({"de": de, "vers": vers, "chemins": [chemin]})


func vider_debits() -> void:
	debit_kg.fill(0.0)


func couler(dt_s: float) -> void:
	var inverses := PackedFloat64Array()
	inverses.resize(aire_m2.size())
	for p in aire_m2.size():
		inverses[p] = 1.0 / (aire_m2[p] * aire_m2[p]) if aire_m2[p] > 0.0 else INF
	for lot in _lots:
		var aire := 0.0
		for chemin: Dictionary in lot.chemins:
			var inverse := 0.0
			var passages: PackedInt32Array = chemin.passages
			for p in passages:
				inverse += inverses[p]
			var ouvert := 1.0 / sqrt(inverse)  # 0 dès qu'un passage est fermé
			chemin.aire_m2 = ouvert
			aire += ouvert
		if aire <= 0.0:
			continue
		var de: Chambre = chambres[lot.de]
		var vers: Chambre = chambres[lot.vers]
		var eau_kg := de.eau_kg + de.vapeur_kg
		var pression := de.pression_pa() - (vers.pression_pa() if vers else pression_ext_pa)
		var sorti := de.echanger(vers, aire, dt_s)
		if not vers:
			energie_sortie_j += sorti[1]
			eau_sortie_kg += eau_kg - de.eau_kg - de.vapeur_kg
		for chemin: Dictionary in lot.chemins:
			if chemin.aire_m2 <= 0.0:
				continue
			var masse: float = sorti[0] * chemin.aire_m2 / aire
			for i: int in chemin.passages.size():
				debit_kg[chemin.passages[i]] += masse * chemin.sens[i]
				surpression_pa[chemin.passages[i]] = pression
