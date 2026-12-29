extends GPUParticles3D
## Panache : le nombre de particules suit le débit de vapeur qui sort, l'air seul ne se voit pas.

const Casserole := preload("res://monde/casserole.gd")

const DEBIT_PLEIN_KG_S := 0.0015  # débit qui utilise toutes les particules

@export var casserole: Casserole

var _echappee_avant_kg := 0.0


func _physics_process(delta: float) -> void:
	var echappee_kg: float = casserole.recipient.vapeur_echappee_kg
	var debit_kg_s := (echappee_kg - _echappee_avant_kg) / delta
	_echappee_avant_kg = echappee_kg
	amount_ratio = clampf(debit_kg_s / DEBIT_PLEIN_KG_S, 0.0, 1.0)
	emitting = debit_kg_s > 1e-6
	global_position = casserole.global_transform * Vector3(0.0, Casserole.HAUTEUR_BORD_M, 0.0)
