extends RefCounted
## Une plaque de cuivre qu'on chauffe, qu'on martèle, qu'on roule en tube et dont on brase la couture.
##
## La plaque est découpée en cases de matière. Chaque case garde sa masse ; son épaisseur est toujours
## masse / (masse volumique x aire), donc aucun coup ne crée ni ne perd de cuivre.
##
## Simplifications :
## - Une seule température dans l'épaisseur d'une case.
## - Le cuivre chassé par le marteau s'écoule autant dans toutes les directions, comme dans une plaque
##   sans fin : tout ce qui est autour est repoussé, sans changer d'épaisseur.
## - La plaque reste à plat : l'enclume l'empêche de se voiler.
## - Rouler courbe la plaque sans changer son épaisseur.
## - Le tube est refermé sur deux fonds tout faits, taillés à son rayon, déjà brasés.

const Cuivre := preload("res://sim/cuivre.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")

const NX := 30  # dans le sens où la plaque sera roulée
const NY := 22
const NB := NX * NY

# La plaque brute : 2 kg, une pépite de la mine aplatie
const LONGUEUR_M := 0.36
const LARGEUR_M := 0.28
const MASSE_KG := 2.0

const T_AIR_K := 293.15
const CONVECTION_W_M2_K := 12.0
const STEFAN_W_M2_K4 := 5.67e-8
const ENCLUME_W_M2_K := 60.0  # elle ne touche la plaque que par endroits
const T_ENCLUME_K := 330.0
const T_FEU_K := 1550.0
const FEU_W_M2_K := 260.0  # feu de charbon soufflé, sur chaque face
const PAS_S := 0.04
const GOUTTE := 0.75  # part fondue à partir de laquelle la case coule

# La masse : 10 kg, large face bombée
const MARTEAU_KG := 10.0
const FACE_M := 0.07
const FROTTEMENT := 0.04  # marteau contre cuivre : une tôle mince résiste plus, son cuivre a du mal à s'échapper
const RAIDEUR_N_M := 1.0e9  # de l'enclume et du marteau : ce qu'ils prennent comme un ressort est rendu
const ECRASE_MAX := 0.7

# Rouler et fermer
const RECOUVREMENT_M := 0.012
const BRAS_NM := 40.0  # ce que la main donne au rouleau
const BRASURE_K := 980.0  # le cuivre au phosphore coule
const CHALUMEAU_W := 6000.0
const CHALUMEAU_M := 0.035
const BAGUETTE_M := 0.015
const COUTURE_NB := 32
const FUITE_COUTURE_M := 0.0002

enum Lieu { ENCLUME, FEU, FORME }

var lieu := Lieu.ENCLUME
var masse_kg := PackedFloat64Array()
var temperature_k := PackedFloat64Array()
var ecroui := PackedFloat64Array()  ## Déformation gardée à froid.
var fondu := PackedFloat64Array()  ## 0 à 1.
var epaisseur_m := PackedFloat64Array()
var noeuds := PackedVector2Array()  ## (NX + 1) x (NY + 1) points, en mètres.
var brasee := PackedByteArray()  ## Les morceaux de la couture déjà fermés.
var roule := 0.0  ## 0 : à plat. 1 : les bords se touchent.
var coule_kg := 0.0  ## Cuivre fondu tombé dans le feu.
var chaleur_j := 0.0  ## Gagnée depuis le début : feu, marteau et chalumeau, moins ce qui s'est perdu.
var coups := 0
var version := 0  ## Change quand la forme change.

var _reste_s := 0.0
var _aire := PackedFloat64Array()
var _cadre := Rect2()  # le plus grand rectangle bien rempli : c'est lui qui fait le tube


func _init(t_k := T_AIR_K) -> void:
	for a: PackedFloat64Array in [masse_kg, temperature_k, ecroui, fondu, epaisseur_m, _aire]:
		a.resize(NB)
	masse_kg.fill(MASSE_KG / NB)
	temperature_k.fill(t_k)
	ecroui.fill(0.0)
	brasee.resize(COUTURE_NB)
	for j in NY + 1:
		for i in NX + 1:
			noeuds.append(Vector2((float(i) / NX - 0.5) * LONGUEUR_M, (float(j) / NY - 0.5) * LARGEUR_M))
	_mesurer()


