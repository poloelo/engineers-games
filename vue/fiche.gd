extends Control
## La fiche de l'objet sous la souris : une petite machine qui le montre en marche, son nom, à quoi il sert,
## ses réglages et ses attaches.
## Présentée comme le cartouche d'un plan. Sans chiffre : ils restent dans la vue de debug (F3).

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Dessin := preload("res://vue/dessin.gd")
const Textes := preload("res://vue/textes_bleu.gd")
const Demonstration := preload("res://vue/demonstration.gd")
const Etagere := preload("res://sim/etagere.gd")

const LARGEUR_PX := 330.0
const IMAGE_PX := 228.0  # hauteur de la petite machine
const MARGE_PX := 14.0
const ATTENTE_S := 0.1  # une pièce qui ne fait que passer sous la souris ne change pas la fiche
const RESTE_S := 0.25  # la fiche reste un instant quand la souris quitte l'objet
const HAUTEUR_REF_PX := 800.0  # hauteur de fenêtre où les textes ont leur taille normale
const PALE := Color(0.72, 0.83, 0.95)

@export var bleu: MondeBleu

var _cadre := PanelContainer.new()
var _pile := BoxContainer.new()
var _image := Control.new()
var _demonstration := Demonstration.new()
var _texte := RichTextLabel.new()
var _pied := RichTextLabel.new()
var _style := StyleBoxFlat.new()
var _montre := []  # [clé de l'objet, réglage ou attache visé]
var _vu := []  # pareil, pour ce qui est sous la souris à cet instant
var _depuis_s := 0.0
var _echelle := 0.0
var _a_gauche := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_style.bg_color = Color(Dessin.FOND.darkened(0.35), 0.95)
	_style.border_color = Dessin.TRAIT
	_style.set_border_width_all(2)
	_cadre.add_theme_stylebox_override("panel", _style)
	_cadre.add_child(_pile)
	_pile.add_child(_image)
	_pile.add_child(_texte)
	_image.add_child(_demonstration)
	_image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for t: RichTextLabel in [_texte, _pied]:
		t.bbcode_enabled = true
		t.fit_content = true
		t.scroll_active = false
		t.add_theme_color_override("default_color", PALE)
	_pied.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pied.text = "     ".join(Textes.COMMANDES.map(func(c: Array) -> String: return _vif(c[0]) + "  " + c[1]))
	add_child(_pied)
	add_child(_cadre)
	_cadre.hide()
	# La souris traverse la fiche : elle ne gêne jamais la construction.
	for c: Control in [self, _cadre, _pile, _image, _texte, _pied]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not bleu.visible:
		_cadre.hide()
		_montre = []
		return
	_mettre_a_l_echelle()
	_pied.position = Vector2(bleu.largeur_bande_px() + MARGE_PX, size.y - _pied.size.y - 6.0)
	var vu := _regarde()
	_depuis_s = _depuis_s + delta if vu == _vu else 0.0
	_vu = vu
	if vu.is_empty():
		if _depuis_s > RESTE_S or bleu.geste != MondeBleu.Geste.RIEN:
			_cadre.hide()
			_montre = []
		return
	if vu != _montre:
		if _montre and _montre[0] != vu[0] and _depuis_s < ATTENTE_S:
			return
		_montre = vu
		_texte.text = _ecrire(_fiche(vu[0]), vu[1])
		_demonstration.montrer(vu[0])
		_image.visible = _demonstration.visible
	_cadre.show()
	# L'image au-dessus du texte ; à côté si la fenêtre est trop basse pour les deux.
	_pile.vertical = true
	_cadre.reset_size()
	if _cadre.get_combined_minimum_size().y > _pied.position.y - 2.0 * MARGE_PX:
		_pile.vertical = false
		_cadre.reset_size()
	_placer()


## L'objet à décrire : une case de la bande, une pièce ou un lien. Rien pendant qu'on déplace ou qu'on relie.
func _regarde() -> Array:
	if bleu.geste == MondeBleu.Geste.RIEN:
		var case := bleu.case_sous(bleu.souris_px)
		if case != "":
			return [case, ""]
	elif not bleu.geste in [MondeBleu.Geste.REGLER, MondeBleu.Geste.MANETON, MondeBleu.Geste.TOURNER]:
		return []
	var id: String = bleu.survol.get("id", "")
	var vise: String = bleu.survol.get("nom", bleu.survol.get("port", ""))
	if bleu.survol.get("geste", MondeBleu.Geste.RIEN) == MondeBleu.Geste.MANETON:
		vise = "maneton"
	if bleu.plan.pieces.has(id):
		var piece: Dictionary = bleu.plan.pieces[id]
		return ["forgee:" + piece.forme if piece.type == "forgee" else piece.type, vise]
	if bleu.plan.liens.has(id):
		var lien: Dictionary = bleu.plan.liens[id]
		return ["lien " + bleu.plan.nature(lien.de, lien.port_de), vise]
	return []


