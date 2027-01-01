extends Node3D
## Dessine le décor tenu par monde/decor.gd : un paquet d'instances par modèle et par cellule.

const Decor := preload("res://monde/decor.gd")
const Semis := preload("res://monde/semis.gd")
const Modeles := preload("res://monde/modeles.gd")
const Textures := preload("res://vue/textures.gd")

const PORTEE_M := 1500.0
const VUE_PAR_M := 75.0  # une forme se voit jusqu'à tant de fois sa hauteur

## Ce que le vent fait bouger, et de combien en haut, en mètres.
const SOUPLES := {"prairie_arbre_a": 0.10, "prairie_arbre_b": 0.10, "foret_arbre_a": 0.22, "foret_arbre_b": 0.16, "prairie_buisson": 0.05,
		"foret_fougere": 0.10, "plage_palmier": 0.25, "ciel_ballon": 0.35, "foret_arbre_geant": 0.3,
		"prairie_arbre_c": 0.25, "prairie_fleurs": 0.10, "marais_roseau": 0.22, "marais_arbre": 0.12}
## Ce qui vit mais n'est pas fait de feuilles : sa surface est lisse ou pierreuse.
const SANS_FEUILLES := ["grotte", "mine_entree", "glace_serac", "ciel_ballon", "champi_", "sel_", "source_", "corail_", "forme_"]
const LUEURS := {"grotte_cristal": 0.9, "champi_petit": 0.35}
const TRANSLUCIDES := {"ciel_ballon": 0.45, "champi_a": 0.18, "champi_voile": 0.3, "corail_eventail": 0.2}
const LUMIERES_MAX := 10
const LOIN_M := 130.0  # au-delà, la version allégée si elle existe

@export var decor: Decor

var _noeuds: Dictionary[Vector4i, Node3D] = {}
var _matieres := {}

static var _decoupe: Shader


func _ready() -> void:
	decor.portee_m = PORTEE_M
	decor.prete.connect(_montrer)
	decor.oubliee.connect(_cacher)
	# Les modèles posés un par un par la partie : arbres à couper, minerai, bûches.
	get_tree().node_added.connect(_habiller)
	for n in get_tree().get_nodes_in_group("modeles"):
		_habiller(n)
	decor.planete.recentre.connect(func(_d: Vector3) -> void: _replacer())


func _habiller(n: Node) -> void:
	if n is MeshInstance3D and n.has_meta("modele"):
		_peindre(n.get_meta("modele"), n.mesh)
		var t: Color = n.get_meta("teinte")
		n.set_instance_shader_parameter("teinte", Vector3(t.r, t.g, t.b))


func _cacher(id: Vector4i) -> void:
	if id in _noeuds:
		_noeuds[id].queue_free()
		_noeuds.erase(id)


func _replacer() -> void:
	for id in _noeuds:
		_noeuds[id].global_position = decor.planete.point_local(decor.cellules[id].centre)


func _montrer(c: Semis.Cellule) -> void:
	_cacher(c.id)
	var noeud := Node3D.new()
	var par_modele := {}
	for piece: Array in c.pieces:
		par_modele.get_or_add(piece[0], []).append(piece)
	for nom: String in par_modele:
		var liste: Array = par_modele[nom]
		var mesh := Modeles.mesh(nom)
		_peindre(nom, mesh)
		var plus_grand := 0.0
		for piece: Array in liste:
			plus_grand = maxf(plus_grand, (piece[1] as Transform3D).basis.x.length())
		var n := MultiMeshInstance3D.new()
		n.multimesh = _multi(liste, mesh)
		n.visibility_range_end = VUE_PAR_M * plus_grand * mesh.get_aabb().size.y + 90.0
		if nom in Semis.PETITS or nom == "grotte_cristal":
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		noeud.add_child(n)
		var loin := Modeles.mesh_loin(nom)
		if loin:
			_peindre(nom, loin)
			var n2: MultiMeshInstance3D = n.duplicate()
			n2.multimesh = _multi(liste, loin)
			n2.visibility_range_begin = LOIN_M
			n.visibility_range_end = LOIN_M
			noeud.add_child(n2)
		if nom == "grotte_cristal":
			_eclairer(noeud, liste)
	for pont in c.ponts:
		_ajouter(noeud, Decor.mesh_pont(pont, Decor._haut(c)), _matiere("pont", null, null))
	for g in c.grottes:
		_ajouter(noeud, Decor.mesh_grotte(c, g), _matiere("grotte", null, null))
	add_child(noeud)
	noeud.global_position = decor.planete.point_local(c.centre)
	_noeuds[c.id] = noeud


