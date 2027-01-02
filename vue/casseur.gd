extends Node3D
## Les toupies d'une machine posée : le bras, qui coulisse, son ressort et le rouleau. Enfant de monde/machine.gd.
## Et le grondement des dents dans la roche. Tout est lu dans monde/casseur.gd et dans la simulation.

const Machine := preload("res://monde/machine.gd")
const Pieces3D := preload("res://vue/pieces_3d.gd")
const Solides := preload("res://vue/solides.gd")
const Foreuse := preload("res://sim/foreuse.gd")

const LARGE_BRAS_M := 0.1
const SPIRES := 12

var machine: Machine
var _toupies: Array[Dictionary] = []  # {bras, coulisse, rouleau, spires}


func _init(m: Machine) -> void:
	machine = m


func _ready() -> void:
	for t in machine.casseur.toupies:
		var piece: Dictionary = machine.posee.plan.pieces[t.id]
		var bras := Node3D.new()
		var coulisse := Node3D.new()
		var rouleau := Node3D.new()
		add_child(bras)
		bras.add_child(coulisse)
		coulisse.add_child(rouleau)
		bras.position = t.pivot
		var court: float = piece.bras_m - Foreuse.COURSE_M
		# Deux bras, un de chaque côté du rouleau, et les tiges qui en sortent.
		for cote: float in [-1.0, 1.0]:
			var z := cote * (0.5 * Foreuse.LARGE_M + 0.07)
			Solides.boite(bras, Vector3(court, 0.1, LARGE_BRAS_M), Solides.bois(), Vector3(0.5 * court, 0.0, z))
			Solides.boite(coulisse, Vector3(Foreuse.COURSE_M + 0.1, 0.05, 0.05), Solides.fonte(), Vector3(-0.5 * (Foreuse.COURSE_M + 0.1), 0.0, z))
			Solides.rondin(coulisse, 0.05, 0.06, Solides.fonte(), Vector3(0.0, 0.0, z), Pieces3D.ROTATION_AVANT)
		Solides.boite(bras, Vector3(0.08, 0.08, Foreuse.LARGE_M + 0.2), Solides.bois(), Vector3(maxf(0.1, court - piece.tete_m - 0.06), 0.0, 0.0))
		Solides.rondin(bras, 0.03, Foreuse.LARGE_M + 0.26, Solides.fonte(), Vector3.ZERO, Pieces3D.ROTATION_AVANT)
		Pieces3D.rouleau_a_dents(rouleau, piece.tete_m, Foreuse.LARGE_M)
		var spires: Array[Node3D] = []
		for cote: float in [-1.0, 1.0]:
			for i in SPIRES:
				var s := Solides.couronne(bras, Solides.cercle(0.05, 20), 0.038, -0.005, 0.005, Solides.laiton())
				s.basis = Basis(Vector3.UP, 0.5 * PI)
				s.position.z = cote * (0.5 * Foreuse.LARGE_M + 0.07)
				spires.append(s)
		_toupies.append({"bras": bras, "coulisse": coulisse, "rouleau": rouleau, "spires": spires, "court": court})


func _process(_delta: float) -> void:
	var m := machine.posee.mecanisme
	for k in _toupies.size():
		var v := _toupies[k]
		var t := machine.casseur.toupies[k]
		var u := machine.casseur.sens_du_bras(t)
		v.bras.rotation.z = atan2(u.y, u.x)
		v.coulisse.position.x = v.court + t.sort_m
		v.rouleau.rotation.z = m.axes.angle_rad[m.toupies[t.id].axe] - v.bras.rotation.z
		for i in v.spires.size():
			v.spires[i].position.x = v.court + float(t.sort_m) * (i % SPIRES) / (SPIRES - 1.0) * 0.95
