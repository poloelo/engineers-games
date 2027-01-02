extends "res://vue/dessin.gd"
## La bande de pièces, sur le côté, en pixels : des groupes titrés, un dessin et un nom par case.

const Textes := preload("res://vue/textes_bleu.gd")
const Etagere := preload("res://sim/etagere.gd")
const MARGE := 0.05
const NOM := 0.24  # part de la case, en bas, pour le nom

@export var bleu: MondeBleu

var _vu := []  # ce qui était dessiné
var _icones := {}  # pour chaque case : un petit plan, son mécanisme et son cadre


## Le dessin d'une case, fait la première fois qu'on la voit. Celui d'une pièce du joueur vient de sa forme.
func _icone(cle: String) -> Dictionary:
	if not _icones.has(cle):
		var p := Plan.new()
		if cle.begins_with("forgee:"):
			p.poser("forgee", 0.0, 0.0, {"forme": cle.trim_prefix("forgee:")})
		else:
			p.poser(cle, 0.0, 0.0)
		_icones[cle] = {"plan": p, "mecanisme": Mecanisme.new(p), "cadre": _cadre("chaudiere" if cle.begins_with("forgee:") else cle)}
	return _icones[cle]


func _nom(case: String) -> String:
	return Etagere.prendre(case.trim_prefix("forgee:")).nom if case.begins_with("forgee:") else Textes.PIECES[case].court


func _process(_delta: float) -> void:
	(get_parent() as CanvasLayer).visible = bleu.visible
	if not bleu.visible:
		return
	# Les dessins sont fixes : on ne les refait que si quelque chose change. La pièce à prendre clignote.
	var etat := [bleu.case_sous(bleu.souris_px) if bleu.geste == MondeBleu.Geste.RIEN else "", get_viewport_rect().size,
			bleu.defile_px, bleu.pieces_du_joueur(), _a_prendre(), Time.get_ticks_msec() / 60 if _a_prendre() else 0]
	if etat != _vu:
		_vu = etat
		queue_redraw()


## La prochaine pièce du modèle à calquer.
func _a_prendre() -> String:
	return bleu.calque.pieces[bleu.suite.piece].type if bleu.calque and bleu.suite.has("piece") else ""


func _cadre(type: String) -> Rect2:
	match type:
		"foyer", "chaudiere": return Rect2(-0.18, -0.13, 0.36, 0.36)
		"cylindre", "pompe": return Rect2(-0.03, -0.15, 0.32, 0.32)
		"tiroir": return Rect2(-0.2, -0.27, 0.52, 0.52)
		"soupape": return Rect2(-0.06, -0.02, 0.12, 0.12)
		"robinet": return Rect2(-0.055, -0.045, 0.11, 0.11)
		"sifflet": return Rect2(-0.09, -0.01, 0.18, 0.18)
		"manivelle": return Rect2(-0.03, -0.07, 0.14, 0.14)
		"excentrique": return Rect2(-0.03, -0.045, 0.09, 0.09)
		"roue": return Rect2(-0.36, -0.42, 0.72, 0.76)
		"plateau": return Rect2(-0.1, -0.95, 1.9, 1.9)
		"rateau": return Rect2(-0.1, -0.55, 1.2, 0.75)
		"toupie": return Rect2(-0.1, -0.85, 1.75, 1.75)
		"volant": return Rect2(-0.32, -0.32, 0.64, 0.64)
		"roue_pales": return Rect2(-0.24, -0.24, 0.48, 0.48)
		"engrenage", "poulie": return Rect2(-0.085, -0.085, 0.17, 0.17)
		"embrayage": return Rect2(-0.09, -0.115, 0.23, 0.23)
		"frein": return Rect2(-0.14, -0.12, 0.24, 0.24)
		"aiguille": return Rect2(-0.12, -0.12, 0.24, 0.24)
		"trou_fil": return Rect2(-0.08, -0.07, 0.16, 0.16)
		"trou_levier": return Rect2(-0.08, -0.07, 0.16, 0.16)
		"cliquet": return Rect2(-0.07, -0.06, 0.15, 0.15)
		"ressort": return Rect2(-0.11, -0.105, 0.22, 0.22)
		"balancier": return Rect2(-0.17, -0.22, 0.34, 0.34)
		"regulateur": return Rect2(-0.16, -0.04, 0.32, 0.32)
		"sirene": return Rect2(-0.11, -0.085, 0.19, 0.19)
		"pile": return Rect2(-0.09, -0.09, 0.18, 0.18)
		"dynamo": return Rect2(-0.09, -0.1, 0.18, 0.18)
		"ampoule": return Rect2(-0.07, -0.085, 0.14, 0.14)
		"interrupteur": return Rect2(-0.06, -0.045, 0.12, 0.12)
		"treuil": return Rect2(-0.17, -0.37, 0.42, 0.42)
		"marteau": return Rect2(-0.17, -0.42, 0.52, 0.52)
		"lampe": return Rect2(-0.21, -0.38, 0.42, 0.42)
		"puits": return Rect2(-0.18, -0.33, 0.36, 0.36)
		"trou_chute": return Rect2(-0.085, -0.05, 0.17, 0.17)
	return Rect2(-0.05, -0.05, 0.1, 0.1)


func _draw() -> void:
	var cote := bleu.case_px()
	var police := ThemeDB.fallback_font
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(0.0, 0.0, bleu.largeur_bande_px(), get_viewport_rect().size.y), FOND.darkened(0.15))
	for c in bleu.cases():
		var case: Rect2 = c.rect
		draw_set_transform_matrix(Transform2D.IDENTITY)
		if c.has("titre"):
			draw_string(police, Vector2(0.12 * cote, case.end.y - 0.1 * cote), c.titre, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(0.17 * cote), FIN)
			continue
		var survolee := bleu.geste == MondeBleu.Geste.RIEN and case.has_point(bleu.souris_px)
		if survolee:
			draw_rect(case, Color(TRAIT, 0.14))
		if c.cle == _a_prendre():
			draw_rect(case.grow(-2.0), Color(MOUVEMENT, 0.12 + 0.1 * sin(Time.get_ticks_msec() * 0.006)))
			draw_rect(case.grow(-2.0), MOUVEMENT, false, 2.0)
		draw_rect(case, Color(TRAIT, 0.18), false, 1.0)
		draw_string(police, Vector2(case.position.x, case.end.y - 0.08 * cote), _nom(c.cle),
				HORIZONTAL_ALIGNMENT_CENTER, case.size.x, roundi(0.165 * cote), TRAIT if survolee else Color(TRAIT, 0.8))
		case.size.y *= 1.0 - NOM
		var icone := _icone(c.cle)
		plan = icone.plan
		mecanisme = icone.mecanisme
		var px_par_m: float = case.size.y * (1.0 - 2.0 * MARGE) / icone.cadre.size.x
		var centre: Vector2 = icone.cadre.get_center()
		_px = 0.75 / px_par_m
		_base = Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m),
				case.get_center() + Vector2(-centre.x, centre.y) * px_par_m)
		for id: String in plan.pieces:
			_dessiner(id)
