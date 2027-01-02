extends Control
## La barre du haut du monde bleu : les boutons, et une ligne qui dit quoi faire ou ce qui manque.
## Le panneau des modèles s'ouvre dessous.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Dessin := preload("res://vue/dessin.gd")
const Pieces := preload("res://sim/pieces.gd")
const Textes := preload("res://vue/textes_bleu.gd")
const Demonstration := preload("res://vue/demonstration.gd")
const Banc := preload("res://vue/panneau_banc.gd")

const HAUTEUR_REF_PX := 800.0
const ECHELLE_MAX := 1.5  # plus grand, la barre déborderait de sa place
const IMAGE_PX := Vector2(325.0, 290.0)

@export var bleu: MondeBleu

var boutons := {}  ## nom -> Button

var _fond := PanelContainer.new()
var _message := Label.new()
var _quitter := Button.new()
var _modeles := PanelContainer.new()
var _liste := VBoxContainer.new()
var _defile := ScrollContainer.new()  # la liste est plus longue qu'un petit écran
var _image := Control.new()
var _demonstration := Demonstration.new()
var _banc := Banc.new()
var _theme := Theme.new()
var _echelle := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _theme
	_styles()
	var ligne := HBoxContainer.new()
	for b: Array in [
		["annuler", "Annuler", bleu.annuler], ["refaire", "Refaire", bleu.refaire],
		["pause", "Pause", bleu.pause], ["ralenti", "Ralenti", bleu.au_ralenti], ["zero", "Remettre à zéro", bleu.remettre_a_zero],
		["volume", "En 3D", bleu.changer_de_vue], ["copier", "Copier", bleu.copier], ["effacer", "Tout effacer", bleu.effacer],
		["modeles", "Modèles", _ouvrir_modeles], ["banc", "Banc d'essai", _ouvrir_banc], ["sortir", "Sortir", bleu.basculer],
	]:
		boutons[b[0]] = _bouton(Button.new(), b[1], b[2])
		ligne.add_child(boutons[b[0]])
	for nom: String in ["pause", "ralenti", "volume", "modeles", "banc"]:
		boutons[nom].toggle_mode = true
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.clip_text = true
	_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var dessous := HBoxContainer.new()
	dessous.add_child(_message)
	dessous.add_child(_bouton(_quitter, "Quitter le modèle", bleu.quitter_calque))
	var colonne := VBoxContainer.new()
	colonne.add_child(ligne)
	colonne.add_child(dessous)
	_fond.add_child(colonne)
	add_child(_fond)
	_batir_modeles()
	add_child(_modeles)
	_modeles.hide()
	_banc.bleu = bleu
	_banc.add_theme_stylebox_override("panel", _modeles.get_theme_stylebox("panel"))
	add_child(_banc)
	_banc.hide()


func _bouton(b: Button, texte: String, quoi: Callable) -> Button:
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(quoi)
	return b


func _styles() -> void:
	for etat: Array in [["normal", 0.07, 0.35], ["hover", 0.2, 1.0], ["pressed", 0.35, 1.0], ["hover_pressed", 0.4, 1.0], ["disabled", 0.0, 0.12]]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Dessin.TRAIT, etat[1])
		s.border_color = Color(Dessin.TRAIT, etat[2])
		s.set_border_width_all(1)
		s.content_margin_left = 9.0
		s.content_margin_right = 9.0
		s.content_margin_top = 3.0
		s.content_margin_bottom = 3.0
		_theme.set_stylebox(etat[0], "Button", s)
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_theme.set_color(nom, "Button", Dessin.TRAIT)
	_theme.set_color("font_disabled_color", "Button", Color(Dessin.TRAIT, 0.3))
	var papier := StyleBoxFlat.new()
	papier.bg_color = Color(Dessin.FOND.darkened(0.35), 0.97)
	papier.border_color = Dessin.TRAIT
	papier.border_width_bottom = 2
	papier.set_content_margin_all(6.0)
	_theme.set_stylebox("panel", "PanelContainer", papier)


