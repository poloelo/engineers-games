extends RigidBody3D
## Un bloc de roche ou un filon, entier ou en morceaux. sim/roche.gd dit ce qui tient encore ;
## Jolt fait tomber et rouler ce qui s'est détaché.

signal secoue(energie_j: float)

const Blocs := preload("res://monde/blocs.gd")
const Formes := preload("res://monde/formes.gd")
const Roche := preload("res://sim/roche.gd")

const JEU := 0.97  # les formes solides sont un peu plus petites, pour que deux voisins ne se repoussent pas
const CHOC_MIN_M_S := 0.8
const ETOILES := 24
const PAS_M := 0.01  # au-delà, on regarde si le centre a traversé quelque chose
const SAUT_M := 0.5  # au-delà de sa vitesse, ce n'est pas un mouvement : le monde a été recentré, ou on l'a posé ailleurs

var sim: Roche
var rang := 0
var ancre := true
var teinte := Color.WHITE

var _dessin := MeshInstance3D.new()
var _v_avant := Vector3.ZERO
var _centre_avant := Vector3.INF
var _eclats: Array[Node3D] = []  # les étoiles blanches laissées par la pointe
var _formes := {}  # morceau -> sa forme solide
var _formes_de := -1
var _nb := 0
var _tailles := {}  # morceau rongé -> son volume quand sa forme a été faite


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
	_dessin.set_meta("teinte", teinte)
	refaire()


## Un gros morceau seul se recoupe, sans bouger.
func recouper() -> void:
	var k := Blocs.recoupe(rang, sim.presents[0]) if sim.presents.size() == 1 else -1
	if k >= 0:
		var i: int = sim.presents[0]
		var taille: Array = sim.tailles().get(i, [])
		var volume_m3: float = sim.morceau(i).volume_m3
		rang = k
		sim = Blocs.neuf(k)
		if taille:
			sim.retailler_tout(taille, volume_m3)
		refaire()


func refaire() -> void:
	_centre_avant = Vector3.INF
	_dessin.set_meta("modele", Blocs.nom(rang))
	for i: int in _formes.keys():
		if _formes_de != rang or i not in sim.presents or i in sim.ronges and _tailles.get(i, 0.0) != sim.ronges[i].volume_m3:
			_formes[i].free()
			_formes.erase(i)
	if _formes_de != rang or _nb != sim.presents.size():
		# La surface a changé : les étoiles flotteraient dans l'air.
		for e in _eclats:
			e.queue_free()
		_eclats.clear()
	_nb = sim.presents.size()
	_formes_de = rang
	var centre := Vector3.ZERO
	var total := 0.0
	for i in sim.presents:
		var m := sim.morceau(i)
		if i not in _formes:
			var points := PackedVector3Array()
			for p: Vector3 in m.points:
				points.append(m.centre + (p - m.centre) * JEU)
			var f := ConvexPolygonShape3D.new()
			f.points = points
			f.margin = 0.005
			_formes[i] = Formes.solide(self, f)
			_tailles[i] = m.volume_m3
		var kg: float = m.volume_m3 * Roche.MASSE_VOLUMIQUE_KG_M3[m.matiere]
		centre += m.centre * kg
		total += kg
	mass = total
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = centre / total
	redessiner()


func redessiner() -> void:
	_dessin.mesh = Blocs.dessiner(sim, rang)
	# L'affichage habille ce qui entre dans l'arbre des noeuds.
	if _dessin.get_parent():
		remove_child(_dessin)
	add_child(_dessin)


## La pointe laisse une étoile de roche écrasée : on voit où l'on a frappé, même si rien ne s'est ouvert.
func marquer(ou: Vector3, normale: Vector3, large_m: float) -> void:
	if _eclats.size() >= ETOILES:
		_eclats.pop_front().queue_free()
	var m := MeshInstance3D.new()
	m.mesh = Blocs.etoile()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var n := global_basis.inverse() * normale
	var cote := n.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	m.transform = Transform3D(Basis(cote, n, cote.cross(n)).rotated(n, 2.4 * _eclats.size()).scaled(Vector3.ONE * large_m), to_local(ou) + n * 0.006)
	add_child(m)
	_eclats.append(m)


## Le morceau que cette forme solide représente.
func morceau_de(forme: int) -> int:
	return _formes.find_key(shape_owner_get_owner(shape_find_owner(forme))) if forme < _formes.size() else -1


func matiere_en(ou: Vector3) -> int:
	var p := to_local(ou)
	var proche := 0
	var d := INF
	for i in sim.presents:
		var pts: PackedVector3Array = sim.morceau(i).points
		for q in pts:
			var e: float = 0.5 * (q + sim.morceau(i).centre).distance_to(p * 2.0)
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
	_rester_dehors(duree)


## Le sol et les parois sont des surfaces sans épaisseur : un caillou coincé sous un gros bloc finit par passer au travers,
## puis tombe sans fin. Son centre reste donc du côté d'où il vient. Il perd la vitesse qui l'enfonçait, rien d'autre.
func _rester_dehors(duree: float) -> void:
	var centre := global_transform * center_of_mass
	var pas := centre.distance_to(_centre_avant) if _centre_avant.is_finite() else INF
	if pas < PAS_M:
		return  # sans oublier d'où l'on vient : une traversée lente se voit aussi
	if pas < SAUT_M + 2.0 * duree * maxf(linear_velocity.length(), _v_avant.length()):
		var q := PhysicsRayQueryParameters3D.create(_centre_avant, centre, Formes.SOLIDE)
		q.hit_back_faces = false
		var exclus: Array[RID] = [get_rid()]
		for i in 4:
			q.exclude = exclus
			var v := get_world_3d().direct_space_state.intersect_ray(q)
			if v.is_empty():
				break
			if v.collider is StaticBody3D:
				global_position += v.position + 0.05 * v.normal - centre
				linear_velocity -= minf(0.0, linear_velocity.dot(v.normal)) * v.normal
				centre = v.position + 0.05 * v.normal
				break
			exclus.append(v.rid)  # une autre roche : on regarde derrière
	_centre_avant = centre


func loin_de(p: Vector3) -> bool:
	return p.distance_to(global_transform * center_of_mass) > 0.5 + Blocs.modele(rang).rayon_m


func etat() -> Dictionary:
	var t := sim.tailles()
	return {"type": "bloc", "rang": rang, "ronges": t.keys().map(func(i: int) -> Array: return [i, sim.ronges[i].volume_m3, t[i]]), "ancre": ancre, "teinte": [teinte.r, teinte.g, teinte.b], "presents": Array(sim.presents), "recu": Array(sim.recu_j),
			"departs": sim.departs.keys().map(func(j: int) -> Array: return [j, sim.departs[j].x, sim.departs[j].y, sim.departs[j].z])}


static func lire(d: Dictionary) -> RigidBody3D:
	var s := Blocs.neuf(int(d.rang))
	s.recu_j = PackedFloat64Array(d.recu)
	s.presents.assign(d.presents.map(func(i: float) -> int: return int(i)))
	for e: Array in d.get("departs", []):
		s.departs[int(e[0])] = Vector3(e[1], e[2], e[3])
	for e: Array in d.get("ronges", []):
		s.retailler(int(e[0]), e[2])
		s.ronges[int(e[0])] = s.morceau(int(e[0])).duplicate()
		s.ronges[int(e[0])].volume_m3 = e[1]
	return creer(s, int(d.rang), d.ancre, Color(d.teinte[0], d.teinte[1], d.teinte[2]))
