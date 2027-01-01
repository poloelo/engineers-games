extends RefCounted
## L'allure des menus : le papier bleu et le trait clair du monde bleu, avec une seule couleur chaude.

const FOND := Color(0.035, 0.105, 0.20, 0.94)
const CREUX := Color(0.015, 0.055, 0.115, 0.85)
const TRAIT := Color(0.93, 0.97, 1.0)
const FIN := Color(0.93, 0.97, 1.0, 0.28)
const PALE := Color(0.72, 0.82, 0.92)
const CHAUD := Color(1.0, 0.66, 0.30)
const HAUTEUR_PX := 900.0  # hauteur d'écran pour laquelle les tailles sont écrites

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	# Des lettres nettes à toutes les tailles d'écran.
	var police: FontFile = ThemeDB.fallback_font.duplicate()
	police.multichannel_signed_distance_field = true
	police.msdf_size = 64
	police.msdf_pixel_range = 12
	t.default_font = police
	t.default_font_size = 19
	t.set_color("font_color", "Label", TRAIT)
	for classe: String in ["Button", "CheckButton", "CheckBox"]:
		t.set_color("font_color", classe, TRAIT)
		t.set_color("font_hover_color", classe, Color.WHITE)
		t.set_color("font_focus_color", classe, Color.WHITE)
		t.set_color("font_pressed_color", classe, CHAUD)
		t.set_color("font_hover_pressed_color", classe, CHAUD)
		t.set_color("font_disabled_color", classe, FIN)
	t.set_stylebox("normal", "Button", boite(Color(TRAIT, 0.05), FIN))
	t.set_stylebox("hover", "Button", boite(Color(TRAIT, 0.16), TRAIT))
	t.set_stylebox("pressed", "Button", boite(Color(CHAUD, 0.16), CHAUD))
	t.set_stylebox("hover_pressed", "Button", boite(Color(CHAUD, 0.24), CHAUD))
	t.set_stylebox("disabled", "Button", boite(Color(TRAIT, 0.02), Color(TRAIT, 0.12)))
	t.set_stylebox("focus", "Button", boite(Color.TRANSPARENT, CHAUD))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(etat, "CheckButton", StyleBoxEmpty.new())
	for classe: String in ["CheckButton"]:
		for suffixe: String in ["", "_disabled"]:
			t.set_icon("checked" + suffixe, classe, _bascule(true))
			t.set_icon("unchecked" + suffixe, classe, _bascule(false))
	t.set_stylebox("normal", "LineEdit", boite(CREUX, FIN))
	t.set_stylebox("focus", "LineEdit", boite(CREUX, CHAUD))
	t.set_color("font_color", "LineEdit", TRAIT)
	t.set_color("caret_color", "LineEdit", CHAUD)
	t.set_stylebox("slider", "HSlider", _rail(FIN))
	t.set_stylebox("grabber_area", "HSlider", _rail(PALE))
	t.set_stylebox("grabber_area_highlight", "HSlider", _rail(CHAUD))
	t.set_icon("grabber", "HSlider", _rond(TRAIT))
	t.set_icon("grabber_highlight", "HSlider", _rond(CHAUD))
	t.set_stylebox("panel", "PanelContainer", panneau())
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	t.set_stylebox("grabber", "VScrollBar", _rail(FIN, 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", _rail(PALE, 3))
	t.set_stylebox("grabber_pressed", "VScrollBar", _rail(CHAUD, 3))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t


static func boite(fond: Color, bord: Color, marge := 12.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fond
	b.border_color = bord
	b.set_border_width_all(1)
	b.set_corner_radius_all(2)
	b.content_margin_left = marge
	b.content_margin_right = marge
	b.content_margin_top = 6.0
	b.content_margin_bottom = 6.0
	return b


static func panneau(marge := 22.0) -> StyleBoxFlat:
	var b := boite(FOND, FIN)
	b.set_content_margin_all(marge)
	return b


static func _rail(couleur: Color, demi := 2) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = couleur
	b.set_corner_radius_all(demi)
	b.content_margin_top = demi
	b.content_margin_bottom = demi
	b.content_margin_left = demi
	b.content_margin_right = demi
	return b


static func _rond(couleur: Color) -> Texture2D:
	var n := 18
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for x in n:
		for y in n:
			var r := Vector2(x + 0.5 - 0.5 * n, y + 0.5 - 0.5 * n).length()
			image.set_pixel(x, y, Color(couleur, clampf(0.5 * n - 1.0 - r + 0.5, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _bascule(oui: bool) -> Texture2D:
	var image := Image.create(44, 22, false, Image.FORMAT_RGBA8)
	var couleur := CHAUD if oui else PALE
	for x in 44:
		for y in 22:
			var p := Vector2(x + 0.5, y + 0.5)
			var bord := p.distance_to(Vector2(clampf(p.x, 11.0, 33.0), 11.0))
			var a := clampf(1.2 - absf(bord - 9.5), 0.0, 1.0)  # le contour
			a = maxf(a, clampf(6.5 - p.distance_to(Vector2(33.0 if oui else 11.0, 11.0)), 0.0, 1.0))  # le bouton
			image.set_pixel(x, y, Color(couleur, a))
	return ImageTexture.create_from_image(image)


## Le même dessin sur tous les écrans : tout grandit avec la hauteur de la fenêtre.
static func ajuster(calque: CanvasLayer, racine: Control) -> void:
	var regler := func() -> void:
		var taille := calque.get_viewport().get_visible_rect().size
		var echelle := maxf(0.5, minf(taille.y / HAUTEUR_PX, taille.x / 1200.0))
		calque.scale = Vector2.ONE * echelle
		racine.size = taille / echelle
	racine.theme = theme()
	calque.get_viewport().size_changed.connect(regler)
	regler.call()


static func titre(texte: String, taille := 30) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", taille)
	return l


static func petit(texte: String) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", PALE)
	return l


static func bouton(texte: String, quoi: Callable, haut := 46.0) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size.y = haut
	b.pressed.connect(quoi)
	return b


static func curseur(mini: float, maxi: float, valeur: float, pas := 0.05) -> HSlider:
	var c := HSlider.new()
	c.min_value = mini
	c.max_value = maxi
	c.step = pas
	c.value = valeur
	c.custom_minimum_size = Vector2(160.0, 24.0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Un nom à gauche, un réglage à droite.
static func ligne(texte: String, reglage: Control, large := 150.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := petit(texte)
	l.custom_minimum_size.x = large
	h.add_child(l)
	reglage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(reglage)
	return h
