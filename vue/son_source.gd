extends "res://vue/haut_parleur.gd"
## Son du filet d'eau, là où il tombe.

const Source := preload("res://monde/source.gd")

@export var source: Source


func lire() -> void:
	global_position = source.jet.fin
	synthese.eau_qui_tombe_kg_s = source.jet.debit_kg_s
