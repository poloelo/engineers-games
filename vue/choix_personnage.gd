extends HBoxContainer
## Le choix du personnage : les réglages à gauche, le personnage en grand à droite. On le tourne à la souris.

signal change(aspect: Dictionary)

const Aspect := preload("res://monde/aspect.gd")
const Habillage := preload("res://vue/habillage.gd")
const Personnage := preload("res://vue/personnage.gd")

const COULEURS := {"peau": "Peau", "poil": "Cheveux", "veste": "Veste", "pantalon": "Pantalon"}
const FORMES := {"cheveux": ["Coiffure", ["Sans", "Rasés", "Courts", "Longs", "Attachés", "Bouclés"]],
		"barbe": ["Barbe", ["Sans", "Courte", "Longue"]],
		"tete": ["Sur la tête", ["Rien", "Lunettes", "Casquette", "Chapeau", "Bonnet"]]}

var aspect := {}
var nom := LineEdit.new()
var reglages := VBoxContainer.new()  ## Le menu y ajoute ses boutons, dessous.

var _corps := Personnage.new()
var _formes: Dictionary[String, Label] = {}
var _pastilles: Dictionary[String, Array] = {}
var _carrure: HSlider
var _tire := false


func _init() -> void:
	add_theme_constant_override("separation", 30)
	reglages.custom_minimum_size.x = 430.0
	reglages.add_theme_constant_override("separation", 14)
	add_child(reglages)
	nom.max_length = Aspect.NOM_MAX
	nom.custom_minimum_size.y = 40.0
	nom.text_changed.connect(func(t: String) -> void: aspect.nom = t)
	reglages.add_child(Habillage.ligne("Nom", nom, 120.0))
	_couleurs("peau")
	_choix("cheveux")
	_couleurs("poil")
	_choix("barbe")
	_choix("tete")
	_carrure = Habillage.curseur(0.0, 1.0, 0.5)
	_carrure.value_changed.connect(func(v: float) -> void: _changer("carrure", v))
	reglages.add_child(Habillage.ligne("Carrure", _carrure, 120.0))
	_couleurs("veste")
	_couleurs("pantalon")
	reglages.add_child(Habillage.bouton("Au hasard", func() -> void: montrer(Aspect.au_hasard()), 40.0))
	add_child(_scene())


func montrer(nouveau: Dictionary) -> void:
	aspect = Aspect.lire(nouveau)
	nom.text = aspect.nom
	_carrure.set_value_no_signal(aspect.carrure)
	_rafraichir()


func _changer(quoi: String, valeur: Variant) -> void:
	aspect[quoi] = valeur
	_rafraichir()


func _rafraichir() -> void:
	_corps.habiller(aspect)
	for quoi in _formes:
		_formes[quoi].text = FORMES[quoi][1][aspect[quoi]]
	for quoi in _pastilles:
		for i in _pastilles[quoi].size():
			_pastilles[quoi][i].set_pressed_no_signal(i == aspect[quoi])
	change.emit(aspect)


func _choix(quoi: String) -> void:
	var h := HBoxContainer.new()
	var nb: int = Aspect.FORMES[quoi].size()
	var valeur := Label.new()
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valeur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_formes[quoi] = valeur
	for sens: int in [-1, 1]:
		var b := Habillage.bouton("<" if sens < 0 else ">", func() -> void: _changer(quoi, posmod(aspect[quoi] + sens, nb)), 36.0)
		b.custom_minimum_size.x = 44.0
		h.add_child(b)
		if sens < 0:
			h.add_child(valeur)
	reglages.add_child(Habillage.ligne(FORMES[quoi][0], h, 120.0))


func _couleurs(quoi: String) -> void:
	var h := HBoxContainer.new()
	var liste := []
	for i in Aspect.COULEURS[quoi].size():
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(40.0, 32.0)
		var c := Color(Aspect.COULEURS[quoi][i])
		for etat: Array in [["normal", Color.TRANSPARENT], ["hover", Habillage.PALE], ["pressed", Habillage.CHAUD], ["hover_pressed", Habillage.CHAUD], ["focus", Color.TRANSPARENT]]:
			var s := Habillage.boite(c if etat[0] != "focus" else Color.TRANSPARENT, etat[1])
			s.set_border_width_all(3)
			b.add_theme_stylebox_override(etat[0], s)
		b.pressed.connect(func() -> void: _changer(quoi, i))
		h.add_child(b)
		liste.append(b)
	_pastilles[quoi] = liste
	reglages.add_child(Habillage.ligne(COULEURS[quoi], h, 120.0))


## Une petite scène à part, avec sa propre lumière.
func _scene() -> Control:
	var cadre := SubViewportContainer.new()
	cadre.stretch = true
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cadre.gui_input.connect(_tourner)
	var vue := SubViewport.new()
	vue.own_world_3d = true
	vue.transparent_bg = true
	vue.msaa_3d = Viewport.MSAA_4X
	cadre.add_child(vue)
	var ambiance := WorldEnvironment.new()
	ambiance.environment = Environment.new()
	ambiance.environment.background_mode = Environment.BG_COLOR
	ambiance.environment.background_color = Color.TRANSPARENT
	ambiance.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiance.environment.ambient_light_color = Color(0.62, 0.70, 0.88)
	ambiance.environment.ambient_light_energy = 0.7
	vue.add_child(ambiance)
	var soleil := DirectionalLight3D.new()
	soleil.light_color = Color(1.0, 0.95, 0.84)
	soleil.light_energy = 1.05
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 6.0
	soleil.rotation = Vector3(-0.6, -0.65, 0.0)
	vue.add_child(soleil)
	var camera := Camera3D.new()
	camera.fov = 26.0
	camera.position = Vector3(0.0, 0.96, 4.7)
	vue.add_child(camera)
	_corps.rotation.y = PI - 0.35
	vue.add_child(_corps)
	return cadre


func _tourner(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_tire = event.pressed
	elif event is InputEventMouseMotion and _tire:
		_corps.rotate_y(event.relative.x * 0.01)
