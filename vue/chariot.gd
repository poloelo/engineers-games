extends Node3D
## Le châssis d'un chariot : ses roues, leurs essieux, le plancher du conducteur et sa barre.
## Enfant de monde/chariot.gd ; tout est lu dedans.

const Chariot := preload("res://monde/chariot.gd")
const Pieces3D := preload("res://vue/pieces_3d.gd")
const Solides := preload("res://vue/solides.gd")
const Roulage := preload("res://sim/roulage.gd")

const BARRE_HAUT_M := 0.95

var chariot: Chariot
var _roues: Array[Dictionary] = []  # {pivot, tourne}
var _essieux: Array[MeshInstance3D] = []  # un par paire
var _volant := Node3D.new()


func _init(c: Chariot) -> void:
	chariot = c


func _ready() -> void:
	for r in chariot.roues:
		var pivot := Node3D.new()
		var tourne := Node3D.new()
		pivot.add_child(tourne)
		add_child(pivot)
		Pieces3D.roue_de_charron(tourne, r.rayon_m)
		if r.directrice:
			Pieces3D.fourche(pivot, r.rayon_m)
		_roues.append({"pivot": pivot, "tourne": tourne})
	for i in chariot.roues.size() / 2:
		_essieux.append(Solides.boite(self, Vector3(0.05, 0.05, 1.0), Solides.fonte()))
	# Deux longerons sous la machine, du siège à l'avant.
	var s := chariot.siege.position
	var devant := chariot.avant * 0.5 * chariot.machine.cadre.size.x
	for cote: float in [-0.3, 0.3]:
		Solides.boite(self, Vector3(absf(devant - s.x) + 0.3, 0.07, 0.05), Solides.bois(), Vector3(0.5 * (devant + s.x), s.y - 0.07, s.z + cote))
	Solides.boite(self, Vector3(0.55, 0.04, 0.75), Solides.bois_clair(), s - Vector3(0.0, 0.02, 0.0))
	var pied := s + Vector3(chariot.avant * 0.22, 0.0, 0.0)
	Solides.boite(self, Vector3(0.035, BARRE_HAUT_M, 0.035), Solides.fonte(), pied + Vector3(0.0, 0.5 * BARRE_HAUT_M, 0.0))
	add_child(_volant)
	_volant.position = pied + Vector3(0.0, BARRE_HAUT_M, 0.0)
	Solides.couronne(_volant, Solides.cercle(0.16, 32), 0.14, -0.01, 0.01, Solides.bois()).rotation.x = 0.5 * PI
	for i in 3:
		var b := Basis(Vector3.UP, i * TAU / 3.0)
		Solides.boite(_volant, Vector3(0.15, 0.012, 0.016), Solides.laiton(), b * Vector3(0.075, 0.0, 0.0), b)


func _process(_delta: float) -> void:
	var m := chariot.machine.posee.mecanisme
	for i in _roues.size():
		var r := chariot.roues[i]
		_roues[i].pivot.position = r.place + Vector3.UP * (r.plie_m - Roulage.DEBAT_M)
		_roues[i].pivot.rotation.y = r.braque_rad
		_roues[i].tourne.rotation.z = m.axes.angle_rad[m.roues_sol[r.id].axe]
		if r.directrice:
			_volant.rotation.y = 4.0 * r.braque_rad
	for i in _essieux.size():
		Solides.entre(_essieux[i], _roues[2 * i].pivot.position, _roues[2 * i + 1].pivot.position)
