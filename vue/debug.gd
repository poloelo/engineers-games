extends CanvasLayer
## F3 : valeurs de la simulation.

const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Planete := preload("res://vue/planete.gd")
const Recipient := preload("res://sim/recipient.gd")

@export var casserole: Casserole
@export var feu: Feu
@export var planete: Planete
@export var monde_bleu: MondeBleu

@onready var _texte: Label = $Texte


func _ready() -> void:
	_texte.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F3:
		_texte.visible = not _texte.visible


func _process(_delta: float) -> void:
	if not _texte.visible:
		return
	if monde_bleu.visible:
		# Entre la chaudière et le treuil, là où le plan est vide.
		_texte.position.x = 0.29 * get_viewport().get_visible_rect().size.x
		_texte.tab_stops = [130.0, 190.0, 130.0]  # largeurs des colonnes
		_texte.text = _lire_machine()
		return
	_texte.position.x = 16.0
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


func _lire_machine() -> String:
	var m := monde_bleu.machine
	return "\n".join([
		"vitesse\t%.0f tr/min\tdiamètre\t%.0f mm" % [m.vitesse_rad_s * 60.0 / TAU, m.diametre_m * 1000.0],
		"poids\t%.0f kg à %.2f m\tcourse\t%.0f mm" % [m.poids_kg, m.hauteur_poids_m(), m.course_m * 1000.0],
		"feu\t%.0f W\tcalage\t%.0f °" % [m.chaudiere.puissance_w, rad_to_deg(m.calage_rad)],
		"chaudière\t%.2f sur %.1f bar\trayon volant\t%.0f mm" % [m.surpression_chaudiere_pa() / 1e5, m.tenue_chaudiere_pa() / 1e5, m.rayon_volant_m * 1000.0],
		"cylindre\t%.2f sur %.1f bar\tchaleur reçue\t%.0f J" % [m.surpression_cylindre_pa() / 1e5, m.tenue_cylindre_pa() / 1e5, m.chaudiere.energie_recue_j],
		"eau\t%.2f kg à %.0f °C\ttravail piston\t%.0f J" % [m.chaudiere.eau_kg, m.chaudiere.temperature_k - 273.15, m.travail_piston_j],
		"fuite du joint\t%.2f g/s\ttravail main\t%.0f J" % [m.debit_fuite_joint_kg_s * 1000.0, m.travail_main_j],
		"images/s\t%.0f\tfrottements\t%.0f J" % [Engine.get_frames_per_second(), m.frottement_j],
	])