# --- Mesures ---

static func noeud(i: int, j: int) -> int:
	return j * (NX + 1) + i


func centre(c: int) -> Vector2:
	var a := noeud(c % NX, c / NX)
	return 0.25 * (noeuds[a] + noeuds[a + 1] + noeuds[a + NX + 1] + noeuds[a + NX + 2])


func _mesurer() -> void:
	for c in NB:
		var a := noeud(c % NX, c / NX)
		var d1 := noeuds[a + NX + 2] - noeuds[a]
		var d2 := noeuds[a + NX + 1] - noeuds[a + 1]
		_aire[c] = 0.5 * absf(d1.x * d2.y - d1.y * d2.x)
		epaisseur_m[c] = masse_kg[c] / (Cuivre.RHO_KG_M3 * _aire[c])
	var bas := Vector2(-INF, -INF)
	var haut := Vector2(INF, INF)
	for j in NY + 1:
		bas.x = maxf(bas.x, noeuds[noeud(0, j)].x)
		haut.x = minf(haut.x, noeuds[noeud(NX, j)].x)
	for i in NX + 1:
		bas.y = maxf(bas.y, noeuds[noeud(i, 0)].y)
		haut.y = minf(haut.y, noeuds[noeud(i, NY)].y)
	_cadre = Rect2(bas, haut - bas)
	version += 1


func masse_totale_kg() -> float:
	var total := 0.0
	for m in masse_kg:
		total += m
	return total


## Énergie du cuivre présent, comptée depuis la température de l'air.
func energie_j() -> float:
	var total := 0.0
	for c in NB:
		total += masse_kg[c] * (Cuivre.C_J_KG_K * (temperature_k[c] - T_AIR_K) + Cuivre.FUSION_J_KG * fondu[c])
	return total


func cadre() -> Rect2:
	return _cadre


## Rayon du tube : la largeur la plus étroite fait le tour, moins ce qui se recouvre pour braser.
func rayon_m() -> float:
	return maxf(0.01, _cadre.size.x - RECOUVREMENT_M) / TAU


func longueur_m() -> float:
	return _cadre.size.y


## La case sous ce point, ou -1. Les cases restent rangées : on cherche la plus proche.
func case_en(p: Vector2) -> int:
	var mieux := -1
	var ecart := INF
	for c in NB:
		var d := centre(c).distance_squared_to(p)
		if d < ecart:
			ecart = d
			mieux = c
	return mieux if mieux >= 0 and ecart < 2.0 * _aire[mieux] else -1


func plus_chaud_k() -> float:
	var t := 0.0
	for c in NB:
		if masse_kg[c] > 0.0:
			t = maxf(t, temperature_k[c])
	return t


# --- Chaleur ---

func avancer(duree_s: float, chalumeau := Vector2.INF) -> void:
	_reste_s += duree_s
	while _reste_s >= PAS_S - 1e-9:
		_reste_s -= PAS_S
		_chauffer(PAS_S, chalumeau)


