extends Node3D
## Point d'eau : un filet coule en continu depuis l'origine de ce node, dans le sens de la gravité.

const Jet := preload("res://monde/jet.gd")
const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")

const DEBIT_KG_S := 0.1
const TEMPERATURE_K := 288.15

@export var corps: AnimatableBody3D  ## Sert à connaître la gravité et à ne pas couler dans le bec.

var jet := Jet.new()


func _physics_process(delta: float) -> void:
	jet.couler(get_world_3d().direct_space_state, DEBIT_KG_S, global_position, corps.get_gravity())
	var masse_kg := DEBIT_KG_S * delta
	if jet.touche is Casserole:
		jet.touche.recevoir_filet(jet.fin, masse_kg, TEMPERATURE_K)
	elif jet.touche is Feu:
		jet.touche.recevoir_eau(jet.fin, masse_kg, TEMPERATURE_K)
