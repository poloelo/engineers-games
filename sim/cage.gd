extends RefCounted
## Quatre marteaux-pistons autour d'une ébauche posée sur son noyau : haut, droite, bas, gauche.
##
## La vapeur pousse un marteau avec une force constante : son énergie ne dépend que du chemin qu'il a pour
## prendre de l'élan. Relancé avant d'être remonté, il tape donc moins fort.
## La pièce et son noyau sont tenus par des ressorts. Frappés d'un seul côté, ils reculent et emportent une
## part du coup ; pris entre deux marteaux, ils ne bougent pas et tout le coup passe dans le cuivre.
## Chaque choc garde la quantité de mouvement ; ce que le cuivre ne prend pas repart en vitesse.
##
## Simplification : les marteaux s'écartent avec la pièce, leur course reste la même quand elle grandit.

const Ebauche := preload("res://sim/ebauche.gd")

const MARTEAU_KG := 13.0
const POUSSEE_M_S2 := 240.0
const COURSE_M := 0.09
const JEU_M := 0.03  # sans pièce, le marteau dépasse un peu puis bute
const RAPPEL_M_S2 := 15.0
const REMONTE_M_S := 0.24
const COUSSIN_M_S2 := 40.0  # freine un marteau qui rebondit trop vite
const NOYAU_KG := 30.0
const PULSATION_RAD_S := 55.0
const AMORTI := 0.25
const TRAJET_S := 0.25  # entre la cage et le feu ou l'eau
const PAS_S := 1.0 / 480.0

const SENS: Array[Vector2] = [Vector2.UP * -1.0, Vector2.RIGHT, Vector2.DOWN * -1.0, Vector2.LEFT]  # y vers le haut

var ebauche := Ebauche.new()
var lieu := Ebauche.Milieu.CAGE  ## Où le joueur veut la pièce.
var venant := Ebauche.Milieu.CAGE  ## Ce qu'elle quitte pendant le trajet.
var trajet := 1.0  ## 1 : elle y est.
var angle_rad := 0.0  ## Dont la pièce a tourné.
var large := false  ## Sens des nervures : élargir, sinon allonger.
var course_m := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])  ## Descente de chaque marteau.
var vitesse_m_s := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var lance := [false, false, false, false]
var decalage_m := Vector2.ZERO
var recul_m_s := Vector2.ZERO
var chocs: Array[Dictionary] = []  ## Depuis la dernière lecture : {marteau, energie_j, absorbe_j, ...}

var _reste_s := 0.0


func lancer(i: int) -> void:
	lance[i] = true


## Élan disponible, de 0 à 1.
func pret(i: int) -> float:
	return clampf(1.0 - course_m[i] / COURSE_M, 0.0, 1.0)


func aller(vers: int) -> void:
	if vers != lieu:
		venant = lieu if trajet >= 1.0 else Ebauche.Milieu.CAGE
		lieu = vers as Ebauche.Milieu
		trajet = 0.0


func en_cage() -> bool:
	return lieu == Ebauche.Milieu.CAGE and trajet >= 1.0


func avancer(duree_s: float) -> void:
	trajet = minf(1.0, trajet + duree_s / TRAJET_S)
	ebauche.avancer(duree_s, lieu if trajet >= 1.0 else Ebauche.Milieu.CAGE)
	_reste_s += duree_s
	while _reste_s >= PAS_S - 1e-9:
		_reste_s -= PAS_S
		_pas(PAS_S)


func _pas(dt_s: float) -> void:
	recul_m_s += (-PULSATION_RAD_S * PULSATION_RAD_S * decalage_m - 2.0 * AMORTI * PULSATION_RAD_S * recul_m_s) * dt_s
	decalage_m += recul_m_s * dt_s
	var touche := PackedInt32Array()
	for i in 4:
		if lance[i]:
			vitesse_m_s[i] += POUSSEE_M_S2 * dt_s
		else:
			vitesse_m_s[i] = move_toward(vitesse_m_s[i], -REMONTE_M_S, (RAPPEL_M_S2 if vitesse_m_s[i] > -REMONTE_M_S else COUSSIN_M_S2) * dt_s)
		course_m[i] += vitesse_m_s[i] * dt_s
		if course_m[i] <= 0.0 and vitesse_m_s[i] <= 0.0:
			course_m[i] = 0.0
			vitesse_m_s[i] = 0.0
		if not lance[i]:
			_appui(i)
			continue
		if en_cage():
			if course_m[i] + decalage_m.dot(SENS[i]) >= COURSE_M:
				touche.append(i)
		elif course_m[i] >= COURSE_M + JEU_M:
			lance[i] = false
			vitesse_m_s[i] = -REMONTE_M_S
			chocs.append({"marteau": i, "energie_j": 0.0, "absorbe_j": 0.0, "touche": false, "ecrase": 0.0, "fendue": false, "temperature_k": Ebauche.T_AIR_K})
	for i in touche:
		if not lance[i]:
			continue  # déjà servi, avec celui d'en face
		var face := (i + 2) % 4
		if face in touche and absf(vitesse_m_s[i] - vitesse_m_s[face]) < 0.01 and absf(recul_m_s.dot(SENS[i])) < 0.05:
			for m: int in [i, face]:
				_choc(m, MARTEAU_KG, false)
		else:
			_choc(i, MARTEAU_KG * NOYAU_KG / (MARTEAU_KG + NOYAU_KG), true)


## Un marteau qui traîne sur la pièce la suit : même vitesse, quantité de mouvement gardée.
func _appui(i: int) -> void:
	var recul := decalage_m.dot(SENS[i])
	if not en_cage() or course_m[i] + recul <= COURSE_M:
		return
	course_m[i] = COURSE_M - recul
	var approche := vitesse_m_s[i] + recul_m_s.dot(SENS[i])
	if approche > 0.0:
		var elan := approche * MARTEAU_KG * NOYAU_KG / (MARTEAU_KG + NOYAU_KG)
		vitesse_m_s[i] -= elan / MARTEAU_KG
		recul_m_s -= SENS[i] * elan / NOYAU_KG


func _choc(i: int, masse_kg: float, recule: bool) -> void:
	lance[i] = false
	var approche := vitesse_m_s[i] + (recul_m_s.dot(SENS[i]) if recule else 0.0)
	if approche <= 0.0:
		return
	var energie := 0.5 * masse_kg * approche * approche
	var vers := SENS[i].angle() - angle_rad
	var bilan := ebauche.frapper(vers, energie, Ebauche.PART_LARGE if large else Ebauche.PART_LONG)
	var depart := sqrt(2.0 * maxf(0.0, bilan.rebond_j) / masse_kg)
	var elan := masse_kg * (approche + depart)
	vitesse_m_s[i] -= elan / MARTEAU_KG
	if recule:
		recul_m_s -= SENS[i] * elan / NOYAU_KG
	bilan.marteau = i
	bilan.energie_j = energie
	bilan.appuyee = not recule
	chocs.append(bilan)


func prendre_chocs() -> Array[Dictionary]:
	var c := chocs
	chocs = []
	return c
