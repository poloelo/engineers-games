extends "res://vue/haut_parleur.gd"
## Sifflement de l'eau qui s'évapore sur le foyer.

const Feu := preload("res://monde/feu.gd")

@export var feu: Feu


func lire() -> void:
	global_position = feu.global_position
	synthese.evaporation_kg_s = feu.sim.debit_vapeur_kg_s
