extends RefCounted
## La hache et la pioche : un manche de bois, une tête de pierre taillée, une ligature.
## Le manche suit +Y depuis la main. Le tranchant regarde vers +X.

const MANCHE := Color(0.55, 0.38, 0.23)
const PIERRE := Color(0.42, 0.45, 0.47)
const ECLAT := Color(0.68, 0.72, 0.72)
const LIEN := Color(0.72, 0.58, 0.36)
const TETE_M := 0.60  # de la main à la tête


static func creer(nom: String) -> MeshInstance3D:
	var o := SurfaceTool.new()
	o.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Le manche, un peu courbe et renflé aux deux bouts.
	var anneaux: Array = []
	for i in 11:
		var t := i / 10.0
		var y := lerpf(-0.16, TETE_M + 0.07, t)
		var r := 0.0165 + 0.006 * pow(absf(2.0 * t - 1.0), 3.0)
		anneaux.append([Vector3(0.018 * sin(3.2 * t) - 0.008, y, 0.0), Vector2(r * 1.25, r)])
	_tube(o, anneaux, MANCHE, 10)
	for i in 3:
		var y := TETE_M - 0.045 + 0.045 * i
		_tube(o, [[Vector3(0.0, y - 0.016, 0.0), Vector2(0.034, 0.030)], [Vector3(0.0, y, 0.0), Vector2(0.040, 0.036)], [Vector3(0.0, y + 0.016, 0.0), Vector2(0.034, 0.030)]], LIEN * (0.9 + 0.1 * i), 10)
	if nom == "hache":
		# Une lame en coin : talon épais, tranchant mince et large. [x, demi-hauteur, demi-épaisseur, décalage]
		_lame(o, [[-0.075, 0.026, 0.022, 0.0], [-0.02, 0.038, 0.034, 0.0], [0.05, 0.046, 0.026, -0.004], [0.115, 0.066, 0.012, -0.012], [0.150, 0.082, 0.0015, -0.018]])
	else:
		# Une pointe longue devant, un talon court derrière, un peu tombants.
		_lame(o, [[-0.13, 0.016, 0.014, -0.022], [-0.06, 0.030, 0.027, -0.006], [0.0, 0.036, 0.034, 0.0], [0.09, 0.029, 0.026, -0.008], [0.19, 0.016, 0.014, -0.034], [0.245, 0.003, 0.003, -0.056]])
	o.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = o.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.85
	m.material_override = mat
	return m


static func _quad(o: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, couleur: Color, lisse: int) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		o.set_smooth_group(lisse)
		o.set_color(Color(couleur, 1.0))
		o.add_vertex(p)


static func _tube(o: SurfaceTool, anneaux: Array, couleur: Color, cotes: int) -> void:
	for i in anneaux.size() - 1:
		for k in cotes:
			var p: Array[Vector3] = []
			for q: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				var a := TAU * q.y / cotes
				var r: Vector2 = anneaux[q.x][1]
				p.append(anneaux[q.x][0] + Vector3(r.x * cos(a), 0.0, r.y * sin(a)))
			_quad(o, p[0], p[1], p[2], p[3], couleur * (0.92 + 0.12 * fposmod(k * 0.37 + i * 0.21, 1.0)), 0)
	for bout: int in [0, anneaux.size() - 1]:
		var c: Vector3 = anneaux[bout][0]
		var r: Vector2 = anneaux[bout][1]
		for k in cotes:
			var a := TAU * k / cotes
			var b := TAU * (k + 1) / cotes
			var pa := c + Vector3(r.x * cos(a), 0.0, r.y * sin(a))
			var pb := c + Vector3(r.x * cos(b), 0.0, r.y * sin(b))
			_quad(o, c, pa if bout == 0 else pb, pb if bout == 0 else pa, c, couleur * 1.15, 0xffffffff)


## Des sections en losange écrasé, reliées : huit pans, comme une pierre taillée.
static func _lame(o: SurfaceTool, sections: Array) -> void:
	var anneaux: Array = []
	for i in sections.size():
		var s: Array = sections[i]
		var c := Vector3(s[0], TETE_M + s[3], 0.0)
		var j := 0.85 + 0.15 * fposmod(i * 0.618, 1.0)
		anneaux.append([c + Vector3(0, s[1], 0), c + Vector3(0, 0.5 * s[1], s[2]), c + Vector3(0, -0.45 * s[1] * j, s[2] * j), c + Vector3(0, -s[1], 0),
				c + Vector3(0, -0.5 * s[1], -s[2] * j), c + Vector3(0, 0.45 * s[1] * j, -s[2])])
	for i in anneaux.size() - 1:
		for k in 6:
			var l := (k + 1) % 6
			var mince: float = clampf(1.0 - sections[i + 1][2] / 0.022, 0.0, 1.0)
			_quad(o, anneaux[i][k], anneaux[i][l], anneaux[i + 1][l], anneaux[i + 1][k], PIERRE.lerp(ECLAT, mince) * (0.9 + 0.2 * fposmod(k * 0.41 + i * 0.27, 1.0)), 0xffffffff)
	for bout: int in [0, anneaux.size() - 1]:
		var a: Array = anneaux[bout]
		for k in range(1, 5):
			if bout == 0:
				_quad(o, a[0], a[k + 1], a[k], a[0], PIERRE, 0xffffffff)
			else:
				_quad(o, a[0], a[k], a[k + 1], a[0], ECLAT, 0xffffffff)
