extends RigidBody3D
## Objet que le joueur peut porter.

signal attrape

@export var dessous_m := 0.05  ## Distance entre l'origine et le point le plus bas.
@export var rayon_m := 0.05  ## Demi-largeur, pour ne pas viser l'intérieur d'un mur.

var tenu := false


func prendre() -> void:
	attrape.emit()
	tenu = true
	sleeping = false


func lacher() -> void:
	tenu = false
