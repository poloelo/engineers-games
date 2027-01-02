extends RefCounted
## Le bruit de la planète : des valeurs au hasard sur une grille, tirées une fois pour toutes.
## Pas celui de Godot : il arrondit ses coordonnées à 16 mm, ce qui fait des marches dans les pentes,
## même quand il ne sert qu'aux continents.

const COTE := 64
const BORD := COTE + 1  # le premier rang est recopié à la fin : on lit toujours la case d'à côté sans refaire le tour
const PLAN := BORD * BORD

var _table := PackedFloat32Array()


func _init(hasard: RandomNumberGenerator) -> void:
	_table.resize(BORD * PLAN)
	for k in COTE:
		for j in COTE:
			for i in COTE:
				_table[k * PLAN + j * BORD + i] = hasard.randf_range(-1.0, 1.0)
			_table[k * PLAN + j * BORD + COTE] = _table[k * PLAN + j * BORD]
		for i in BORD:
			_table[k * PLAN + COTE * BORD + i] = _table[k * PLAN + i]
	for i in PLAN:
		_table[COTE * PLAN + i] = _table[i]


## Bruit de -1 à 1, reliant les valeurs en douceur. Tout le calcul est en 64 bits. Il se répète toutes les 64 mailles.
## C'est la fonction la plus appelée du jeu : des dizaines de fois par sommet du sol.
func en(px: float, py: float, pz: float, frequence: float) -> float:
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
	var a := (k & 63) * PLAN + (j & 63) * BORD + (i & 63)
	var b := a + PLAN
	var u0 := 1.0 - u
	return (((_table[a] * u0 + _table[a + 1] * u) * (1.0 - v) + (_table[a + BORD] * u0 + _table[a + BORD + 1] * u) * v) * (1.0 - w)
			+ ((_table[b] * u0 + _table[b + 1] * u) * (1.0 - v) + (_table[b + BORD] * u0 + _table[b + BORD + 1] * u) * v) * w)
