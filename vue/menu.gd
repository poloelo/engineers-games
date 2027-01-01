extends CanvasLayer
## Menu : nouvelle partie, continuer, quitter. S'ouvre au lancement et avec Échap.
## « Nouvelle partie » ouvre les réglages du monde : sa graine, et un curseur par caractère.

const Jeu := preload("res://monde/jeu.gd")
const Reglages := preload("res://monde/reglages.gd")

const NOMS := {"relief": "Relief", "densite": "Densité", "milieux": "Taille des biomes", "etrange": "Étrangeté", "hostile": "Danger"}

@export var jeu: Jeu

var nouvelle := Button.new()
var continuer := Button.new()
var quitter := Button.new()
var creer := Button.new()
var graine := LineEdit.new()
var curseurs: Dictionary[String, HSlider] = {}

var _accueil := VBoxContainer.new()
var _monde := VBoxContainer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color(0.03, 0.08, 0.16, 0.6)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	for colonne: VBoxContainer in [_accueil, _monde]:
		colonne.add_theme_constant_override("separation", 16)
		centre.add_child(colonne)
	for b: Array in [[continuer, "Continuer", _continuer], [nouvelle, "Nouvelle partie", _nouvelle], [quitter, "Quitter", _quitter]]:
		_accueil.add_child(_bouton(b[0], b[1], b[2]))
	_dessiner_monde()
	ouvrir()


func _bouton(b: Button, texte: String, quoi: Callable) -> Button:
	b.text = texte
	b.custom_minimum_size = Vector2(300.0, 56.0)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(quoi)
	return b


func _dessiner_monde() -> void:
	var ligne := HBoxContainer.new()
	graine.custom_minimum_size = Vector2(220.0, 48.0)
	graine.max_length = 9
	graine.add_theme_font_size_override("font_size", 24)
	ligne.add_child(graine)
	ligne.add_child(_bouton(Button.new(), "Au hasard", _tirer))
	_monde.add_child(ligne)
	for nom: String in NOMS:
		var texte := Label.new()
		texte.text = NOMS[nom]
		texte.add_theme_font_size_override("font_size", 20)
		_monde.add_child(texte)
		var c := HSlider.new()
		c.min_value = Reglages.CURSEURS[nom][0]
		c.max_value = Reglages.CURSEURS[nom][1]
		c.step = 0.05
		c.value = 1.0
		c.custom_minimum_size = Vector2(520.0, 28.0)
		_monde.add_child(c)
		curseurs[nom] = c
	_monde.add_child(_bouton(creer, "Créer ce monde", _creer))
	_monde.add_child(_bouton(Button.new(), "Retour", ouvrir))


func _tirer() -> void:
	graine.text = str(Reglages.au_hasard().graine)


## Un mot marche aussi comme graine.
func reglages() -> Reglages:
	var d := {"graine": int(graine.text) if graine.text.is_valid_int() else absi(hash(graine.text)) % 1000000}
	for nom in curseurs:
		d[nom] = curseurs[nom].value
	return Reglages.lire(d)


func _input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE and not jeu.bleu.visible and not (jeu.forge and jeu.forge.ouverte):
		if visible and jeu.en_cours:
			_fermer()
		elif not visible:
			jeu.sauvegarder()
			ouvrir()
		get_viewport().set_input_as_handled()
	elif visible and not graine.has_focus() and event.physical_keycode not in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_SPACE, KEY_F3]:
		get_viewport().set_input_as_handled()


func ouvrir() -> void:
	show()
	_accueil.show()
	_monde.hide()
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
	_tirer()
	_accueil.hide()
	_monde.show()
	creer.grab_focus()


func _creer() -> void:
	jeu.commencer({"monde": reglages().en_texte()})
	_fermer()


func _quitter() -> void:
	jeu.sauvegarder()
	get_tree().quit()
