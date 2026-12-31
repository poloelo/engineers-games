extends AudioStreamPlayer3D
## Envoie à la carte son ce que calcule synthese.gd. Les scripts dérivés disent quoi écouter.

const Synthese := preload("res://vue/synthese.gd")

const PORTEE_M := 60.0

var synthese := Synthese.new()
var _sortie: AudioStreamGeneratorPlayback


func _ready() -> void:
	var generateur := AudioStreamGenerator.new()
	generateur.mix_rate = Synthese.FREQUENCE_HZ
	generateur.buffer_length = 0.08
	stream = generateur
	play()
	_sortie = get_stream_playback()
	set_process(DisplayServer.get_name() != "headless")  # sans fenêtre, personne n'écoute


func _process(_delta: float) -> void:
	lire()
	# Le calcul du son coûte cher : ce qu'on n'entend pas se tait.
	var oreille := get_viewport().get_camera_3d()
	if oreille and oreille.global_position.distance_to(global_position) > PORTEE_M:
		return
	_sortie.push_buffer(synthese.generer(_sortie.get_frames_available()))


## Copie dans la synthèse les grandeurs simulées du moment.
func lire() -> void:
	pass
