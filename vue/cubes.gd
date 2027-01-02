extends Node3D
## Un cube au-dessus de chaque futur point d'intérêt : voir monde/interets.gd. Provisoire, et rien ne s'y cogne.

const Planete := preload("res://monde/planete.gd")
const Position := preload("res://monde/position.gd")

const COTE_M := 18.0
const HAUT_M := 30.0  # du sol au bas du cube : on passe dessous
const PORTEE_M := 16000.0
const PAS_M := 400.0  # on ne revoit la liste que quand l'œil a bougé d'autant
const COULEUR := Color(1.0, 0.45, 0.08)

@export var planete: Planete
@export var camera: Camera3D

var _cubes: Dictionary[int, MeshInstance3D] = {}
var _places: Dictionary[int, Position] = {}
var _mesh := BoxMesh.new()
var _vu: Position


func _ready() -> void:
	_mesh.size = Vector3.ONE * COTE_M
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COULEUR
	mat.emission_enabled = true  # il se voit aussi à l'ombre
	mat.emission = COULEUR
	mat.emission_energy_multiplier = 0.35
	_mesh.material = mat
	planete.change.connect(_recommencer)
	planete.astre_change.connect(_recommencer)
	planete.recentre.connect(func(_d: Vector3) -> void: _replacer())


func _recommencer() -> void:
	for n in _cubes.values():
		n.queue_free()
	_cubes.clear()
	_places.clear()
	_vu = null


func _process(_delta: float) -> void:
	if planete.ici != 0:
		return
	var oeil := planete.locale_de(camera.global_position)
	if _vu and _ecart_m(oeil, _vu) < PAS_M:
		return
	_vu = oeil
	var r := oeil.rayon_m()
	var haut := Vector3(oeil.x_m / r, oeil.y_m / r, oeil.z_m / r)
	var limite := 1.0 - 0.5 * pow(PORTEE_M / planete.relief.rayon_m, 2.0)
	var interets := planete.relief.interets
	for i in interets.size():
		var d := interets[i]
		var proche := d[0] * haut.x + d[1] * haut.y + d[2] * haut.z > limite
		if proche and i not in _cubes:
			_poser(i, d)
		elif not proche and i in _cubes:
			_cubes[i].queue_free()
			_cubes.erase(i)
			_places.erase(i)
	_replacer()


func _poser(i: int, d: PackedFloat64Array) -> void:
	var sol := maxf(0.0, planete.relief.altitude_m(d[0], d[1], d[2]))
	var r := planete.relief.rayon_m + sol + HAUT_M + 0.5 * COTE_M
	var n := MeshInstance3D.new()
	n.mesh = _mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.basis = Basis(Quaternion(Vector3.UP, Vector3(d[0], d[1], d[2])))
	add_child(n)
	_cubes[i] = n
	_places[i] = Position.new(d[0] * r, d[1] * r, d[2] * r)


func _replacer() -> void:
	for i in _cubes:
		_cubes[i].position = planete.point_local(_places[i])


static func _ecart_m(a: Position, b: Position) -> float:
	return Vector3(a.x_m - b.x_m, a.y_m - b.y_m, a.z_m - b.z_m).length()
