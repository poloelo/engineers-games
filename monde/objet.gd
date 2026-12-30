extends RigidBody3D
## Objet que le joueur peut porter.

signal attrape

@export var dessous_m := 0.05  ## Distance entre l'origine et le point le plus bas.
@export var rayon_m := 0.05  ## Demi-largeur, pour ne pas viser l'intérieur d'un mur.

var tenu := false


## Direction opposée à la gravité, là où se trouve l'objet. Sans gravité, ou en pause : son propre haut.
func haut() -> Vector3:
	if process_mode == PROCESS_MODE_DISABLED:
		return global_basis.y.normalized()
	var gravite := get_gravity()
	return global_basis.y.normalized() if gravite.is_zero_approx() else -gravite.normalized()


func prendre() -> void:
	attrape.emit()
	tenu = true
	sleeping = false


func lacher() -> void:
	tenu = false
