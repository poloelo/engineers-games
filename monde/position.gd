extends RefCounted
## Position depuis le centre de la planète, en trois flottants 64 bits.
## Un Vector3 est en 32 bits : à 159 km du centre, il saute par pas de 16 mm.

var x_m := 0.0
var y_m := 0.0
var z_m := 0.0


func _init(p_x_m := 0.0, p_y_m := 0.0, p_z_m := 0.0) -> void:
	x_m = p_x_m
	y_m = p_y_m
	z_m = p_z_m


func avancer(ecart: Vector3) -> void:
	x_m += ecart.x
	y_m += ecart.y
	z_m += ecart.z


func rayon_m() -> float:
	return sqrt(x_m * x_m + y_m * y_m + z_m * z_m)
