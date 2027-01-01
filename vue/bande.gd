extends "res://vue/dessin.gd"
## La bande de pièces, sur le côté, en pixels. Un dessin et un nom par case.

const Exemples := preload("res://sim/exemples.gd")
const Textes := preload("res://vue/textes_bleu.gd")
const Etagere := preload("res://sim/etagere.gd")
const MARGE := 0.05
const NOM := 0.22  # part de la case, en bas, pour le nom

@export var bleu: MondeBleu

var _vu := []  # ce qui était dessiné
var _icones := {}  # pour chaque case : un petit plan, son mécanisme et son cadre


func _ready() -> void:
	for type: String in MondeBleu.BANDE:
		if type == "vide":
			continue
		var p := Plan.new()
		if type == "exemple":
			p = Exemples.avec_pompe()
		else:
			p.poser(type, 0.0, 0.0)
		_icones[type] = {"plan": p, "mecanisme": Mecanisme.new(p), "cadre": _cadre(type)}


## Le dessin d'une pièce du joueur, fait la première fois qu'on la voit.
func _icone(case: String) -> Dictionary:
	if case not in _icones:
		var p := Plan.new()
		p.poser("forgee", 0.0, 0.0, {"forme": case.trim_prefix("forgee:")})
		_icones[case] = {"plan": p, "mecanisme": Mecanisme.new(p), "cadre": _cadre("chaudiere")}
	return _icones[case]


func _nom(case: String) -> String:
	return Etagere.prendre(case.trim_prefix("forgee:")).nom if case.begins_with("forgee:") else Textes.PIECES[case].court


func _process(_delta: float) -> void:
	(get_parent() as CanvasLayer).visible = bleu.visible
	if not bleu.visible:
		return
	# Les dessins sont fixes : on ne les refait que si la souris change de case ou la fenêtre de taille.
	var etat := [bleu.case_sous(bleu.souris_px) if bleu.geste == MondeBleu.Geste.RIEN else "", get_viewport_rect().size, bleu.cases()]
	if etat != _vu:
		_vu = etat
		queue_redraw()


func _cadre(type: String) -> Rect2:
	match type:
		"foyer", "chaudiere": return Rect2(-0.18, -0.13, 0.36, 0.36)
		"cylindre", "pompe": return Rect2(-0.03, -0.15, 0.32, 0.32)
		"tiroir": return Rect2(-0.2, -0.27, 0.52, 0.52)
		"soupape": return Rect2(-0.06, -0.02, 0.12, 0.12)
		"manivelle": return Rect2(-0.03, -0.07, 0.14, 0.14)
		"excentrique": return Rect2(-0.03, -0.045, 0.09, 0.09)
		"volant": return Rect2(-0.32, -0.32, 0.64, 0.64)
		"engrenage", "poulie": return Rect2(-0.085, -0.085, 0.17, 0.17)
		"treuil": return Rect2(-0.17, -0.37, 0.42, 0.42)
		"puits": return Rect2(-0.18, -0.33, 0.36, 0.36)
		"exemple": return Rect2(-1.25, -1.35, 2.5, 2.5)
	return Rect2(-0.05, -0.05, 0.1, 0.1)


func _draw() -> void:
	var cote := bleu.case_px()
	var police := ThemeDB.fallback_font
	var corps := roundi(0.165 * cote)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(0.0, 0.0, bleu.largeur_bande_px(), get_viewport_rect().size.y), FOND.darkened(0.15))
	var cases := bleu.cases()
	for i in cases.size():
		var type: String = cases[i]
		var case := bleu.case(i)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var survolee := bleu.geste == MondeBleu.Geste.RIEN and case.has_point(bleu.souris_px)
		if survolee:
			draw_rect(case, Color(TRAIT, 0.12))
		draw_rect(case, Color(TRAIT, 0.18), false, 1.0)
		draw_string(police, Vector2(case.position.x, case.end.y - 0.09 * cote), _nom(type),
				HORIZONTAL_ALIGNMENT_CENTER, case.size.x, corps, TRAIT if survolee else Color(TRAIT, 0.75))
		case.size.y *= 1.0 - NOM
		var dessin := case.size.y * (1.0 - 2.0 * MARGE)
		if type == "vide":
			# Une feuille blanche au coin plié.
			var a := case.get_center() - Vector2(0.36, 0.45) * dessin
			var b := case.get_center() + Vector2(0.36, 0.45) * dessin
			var pli := 0.24 * dessin
			draw_polyline(PackedVector2Array([a, Vector2(b.x - pli, a.y), Vector2(b.x, a.y + pli), b, Vector2(a.x, b.y), a]), TRAIT, 1.5)
			draw_polyline(PackedVector2Array([Vector2(b.x - pli, a.y), Vector2(b.x - pli, a.y + pli), Vector2(b.x, a.y + pli)]), TRAIT, 1.5)
			continue
		var icone := _icone(type)
		plan = icone.plan
		mecanisme = icone.mecanisme
		var px_par_m: float = dessin / icone.cadre.size.x
		var centre: Vector2 = icone.cadre.get_center()
		_px = 0.75 / px_par_m
		_base = Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m),
				case.get_center() + Vector2(-centre.x, centre.y) * px_par_m)
		for t: String in ORDRE:
			if type == "exemple" and t.begins_with("trou"):
				continue
			for id: String in plan.pieces:
				if plan.pieces[id].type == t:
					_dessiner(id)
