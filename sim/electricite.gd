extends RefCounted
## Piles, dynamos et ampoules. Un seul fil suffit : le courant revient par le bâti de la machine, en métal.
## Tout ce qu'un fil relie est à la même tension.
## Calculs à la main dans taches/08-mecanismes-et-electricite.md.
##
## Simplification : les fils et les interrupteurs n'ont pas de résistance.

const PILE_V := 1.0  # un disque de cuivre, un de zinc, du carton mouillé d'eau salée entre les deux
const PILE_OHM := 0.1
const PILE_CHARGE_C := 1.0e4  # environ 3 g de zinc par étage
const ESSAI_OHM := 1.0  # le courant d'essai du monde bleu : comme une ligne qui viendrait de loin


## Chaque élément : une tension (V) derrière une résistance (ohm), entre le fil et le bâti.
## entre_a : le courant qu'un câble apporte en plus, de dehors.
static func tension_du_fil_v(tensions_v: PackedFloat64Array, resistances_ohm: PackedFloat64Array, entre_a := 0.0) -> float:
	var courant := entre_a
	var conductance := 0.0
	for i in tensions_v.size():
		courant += tensions_v[i] / resistances_ohm[i]
		conductance += 1.0 / resistances_ohm[i]
	return courant / conductance if conductance > 0.0 else 0.0
