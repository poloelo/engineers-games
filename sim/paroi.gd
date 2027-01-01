extends RefCounted
## La paroi d'une pièce forgée sous pression : elle gonfle là où elle est mince, puis se déchire.
##
## En chaque point, la contrainte du tour vaut pression x rayon / épaisseur. Si elle dépasse ce que tient
## le cuivre, il s'étire : le rayon grandit, la paroi s'amincit, mais le cuivre durcit. Tant que le
## durcissement gagne, la bosse s'arrête. Au-delà, rien ne l'arrête plus : c'est l'éclatement.
## Ensuite la fente court tant que le cuivre à son bout ne tient pas (Folias : plus une fente est longue
## par rapport à racine(rayon x épaisseur), plus elle force sur ses bouts).
##
## Simplifications :
## - Chaque point gonfle pour lui-même, aidé par ses voisins : son épaisseur compte pour moitié, la leur
##   pour l'autre moitié. La paroi ne s'étire que dans le sens du tour.
## - Les fonds et la brasure ne cassent pas.
## - Une fente s'ouvre en ellipse, aux 4 dixièmes de sa longueur.

const Cuivre := preload("res://sim/cuivre.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")

const NT := PieceForgee.NT
const NL := PieceForgee.NL
const NB := PieceForgee.NB

const ETIREMENT_PAR_S := 2.0  # quand l'effort dépasse de 100 % ce que tient le cuivre
const PAS_MAX := 0.02
const RUPTURE := 0.5  # déformation où le cuivre se sépare
const OUVERTURE := 0.4

var piece: PieceForgee
var gonfle := PackedFloat64Array()  ## Déformation logarithmique du tour, depuis l'atelier.
var eclatee := false
var fente := Vector3i(-1, 0, 0)  ## Rang autour, puis premier et dernier rang sur la longueur.
var trou_m2 := 0.0
var volume_m3 := 0.0
var faible := 0  ## Le point qui cédera en premier.
var force := 0.0  ## Là où elle force le plus : 1, elle commence à s'étirer.
var etirement_par_s := 0.0  ## Au dernier pas, le plus rapide. Pour le son.
var travail_j := 0.0  ## Pris à la vapeur pour gonfler.
var plus_haute_pa := 0.0  ## Surpression la plus haute : l'aiguille témoin.

var _epaisseur := PackedFloat64Array()  # adoucie par les voisines
var _plie_pa := 0.0  # à froid, en dessous de cette surpression rien ne s'étire


func _init(p: PieceForgee) -> void:
	piece = p
	gonfle.resize(NB)
	_epaisseur.resize(NB)
	_plie_pa = INF
	for k in NB:
		var i := k % NT
		var j := k / NT
		var voisines := (p.epaisseur_m[j * NT + (i + 1) % NT] + p.epaisseur_m[j * NT + (i + NT - 1) % NT]
				+ p.epaisseur_m[mini(NL - 1, j + 1) * NT + i] + p.epaisseur_m[maxi(0, j - 1) * NT + i])
		_epaisseur[k] = 0.5 * p.epaisseur_m[k] + 0.125 * voisines
		if p.epaisseur_m[k] < PieceForgee.PERCEE_M:
			# Un trou de fonte ou de marteau : la vapeur y passe dès le début.
			trou_m2 += TAU * p.rayon_m / NT * p.longueur_m / NL
		else:
			_plie_pa = minf(_plie_pa, Cuivre.contrainte_pa(p.ecroui[k], Cuivre.T_FROID_K) * _epaisseur[k] / p.rayon_m)
	trou_m2 += p.fuite_m2
	faible = plus_faible()
	_mesurer()


## Surpression que tient un anneau régulier avant que plus rien ne l'arrête.
## Le maximum de K (e0 + e)^n / exp(2e) est atteint pour e = n / 2 - e0.
static func tenue_anneau_pa(rayon_m: float, epaisseur_m: float, ecroui: float, t_k: float) -> float:
	var e := maxf(0.0, 0.5 * Cuivre.N - Cuivre.DEFORMATION_MIN - ecroui)
	return Cuivre.contrainte_pa(ecroui + e, t_k) * exp(-2.0 * e) * epaisseur_m / rayon_m


## Là où elle cédera en premier. Pour la vue de debug et les machines posées.
func tenue_pa(t_k: float) -> float:
	var mieux := INF
	for k in NB:
		if piece.epaisseur_m[k] >= PieceForgee.PERCEE_M:
			mieux = minf(mieux, tenue_anneau_pa(piece.rayon_m, _epaisseur[k], piece.ecroui[k], t_k))
	return mieux


