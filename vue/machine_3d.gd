extends Node3D
## Une machine posée, en volumes simples. Enfant de monde/machine.gd ; tout est lu dans la simulation.

const Machine := preload("res://monde/machine.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Moteur := preload("res://sim/machine_vapeur.gd")
const Formes := preload("res://monde/formes.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const HautParleur := preload("res://vue/haut_parleur.gd")

const FONTE := Color(0.25, 0.26, 0.28)
const FEU := Color(1.0, 0.5, 0.12, 0.85)
const JAUGE_M := 0.07
const JAUGE_MAX_PA := 1.0e6
const JAUGE_HAUT_M := 0.5  # de la soute de bois et du tonneau d'eau

var machine: Machine
var _roues := {}  # pièce tournante -> son node
var _pistons := {}
var _flammes := {}
var _bielles: Array[Dictionary] = []
var _leviers := {}  # manette, robinet ou frein -> ce qui bouge avec son levier
var _aiguille: Node3D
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
	# Le bâti : une poutre au sol, et un poteau derrière chaque axe.
	_boite(self, Vector3(base.x, 0.06, 0.35), Formes.BOIS, Vector3(0.0, 0.03, 0.0))
	for id: String in plan.pieces:
		_batir(id, plan.pieces[id])
	for lien: Dictionary in plan.liens.values():
		var nature := plan.nature(lien.de, lien.port_de)
		if nature == "gaz":
			var a := machine.place(Pieces.attache(plan, lien.de, lien.port_de))
			var b := machine.place(Pieces.attache(plan, lien.vers, lien.port_vers) if lien.vers else Vector2(lien.x, lien.y))
			_entre(_boite(self, Vector3(0.03, 0.03, 1.0), Formes.CUIVRE), a, b)
		elif nature in ["pousse", "tourne"]:
			var tige_de: bool = lien.port_de == "tige"
			_bielles.append({"tige": lien.de if tige_de else lien.vers, "roue": lien.vers if tige_de else lien.de,
					"noeud": _boite(self, Vector3(0.025, 0.025, 1.0), FONTE)})
		elif nature in ["bras", "levier"]:
			var bouts: Array[Vector3] = []
			for bout: Array in [[lien.de, lien.port_de], [lien.vers, lien.port_vers]]:
				var z := Machine.MANETTE_Z_M - 0.04 if plan.pieces[bout[0]].type == "trou_levier" else 0.07
				bouts.append(machine.place(Pieces.attache(plan, bout[0], bout[1]), z))
			_entre(_boite(self, Vector3(0.012, 0.012, 1.0), FONTE), bouts[0], bouts[1])
	_batir_jauges()
	_fumee = _bouffees(Color(0.4, 0.4, 0.4, 0.16), 0.11, 2.0)
	_vapeur = _bouffees(Color(1.0, 1.0, 1.0, 0.4), 0.09, 0.8)
	_son.set_script(preload("res://vue/son_dehors.gd"))
	_son.machine = machine
	add_child(_son)


func _boite(parent: Node3D, taille: Vector3, couleur: Color, ou := Vector3.ZERO) -> MeshInstance3D:
	return Formes.boite(parent, taille, couleur, Transform3D(Basis(), ou), false)


## Un disque face à la vue, sur son axe.
func _disque(parent: Node3D, rayon: float, epais: float, couleur: Color, z := 0.0) -> void:
	Formes.rond(parent, rayon, epais, couleur, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.0, z)), false)


func _entre(noeud: Node3D, a: Vector3, b: Vector3) -> void:
	var trajet := b - a
	noeud.visible = trajet.length() > 0.002
	if noeud.visible:
		var cote := Vector3.BACK if absf(trajet.normalized().z) < 0.9 else Vector3.UP
		noeud.transform = Transform3D(Basis.looking_at(trajet.normalized(), cote).scaled_local(Vector3(1.0, 1.0, trajet.length())), 0.5 * (a + b))


