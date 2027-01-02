extends RefCounted
## La carte d'un moteur : ce qu'il donne et ce qu'il demande, selon sa pression et sa vitesse, dans un air donné.
## Mesurée point par point au banc (banc.gd), puis lue entre les points.
##
## De la carte on tire la courbe : à chaque vitesse, la pression s'installe là où le feu donne
## exactement la chaleur que la machine demande.
##
## Simplifications :
## - Entre deux points mesurés, couple et chaleur par radian vont en ligne droite.
## - Le feu chauffe une paroi à la température de l'eau. Elle est en vrai quelques degrés au-dessus.
## - La pression s'arrête où la soupape s'ouvre, ou à PART_TENUE de ce que la tôle supporte.

const Banc := preload("res://sim/banc.gd")
const Plan := preload("res://sim/plan.gd")
const Air := preload("res://sim/air.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Feu := preload("res://sim/feu.gd")
const Chambre := preload("res://sim/chambre.gd")

const PART_TENUE := 0.8
const PARTS_PRESSION := [0.1, 0.35, 0.65, 1.0]
const VITESSES_RAD_S := [2.0, 5.0, 9.0, 14.0, 20.0, 30.0, 45.0, 70.0, 110.0, 160.0]
const ESSAI_RAD_S := 5.0

var plan: Plan
var air: Air
var defaut := ""  ## Pourquoi il n'y a rien à mesurer : "sans_moteur", "sans_axe", "sans_force".
var sens := 0.0  ## Celui où la machine pousse.
var pressions_pa := PackedFloat64Array()
var vitesses_rad_s := PackedFloat64Array()
var finie := false

var _feu := 0.0  # la force de tous ses foyers, tirage compris
var _couples_nm: Array[PackedFloat64Array] = []  # par vitesse, puis par pression
var _chaleurs_j_rad: Array[PackedFloat64Array] = []


func _init(p_plan: Plan, p_air: Air) -> void:
	plan = p_plan
	air = p_air
	var m := MachinePosee.new(plan)
	if m.mecanisme.foyers.values().all(func(f: Dictionary) -> bool: return f.chaudiere == ""):
		defaut = "sans_moteur"
	elif m.sortie == "" or m.mecanisme.axes.est_bloque(m.mecanisme.axe_de[m.sortie]):
		defaut = "sans_axe"
	else:
		for id: String in m.mecanisme.foyers:
			if m.mecanisme.foyers[id].chaudiere:
				_feu += plan.pieces[id].feu * m.mecanisme.foyers[id].tirage
		var haute := _pression_max_pa(m.mecanisme)
		for part: float in PARTS_PRESSION:
			pressions_pa.append(part * haute)
	finie = defaut != ""


## Ce que la machine supporte sans souffler ni éclater.
static func _pression_max_pa(m: Mecanisme) -> float:
	var haute := INF
	for id: String in m.chaudieres:
		haute = minf(haute, PART_TENUE * m.tenue_chaudiere_pa(id))
	for id: String in m.cylindres:
		haute = minf(haute, PART_TENUE * m.tenue_cylindre_pa(id))
	for s: Dictionary in m.soupapes.values():
		haute = minf(haute, s.pression_pa)
	return haute


## Un essai de plus. Sans fenêtre et sans attendre : on peut l'appeler depuis un autre fil.
func mesurer_un_point() -> void:
	if finie:
		return
	var haute := pressions_pa[-1]
	if sens == 0.0:
		var plus := Banc.mesurer(plan, air, haute, ESSAI_RAD_S)
		var moins := Banc.mesurer(plan, air, haute, -ESSAI_RAD_S)
		sens = 1.0 if plus.puissance_w > moins.puissance_w else -1.0
		if maxf(plus.puissance_w, moins.puissance_w) <= 0.0:
			defaut = "sans_force"
			finie = true
		return
	if _couples_nm.is_empty() or _couples_nm[-1].size() == pressions_pa.size():
		_couples_nm.append(PackedFloat64Array())
		_chaleurs_j_rad.append(PackedFloat64Array())
		vitesses_rad_s.append(VITESSES_RAD_S[vitesses_rad_s.size()])
	var w := vitesses_rad_s[-1]
	var point := Banc.mesurer(plan, air, pressions_pa[_couples_nm[-1].size()], sens * w)
	_couples_nm[-1].append(point.puissance_w / w)
	_chaleurs_j_rad[-1].append(point.chaleur_w / w)
	# Trop vite même à pleine pression : au-delà, la machine ne donne plus rien.
	if _couples_nm[-1].size() == pressions_pa.size():
		finie = _couples_nm[-1][-1] <= 0.0 or vitesses_rad_s.size() == VITESSES_RAD_S.size()


## De 0 à 1, pour l'affichage.
func avancement() -> float:
	return 1.0 if finie else float(_couples_nm.size() * pressions_pa.size()) / (VITESSES_RAD_S.size() * pressions_pa.size())


func couple_nm(pression_pa: float, vitesse_rad_s: float) -> float:
	return _lire(_couples_nm, pression_pa, vitesse_rad_s)


func chaleur_w(pression_pa: float, vitesse_rad_s: float) -> float:
	return maxf(0.0, _lire(_chaleurs_j_rad, pression_pa, vitesse_rad_s)) * vitesse_rad_s


## Ce que le feu donne à la chaudière sous cette pression, dans cet air.
func feu_w(pression_pa: float) -> float:
	return _feu * air.force_du_feu() * Feu.puissance_w(Chambre.temperature_ebullition_k(air.pression_pa + pression_pa))


## La machine en régime à cette vitesse : {pression_pa, puissance_w, chaleur_w}.
func regime(vitesse_rad_s: float) -> Dictionary:
	var bas := 0.0
	var haut := pressions_pa[-1]
	if feu_w(haut) < chaleur_w(haut, vitesse_rad_s):
		for i in 24:
			var milieu := 0.5 * (bas + haut)
			if feu_w(milieu) > chaleur_w(milieu, vitesse_rad_s):
				bas = milieu
			else:
				haut = milieu
	return {"pression_pa": haut, "puissance_w": couple_nm(haut, vitesse_rad_s) * vitesse_rad_s,
			"chaleur_w": chaleur_w(haut, vitesse_rad_s)}


## Là où elle donne le plus : le régime, et sa vitesse_rad_s. Puissance négative : ce feu ne suffit pas à la faire tourner.
func meilleur_regime() -> Dictionary:
	var mieux := {"puissance_w": -INF}
	for i in 60:
		var w := lerpf(vitesses_rad_s[0], vitesses_rad_s[-1], i / 59.0)
		var r := regime(w)
		if r.puissance_w > mieux.puissance_w:
			mieux = r
			mieux.vitesse_rad_s = w
	return mieux


## La vitesse où elle s'installe quand rien ne la retient. 0 : elle ne part pas.
func vitesse_libre_rad_s() -> float:
	var bas: float = meilleur_regime().get("vitesse_rad_s", 0.0)
	if bas == 0.0 or regime(bas).puissance_w <= 0.0:
		return 0.0
	var haut := vitesses_rad_s[-1]
	for i in 24:
		var milieu := 0.5 * (bas + haut)
		if regime(milieu).puissance_w > 0.0:
			bas = milieu
		else:
			haut = milieu
	return bas


func _lire(table: Array[PackedFloat64Array], pression: float, vitesse: float) -> float:
	var i := clampi(vitesses_rad_s.bsearch(vitesse) - 1, 0, vitesses_rad_s.size() - 2)
	var k := clampi(pressions_pa.bsearch(pression) - 1, 0, pressions_pa.size() - 2)
	var tv := (vitesse - vitesses_rad_s[i]) / (vitesses_rad_s[i + 1] - vitesses_rad_s[i])
	var tp := (pression - pressions_pa[k]) / (pressions_pa[k + 1] - pressions_pa[k])
	return lerpf(lerpf(table[i][k], table[i][k + 1], tp), lerpf(table[i + 1][k], table[i + 1][k + 1], tp), tv)
