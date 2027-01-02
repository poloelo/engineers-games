extends CanvasLayer
## Le panneau de dev, avec F1. Sans le mode dev (monde/mode_dev.gd), il ne répond à rien.
## Il ne met pas le jeu en pause : un clic dans le monde rend la souris au jeu, F1 la reprend.
## F2 : une capture, avec à côté un fichier qui dit où et dans quel monde.

const Jeu := preload("res://monde/jeu.gd")
const Decor := preload("res://monde/decor.gd")
const ModeDev := preload("res://monde/mode_dev.gd")
const Outils := preload("res://monde/outils_dev.gd")
const Planete := preload("res://vue/planete.gd")
const Partie := preload("res://vue/partie.gd")
const Menu := preload("res://vue/menu.gd")
const Habillage := preload("res://vue/habillage.gd")
const ReglagesMonde := preload("res://vue/reglages_monde.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")

const CAPTURES := "user://captures/"
const LARGE := 372.0
const CARTE := 200  # points de côté
const PORTEES_KM := [4, 12, 30]
const IMAGES_CALMES := 12  # sans rien à calculer, avant de dire que tout est chargé
const ACCROC_S := 0.05
const FENETRE_S := 3.0

@export var jeu: Jeu
@export var planete: Planete
@export var decor: Decor
@export var partie: Partie
@export var menu: Menu
@export var bleu: MondeBleu

var outils: Outils
var heure := NAN  ## Heure du soleil là où l'on est. NAN : celle du jeu.

var _racine := Control.new()
var _panneau := PanelContainer.new()
var _mesures := Label.new()  ## Le bandeau qui reste à l'écran.
var _onglets: Dictionary[String, Control] = {}
var _boutons_onglet: Dictionary[String, Button] = {}
var _en_vol := CheckButton.new()
var _vol := CheckButton.new()
var _vitesse: HSlider
var _vitesse_texte: Label
var _monde := ReglagesMonde.new()
var _curseur_heure: HSlider
var _heure_texte: Label
var _biomes: Array[Button] = []
var _lieux := HFlowContainer.new()
var _recolte := HFlowContainer.new()
var _detail := Label.new()
var _message := Label.new()
var _message_s := 0.0
var _champ_coller := LineEdit.new()

var _carte := TextureRect.new()
var _point := Control.new()
var _portee_km := 4
var _carte_de: Object  ## Le relief déjà dessiné.
var _carte_portee := 0
var _lignes: Array = []
var _tache_carte := -1

var _soleil := {}  ## Ce que valaient la lumière et la brume avant qu'on règle l'heure.
var _debut_ms := 0
var _charge_ms := -1
var _calmes := 0
var _relief_vu: Object
var _images: Array[float] = []
var _accrocs := 0
var _image_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	outils = Outils.new(jeu)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	Habillage.ajuster(self, _racine)
	_mesures.position = Vector2(14.0, 10.0)
	_mesures.add_theme_font_size_override("font_size", 15)
	_mesures.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_mesures.add_theme_constant_override("outline_size", 5)
	_mesures.hide()
	_racine.add_child(_mesures)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 60)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.add_theme_stylebox_override("normal", Habillage.panneau(10.0))
	_message.hide()
	_racine.add_child(_message)
	_construire()
	_panneau.hide()
	chronometrer()
	menu.partie_dev.connect(_tout_donner)


func _exit_tree() -> void:
	if _tache_carte >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_tache_carte)


# --- Construire ---

func _construire() -> void:
	_panneau.add_theme_stylebox_override("panel", Habillage.panneau(14.0))
	_panneau.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panneau.offset_left = -LARGE - 44.0
	_panneau.offset_top = 14.0
	_panneau.offset_right = -14.0
	_panneau.offset_bottom = -14.0
	_racine.add_child(_panneau)
	var tout := VBoxContainer.new()
	_panneau.add_child(tout)
	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 4)
	tout.add_child(barre)
	for nom: String in ["Aller", "Monde", "Moi", "Mesures"]:
		var b := _petit_bouton(nom, _montrer_onglet.bind(nom))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_boutons_onglet[nom] = b
		barre.add_child(b)
		var defile := ScrollContainer.new()
		defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		defile.add_child(c)
		tout.add_child(defile)
		_onglets[nom] = defile
	_onglet_aller(_onglets.Aller.get_child(0))
	_onglet_monde(_onglets.Monde.get_child(0))
	_onglet_moi(_onglets.Moi.get_child(0))
	_onglet_mesures(_onglets.Mesures.get_child(0))
	_montrer_onglet("Aller")


