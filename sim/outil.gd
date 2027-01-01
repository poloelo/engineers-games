extends RefCounted
## Un outil qu'on lève puis qu'on abat : une tête lourde au bout d'un manche.
## Les bras poussent la tête avec une force constante, sur la longueur dont on l'a levée :
## l'énergie du coup est force x course, et la vitesse en découle. La gravité est négligée (1 J sur 20).

const BRAS_N := 110.0
const COURSE_MAX_M := 1.5
const COURSE_MIN_M := 0.35  # un simple clic : un petit coup
const LEVER_M_S := 3.6
const REPRISE_S := 0.16  # le temps de dégager la tête

enum {REPOS, LEVE, ABAT, REPREND}

var tete_kg := 2.0
var coupe := 1.0  ## Part de l'énergie qui tranche le bois. Une pioche le perce sans le couper.
var casse := 1.0  ## Part de l'énergie qui entre dans la roche. Une hache y rebondit.

var etat := REPOS
var course_m := 0.0  ## Distance de la tête au but.
var vitesse_m_s := 0.0
var levee_m := 0.0  ## D'où le coup est parti.

var _relache := false
var _reprise_s := 0.0


static func hache() -> RefCounted:
	var o := new()
	o.tete_kg = 1.8
	o.casse = 0.04
	return o


static func pioche() -> RefCounted:
	var o := new()
	o.tete_kg = 2.6
	o.coupe = 0.12
	return o


func energie_j() -> float:
	return 0.5 * tete_kg * vitesse_m_s * vitesse_m_s


func lever() -> void:
	if etat == REPOS or etat == REPREND:
		etat = LEVE
		_relache = false


func abattre() -> void:
	_relache = true


func ranger() -> void:
	etat = REPOS
	course_m = 0.0
	vitesse_m_s = 0.0
	_relache = false


## Renvoie vrai au pas où la tête arrive au but. vitesse_m_s est alors celle du choc.
func avancer(duree_s: float) -> bool:
	match etat:
		LEVE:
			if _reprise_s > 0.0:
				_reprise_s -= duree_s
				return false
			course_m = minf(COURSE_MAX_M, course_m + LEVER_M_S * duree_s)
			if _relache and course_m >= COURSE_MIN_M:
				etat = ABAT
				levee_m = course_m
				vitesse_m_s = 0.0
		ABAT:
			course_m -= vitesse_m_s * duree_s + 0.5 * BRAS_N / tete_kg * duree_s * duree_s
			if course_m <= 0.0:
				course_m = 0.0
				# Le pas dépasse un peu le but : la vitesse est prise au but, pas après.
				vitesse_m_s = sqrt(2.0 * BRAS_N * levee_m / tete_kg)
				return true
			vitesse_m_s += BRAS_N / tete_kg * duree_s
		REPREND:
			_reprise_s -= duree_s
			if _reprise_s <= 0.0:
				etat = REPOS
	return false


## Après le choc. enfonce_m : de combien la tête est entrée, donc combien de temps pour la ressortir.
func reprendre(enfonce_m: float) -> void:
	etat = REPREND
	vitesse_m_s = 0.0
	_reprise_s = REPRISE_S + 1.5 * enfonce_m
