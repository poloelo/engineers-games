extends Node3D
## Ce qu'on voit et ce qu'on entend de la forge. La forme, la couleur et le relief de la plaque sont lus
## dans sim/tole.gd, les gestes dans monde/forge.gd. Ajouté comme enfant de la forge, dans son repère.

const Forge := preload("res://monde/forge.gd")
const Tole := Forge.Tole
const Formes := preload("res://monde/formes.gd")
const Modeles := preload("res://monde/modeles.gd")
const Sons := preload("res://vue/sons_forge.gd")
const Nommer := preload("res://vue/nommer.gd")

const NX := Tole.NX
const NY := Tole.NY
const RELIEF := 4.0  # comme dans tole.gdshader
const MARQUES := Vector2i(240, 176)
const CREUX_M := 0.0006  # au milieu d'un coup qui écrase tout
const BRAISE := Color(1.0, 0.36, 0.08)
const TRAIT := Color(0.55, 0.8, 1.0)
const ANNEAU_M := 0.17
const ANNEAU_REPOS := 1.78
const ANNEAU_BOUT := 0.72
const A_PART := 1 << 18

var forge: Forge

var _plaque := MeshInstance3D.new()
var _matiere := ShaderMaterial.new()
var _forme := ArrayMesh.new()
var _faces := PackedInt32Array()
var _uv := PackedVector2Array()
var _etat: ImageTexture
var _marques: ImageTexture
var _image_marques: Image
var _vu := []
var _tole_vue: Tole
var _perles := MultiMeshInstance3D.new()
var _fonds: Array[MeshInstance3D] = []
var _marteau := MeshInstance3D.new()
var _braises := MeshInstance3D.new()
var _foyer := OmniLight3D.new()
var _lueur := OmniLight3D.new()
var _eclair := OmniLight3D.new()
var _anneau := MeshInstance3D.new()
var _lumiere_anneau := OmniLight3D.new()
var _torche := Node3D.new()
var _dard := MeshInstance3D.new()
var _etincelles: Array[CPUParticles3D] = []
var _flammes := CPUParticles3D.new()
var _escarbilles := CPUParticles3D.new()
var _gouttes := CPUParticles3D.new()
var _tour := 0
var _brasees := 0
var _coule_kg := 0.0
var _voix: Array[AudioStreamPlayer3D] = []
var _feu_son := AudioStreamPlayer3D.new()
var _souffle := AudioStreamPlayer3D.new()
var _tache := -1
var _nommer: Nommer
var _modeles := {}  # poste -> ses modèles, pour les éclairer sous la souris


func _init(de: Forge) -> void:
	forge = de


func _ready() -> void:
	_tache = WorkerThreadPool.add_task(Sons.preparer)
	_preparer_plaque()
	_preparer_outils()
	_preparer_feu()
	_preparer_sons()
	_nommer = Nommer.new(forge)
	add_child(_nommer)
	# Sous le toit, l'ombre : sans elle, on ne verrait pas le métal rougir.
	var air: Environment = get_viewport().world_3d.environment
	if air == null:
		for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			air = (n as WorldEnvironment).environment
	if air:
		air = air.duplicate()
		air.ambient_light_energy *= 0.55
		air.glow_enabled = true
		air.glow_intensity = 0.55
		air.glow_bloom = 0.0
		air.glow_hdr_threshold = 0.95
		air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		forge.camera.environment = air
	for enfant in forge.get_children():
		for m in enfant.get_children():
			var poste: String = {"forge_enclume": "enclume", "forge_foyer": "feu", "forge_chevalet": "forme"}.get(m.get_meta("modele", ""), "")
			if poste:
				_modeles[poste] = m
	forge.frappe.connect(_frapper)
	forge.deplacee.connect(func(vers: int) -> void:
		_jouer("pose", -9.0, randf_range(0.9, 1.1) * (0.8 if vers == Tole.Lieu.FEU else 1.0), _lieu(vers)))
	forge.refusee.connect(func() -> void: _jouer("refus", -6.0, 1.0, Forge.FORME))


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


# --- Préparer ---

