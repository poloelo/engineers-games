extends MeshInstance3D
## Filet d'eau visible et ses éclaboussures. La grosseur suit le débit.

const VITESSE_M_S := 1.5  # vitesse moyenne de la chute, pour la grosseur seulement
const DEBIT_PLEIN_KG_S := 0.3

@export var emetteur: Node3D  ## Casserole ou source : tout ce qui a un jet.

@onready var _eclaboussures: GPUParticles3D = $Eclaboussures


func _process(_delta: float) -> void:
	var jet: RefCounted = emetteur.jet
	var chute: Vector3 = jet.fin - jet.debut
	visible = jet.debit_kg_s > 1e-4 and chute.length() > 1e-3
	_eclaboussures.emitting = visible and jet.touche != null
	if not visible:
		return
	var axe := -chute.normalized()
	var cote := axe.cross(Vector3.RIGHT if absf(axe.x) < 0.9 else Vector3.FORWARD).normalized()
	var rayon_m := sqrt(jet.debit_kg_s / 1000.0 / (PI * VITESSE_M_S))
	# Le mesh est un cylindre de 1 m de haut et 1 m de rayon.
	global_transform = Transform3D(Basis(cote * rayon_m, axe * chute.length(), cote.cross(axe) * rayon_m),
			0.5 * (jet.debut + jet.fin))
	_eclaboussures.global_transform = Transform3D(Basis(cote, axe, cote.cross(axe)), jet.fin)
	_eclaboussures.amount_ratio = clampf(jet.debit_kg_s / DEBIT_PLEIN_KG_S, 0.1, 1.0)
	_eclaboussures.process_material.gravity = -axe * 9.8