func _batir_modeles() -> void:
	var cadre := _theme.get_stylebox("panel", "PanelContainer").duplicate() as StyleBoxFlat
	cadre.set_border_width_all(2)
	cadre.set_content_margin_all(10.0)
	_modeles.add_theme_stylebox_override("panel", cadre)
	var survol := StyleBoxFlat.new()
	survol.bg_color = Color(Dessin.TRAIT, 0.12)
	survol.set_content_margin_all(5.0)
	var cote := HBoxContainer.new()
	cote.add_theme_constant_override("separation", 16)
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defile.add_child(_liste)
	cote.add_child(_defile)
	for nom: String in MondeBleu.MODELES:
		var ligne := PanelContainer.new()
		ligne.add_theme_stylebox_override("panel", survol)
		var boite := HBoxContainer.new()
		var textes := VBoxContainer.new()
		textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var titre := Label.new()
		titre.text = Textes.MODELES[nom][0]
		var quoi := Label.new()
		quoi.text = Textes.MODELES[nom][1]
		quoi.theme_type_variation = "Pale"
		textes.add_child(titre)
		textes.add_child(quoi)
		boite.add_child(textes)
		boutons["calquer " + nom] = _bouton(Button.new(), "Calquer", _choisir.bind(bleu.calquer, nom))
		boutons["poser " + nom] = _bouton(Button.new(), "Poser tout fait", _choisir.bind(bleu.poser_modele, nom))
		for b: String in ["calquer ", "poser "]:
			boutons[b + nom].size_flags_vertical = Control.SIZE_SHRINK_CENTER
			boite.add_child(boutons[b + nom])
		ligne.add_child(boite)
		ligne.set_meta("nom", nom)
		_liste.add_child(ligne)
	_theme.set_type_variation("Pale", "Label")
	_theme.set_color("font_color", "Pale", Color(Dessin.TRAIT, 0.65))
	_image.clip_contents = true
	_image.add_child(_demonstration)
	cote.add_child(_image)
	_modeles.add_child(cote)


func _ouvrir_modeles() -> void:
	_modeles.visible = boutons.modeles.button_pressed
	if _modeles.visible:
		_fermer_banc()


func _ouvrir_banc() -> void:
	if not boutons.banc.button_pressed:
		_fermer_banc()
		return
	_fermer_modeles()
	_banc.show()


func _fermer_banc() -> void:
	_banc.fermer()
	boutons.banc.button_pressed = false


func _choisir(quoi: Callable, nom: String) -> void:
	quoi.call(nom)
	_fermer_modeles()


func _fermer_modeles() -> void:
	_modeles.hide()
	boutons.modeles.button_pressed = false
	_demonstration.montrer("")


func _process(delta: float) -> void:
	if not bleu.visible:
		_fermer_modeles()
		if _banc.visible:
			_fermer_banc()
		return
	_mettre_a_l_echelle()
	var gauche := bleu.largeur_bande_px()
	_fond.position = Vector2(gauche, 0.0)
	_fond.size = Vector2(size.x - gauche, MondeBleu.BARRE_PX)
	boutons.annuler.disabled = not bleu.peut_annuler()
	boutons.refaire.disabled = not bleu.peut_refaire()
	boutons.copier.disabled = bleu.choisis.is_empty()
	boutons.effacer.disabled = bleu.plan.pieces.is_empty()
	boutons.pause.set_pressed_no_signal(bleu.rythme == 0.0)
	boutons.ralenti.set_pressed_no_signal(bleu.rythme > 0.0 and bleu.rythme < 1.0)
	boutons.volume.set_pressed_no_signal(bleu.en_volume)
	_quitter.visible = bleu.calque != null
	var dit := _dire()
	_message.text = dit[0]
	_message.add_theme_color_override("font_color", dit[1])
	# Pendant qu'on tient une pièce, la barre laisse passer la souris.
	var souris := get_viewport().get_mouse_position()
	var libre := bleu.geste == MondeBleu.Geste.RIEN
	_fond.propagate_call("set", ["mouse_filter", Control.MOUSE_FILTER_PASS if libre else Control.MOUSE_FILTER_IGNORE])
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP if libre else Control.MOUSE_FILTER_IGNORE
	_banc.propagate_call("set", ["mouse_filter", Control.MOUSE_FILTER_PASS if libre else Control.MOUSE_FILTER_IGNORE])
	_banc.mouse_filter = _fond.mouse_filter
	if libre and [_fond, _modeles, _banc].any(func(c: Control) -> bool: return c.visible and c.get_rect().has_point(souris)):
		bleu.souris_px = souris
	if _banc.visible:
		_banc.suivre(delta, _echelle)
		_banc.position = Vector2(size.x - _banc.size.x - 12.0, MondeBleu.BARRE_PX + 8.0)
	if _modeles.visible:
		_modeles.position = Vector2(gauche + 12.0, MondeBleu.BARRE_PX + 8.0)
		var haut := _liste.get_combined_minimum_size()
		_defile.custom_minimum_size = Vector2(haut.x + 12.0, minf(haut.y, size.y - _modeles.position.y - 32.0))
		_modeles.reset_size()
		_demonstration.placer(Rect2(Vector2.ZERO, _image.size))
		var vu: String = _demonstration._type if _demonstration._type else MondeBleu.MODELES[0]
		for ligne: Control in _liste.get_children():
			if _defile.get_global_rect().has_point(souris) and ligne.get_global_rect().has_point(souris):
				vu = ligne.get_meta("nom")
			ligne.self_modulate = Color.WHITE if ligne.get_meta("nom") == vu else Color(1.0, 1.0, 1.0, 0.0)
		_demonstration.montrer(vu)