func _chauffer(dt_s: float, chalumeau: Vector2) -> void:
	var recu := PackedFloat64Array()
	recu.resize(NB)
	# D'une case à l'autre. Cases presque carrées : largeur du passage / distance = rapport des côtés.
	var kx := Cuivre.CONDUCTIVITE_W_M_K * (_cadre.size.y / NY) / (_cadre.size.x / NX)
	var ky := Cuivre.CONDUCTIVITE_W_M_K * (_cadre.size.x / NX) / (_cadre.size.y / NY)
	for c in NB:
		var h := epaisseur_m[c]
		if h <= 0.0:
			continue
		if c % NX < NX - 1 and epaisseur_m[c + 1] > 0.0:
			var q := kx * 0.5 * (h + epaisseur_m[c + 1]) * (temperature_k[c] - temperature_k[c + 1])
			recu[c] -= q
			recu[c + 1] += q
		if c < NB - NX and epaisseur_m[c + NX] > 0.0:
			var q := ky * 0.5 * (h + epaisseur_m[c + NX]) * (temperature_k[c] - temperature_k[c + NX])
			recu[c] -= q
			recu[c + NX] += q
	if roule >= 1.0:
		# Les deux bords se recouvrent : la chaleur passe aussi par là.
		for j in NY:
			var a := j * NX
			var b := a + NX - 1
			if epaisseur_m[a] > 0.0 and epaisseur_m[b] > 0.0:
				var q := kx * 0.5 * (epaisseur_m[a] + epaisseur_m[b]) * (temperature_k[a] - temperature_k[b])
				recu[a] -= q
				recu[b] += q
	var soude := lieu == Lieu.FORME and roule >= 1.0 and chalumeau.is_finite()
	for c in NB:
		if masse_kg[c] <= 0.0:
			continue
		var t := temperature_k[c]
		var dehors := 0.0
		if lieu == Lieu.FEU:
			# Le milieu du foyer est plus chaud que ses bords.
			var loin := centre(c).length() / 0.35
			dehors = 2.0 * FEU_W_M2_K * (1.0 - 0.3 * minf(1.0, loin * loin)) * (T_FEU_K - t)
		else:
			var libre := (CONVECTION_W_M2_K * (t - T_AIR_K)
					+ Cuivre.EMISSIVITE * STEFAN_W_M2_K4 * (t * t * t * t - T_AIR_K * T_AIR_K * T_AIR_K * T_AIR_K))
			# Posée, une face touche l'enclume. Roulée, l'intérieur du tube se renvoie sa propre chaleur.
			dehors = -libre
			if lieu == Lieu.ENCLUME:
				dehors -= ENCLUME_W_M2_K * (t - T_ENCLUME_K)
		var q := dehors * _aire[c]
		if soude:
			q += _part_chalumeau(c, chalumeau) * CHALUMEAU_W
		chaleur_j += q * dt_s
		_donner(c, (recu[c] + q) * dt_s)
		ecroui[c] *= exp(-Cuivre.recuit_par_s(temperature_k[c]) * dt_s)
	if soude:
		_braser(chalumeau)


## Chaleur donnée à une case : elle chauffe, puis fond à température constante, puis coule.
func _donner(c: int, energie: float) -> void:
	var m := masse_kg[c]
	var e := Cuivre.C_J_KG_K * (temperature_k[c] - Cuivre.T_FUSION_K) + Cuivre.FUSION_J_KG * fondu[c] + energie / m
	temperature_k[c] = Cuivre.T_FUSION_K + minf(0.0, e) / Cuivre.C_J_KG_K
	fondu[c] = maxf(0.0, e) / Cuivre.FUSION_J_KG
	if fondu[c] > GOUTTE:
		chaleur_j -= m * (Cuivre.C_J_KG_K * (temperature_k[c] - T_AIR_K) + Cuivre.FUSION_J_KG * fondu[c])
		coule_kg += m
		masse_kg[c] = 0.0
		epaisseur_m[c] = 0.0
		fondu[c] = 0.0
		ecroui[c] = 0.0
		version += 1


# --- Marteler ---