## Sans focus : Espace et les flèches restent au jeu.
func _petit_bouton(texte: String, quoi: Callable) -> Button:
	var b := Habillage.bouton(texte, quoi, 34.0)
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _rangee(c: Control, boutons: Array) -> HFlowContainer:
	var h := HFlowContainer.new()
	_garnir(h, boutons)
	c.add_child(h)
	return h


func _garnir(h: HFlowContainer, boutons: Array) -> void:
	h.add_theme_constant_override("h_separation", 6)
	h.add_theme_constant_override("v_separation", 6)
	for b: Array in boutons:
		h.add_child(_petit_bouton(b[0], b[1]))


func _montrer_onglet(nom: String) -> void:
	for n in _onglets:
		_onglets[n].visible = n == nom
		_boutons_onglet[n].set_pressed_no_signal(n == nom)


func _onglet_aller(c: VBoxContainer) -> void:
	_carte.custom_minimum_size = Vector2(LARGE, LARGE)
	_carte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_carte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_carte.mouse_filter = Control.MOUSE_FILTER_STOP
	_carte.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_carte.gui_input.connect(_cliquer_carte)
	_point.set_anchors_preset(Control.PRESET_FULL_RECT)
	_point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_point.draw.connect(_dessiner_point)
	_carte.add_child(_point)
	c.add_child(_carte)
	var portees := []
	for km: int in PORTEES_KM:
		portees.append(["%d km" % km, func() -> void: _portee_km = km])
	var h := _rangee(c, portees)
	_en_vol.text = "Arriver en vol"
	_en_vol.focus_mode = Control.FOCUS_NONE
	h.add_child(_en_vol)
	c.add_child(Habillage.petit("Biomes (encore : le suivant)"))
	var noms: Array = Outils.MILIEUX + [Outils.PRAIRIE]
	var boutons := []
	for i in noms.size():
		boutons.append([noms[i], func() -> void:
			if outils.aller_milieu(i, _en_vol.button_pressed):
				_arriver()
			else:
				dire("Plus de %s à moins de %.0f km" % [noms[i].to_lower(), Outils.CHERCHE_MAX_M / 1000.0])])
	_rangee(c, boutons)
	c.add_child(Habillage.petit("Autres planètes (encore : un autre endroit)"))
	var planetes := []
	for i in Outils.PLANETES.size():
		planetes.append([Outils.PLANETES[i], func() -> void:
			if outils.aller_planete(i + 1, _en_vol.button_pressed, planete.soleil.global_basis.z.normalized()):
				_arriver()])
	_rangee(c, planetes)
	c.add_child(Habillage.petit("Lieux"))
	c.add_child(_lieux)
	_rangee(c, [["Revenir où j'étais", func() -> void:
		if outils.revenir():
			_arriver()]])


func _onglet_monde(c: VBoxContainer) -> void:
	c.add_child(Habillage.petit("La partie en cours est gardée. L'essai est à part."))
	c.add_child(_monde)
	_rangee(c, [["Refaire ce monde, ici", func() -> void: _refaire()], ["Un autre au hasard", func() -> void:
		_monde.tirer()
		_refaire()]])
	c.add_child(HSeparator.new())
	_heure_texte = Habillage.petit("")
	c.add_child(_heure_texte)
	_curseur_heure = Habillage.curseur(0.0, 24.0, 12.0, 0.1)
	_curseur_heure.focus_mode = Control.FOCUS_NONE
	_curseur_heure.value_changed.connect(func(h: float) -> void: regler_heure(h))
	c.add_child(_curseur_heure)
	_rangee(c, [["Heure du jeu", func() -> void: regler_heure(NAN)]])
	c.add_child(Habillage.petit("Vitesse du temps"))
	_rangee(c, [["Arrêt", _regler_temps.bind(0.0)], ["x 0,25", _regler_temps.bind(0.25)], ["x 1", _regler_temps.bind(1.0)], ["x 4", _regler_temps.bind(4.0)]])


