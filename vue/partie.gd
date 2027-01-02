extends Node3D
## Ce qu'on voit de la partie : ce qu'on tient, les machines, la courroie de la pompe, la lumière au
## large, et les jauges de matière quand on construit. Aucun texte, sauf la carte de fin.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Machine3D := preload("res://vue/machine_3d.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Mine := preload("res://monde/mine.gd")
const Bateau := preload("res://monde/bateau.gd")
const Formes := preload("res://monde/formes.gd")
const Archipel := preload("res://monde/archipel.gd")
const Synthese := preload("res://vue/synthese.gd")
const Personnage := preload("res://vue/personnage.gd")
const Forge := preload("res://monde/forge.gd")
const Herbes := preload("res://vue/herbes.gd")
const VueForge := preload("res://vue/forge.gd")
const VueCage := preload("res://vue/cage.gd")
const VueCables := preload("res://vue/cables.gd")
const VueCordes := preload("res://vue/cordes.gd")
const VueChariot := preload("res://vue/chariot.gd")

const LAMPE_M := 96.0
const DEHORS := Vector3(0.45, 0.25, 2.8)  # la caméra derrière le personnage, depuis ses yeux
const FIN_S := 14.0

@export var jeu: Jeu
@export var camera: Camera3D
@export var calque: Control

var _en_main: Node3D
var _tenu := ""
var _corps := Personnage.new()
var vue_dehors := false: set = _sortir  ## Mode dev : la caméra passe derrière le personnage.
var _camera_dehors := Camera3D.new()
var _fantome: MeshInstance3D
var _courroies: Array[MeshInstance3D] = []
var _halos: Array[MeshInstance3D] = []
var _colonne: MeshInstance3D
var _fin_s := 0.0
var _bruits := AudioStreamPlayer.new()
var _choc := Synthese.new()
var _refus_s := 0.0


func _ready() -> void:
	_en_main = Node3D.new()
	camera.add_child(_en_main)
	_en_main.position = Vector3(0.34, -0.33, -0.82)
	jeu.joueur.add_child(_corps)
	_corps.position.y = -jeu.pieds_m()
	_corps.ombre_seule(true)
	add_child(VueCables.new(jeu, camera))
	add_child(VueCordes.new(jeu, camera))
	jeu.aspect_change.connect(_habiller_joueur)
	_habiller_joueur()
	camera.add_child(_camera_dehors)
	_camera_dehors.position = DEHORS
	_fantome = Formes.boite(self, Vector3.ONE, Color(0.6, 0.85, 1.0, 0.35), Transform3D(), false)
	_fantome.material_override = _fantome.material_override.duplicate()
	_fantome.mesh = _fantome.mesh.duplicate()  # sa taille change, les autres boîtes gardent la leur
	for i in 2:
		_courroies.append(Formes.boite(self, Vector3(0.02, 0.05, 1.0), Color(0.3, 0.2, 0.12), Transform3D(), false))
	for i in 3:
		var halo := MeshInstance3D.new()
		var boule := SphereMesh.new()
		boule.radius = 1.0
		boule.height = 2.0
		boule.radial_segments = 16
		boule.rings = 8
		halo.mesh = boule
		halo.material_override = _lueur()
		add_child(halo)
		_halos.append(halo)
	_colonne = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 60.0
	tube.bottom_radius = 25.0
	tube.height = 4000.0
	tube.cap_top = false
	tube.cap_bottom = false
	_colonne.mesh = tube
	_colonne.material_override = _lueur()
	add_child(_colonne)
	# Le jeu est en pause tant que le menu est ouvert : rien de tout ça n'a encore sa place.
	for n: Node3D in [_fantome, _colonne] + _courroies + _halos:
		n.hide()
	calque.draw.connect(_dessiner)
	jeu.finie.connect(func() -> void: _fin_s = FIN_S)
	jeu.evenement.connect(_entendre)
	var g := AudioStreamGenerator.new()
	g.mix_rate = Synthese.FREQUENCE_HZ
	g.buffer_length = 0.1
	_bruits.stream = g
	add_child(_bruits)
	_bruits.play()


func _lueur() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