## Un coup de marteau en ce point. Renvoie ce que le cuivre a pris, ce qui a rebondi, et l'écrasement.
##
## La force qu'il faut pour écraser la zone frappée vient de la résistance du cuivre à sa température.
## L'enclume plie d'abord comme un ressort : cette part-là rebondit. Le reste écrase et chauffe le cuivre.
func frapper(p: Vector2, energie: float) -> Dictionary:
	coups += 1
	var bilan := {"absorbe_j": 0.0, "rebond_j": energie, "ecrase": 0.0, "touche": false, "temperature_k": T_AIR_K, "epaisseur_m": 0.0}
	var cases := PackedInt32Array()
	var poids := PackedFloat64Array()
	var somme := 0.0
	for c in NB:
		if masse_kg[c] <= 0.0:
			continue
		var loin := centre(c).distance_to(p) / FACE_M
		if loin >= 1.0:
			continue
		var w := pow(1.0 - loin * loin, 2.0)
		cases.append(c)
		poids.append(w)
		somme += w
		bilan.temperature_k += w * (temperature_k[c] - T_AIR_K)
		bilan.epaisseur_m += w * epaisseur_m[c]
	if cases.is_empty() or somme < 1e-6:
		return bilan
	bilan.touche = true
	bilan.temperature_k = T_AIR_K + (bilan.temperature_k - T_AIR_K) / somme
	bilan.epaisseur_m /= somme
	# Le cuivre durcit pendant le coup : on cherche l'écrasement par approches successives,
	# avec la résistance à mi-chemin.
	var ecrase := 0.1
	var couts := PackedFloat64Array()  # énergie pour écraser chaque case d'une unité
	couts.resize(cases.size())
	var cout_j := 0.0
	for essai in 12:
		var force_n := 0.0
		cout_j = 0.0
		for k in cases.size():
			var c := cases[k]
			# Siebel : entre deux outils qui frottent, un disque mince demande plus de pression.
			var pression := (Cuivre.contrainte_pa(ecroui[c] + 0.5 * ecrase * poids[k], temperature_k[c])
					* (1.0 + 2.0 * FROTTEMENT * FACE_M / (3.0 * epaisseur_m[c])))
			couts[k] = pression * masse_kg[c] / Cuivre.RHO_KG_M3 * poids[k]
			force_n += pression * _aire[c] * poids[k]
			cout_j += couts[k]
		if cout_j <= 0.0:
			break  # tout est fondu
		var ressort_j := force_n * force_n / (2.0 * RAIDEUR_N_M)
		ecrase = sqrt(ecrase * minf(ECRASE_MAX, energie * energie / (energie + ressort_j) / cout_j))
	ecrase = minf(ecrase, energie / maxf(1e-9, cout_j))  # jamais plus que ce que le marteau apporte
	bilan.ecrase = ecrase
	bilan.absorbe_j = ecrase * cout_j
	bilan.rebond_j = energie - bilan.absorbe_j
	chaleur_j += bilan.absorbe_j
	# L'aire gagnée à chaque distance du centre : tout ce qui est plus loin est repoussé d'autant.
	var tranches := PackedFloat64Array()
	tranches.resize(13)
	for k in cases.size():
		var c := cases[k]
		var deformation := ecrase * poids[k]
		var loin := centre(c).distance_to(p) / FACE_M
		var gain := _aire[c] * (exp(deformation) - 1.0)
		for t in range(int(loin * 12.0) + 1, 13):
			tranches[t] += gain
		ecroui[c] += deformation
		_donner(c, ecrase * couts[k])
	for n in noeuds.size():
		var bras := noeuds[n] - p
		var r := bras.length()
		if r < 1e-6:
			continue
		var t := minf(r / FACE_M * 12.0, 12.0)
		var gagne := lerpf(tranches[int(t)], tranches[mini(12, int(t) + 1)], t - int(t))
		# Un anneau de rayon r, dont l'intérieur gagne cette aire, passe au rayon racine(r² + aire / pi).
		noeuds[n] = p + bras * (sqrt(r * r + gagne / PI) / r)
	_recentrer()
	_mesurer()
	return bilan


func _recentrer() -> void:
	var milieu := Vector2.ZERO
	for n in noeuds:
		milieu += n
	milieu /= noeuds.size()
	for n in noeuds.size():
		noeuds[n] -= milieu


# --- Rouler et fermer ---

## Le moment qui plie toute la largeur : contrainte x largeur x épaisseur² / 4.
func moment_de_pliage_nm() -> float:
	var total := 0.0
	for c in NB:
		total += Cuivre.contrainte_pa(ecroui[c], temperature_k[c]) * epaisseur_m[c] * epaisseur_m[c] * 0.25
	return total / NX * _cadre.size.y / NY


## Tirer la plaque autour de la forme. Plus elle est épaisse et froide, moins elle avance.
func rouler(part: float) -> float:
	if lieu != Lieu.FORME or est_entamee():
		return 0.0
	var force := clampf(BRAS_NM / maxf(1e-3, moment_de_pliage_nm()), 0.12, 1.0)
	var avant := roule
	roule = clampf(roule + part * force, 0.0, 1.0)
	return roule - avant


## Le point de la plaque au-dessus de la couture, à cette distance (0 à 1) d'un fond à l'autre.
func couture(part: float) -> Vector2:
	return Vector2(_cadre.position.x, _cadre.position.y + part * _cadre.size.y)


