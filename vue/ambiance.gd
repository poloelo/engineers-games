extends Node
## Fond sonore : le vent dans l'herbe, plus fort quand le vent monte.
## Boucle d'une minute, fabriquée par synthèse.

const Herbe := preload("res://vue/herbe.gd")
const VENT_DE_REFERENCE_M_S := 4.0  # vent.ogg est joué tel quel à cette vitesse

@export var herbe: Herbe
@export var niveau_vent_db := -9.0

var _vent: AudioStreamPlayer


func _ready() -> void:
	_vent = _lancer(preload("res://vue/sons/vent.ogg"), niveau_vent_db)


func _process(_delta: float) -> void:
	# Pression sonore supposée proportionnelle au carré de la vitesse du vent.
	var gain := pow(herbe.vent_m_s / VENT_DE_REFERENCE_M_S, 2.0)
	_vent.volume_db = minf(0.0, niveau_vent_db + linear_to_db(maxf(gain, 1e-4)))


func _lancer(son: AudioStreamOggVorbis, niveau_db: float) -> AudioStreamPlayer:
	son.loop = true
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = son
	lecteur.volume_db = niveau_db
	add_child(lecteur)
	lecteur.play()
	return lecteur
