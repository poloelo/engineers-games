extends RefCounted
## L'herbe des morceaux de sol les plus proches : des touffes posées sur leurs triangles.
## semer() tourne hors du fil principal. Couleur et vent : vue/herbes.gdshader.

const Morceau := preload("res://monde/morceau.gd")

const TOUFFES := 2600  # essais par morceau de 30 m
const VUE_M := 85.0
const BRINS := 8

static var _touffe: ArrayMesh
static var _matiere: ShaderMaterial


static func matiere() -> ShaderMaterial:
	if not _matiere:
		_matiere = ShaderMaterial.new()
		_matiere.shader = preload("res://vue/herbes.gdshader")
	return _matiere


## Douze nombres de place, quatre de couleur, quatre de milieu par touffe : le format de MultiMesh.
static func semer(m: Morceau) -> PackedFloat32Array:
	var tampon := PackedFloat32Array()
	if m.plus_haut_m < 0.12:
		return tampon
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(m.id)
	var haut := Vector3(m.centre.x_m, m.centre.y_m, m.centre.z_m).normalized()
	const N := Morceau.POINTS
	for essai in TOUFFES:
		var u := hasard.randf() * Morceau.COTES
		var v := hasard.randf() * Morceau.COTES
		var tirage := hasard.randf()
		var i := int(u)
		var j := int(v)
		var k := j * N + i
		var milieu := m.milieux[k]
		var marais := m.milieux2[4 * k + 3] / 255.0
		var pousse := (1.0 - 0.45 * milieu.r - 0.985 * milieu.g - milieu.a - m.altitudes[k].y - 0.5 * m.milieux2[4 * k] / 255.0
				- m.milieux2[4 * k + 1] / 255.0 - 0.96 * m.milieux2[4 * k + 2] / 255.0 - 0.88 * m.laves[k].y)
		if tirage > pousse or m.altitudes[k].x < (4.5 if marais < 0.5 else 0.12) or m.altitudes[k].x > 660.0 or m.normales[k].dot(haut) < 0.80:
			continue
		u -= i
		v -= j
		# Le même triangle que le sol dessiné, pour que le pied ne flotte pas.
		var p: Vector3
		if u + v < 1.0:
			p = m.sommets[k] + (m.sommets[k + 1] - m.sommets[k]) * u + (m.sommets[k + N] - m.sommets[k]) * v
		else:
			p = m.sommets[k + N + 1] + (m.sommets[k + N] - m.sommets[k + N + 1]) * (1.0 - u) + (m.sommets[k + 1] - m.sommets[k + N + 1]) * (1.0 - v)
		var n := m.normales[k]
		var cote := n.cross(Vector3(hasard.randf() - 0.5, hasard.randf() - 0.5, hasard.randf() - 0.5)).normalized()
		var taille := hasard.randf_range(0.6, 1.25) * (1.0 + 0.7 * marais)
		# Un seul autre milieu, le plus fort : son numéro, puis sa part.
		var autre := 0.0
		var fort := 0.02
		for q in 5:
			var part := m.milieux2[4 * k + q] / 255.0 if q < 4 else m.laves[k].y
			if part > fort:
				fort = part
				autre = q + 1.0 + minf(part, 0.99)
		var x := cote * taille
		var y := (n + haut).normalized() * taille * hasard.randf_range(0.7, 1.2)
		var z := cote.cross(n) * taille
		tampon.append_array([x.x, y.x, z.x, p.x, x.y, y.y, z.y, p.y, x.z, y.z, z.z, p.z,
				milieu.r, milieu.g, milieu.b, milieu.a, m.altitudes[k].x, m.altitudes[k].y, hasard.randf(), autre])
	return tampon


static func afficher(tampon: PackedFloat32Array) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = _creer_touffe()
	multi.instance_count = tampon.size() / 20
	multi.buffer = tampon
	var n := MultiMeshInstance3D.new()
	n.multimesh = multi
	n.material_override = matiere()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = VUE_M + 15.0
	return n


## Quelques larges brins pliés, en éventail. UV.y : du pied à la pointe.
static func _creer_touffe() -> ArrayMesh:
	if _touffe:
		return _touffe
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 3
	for b in BRINS:
		var a := TAU * b / BRINS + hasard.randf_range(-0.4, 0.4)
		var sens := Vector3(cos(a), 0.0, sin(a))
		var cote := Vector3(-sin(a), 0.0, cos(a)) * hasard.randf_range(0.014, 0.024)
		var pied := sens * hasard.randf_range(0.02, 0.16)
		var haut := hasard.randf_range(0.20, 0.36)
		var penche := hasard.randf_range(0.08, 0.26)
		var q := [pied - cote, pied + cote, pied + sens * penche * 0.35 + Vector3.UP * haut * 0.6 - cote * 0.8,
				pied + sens * penche * 0.35 + Vector3.UP * haut * 0.6 + cote * 0.8, pied + sens * penche + Vector3.UP * haut]
		var t := [0.0, 0.0, 0.6, 0.6, 1.0]
		for i: int in [0, 2, 1, 1, 2, 3, 2, 4, 3]:
			outil.set_normal(Vector3.UP)
			outil.set_uv(Vector2(0.0, t[i]))
			outil.add_vertex(q[i])
	_touffe = outil.commit()
	return _touffe
