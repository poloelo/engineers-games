extends GPUParticles3D
## Bulles visibles dans l'eau, d'après la chaleur qui passe par des bulles au fond.
## Dans l'eau froide elles s'écrasent près du fond, dans l'eau chaude elles montent.

const Casserole := preload("res://monde/casserole.gd")
const Recipient := preload("res://sim/recipient.gd")

const PUISSANCE_PLEINE_W := 2500.0
const VITESSE_MONTEE_M_S := 0.1

@export var casserole: Casserole


func _process(_delta: float) -> void:
	var r := casserole.recipient
	amount_ratio = clampf(r.puissance_bulles_w / PUISSANCE_PLEINE_W, 0.0, 1.0)
	emitting = r.puissance_bulles_w > 1.0
	var sous_ebullition_k := maxf(0.0, r.temperature_ebullition_k(r.pression_pa()) - r.temperature_k)
	var profondeur_m := r.eau_kg / Recipient.RHO_EAU_KG_M3 / (PI * Casserole.RAYON_INTERIEUR_M ** 2)
	lifetime = maxf(0.02, profondeur_m / VITESSE_MONTEE_M_S * lerpf(1.0, 0.25, minf(1.0, sous_ebullition_k / 20.0)))
	global_transform = casserole.global_transform.translated_local(Vector3(0.0, Casserole.FOND_M, 0.0))