func _onglet_moi(c: VBoxContainer) -> void:
	_vol.text = "Voler (F4)"
	_vol.focus_mode = Control.FOCUS_NONE
	_vol.toggled.connect(func(oui: bool) -> void: jeu.joueur.voler(oui))
	c.add_child(_vol)
	_vitesse_texte = Habillage.petit("")
	c.add_child(_vitesse_texte)
	var b: Vector2 = jeu.joueur.VOL_FACTEUR
	_vitesse = Habillage.curseur(log(b.x), log(b.y), 0.0, 0.01)
	_vitesse.focus_mode = Control.FOCUS_NONE
	_vitesse.value_changed.connect(func(v: float) -> void: jeu.joueur.regler_vol(exp(v)))
	c.add_child(_vitesse)
	var dehors := CheckButton.new()
	dehors.text = "Voir mon personnage"
	dehors.focus_mode = Control.FOCUS_NONE
	dehors.toggled.connect(func(oui: bool) -> void: partie.vue_dehors = oui)
	c.add_child(dehors)
	c.add_child(Habillage.petit("En main"))
	var objets := []
	for quoi: String in jeu.UNITE_KG.keys() + ["seau"]:
		objets.append([quoi.capitalize(), func() -> void: outils.donner(quoi)])
	_rangee(c, objets)
	c.add_child(Habillage.petit("Dans la partie"))
	_rangee(c, [["Remplir le dépôt", outils.remplir_depots], ["Vider la mine", outils.vider_mine], ["Bateau à l'eau", outils.donner_bateau]])
	c.add_child(_recolte)
	c.add_child(Habillage.petit("Une machine devant moi, déjà chaude"))
	_rangee(c, outils.MACHINES.keys().map(func(nom: String) -> Array: return [nom, func() -> void: outils.poser_machine(nom)]))


func _onglet_mesures(c: VBoxContainer) -> void:
	_detail.add_theme_font_size_override("font_size", 16)
	c.add_child(_detail)
	var garder := CheckButton.new()
	garder.text = "Garder à l'écran"
	garder.focus_mode = Control.FOCUS_NONE
	garder.toggled.connect(func(oui: bool) -> void: _mesures.visible = oui)
	c.add_child(garder)
	_rangee(c, [["Remettre à zéro", chronometrer], ["Valeurs (F3)", func() -> void:
		var e := InputEventKey.new()
		e.keycode = KEY_F3
		e.physical_keycode = KEY_F3
		e.pressed = true
		Input.parse_input_event(e)]])
	c.add_child(HSeparator.new())
	c.add_child(Habillage.petit("Signaler un défaut"))
	_rangee(c, [["Copier cet endroit", copier], ["Capture (F2)", capturer], ["Ouvrir les captures", func() -> void:
		DirAccess.make_dir_recursive_absolute(CAPTURES)
		OS.shell_open(ProjectSettings.globalize_path(CAPTURES))]])
	_champ_coller.placeholder_text = "Coller un endroit, puis Entrée"
	_champ_coller.text_submitted.connect(func(t: String) -> void: coller(t))
	c.add_child(_champ_coller)


# --- Ouvrir ---

func _unhandled_key_input(event: InputEvent) -> void:
	if not ModeDev.actif or not event.pressed or event.echo or menu.visible or not jeu.en_cours:
		return
	match event.physical_keycode:
		KEY_F1:
			if bleu.visible:
				return
			if _panneau.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
				fermer()
			else:
				ouvrir()
			get_viewport().set_input_as_handled()
		KEY_F2:
			capturer()
			get_viewport().set_input_as_handled()


func ouvrir() -> void:
	if not _panneau.visible:
		_monde.montrer(jeu.planete.relief.reglages)
		_lister_lieux()
	_panneau.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func fermer() -> void:
	_panneau.hide()
	_rendre_le_clavier()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _rendre_le_clavier() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f and _panneau.is_ancestor_of(f):
		f.release_focus()


func _lister_lieux() -> void:
	for n in _lieux.get_children():
		n.queue_free()
	var boutons := []
	var lieux := outils.lieux()
	for nom: String in lieux:
		var nb: int = lieux[nom].size()
		boutons.append([nom if nb < 2 else "%s (%d)" % [nom, nb], func() -> void:
			outils.aller_lieu(nom, _en_vol.button_pressed)
			_arriver()])
	_garnir(_lieux, boutons)


