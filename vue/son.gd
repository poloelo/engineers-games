extends AudioStreamPlayer3D
## Son calculé : un souffle dont la force suit le débit de gaz, et un tintement à chaque choc
## du couvercle, d'autant plus fort que le choc est rapide.

const Casserole := preload("res://monde/casserole.gd")

const FREQUENCE_HZ := 22050.0
const SOUFFLE_PAR_KG_S := 60.0
const SOUFFLE_MAX := 0.25
const TINTEMENT_PAR_M_S := 1.5
const TINTEMENT_MAX := 0.7
const MODES_HZ: Array[float] = [1130.0, 2710.0, 4380.0]
const AMORTISSEMENT_S := 0.05

@export var casserole: Casserole

var _souffle := 0.0
var _bruit := 0.0
var _tintement := 0.0
var _temps_s := 0.0
var _sortie: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generateur := AudioStreamGenerator.new()
	generateur.mix_rate = FREQUENCE_HZ
	generateur.buffer_length = 0.08
	stream = generateur
	play()
	_sortie = get_stream_playback()
	casserole.couvercle.choc.connect(_on_choc)


func _on_choc(vitesse_m_s: float) -> void:
	var force := minf(TINTEMENT_MAX, vitesse_m_s * TINTEMENT_PAR_M_S)
	if force > _tintement:
		_tintement = force
		_temps_s = 0.0


func _process(_delta: float) -> void:
	global_position = casserole.global_position
	var cible := minf(SOUFFLE_MAX, absf(casserole.debit_gaz_kg_s) * SOUFFLE_PAR_KG_S)
	var declin := exp(-1.0 / (AMORTISSEMENT_S * FREQUENCE_HZ))
	for i in _sortie.get_frames_available():
		_souffle += (cible - _souffle) * 0.005
		_bruit += (randf_range(-1.0, 1.0) - _bruit) * 0.4
		var son := _bruit * _souffle
		if _tintement > 0.0005:
			_temps_s += 1.0 / FREQUENCE_HZ
			_tintement *= declin
			for mode in MODES_HZ:
				son += sin(TAU * mode * _temps_s) * _tintement / MODES_HZ.size()
		else:
			_tintement = 0.0
		_sortie.push_frame(Vector2(son, son))
