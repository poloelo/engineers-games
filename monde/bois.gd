extends RigidBody3D
## Un arbre qu'on coupe, sa souche, ou un rondin. sim/tronc.gd dit ce qui reste de bois et si ça
## tient ; Jolt fait tomber, rouler et cogner. Le repère est celui de l'arbre debout : y suit le tronc.
##
## Simplifications :
## - En tombant, l'arbre pivote sur ce qui reste de bois, qui ne freine pas. À 60 degrés, il s'arrache.
## - Les branches cassées se perdent dans l'herbe : elles ne laissent rien à ramasser.

signal secoue(energie_j: float)
signal branches_cassees

const Arbres := preload("res://monde/arbres.gd")
const Formes := preload("res://monde/formes.gd")
const Tronc := preload("res://sim/tronc.gd")

const ETAPES := 8
const LONGUEUR_PLI_M := 0.10  # le bois plie sur la hauteur de l'entaille
const ARRACHE_RAD := 1.05
const CX_FEUILLES := 0.5
const AIR_KG_M3 := 1.2
const BRANCHES_J_KG := 9.0  # énergie perdue dans un choc qui casse les branches, par kilo de couronne
const CHOC_MIN_M_S := 0.8

var sim: Tronc
var nom := "prairie_arbre_b"
var taille := 1.0
var ancre := true  ## Encore tenu par ses racines.
var couronne := Vector4.ZERO  ## (x, y, z, kg), ou zéro quand il n'y en a plus.
var effort := 0.0  ## Part de la résistance employée, là où ça va casser.

var _dessin := MeshInstance3D.new()
var _feuilles: MeshInstance3D
var _charniere: HingeJoint3D
var _droit := Vector3.UP  # l'axe de la souche
var _pli_y := 0.0
var _pli := Vector2.ZERO
var _v_avant := Vector3.ZERO
var _vc_avant := Vector3.ZERO
var _casse_j := 0.0


static func creer(p_sim: Tronc, p_nom: String, p_taille: float, p_ancre: bool, avec_couronne: bool) -> RigidBody3D:
	var b := new()
	b.sim = p_sim
	b.nom = p_nom
	b.taille = p_taille
	b.ancre = p_ancre
	if avec_couronne:
		b.couronne = Arbres.couronne(p_nom, p_taille)
	return b


func _ready() -> void:
	set_meta("role", "bois")
	set_meta("annexe", true)
	collision_layer = Formes.SOLIDE if ancre else Formes.VISABLE
	collision_mask = Formes.SOLIDE | Formes.VISABLE
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = ancre
	continuous_cd = true
	can_sleep = true
	var ecorce := PhysicsMaterial.new()
	ecorce.friction = 0.45  # bois sur herbe
	ecorce.bounce = 0.08
	physics_material_override = ecorce
	_dessin.set_meta("modele", "rondin " + nom)
	_dessin.set_meta("teinte", Color.WHITE)
	if couronne.w > 0.0:
		Arbres.espece(nom)
		_feuilles = Formes.piece(self, nom + "_couronne", Transform3D(Basis().scaled(Vector3.ONE * taille)))
	refaire()


## Forme, masse et dessin, d'après ce qui reste de bois.
func refaire() -> void:
	for n in get_children():
		if n is CollisionShape3D:
			n.free()
	var points := PackedVector3Array()
	var h := sim.haut_m - sim.bas_m
	for y: float in [sim.bas_m + minf(0.03, 0.1 * h), 0.5 * (sim.bas_m + sim.haut_m), sim.haut_m - minf(0.03, 0.1 * h)]:
		var a := sim.axe_en(y)
		for k in 18:
			var p := a + Vector2.from_angle(TAU * k / 18) * sim.rayon_m(y)
			points.append(Vector3(p.x, y, p.y))
	var f := ConvexPolygonShape3D.new()
	f.points = points
	f.margin = 0.01
	Formes.solide(self, f)
	if couronne.w > 0.0 and not ancre:
		var boule := SphereShape3D.new()
		boule.radius = 0.55 * Arbres.espece(nom).rayon_m * taille
		Formes.solide(self, boule, Transform3D(Basis(), Vector3(couronne.x, couronne.y, couronne.z)))
	_peser()
	_dessin.mesh = Arbres.dessiner(sim, _pli_y, _pli)
	# L'affichage habille ce qui entre dans l'arbre des noeuds.
	if _dessin.get_parent():
		remove_child(_dessin)
	add_child(_dessin)


func _peser() -> void:
	var m := sim.masse(sim.bas_m, sim.haut_m)
	mass = maxf(0.1, m.w + couronne.w)
	var c := (Vector3(m.x, m.y, m.z) * m.w + Vector3(couronne.x, couronne.y, couronne.z) * couronne.w) / mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = c
	# Un cylindre et une boule, ramenés au centre commun.
	var h := sim.haut_m - sim.bas_m
	var r := sim.rayon_m(0.5 * (sim.bas_m + sim.haut_m))
	var rc: float = Arbres.espece(nom).rayon_m * taille
	var a := m.y - c.y
	var b := couronne.y - c.y
	var travers := m.w * (h * h / 12.0 + 0.25 * r * r + a * a) + couronne.w * (0.4 * rc * rc + b * b)
	inertia = Vector3(travers, 0.5 * m.w * r * r + couronne.w * 0.4 * rc * rc, travers)


func masse_bois_kg() -> float:
	return mass - couronne.w