## Toutes les pièces d'un même modèle, dessinées d'un coup.
func _multi(liste: Array, mesh: Mesh) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = liste.size()
	for i in liste.size():
		multi.set_instance_transform(i, liste[i][1])
		multi.set_instance_color(i, liste[i][2])
		multi.set_instance_custom_data(i, Color(liste[i][3], float(liste[i][4]), fposmod(i * 0.37, 1.0), 0.0))
	return multi


func _ajouter(noeud: Node3D, mesh: Mesh, mat: Material) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	noeud.add_child(n)


## Les cristaux luisent : c'est la seule lumière des grottes.
func _eclairer(noeud: Node3D, cristaux: Array) -> void:
	for i in mini(LUMIERES_MAX, cristaux.size()):
		var place: Transform3D = cristaux[i][1]
		var taille := place.basis.x.length()
		var lampe := OmniLight3D.new()
		lampe.position = place.origin + place.basis.y.normalized() * (0.6 + 1.4 * taille)
		lampe.light_color = Color(0.45, 0.85, 1.0)
		lampe.light_energy = 1.1 + 0.9 * taille
		lampe.omni_range = 7.0 + 7.0 * taille
		lampe.distance_fade_enabled = true
		lampe.distance_fade_begin = 90.0
		lampe.distance_fade_length = 20.0
		noeud.add_child(lampe)


## Remplace les matières du fichier par les nôtres, une fois pour toutes.
func _peindre(nom: String, mesh: Mesh) -> void:
	for s in mesh.get_surface_count():
		var origine := mesh.surface_get_material(s)
		if origine is not ShaderMaterial:
			mesh.surface_set_material(s, _matiere(nom, mesh, origine as BaseMaterial3D))


## Un modèle peint par sommets garde ses couleurs ; un modèle qui a une image garde son image.
func _matiere(nom: String, mesh: Mesh, origine: BaseMaterial3D) -> ShaderMaterial:
	var cle: Variant = origine if origine else nom
	if cle in _matieres:
		return _matieres[cle]
	var mat := ShaderMaterial.new()
	var feuilles := origine != null and origine.resource_name.to_lower().contains("feuille")
	mat.shader = _feuillage() if feuilles else preload("res://vue/decor.gdshader")
	mat.set_shader_parameter("feuilles", feuilles)
	Textures.brancher(mat)
	mat.set_shader_parameter("souplesse_m", SOUPLES.get(nom.trim_suffix("_couronne"), 0.0))
	mat.set_shader_parameter("hauteur_m", mesh.get_aabb().end.y if mesh else 1.0)
	var roche := nom in Semis.A_TEINDRE or nom.begins_with("bloc_")
	mat.set_shader_parameter("grain", 0.35 if nom.begins_with("forge_") else 0.8 if roche or nom in ["grotte", "mine_entree"] else 0.9)
	mat.set_shader_parameter("plante", not nom.begins_with("forge_") and not roche and not SANS_FEUILLES.any(nom.begins_with))
	mat.set_shader_parameter("rondin", nom.begins_with("rondin"))
	mat.set_shader_parameter("cadre", nom == "mine_entree")
	mat.set_shader_parameter("lueur", LUEURS.get(nom, 0.0))
	mat.set_shader_parameter("translucide", TRANSLUCIDES.get(nom, 0.0))
	mat.set_shader_parameter("abri", nom == "grotte")
	var image: Texture2D = origine.albedo_texture if origine else null
	if nom.begins_with("rondin "):
		image = _ecorce(nom.trim_prefix("rondin "))
	if image:
		mat.set_shader_parameter("image", image)
		mat.set_shader_parameter("a_image", true)
	_matieres[cle] = mat
	return mat


## L'image du tronc d'un arbre, pour que son bois coupé garde la même écorce. Rien s'il est peint par sommets.
func _ecorce(arbre: String) -> Texture2D:
	var mesh := Modeles.mesh(arbre)
	_peindre(arbre, mesh)
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as ShaderMaterial
		if not mat.get_shader_parameter("feuilles") and mat.get_shader_parameter("a_image"):
			return mat.get_shader_parameter("image")
	return null


## Le même shader, vu des deux côtés et découpé : ces deux choses ne se règlent pas par un paramètre.
static func _feuillage() -> Shader:
	if not _decoupe:
		_decoupe = Shader.new()
		_decoupe.code = preload("res://vue/decor.gdshader").code.replace("// DECOUPE", "#define DECOUPE").replace("cull_back", "cull_disabled")
	return _decoupe
