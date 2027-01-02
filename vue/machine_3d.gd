extends Node3D
## Une machine posée, en volumes simples. Enfant de monde/machine.gd ; tout est lu dans la simulation.

const Machine := preload("res://monde/machine.gd")
const Pieces := preload("res://sim/pieces.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Pieces3D := preload("res://vue/pieces_3d.gd")
const Formes := preload("res://monde/formes.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const HautParleur := preload("res://vue/haut_parleur.gd")
const VueCasseur := preload("res://vue/casseur.gd")

const FONTE := Color(0.25, 0.26, 0.28)
const CHEMINEE := Vector3(0.21, 0.5, -0.1)  # du milieu du foyer à celui de sa cheminée
const VUE_M := 120.0  # plus loin, le détail des pièces ne se voit plus
const JAUGE_HAUT_M := 0.5  # de la soute de bois et du tonneau d'eau

var machine: Machine
var _pieces := Pieces3D.new()
var _sauf := {}  # les roues d'un chariot : voir vue/chariot.gd
var _flammes := {}  # foyer -> sa place
var _bois: MeshInstance3D
var _eau: MeshInstance3D
var _niveau: MeshInstance3D
var _fumee: CPUParticles3D
var _vapeur: CPUParticles3D
var _son := HautParleur.new()


func _init(m: Machine) -> void:
	machine = m


func _ready() -> void:
	var plan := machine.posee.plan
	var base := machine.cadre.size
	# Le bâti : un plancher, aussi profond que la machine.
	_boite(self, Vector3(base.x, 0.06, machine.profond.y - machine.profond.x - 0.05), Formes.BOIS, Vector3(0.0, machine.plancher_m + 0.03, 0.5 * (machine.profond.x + machine.profond.y)))
	for id: String in plan.pieces:
		if machine.chariot and plan.pieces[id].type in ["roue", "rateau", "plateau"]:
			_sauf[id] = true
		else:
			_batir(id, plan.pieces[id])
	for id: String in machine.posee.mecanisme.manettes:
		_pieces.z_de[id] = machine.profond.y + Machine.MANETTE_Z_M
	for id: String in machine.posee.mecanisme.prises:
		_pieces.z_de[id] = machine.profond.y + Machine.MANETTE_Z_M
	_pieces.carter = true
	_pieces.position = machine.place(Vector2.ZERO)
	add_child(_pieces)
	if machine.casseur:
		add_child(VueCasseur.new(machine))
	_batir_jauges()
	_fumee = _bouffees(Color(0.4, 0.4, 0.4, 0.16), 0.11, 2.0)
	_vapeur = _bouffees(Color(1.0, 1.0, 1.0, 0.4), 0.09, 0.8)
	_son.set_script(preload("res://vue/son_dehors.gd"))
	_son.machine = machine
	add_child(_son)


func _boite(parent: Node3D, taille: Vector3, couleur: Color, ou := Vector3.ZERO) -> MeshInstance3D:
	return Formes.boite(parent, taille, couleur, Transform3D(Basis(), ou), false)


## Du bas du bâti jusqu'à cette hauteur. large : le long du plan, et en profondeur.
func _poteau(large: Vector2, x: float, haut_m: float, z: float, couleur := Formes.BOIS) -> void:
	var long := maxf(0.05, haut_m - machine.plancher_m)
	_boite(self, Vector3(large.x, long, large.y), couleur, Vector3(x, machine.plancher_m + 0.5 * long, z))


## Ce qui porte les pièces : un poteau derrière chaque axe et chaque pièce électrique, des pieds sous le feu et sous les manettes.
func _batir(id: String, piece: Dictionary) -> void:
	var ici := machine.place(Pieces.position(piece), Pieces.profondeur_m(piece))
	if piece.type in Pieces.TOURNANTES:
		# Un seul par axe, derrière sa pièce la plus loin.
		var arriere := MondeBleu.epaisseur_m(piece).x + ici.z
		for autre: Dictionary in machine.posee.plan.pieces.values():
			if autre.type in Pieces.TOURNANTES and not (machine.chariot and autre.type == "roue") and Pieces.position(autre).distance_to(Pieces.position(piece)) < Pieces.MEME_AXE_M:
				if MondeBleu.epaisseur_m(autre).x + Pieces.profondeur_m(autre) < arriere:
					return
		if ici.y > machine.plancher_m + 0.1:
			_poteau(Vector2(0.05, 0.05), ici.x, ici.y + 0.015, arriere - 0.05)
		return
	match piece.type:
		"foyer":
			_flammes[id] = ici
			if ici.y > machine.plancher_m + 0.15:
				for x: float in [-0.13, 0.13]:
					_poteau(Vector2(0.05, 0.25), ici.x + x, ici.y - 0.04, ici.z, Formes.PIERRE)
			_boite(self, Vector3(0.09, 0.9, 0.09), FONTE, ici + CHEMINEE)
		"cylindre":
			_poteau(Vector2(0.05, 0.1), ici.x + 0.05, ici.y, ici.z)
		"ampoule", "pile", "interrupteur":
			_poteau(Vector2(0.04, 0.03), ici.x, ici.y + 0.04, ici.z - 0.06)
		"trou_fil":
			_poteau(Vector2(0.05, 0.03), ici.x, ici.y, machine.profond.y + Machine.MANETTE_Z_M - 0.03)
		"trou_levier":
			# Un support devant le bâti, qu'on voit de loin.
			var z := machine.profond.y + Machine.MANETTE_Z_M
			_poteau(Vector2(0.05, 0.05), ici.x, ici.y - Pieces.MANETTE_PIED_M, z)


## La soute de bois, le tonneau d'eau, le tube de niveau et le manomètre. Sans feu ni chaudière, il n'y a rien à remplir.
func _batir_jauges() -> void:
	if machine.posee.mecanisme.foyers.is_empty() and machine.posee.mecanisme.chaudieres.is_empty():
		return
	var x := machine.cote_soute * (0.5 * machine.cadre.size.x + 0.2)
	_boite(self, Vector3(0.24, 0.04, 0.3), FONTE, Vector3(x, machine.plancher_m + 0.02, 0.1))
	_bois = _boite(self, Vector3(0.22, 1.0, 0.28), Formes.BOIS, Vector3(x, 0.0, 0.1))
	_boite(self, Vector3(0.24, 0.04, 0.3), FONTE, Vector3(x, machine.plancher_m + 0.02, -0.25))
	_eau = _boite(self, Vector3(0.22, 1.0, 0.28), Formes.EAU, Vector3(x, 0.0, -0.25))
	for id: String in machine.posee.mecanisme.chaudieres:
		var piece: Dictionary = machine.posee.plan.pieces[id]
		var ici := machine.place(Pieces.position(piece), Pieces.profondeur_m(piece))
		_boite(self, Vector3(0.03, 2.0 * piece.rayon_m, 0.01), Color(0.1, 0.1, 0.1), ici + Vector3(0.0, 0.0, piece.rayon_m + 0.01))
		_niveau = _boite(self, Vector3(0.02, 1.0, 0.012), Color(0.3, 0.6, 1.0), ici + Vector3(0.0, 0.0, piece.rayon_m + 0.012))
		_niveau.set_meta("bas", ici.y - piece.rayon_m)
		_niveau.set_meta("haut", 2.0 * piece.rayon_m)


func _bouffees(couleur: Color, rayon: float, duree: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var boule := SphereMesh.new()
	boule.radius = rayon
	boule.height = 2.0 * rayon
	boule.radial_segments = 8
	boule.rings = 4
	p.mesh = boule
	p.material_override = Formes.matiere(couleur)
	p.amount = 24
	p.lifetime = duree
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.0
	p.gravity = Vector3.ZERO
	p.emitting = false
	add_child(p)
	return p


func _process(_delta: float) -> void:
	var posee := machine.posee
	var m := posee.mecanisme
	var camera := get_viewport().get_camera_3d()
	_pieces.visible = camera == null or camera.global_position.distance_to(global_position) < VUE_M
	if _pieces.visible:
		_pieces.suivre(posee.plan, m, _sauf)
	var chauffe := 0.0
	for id: String in _flammes:
		chauffe += m.foyers[id].puissance_w
		_fumee.position = _flammes[id] + CHEMINEE + Vector3(0.0, 0.5, 0.0)
	_fumee.emitting = chauffe > 100.0
	var souffle := m.gaz.souffle()
	_vapeur.emitting = souffle[0] > 1e-6
	for id: String in m.tiroirs:
		_vapeur.position = machine.place(Pieces.attache(posee.plan, id, "echappement"), Pieces.profondeur_m(posee.plan.pieces[id]))
	if _bois == null:
		return
	_remplir(_bois, posee.bois_kg / MachinePosee.RESERVE_MAX_KG)
	_remplir(_eau, posee.eau_kg / MachinePosee.RESERVE_MAX_KG)
	if _niveau:
		var h: float = maxf(0.001, _niveau.get_meta("haut") * clampf(posee.niveau(), 0.0, 1.0))
		_niveau.scale.y = h
		_niveau.position.y = _niveau.get_meta("bas") + 0.5 * h


func _remplir(tas: MeshInstance3D, part: float) -> void:
	tas.visible = part > 0.001
	tas.scale.y = maxf(0.001, JAUGE_HAUT_M * part)
	tas.position.y = machine.plancher_m + 0.04 + 0.5 * tas.scale.y