## Roulée, les deux bords sont l'un sur l'autre : le chalumeau les chauffe tous les deux.
func _part_chalumeau(c: int, p: Vector2) -> float:
	var ici := centre(c)
	var tour := TAU * rayon_m()
	var dx := absf(fposmod(ici.x - p.x + 0.5 * tour, tour) - 0.5 * tour)
	var loin2 := (dx * dx + (ici.y - p.y) * (ici.y - p.y)) / (CHALUMEAU_M * CHALUMEAU_M)
	return exp(-loin2) * _aire[c] / (PI * CHALUMEAU_M * CHALUMEAU_M)


func temperature_couture_k(part: float) -> float:
	var j := clampi(int(part * NY), 0, NY - 1)
	return minf(temperature_k[j * NX + 1], temperature_k[j * NX + NX - 2])


## La baguette suit le chalumeau. Elle coule là où les deux bords sont assez chauds.
func _braser(chalumeau: Vector2) -> void:
	for k in COUTURE_NB:
		var loin := absf(couture((k + 0.5) / COUTURE_NB).y - chalumeau.y)
		if not brasee[k] and loin < BAGUETTE_M and absf(chalumeau.x - _cadre.position.x) < CHALUMEAU_M and temperature_couture_k((k + 0.5) / COUTURE_NB) > BRASURE_K:
			brasee[k] = 1
			version += 1


func est_entamee() -> bool:
	return brasee.find(1) >= 0


func part_brasee() -> float:
	return float(brasee.count(1)) / COUTURE_NB


func est_fermee() -> bool:
	return brasee.find(0) < 0


## Le tube devient une pièce : ses épaisseurs, relevées tout autour et d'un bout à l'autre.
func scanner() -> PieceForgee:
	if roule < 1.0:
		return null
	var piece := PieceForgee.new()
	piece.rayon_m = rayon_m()
	piece.longueur_m = longueur_m()
	piece.epaisseur_m.fill(INF)
	var tour := TAU * piece.rayon_m
	for c in NB:
		# Une case de la plaque couvre quelques cases du relevé : toutes celles dont le milieu tombe dedans.
		var ici := centre(c) - _cadre.position
		var a := noeud(c % NX, c / NX)
		var demi := Vector2(maxf(absf(noeuds[a + 1].x - noeuds[a].x), absf(noeuds[a + NX + 2].x - noeuds[a + NX + 1].x)),
				maxf(absf(noeuds[a + NX + 1].y - noeuds[a].y), absf(noeuds[a + NX + 2].y - noeuds[a + 1].y))) * 0.5
		for j in range(maxi(0, ceili((ici.y - demi.y) / piece.longueur_m * PieceForgee.NL - 0.5)),
				mini(PieceForgee.NL, floori((ici.y + demi.y) / piece.longueur_m * PieceForgee.NL - 0.5) + 1)):
			for i in range(maxi(0, ceili((ici.x - demi.x) / tour * PieceForgee.NT - 0.5)),
					mini(PieceForgee.NT, floori((ici.x + demi.x) / tour * PieceForgee.NT - 0.5) + 1)):
				var k := j * PieceForgee.NT + i
				if epaisseur_m[c] < piece.epaisseur_m[k]:
					piece.epaisseur_m[k] = epaisseur_m[c]
					piece.ecroui[k] = ecroui[c]
	for k in PieceForgee.NB:
		if not is_finite(piece.epaisseur_m[k]):  # entre deux cases de travers : la plus proche
			var c := case_en(_cadre.position + Vector2((k % PieceForgee.NT + 0.5) * tour / PieceForgee.NT,
					(k / PieceForgee.NT + 0.5) * piece.longueur_m / PieceForgee.NL))
			piece.epaisseur_m[k] = epaisseur_m[c] if c >= 0 else 0.0
			piece.ecroui[k] = ecroui[c] if c >= 0 else 0.0
	piece.masse_tole_kg = masse_totale_kg()
	piece.fuite_m2 = FUITE_COUTURE_M * piece.longueur_m * (1.0 - part_brasee())
	return piece