func _preparer_plaque() -> void:
	_matiere.shader = preload("res://vue/tole.gdshader")
	_plaque.mesh = _forme
	_plaque.material_override = _matiere
	_plaque.layers = A_PART  # sa propre lueur ne doit pas l'éclairer
	add_child(_plaque)
	var large := NX + 1
	var dessous := large * (NY + 1)
	for cote in 2:
		for j in NY + 1:
			for i in NX + 1:
				# Un peu rentré : au bord exact, la texture mélangerait avec l'autre côté.
				_uv.append(Vector2(clampf(float(i) / NX, 0.004, 0.996), clampf(float(j) / NY, 0.004, 0.996)))
	for j in NY:
		for i in NX:
			var a := j * large + i
			_faces.append_array([a, a + 1, a + large, a + 1, a + large + 1, a + large])
			a += dessous
			_faces.append_array([a, a + large, a + 1, a + 1, a + large, a + large + 1])
	for i in NX:
		for a: int in [i, NY * large + i]:
			_faces.append_array([a, a + dessous, a + 1, a + 1, a + dessous, a + dessous + 1])
	for j in NY:
		for a: int in [j * large, j * large + NX]:
			_faces.append_array([a, a + large, a + dessous, a + large, a + dessous + large, a + dessous])
	_image_marques = Image.create_empty(MARQUES.x, MARQUES.y, false, Image.FORMAT_RF)
	_marques = ImageTexture.create_from_image(_image_marques)
	_matiere.set_shader_parameter("marques", _marques)
	_lire_etat()
	# La brasure : une perle dorée par morceau de couture fermé.
	var perle := SphereMesh.new()
	perle.radius = 1.0
	perle.height = 2.0
	perle.radial_segments = 10
	perle.rings = 5
	var or_ := StandardMaterial3D.new()
	or_.albedo_color = Color(0.95, 0.72, 0.30)
	or_.roughness = 0.35
	or_.metallic = 0.3
	or_.vertex_color_use_as_albedo = false
	perle.material = or_
	_perles.multimesh = MultiMesh.new()
	_perles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_perles.multimesh.mesh = perle
	_perles.multimesh.instance_count = Tole.COUTURE_NB
	_perles.multimesh.visible_instance_count = 0
	add_child(_perles)
	for i in 2:
		var fond := CylinderMesh.new()
		fond.top_radius = 1.0
		fond.bottom_radius = 1.0
		fond.height = 1.0
		fond.radial_segments = 40
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.34, 0.22)
		m.roughness = 0.5
		var n := MeshInstance3D.new()
		n.mesh = fond
		n.material_override = m
		add_child(n)
		_fonds.append(n)


func _preparer_outils() -> void:
	_marteau.mesh = Modeles.mesh("forge_marteau")
	_marteau.set_meta("modele", "forge_marteau")
	_marteau.set_meta("teinte", Color.WHITE)
	_marteau.add_to_group("modeles")
	add_child(_marteau)
	# L'anneau du scanner, sur son pied.
	var tore := TorusMesh.new()
	tore.inner_radius = ANNEAU_M
	tore.outer_radius = ANNEAU_M + 0.022
	tore.rings = 48
	tore.ring_segments = 12
	_anneau.mesh = tore
	_anneau.material_override = _clair(TRAIT, 0.7)
	_anneau.rotation.z = PI / 2.0
	add_child(_anneau)
	var fer := Color(0.33, 0.35, 0.39)
	Formes.boite(self, Vector3(0.05, 0.80, 0.05), fer, Formes.en(ANNEAU_REPOS, 0.42, Forge.FORME.z), false)
	Formes.boite(self, Vector3(0.24, 0.04, 0.30), fer, Formes.en(ANNEAU_REPOS, 0.02, Forge.FORME.z), false)
	# Le rail sous la pièce, où glisse l'anneau.
	Formes.boite(self, Vector3(ANNEAU_REPOS - ANNEAU_BOUT + 0.1, 0.02, 0.02), fer, Formes.en(0.5 * (ANNEAU_REPOS + ANNEAU_BOUT), 0.80, Forge.FORME.z), false)
	_lumiere_anneau.light_color = TRAIT
	_lumiere_anneau.omni_range = 1.2
	_lumiere_anneau.light_energy = 0.25
	add_child(_lumiere_anneau)
	# Le chalumeau : un tube coudé et son dard bleu. La pointe est à l'origine, le corps vers +Y.
	Formes.rond(_torche, 0.010, 0.10, Color(0.80, 0.62, 0.30), Formes.en(0.0, 0.11, 0.0), false, 0.014)
	Formes.rond(_torche, 0.014, 0.34, fer, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0.0, 0.28, 0.12)), false)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.011
	cone.bottom_radius = 0.001
	cone.height = 0.07
	cone.radial_segments = 10
	_dard.mesh = cone
	_dard.position.y = 0.03
	_dard.material_override = _clair(Color(0.55, 0.8, 1.0), 2.0)
	_torche.add_child(_dard)
	add_child(_torche)


