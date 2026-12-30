extends Node3D
## Sol visible et herbe, d'après les hauteurs de monde/terrain.gd.
## Les brins suivent la caméra : leur nombre ne dépend pas de la taille du terrain.
## Le vent n'est pas encore simulé. La simulation n'aura qu'à appeler regler_vent().

const Terrain := preload("res://monde/terrain.gd")
const SHADER_HERBE := preload("res://vue/herbe.gdshader")
const SHADER_SOL := preload("res://vue/sol.gdshader")

## Trois anneaux : [rayon intérieur m, rayon m, brins par côté, segments, hauteur m, largeur m].
## De loin, moins de brins mais plus larges.
const COUCHES: Array[Array] = [
	[0.0, 9.0, 480, 3, 0.19, 0.009],
	[5.0, 28.0, 440, 2, 0.21, 0.032],
	[17.0, 90.0, 420, 2, 0.26, 0.13],
]

@export var terrain: Terrain
@export var densite := 1.0  ## 0,5 : deux fois moins de brins, pour un PC plus lent.
@export var vent_direction := Vector2(1.0, 0.35)  ## Selon x et z, dans le repère du terrain.
@export_range(0.0, 15.0) var vent_m_s := 4.0

var _materiaux: Array[ShaderMaterial] = []


func _ready() -> void:
	if not terrain.is_node_ready():
		await terrain.ready
	var nb := Terrain.COTE_M + 1
	var image := Image.create_from_data(nb, nb, false, Image.FORMAT_RF, terrain.hauteurs_m.to_byte_array())
	var hauteurs := ImageTexture.create_from_image(image)
	var bruit := _creer_bruit()

	var mat_sol := _creer_materiau(SHADER_SOL, hauteurs, bruit)
	var plan := PlaneMesh.new()
	plan.size = Vector2.ONE * Terrain.COTE_M
	plan.subdivide_width = Terrain.COTE_M - 1
	plan.subdivide_depth = Terrain.COTE_M - 1
	plan.material = mat_sol
	var sol := MeshInstance3D.new()
	sol.mesh = plan
	sol.custom_aabb = _boite()
	add_child(sol)

	for i in COUCHES.size():
		var couche := COUCHES[i]
		var par_cote := roundi(couche[2] * sqrt(densite))
		var mat := _creer_materiau(SHADER_HERBE, hauteurs, bruit)
		mat.set_shader_parameter("rayon_vide_m", couche[0])
		mat.set_shader_parameter("rayon_m", couche[1])
		mat.set_shader_parameter("brins_par_cote", par_cote)
		mat.set_shader_parameter("hauteur_brin_m", couche[4])
		mat.set_shader_parameter("largeur_brin_m", couche[5])
		mat.set_shader_parameter("graine", i)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _creer_brin(couche[3])
		multi.instance_count = par_cote * par_cote
		var brins := MultiMeshInstance3D.new()
		brins.multimesh = multi
		brins.material_override = mat
		brins.custom_aabb = _boite()  # les brins sont placés par le shader
		brins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(brins)
	regler_vent(vent_direction, vent_m_s)


func _process(_delta: float) -> void:
	for mat in _materiaux:
		mat.set_shader_parameter("repere", terrain.global_transform)
		mat.set_shader_parameter("repere_inverse", terrain.global_transform.affine_inverse())


func regler_vent(direction: Vector2, vitesse_m_s: float) -> void:
	vent_direction = direction
	vent_m_s = vitesse_m_s
	for mat in _materiaux:
		mat.set_shader_parameter("vent_direction", direction.normalized())
		mat.set_shader_parameter("vent_m_s", vitesse_m_s)


func _creer_materiau(shader: Shader, hauteurs: Texture2D, bruit: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("hauteurs", hauteurs)
	mat.set_shader_parameter("bruit", bruit)
	mat.set_shader_parameter("cote_m", float(Terrain.COTE_M))
	_materiaux.append(mat)
	return mat


## Bruit qui se répète sans couture : couleurs, touffes et rafales.
func _creer_bruit() -> Texture2D:
	var source := FastNoiseLite.new()
	source.frequency = 0.02
	source.fractal_octaves = 3
	var image := source.get_seamless_image(256, 256)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Un brin : un ruban qui finit en pointe. UV.x va d'un bord à l'autre, UV.y du pied à la pointe.
func _creer_brin(segments: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for s in segments:
		for bord in [0.0, 1.0]:
			uvs.append(Vector2(bord, float(s) / segments))
	uvs.append(Vector2(0.5, 1.0))
	for uv in uvs:
		points.append(Vector3(uv.x - 0.5, uv.y, 0.0))
	var indices := PackedInt32Array()
	for s in segments - 1:
		var k := 2 * s
		indices.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var dernier := 2 * segments - 2
	indices.append_array([dernier, dernier + 1, dernier + 2])
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = points
	tableaux[Mesh.ARRAY_TEX_UV] = uvs
	tableaux[Mesh.ARRAY_INDEX] = indices
	var brin := ArrayMesh.new()
	brin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
	return brin


func _boite() -> AABB:
	var cote := float(Terrain.COTE_M)
	return AABB(Vector3(-0.5 * cote, -5.0, -0.5 * cote), Vector3(cote, 10.0, cote))