func _process(delta: float) -> void:
	_fin_s = maxf(0.0, _fin_s - delta)
	_refus_s = maxf(0.0, _refus_s - delta)
	calque.queue_redraw()
	_montrer_main()
	if vue_dehors:
		_camera_dehors.near = camera.near
		_camera_dehors.far = camera.far
		_camera_dehors.fov = camera.fov
		# Contre une paroi, elle se rapproche au lieu de passer à travers.
		var d := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_transform * (DEHORS * 1.15), 1, [jeu.joueur.get_rid()])
		var mur := get_world_3d().direct_space_state.intersect_ray(d)
		var part := 1.0 if mur.is_empty() else camera.global_position.distance_to(mur.position) / (DEHORS.length() * 1.15) - 0.1
		_camera_dehors.position = DEHORS * maxf(0.2, part)
	for m in jeu.machines:
		_habiller(m)
	if jeu.bateau and jeu.bateau.machine:
		_habiller(jeu.bateau.machine)
	_montrer_forge()
	_montrer_fantome()
	_montrer_courroie()
	_montrer_lumiere()
	var sortie: AudioStreamGeneratorPlayback = _bruits.get_stream_playback()
	if sortie and DisplayServer.get_name() != "headless":
		sortie.push_buffer(_choc.generer(sortie.get_frames_available()))


func _habiller(m: Machine) -> void:
	if not m.has_meta("habillee"):
		m.set_meta("habillee", true)
		m.add_child(Machine3D.new(m))
		if jeu.chariot_de(m):
			jeu.chariot_de(m).add_child(VueChariot.new(jeu.chariot_de(m)))


func _montrer_forge() -> void:
	var f: Forge = jeu.forge if is_instance_valid(jeu.forge) else null
	if f and not f.has_meta("habillee"):
		f.set_meta("habillee", true)
		f.add_child(VueForge.new(f))
		f.cage.add_child(VueCage.new(f.cage))
		var ici: Vector4 = jeu._ancres[f]
		Herbes.matiere().set_shader_parameter("forge", Vector3(ici.x, ici.y, 3.9))
	# À la forge, c'est la souris qui vise : pas de viseur au milieu ni d'objet en main.
	var ouverte := f != null and f.occupee()
	(get_node("../Viseur") as CanvasLayer).visible = not ouverte


func _entendre(nom: String) -> void:
	match nom:
		"coup", "pose": _choc.frapper(0.02)
		"prise": _choc.frapper(0.008)
		"chute", "construit", "lumiere": _choc.frapper(0.12)
		"refus": _refus_s = 0.4


func _montrer_main() -> void:
	var quoi: String = jeu.porte.get("quoi", "")
	if quoi == _tenu:
		return
	_tenu = quoi
	for n in _en_main.get_children():
		n.queue_free()
	if quoi:
		Formes.objet(_en_main, quoi)
		_en_main.add_child(Personnage.bras(jeu.personnage))


func _habiller_joueur() -> void:
	_corps.habiller(jeu.personnage)
	_tenu = "?"  # à refaire : la manche change aussi


func _sortir(oui: bool) -> void:
	vue_dehors = oui
	_corps.ombre_seule(not oui)
	_en_main.visible = not oui
	(_camera_dehors if oui else camera).make_current()


func _montrer_fantome() -> void:
	_fantome.visible = jeu.pose_en_cours
	if not jeu.pose_en_cours:
		return
	var plan := MachinePosee.alleger(jeu.plan_voulu())
	var cadre := Machine.cadre_de(plan)
	var profond := Machine.profondeur_de(plan)
	var taille := Vector3(cadre.size.x, cadre.size.y, profond.y - profond.x)
	(_fantome.mesh as BoxMesh).size = taille
	var place: Transform3D
	if jeu.pose_a_bord:
		place = jeu.bateau.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0), Bateau.PLACE_MACHINE)
	else:
		place = jeu.repere(jeu.pose_ici.x, jeu.pose_ici.y, jeu.pose_ici.z, jeu.pose_ici.w)
	_fantome.global_transform = place.translated_local(Vector3(0.0, 0.5 * taille.y, 0.5 * (profond.x + profond.y)))
	(_fantome.material_override as StandardMaterial3D).albedo_color = Color(0.6, 0.85, 1.0, 0.35) if jeu.peut_poser() else Color(1.0, 0.55, 0.2, 0.35)


