extends SubViewportContainer
## Le monde bleu en volume : les pièces sur un fond de papier bleu, et la caméra de monde/regard_bleu.gd.
## Les points d'attache, les poignées et les mots se dessinent par-dessus : voir vue/plan.gd.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Pieces := preload("res://sim/pieces.gd")
const Pieces3D := preload("res://vue/pieces_3d.gd")
const Dessin := preload("res://vue/dessin.gd")
const Solides := preload("res://vue/solides.gd")

const CAISSE := AABB(Vector3(-2.0, -1.3, -0.85), Vector3(4.0, 2.6, 1.7))
const CARREAU_M := 0.1

@export var bleu: MondeBleu

var _vue := SubViewport.new()
var _monde := Node3D.new()
var _camera := Camera3D.new()
var _pieces := Pieces3D.new()
var _modele := Pieces3D.new()
var _suite := Pieces3D.new()
var _feuille := MeshInstance3D.new()
var _axes := MeshInstance3D.new()
var _calque_vu: MondeBleu.Plan
var _calque_sim: MondeBleu.Mecanisme
var _survolee := StandardMaterial3D.new()
var _choisie := StandardMaterial3D.new()


func _ready() -> void:
	bleu.en_volume = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.gui_disable_input = true
	_vue.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vue)
	_vue.add_child(_monde)
	_camera.fov = rad_to_deg(MondeBleu.Regard.OUVERTURE_RAD)
	_camera.near = 0.02
	_camera.far = 30.0
	_vue.add_child(_camera)
	_eclairer()
	_papier()
	_modele.fantome = Color(0.45, 0.68, 1.0, 0.28)
	_suite.fantome = Color(1.0, 0.86, 0.45, 0.6)
	for p: Pieces3D in [_pieces, _modele, _suite]:
		_vue.add_child(p)
	for m: Array in [[_survolee, Color(1.0, 1.0, 1.0, 0.16)], [_choisie, Color(Dessin.MOUVEMENT, 0.35)]]:
		m[0].albedo_color = m[1]
		m[0].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m[0].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _eclairer() -> void:
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Dessin.FOND.darkened(0.25)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.75, 0.85, 1.0)
	air.environment.ambient_light_energy = 0.5
	air.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_vue.add_child(air)
	var jour := DirectionalLight3D.new()
	jour.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	jour.light_energy = 0.8
	jour.shadow_enabled = true
	jour.directional_shadow_max_distance = 12.0
	_vue.add_child(jour)


## Le fond et le sol de la caisse, quadrillés comme la feuille.
func _papier() -> void:
	var fond := Solides.neuve(Dessin.FOND, false, 0.0, 1.0)
	var c := CAISSE
	Solides.boite(_monde, Vector3(c.size.x, c.size.y, 0.02), fond, Vector3(0.0, 0.0, c.position.z - 0.011))
	Solides.boite(_monde, Vector3(c.size.x, 0.02, c.size.z), fond, Vector3(0.0, c.position.y - 0.011, 0.0))
	var traits := MeshInstance3D.new()
	traits.mesh = _quadrille([[Vector3.RIGHT * c.size.x, Vector3.UP * c.size.y], [Vector3.RIGHT * c.size.x, Vector3.BACK * c.size.z]], c.position)
	traits.material_override = Solides.lisse(Color(1.0, 1.0, 1.0, 0.09))
	_vue.add_child(traits)
	_feuille.mesh = _quadrille([[Vector3.RIGHT * c.size.x, Vector3.UP * c.size.y]], Vector3(c.position.x, c.position.y, 0.0))
	_feuille.material_override = Solides.lisse(Color(0.6, 0.85, 1.0, 0.16))
	_vue.add_child(_feuille)
	_axes.material_override = Solides.lisse(Color(Dessin.MOUVEMENT, 0.55))
	_vue.add_child(_axes)


func _quadrille(pans: Array, coin: Vector3) -> ImmediateMesh:
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_LINES)
	for pan: Array in pans:
		for sens in 2:
			var long: Vector3 = pan[sens]
			var large: Vector3 = pan[1 - sens]
			for i in roundi(large.length() / CARREAU_M) + 1:
				var p := coin + large.normalized() * minf(large.length(), i * CARREAU_M)
				m.surface_add_vertex(p)
				m.surface_add_vertex(p + long)
	m.surface_end()
	return m


func _process(_delta: float) -> void:
	visible = bleu.visible and bleu.en_volume
	if not visible or bleu.plan.version != bleu._version:
		return
	position = bleu.regard.cadre.position
	size = bleu.regard.cadre.size
	_camera.transform = bleu.regard.camera()
	_pieces.marques.clear()
	var montre: String = bleu.survol.get("id", "")
	if montre != "" and bleu.geste != MondeBleu.Geste.VUE:
		_pieces.marques[montre] = _survolee
	for id in bleu.choisis:
		_pieces.marques[id] = _choisie
	_pieces.suivre(bleu.plan, bleu.mecanisme)
	_calquer()
	_guider()


## Le modèle à suivre : en bleu pâle ce qui manque, en jaune la pièce suivante.
func _calquer() -> void:
	if bleu.calque == null:
		_calque_vu = null
		for p: Pieces3D in [_modele, _suite]:
			p.visible = false
		return
	if _calque_vu != bleu.calque:
		_calque_vu = bleu.calque
		_calque_sim = MondeBleu.Mecanisme.new(bleu.calque)
	var suivante: String = bleu.suite.get("piece", "")
	var faits := {}
	var reste := {}
	for id: String in bleu.calque.pieces:
		if bleu.calque_faits.has(id) or id == suivante:
			faits[id] = true
		if id != suivante:
			reste[id] = true
	for id: String in bleu.calque.liens:
		var lien: Dictionary = bleu.calque.liens[id]
		if bleu.calque_faits.has(lien.de) and (lien.vers == "" or bleu.calque_faits.has(lien.vers)):
			faits[id] = true
		reste[id] = true
	_modele.visible = true
	_modele.suivre(bleu.calque, _calque_sim, faits)
	_suite.visible = suivante != "" and bleu.geste != MondeBleu.Geste.RELIER
	_suite.suivre(bleu.calque, _calque_sim, reste)


## Pendant qu'on tient une pièce : la feuille à sa profondeur, et les axes prolongés où elle peut s'enfiler.
func _guider() -> void:
	var tient := bleu.geste in [MondeBleu.Geste.POSER, MondeBleu.Geste.DEPLACER] and bleu.plan.pieces.has(bleu.tenu.get("id", ""))
	_feuille.visible = tient
	_axes.visible = false
	if not tient:
		return
	var tenue: Dictionary = bleu.plan.pieces[bleu.tenu.id]
	_feuille.position.z = Pieces.profondeur_m(tenue)
	if not tenue.type in Pieces.TOURNANTES:
		return
	var lignes := ImmediateMesh.new()
	lignes.surface_begin(Mesh.PRIMITIVE_LINES)
	for id: String in bleu.plan.pieces:
		var piece: Dictionary = bleu.plan.pieces[id]
		if piece.type in Pieces.TOURNANTES:
			lignes.surface_add_vertex(Vector3(piece.x, piece.y, CAISSE.position.z))
			lignes.surface_add_vertex(Vector3(piece.x, piece.y, CAISSE.end.z))
	lignes.surface_end()
	_axes.mesh = lignes
	_axes.visible = true
