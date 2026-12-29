extends GPUParticles3D
## Nuage de vapeur quand de l'eau s'évapore sur le foyer.

const Feu := preload("res://monde/feu.gd")

const DEBIT_PLEIN_KG_S := 0.02
const POUSSEE_M_S2 := 0.4

@export var feu: Feu


func _process(_delta: float) -> void:
	amount_ratio = clampf(feu.sim.debit_vapeur_kg_s / DEBIT_PLEIN_KG_S, 0.0, 1.0)
	emitting = feu.sim.debit_vapeur_kg_s > 1e-5
	global_transform = feu.global_transform
	process_material.gravity = -feu.get_gravity().normalized() * POUSSEE_M_S2
