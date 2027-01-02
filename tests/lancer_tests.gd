extends SceneTree
## Lance tous les tests sans fenêtre : ceux de sim/ et du relief, puis ceux de la scène, un par un. Code de sortie : 0 si tout passe, 1 sinon.
## Les premiers sont indépendants : ils tournent en même temps, sur plusieurs cœurs.

const SUITES := [
	preload("res://tests/test_recipient.gd"),
	preload("res://tests/test_couvercle.gd"),
	preload("res://tests/test_eau.gd"),
	preload("res://tests/test_planete.gd"),
	preload("res://tests/test_machine.gd"),
	preload("res://tests/test_axes.gd"),
	preload("res://tests/test_mecanisme.gd"),
	preload("res://tests/test_recepteurs.gd"),
	preload("res://tests/test_regleurs.gd"),
	preload("res://tests/test_banc.gd"),
	preload("res://tests/test_cablage.gd"),
	preload("res://tests/test_corde.gd"),
	preload("res://tests/test_roulage.gd"),
	preload("res://tests/test_rateau.gd"),
	preload("res://tests/test_plateau.gd"),
	preload("res://tests/test_foreuse.gd"),
	preload("res://tests/test_plan.gd"),
	preload("res://tests/test_textes_bleu.gd"),
	preload("res://tests/test_forge.gd"),
	preload("res://tests/test_cage.gd"),
	preload("res://tests/test_montages.gd"),
	preload("res://tests/test_archipel.gd"),
	preload("res://tests/test_jeu.gd"),
	preload("res://tests/test_monde.gd"),
	preload("res://tests/test_parties.gd"),
	preload("res://tests/test_recolte.gd"),
	preload("res://tests/test_astres.gd"),
]

## Ceux-là ont besoin de l'arbre de scène.
const SUITES_SCENE := [
	preload("res://tests/test_bleu_souris.gd"),
	preload("res://tests/test_bleu_volume.gd"),
	preload("res://tests/test_scene_planete.gd"),
	preload("res://tests/test_scene_dev.gd"),
	preload("res://tests/test_scene_recolte.gd"),
	preload("res://tests/test_scene_cables.gd"),
	preload("res://tests/test_scene_treuil.gd"),
	preload("res://tests/test_scene_chariot.gd"),
	preload("res://tests/test_scene_casseur.gd"),
	preload("res://tests/test_scene_forge.gd"),
]
const DELAI_SCENE_S := 420.0

var _tests: Array[Callable] = []
var _reussis: Array[String] = []
var _verrou := Mutex.new()


func _init() -> void:
	var voulue := OS.get_cmdline_user_args()  # sans argument : tout ; « -- test_parties » : ce seul fichier
	for suite in SUITES:
		if voulue and suite.resource_path.get_file().get_basename() not in voulue:
			continue
		for methode in suite.new().get_method_list():
			if methode.name.begins_with("test_"):
				_tests.append(_lancer.bind(suite, methode.name))
	var groupe := WorkerThreadPool.add_group_task(func(i: int) -> void: _tests[i].call(), _tests.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(groupe)


func _initialize() -> void:
	# Si une erreur de script interrompt la suite, on sort quand même, en échec.
	create_timer(DELAI_SCENE_S).timeout.connect(func() -> void:
		print("ECHEC  tests de scène trop longs ou interrompus")
		quit(1))
	var nb_tests := _tests.size()
	var voulue := OS.get_cmdline_user_args()
	for suite: GDScript in SUITES_SCENE:
		if voulue and suite.resource_path.get_file().get_basename() not in voulue:
			continue
		for methode in suite.new().get_method_list():
			if methode.name.begins_with("test_"):
				nb_tests += 1
				if await suite.new().call(methode.name, self) == true:
					_reussis.append(methode.name)
				else:
					print("ECHEC  ", methode.name)
	var nb_echecs := nb_tests - _reussis.size()
	print("%d tests, %d échec(s)" % [nb_tests, nb_echecs])
	quit(0 if nb_tests > 0 and nb_echecs == 0 else 1)


func _lancer(suite: GDScript, nom: String) -> void:
	# Un test interrompu par une erreur de script ne renvoie pas true : c'est un échec.
	if suite.new().call(nom) != true:
		print("ECHEC  ", nom)
		return
	_verrou.lock()
	_reussis.append(nom)
	_verrou.unlock()
