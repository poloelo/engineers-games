extends CanvasLayer
## La pièce relevée, dessinée sur un plan : sa coupe, et sa tôle déroulée où le clair est épais.
## Le joueur lui donne un nom, puis elle part dans le monde bleu. Échap : il la reprend en main.

const Dessin := preload("res://vue/dessin.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Etagere := preload("res://sim/etagere.gd")
const TAILLE := Vector2(620.0, 470.0)
const PLEIN_M := 0.0025  # épaisseur dessinée en blanc presque plein
const LONG_NOM := 18

var forge: Node3D  ## La forge ou la cage : ce qui relève la pièce.
var nom := LineEdit.new()

var _feuille := Control.new()
var _vue := Coupe.new()


func _init(de: Node3D) -> void:
	forge = de


func _ready() -> void:
	layer = 3
	visible = false
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_feuille.custom_minimum_size = TAILLE
	centre.add_child(_feuille)
	_feuille.draw.connect(_papier)
	_feuille.add_child(_vue)
	nom.max_length = LONG_NOM
	nom.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.position = Vector2(110.0, TAILLE.y - 74.0)
	nom.size = Vector2(TAILLE.x - 220.0, 48.0)
	nom.add_theme_font_size_override("font_size", 26)
	nom.add_theme_color_override("font_color", Dessin.TRAIT)
	nom.add_theme_color_override("caret_color", Dessin.TRAIT)
	for etat in ["normal", "focus"]:
		var ligne := StyleBoxFlat.new()
		ligne.bg_color = Color(0, 0, 0, 0)
		ligne.border_color = Dessin.TRAIT
		ligne.border_width_bottom = 2
		nom.add_theme_stylebox_override(etat, ligne)
	_feuille.add_child(nom)
	nom.text_submitted.connect(func(_t: String) -> void: _valider())
	forge.relevee.connect(_montrer)
	forge.sortie.connect(hide)


func _montrer(piece: PieceForgee) -> void:
	_vue.montrer(piece)
	nom.text = ""
	nom.placeholder_text = "Pièce %d" % (Etagere.ids().size() + 1)
	show()
	_feuille.queue_redraw()
	nom.grab_focus()


func _valider() -> void:
	var texte := nom.text.strip_edges()
	hide()
	forge.nommer(texte if texte else nom.placeholder_text)


func _input(event: InputEvent) -> void:
	if not visible or event is not InputEventKey or not event.pressed:
		return
	if event.physical_keycode == KEY_ESCAPE:
		hide()
		forge.renoncer()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()  # le monde bleu attend le nom


func _papier() -> void:
	var cadre := Rect2(Vector2.ZERO, TAILLE)
	_feuille.draw_rect(cadre.grow(6.0), Color(0, 0, 0, 0.35))
	_feuille.draw_rect(cadre, Dessin.FOND)
	for i in range(1, int(TAILLE.x / 20.0)):
		_feuille.draw_line(Vector2(20.0 * i, 0.0), Vector2(20.0 * i, TAILLE.y), Color(1, 1, 1, 0.05), 1.0)
	for i in range(1, int(TAILLE.y / 20.0) + 1):
		_feuille.draw_line(Vector2(0.0, 20.0 * i), Vector2(TAILLE.x, 20.0 * i), Color(1, 1, 1, 0.05), 1.0)
	_feuille.draw_rect(cadre.grow(-8.0), Color(Dessin.TRAIT, 0.5), false, 1.5)


## La coupe de dessin.gd, sans machine autour, et le déroulé.
class Coupe extends Dessin:
	var piece: PieceForgee

	func montrer(p: PieceForgee) -> void:
		piece = p
		queue_redraw()

	func _draw() -> void:
		if piece == null:
			return
		_repere(Transform2D.IDENTITY)
		var nt := PieceForgee.NT
		var nl := PieceForgee.NL
		# Même échelle pour les deux dessins : on lit que le déroulé fait le tour du tube.
		var tour := TAU * piece.rayon_m
		var echelle := minf(330.0 / tour, 220.0 / piece.longueur_m)
		var l := piece.longueur_m * echelle
		var r := piece.rayon_m * echelle
		# La section, vue par le bout : l'épaisseur grossie.
		var c := Vector2(120.0, 190.0)
		var dehors := PackedVector2Array()
		var dedans := PackedVector2Array()
		for i in nt + 1:
			var h := INF
			for j in nl:
				h = minf(h, piece.epaisseur_m[j * nt + i % nt])
			var u := Vector2.from_angle((i + 0.5) * TAU / nt - PI / 2.0)
			dedans.append(c + u * r)
			dehors.append(c + u * (r + h * 11.0 * echelle))
		for i in nt:
			var q := PackedVector2Array([dedans[i], dedans[i + 1], dehors[i + 1], dehors[i]])
			if q[0].distance_to(q[3]) + q[1].distance_to(q[2]) > 0.2:
				draw_colored_polygon(q, Color(TRAIT, 0.4))
		draw_polyline(dedans, TRAIT, 2.0, true)
		draw_polyline(dehors, TRAIT, 2.0, true)
		# Le déroulé, la couture aux deux bords.
		var coin := Vector2(235.0, 190.0 - 0.5 * l)
		var case := Vector2(tour * echelle / nt, l / nl)
		for j in nl:
			for i in nt:
				var h := piece.epaisseur_m[j * nt + i]
				var ou := Rect2(coin + Vector2(i, j) * case, case)
				if h < PieceForgee.PERCEE_M:
					draw_rect(ou, MAL)
				else:
					draw_rect(ou, Color(TRAIT, 0.85 * pow(clampf(h / PLEIN_M, 0.0, 1.0), 1.5)))
		draw_rect(Rect2(coin, Vector2(tour * echelle, l)), TRAIT, false, 2.0)
