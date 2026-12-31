extends "res://vue/haut_parleur.gd"
## Une machine posée : souffle de la vapeur et eau qui bout, lus dans la simulation.

const Machine := preload("res://monde/machine.gd")
const SonBleu := preload("res://vue/son_machine.gd")
const Chambre := preload("res://sim/chambre.gd")

var machine: Machine


func _process(delta: float) -> void:
	# Le calcul du son coûte cher : une machine qu'on n'entend pas se tait.
	var oreille := get_viewport().get_camera_3d()
	if oreille and oreille.global_position.distance_to(global_position) < 60.0:
		super(delta)


func lire() -> void:
	synthese.niveau_jet = SonBleu.NIVEAU_JET
	var m := machine.posee.mecanisme
	var souffle := m.gaz.souffle()
	synthese.debit_kg_s = souffle[0] * Engine.physics_ticks_per_second
	synthese.surpression_pa = souffle[1]
	synthese.puissance_bulles_w = 0.0
	for c: Dictionary in m.chaudieres.values():
		synthese.puissance_bulles_w += c.chambre.puissance_bulles_w * SonBleu.A_TRAVERS_LA_TOLE
		synthese.sous_ebullition_k = maxf(0.0, Chambre.temperature_ebullition_k(c.chambre.pression_pa()) - c.chambre.temperature_k)
