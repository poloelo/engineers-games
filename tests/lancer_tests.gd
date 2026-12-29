extends SceneTree
## Lance tous les tests de sim/ sans fenêtre. Code de sortie : 0 si tout passe, 1 sinon.
## Les tests sont indépendants : ils tournent en même temps, sur plusieurs cœurs.

const SUITES := [
	preload("res://tests/test_recipient.gd"),
	preload("res://tests/test_couvercle.gd"),
	preload("res://tests/test_eau.gd"),
]

var _tests: Array[Callable] = []
var _reussis: Array[String] = []
var _verrou := Mutex.new()


func _init() -> void:
	quit(1)  # Si une erreur de script interrompt la suite, on sort quand même en échec.
	for suite in SUITES:
		for methode in suite.new().get_method_list():
			if methode.name.begins_with("test_"):
				_tests.append(_lancer.bind(suite, methode.name))
	var groupe := WorkerThreadPool.add_group_task(func(i: int) -> void: _tests[i].call(), _tests.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(groupe)
	var nb_echecs := _tests.size() - _reussis.size()
	print("%d tests, %d échec(s)" % [_tests.size(), nb_echecs])
	quit(0 if _tests.size() > 0 and nb_echecs == 0 else 1)


func _lancer(suite: GDScript, nom: String) -> void:
	# Un test interrompu par une erreur de script ne renvoie pas true : c'est un échec.
	if suite.new().call(nom) != true:
		print("ECHEC  ", nom)
		return
	_verrou.lock()
	_reussis.append(nom)
	_verrou.unlock()
