extends Node3D
## Flamme visible quand le brûleur est allumé et que rien ne l'étouffe.

const Feu := preload("res://monde/feu.gd")

@export var feu: Feu


func _process(_delta: float) -> void:
	visible = feu.sim.chauffe()
