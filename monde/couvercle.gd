extends "res://monde/objet.gd"
## Couvercle libre, corps Jolt. L'origine est sous le disque, là où il touche le bord.
## Posé sur la casserole, c'est elle qui le déplace d'après sim/couvercle.gd.

signal choc(vitesse_m_s: float)

const CHOC_MIN_M_S := 0.05  # en dessous, c'est un frottement

var _vitesse_avant := Vector3.ZERO


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	_vitesse_avant = linear_velocity


func _on_body_entered(_corps: Node) -> void:
	# Un choc se voit au changement brutal de vitesse.
	var vitesse_m_s := (linear_velocity - _vitesse_avant).length()
	if not freeze and vitesse_m_s > CHOC_MIN_M_S:
		choc.emit(vitesse_m_s)
