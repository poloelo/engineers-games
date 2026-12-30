extends CanvasLayer
## F3 : valeurs de la simulation.

const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")
const Planete := preload("res://vue/planete.gd")
const Recipient := preload("res://sim/recipient.gd")

@export var casserole: Casserole
@export var feu: Feu
@export var planete: Planete

@onready var _texte: Label = $Texte


func _ready() -> void:
	_texte.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F3:
		_texte.visible = not _texte.visible


func _process(_delta: float) -> void:
	if not _texte.visible:
		return
	var r := casserole.recipient
	var ici := planete.camera.global_position
	_texte.text = "\n".join([
		"images/s        %8.0f" % Engine.get_frames_per_second(),
		"altitude        %8.1f m" % planete.planete.altitude_m(ici),
		"sol             %8.1f m" % planete.planete.altitude_sol_m(ici),
		"depuis l'atelier %7.2f km" % (planete.planete.distance_depart_m(ici) / 1000.0),
		"morceaux        %8d (%d en calcul)" % [planete.nb_montres, planete.nb_en_calcul()],
		"",
		"température     %8.2f °C" % (r.temperature_k - 273.15),
		"fond en métal   %8.2f °C" % (r.temperature_metal_k - 273.15),
		"bulles          %8.0f W" % r.puissance_bulles_w,
		"surpression     %8.1f Pa" % (r.pression_pa() - Recipient.PRESSION_ATM_PA),
		"force couvercle %8.2f N" % casserole.force_couvercle_n,
		"poids couvercle %8.2f N" % casserole.poids_couvercle_n,
		"hauteur         %8.2f mm" % (casserole.sim_couvercle.hauteur_m * 1000.0),
		"eau             %8.2f g" % (r.eau_kg * 1000.0),
		"vapeur          %8.3f g" % (r.vapeur_kg * 1000.0),
		"air             %8.3f g" % (r.air_kg * 1000.0),
		"vapeur échappée %8.2f g" % (r.vapeur_echappee_kg * 1000.0),
		"débit de gaz    %8.3f g/s" % (casserole.debit_gaz_kg_s * 1000.0),
		"eau versée      %8.2f g" % (r.eau_versee_kg * 1000.0),
		"casserole       %8.3f kg" % casserole.mass,
		"feu             %8.0f W" % r.puissance_w,
		"foyer           %8.0f °C" % (feu.sim.temperature_k - 273.15),
		"eau sur foyer   %8.1f g" % (feu.sim.eau_kg * 1000.0),
	])
