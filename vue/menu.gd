extends CanvasLayer
## Le menu : continuer, nouvelle partie (le personnage, puis le monde), parties gardées, réglages.
## Lancé depuis Godot, il a aussi « Partie en dev » : un clic, avec les outils de dev et tout sous la main.
## S'ouvre au lancement et avec Échap.

const Jeu := preload("res://monde/jeu.gd")
const Parties := preload("res://monde/parties.gd")
const Preferences := preload("res://monde/preferences.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Aspect := preload("res://monde/aspect.gd")
const Habillage := preload("res://vue/habillage.gd")
const ReglagesMonde := preload("res://vue/reglages_monde.gd")
const ChoixPersonnage := preload("res://vue/choix_personnage.gd")

const LARGE := 400.0
const IMAGE := Vector2i(320, 180)
const SUPPRIMER := "Supprimer"

signal partie_dev  ## Une partie en dev commence : vue/panneau_dev.gd donne de quoi essayer.

@export var jeu: Jeu

var parties := Parties.new()
var continuer: Button
var nouvelle: Button
var en_dev: Button  ## Seulement là où le mode dev existe.
var suite: Button  ## Du personnage au monde, ou retour au jeu si on ne fait que se changer.
var creer: Button
var monde := ReglagesMonde.new()
var choix := ChoixPersonnage.new()

var _pages: Dictionary[String, Control] = {}
var _page := ""
var _racine := Control.new()
var _liste := VBoxContainer.new()
var _sous_titre: Label
var _bouton_parties: Button
var _bouton_perso: Button
var _nom_partie := LineEdit.new()
var _liste_lue: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Preferences.charger()
	_appliquer()
	if Preferences.valeurs.plein_ecran:
		_plein_ecran(true)
	add_child(_racine)
	Habillage.ajuster(self, _racine)
	_ajouter_fond()
	_page_accueil()
	_page_parties()
	_page_personnage()
	_page_monde()
	_page_reglages()
	_poser_le_fond()
	ouvrir()


## Derrière le menu, au lancement : le monde de la dernière partie, vu d'au-dessus de la plaine.
func _poser_le_fond() -> void:
	var liste := parties.lister()
	if liste:
		jeu.commencer({"monde": liste[0].monde})
		jeu.en_cours = false
	var vers_sommet := jeu.archipel().sommet.normalized()
	var ou := vers_sommet.rotated(0.5) * -130.0
	jeu.joueur.en_vol = true
	jeu.teleporter(ou.x, ou.y, maxf(jeu.sol_m(ou.x, ou.y), 0.0) + 42.0, -jeu.archipel().sommet_azimut())
	jeu.joueur.hausser(0.02)


# --- Les pages ---

## Sombre à gauche, sous les boutons. Le paysage reste visible à droite.
func _ajouter_fond() -> void:
	var degrade := Gradient.new()
	degrade.set_color(0, Color(0.01, 0.05, 0.11, 0.88))
	degrade.set_color(1, Color(0.01, 0.05, 0.11, 0.12))
	degrade.set_offset(0, 0.18)
	degrade.set_offset(1, 0.75)
	var image := GradientTexture2D.new()
	image.gradient = degrade
	var fond := TextureRect.new()
	fond.texture = image
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.add_child(fond)


func _ajouter_page(nom: String, contenu: Control) -> void:
	var marges := MarginContainer.new()
	for cote: String in ["left", "right", "top", "bottom"]:
		marges.add_theme_constant_override("margin_" + cote, 64)
	marges.set_anchors_preset(Control.PRESET_FULL_RECT)
	marges.add_child(contenu)
	marges.hide()
	_racine.add_child(marges)
	_pages[nom] = marges


func _colonne(nom: String, titre: String, large := LARGE) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.custom_minimum_size.x = large
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.add_child(Habillage.titre(titre))
	_ajouter_page(nom, c)
	return c


static func _ressort() -> Control:
	var r := Control.new()
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return r


func _page_accueil() -> void:
	var c := _colonne("accueil", ProjectSettings.get_setting("application/config/name"))
	(c.get_child(0) as Label).add_theme_font_size_override("font_size", 50)
	_sous_titre = Habillage.petit("")
	c.add_child(_sous_titre)
	c.add_child(_ressort())
	continuer = Habillage.bouton("Continuer", _continuer, 58.0)
	nouvelle = Habillage.bouton("Nouvelle partie", _nouvelle)
	_bouton_parties = Habillage.bouton("Parties", aller_a.bind("parties"))
	_bouton_perso = Habillage.bouton("Personnage", _changer_personnage)
	en_dev = Habillage.bouton("Partie en dev", _nouvelle_en_dev)
	en_dev.visible = ModeDev.permis
	for b: Button in [continuer, nouvelle, en_dev, _bouton_parties, _bouton_perso, Habillage.bouton("Réglages", aller_a.bind("reglages")), Habillage.bouton("Quitter", _quitter)]:
		c.add_child(b)
	c.add_child(_ressort())


func _page_parties() -> void:
	var c := _colonne("parties", "Parties", 760.0)
	var defile := ScrollContainer.new()
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(_liste)
	c.add_child(defile)
	c.add_child(_retour("accueil"))


func _page_personnage() -> void:
	_ajouter_page("personnage", choix)
	choix.reglages.add_child(_ressort())
	suite = Habillage.bouton("Suite", _apres_personnage, 58.0)
	choix.reglages.add_child(suite)
	choix.reglages.add_child(_retour("accueil"))


func _page_monde() -> void:
	var c := _colonne("monde", "Le monde", 520.0)
	_nom_partie.max_length = 32
	_nom_partie.custom_minimum_size.y = 40.0
	c.add_child(Habillage.ligne("Nom", _nom_partie))
	monde.add_theme_constant_override("separation", 16)
	# La liste défile : « Créer » reste toujours à l'écran.
	var defile := ScrollContainer.new()
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	monde.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(monde)
	c.add_child(defile)
	creer = Habillage.bouton("Créer", _creer, 58.0)
	c.add_child(creer)
	c.add_child(_retour("personnage"))


func _page_reglages() -> void:
	var c := _colonne("reglages", "Réglages", 520.0)
	for r: Array in [["souris", "Vitesse de la souris", 0.05], ["champ", "Champ de vision", 1.0], ["volume", "Volume", 0.05]]:
		var b: Array = Preferences.BORNES[r[0]]
		var curseur := Habillage.curseur(b[0], b[1], Preferences.valeurs[r[0]], r[2])
		curseur.value_changed.connect(func(v: float) -> void:
			Preferences.valeurs[r[0]] = v
			_appliquer())
		c.add_child(Habillage.ligne(r[1], curseur, 190.0))
	var plein := CheckButton.new()
	plein.text = "Plein écran"
	plein.button_pressed = Preferences.valeurs.plein_ecran
	plein.toggled.connect(func(oui: bool) -> void:
		Preferences.valeurs.plein_ecran = oui
		_plein_ecran(oui))
	c.add_child(plein)
	c.add_child(_ressort())
	c.add_child(_retour("accueil"))


func _retour(vers: String) -> Button:
	return Habillage.bouton("Retour", aller_a.bind(vers))


func aller_a(page: String) -> void:
	if _page == "reglages":
		Preferences.garder()
	_page = page
	for nom in _pages:
		_pages[nom].visible = nom == page
	match page:
		"accueil": _remplir_accueil()
		"parties": _remplir_parties()
		"monde": creer.grab_focus()


func _remplir_accueil() -> void:
	_liste_lue = parties.lister()
	continuer.visible = jeu.en_cours or not _liste_lue.is_empty()
	continuer.text = "Reprendre" if jeu.en_cours else "Continuer"
	_bouton_parties.visible = not _liste_lue.is_empty()
	_bouton_perso.visible = jeu.en_cours
	_sous_titre.text = ""
	if jeu.en_cours:
		_sous_titre.text = _phrase(jeu.nom, jeu.personnage.nom, jeu.duree_s, jeu.dev)
	elif not _liste_lue.is_empty():
		_sous_titre.text = _phrase(_liste_lue[0].nom, _liste_lue[0].personnage, _liste_lue[0].duree_s, _liste_lue[0].dev)
	(continuer if continuer.visible else nouvelle).grab_focus()


static func _phrase(partie: String, personnage: String, duree_s: float, dev := false) -> String:
	var morceaux := [partie if partie else "Partie", "dev" if dev and ModeDev.permis else "", personnage, "%d h %02d" % [int(duree_s) / 3600, int(duree_s) / 60 % 60]]
	return "  ·  ".join(morceaux.filter(func(m: String) -> bool: return not m.is_empty()))


func _remplir_parties() -> void:
	for n in _liste.get_children():
		n.queue_free()
	_liste_lue = parties.lister()
	for p in _liste_lue:
		_liste.add_child(_carte(p))
	if _liste_lue.is_empty():
		aller_a("accueil")


func _carte(p: Dictionary) -> Control:
	var h := HBoxContainer.new()
	var b := Habillage.bouton("", _charger.bind(p.fichier), 116.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", Habillage.boite(Color(Habillage.FOND, 0.8), Habillage.FIN))
	h.add_child(b)
	var dedans := HBoxContainer.new()
	dedans.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dedans.add_theme_constant_override("separation", 18)
	b.add_child(dedans)
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2(178.0, 100.0)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if FileAccess.file_exists(p.image):
		var lue := Image.load_from_file(p.image)
		if lue:
			image.texture = ImageTexture.create_from_image(lue)
	dedans.add_child(image)
	var textes := VBoxContainer.new()
	textes.alignment = BoxContainer.ALIGNMENT_CENTER
	textes.add_theme_constant_override("separation", 3)
	textes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textes.add_child(Habillage.titre(p.nom if p.nom else "Partie", 22))
	textes.add_child(Habillage.petit(_phrase(p.personnage if p.personnage else "Sans nom", "", p.duree_s, p.dev)))
	var local := int(p.date_s) + int(Time.get_time_zone_from_system().bias) * 60
	var d := Time.get_datetime_dict_from_unix_time(local)
	textes.add_child(Habillage.petit("%02d/%02d/%d à %02d:%02d  ·  graine %d" % [d.day, d.month, d.year, d.hour, d.minute, p.graine]))
	dedans.add_child(textes)
	# Deux clics pour supprimer. La partie ouverte reste.
	if not (jeu.en_cours and p.fichier == jeu.fichier):
		var supprimer := Button.new()
		supprimer.text = SUPPRIMER
		supprimer.custom_minimum_size.x = 130.0
		supprimer.add_theme_stylebox_override("normal", Habillage.boite(Color(Habillage.FOND, 0.8), Habillage.FIN))
		supprimer.pressed.connect(func() -> void:
			if supprimer.text == SUPPRIMER:
				supprimer.text = "Sûr ?"
				return
			parties.jeter(p.fichier)
			_remplir_parties())
		supprimer.mouse_exited.connect(func() -> void: supprimer.text = SUPPRIMER)
		h.add_child(supprimer)
	return h


# --- Ouvrir et fermer ---

func _input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE and not jeu.bleu.visible and not (jeu.forge and jeu.forge.occupee()):
		if visible and _page != "accueil":
			aller_a("accueil")
		elif visible and jeu.en_cours:
			_fermer()
		elif not visible:
			_photographier()
			jeu.sauvegarder()
			ouvrir()
		get_viewport().set_input_as_handled()
	elif visible and get_viewport().gui_get_focus_owner() is not LineEdit \
			and event.physical_keycode not in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_F3]:
		get_viewport().set_input_as_handled()


func ouvrir() -> void:
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	aller_a("accueil")


func _fermer() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## La dernière image de la partie, pour la reconnaître dans la liste.
func _photographier() -> void:
	if DisplayServer.get_name() == "headless" or not jeu.en_cours or jeu.fichier.is_empty():
		return
	var image := get_viewport().get_texture().get_image()
	if not image:
		return
	var t := image.get_size()
	var large := mini(t.x, t.y * IMAGE.x / IMAGE.y)
	var haut := large * IMAGE.y / IMAGE.x
	image = image.get_region(Rect2i((t.x - large) / 2, (t.y - haut) / 2, large, haut))
	image.resize(IMAGE.x, IMAGE.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(Parties.image(jeu.fichier))


func _continuer() -> void:
	if jeu.en_cours:
		_fermer()
	elif not _liste_lue.is_empty():
		_charger(_liste_lue[0].fichier)


func _charger(fichier: String) -> void:
	if not (jeu.en_cours and fichier == jeu.fichier):
		await _patienter()
		jeu.fichier = fichier
		if not jeu.charger():
			_remplir_parties()  # illisible
			return
	_fermer()


## Créer un monde fige l'image quelques secondes : on le dit avant. Sans fenêtre, rien à attendre.
func _patienter() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var voile := ColorRect.new()
	voile.color = Color(0.05, 0.08, 0.12, 0.85)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	var texte := Habillage.titre("Chargement du monde…")
	texte.set_anchors_preset(Control.PRESET_FULL_RECT)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	voile.add_child(texte)
	_racine.add_child(voile)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	voile.queue_free()


# --- Nouvelle partie ---

func _nouvelle() -> void:
	choix.montrer(Preferences.personnage if Preferences.personnage else Aspect.au_hasard())
	suite.text = "Suite"
	monde.tirer()
	_nom_partie.text = "Partie %d" % (_liste_lue.size() + 1)
	aller_a("personnage")


## Sans rien demander : le dernier personnage, un monde au hasard. F1 change le reste.
func _nouvelle_en_dev() -> void:
	choix.montrer(Preferences.personnage if Preferences.personnage else Aspect.au_hasard())
	monde.tirer()
	await _commencer("Dev %d" % (_liste_lue.size() + 1), true)
	partie_dev.emit()


func _changer_personnage() -> void:
	choix.montrer(jeu.personnage)
	suite.text = "Garder"
	aller_a("personnage")


func _apres_personnage() -> void:
	Preferences.personnage = Aspect.lire(choix.aspect)
	Preferences.garder()
	if suite.text == "Suite":
		aller_a("monde")
	else:
		jeu.habiller(choix.aspect)
		jeu.sauvegarder()
		aller_a("accueil")


func _creer() -> void:
	await _commencer(_nom_partie.text.strip_edges(), false)


func _commencer(nom: String, dev: bool) -> void:
	await _patienter()
	if jeu.en_cours:
		jeu.sauvegarder()
	jeu.fichier = parties.nouveau_fichier()
	jeu.commencer({"nom": nom, "dev": dev, "personnage": Aspect.lire(choix.aspect), "monde": monde.lire().en_texte()})
	jeu.sauvegarder()
	_fermer()


# --- Réglages ---

func _appliquer() -> void:
	(jeu.joueur.get_node("Camera") as Camera3D).fov = Preferences.valeurs.champ
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Preferences.valeurs.volume, 1e-4)))


static func _plein_ecran(oui: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if oui else DisplayServer.WINDOW_MODE_WINDOWED)


func _quitter() -> void:
	Preferences.garder()
	jeu.sauvegarder()
	get_tree().quit()
