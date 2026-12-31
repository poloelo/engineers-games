extends StaticBody3D
## Le bateau. La simulation est dans sim/coque.gd. L'avant est vers -Z.

const Formes := preload("res://monde/formes.gd")
const Coque := preload("res://sim/coque.gd")
const Machine := preload("res://monde/machine.gd")

const COUT := {"bois": 200.0, "cuivre": 20.0}
const MASSE_JOUEUR_KG := 75.0
const PLANCHER_M := 0.24  # au-dessus de l'eau, même chargé
const PLACE_MACHINE := Vector3(0.0, PLANCHER_M, 0.15)
const BARREUR := Vector3(0.0, PLANCHER_M, 1.75)

var coque := Coque.new()
var est := 0.0
var nord := 0.0
var cap_rad := 0.0  ## 0 : vers le nord. Positif : vers l'ouest, comme une rotation autour du haut.
var barre := 0.0
var angle_roue_rad := 0.0
var machine: Machine
var cargaison: Array[Dictionary] = []  ## Ce qu'on a posé au fond : {quoi, kg}

var _roues: Array[Node3D] = []
var _tas: Node3D
var _gouvernail: Node3D
var _tas_vu := -1


func _init() -> void:
	set_meta("role", "bateau")
	collision_layer = Formes.SOLIDE
	collision_mask = 0
	var l := Coque.LONG_M
	var b := Coque.LARGE_M
	var h := Coque.HAUTEUR_M
	Formes.boite(self, Vector3(b, 0.06, l - 0.8), Formes.BOIS, Formes.en(0.0, PLANCHER_M - 0.03, 0.4))
	for cote: float in [-1.0, 1.0]:
		Formes.boite(self, Vector3(0.05, h + 0.1, l - 0.8), Formes.BOIS, Formes.en(cote * 0.5 * b, 0.5 * h + 0.05, 0.4))
		# L'étrave : deux planches qui se rejoignent.
		var devant := Vector3(0.0, 0.5 * h + 0.05, -0.5 * l)
		var coin := Vector3(cote * 0.5 * b, 0.5 * h + 0.05, 0.8 - 0.5 * l)
		var u := devant - coin
		Formes.boite(self, Vector3(0.05, h + 0.1, u.length()), Formes.BOIS, Transform3D(Basis.looking_at(u.normalized()), 0.5 * (devant + coin)))
		var roue := Node3D.new()
		roue.position = Vector3(cote * (0.5 * b + 0.2), 0.62, 0.1)
		add_child(roue)
		for i in 4:
			Formes.boite(roue, Vector3(0.05, 2.0 * Coque.ROUE_M, 0.05), Formes.BOIS, Transform3D(Basis(Vector3.RIGHT, i * PI / 4.0), Vector3.ZERO), false)
			for bout: float in [-1.0, 1.0]:
				var tour := Basis(Vector3.RIGHT, i * PI / 4.0)
				Formes.boite(roue, Vector3(0.3, 0.2, 0.03), Formes.BOIS, Transform3D(tour, tour * Vector3(0.0, bout * (Coque.ROUE_M - 0.1), 0.0)), false)
		_roues.append(roue)
	Formes.boite(self, Vector3(b, h + 0.1, 0.05), Formes.BOIS, Formes.en(0.0, 0.5 * h + 0.05, 0.5 * l))
	Formes.rond(self, 0.03, b + 0.5, Formes.CUIVRE, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.62, 0.1)), false)
	_gouvernail = Node3D.new()
	_gouvernail.position = Vector3(0.0, 0.3, 0.5 * l + 0.05)
	add_child(_gouvernail)
	Formes.boite(_gouvernail, Vector3(0.04, 0.6, 0.35), Formes.BOIS, Formes.en(0.0, -0.1, 0.2), false)
	Formes.boite(_gouvernail, Vector3(0.04, 0.04, 0.7), Formes.BOIS, Formes.en(0.0, 0.3, -0.3), false)
	_tas = Node3D.new()
	add_child(_tas)


func _process(_delta: float) -> void:
	for roue in _roues:
		roue.rotation.x = -angle_roue_rad
	_gouvernail.rotation.y = -0.6 * barre
	if _tas_vu != cargaison.size():
		_tas_vu = cargaison.size()
		for n in _tas.get_children():
			n.queue_free()
		for i in mini(24, cargaison.size()):
			var o := Node3D.new()
			o.position = Vector3(-0.45 + 0.3 * (i % 4), PLANCHER_M + 0.18 * (i / 12), 1.0 + 0.3 * ((i / 4) % 3) - 2.4 * float(i % 24 >= 12))
			_tas.add_child(o)
			Formes.objet(o, cargaison[i].quoi)


func poser_machine(m: Machine) -> void:
	machine = m
	add_child(m)
	# Le plan est couché le long du bateau, sur le côté de la roue.
	m.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), PLACE_MACHINE)


func peser(joueur_a_bord: bool) -> void:
	var total := Coque.MASSE_COQUE_KG + (MASSE_JOUEUR_KG if joueur_a_bord else 0.0)
	for c in cargaison:
		total += c.kg + c.get("eau_kg", 0.0)
	if machine:
		total += machine.masse_kg()
	coque.masse_kg = total


## Le bas de la coque par rapport au niveau de la mer.
func hauteur_m() -> float:
	return -minf(coque.enfoncement_m(), Coque.HAUTEUR_M) - 1.5 * coque.noye


func avant() -> Vector2:
	return Vector2(-sin(cap_rad), cos(cap_rad))


## fond_en(est, nord) : altitude du fond. courant : vitesse de l'eau, vers l'est et le nord.
func avancer(duree_s: float, gaffe: float, fond_en: Callable, courant: Vector2) -> void:
	var fond: float = fond_en.call(est, nord)
	var livre_j := 0.0
	var axe := 0.0
	if machine:
		livre_j = machine.avancer(duree_s, coque.couple_axe_nm)
		axe = machine.posee.vitesse_rad_s()
		angle_roue_rad = fposmod(angle_roue_rad + absf(axe) / Coque.REDUCTION * duree_s, TAU)
	var porte := -fond < Coque.GAFFE_FOND_M
	coque.avancer(duree_s, livre_j, axe, gaffe if porte else 0.0)
	cap_rad -= barre * (Coque.BARRE_RAD_M * coque.vitesse_m_s + (Coque.GAFFE_TOUR_RAD_S if porte else 0.0)) * duree_s
	var pas := (avant() * coque.vitesse_m_s + courant) * duree_s
	# Il racle le fond : on ne peut plus aller que vers plus profond.
	var plus_loin: float = fond_en.call(est + pas.x, nord + pas.y)
	coque.echoue = -plus_loin < coque.enfoncement_m() and plus_loin > fond
	if coque.echoue:
		coque.vitesse_m_s = 0.0
	else:
		est += pas.x
		nord += pas.y
