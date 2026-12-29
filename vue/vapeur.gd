extends GPUParticles3D
## Panache : le nombre de particules suit le débit de vapeur qui sort, l'air seul ne se voit pas.

const Casserole := preload("res://monde/casserole.gd")

const POUSSEE_M_S2 := 0.2  # la vapeur chaude monte
const DEBIT_PLEIN_KG_S := 0.0015  # débit qui utilise toutes les particules
const DEBIT_VISIBLE_KG_S := 2e-5  # en dessous, la buée se dissout : eau à moins de 50 °C environ

@export var casserole: Casserole

var _echappee_avant_kg := 0.0


func _physics_process(delta: float) -> void:
	var echappee_kg: float = casserole.recipient.vapeur_echappee_kg
	var debit_kg_s := (echappee_kg - _echappee_avant_kg) / delta
	_echappee_avant_kg = echappee_kg
	amount_ratio = clampf(debit_kg_s / DEBIT_PLEIN_KG_S, 0.0, 1.0)
	emitting = debit_kg_s > DEBIT_VISIBLE_KG_S
	var haut := casserole.haut()
	var bord := casserole.global_transform * Vector3(0.0, Casserole.HAUTEUR_BORD_M, 0.0)
	global_transform = Transform3D(Basis(Quaternion(global_basis.y.normalized(), haut)) * global_basis, bord).orthonormalized()
	process_material.gravity = haut * POUSSEE_M_S2
