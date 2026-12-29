extends MeshInstance3D
## Niveau d'eau dans la casserole, d'après la masse d'eau restante.

const Casserole := preload("res://monde/casserole.gd")
const Recipient := preload("res://sim/recipient.gd")

@export var casserole: Casserole


func _process(_delta: float) -> void:
	var hauteur_m := (casserole.recipient.eau_kg / Recipient.RHO_EAU_KG_M3
			/ (PI * Casserole.RAYON_INTERIEUR_M * Casserole.RAYON_INTERIEUR_M))
	visible = hauteur_m > 1e-5
	if visible:
		# Le mesh est un cylindre de 1 m de haut.
		global_transform = casserole.global_transform * Transform3D(
				Basis.from_scale(Vector3(1.0, hauteur_m, 1.0)),
				Vector3(0.0, Casserole.FOND_M + 0.5 * hauteur_m, 0.0))