func dire(texte: String) -> void:
	_message.text = texte
	_message.show()
	_message_s = 2.5


# --- À chaque image ---

func _process(delta: float) -> void:
	# Une partie sans mode dev : tout redevient comme pour un joueur.
	if not ModeDev.actif:
		if visible:
			_tout_rendre()
		return
	visible = not menu.visible and not bleu.visible
	if menu.visible:
		_image_us = Time.get_ticks_usec()
	_message_s -= delta
	_message.visible = _message_s > 0.0
	if not visible:
		return
	_compter()
	if is_finite(heure):
		_placer_soleil()
	# On tape dans une case : les touches ne font pas marcher le personnage.
	var ecrit := get_viewport().gui_get_focus_owner() is LineEdit
	if ecrit and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rendre_le_clavier()
		ecrit = false
	jeu.joueur.set_physics_process(not ecrit)
	if _mesures.visible:
		_mesures.text = _resume()
	if not _panneau.visible:
		return
	_suivre_carte()
	_vol.set_pressed_no_signal(jeu.joueur.en_vol)
	_vitesse.set_value_no_signal(log(jeu.joueur.vol_facteur))
	_vitesse_texte.text = "Vitesse de vol x %.1f (Page haut, Page bas)" % jeu.joueur.vol_facteur
	_heure_texte.text = "Soleil : %s" % ("%d h %02d" % [int(heure), int(fmod(heure, 1.0) * 60.0)] if is_finite(heure) else "celui du jeu")
	_detail.text = _resume()
	_suivre_recolte()


## Une partie en dev commence : les outils en main, la réserve pleine, et le panneau ouvert sur les machines.
func _tout_donner() -> void:
	get_parent().get_node("Recolte").donner_outils()
	outils.remplir_depots()
	_montrer_onglet("Moi")
	ouvrir()


func _tout_rendre() -> void:
	_panneau.hide()
	_mesures.hide()
	_message.hide()
	_message_s = 0.0
	_rendre_le_clavier()
	visible = false
	regler_heure(NAN)
	_regler_temps(1.0)
	partie.vue_dehors = false
	jeu.joueur.set_physics_process(true)
	if jeu.joueur.en_vol:
		jeu.joueur.voler(false)


## Le nœud de la récolte, s'il existe : ses outils et de quoi en poser devant soi.
func _suivre_recolte() -> void:
	var r := get_parent().get_node_or_null("Recolte")
	if not r or _recolte.get_child_count() > 0:
		return
	var devant := func() -> Vector2:
		var p := jeu.reperer(jeu.joueur.global_position - jeu.joueur.global_basis.z * 4.0)
		return Vector2(p.x, p.y)
	var boutons := []
	if r.has_method("donner_outils"):
		boutons.append(["Hache et pioche", func() -> void: r.call("donner_outils")])
	if r.has_method("poser_bloc"):
		boutons.append(["Filon devant moi", func() -> void: r.call("poser_bloc", devant.call().x, devant.call().y, "cuivre")])
	if r.has_method("poser_arbre"):
		boutons.append(["Arbre devant moi", func() -> void: r.call("poser_arbre", devant.call().x, devant.call().y)])
	_garnir(_recolte, boutons)


# --- Carte ---

func _suivre_carte() -> void:
	if _tache_carte >= 0:
		if WorkerThreadPool.is_group_task_completed(_tache_carte):
			WorkerThreadPool.wait_for_group_task_completion(_tache_carte)
			_tache_carte = -1
			var octets := PackedByteArray()
			for l: PackedByteArray in _lignes:
				octets.append_array(l)
			_carte.texture = ImageTexture.create_from_image(Image.create_from_data(CARTE, CARTE, false, Image.FORMAT_RGB8, octets))
	elif _onglets.Aller.visible and (_carte_de != jeu.planete.relief or _carte_portee != _portee_km):
		_carte_de = jeu.planete.relief
		_carte_portee = _portee_km
		_lignes.resize(CARTE)
		var relief := jeu.planete.relief
		var lignes := _lignes
		var demi_m := 1000.0 * _portee_km
		_tache_carte = WorkerThreadPool.add_group_task(func(i: int) -> void:
			lignes[i] = Outils.peindre_carte(relief, Vector2.ZERO, demi_m, CARTE, i), CARTE, -1, false)
	_point.queue_redraw()


