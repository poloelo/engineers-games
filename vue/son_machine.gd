extends AudioStreamPlayer
## Le son du monde bleu : souffle de l'échappement et des fuites, eau qui bout, poids qui touche le sol.

const Synthese := preload("res://vue/synthese.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Chambre := preload("res://sim/chambre.gd")

const A_TRAVERS_LA_TOLE := 0.1  # part des bulles qu'on entend, la chaudière étant fermée

# À 1 bar, un jet fait des dizaines de décibels de plus que la fuite d'une casserole : sans
# cette baisse, réglée à l'oreille, tout sature et on n'entend plus les coups d'échappement.
const NIVEAU_JET := 7.0e-9

@export var monde: MondeBleu

var synthese := Synthese.new()
var _sortie: AudioStreamGeneratorPlayback
var _hauteur_m := 0.0


func _ready() -> void:
	var generateur := AudioStreamGenerator.new()
	generateur.mix_rate = Synthese.FREQUENCE_HZ
	generateur.buffer_length = 0.08
	synthese.niveau_jet = NIVEAU_JET
	stream = generateur


func _process(_delta: float) -> void:
	if playing != monde.visible:
		playing = monde.visible
		_sortie = get_stream_playback() if playing else null
	if not playing:
		return
	var m := monde.machine
	var fuites := m.debit_fuite_joint_kg_s + (m.debit_trou_kg_s if m.chaudiere_eclatee else 0.0)
	var cylindre := m.debit_fuite_piston_kg_s + (0.0 if m.chaudiere_eclatee else m.debit_trou_kg_s)
	var total := absf(m.debit_echappement_kg_s) + absf(fuites) + absf(cylindre)
	synthese.debit_kg_s = total
	# Pression moyenne derrière ces trois souffles, chacun compté selon son débit.
	synthese.surpression_pa = (absf(m.debit_echappement_kg_s) * m.surpression_echappement_pa
			+ absf(fuites) * m.surpression_chaudiere_pa()
			+ absf(cylindre) * m.surpression_cylindre_pa()) / maxf(1e-9, total)
	synthese.puissance_bulles_w = m.chaudiere.puissance_bulles_w * A_TRAVERS_LA_TOLE
	synthese.sous_ebullition_k = maxf(0.0, Chambre.temperature_ebullition_k(m.chaudiere.pression_pa()) - m.chaudiere.temperature_k)
	var hauteur := m.hauteur_poids_m()
	if hauteur == 0.0 and _hauteur_m > 0.0:
		synthese.frapper(absf(m.vitesse_rad_s) * m.CORDE_M_PAR_RAD)
	_hauteur_m = hauteur
	_sortie.push_buffer(synthese.generer(_sortie.get_frames_available()))
