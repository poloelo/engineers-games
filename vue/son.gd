extends AudioStreamPlayer3D
## Envoie à la carte son ce que calcule synthese.gd d'après la casserole et le couvercle.

const Casserole := preload("res://monde/casserole.gd")
const Synthese := preload("res://vue/synthese.gd")

const RESONANCE_LIBRE_S := 0.25
const RESONANCE_POSE_S := 0.08  # le bord de la casserole étouffe
const MASSE_COUVERCLE_KG := 0.5

@export var casserole: Casserole

var synthese := Synthese.new()
var _sortie: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generateur := AudioStreamGenerator.new()
	generateur.mix_rate = Synthese.FREQUENCE_HZ
	generateur.buffer_length = 0.08
	stream = generateur
	play()
	_sortie = get_stream_playback()
	casserole.couvercle.choc.connect(synthese.frapper)


func _process(_delta: float) -> void:
	global_position = casserole.global_position
	lire_casserole()
	_sortie.push_buffer(synthese.generer(_sortie.get_frames_available()))


func lire_casserole() -> void:
	var r := casserole.recipient
	synthese.debit_kg_s = casserole.debit_gaz_kg_s
	synthese.surpression_pa = r.pression_pa() - r.PRESSION_ATM_PA
	synthese.puissance_bulles_w = r.puissance_bulles_w
	synthese.sous_ebullition_k = maxf(0.0, r.temperature_ebullition_k(r.pression_pa()) - r.temperature_k)
	synthese.amortissement_s = RESONANCE_LIBRE_S
	if casserole.couvercle_pose:
		# Une pierre posée dessus étouffe encore plus.
		synthese.amortissement_s = RESONANCE_POSE_S * sqrt(MASSE_COUVERCLE_KG / casserole.sim_couvercle.masse_kg)
