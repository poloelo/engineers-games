extends RefCounted
## Un anneau épais de cuivre autour d'un noyau, vu par le bout : on le martèle pour en faire un contenant.
##
## Il est découpé en parts, comme une tarte. Chaque part garde sa masse. Son épaisseur est toujours
## masse / (masse volumique x largeur x longueur) : ce qu'un coup lui prend en épaisseur, elle le gagne
## en largeur (l'anneau grandit) et en longueur.
##
## Simplifications :
## - Une seule température dans l'épaisseur et sur la longueur d'une part.
## - Paroi mince : largeur et rayon sont comptés à l'intérieur.
## - L'anneau reste rond et le noyau, en coins, s'écarte avec lui.
## - Chaque part s'allonge pour elle-même. Au scanner, ce qui dépasse de la plus courte est coupé.
## - Les faces des marteaux sont nervurées : le sens des nervures décide où part le cuivre, et elles
##   n'appuient que sur une part de la surface. Entre elles le cuivre ondule, et se déforme plus qu'il ne s'amincit.
## - Martelé à froid au-delà d'une limite, le cuivre se fend d'un coup un peu plus profond à chaque fois.
## - Ce qui fond tombe aussitôt.

const Cuivre := preload("res://sim/cuivre.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Paroi := preload("res://sim/paroi.gd")

const NB := 80
const RAYON_M := 0.065
const LONGUEUR_M := 0.17
const MASSE_KG := 3.0
const T_AIR_K := 293.15

# Les marteaux : une face creuse, à la forme de l'anneau
const DEMI_FACE_RAD := 0.66
const CONGE_M := 0.015  # arrondi de ses bords
const NERVURE_M := 0.01
const APPUI := 0.1  # part de la surface sous les nervures
const FROTTEMENT := 0.1
const RAIDEUR_N_M := 1.0e10  # ce que la cage prend comme un ressort est rendu
const DETOUR := 2.0  # le cuivre ondule d'une nervure à l'autre : il se déforme deux fois plus qu'il ne s'amincit
const ECRASE_MAX := 0.7
const PART_LARGE := 0.7  # de l'écrasement qui élargit, nervures le long de la pièce
const PART_LONG := 0.3

# Chaleur, par face
const CONVECTION_W_M2_K := 12.0
const STEFAN_W_M2_K4 := 5.67e-8
const NOYAU_W_M2_K := 75.0
const T_NOYAU_K := 330.0  # refroidi par dedans
const T_FEU_K := 1600.0
const FEU_W_M2_K := 650.0
const EAU_W_M2_K := 4000.0
const PAS_S := 0.02

# À froid
const FENTE_DEBUT := 0.35  # déformation que supporte ce cuivre coulé, à 20 °C
const FENTE_RECUIT := 1.0  # ce qu'il supporte en plus à la température où il se recuit
const FENTE_PAR_DEFORMATION := 6.0

const T_EAU_BOUT_K := 373.15

enum Milieu { CAGE, FEU, EAU }

var masse_kg := PackedFloat64Array()
var temperature_k := PackedFloat64Array()
var ecroui := PackedFloat64Array()
var fente := PackedFloat64Array()  ## Profondeur, de 0 à 1 : traversée.
var large_m := PackedFloat64Array()
var long_m := PackedFloat64Array()
var epaisseur_m := PackedFloat64Array()
var coule_kg := 0.0
var chaleur_j := 0.0  ## Gagnée depuis le début : feu et marteaux, moins ce qui est parti.
var vapeur_w := 0.0  ## Ce que l'eau emporte en ce moment.
var coups := 0

var _reste_s := 0.0


func _init(t_k := T_AIR_K) -> void:
	for a: PackedFloat64Array in [masse_kg, temperature_k, ecroui, fente, large_m, long_m, epaisseur_m]:
		a.resize(NB)
	masse_kg.fill(MASSE_KG / NB)
	temperature_k.fill(t_k)
	large_m.fill(TAU * RAYON_M / NB)
	long_m.fill(LONGUEUR_M)
	for i in NB:
		_mesurer(i)


func _mesurer(i: int) -> void:
	epaisseur_m[i] = masse_kg[i] / (Cuivre.RHO_KG_M3 * large_m[i] * long_m[i])


func rayon_m() -> float:
	var tour := 0.0
	for w in large_m:
		tour += w
	return tour / TAU


func longueur_m() -> float:
	var l := INF
	for i in NB:
		if masse_kg[i] > 0.0:
			l = minf(l, long_m[i])
	return l if is_finite(l) else 0.0


func masse_totale_kg() -> float:
	var total := 0.0
	for m in masse_kg:
		total += m
	return total


func energie_j() -> float:
	var total := 0.0
	for i in NB:
		total += masse_kg[i] * Cuivre.C_J_KG_K * (temperature_k[i] - T_AIR_K)
	return total


func temperature_moyenne_k() -> float:
	return T_AIR_K + energie_j() / maxf(1e-9, masse_totale_kg() * Cuivre.C_J_KG_K)


## Les angles des bords de chaque part, dans l'ordre : les parts frappées prennent plus de place.
func bords_rad() -> PackedFloat64Array:
	var r := rayon_m()
	var a := PackedFloat64Array([0.0])
	for w in large_m:
		a.append(a[-1] + w / r)
	return a


# --- Chaleur ---

func avancer(duree_s: float, milieu := Milieu.CAGE) -> void:
	_reste_s += duree_s
	vapeur_w = 0.0 if milieu != Milieu.EAU else vapeur_w
	while _reste_s >= PAS_S - 1e-9:
		_reste_s -= PAS_S
		_chauffer(PAS_S, milieu)


func _chauffer(dt_s: float, milieu: int) -> void:
	var recu := PackedFloat64Array()
	recu.resize(NB)
	for i in NB:
		var j := (i + 1) % NB
		if epaisseur_m[i] <= 0.0 or epaisseur_m[j] <= 0.0:
			continue
		var q := (Cuivre.CONDUCTIVITE_W_M_K * minf(long_m[i], long_m[j]) * 0.5 * (epaisseur_m[i] + epaisseur_m[j])
				/ (0.5 * (large_m[i] + large_m[j])) * (temperature_k[i] - temperature_k[j]))
		recu[i] -= q
		recu[j] += q
	vapeur_w = 0.0
	for i in NB:
		if masse_kg[i] <= 0.0:
			continue
		var t := temperature_k[i]
		var flux := 0.0
		match milieu:
			Milieu.FEU:  # le noyau recule, la flamme lèche les deux faces
				flux = 2.0 * FEU_W_M2_K * (T_FEU_K - t)
			Milieu.EAU:
				flux = -2.0 * EAU_W_M2_K * (t - T_AIR_K)
				if t > T_EAU_BOUT_K:
					vapeur_w -= flux * large_m[i] * long_m[i]
			_:
				flux = -(CONVECTION_W_M2_K * (t - T_AIR_K) + NOYAU_W_M2_K * (t - T_NOYAU_K)
						+ Cuivre.EMISSIVITE * STEFAN_W_M2_K4 * (pow(t, 4.0) - pow(T_AIR_K, 4.0)))
		var q := flux * large_m[i] * long_m[i]
		chaleur_j += q * dt_s
		_donner(i, (recu[i] + q) * dt_s)
		ecroui[i] *= exp(-Cuivre.recuit_par_s(temperature_k[i]) * dt_s)


## Au point de fusion, la chaleur en trop fond un peu de cuivre, qui tombe.
func _donner(i: int, energie: float) -> void:
	temperature_k[i] += energie / (masse_kg[i] * Cuivre.C_J_KG_K)
	var trop := temperature_k[i] - Cuivre.T_FUSION_K
	if trop <= 0.0:
		return
	var perdu := minf(masse_kg[i], trop * masse_kg[i] * Cuivre.C_J_KG_K / Cuivre.FUSION_J_KG)
	chaleur_j -= trop * masse_kg[i] * Cuivre.C_J_KG_K + perdu * Cuivre.C_J_KG_K * (Cuivre.T_FUSION_K - T_AIR_K)
	temperature_k[i] = Cuivre.T_FUSION_K
	masse_kg[i] -= perdu
	coule_kg += perdu
	if masse_kg[i] < 1e-4:
		chaleur_j -= masse_kg[i] * Cuivre.C_J_KG_K * (Cuivre.T_FUSION_K - T_AIR_K)
		coule_kg += masse_kg[i]
		masse_kg[i] = 0.0
		ecroui[i] = 0.0
	_mesurer(i)


# --- Frapper ---

## Un coup centré sur cet angle de la pièce. La face descend jusqu'où son énergie le permet : les bosses
## d'abord, puis tout ce qui est dessous. Renvoie ce qui a été pris, le reste est rendu au marteau.
func frapper(angle_rad: float, energie: float, part_large := PART_LARGE) -> Dictionary:
	coups += 1
	var bilan := {"absorbe_j": 0.0, "rebond_j": energie, "ecrase": 0.0, "temperature_k": T_AIR_K, "fendue": false, "touche": false}
	var bords := bords_rad()
	var r := rayon_m()
	var sous := PackedInt32Array()
	var jeu := PackedFloat64Array()  # entre le creux de la face et cette part
	var haut := 0.0
	for i in NB:
		if masse_kg[i] <= 0.0:
			continue
		var ecart := absf(wrapf(0.5 * (bords[i] + bords[i + 1]) - angle_rad, -PI, PI))
		if ecart > DEMI_FACE_RAD + 0.4:
			continue
		var bord := maxf(0.0, ecart - DEMI_FACE_RAD) * r
		sous.append(i)
		jeu.append(bord * bord / (2.0 * CONGE_M))
		haut = maxf(haut, epaisseur_m[i] - jeu[-1])
	if sous.is_empty() or haut <= 0.0:
		return bilan
	bilan.touche = true
	var bas := 0.0
	var couts := PackedFloat64Array()
	couts.resize(sous.size())
	for essai in 30:
		var face := 0.5 * (bas + haut)
		if _cout(sous, jeu, face, couts) > energie:
			bas = face
		else:
			haut = face
	_cout(sous, jeu, haut, couts)
	var chaleur := 0.0
	var poids := 0.0
	for k in sous.size():
		var e := _ecrase(sous[k], haut + jeu[k])
		if e <= 0.0:
			continue
		var i := sous[k]
		chaleur += e * temperature_k[i]
		poids += e
		large_m[i] *= exp(part_large * e)
		long_m[i] *= exp((1.0 - part_large) * e)
		var supporte := FENTE_DEBUT + FENTE_RECUIT * pow(clampf((temperature_k[i] - T_AIR_K) / (Cuivre.T_RECUIT_K - T_AIR_K), 0.0, 1.0), 3.0)
		var avant := fente[i]
		fente[i] = minf(1.0, avant + FENTE_PAR_DEFORMATION * maxf(0.0, ecroui[i] + DETOUR * e - maxf(supporte, ecroui[i])))
		bilan.fendue = bilan.fendue or fente[i] > avant
		ecroui[i] += DETOUR * e
		bilan.ecrase = maxf(bilan.ecrase, e)
		bilan.absorbe_j += couts[k]
		chaleur_j += couts[k]
		_mesurer(i)
		_donner(i, couts[k])
	bilan.rebond_j = energie - bilan.absorbe_j
	bilan.temperature_k = chaleur / poids if poids > 0.0 else temperature_k[sous[sous.size() / 2]]
	return bilan


func _ecrase(i: int, epaisseur: float) -> float:
	return clampf(log(epaisseur_m[i] / maxf(1e-9, epaisseur)), 0.0, ECRASE_MAX)


## Énergie pour descendre la face jusque-là : écraser le cuivre, et bander la cage comme un ressort.
func _cout(sous: PackedInt32Array, jeu: PackedFloat64Array, face: float, couts: PackedFloat64Array) -> float:
	var total := 0.0
	var force_n := 0.0
	for k in sous.size():
		var i := sous[k]
		var e := _ecrase(i, face + jeu[k])
		couts[k] = 0.0
		if e <= 0.0:
			continue
		# Entre deux nervures, un cuivre mince a plus de mal à s'échapper.
		var pression := Cuivre.contrainte_pa(ecroui[i] + 0.5 * DETOUR * e, temperature_k[i]) * (1.0 + FROTTEMENT * NERVURE_M / (4.0 * epaisseur_m[i]))
		couts[k] = pression * masse_kg[i] / Cuivre.RHO_KG_M3 * DETOUR * e
		total += couts[k]
		force_n += pression * APPUI * large_m[i] * long_m[i]
	return total + force_n * force_n / (2.0 * RAIDEUR_N_M)


# --- Ce que la pièce vaudra ---

## Ce qui reste d'épaisseur sous la fente.
func epaisseur_utile_m(i: int) -> float:
	return epaisseur_m[i] * (1.0 - fente[i])


## Surpression que tient, à froid, son point le plus faible.
func tenue_pa() -> float:
	var r := rayon_m()
	var mieux := INF
	for i in NB:
		mieux = minf(mieux, Paroi.tenue_anneau_pa(r, epaisseur_utile_m(i), ecroui[i], T_AIR_K))
	return mieux


func volume_m3() -> float:
	var r := rayon_m()
	return PI * r * r * longueur_m()


## Chaleur pour amener à 100 °C la pièce et l'eau qui la remplit à moitié, comme dans le monde bleu.
func chaleur_pour_bouillir_j() -> float:
	return (masse_totale_kg() * Cuivre.C_J_KG_K + 0.5 * volume_m3() * 1000.0 * 4186.0) * (T_EAU_BOUT_K - T_AIR_K)


func scanner() -> PieceForgee:
	var piece := PieceForgee.new()
	piece.rayon_m = rayon_m()
	piece.longueur_m = longueur_m()
	piece.epaisseur_m.fill(INF)
	var bords := bords_rad()
	piece.masse_tole_kg = 0.0
	for i in NB:
		if masse_kg[i] > 0.0:
			piece.masse_tole_kg += masse_kg[i] * piece.longueur_m / long_m[i]
		var a := int(bords[i] / TAU * PieceForgee.NT + 1e-6)
		var b := mini(PieceForgee.NT - 1, int(bords[i + 1] / TAU * PieceForgee.NT - 1e-6))
		for n in range(a, b + 1):
			for j in PieceForgee.NL:
				# Une fente ne va pas jusqu'aux fonds.
				var fendue := j >= PieceForgee.NL / 4 and j < PieceForgee.NL - PieceForgee.NL / 4
				var h := epaisseur_utile_m(i) if fendue else epaisseur_m[i]
				var k := j * PieceForgee.NT + n
				if h < piece.epaisseur_m[k]:
					piece.epaisseur_m[k] = h
					piece.ecroui[k] = ecroui[i]
	return piece