func _batir(id: String, piece: Dictionary) -> void:
	var ici := machine.place(Pieces.position(piece))
	if piece.type in Pieces.TOURNANTES:
		var roue := Node3D.new()
		roue.position = ici
		add_child(roue)
		_roues[id] = roue
		var r := Pieces.rayon_m(piece)
		match piece.type:
			"volant":
				_disque(roue, r, 0.05, Formes.PIERRE, -0.12)
				_disque(roue, 0.75 * r, 0.054, Color(0.4, 0.4, 0.42), -0.12)
				_boite(roue, Vector3(1.9 * r, 0.03, 0.06), Formes.BOIS, Vector3(0.0, 0.0, -0.12))
			"engrenage", "poulie", "embrayage":
				_disque(roue, r, 0.03, Formes.BOIS.lightened(0.15), -0.05)
				_boite(roue, Vector3(1.8 * r, 0.02, 0.035), Formes.BOIS, Vector3(0.0, 0.0, -0.05))
			"manivelle":
				var bras := _boite(roue, Vector3(r, 0.03, 0.03), FONTE, Vector3.ZERO)
				bras.transform = Transform3D(Basis(Vector3.BACK, piece.phase_rad), Basis(Vector3.BACK, piece.phase_rad) * Vector3(0.5 * r, 0.0, 0.0))
			"roue_pales":
				_disque(roue, 0.72 * r, 0.04, Formes.BOIS, 0.02)
				for i in 12:
					var tour := Basis(Vector3.BACK, i * TAU / 12.0)
					_boite(roue, Vector3(0.28 * r, 0.012, 0.09), Formes.BOIS.lightened(0.15)).transform = Transform3D(tour, tour * Vector3(0.86 * r, 0.0, 0.02))
			"cliquet", "sirene":
				_disque(roue, r, 0.01, Formes.CUIVRE, 0.05)
			"frein":
				_disque(roue, r, 0.012, FONTE.lightened(0.2), 0.05)
				var machoires := Node3D.new()
				machoires.position = ici
				add_child(machoires)
				for y: float in [-1.0, 1.0]:
					_boite(machoires, Vector3(1.2 * r, 0.025, 0.05), Formes.BOIS, Vector3(0.0, y * (r + 0.014), 0.05))
				_leviers[id] = machoires
			"regulateur":
				_boite(roue, Vector3(0.18, 0.012, 0.012), FONTE, Vector3(0.0, 0.0, 0.07))
				for x: float in [-0.09, 0.09]:
					_boite(roue, Vector3(0.035, 0.035, 0.035), Formes.CUIVRE, Vector3(x, 0.0, 0.07))
			"excentrique":
				_disque(roue, 0.02, 0.03, Formes.CUIVRE, 0.04)
		_disque(roue, 0.016, 0.4, FONTE, -0.05)
		if ici.y > 0.1:
			_boite(self, Vector3(0.05, ici.y, 0.05), Formes.BOIS, Vector3(ici.x, 0.5 * ici.y, -0.22))
		return
	match piece.type:
		"foyer":
			var f := Pieces.FOYER_M
			_boite(self, Vector3(f.x, f.y, 0.3), FONTE, ici)
			var feu := _boite(self, Vector3(f.x * 0.7, f.y * 0.6, 0.02), FEU, ici + Vector3(0.0, 0.0, 0.155))
			feu.material_override = StandardMaterial3D.new()
			feu.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_flammes[id] = feu
			if ici.y > 0.15:
				for x: float in [-0.13, 0.13]:
					_boite(self, Vector3(0.05, ici.y, 0.25), Formes.PIERRE, Vector3(ici.x + x, 0.5 * ici.y - 0.04, 0.0))
			_boite(self, Vector3(0.09, 0.9, 0.09), FONTE, ici + Vector3(0.5 * f.x + 0.05, 0.5, -0.1))
		"chaudiere", "forgee":
			Formes.rond(self, piece.rayon_m, Pieces.longueur_chaudiere_m(piece), Formes.CUIVRE, Transform3D(Basis(Vector3.BACK, PI / 2.0), ici), false)
		"soupape":
			_boite(self, Vector3(0.03, 0.08, 0.03), Formes.CUIVRE, ici + Vector3(0.0, 0.04, 0.0))
		"robinet":
			_boite(self, Vector3(0.08, 0.035, 0.035), Formes.CUIVRE, ici)
			_leviers[id] = Node3D.new()
			_leviers[id].position = ici + Vector3(0.0, 0.0, 0.025)
			add_child(_leviers[id])
			_boite(_leviers[id], Vector3(0.05, 0.01, 0.01), FONTE, Vector3(0.025, 0.0, 0.0))
		"trou_levier":
			# Un support devant le bâti, et un levier à boule rouge qu'on voit de loin.
			var pied := ici + Vector3(0.0, -Pieces.MANETTE_PIED_M, Machine.MANETTE_Z_M)
			_boite(self, Vector3(0.05, 0.05, Machine.MANETTE_Z_M + 0.02), FONTE, Vector3(pied.x, pied.y, 0.5 * Machine.MANETTE_Z_M))
			_boite(self, Vector3(0.05, maxf(0.05, pied.y), 0.05), Formes.BOIS, Vector3(pied.x, 0.5 * pied.y, 0.0))
			_leviers[id] = Node3D.new()
			_leviers[id].position = pied + Vector3(0.0, 0.0, 0.03)
			add_child(_leviers[id])
			_boite(_leviers[id], Vector3(0.016, 0.1, 0.016), FONTE, Vector3(0.0, 0.05, 0.0))
			var boule := SphereMesh.new()
			boule.radius = 0.024
			boule.height = 0.048
			Formes.montrer(_leviers[id], boule, Color(0.75, 0.16, 0.1), Transform3D(Basis(), Vector3(0.0, 0.11, 0.0)))
		"sifflet":
			Formes.rond(self, 0.016, piece.longueur_m, Formes.CUIVRE, Transform3D(Basis(), ici + Vector3(0.0, 0.03 + 0.5 * piece.longueur_m, 0.0)), false)
			_boite(self, Vector3(0.01, 0.03, 0.01), FONTE, ici + Vector3(0.0, 0.015, 0.0))
		"cylindre", "tiroir":
			var u := Pieces.direction(machine.posee.plan, id)
			var sens := Vector3(u.x, u.y, 0.0)
			if piece.type == "tiroir":
				_entre(_boite(self, Vector3(0.05, 0.05, 1.0), Formes.CUIVRE), ici - sens * 0.18, ici + sens * 0.075)
				return
			var long: float = 1.1 * piece.course_m + 0.04
			var tour := Basis(Quaternion(Vector3.UP, sens)) if sens.y > -0.99 else Basis(Vector3.RIGHT, PI)
			Formes.rond(self, 0.5 * piece.diametre_m, long, Formes.CUIVRE, Transform3D(tour, ici + sens * 0.5 * long), false)
			_boite(self, Vector3(0.05, maxf(0.05, ici.y), 0.1), Formes.BOIS, Vector3(ici.x + 0.05, 0.5 * ici.y, 0.0))
			_pistons[id] = _boite(self, Vector3(0.02, 0.02, 1.0), FONTE)