## Un coup de tranchant en ce point du monde, dans cette direction. Renvoie ce que sim/tronc.gd en dit.
func entailler(ou: Vector3, direction: Vector3, energie_j: float) -> Dictionary:
	var p := to_local(ou)
	var d := global_basis.inverse() * direction
	var y := clampf(p.y, sim.bas_m + 0.01, sim.haut_m - 0.01)
	var vers := Vector2(p.x, p.z) - sim.axe_en(y)
	var travers := Vector2(d.x, d.z)
	# Dans le sens du fil, sur un bout, la hache n'enlève rien.
	var net := travers.length()
	var sens := (vers.normalized() - travers).normalized()
	# Le tranchant avance petit à petit : le bois cède en plein coup, avec sa charnière encore là.
	var coup := {"aire_m2": 0.0, "profondeur_m": 0.0, "casse": {}}
	var pire: Dictionary
	var bas := global_basis.inverse() * get_gravity().normalized()
	for i in ETAPES:
		var c := sim.frapper(y, sens, energie_j * net / ETAPES)
		coup.aire_m2 += c.aire_m2
		coup.profondeur_m += c.profondeur_m
		pire = sim.pire_debout(couronne) if ancre else sim.pire_couche(Vector2(bas.x, bas.z))
		if pire.effort >= 1.0:
			break
	effort = pire.effort
	if effort >= 1.0:
		coup.casse = pire
	elif ancre:
		_pli_y = pire.y
		_pli = pire.pli * LONGUEUR_PLI_M
		if _feuilles:
			var c := sim.axe_en(_pli_y)
			var pivot := Vector3(c.x, _pli_y, c.y)
			var b := Basis(Vector3(_pli.y, 0.0, -_pli.x).normalized(), _pli.length()) if _pli.length() > 1e-5 else Basis()
			_feuilles.transform = Transform3D(b, pivot - b * pivot) * Transform3D(Basis().scaled(Vector3.ONE * taille))
	refaire()
	return coup


## Attache le haut à la souche par ce qui reste de bois, et le laisse partir de ce côté.
func basculer(souche: RigidBody3D, y: float, pli: Vector2) -> void:
	var c := sim.axe_en(y) + Tronc.centre(souche.sim.section(y))
	var vers := pli.normalized()
	_charniere = HingeJoint3D.new()
	add_child(_charniere)
	var axe := Vector3.UP.cross(Vector3(vers.x, 0.0, vers.y))
	_charniere.transform = Transform3D(Basis(Vector3.UP, axe.cross(Vector3.UP).normalized() * -1.0, axe).orthonormalized(), Vector3(c.x, y, c.y))
	_charniere.node_a = _charniere.get_path_to(souche)
	_charniere.node_b = _charniere.get_path_to(self)
	_droit = souche.global_basis.y


func lacher_souche() -> void:
	if _charniere:
		_charniere.queue_free()
		_charniere = null


func _physics_process(duree: float) -> void:
	if ancre or sleeping:
		return
	if _charniere and global_basis.y.angle_to(_droit) > ARRACHE_RAD:
		lacher_souche()
	var choc := linear_velocity - _v_avant - get_gravity() * duree
	_v_avant = linear_velocity
	if choc.length() > CHOC_MIN_M_S:
		secoue.emit(0.5 * mass * choc.length_squared())
	if couronne.w <= 0.0:
		return
	var ou := global_transform * Vector3(couronne.x, couronne.y, couronne.z) - global_position
	var v := linear_velocity + angular_velocity.cross(global_transform * Vector3(couronne.x, couronne.y, couronne.z) - global_transform * center_of_mass)
	# L'air freine les feuilles.
	var r: float = Arbres.espece(nom).rayon_m * taille
	apply_force(-0.5 * AIR_KG_M3 * CX_FEUILLES * PI * r * r * v.length() * v, ou)
	if (_vc_avant - v).length() > CHOC_MIN_M_S and v.length() < _vc_avant.length():
		_casse_j += 0.5 * (_vc_avant.length_squared() - v.length_squared())
	_vc_avant = v
	if _casse_j > BRANCHES_J_KG:
		branches_cassees.emit()
		couronne = Vector4.ZERO
		_feuilles.queue_free()
		_feuilles = null
		lacher_souche()
		refaire()


## Assez loin pour devenir solide sans coincer le joueur dedans.
func loin_de(p: Vector3) -> bool:
	var a := global_transform * Vector3(0.0, sim.bas_m, 0.0)
	var b := global_transform * Vector3(0.0, sim.haut_m, 0.0)
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) > 1.0


func etat() -> Dictionary:
	var p := []
	for i in sim.profil.size():
		p.append([sim.profil[i].x, sim.profil[i].y, sim.axe[i].x, sim.axe[i].y])
	var e := sim.entailles.map(func(x: Dictionary) -> Array: return [x.y, x.sens.x, x.sens.y, x.fond])
	return {"type": "bois", "nom": nom, "taille": taille, "ancre": ancre, "couronne": couronne.w > 0.0, "profil": p, "entailles": e}


static func lire(d: Dictionary) -> RigidBody3D:
	var p := PackedVector2Array()
	var x := PackedVector2Array()
	for q: Array in d.profil:
		p.append(Vector2(q[0], q[1]))
		x.append(Vector2(q[2], q[3]))
	var e: Array[Dictionary] = []
	for q: Array in d.entailles:
		e.append({"y": q[0], "sens": Vector2(q[1], q[2]), "fond": q[3]})
	return creer(Tronc.new(p, e, x), d.nom, d.taille, d.ancre, d.couronne)