func _preparer_feu() -> void:
	_braises.mesh = Modeles.mesh("forge_braises")
	_braises.position = Forge.FOYER
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded;
// Chaque morceau de charbon a sa clarté, portée par sa couleur ; le soufflet la fait respirer.
varying float chaud;
void vertex() {
	float c = COLOR.r;
	chaud = clamp(c * (0.80 + 0.22 * sin(TIME * 2.1 + c * 40.0) + 0.10 * sin(TIME * 5.3 + c * 90.0)), 0.0, 1.0);
}
void fragment() {
	vec3 c = mix(vec3(0.05, 0.008, 0.006), vec3(0.75, 0.05, 0.008), smoothstep(0.25, 0.42, chaud));
	c = mix(c, vec3(1.5, 0.32, 0.03), smoothstep(0.52, 0.64, chaud));
	c = mix(c, vec3(1.9, 1.0, 0.28), smoothstep(0.80, 0.92, chaud));
	ALBEDO = c * (0.72 + 0.28 * max(0.0, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y));
}"""
	_braises.material_override = m
	add_child(_braises)
	_foyer.light_color = Color(1.0, 0.52, 0.20)
	_foyer.omni_range = 4.2
	_foyer.position = Forge.BRAISES + Vector3(0.0, 0.35, 0.0)
	_foyer.shadow_enabled = false
	add_child(_foyer)
	_lueur.omni_range = 1.9
	_lueur.omni_attenuation = 0.5  # elle vient de toute la plaque, pas d'un point
	_lueur.light_cull_mask = ~A_PART & 0xfffff
	_lueur.light_specular = 0.2
	add_child(_lueur)
	_eclair.light_color = Color(1.0, 0.7, 0.35)
	_eclair.omni_range = 2.2
	_eclair.light_energy = 0.0
	_eclair.light_cull_mask = ~A_PART & 0xfffff
	add_child(_eclair)

	_regler(_flammes, 46, 0.5, 0.026, [Color(1.2, 0.42, 0.05, 0.5), Color(1.1, 0.16, 0.01, 0.4), Color(0.5, 0.04, 0.01, 0.0)])
	(_flammes.mesh as SphereMesh).height = 0.17  # des langues, pas des boules
	((_flammes.mesh as SphereMesh).material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flammes.position = Forge.BRAISES
	_flammes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flammes.emission_sphere_radius = 0.24
	_flammes.direction = Vector3.UP
	_flammes.spread = 6.0
	_flammes.gravity = Vector3(0.0, 0.9, 0.0)
	_flammes.initial_velocity_min = 0.15
	_flammes.initial_velocity_max = 0.45
	_flammes.emitting = true
	_regler(_escarbilles, 14, 1.9, 0.0035, [Color(1.9, 1.0, 0.3), Color(1.6, 0.35, 0.05), Color(0.4, 0.03, 0.0, 0.0)])
	_escarbilles.position = Forge.BRAISES
	_escarbilles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_escarbilles.emission_sphere_radius = 0.22
	_escarbilles.direction = Vector3.UP
	_escarbilles.spread = 22.0
	_escarbilles.gravity = Vector3(0.15, 0.35, 0.0)
	_escarbilles.initial_velocity_min = 0.3
	_escarbilles.initial_velocity_max = 0.9
	_escarbilles.emitting = true
	# Trois gerbes à tour de rôle : un coup n'efface pas celle d'avant.
	for i in 3:
		var g := CPUParticles3D.new()
		_regler(g, 60, 0.5, 0.0017, [Color(1.9, 1.1, 0.35), Color(1.7, 0.42, 0.05), Color(0.5, 0.04, 0.0, 0.0)])
		(g.mesh as SphereMesh).height = 0.022  # un trait dans le sens de la course
		g.particle_flag_align_y = true
		g.one_shot = true
		g.explosiveness = 0.95
		g.direction = Vector3.UP
		g.spread = 82.0
		g.gravity = Vector3(0.0, -9.81, 0.0)
		g.damping_min = 0.6
		g.damping_max = 2.0
		_etincelles.append(g)
	# Le cuivre fondu qui tombe de la plaque.
	_regler(_gouttes, 10, 0.5, 0.008, [Color(1.9, 1.5, 0.7), Color(1.7, 0.6, 0.1), Color(0.8, 0.1, 0.0)])
	_gouttes.one_shot = true
	_gouttes.explosiveness = 0.7
	_gouttes.gravity = Vector3(0.0, -9.81, 0.0)
	_gouttes.initial_velocity_max = 0.3


func _regler(p: CPUParticles3D, nb: int, vie_s: float, rayon_m: float, teintes: Array) -> void:
	var grain := SphereMesh.new()
	grain.radius = rayon_m
	grain.height = 2.0 * rayon_m
	grain.radial_segments = 6
	grain.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain.material = m
	p.mesh = grain
	p.amount = nb
	p.lifetime = vie_s
	p.local_coords = true  # le bas d'ici n'est pas le bas du monde : la planète est ronde
	p.emitting = false
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var fin := Curve.new()
	fin.add_point(Vector2(0.0, 1.0))
	fin.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = fin
	var g := Gradient.new()
	g.colors = PackedColorArray(teintes)
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = g
	add_child(p)


func _clair(c: Color, force: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * force, c.g * force, c.b * force)
	return m


func _preparer_sons() -> void:
	for i in 10:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 4.0
		v.max_distance = 60.0
		add_child(v)
		_voix.append(v)
	for v: AudioStreamPlayer3D in [_feu_son, _souffle]:
		v.unit_size = 1.6
		v.max_distance = 18.0
		add_child(v)
	_feu_son.position = Forge.BRAISES
	_feu_son.volume_db = -14.0
	_souffle.position = Forge.FORME


func _jouer(nom: String, niveau_db: float, hauteur: float, ou: Vector3) -> void:
	if niveau_db < -45.0 or not is_inside_tree():
		return
	for v in _voix:
		if not v.playing:
			v.stream = Sons.prendre(nom)
			v.volume_db = niveau_db
			v.pitch_scale = clampf(hauteur, 0.3, 3.0)
			v.position = ou
			v.play()
			return


# --- À chaque image ---

func _process(delta: float) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_feu_son.stream = Sons.prendre("feu")
		_souffle.stream = Sons.prendre("chalumeau")
		_feu_son.play()
	var t := Time.get_ticks_msec() / 1000.0
	_foyer.light_energy = 0.62 + 0.09 * sin(t * 7.3) + 0.06 * sin(t * 12.7 + 1.0)
	_eclair.light_energy *= exp(-14.0 * delta)
	var tole := forge.tole
	if tole != _tole_vue:
		_tole_vue = tole
		_vu = []
		_brasees = 0
		_coule_kg = 0.0
		_image_marques.fill(Color(0, 0, 0))
		_marques.update(_image_marques)
	_lire_etat()
	_placer_plaque()
	_montrer_couture()
	_montrer_marteau()
	_montrer_chalumeau(t)
	_montrer_anneau()
	for poste: String in _modeles:
		var force := 1.3 if forge.ouverte and forge.survol == poste and forge.trajet >= 1.0 and forge.scan < 0.0 else 1.0
		(_modeles[poste] as MeshInstance3D).set_instance_shader_parameter("teinte", Vector3.ONE * force)
	if tole.coule_kg > _coule_kg:
		_coule_kg = tole.coule_kg
		_gouttes.position = _lieu(tole.lieu)
		_gouttes.restart()
		_jouer("goutte", -4.0, 0.5, _lieu(tole.lieu))


func _lieu(lieu: int) -> Vector3:
	return [Forge.ENCLUME, Forge.BRAISES, Forge.FORME][lieu]


## Température, épaisseur, écrouissage et présence de chaque case, pour la matière de la plaque.
func _lire_etat() -> void:
	var tole := forge.tole
	var points := PackedFloat32Array()
	points.resize(Tole.NB * 4)
	var lumiere := 0.0
	for c in Tole.NB:
		var t := tole.temperature_k[c]
		points[4 * c] = t
		points[4 * c + 1] = tole.epaisseur_m[c]
		points[4 * c + 2] = tole.ecroui[c]
		points[4 * c + 3] = 1.0 if tole.masse_kg[c] > 0.0 else 0.0
		if t > 750.0:
			lumiere += pow((t - 750.0) / 600.0, 2.0) / Tole.NB
	var image := Image.create_from_data(NX, NY, false, Image.FORMAT_RGBAF, points.to_byte_array())
	if _etat == null:
		_etat = ImageTexture.create_from_image(image)
		_matiere.set_shader_parameter("etat", _etat)
	else:
		_etat.update(image)
	_lueur.light_energy = 0.0 if forge.vide else 0.7 * lumiere
	_lueur.light_color = Color(1.0, 0.25, 0.06).lerp(Color(1.0, 0.72, 0.36), clampf(lumiere * 1.3, 0.0, 1.0))


func _placer_plaque() -> void:
	var tole := forge.tole
	var k := smoothstep(0.0, 1.0, forge.trajet)
	var en_vol := forge.trajet < 1.0
	var sur_forme := tole.lieu == Tole.Lieu.FORME and not en_vol
	var vu := [tole.version, tole.roule if sur_forme else 0.0, sur_forme]
	if vu != _vu:
		_vu = vu
		_batir_plaque(sur_forme)
	var place := Transform3D()
	if not sur_forme:
		place = _pose(tole.lieu)
		if en_vol:
			var d := _pose(forge.depart)
			place = Transform3D(Basis(d.basis.get_rotation_quaternion().slerp(place.basis.get_rotation_quaternion(), k)), d.origin.lerp(place.origin, k))
			place.origin.y += 0.34 * sin(PI * k)
			place.basis = Basis(Vector3.RIGHT, -0.5 * sin(PI * k)) * place.basis
	_plaque.transform = place
	_plaque.visible = not forge.vide
	_lueur.position = place.origin + Vector3(0.0, 0.30, -0.12) if not sur_forme else Forge.FORME + Vector3(0.0, 0.25, 0.1)
	_matiere.set_shader_parameter("releve", 99.0)
	for n in _fonds:
		n.visible = sur_forme and not forge.vide
	if sur_forme:
		var r := tole.rayon_m()
		for i in 2:
			var h := maxf(0.0015, 0.5 * (tole.epaisseur_m[0] + tole.epaisseur_m[Tole.NB - 1]))
			_fonds[i].transform = Transform3D(Basis(Vector3.BACK, PI / 2.0).scaled_local(Vector3(r, 2.0 * h, r)),
					Forge.FORME + Vector3((0.5 * tole.longueur_m() - 0.004) * (1 if i else -1), 0.0, 0.0))
		if forge.scan >= 0.0:
			_matiere.set_shader_parameter("releve", _x_anneau())
		elif forge.en_attente:
			_matiere.set_shader_parameter("releve", -99.0)


## À plat, telle que l'enclume, le feu ou la forme la reçoivent. Pour la forme, on la retourne.
func _pose(lieu: int) -> Transform3D:
	if lieu == Tole.Lieu.FORME:
		var tole := forge.tole
		var c := tole.cadre()
		return Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(1, 0, 0)),
				Forge.FORME + Vector3(-c.get_center().y, tole.rayon_m(), -c.position.x))
	return Transform3D(Basis(), _lieu(lieu))


func _batir_plaque(sur_forme: bool) -> void:
	var tole := forge.tole
	var nb := (NX + 1) * (NY + 1)
	var points := PackedVector3Array()
	var normales := PackedVector3Array()
	points.resize(2 * nb)
	normales.resize(2 * nb)
	var milieu := tole.cadre().get_center().y
	for j in NY + 1:
		for i in NX + 1:
			var somme := 0.0
			var combien := 0
			for dj in range(maxi(0, j - 1), mini(NY, j + 1)):
				for di in range(maxi(0, i - 1), mini(NX, i + 1)):
					var e := tole.epaisseur_m[dj * NX + di]
					if e > 0.0:
						somme += e
						combien += 1
			var h := RELIEF * somme / maxi(1, combien)
			var n := Tole.noeud(i, j)
			var p := tole.noeuds[n]
			if sur_forme:
				var ici := _sur_forme(p, milieu)
				points[n] = ici[0] + ici[1] * h
				points[n + nb] = ici[0]
				normales[n] = ici[1]
				normales[n + nb] = -ici[1]
			else:
				points[n] = Vector3(p.x, h, p.y)
				points[n + nb] = Vector3(p.x, 0.0, p.y)
				normales[n] = Vector3.UP
				normales[n + nb] = Vector3.DOWN
	var tout := []
	tout.resize(Mesh.ARRAY_MAX)
	tout[Mesh.ARRAY_VERTEX] = points
	tout[Mesh.ARRAY_NORMAL] = normales
	tout[Mesh.ARRAY_TEX_UV] = _uv
	tout[Mesh.ARRAY_INDEX] = _faces
	_forme.clear_surfaces()
	_forme.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tout)


## Un point de la plaque en cours de roulage, et sa normale vers l'extérieur.
## Ce qui est déjà roulé passe derrière la forme, le reste dépasse à plat vers le forgeron.
func _sur_forme(p: Vector2, milieu: float) -> Array:
	var tole := forge.tole
	var r := tole.rayon_m()
	var s := p.x - tole.cadre().position.x
	var d := s - tole.roule * TAU * r
	var centre := Vector2(0.0, 0.0)  # y, z
	var a := -d / r  # compté du haut vers l'arrière
	var rayon := r
	if d > 0.0:
		# À la fin, ce qui dépasse se rabat sur le tube.
		var pli := smoothstep(0.82, 1.0, tole.roule)
		if pli < 0.01:
			var t0 := forge.tourne_rad()
			return [Forge.FORME + Vector3(p.y - milieu, r * cos(t0) - d * sin(t0), r * sin(t0) + d * cos(t0)), Vector3(0.0, cos(t0), sin(t0))]
		rayon = r / pli
		a = -d / rayon
		centre.x = r - rayon
		rayon += pli * 0.004
	elif s < 0.0:
		rayon -= 0.004
	a = forge.tourne_rad() - a
	# L'axe de l'arc tourne avec le tube.
	var t := forge.tourne_rad()
	var c := Vector3(0.0, centre.x * cos(t), centre.x * sin(t))
	var n := Vector3(0.0, cos(a), sin(a))
	return [Forge.FORME + Vector3(p.y - milieu, 0.0, 0.0) + c + n * rayon, n]


func _montrer_couture() -> void:
	var tole := forge.tole
	var nb := 0
	if tole.lieu == Tole.Lieu.FORME and tole.roule >= 1.0 and forge.trajet >= 1.0:
		var n := Vector3(0.0, cos(forge.tourne_rad()), sin(forge.tourne_rad()))
		for k in Tole.COUTURE_NB:
			if tole.brasee[k]:
				var part := (k + 0.5) / Tole.COUTURE_NB
				var base := Basis(Vector3.RIGHT, n, Vector3.RIGHT.cross(n)).scaled_local(Vector3(0.0062, 0.0038, 0.0052 + 0.001 * sin(k * 2.4)))
				_perles.multimesh.set_instance_transform(nb, Transform3D(base, forge.place_couture(part) + n * 0.011))
				nb += 1
	_perles.multimesh.visible_instance_count = nb
	var m: StandardMaterial3D = (_perles.multimesh.mesh as SphereMesh).material
	m.albedo_color = Color(0.45, 0.68, 0.95) if forge.en_attente else Color(0.95, 0.72, 0.30)
	if nb > _brasees:
		# Chaque perle sonne un peu plus haut : on entend la couture se fermer.
		_jouer("goutte", -11.0, 0.8 + 0.8 * tole.part_brasee(), forge.place_couture(0.5))
	_brasees = nb


func _montrer_marteau() -> void:
	var tole := forge.tole
	_marteau.visible = forge.ouverte and tole.lieu == Tole.Lieu.ENCLUME and forge.trajet >= 1.0
	var vise := forge.visee if forge.visee.is_finite() else Vector2.ZERO
	var force := 0.0
	if _marteau.visible:
		if not forge._tombe:
			_vise = _vise.lerp(vise, 0.5)
		# Au repos la masse est tenue de côté : elle ne cache pas ce qu'on vise.
		var leve := clampf((forge.hauteur_m - Forge.REPOS_M) / Forge.LEVEE_M, 0.0, 1.0)
		var ecart := _ecart
		ecart = move_toward(ecart, 0.0 if forge._appuie or forge._tombe or forge.hauteur_m < Forge.REPOS_M * 0.9 else 1.0, 0.09)
		_ecart = ecart
		var tete := Forge.ENCLUME + Vector3(_vise.x + 0.13 * ecart, 0.008 + forge.hauteur_m, _vise.y + 0.05 * ecart)
		var main := Vector3(tete.x + 0.30, Forge.ENCLUME.y + 0.02 + 0.42 * forge.hauteur_m, tete.z + 0.80 - 0.18 * leve)
		var z := (main - tete).normalized()
		var x := Vector3.UP.cross(z).normalized()
		_marteau.transform = Transform3D(Basis(x, z.cross(x), z), tete)
		force = 1.0 if forge.visee.is_finite() else 0.0
	_matiere.set_shader_parameter("ombre", force)
	_matiere.set_shader_parameter("visee", Vector3(vise.x, vise.y, 0.62 * Tole.FACE_M))


var _vise := Vector2.ZERO
var _ecart := 1.0


func _montrer_chalumeau(t: float) -> void:
	var tole := forge.tole
	var pret := tole.lieu == Tole.Lieu.FORME and tole.roule >= 1.0 and forge.trajet >= 1.0 and forge.scan < 0.0 and not forge.en_attente
	_torche.visible = forge.ouverte and pret and not tole.est_fermee()
	_dard.visible = forge.chalumeau
	if _torche.visible:
		var a := forge.tourne_rad()
		var n := Vector3(0.0, cos(a), sin(a))
		var ou := forge.place_couture(1.0) + Vector3(0.16, 0.05, 0.12)  # posé à côté
		if forge.visee.is_finite():
			ou = forge.place_couture(0.5) + Vector3(forge.visee.y - tole.couture(0.5).y, 0.0, 0.0) + Vector3(0.0, -n.z, n.y) * (forge.visee.x - tole.couture(0.5).x) + n * 0.016
		var penche := Basis(Vector3.BACK, -0.55) * Basis(Vector3.RIGHT, 0.35)
		_torche.transform = Transform3D(penche, _torche.position.lerp(ou, 0.5))
		_dard.scale = Vector3.ONE * (0.92 + 0.12 * sin(t * 61.0))
	if forge.chalumeau and _souffle.stream:
		if not _souffle.playing:
			_souffle.play()
		_souffle.volume_db = -12.0
		_eclair.position = _torche.position + Vector3(0.0, 0.06, 0.06)
		_eclair.light_energy = maxf(_eclair.light_energy, 0.6)
	elif _souffle.playing:
		_souffle.stop()


func _x_anneau() -> float:
	return lerpf(ANNEAU_REPOS, ANNEAU_BOUT, smoothstep(0.0, 1.0, forge.scan)) if forge.scan >= 0.0 else (ANNEAU_BOUT if forge.en_attente else ANNEAU_REPOS)


func _montrer_anneau() -> void:
	var tole := forge.tole
	var pret := tole.lieu == Tole.Lieu.FORME and tole.roule >= 1.0
	var x := _x_anneau()
	if forge.scan < 0.0:
		x = lerpf(_anneau.position.x, x, 0.12)
	elif forge.scan < 0.03 and not _balaye:
		_jouer("anneau", -10.0, 1.0, Forge.FORME)
	_balaye = forge.scan >= 0.0
	_anneau.position = Vector3(x, Forge.FORME.y, Forge.FORME.z)
	_lumiere_anneau.position = _anneau.position + Vector3(0.0, 0.1, 0.25)
	var force := 1.6 if forge.scan >= 0.0 else (1.25 if forge.survol == "anneau" and pret else (0.8 if pret else 0.3))
	(_anneau.material_override as StandardMaterial3D).albedo_color = Color(TRAIT.r * force, TRAIT.g * force, TRAIT.b * force)
	_lumiere_anneau.light_energy = 0.45 * force


var _balaye := false


# --- Le coup ---

func _frapper(bilan: Dictionary, ou: Vector3) -> void:
	# Ce que le cuivre prend fait un bruit sourd. Ce qu'il rend fait sonner l'enclume.
	var pris := sqrt(bilan.absorbe_j / Forge.ENERGIE_MAX_J)
	var rendu := sqrt(bilan.rebond_j / Forge.ENERGIE_MAX_J)
	_jouer("mat", linear_to_db(maxf(1e-4, 0.9 * pris)), randf_range(0.94, 1.06), ou)
	_jouer("enclume", linear_to_db(maxf(1e-4, 0.8 * rendu)) - 4.0, randf_range(0.97, 1.03), ou)
	if not bilan.touche:
		return
	# Une plaque mince et froide vibre ; épaisse, elle sonne plus haut ; chaude, elle est molle et se tait.
	var froide := 1.0 - smoothstep(450.0, 950.0, bilan.temperature_k)
	_jouer("cuivre", linear_to_db(maxf(1e-4, 0.55 * froide * (pris + rendu))), 0.55 + 450.0 * bilan.epaisseur_m * 0.5, ou)
	_marquer(forge._cible, bilan.ecrase)
	# Des écailles de métal chaud sautent, d'autant plus que le coup écrase.
	var chaud := smoothstep(780.0, 1150.0, bilan.temperature_k)
	if chaud > 0.02:
		var g := _etincelles[_tour % 3]
		_tour += 1
		g.position = ou + Vector3(0.0, 0.015, 0.0)
		g.amount = maxi(4, int(70.0 * chaud * pris))
		g.initial_velocity_min = 0.6 * pris
		g.initial_velocity_max = 0.8 + 3.4 * pris
		g.restart()
		_eclair.position = ou + Vector3(0.0, 0.12, 0.0)
		_eclair.light_energy = 1.3 * chaud * pris


## Un creux rond dans le relief, là où la masse est tombée. Il efface en partie les creux d'avant.
func _marquer(p: Vector2, ecrase: float) -> void:
	var tole := forge.tole
	var c := tole.case_en(p)
	if c < 0:
		return
	var a := tole.noeuds[Tole.noeud(c % NX, c / NX)]
	var u := tole.noeuds[Tole.noeud(c % NX + 1, c / NX)] - a
	var v := tole.noeuds[Tole.noeud(c % NX, c / NX + 1)] - a
	var t := Transform2D(u, v, a).affine_inverse() * p
	var centre := Vector2((c % NX + t.x) / NX * MARQUES.x, (c / NX + t.y) / NY * MARQUES.y)
	var px := Vector2(MARQUES.x / NX / u.length(), MARQUES.y / NY / v.length())  # pixels par mètre
	var rayon := 0.62 * Tole.FACE_M
	var fond := CREUX_M * clampf(3.0 * ecrase, 0.05, 1.0)
	var efface := clampf(3.0 * ecrase, 0.0, 0.85)
	for y in range(maxi(0, int(centre.y - rayon * px.y)), mini(MARQUES.y, int(centre.y + rayon * px.y) + 2)):
		for x in range(maxi(0, int(centre.x - rayon * px.x)), mini(MARQUES.x, int(centre.x + rayon * px.x) + 2)):
			var loin := ((Vector2(x, y) - centre) / px).length() / rayon
			if loin < 1.0:
				var creux := fond * (1.0 - loin * loin)
				_image_marques.set_pixel(x, y, Color(lerpf(_image_marques.get_pixel(x, y).r, creux, maxf(0.15, efface)), 0.0, 0.0))
	_marques.update(_image_marques)