func _dessiner_point() -> void:
	var e := outils.ou_suis_je()
	var t := _point.size
	var p := 0.5 * t + Vector2(e.est, -e.nord) / (1000.0 * _carte_portee) * 0.5 * t.x
	if e.has("astre") or not p.is_finite() or not Rect2(Vector2.ZERO, t).has_point(p):
		return
	var sens := Vector2(-sin(e.cap), -cos(e.cap))
	var fleche := PackedVector2Array([p + sens * 11.0, p + sens.rotated(2.5) * 9.0, p - sens * 3.0, p + sens.rotated(-2.5) * 9.0])
	_point.draw_colored_polygon(fleche, Habillage.CHAUD)
	fleche.append(fleche[0])
	_point.draw_polyline(fleche, Color(0.0, 0.0, 0.0, 0.8), 1.5, true)


func _cliquer_carte(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position / _carte.size - Vector2(0.5, 0.5)) * 2000.0 * _carte_portee
		outils.aller(Vector2(p.x, -p.y), _en_vol.button_pressed)
		_arriver()


# --- Monde et soleil ---

func _refaire() -> void:
	outils.refaire(_monde.lire())
	_lister_lieux()
	_arriver()


func _regler_temps(facteur: float) -> void:
	Engine.time_scale = facteur
	# Autant de pas de plus : chaque pas garde sa durée, la simulation reste juste.
	Engine.physics_ticks_per_second = roundi(60.0 * maxf(1.0, facteur))


## Tourne le soleil autour de l'axe de la planète, comme si l'heure passait.
func regler_heure(h: float) -> void:
	if _soleil.is_empty():
		if is_nan(h):
			return
		_soleil = {"base": planete.soleil.global_basis, "force": planete.soleil.light_energy, "couleur": planete.soleil.light_color}
	heure = h
	if is_finite(h):
		_placer_soleil()
		return
	planete.soleil.global_basis = _soleil.base
	planete.soleil.light_energy = _soleil.force
	planete.soleil.light_color = _soleil.couleur
	_soleil.clear()


func _placer_soleil() -> void:
	var haut := jeu.planete.haut_en(planete.camera.global_position)
	var base: Basis = _soleil.base
	# À midi, le soleil est du même côté de l'axe que nous. Le matin il est à l'est, vers +X au départ.
	var voulu := atan2(haut.x, haut.z) + (12.0 - heure) * PI / 12.0
	planete.soleil.global_basis = Basis(Vector3.UP, voulu - atan2(base.z.x, base.z.z)) * base
	var monte := planete.soleil.global_basis.z.normalized().dot(haut)
	var jour := smoothstep(-0.18, 0.22, monte)
	var e := planete.ambiance.environment
	planete.soleil.light_energy = _soleil.force * smoothstep(-0.06, 0.08, monte)
	planete.soleil.light_color = (_soleil.couleur as Color).lerp(Color(1.0, 0.58, 0.32), 1.0 - smoothstep(0.02, 0.35, monte))
	# L'air de la planète où l'on est, comme dans vue/ciel.gd, qui le remet à chaque image.
	var f := jeu.planete.astres[jeu.planete.ici]
	e.ambient_light_energy = f.ambiance_force * lerpf(0.16, 1.0, jour)
	e.fog_light_color = f.horizon.lerp(f.zenith, 0.1) * lerpf(0.08, 1.0, jour)


# --- Mesures ---

func _arriver() -> void:
	chronometrer()


## Recommence à compter : le temps de chargement part de maintenant.
func chronometrer() -> void:
	_debut_ms = Time.get_ticks_msec()
	_charge_ms = -1
	_calmes = 0
	_images.clear()
	_accrocs = 0
	_image_us = Time.get_ticks_usec()
	_relief_vu = jeu.planete.relief


func _mesurer_monde() -> bool:
	return _relief_vu != jeu.planete.relief


