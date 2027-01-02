extends PanelContainer
## Le banc d'essai : la courbe de la machine du monde bleu, sous le ciel qu'on veut.
## Les mesures viennent de monde/essai.gd. La courbe d'avant reste en pointillé : on voit ce qu'un réglage a changé.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Essai := preload("res://monde/essai.gd")
const Carte := preload("res://sim/carte_moteur.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Foreuse := preload("res://sim/foreuse.gd")
const Roche := preload("res://sim/roche.gd")
const Dessin := preload("res://vue/dessin.gd")
const Textes := preload("res://vue/textes_bleu.gd")

const GRAPHE_PX := Vector2(430.0, 190.0)
const ATTENTE_S := 0.8  # après le dernier changement du plan
const POINTS := 48
const TOURS_MIN := 60.0 / TAU
const COULEURS := {"plaine": Color(1.0, 0.86, 0.45), "sommet": Color(0.93, 0.97, 1.0), "feu": Color(1.0, 0.5, 0.3),
		"toxique": Color(0.7, 0.9, 0.35), "glace": Color(0.5, 0.82, 1.0)}

var bleu: MondeBleu
var ciel := "plaine"

var _essai := Essai.new()
var _courbes := {}  # ciel -> {points : [tours/min, W], mieux, libre}, ou {defaut}
var _avant := PackedVector2Array()  # la plaine, avant le dernier changement
var _vu := ""
var _depuis_s := 0.0
var _colonne := VBoxContainer.new()
var _puces := HBoxContainer.new()
var _graphe := Control.new()
var _mesures := RichTextLabel.new()
var _groupe := ButtonGroup.new()


func _ready() -> void:
	var titre := Label.new()
	titre.text = Textes.BANC
	titre.theme_type_variation = "Pale"
	_colonne.add_child(titre)
	for c: String in Essai.CIELS:
		var b := Button.new()
		b.text = Textes.CIELS[c]
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_group = _groupe
		b.button_pressed = c == ciel
		b.add_theme_color_override("font_pressed_color", COULEURS[c])
		b.pressed.connect(func() -> void: ciel = c)
		_puces.add_child(b)
	_colonne.add_child(_puces)
	_graphe.draw.connect(_dessiner)
	_colonne.add_child(_graphe)
	_mesures.bbcode_enabled = true
	_mesures.fit_content = true
	_mesures.scroll_active = false
	_mesures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colonne.add_child(_mesures)
	add_child(_colonne)


func _exit_tree() -> void:
	_essai.arreter()


func fermer() -> void:
	hide()
	_essai.arreter()
	_essai.texte = ""
	_vu = ""


func suivre(delta: float, echelle: float) -> void:
	_graphe.custom_minimum_size = GRAPHE_PX * echelle
	_mesures.add_theme_font_size_override("normal_font_size", roundi(13.0 * echelle))
	_mesures.add_theme_font_size_override("bold_font_size", roundi(13.0 * echelle))
	var texte := bleu.plan.en_texte()
	_depuis_s = _depuis_s + delta if texte == _vu else 0.0
	_vu = texte
	if texte != _essai.texte and (_depuis_s > ATTENTE_S or _essai.texte == ""):
		if _courbes.has("plaine") and _courbes.plaine.has("points"):
			_avant = _courbes.plaine.points
		_courbes = {}
		_essai.lancer(bleu.plan)
	var cartes := _essai.cartes()
	for c: String in cartes:
		if not _courbes.has(c):
			_courbes[c] = _courbe(cartes[c])
	_mesures.text = _dire() + _rouler() + _casser()
	_graphe.queue_redraw()
	reset_size()


## Avec des roues : ce qu'elle roule en ce moment, sur ses rouleaux.
func _rouler() -> String:
	var m := bleu.mecanisme
	return Textes.BANC_ROULE % ("%.1f" % (3.6 * absf(m.axes.vitesse_rad_s[m.axe_sol]))).replace(".", ",") if m and m.axe_sol >= 0 else ""


## Avec une toupie ou un marteau : ce qu'ils font en ce moment à la pierre d'essai, à côté d'une pioche.
func _casser() -> String:
	var m := bleu.mecanisme
	if m == null:
		return ""
	var dit := ""
	for t: Dictionary in m.toupies.values():
		if t.baisse > 0.5:
			var travail_w := Foreuse.couple_nm(t.appui_n, t.tete_m) * absf(m.axes.vitesse_rad_s[t.axe])
			dit += Textes.BANC_TOUPIE % roundi(60.0 * Roche.MASSE_VOLUMIQUE_KG_M3[Roche.PIERRE] * Foreuse.arrache_m3(travail_w, t.appui_n))
	for t: Dictionary in m.marteaux.values():
		if t.dernier_j > 0.0:
			dit += Textes.BANC_MARTEAU % roundi(t.dernier_j)
	return dit


func _courbe(carte: Carte) -> Dictionary:
	if carte.defaut:
		return {"defaut": carte.defaut}
	var mieux := carte.meilleur_regime()
	var libre := carte.vitesse_libre_rad_s()
	if libre == 0.0:
		return {"defaut": "sans_force"}
	var points := PackedVector2Array()
	for i in POINTS:
		var w := lerpf(carte.vitesses_rad_s[0], libre, i / (POINTS - 1.0))
		points.append(Vector2(w * TOURS_MIN, maxf(0.0, carte.regime(w).puissance_w)))
	return {"points": points, "mieux": mieux, "libre": libre}


func _dire() -> String:
	var seul: Dictionary = _courbes.get("plaine", {})
	var c: Dictionary = _courbes.get(ciel, seul if seul.get("defaut", "") in ["sans_moteur", "sans_axe"] else {})
	if c.is_empty():
		return Textes.BANC_MESURE
	if c.has("defaut"):
		return Textes.BANC_DEFAUTS[c.defaut]
	var m: Dictionary = c.mieux
	var vif := func(t: String) -> String: return "[b]%s[/b]" % t
	var bilan: String = Textes.BANC_BILAN % [vif.call("%.0f W" % m.puissance_w), vif.call("%.0f tours/min" % (m.vitesse_rad_s * TOURS_MIN)),
			"%.1f bar" % (m.pression_pa / 1e5), vif.call("%.1f kg" % (m.chaleur_w * 3600.0 / MachinePosee.BOIS_J_KG)),
			"%.1f %%" % (100.0 * m.puissance_w / m.chaleur_w), "%.0f tours/min" % (c.libre * TOURS_MIN)]
	return bilan.replace(" bar.", " bar#").replace(".", ",").replace(",\n", ".\n").replace("#", ".").trim_suffix(",") + "."


func _dessiner() -> void:
	var police := get_theme_default_font()
	var corps := roundi(0.8 * get_theme_default_font_size())
	var cadre := Rect2(Vector2(2.6 * corps, 0.6 * corps), _graphe.size - Vector2(3.4 * corps, 2.4 * corps))
	var haut := Vector2(1.0, 1.0)
	for points: PackedVector2Array in _courbes.values().map(func(c: Dictionary) -> PackedVector2Array: return c.get("points", PackedVector2Array())) + [_avant]:
		for p in points:
			haut = haut.max(p)
	var pas := Vector2(_pas_rond(haut.x), _pas_rond(haut.y))
	haut = (haut / pas).ceil() * pas
	var place := func(p: Vector2) -> Vector2: return cadre.position + Vector2(p.x / haut.x, 1.0 - p.y / haut.y) * cadre.size
	for i in roundi(haut.x / pas.x) + 1:
		var x: float = place.call(Vector2(i * pas.x, 0.0)).x
		_graphe.draw_line(Vector2(x, cadre.position.y), Vector2(x, cadre.end.y), Color(Dessin.TRAIT, 0.15))
		_graphe.draw_string(police, Vector2(x - 30.0, cadre.end.y + 1.2 * corps), "%d" % roundi(i * pas.x), HORIZONTAL_ALIGNMENT_CENTER, 60.0, corps, Dessin.FIN)
	for i in roundi(haut.y / pas.y) + 1:
		var y: float = place.call(Vector2(0.0, i * pas.y)).y
		_graphe.draw_line(Vector2(cadre.position.x, y), Vector2(cadre.end.x, y), Color(Dessin.TRAIT, 0.15))
		_graphe.draw_string(police, Vector2(0.0, y + 0.35 * corps), "%d" % roundi(i * pas.y), HORIZONTAL_ALIGNMENT_RIGHT, 2.3 * corps, corps, Dessin.FIN)
	_graphe.draw_string(police, cadre.position + Vector2(0.4 * corps, 0.9 * corps), Textes.BANC_PUISSANCE, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Dessin.FIN)
	_graphe.draw_string(police, Vector2(cadre.position.x + 0.4 * corps, cadre.end.y - 0.4 * corps), Textes.BANC_VITESSE, HORIZONTAL_ALIGNMENT_LEFT, -1, corps, Dessin.FIN)
	var ligne := func(points: PackedVector2Array) -> PackedVector2Array:
		var suite := PackedVector2Array()
		for p in points:
			suite.append(place.call(p))
		return suite
	if _avant:
		var suite: PackedVector2Array = ligne.call(_avant)
		for i in range(0, suite.size() - 1, 2):
			_graphe.draw_line(suite[i], suite[i + 1], Color(Dessin.TRAIT, 0.6), 1.5, true)
	for c: String in _courbes:
		if _courbes[c].has("points"):
			_graphe.draw_polyline(ligne.call(_courbes[c].points), Color(COULEURS[c], 1.0 if c == ciel else 0.35), 3.0 if c == ciel else 1.5, true)
	if _courbes.get(ciel, {}).has("points"):
		var m: Dictionary = _courbes[ciel].mieux
		_graphe.draw_circle(place.call(Vector2(m.vitesse_rad_s * TOURS_MIN, m.puissance_w)), 5.0, COULEURS[ciel])
	var ou := _essai.avancement()
	if ou[0]:
		var y := cadre.end.y + 1.7 * corps
		_graphe.draw_line(Vector2(cadre.position.x, y), Vector2(cadre.position.x + ou[1] * cadre.size.x, y), COULEURS[ou[0]], 2.0)


## 1, 2 ou 5 fois une puissance de dix, pour quatre à huit traits.
static func _pas_rond(haut: float) -> float:
	var dix := pow(10.0, floorf(log(haut / 4.0) / log(10.0)))
	for m: float in [1.0, 2.0, 5.0]:
		if haut / (m * dix) <= 6.0:
			return m * dix
	return 10.0 * dix
