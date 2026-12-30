extends Node3D
## Flamme visible quand le brûleur est allumé et que rien ne l'étouffe.

const Feu := preload("res://monde/feu.gd")

const HAUTEUR_M := -0.03  # juste sous la grille

@export var feu: Feu


func _process(_delta: float) -> void:
	visible = feu.sim.chauffe()
	global_transform = feu.global_transform.translated_local(Vector3(0.0, HAUTEUR_M, 0.0))