func _compter() -> void:
	if _mesurer_monde():
		chronometrer()
	# L'horloge, pas la durée donnée par le moteur : il la plafonne quand l'image a du retard.
	var vrai_s := (Time.get_ticks_usec() - _image_us) * 1e-6
	_image_us = Time.get_ticks_usec()
	_images.append(vrai_s)
	var total := 0.0
	for d in _images:
		total += d
	while total > FENETRE_S and _images.size() > 1:
		total -= _images.pop_front()
	_accrocs += int(vrai_s > ACCROC_S)
	_calmes = _calmes + 1 if planete.nb_en_calcul() == 0 and not decor.occupe() else 0
	if _charge_ms < 0 and _calmes >= IMAGES_CALMES:
		_charge_ms = Time.get_ticks_msec() - _debut_ms


func _resume() -> String:
	var e := outils.ou_suis_je()
	var d := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	return "\n".join([
		"%.0f images/s, la pire %.0f ms" % [Engine.get_frames_per_second(), 1000.0 * (_images.max() if _images else 0.0)],
		"Accrocs de plus de 50 ms : %d" % _accrocs,
		"Chargement : %s" % ("%.1f s" % (_charge_ms / 1000.0) if _charge_ms >= 0 else "en cours, %.1f s" % ((Time.get_ticks_msec() - _debut_ms) / 1000.0)),
		"%.2f M triangles, %d dessins" % [d / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)],
		"Mémoire : %.0f Mo, vidéo %.0f Mo" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6],
		"Graine %d, %s" % [jeu.planete.relief.reglages.graine, biome_ici()],
		"est %.0f, nord %.0f, altitude %.0f m" % [e.est, e.nord, e.alt] if not e.has("astre") else "%.0f m au-dessus du sol" % e.haut,
	])


func biome_ici() -> String:
	var e := outils.ou_suis_je()
	if e.has("astre"):
		return "planète : %s" % Outils.PLANETES[e.astre - 1].to_lower()
	if not is_finite(e.est):
		return "loin"
	var mieux := ""
	var part := 0.3
	for i in Outils.MILIEUX.size() + 1:
		var p := outils.part_de(i, Vector2(e.est, e.nord))
		if p > part:
			part = p
			mieux = (Outils.MILIEUX + [Outils.PRAIRIE])[i].to_lower()
	return mieux if mieux else "mer ou bord"


# --- Signaler ---

func _rapport() -> String:
	var plus := {"images_s": roundi(Engine.get_frames_per_second()), "pire_ms": roundi(1000.0 * (_images.max() if _images else 0.0)),
			"accrocs": _accrocs, "carte": RenderingServer.get_video_adapter_name(), "version": _version()}
	if _charge_ms >= 0:
		plus.chargement_s = snappedf(_charge_ms / 1000.0, 0.1)
	if is_finite(heure):
		plus.heure = snappedf(heure, 0.1)
	return outils.copier_endroit(plus)


## La branche et le début du numéro de version, pour savoir quel code a le défaut.
static func _version() -> String:
	var tete := FileAccess.get_file_as_string("res://.git/HEAD").strip_edges() if FileAccess.file_exists("res://.git/HEAD") else ""
	if not tete.begins_with("ref: "):
		return tete.left(7)
	var ref := tete.trim_prefix("ref: ")
	var numero := FileAccess.get_file_as_string("res://.git/" + ref) if FileAccess.file_exists("res://.git/" + ref) else ""
	return (ref.get_file() + " " + numero.left(7)).strip_edges()


func copier() -> void:
	DisplayServer.clipboard_set(_rapport())
	dire("Endroit copié : colle-le dans le chat, ou ici plus tard")


func coller(texte: String) -> bool:
	_champ_coller.clear()
	_champ_coller.release_focus()
	var e := outils.coller_endroit(texte)
	if e.is_empty():
		dire("Je ne reconnais pas cet endroit")
		return false
	if e.get("heure") is float:
		_curseur_heure.set_value_no_signal(e.heure)
		regler_heure(e.heure)
	_monde.montrer(jeu.planete.relief.reglages)
	_lister_lieux()
	_arriver()
	return true


## L'image sans le panneau, et le même nom en .txt pour y revenir.
func capturer() -> void:
	hide()
	set_process(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	set_process(true)
	show()
	DirAccess.make_dir_recursive_absolute(CAPTURES)
	var nom := CAPTURES + Time.get_datetime_string_from_system().replace(":", "-")
	image.save_png(nom + ".png")
	var f := FileAccess.open(nom + ".txt", FileAccess.WRITE)
	f.store_string(_rapport())
	f.close()
	dire("Capture gardée : %s.png" % nom.get_file())
