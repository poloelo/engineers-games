extends CanvasLayer
## Menu : nouvelle partie, continuer, quitter. S'ouvre au lancement et avec Échap.

const Jeu := preload("res://monde/jeu.gd")

@export var jeu: Jeu

var nouvelle := Button.new()
var continuer := Button.new()
var quitter := Button.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color(0.03, 0.08, 0.16, 0.6)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 16)
	centre.add_child(colonne)
	for b: Array in [[continuer, "Continuer", _continuer], [nouvelle, "Nouvelle partie", _nouvelle], [quitter, "Quitter", _quitter]]:
		b[0].text = b[1]
		b[0].custom_minimum_size = Vector2(300.0, 56.0)
		b[0].add_theme_font_size_override("font_size", 26)
		b[0].pressed.connect(b[2])
		colonne.add_child(b[0])
	ouvrir()


func _input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE and not jeu.bleu.visible:
		if visible and jeu.en_cours:
			_fermer()
		elif not visible:
			jeu.sauvegarder()
			ouvrir()
		get_viewport().set_input_as_handled()
	elif visible and event.physical_keycode not in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_SPACE, KEY_F3]:
		get_viewport().set_input_as_handled()


func ouvrir() -> void:
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	nouvelle.text = "Nouvelle partie"
	continuer.visible = jeu.en_cours or jeu.partie_gardee()
	(continuer if continuer.visible else nouvelle).grab_focus()


func _fermer() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _continuer() -> void:
	if jeu.en_cours or jeu.charger():
		_fermer()
	else:
		continuer.hide()  # la sauvegarde est illisible


## Une partie existe déjà : un deuxième clic confirme.
func _nouvelle() -> void:
	if (jeu.en_cours or jeu.partie_gardee()) and nouvelle.text != "Effacer l'ancienne ?":
		nouvelle.text = "Effacer l'ancienne ?"
		return
	jeu.commencer({})
	_fermer()


func _quitter() -> void:
	jeu.sauvegarder()
	get_tree().quit()
