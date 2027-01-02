extends "res://vue/dessin.gd"
## Le modèle à calquer, en transparence. Une fois pour tout ce qui manque, une fois pour la pièce suivante.

@export var bleu: MondeBleu
@export var seulement_la_suite := false

var _a_part: MondeBleu  # un monde à part, pour que les liens du modèle se tracent


func _ready() -> void:
	_a_part = MondeBleu.new()
	monde = _a_part


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(_a_part):
		_a_part.free()


func _process(_delta: float) -> void:
	visible = bleu.visible and bleu.calque != null and not bleu.en_volume
	if not visible:
		return
	if _a_part.plan != bleu.calque:
		_a_part.plan = bleu.calque
		_a_part.remettre_a_zero()
	plan = _a_part.plan
	mecanisme = _a_part.mecanisme
	_px = 1.0 / bleu.transform.x.length()
	modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005) if seulement_la_suite else 0.25
	queue_redraw()


func _draw() -> void:
	if plan == null:
		return
	if seulement_la_suite:
		if bleu.suite.has("piece"):
			var id: String = bleu.suite.piece
			_dessiner(id)
			_couleur = MOUVEMENT
			_cercle(Pieces.position(plan.pieces[id]), 22.0 * _px, 2.5)
			_couleur = TRAIT
		return
	for type: String in ORDRE:
		for id: String in plan.pieces:
			if plan.pieces[id].type == type and not bleu.calque_faits.has(id):
				_dessiner(id)
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		if not (bleu.calque_faits.has(lien.de) and bleu.calque_faits.has(lien.vers)):
			_lien(id)
