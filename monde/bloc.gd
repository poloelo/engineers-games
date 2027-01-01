extends RigidBody3D
## Un bloc de roche ou un filon, entier ou en morceaux. sim/roche.gd dit ce qui tient encore ;
## Jolt fait tomber et rouler ce qui s'est détaché.

signal secoue(energie_j: float)

const Blocs := preload("res://monde/blocs.gd")
const Formes := preload("res://monde/formes.gd")
const Roche := preload("res://sim/roche.gd")

const JEU := 0.97  # les formes solides sont un peu plus petites, pour que deux voisins ne se repoussent pas
const CHOC_MIN_M_S := 0.8

var sim: Roche
var rang := 0
var ancre := true
var teinte := Color.WHITE

var _dessin := MeshInstance3D.new()
var _v_avant := Vector3.ZERO


static func creer(p_sim: Roche, p_rang: int, p_ancre: bool, p_teinte: Color) -> RigidBody3D:
	var b := new()
	b.sim = p_sim
	b.rang = p_rang
	b.ancre = p_ancre
	b.teinte = p_teinte
	return b


func _ready() -> void:
	set_meta("role", "bloc")
	set_meta("annexe", true)
	collision_layer = Formes.SOLIDE if ancre else Formes.VISABLE
	collision_mask = Formes.SOLIDE | Formes.VISABLE
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = ancre
	continuous_cd = true
	var pierre := PhysicsMaterial.new()
	pierre.friction = 0.6
	pierre.bounce = 0.12
	physics_material_override = pierre
	_dessin.set_meta("modele", Blocs.nom(rang))
	_dessin.set_meta("teinte", teinte)
	refaire()


func refaire() -> void:
	for n in get_children():
		if n is CollisionShape3D:
			n.free()
	var centre := Vector3.ZERO
	var total := 0.0
	for i in sim.presents:
		var m := sim.morceaux[i]
		var points := PackedVector3Array()
		for p: Vector3 in m.points:
			points.append(m.centre + (p - m.centre) * JEU)
		var f := ConvexPolygonShape3D.new()
		f.points = points
		f.margin = 0.005
		Formes.solide(self, f)
		var kg: float = m.volume_m3 * Roche.MASSE_VOLUMIQUE_KG_M3[m.matiere]
		centre += m.centre * kg
		total += kg
	mass = total
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = centre / total
	redessiner()


func redessiner() -> void:
	_dessin.mesh = Blocs.dessiner(sim)
	# L'affichage habille ce qui entre dans l'arbre des noeuds.
	if _dessin.get_parent():
		remove_child(_dessin)
	add_child(_dessin)


func matiere_en(ou: Vector3) -> int:
	var p := to_local(ou)
	var proche := 0
	var d := INF
	for i in sim.presents:
		var pts: PackedVector3Array = sim.morceaux[i].points
		for q in pts:
			var e: float = 0.5 * (q + sim.morceaux[i].centre).distance_to(p * 2.0)
			if e < d:
				d = e
				proche = i
	return sim.morceaux[proche].matiere


func _physics_process(duree: float) -> void:
	if ancre or sleeping:
		return
	var choc := linear_velocity - _v_avant - get_gravity() * duree
	_v_avant = linear_velocity
	if choc.length() > CHOC_MIN_M_S:
		secoue.emit(0.5 * mass * choc.length_squared())


func loin_de(p: Vector3) -> bool:
	return p.distance_to(global_transform * center_of_mass) > 1.3


func etat() -> Dictionary:
	return {"type": "bloc", "rang": rang, "ancre": ancre, "teinte": [teinte.r, teinte.g, teinte.b], "presents": Array(sim.presents), "recu": Array(sim.recu_j)}


static func lire(d: Dictionary) -> RigidBody3D:
	var s := Blocs.neuf(int(d.rang))
	s.recu_j = PackedFloat64Array(d.recu)
	s.presents.assign(d.presents.map(func(i: float) -> int: return int(i)))
	return creer(s, int(d.rang), d.ancre, Color(d.teinte[0], d.teinte[1], d.teinte[2]))