func _montrer_courroie() -> void:
	var m := jeu.machine_de_la_pompe()
	for i in 2:
		_courroies[i].visible = m != null
		if m:
			var ecart := jeu.joueur.up_direction * (0.06 if i else -0.06)
			var a: Vector3 = m.global_transform * m.place_sortie() + ecart
			var b: Vector3 = jeu.mine.global_transform * Mine.POMPE + ecart
			if a.distance_to(b) > 0.01:
				_courroies[i].global_transform = Transform3D(Basis.looking_at((b - a).normalized(), jeu.joueur.up_direction).scaled_local(Vector3(1.0, 1.0, a.distance_to(b))), 0.5 * (a + b))


## Trois boules de plus en plus larges et pâles. Allumée, elle est bien plus forte,
## et une colonne de lumière répond depuis la deuxième île.
func _montrer_lumiere() -> void:
	var p := jeu.archipel().phare
	var lampe := jeu.point(p.x, p.y, LAMPE_M)
	var fort := jeu.lumiere_allumee
	var bat := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.0015)
	for i in 3:
		_halos[i].show()
		_halos[i].global_position = lampe
		_halos[i].scale = Vector3.ONE * [5.0, 11.0, 24.0][i] * (1.6 if fort else 1.0)
		var couleur := Color(1.0, 0.9, 0.6) if fort else Color(1.0, 0.3, 0.75)
		couleur.a = [1.0, 0.45, 0.2][i] * (1.0 if fort else bat)
		_halos[i].material_override.albedo_color = couleur
	_colonne.visible = fort
	if fort:
		var ile := jeu.archipel().ile2
		_colonne.global_transform = jeu.repere(ile.x, ile.y, 2200.0)
		_colonne.material_override.albedo_color = Color(1.0, 0.3, 0.75, 0.45)


# --- Jauges ---

func _dessiner() -> void:
	var taille := calque.size
	if _refus_s > 0.0:
		calque.draw_arc(0.5 * taille, 14.0, 0.0, TAU, 24, Color(1.0, 0.55, 0.2), 3.0)
	var cout := {}
	var stock := {}
	if jeu.pose_en_cours:
		cout = MachinePosee.cout_kg(jeu.plan_voulu())
		stock = jeu.depot_payeur().get("stock", {})
	elif jeu.en_cours and not jeu.bateau and jeu.role_vise() == "cale":
		cout = Bateau.COUT
		stock = jeu.depots[0].stock
	var x := 0.5 * taille.x - 30.0 * cout.size()
	for quoi: String in cout:
		var part := clampf(stock.get(quoi, 0.0) / maxf(0.01, cout[quoi]), 0.0, 1.0)
		var r := Rect2(x + 10.0, taille.y - 130.0, 40.0, 100.0)
		calque.draw_rect(r, Color(0.0, 0.0, 0.0, 0.45))
		calque.draw_rect(Rect2(r.position + Vector2(0.0, r.size.y * (1.0 - part)), Vector2(r.size.x, r.size.y * part)), Formes.COULEURS[quoi])
		calque.draw_rect(r, Color.WHITE if part >= 1.0 else Color(1.0, 0.55, 0.2), false, 2.0)
		# Une marque par objet à apporter.
		var nb := ceili(cout[quoi] / Jeu.UNITE_KG[quoi])
		for i in range(1, nb):
			var y := r.end.y - r.size.y * i / nb
			calque.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.0, 0.0, 0.0, 0.5), 1.0)
		x += 60.0
	if jeu.pas_par_image > 1:
		for i in 2:
			var p := Vector2(taille.x - 60.0 + 18.0 * i, 30.0)
			calque.draw_colored_polygon(PackedVector2Array([p, p + Vector2(16.0, 10.0), p + Vector2(0.0, 20.0)]), Color.WHITE)
	if _fin_s > 0.0:
		var a := clampf(minf(_fin_s, FIN_S - _fin_s), 0.0, 1.0)
		calque.draw_rect(Rect2(Vector2.ZERO, taille), Color(0.0, 0.0, 0.0, 0.55 * a))
		var police := ThemeDB.fallback_font
		calque.draw_string(police, Vector2(0.0, 0.48 * taille.y), "FIN", HORIZONTAL_ALIGNMENT_CENTER, taille.x, 90, Color(1.0, 0.95, 0.8, a))
		var s := int(jeu.duree_s)
		calque.draw_string(police, Vector2(0.0, 0.6 * taille.y), "%d h %02d min" % [s / 3600, s / 60 % 60], HORIZONTAL_ALIGNMENT_CENTER, taille.x, 32, Color(1.0, 1.0, 1.0, a))