## La soute de bois, le tonneau d'eau, le tube de niveau et le manomètre.
func _batir_jauges() -> void:
	var x := -0.5 * machine.cadre.size.x - 0.2
	_boite(self, Vector3(0.24, 0.04, 0.3), FONTE, Vector3(x, 0.02, 0.1))
	_bois = _boite(self, Vector3(0.22, 1.0, 0.28), Formes.BOIS, Vector3(x, 0.0, 0.1))
	_boite(self, Vector3(0.24, 0.04, 0.3), FONTE, Vector3(x, 0.02, -0.25))
	_eau = _boite(self, Vector3(0.22, 1.0, 0.28), Formes.EAU, Vector3(x, 0.0, -0.25))
	var haut := machine.cadre.size.y
	for id: String in machine.posee.mecanisme.chaudieres:
		var piece: Dictionary = machine.posee.plan.pieces[id]
		var ici := machine.place(Pieces.position(piece))
		_boite(self, Vector3(0.03, 2.0 * piece.rayon_m, 0.01), Color(0.1, 0.1, 0.1), ici + Vector3(0.0, 0.0, piece.rayon_m + 0.01))
		_niveau = _boite(self, Vector3(0.02, 1.0, 0.012), Color(0.3, 0.6, 1.0), ici + Vector3(0.0, 0.0, piece.rayon_m + 0.012))
		_niveau.set_meta("bas", ici.y - piece.rayon_m)
		_niveau.set_meta("haut", 2.0 * piece.rayon_m)
		haut = ici.y + piece.rayon_m + JAUGE_M
		var cadran := Node3D.new()
		cadran.position = Vector3(ici.x, haut, 0.05)
		add_child(cadran)
		_disque(cadran, JAUGE_M, 0.02, Color(0.95, 0.95, 0.9))
		# Le secteur rouge commence là où la paroi cède.
		for i in 12:
			var part := i / 11.0
			var rouge := part * JAUGE_MAX_PA > machine.posee.mecanisme.tenue_chaudiere_pa(id)
			var angle := lerpf(1.25 * PI, -0.25 * PI, part)
			_boite(cadran, Vector3(0.008, 0.008, 0.01), Color.RED if rouge else Color.BLACK, Vector3(cos(angle), sin(angle), 0.0) * JAUGE_M * 0.85 + Vector3(0.0, 0.0, 0.012))
		_aiguille = Node3D.new()
		cadran.add_child(_aiguille)
		_boite(_aiguille, Vector3(JAUGE_M * 0.8, 0.006, 0.006), Color.BLACK, Vector3(JAUGE_M * 0.4, 0.0, 0.016))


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
	for id: String in _roues:
		_roues[id].rotation.z = m.axes.angle_rad[m.axe_de[id]]
	for id: String in _leviers:
		if m.manettes.has(id):
			_leviers[id].rotation.z = Pieces.manette_rad(m.manettes[id].position) - 0.5 * PI
		elif m.robinets.has(id):
			_leviers[id].rotation.z = (1.0 - m.leviers[id].valeur) * 0.5 * PI
		else:
			_leviers[id].scale = Vector3(1.0, 1.0 - 0.06 * m.leviers[id].valeur, 1.0)
	for b in _bielles:
		var piece: Dictionary = posee.plan.pieces[b.tige]
		var u := Pieces.direction(posee.plan, b.tige)
		var bout := Pieces.position(piece)
		if piece.type == "cylindre":
			var piston: float = Moteur.VOLUME_MORT * piece.course_m + m.cylindres[b.tige].course_faite_m
			var crosse: Vector2 = bout + u * (piston + piece.course_m + Pieces.TIGE_M)
			_entre(_pistons[b.tige], machine.place(bout + u * piston), machine.place(crosse))
			bout = crosse
		else:
			bout += u * (0.3 - m.tiroir_m(b.tige))
		var maneton := Pieces.attache(posee.plan, b.roue, "maneton", m.axes.angle_rad[m.axe_de[b.roue]])
		_entre(b.noeud, machine.place(bout, 0.03), machine.place(maneton, 0.03))
	var chauffe := 0.0
	for id: String in _flammes:
		var puissance: float = m.foyers[id].puissance_w
		chauffe += puissance
		var part := clampf(sqrt(puissance / 30000.0), 0.0, 1.0)
		(_flammes[id].material_override as StandardMaterial3D).albedo_color = Color(0.08, 0.07, 0.07).lerp(Color(1.0, 0.55, 0.15), part * randf_range(0.85, 1.0))
		_fumee.position = _flammes[id].position + Vector3(0.21, 1.0, -0.25)
	_fumee.emitting = chauffe > 100.0
	var souffle := m.gaz.souffle()
	_vapeur.emitting = souffle[0] > 1e-6
	for id: String in m.tiroirs:
		_vapeur.position = machine.place(Pieces.attache(posee.plan, id, "echappement"))
	_remplir(_bois, posee.bois_kg / MachinePosee.RESERVE_MAX_KG)
	_remplir(_eau, posee.eau_kg / MachinePosee.RESERVE_MAX_KG)
	if _niveau:
		var h: float = maxf(0.001, _niveau.get_meta("haut") * clampf(posee.niveau(), 0.0, 1.0))
		_niveau.scale.y = h
		_niveau.position.y = _niveau.get_meta("bas") + 0.5 * h
		_aiguille.rotation.z = lerpf(1.25 * PI, -0.25 * PI, clampf(posee.surpression_pa() / JAUGE_MAX_PA, 0.0, 1.0))


func _remplir(tas: MeshInstance3D, part: float) -> void:
	tas.visible = part > 0.001
	tas.scale.y = maxf(0.001, JAUGE_HAUT_M * part)
	tas.position.y = 0.04 + 0.5 * tas.scale.y
