extends Node3D
## Flamme visible quand le brûleur est allumé.

const Feu := preload("res://monde/feu.gd")

@export var feu: Feu


func _process(_delta: float) -> void:
	visible = feu.allume