## D'où vient le contenu d'une fiche : {nom, quoi, reglages, attaches}. Le reste du fichier ne connaît que ce format.
func _fiche(cle: String) -> Dictionary:
	if cle.begins_with("forgee:"):
		return _forgee(Etagere.prendre(cle.trim_prefix("forgee:")))
	return Textes.lien(cle.trim_prefix("lien ")) if cle.begins_with("lien ") else Textes.PIECES[cle]


## Une pièce du joueur : ce qu'on voit d'elle en la tenant, sans chiffre.
func _forgee(p: Etagere.PieceForgee) -> Dictionary:
	var moyenne := 0.0
	for h in p.epaisseur_m:
		moyenne += h / p.epaisseur_m.size()
	var phrases := ["Un tube de cuivre fermé, fait à la forge. Il tient la pression comme une chaudière."]
	if p.fuite_m2 > 0.0:
		phrases = ["Un tube de cuivre fait à la forge. Sa couture n'est pas finie : il fuit."]
	var regularite := p.plus_mince_m() / maxf(1e-6, moyenne)
	if regularite < 0.05:
		phrases.append("Il est percé.")
	elif regularite < 0.55:
		phrases.append("Sa paroi est très mince par endroits.")
	elif regularite > 0.8:
		phrases.append("Sa paroi est bien régulière.")
	return {"nom": p.nom.replace("[", "("), "quoi": " ".join(phrases), "attaches": Textes.PIECES.chaudiere.attaches}


func _ecrire(fiche: Dictionary, vise: String) -> String:
	var lignes := ["[font_size=%d]%s[/font_size]" % [roundi(21.0 * _echelle), _vif(fiche.nom)], fiche.quoi]
	for partie: Array in [["reglages", "SE RÈGLE"], ["attaches", "SE RELIE"]]:
		var textes: Dictionary = fiche.get(partie[0], {})
		if textes.is_empty():
			continue
		lignes.append("[font_size=%d][color=#%s]%s[/color][/font_size]" % [
				roundi(11.0 * _echelle), Color(PALE, 0.6).to_html(), partie[1]])
		for nom: String in textes:
			# Le bout d'une manivelle règle à la fois son bras et son angle.
			var ici: bool = nom == vise or (vise == "maneton" and partie[0] == "reglages")
			var ligne := "%s  %s" % [_vif(textes[nom][0]), textes[nom][1]]
			lignes.append("[bgcolor=#ffffff26][color=#%s]%s[/color][/bgcolor]" % [Dessin.TRAIT.to_html(), ligne] if ici else ligne)
	return "\n".join(lignes)


func _vif(texte: String) -> String:
	return "[b][color=#%s]%s[/color][/b]" % [Dessin.TRAIT.to_html(), texte]


## À côté de la case survolée, ou dans un coin du bas. Elle change de coin si la souris va dessous.
func _placer() -> void:
	var taille := _cadre.size
	var gauche := bleu.largeur_bande_px() + MARGE_PX
	var bas := _pied.position.y - 6.0 - taille.y
	if bleu.case_sous(bleu.souris_px) != "" and bleu.geste == MondeBleu.Geste.RIEN:
		_cadre.position = Vector2(gauche, clampf(bleu.souris_px.y - 30.0, MARGE_PX, maxf(MARGE_PX, bas)))
		return
	var droite := size.x - taille.x - MARGE_PX
	var ou := Rect2(Vector2(gauche if _a_gauche else droite, bas), taille)
	if ou.grow(2.0 * MARGE_PX).has_point(bleu.souris_px) and bleu.geste == MondeBleu.Geste.RIEN:
		_a_gauche = not _a_gauche
		ou.position.x = gauche if _a_gauche else droite
	_cadre.position = ou.position


func _mettre_a_l_echelle() -> void:
	var echelle := clampf(size.y / HAUTEUR_REF_PX, 0.9, 2.0)
	if is_equal_approx(echelle, _echelle):
		return
	_echelle = echelle
	_montre = []
	_style.set_content_margin_all(12.0 * echelle)
	_texte.custom_minimum_size.x = LARGEUR_PX * echelle
	_image.custom_minimum_size = Vector2(LARGEUR_PX, IMAGE_PX) * echelle
	_demonstration.taille = _image.custom_minimum_size
	_pile.add_theme_constant_override("separation", roundi(10.0 * echelle))
	_texte.add_theme_constant_override("paragraph_separation", roundi(5.0 * echelle))
	for taille: String in ["normal_font_size", "bold_font_size"]:
		_texte.add_theme_font_size_override(taille, roundi(14.0 * echelle))
		_pied.add_theme_font_size_override(taille, roundi(12.0 * echelle))
	_pied.reset_size()
