extends SceneTree
## Lance tous les tests de sim/ sans fenêtre. Code de sortie : 0 si tout passe, 1 sinon.

const TestRecipient := preload("res://tests/test_recipient.gd")


func _init() -> void:
	quit(1)  # Si une erreur de script interrompt la suite, on sort quand même en échec.
	var tests := TestRecipient.new()
	var nb_tests := 0
	var nb_echecs := 0
	for methode in tests.get_method_list():
		var nom: String = methode.name
		if not nom.begins_with("test_"):
			continue
		nb_tests += 1
		# Un test interrompu par une erreur de script ne renvoie pas true : c'est un échec.
		if tests.call(nom) != true:
			nb_echecs += 1
			print("ECHEC  ", nom)
	print("%d tests, %d échec(s)" % [nb_tests, nb_echecs])
	quit(0 if nb_tests > 0 and nb_echecs == 0 else 1)