## La ligne du haut : [texte, couleur]. Le plus pressé d'abord.
func _dire() -> Array:
	var plan := bleu.plan
	if bleu.refus and plan.pieces.has(bleu.refus.de) and (bleu.refus.vers == "" or plan.pieces.has(bleu.refus.vers)):
		var vers: String = plan.pieces[bleu.refus.vers].type if bleu.refus.vers else ""
		return [Textes.refus(plan.pieces[bleu.refus.de].type, bleu.refus.port, vers), Dessin.MAL]
	if bleu.geste == MondeBleu.Geste.RELIER:
		return [Textes.RELIER, Dessin.TRAIT]
	if bleu.en_volume and bleu.geste in [MondeBleu.Geste.POSER, MondeBleu.Geste.DEPLACER]:
		return [Textes.PROFONDEUR, Dessin.TRAIT]
	if bleu.calque and bleu.suite:
		return ["Étape %d sur %d : %s" % [bleu.calque_etape + 1, bleu.calque_total, _etape()], Dessin.MOUVEMENT]
	if bleu.rythme == 0.0:
		return [Textes.EN_PAUSE, Dessin.TRAIT]
	if plan.pieces.is_empty():
		return [Textes.VIDE, Dessin.TRAIT]
	for c in bleu.constats:
		if c.grave and plan.pieces.has(c.id):
			return ["%s : %s" % [Textes.PIECES[plan.pieces[c.id].type].court, Textes.CONSTATS[c.code]], Dessin.MAL]
	if bleu.elan:
		return [Textes.ELAN, Dessin.MOUVEMENT]
	for c in bleu.constats:
		# Un frein serré, un robinet fermé : rien ne cloche, mais la machine attend un clic.
		if plan.pieces.has(c.id) and Pieces.COMMANDES.has(plan.pieces[c.id].type):
			return ["%s : %s" % [Textes.PIECES[plan.pieces[c.id].type].court, Textes.CONSTATS[c.code]], Dessin.MOUVEMENT]
	return [Textes.CALQUE_FINI if bleu.calque_fini() else "", Dessin.TRAIT]


func _etape() -> String:
	if bleu.suite.has("piece"):
		return "prends « %s » à gauche et pose-le sur le dessin qui bat." % Textes.PIECES[bleu.calque.pieces[bleu.suite.piece].type].court
	var de: String = bleu.plan.pieces[bleu.suite.de].type
	var vers: String = bleu.plan.pieces[bleu.suite.vers].type
	return "tire du rond jaune « %s » (%s) jusqu'à « %s » (%s)." % [
			Textes.attache(de, bleu.suite.port_de), Textes.PIECES[de].court, Textes.attache(vers, bleu.suite.port_vers), Textes.PIECES[vers].court]


func _mettre_a_l_echelle() -> void:
	var echelle := clampf(size.y / HAUTEUR_REF_PX, 0.9, ECHELLE_MAX)
	if is_equal_approx(echelle, _echelle):
		return
	_echelle = echelle
	_theme.default_font_size = roundi(14.0 * echelle)
	_theme.set_font_size("font_size", "Pale", roundi(12.0 * echelle))
	_image.custom_minimum_size = IMAGE_PX * echelle