## Le point le plus faible : la coupe du plan passe par là.
func plus_faible() -> int:
	var mieux := INF
	var ou := 0
	for k in NB:
		var tient := 0.0
		if piece.epaisseur_m[k] >= PieceForgee.PERCEE_M:
			tient = tenue_anneau_pa(piece.rayon_m, _epaisseur[k], piece.ecroui[k], Cuivre.T_FROID_K)
		if tient < mieux:
			mieux = tient
			ou = k
	return ou


## 1 : plus rien ne l'arrête, ce point va s'ouvrir.
func effort_en(k: int, surpression_pa: float, t_k: float) -> float:
	if piece.epaisseur_m[k] < PieceForgee.PERCEE_M:
		return 1.0
	return surpression_pa / maxf(1.0, tenue_anneau_pa(piece.rayon_m, _epaisseur[k], piece.ecroui[k], t_k))


func rayon_en(k: int) -> float:
	return piece.rayon_m * exp(gonfle[k])


func epaisseur_en(k: int) -> float:
	return piece.epaisseur_m[k] * exp(-gonfle[k])


## Renvoie true si le volume a changé.
func avancer(surpression_pa: float, t_k: float, duree_s: float) -> bool:
	etirement_par_s = 0.0
	force = 0.0
	plus_haute_pa = maxf(plus_haute_pa, surpression_pa)
	if surpression_pa <= 0.0 or eclatee:
		return false
	var tendre := Cuivre.tenue_a_chaud(t_k)
	force = surpression_pa / (_plie_pa * tendre)
	if force <= 1.0:
		return false
	var bouge := false
	var pire := -1
	var base := surpression_pa * piece.rayon_m / (Cuivre.K_PA * tendre)
	for k in NB:
		if piece.epaisseur_m[k] < PieceForgee.PERCEE_M:
			continue
		var e := gonfle[k]
		var effort := base * exp(2.0 * e) / (_epaisseur[k] * pow(Cuivre.DEFORMATION_MIN + piece.ecroui[k] + e, Cuivre.N))
		if effort <= 1.0:
			continue
		var vite := (effort - 1.0) * ETIREMENT_PAR_S
		gonfle[k] = e + minf(PAS_MAX, vite * duree_s)
		etirement_par_s = maxf(etirement_par_s, vite)
		bouge = true
		if gonfle[k] > RUPTURE and (pire < 0 or gonfle[k] > gonfle[pire]):
			pire = k
	if pire >= 0:
		_dechirer(pire, surpression_pa, t_k)
	if bouge:
		_mesurer()
	return bouge


## La fente part du point qui a cédé et court vers les fonds.
func _dechirer(depart: int, surpression_pa: float, t_k: float) -> void:
	eclatee = true
	var i := depart % NT
	var debut := depart / NT
	var fin := debut
	var case_m := piece.longueur_m / NL
	var court := true
	while court:
		court = false
		for bout: int in [debut - 1, fin + 1]:
			if bout < 0 or bout >= NL or (bout >= debut and bout <= fin):
				continue
			var k := bout * NT + i
			var demi := 0.5 * (fin - debut + 1) * case_m
			var folias := sqrt(1.0 + 1.61 * demi * demi / (rayon_en(k) * maxf(1e-5, epaisseur_en(k))))
			var effort := surpression_pa * rayon_en(k) / maxf(1e-5, epaisseur_en(k))
			if effort * folias > Cuivre.contrainte_pa(piece.ecroui[k] + 0.5 * Cuivre.N, t_k):
				debut = mini(debut, bout)
				fin = maxi(fin, bout)
				court = true
	fente = Vector3i(i, debut, fin)
	var longue := (fin - debut + 1) * case_m
	trou_m2 += 0.25 * PI * longue * OUVERTURE * longue


## Pour une sauvegarde.
func etat() -> Dictionary:
	return {"gonfle": Array(gonfle), "fente": [fente.x, fente.y, fente.z], "trou_m2": trou_m2, "plus_haute_pa": plus_haute_pa}


func reprendre(e: Dictionary) -> void:
	if e.gonfle.size() != NB:
		return
	gonfle = PackedFloat64Array(e.gonfle)
	fente = Vector3i(e.fente[0], e.fente[1], e.fente[2])
	eclatee = fente.x >= 0
	trou_m2 = e.trou_m2
	plus_haute_pa = e.plus_haute_pa
	_mesurer()


func longueur_fente_m() -> float:
	return (fente.z - fente.y + 1) * piece.longueur_m / NL if eclatee else 0.0


func _mesurer() -> void:
	var somme := 0.0
	for e in gonfle:
		somme += exp(2.0 * e)
	volume_m3 = piece.volume_m3() * somme / NB
