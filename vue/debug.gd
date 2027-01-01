extends CanvasLayer
## F3, en mode dev : valeurs de la simulation.

const Casserole := preload("res://monde/casserole.gd")
const Feu := preload("res://monde/feu.gd")
const Jeu := preload("res://monde/jeu.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Planete := preload("res://vue/planete.gd")
const Recipient := preload("res://sim/recipient.gd")

@export var casserole: Casserole
@export var feu: Feu
@export var planete: Planete
@export var monde_bleu: MondeBleu
@export var jeu: Jeu

@onready var _texte: Label = $Texte


func _ready() -> void:
	_texte.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_F3 and ModeDev.actif:
		_texte.visible = not _texte.visible


func _process(_delta: float) -> void:
	_texte.visible = _texte.visible and ModeDev.actif
	if not _texte.visible:
		return
	if monde_bleu.visible:
		# À droite de la bande de pièces.
		_texte.position = Vector2(monde_bleu.largeur_bande_px() + 16.0, MondeBleu.BARRE_PX + 8.0)
		_texte.tab_stops = [130.0, 190.0, 130.0]  # largeurs des colonnes
		_texte.text = _lire_machine()
		return
	_texte.position = Vector2(16.0, 16.0)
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
		_lire_partie(),
	])


## La mine, le bateau et les machines posées.
func _lire_partie() -> String:
	var lignes: Array[String] = ["", "mine            %8.2f m d'eau" % jeu.mine.galerie.hauteur_m()]
	var machines := jeu.machines.duplicate()
	if jeu.bateau:
		var c := jeu.bateau.coque
		lignes.append("bateau          %8.2f m/s, %.0f kg, enfoncé de %.2f m" % [c.vitesse_m_s, c.masse_kg, c.enfoncement_m()])
		if jeu.bateau.machine:
			machines.append(jeu.bateau.machine)
	for m in machines:
		var p: MachinePosee = m.posee
		lignes.append("machine         %8.0f tr/min, %.2f bar, bois %.1f kg, eau %.1f kg, chaudière %.0f %%" % [
				absf(p.vitesse_rad_s()) * 60.0 / TAU, p.surpression_pa() / 1e5, p.bois_kg, p.eau_kg, p.niveau() * 100.0])
	return "\n".join(lignes)


func _lire_machine() -> String:
	var m := monde_bleu.mecanisme
	var lignes: Array[String] = ["images/s\t%.0f\ttemps\t%.0f %%" % [Engine.get_frames_per_second(), monde_bleu.ralenti * 100.0]]
	lignes.append("chaleur\t%.0f J\ttravail\t%.0f J" % [m.chaleur_j, m.travail_piston_j])
	lignes.append("eau montée\t%.1f kg\tvapeur\t%.3f kg" % [m.eau_montee_kg, m.gaz.eau_sortie_kg])
	var id: String = monde_bleu.survol.get("id", "")
	if not monde_bleu.plan.pieces.has(id):
		return "\n".join(lignes)
	var piece: Dictionary = monde_bleu.plan.pieces[id]
	lignes.append("")
	lignes.append(piece.type)
	for nom: String in piece:
		if not nom in ["type", "x", "y"]:
			lignes.append("%s\t%s" % [nom, String.num(piece[nom], 3) if piece[nom] is float else str(piece[nom])])
	if m.axe_de.has(id):
		var axe: int = m.axe_de[id]
		lignes.append("vitesse\t%.0f tr/min%s" % [m.axes.vitesse_rad_s[axe] * 60.0 / TAU, " bloqué" if m.axes.est_bloque(axe) else ""])
	if m.chaudieres.has(id):
		var c: Dictionary = m.chaudieres[id]
		lignes.append("pression\t%.2f sur %.1f bar" % [(c.chambre.pression_pa() - Recipient.PRESSION_ATM_PA) / 1e5, m.tenue_chaudiere_pa(id) / 1e5])
		lignes.append("eau\t%.2f kg à %.0f °C" % [c.chambre.eau_kg, c.chambre.temperature_k - 273.15])
		if c.get("paroi"):
			lignes.append("au plus mince\t%.2f mm" % (c.paroi.epaisseur_en(c.paroi.faible) * 1000.0))
			lignes.append("fente\t%.0f mm, %.1f cm²" % [c.paroi.longueur_fente_m() * 1000.0, c.paroi.trou_m2 * 1e4])
	if m.cylindres.has(id):
		var c: Dictionary = m.cylindres[id]
		lignes.append("pression\t%.2f sur %.1f bar" % [(c.chambre.pression_pa() - Recipient.PRESSION_ATM_PA) / 1e5, m.tenue_cylindre_pa(id) / 1e5])
	if m.foyers.has(id):
		lignes.append("puissance\t%.0f W" % m.foyers[id].puissance_w)
	if m.puits.has(id):
		lignes.append("eau\t%.1f kg à %.1f m" % [m.puits[id].eau_kg, m.hauteur_puits_m(id)])
	return "\n".join(lignes)
