extends RefCounted
## Passe une machine au banc, sous plusieurs ciels, pendant que le monde bleu continue.
## Les mesures se font dans un autre fil ; une carte n'est montrée qu'une fois finie.

const Plan := preload("res://sim/plan.gd")
const Air := preload("res://sim/air.gd")
const Carte := preload("res://sim/carte_moteur.gd")
const Astres := preload("res://monde/astres.gd")

const SOMMET_M := 1500.0
const CIELS := ["plaine", "sommet", "feu", "toxique", "glace"]

var texte := ""  ## Le plan essayé, tel qu'il s'écrit.

var _verrou := Mutex.new()
var _cartes := {}
var _avance := 0.0
var _ciel := ""
var _arret := false
var _tache := -1


static func air_de(ciel: String) -> Air:
	match ciel:
		"plaine":
			return Astres.air_de("depart")
		"sommet":
			return Astres.air_de("depart").monte_de(SOMMET_M, Astres.G_M_S2)
	return Astres.air_de(ciel)


func lancer(plan: Plan) -> void:
	arreter()
	texte = plan.en_texte()
	_cartes = {}
	_avance = 0.0
	_ciel = CIELS[0]
	_arret = false
	_tache = WorkerThreadPool.add_task(_mesurer.bind(texte), false, "banc d'essai")


## Attend la fin du point en cours : une fraction de seconde.
func arreter() -> void:
	if _tache < 0:
		return
	_verrou.lock()
	_arret = true
	_verrou.unlock()
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1


## Ciel -> carte finie.
func cartes() -> Dictionary:
	_verrou.lock()
	var copie := _cartes.duplicate()
	_verrou.unlock()
	return copie


## [ciel en cours de mesure, de 0 à 1]. Ciel vide : tout est mesuré.
func avancement() -> Array:
	_verrou.lock()
	var ou := [_ciel, _avance]
	_verrou.unlock()
	return ou


func _mesurer(p_texte: String) -> void:
	for ciel: String in CIELS:
		var carte := Carte.new(Plan.lire(p_texte), air_de(ciel))
		while true:
			_verrou.lock()
			var fini := _arret or carte.finie
			_ciel = ciel
			_avance = carte.avancement()
			_verrou.unlock()
			if fini:
				break
			carte.mesurer_un_point()
		_verrou.lock()
		var stop := _arret
		if not stop:
			_cartes[ciel] = carte
		_verrou.unlock()
		if stop or carte.defaut in ["sans_moteur", "sans_axe"]:
			break  # ailleurs ce serait pareil
	_verrou.lock()
	_ciel = ""
	_verrou.unlock()
