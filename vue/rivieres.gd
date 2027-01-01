extends Node3D
## Le ruban d'eau de chaque rivière, posé dans son lit. Sa vitesse vient de sa pente : vue/riviere.gdshader.

const Planete := preload("res://monde/planete.gd")
const Relief := preload("res://monde/relief.gd")
const Rivieres := preload("res://monde/rivieres.gd")
const Position := preload("res://monde/position.gd")
const Textures := preload("res://vue/textures.gd")

const BOUT := 30  # points par morceau de ruban
const DEBORDE_M := 1.3  # la berge cache le bord du ruban
const RUGOSITE := 0.045  # de Manning, pour un lit de galets

@export var planete: Planete

var _mat := ShaderMaterial.new()
var _places: Dictionary[Node3D, Position] = {}


func _ready() -> void:
	_mat.shader = preload("res://vue/riviere.gdshader")
	Textures.brancher(_mat)
	planete.change.connect(_refaire)
	planete.recentre.connect(func(_d: Vector3) -> void: _replacer())
	_refaire()


func _refaire() -> void:
	for n in _places:
		n.queue_free()
	_places.clear()
	for r in planete.relief.rivieres.liste:
		for debut in range(0, r.points.size() - 1, BOUT):
			_ruban(r, debut, mini(debut + BOUT, r.points.size() - 1))
	_replacer()


func _ruban(r: Rivieres.Riviere, debut: int, fin: int) -> void:
	var milieu := r.points[(debut + fin) / 2]
	var centre := _au(milieu.x, milieu.y, milieu.z, null)
	var place := Position.new(centre[0], centre[1], centre[2])
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var haut := Vector3(centre[0], centre[1], centre[2]).normalized()
	for i in range(debut, fin + 1):
		var p := r.points[i]
		var a := r.points[maxi(0, i - 1)]
		var b := r.points[mini(r.points.size() - 1, i + 1)]
		var long := Vector2(b.x - a.x, b.y - a.y)
		var cote := long.orthogonal().normalized() * (r.larges[i] + DEBORDE_M)
		var pente := maxf(0.0005, (a.z - b.z) / maxf(long.length(), 0.1))
		# Manning : la vitesse d'une eau de 40 cm de fond, selon la pente.
		var vitesse := minf(pow(0.4, 2.0 / 3.0) * sqrt(pente) / RUGOSITE, 7.0)
		for k in 3:
			var q := _au(p.x + cote.x * (k - 1), p.y + cote.y * (k - 1), p.z, place)
			outil.set_normal(haut)
			outil.set_uv(Vector2((k - 1) * (r.larges[i] + DEBORDE_M), i * Rivieres.PAS_M))
			outil.set_uv2(Vector2(vitesse, pente))
			outil.add_vertex(Vector3(q[0], q[1], q[2]))
	for i in fin - debut:
		for k in 2:
			var s := 3 * i + k
			for t in [s, s + 1, s + 3, s + 1, s + 4, s + 3]:
				outil.add_index(t)
	var n := MeshInstance3D.new()
	n.mesh = outil.commit()
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 2500.0
	add_child(n)
	_places[n] = place


func _au(est: float, nord: float, altitude: float, place: Position) -> PackedFloat64Array:
	var d := Relief.direction(est, nord)
	var rayon := Relief.RAYON_M + altitude
	return PackedFloat64Array([d[0] * rayon - (place.x_m if place else 0.0), d[1] * rayon - (place.y_m if place else 0.0),
			d[2] * rayon - (place.z_m if place else 0.0)])


func _replacer() -> void:
	for n in _places:
		n.global_position = planete.point_de(_places[n])
