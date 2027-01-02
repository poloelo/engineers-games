extends CanvasLayer
## L'écran de la cage : la pièce vue par le bout, en coupe, entre ses quatre marteaux, sur papier bleu.
## À droite, la même pièce vue de côté et ce qu'elle vaudra : chaque coup s'y lit tout de suite.
##
## Tout vient de sim/ : places des marteaux, recul, épaisseurs, couleurs. Seule l'épaisseur est grossie,
## comme sur un plan. Étincelles et secousses suivent l'énergie que le cuivre a prise.

const Poste := preload("res://monde/cage.gd")
const Cage := preload("res://sim/cage.gd")
const Ebauche := preload("res://sim/ebauche.gd")
const PieceForgee := preload("res://sim/piece_forgee.gd")
const Cuivre := preload("res://sim/cuivre.gd")
const Dessin := preload("res://vue/dessin.gd")
const Habillage := preload("res://vue/habillage.gd")
const Nommer := preload("res://vue/nommer.gd")
const Sons := preload("res://vue/sons_forge.gd")

const GROSSI := 7.0  # l'épaisseur, pour qu'on la voie
const PX_PAR_M := 1300.0
const RAYON_MAX_PX := 150.0
const COURSE := 0.7  # la course des marteaux, raccourcie pour tenir dans la page
const COTE_PX := 400.0  # le panneau de droite
const HAUT_PX := 120.0
const BAS_PX := 96.0
const TETE_PX := 38.0
const CYLINDRE_PX := 64.0
const ENERGIE_J := 280.0  # un coup lancé de tout en haut
const FLECHES := ["↑", "→", "↓", "←"]

## Les mêmes paliers que la plaque de la forge : [kelvins, couleur].
const ROUGES := [[740.0, Color(0.62, 0.36, 0.25)], [860.0, Color(0.50, 0.10, 0.06)], [960.0, Color(0.78, 0.13, 0.05)], [1060.0, Color(0.95, 0.30, 0.06)],
	[1170.0, Color(1.0, 0.52, 0.12)], [1275.0, Color(1.0, 0.80, 0.34)], [1345.0, Color(1.0, 0.97, 0.80)]]

## Des formes qui ont toutes la masse de l'anneau brut : rayon et longueur, l'épaisseur s'en déduit.
const MODELES := [["Forme libre"], ["Marmite large", 0.14, 0.32], ["Tube long", 0.08, 0.50], ["Petite et épaisse", 0.09, 0.24]]

const ETAPES := [["Chauffer", "le cuivre devient mou"], ["Frapper", "il s'amincit et s'étale"], ["Durcir à froid", "il tient plus de pression"]]
const MESURES := [["Tient la pression", "épais, ou durci à froid"], ["Chauffe vite", "étroit et mince"], ["Contient", "large et long"]]

var poste: Poste
var modele := 0
var boutons := {}

var _dessin := Control.new()
var _marteaux: Array[Button] = []
var _eclats: Array[Dictionary] = []
var _secousse := 0.0
var _flash := [0.0, 0.0, 0.0, 0.0]
var _avant := PackedFloat64Array([0.0, 0.0, 0.0])
var _mesures := PackedFloat64Array([0.0, 0.0, 0.0])
var _depuis_s := 9.0
var _fendu_s := 0.0
var _coule_kg := 0.0
var _px := PX_PAR_M
var _t := 0.0
var _halo := GradientTexture2D.new()
var _hasard := RandomNumberGenerator.new()
var _voix: Array[AudioStreamPlayer] = []
var _souffle := AudioStreamPlayer.new()
var _tache := -1


func _init(de: Poste) -> void:
	poste = de


func _ready() -> void:
	layer = 1
	visible = false
	_dessin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dessin)
	Habillage.ajuster(self, _dessin)
	_dessin.draw.connect(_dessiner)
	_dessin.resized.connect(_placer)
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.offsets = [0.0, 0.42, 0.62, 1.0]
	_halo.gradient.colors = [Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)]
	_batir()
	add_child(Nommer.new(poste))
	for i in 8:
		_voix.append(AudioStreamPlayer.new())
		add_child(_voix[-1])
	add_child(_souffle)
	_tache = WorkerThreadPool.add_task(Sons.preparer)
	poste.entree.connect(_ouvrir)
	poste.sortie.connect(_fermer)
	poste.coup.connect(_coup)
	poste.lance.connect(func(_m: int) -> void: _jouer("piston", -16.0, _hasard.randf_range(0.95, 1.05)))
	poste.refondue.connect(_oublier)
	_placer()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


func _ouvrir() -> void:
	show()
	get_viewport().disable_3d = true
	get_viewport().msaa_2d = Viewport.MSAA_4X
	_oublier()


func _fermer() -> void:
	hide()
	_souffle.stop()
	get_viewport().disable_3d = false
	get_viewport().msaa_2d = Viewport.MSAA_DISABLED


func _oublier() -> void:
	_mesurer()
	_avant = _mesures.duplicate()
	_coule_kg = 0.0
	_fendu_s = 0.0
	_eclats.clear()


# --- Boutons ---

func _batir() -> void:
	for i in 4:
		var b := Button.new()
		b.text = "%s %s" % [FLECHES[i], _lettre([KEY_W, KEY_D, KEY_S, KEY_A][i])]
		b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				poste.frapper(i)
				if e.button_index == MOUSE_BUTTON_RIGHT:
					poste.frapper((i + 2) % 4))
		b.add_theme_font_size_override("font_size", 18)
		_ajouter(b)
		_marteaux.append(b)
	boutons.feu = _tenu("Feu   Espace", func(oui: bool) -> void: poste.feu = oui)
	boutons.eau = _tenu("Eau   F", func(oui: bool) -> void: poste.eau = oui)
	boutons.gauche = _tenu("↺  %s" % _lettre(KEY_Q), func(oui: bool) -> void: poste.tourne = 1.0 if oui else 0.0)
	boutons.droite = _tenu("↻  %s" % _lettre(KEY_E), func(oui: bool) -> void: poste.tourne = -1.0 if oui else 0.0)
	boutons.haut_bas = _simple("↑↓ ensemble", func() -> void: _paire(0))
	boutons.cotes = _simple("→← ensemble", func() -> void: _paire(1))
	boutons.sens = _simple("", func() -> void: poste.cage.large = not poste.cage.large)
	boutons.modele = _simple("", func() -> void: modele = (modele + 1) % MODELES.size())
	boutons.refondre = _simple("Refondre   R", func() -> void: poste.refondre())
	boutons.terminer = _simple("Terminer   Entrée", func() -> void: poste.terminer())
	boutons.sortir = _simple("Sortir", func() -> void: poste.sortir())


func _lettre(touche: Key) -> String:
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(touche)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(touche))


func _ajouter(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE  # Espace et les flèches sont à la cage
	_dessin.add_child(b)


func _simple(texte: String, quoi: Callable) -> Button:
	var b := Habillage.bouton(texte, quoi)
	_ajouter(b)
	return b


func _tenu(texte: String, quoi: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.button_down.connect(quoi.bind(true))
	b.button_up.connect(quoi.bind(false))
	_ajouter(b)
	return b


func _paire(i: int) -> void:
	poste.frapper(i)
	poste.frapper(i + 2)


func _milieu() -> Vector2:
	return Vector2(0.5 * (_dessin.size.x - COTE_PX), HAUT_PX + 0.5 * (_dessin.size.y - HAUT_PX - BAS_PX))


func _placer() -> void:
	var m := _milieu()
	var demi := 0.5 * (_dessin.size.y - HAUT_PX - BAS_PX)
	for i in _marteaux.size():
		var b := _marteaux[i]
		b.size = Vector2(58.0, 44.0)
		b.position = m + _vers(i) * (demi - 0.5 * CYLINDRE_PX - 2.0) - 0.5 * b.size
	var y := _dessin.size.y - 64.0
	var x := 24.0
	var large := (_dessin.size.x - COTE_PX - 48.0 - 6 * 10.0) / 7.0
	for nom: String in ["feu", "eau", "gauche", "droite", "haut_bas", "cotes", "sens"]:
		if nom in boutons:
			_poser(nom, x, y, large)
			x += large + 10.0
	var d := _dessin.size.x - COTE_PX + 20.0
	var l := COTE_PX - 44.0
	_poser("modele", d, _dessin.size.y - 172.0, l)
	_poser("terminer", d, _dessin.size.y - 118.0, l)
	_poser("refondre", d, y, 0.5 * l - 5.0)
	_poser("sortir", d + 0.5 * l + 5.0, y, 0.5 * l - 5.0)


func _poser(nom: String, x: float, y: float, large: float) -> void:
	if nom in boutons:
		boutons[nom].add_theme_font_size_override("font_size", 17)
		boutons[nom].position = Vector2(x, y)
		boutons[nom].size = Vector2(large, 44.0)


# --- Ce qui arrive ---

func _coup(b: Dictionary) -> void:
	var i: int = b.marteau
	var pris: float = b.absorbe_j / ENERGIE_J
	if not b.touche:
		_jouer("pose", -14.0, 0.8)
		return
	_secousse = maxf(_secousse, b.energie_j / ENERGIE_J)
	_flash[i] = 1.0
	_mesurer()
	_depuis_s = 0.0
	# Le cuivre mou étouffe le coup, le cuivre froid ou trop mince le renvoie et sonne.
	var rebond: float = b.rebond_j / maxf(1.0, b.energie_j)
	var chaud := clampf((b.temperature_k - 500.0) / 700.0, 0.0, 1.0)
	_jouer("mat", -3.0 + 8.0 * log(maxf(0.02, pris)) / 2.3, 0.95 + 0.1 * _hasard.randf())
	_jouer("cuivre", -7.0 - 14.0 * chaud, 1.1 + 0.25 * (1.0 - chaud))
	_jouer("enclume", -30.0 + 22.0 * rebond, 0.8)
	var ici := _contact(i)
	var vers := _vers(i)
	# La calamine saute : d'autant plus que le coup est entré dans du métal chaud.
	for n in int(26.0 * pris * smoothstep(800.0, 1150.0, b.temperature_k)):
		var cote := vers.orthogonal() * (1.0 if _hasard.randf() < 0.5 else -1.0)
		_eclats.append({"p": ici + cote * _hasard.randf_range(20.0, 75.0), "v": (cote * _hasard.randf_range(160.0, 620.0) + vers * _hasard.randf_range(-20.0, 190.0)),
				"c": _rouge(b.temperature_k + 60.0), "s": _hasard.randf_range(0.2, 0.6), "r": _hasard.randf_range(1.2, 2.8), "g": 700.0})
	if b.fendue:
		_fendu_s = 1.2
		_jouer("fend", -2.0, _hasard.randf_range(0.9, 1.1))


func _jouer(nom: String, niveau_db: float, hauteur: float) -> void:
	if niveau_db < -45.0 or not visible:
		return
	for v in _voix:
		if not v.playing:
			v.stream = Sons.prendre(nom)
			v.volume_db = niveau_db
			v.pitch_scale = clampf(hauteur, 0.3, 3.0)
			v.play()
			return


func _process(delta: float) -> void:
	if not poste.ouverte:
		return
	_t += delta
	get_viewport().disable_3d = true  # le monde bleu, en se fermant, le rallume
	get_viewport().msaa_2d = Viewport.MSAA_4X
	var cage := poste.cage
	_secousse *= exp(-11.0 * delta)
	_depuis_s += delta
	_fendu_s = maxf(0.0, _fendu_s - delta)
	for i in 4:
		_flash[i] *= exp(-12.0 * delta)
	if _depuis_s > 1.5:
		for i in 3:
			_avant[i] = lerpf(_avant[i], _mesures[i], 1.0 - exp(-6.0 * delta))
	_mesurer()
	_px = lerpf(_px, minf(PX_PAR_M, RAYON_MAX_PX / maxf(0.01, cage.ebauche.rayon_m())), 1.0 - exp(-8.0 * delta))
	boutons.sens.text = ("Étaler en large   %s" if cage.large else "Étaler en long   %s") % _lettre(KEY_V)
	boutons.refondre.text = "Du cuivre   R" if poste.vide else "Refondre   R"
	boutons.modele.text = "Modèle : " + MODELES[modele][0]
	_souffler(cage)
	_semer(cage, delta)
	for e in _eclats:
		e.s -= delta
		e.v.y += e.g * delta
		e.v *= exp(-1.5 * delta)
		e.p += e.v * delta
	_eclats = _eclats.filter(func(e: Dictionary) -> bool: return e.s > 0.0)
	_dessin.queue_redraw()


func _souffler(cage: Cage) -> void:
	var quoi := ""
	var fort := -14.0
	if cage.trajet >= 1.0 and cage.lieu == Ebauche.Milieu.FEU:
		quoi = "chalumeau"
	elif cage.trajet >= 1.0 and cage.lieu == Ebauche.Milieu.EAU:
		quoi = "eau"
		fort = -24.0 + 14.0 * clampf(cage.ebauche.vapeur_w / 200000.0, 0.0, 1.0)
	_souffle.volume_db = fort
	if quoi == "" or poste.en_attente:
		_souffle.stop()
	elif _souffle.stream != Sons.prendre(quoi) or not _souffle.playing:
		_souffle.stream = Sons.prendre(quoi)
		_souffle.play()


## La vapeur que l'eau arrache, et le cuivre fondu qui tombe.
func _semer(cage: Cage, delta: float) -> void:
	var m := _milieu()
	var r := _dehors_px()
	var nb := cage.ebauche.vapeur_w / 4000.0 * delta * 60.0 / 20.0
	for n in int(nb + _hasard.randf()):
		var u := Vector2.from_angle(_hasard.randf() * TAU)
		_eclats.append({"p": m + u * r, "v": u * 60.0 + Vector2(0.0, -90.0), "c": Color(0.93, 0.97, 1.0, 0.16), "s": _hasard.randf_range(0.5, 1.1), "r": _hasard.randf_range(9.0, 22.0), "g": -160.0})
	var perdu := cage.ebauche.coule_kg - _coule_kg
	if perdu > 0.004:
		_coule_kg = cage.ebauche.coule_kg
		_jouer("goutte", -8.0, 0.5)
		for n in mini(6, ceili(perdu / 0.004)):
			_eclats.append({"p": m + Vector2(_hasard.randf_range(-0.6, 0.6) * r, 0.7 * r), "v": Vector2.ZERO, "c": _rouge(Cuivre.T_FUSION_K), "s": 0.9, "r": _hasard.randf_range(4.0, 7.0), "g": 1400.0})


# --- Mesures ---

## Trois barres de 0 à 1, calculées par la simulation. Racines : on voit bouger les petites valeurs.
func _mesurer() -> void:
	if poste.vide:
		_mesures.fill(0.0)
		return
	var e := poste.cage.ebauche
	_mesures[0] = sqrt(clampf(e.tenue_pa() / 140.0e5, 0.0, 1.0))
	# Le même feu chauffe par le flanc : il va d'autant plus vite que la pièce en offre pour ce qu'elle pèse.
	var flanc := 2.0 * e.rayon_m() * e.longueur_m()
	_mesures[1] = clampf(flanc / maxf(1.0, e.chaleur_pour_bouillir_j()) / 5.5e-8, 0.0, 1.0)
	_mesures[2] = sqrt(clampf(e.volume_m3() / 0.035, 0.0, 1.0))


# --- Dessin ---

static func _vers(i: int) -> Vector2:
	return Vector2(Cage.SENS[i].x, -Cage.SENS[i].y)


static func _rouge(t_k: float) -> Color:
	if t_k <= ROUGES[0][0]:
		return ROUGES[0][1]
	for i in range(1, ROUGES.size()):
		if t_k < ROUGES[i][0]:
			return (ROUGES[i - 1][1] as Color).lerp(ROUGES[i][1], (t_k - ROUGES[i - 1][0]) / (ROUGES[i][0] - ROUGES[i - 1][0]))
	return ROUGES[-1][1]


## Le cuivre martelé à froid devient lisse et clair.
func _couleur(i: int) -> Color:
	var e := poste.cage.ebauche
	var t := e.temperature_k[i]
	return _rouge(t).lerp(Color(0.95, 0.70, 0.50), clampf(e.ecroui[i] / Ebauche.FENTE_DEBUT, 0.0, 1.0) * (1.0 - smoothstep(600.0, 760.0, t)))


func _dehors_px() -> float:
	var e := poste.cage.ebauche
	return (e.rayon_m() + GROSSI * e.masse_totale_kg() / maxf(1e-6, Cuivre.RHO_KG_M3 * TAU * e.rayon_m() * maxf(0.01, e.longueur_m()))) * _px


## Où la face du marteau rencontre la pièce au repos.
func _contact_px(i: int) -> float:
	var e := poste.cage.ebauche
	var bords := e.bords_rad()
	var vers := Cage.SENS[i].angle() - poste.cage.angle_rad
	var haut := 0.0
	for k in Ebauche.NB:
		if absf(wrapf(0.5 * (bords[k] + bords[k + 1]) - vers, -PI, PI)) < Ebauche.DEMI_FACE_RAD:
			haut = maxf(haut, e.epaisseur_m[k])
	return (e.rayon_m() + GROSSI * haut) * _px


func _contact(i: int) -> Vector2:
	return _milieu() + _vers(i) * _contact_px(i)


func _dessiner() -> void:
	var taille := _dessin.size
	_dessin.draw_rect(Rect2(Vector2.ZERO, taille), Dessin.FOND)
	for i in int(taille.x / 25.0) + 1:
		_dessin.draw_line(Vector2(25.0 * i, 0.0), Vector2(25.0 * i, taille.y), Color(1, 1, 1, 0.07 if i % 4 == 0 else 0.03), 1.0)
	for i in int(taille.y / 25.0) + 1:
		_dessin.draw_line(Vector2(0.0, 25.0 * i), Vector2(taille.x, 25.0 * i), Color(1, 1, 1, 0.07 if i % 4 == 0 else 0.03), 1.0)
	var tremble := Vector2(sin(_t * 97.0), cos(_t * 83.0)) * 5.0 * _secousse
	_dessin.draw_set_transform(tremble)
	if not poste.vide:
		_lueur()
	_bati()
	if not poste.vide:
		_jets(true)
		_piece()
		_jets(false)
		_calque()
	for i in 4:
		_marteau(i)
	for e in _eclats:
		var c: Color = e.c
		c.a *= clampf(e.s * 4.0, 0.0, 1.0)
		if e.r < 3.0:
			_dessin.draw_line(e.p, e.p - e.v * 0.02, c, e.r, true)
		else:
			_dessin.draw_circle(e.p, e.r, c)
	_dessin.draw_set_transform(Vector2.ZERO)
	_etapes()
	_cote()


func _texte(ou: Vector2, texte: String, taille: int, couleur: Color, large := -1.0, cale := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_dessin.draw_string(_dessin.get_theme_default_font(), ou, texte, cale, large, taille, couleur)


func _lueur() -> void:
	var t := poste.cage.ebauche.temperature_moyenne_k()
	var fort := smoothstep(780.0, 1330.0, t)
	var c := _rouge(t)
	var r := 2.3 * _dehors_px()
	_dessin.draw_texture_rect(_halo, Rect2(_milieu() - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c, 0.75 * fort))


## Le cadre et les cylindres où coulissent les marteaux.
func _bati() -> void:
	var m := _milieu()
	var demi := 0.5 * (_dessin.size.y - HAUT_PX - BAS_PX) - 4.0
	var cadre := Rect2(m - Vector2(demi, demi), Vector2(demi, demi) * 2.0)
	_dessin.draw_rect(cadre, Color(Dessin.TRAIT, 0.035))
	_dessin.draw_rect(cadre, Color(Dessin.TRAIT, 0.55), false, 2.0)
	_dessin.draw_rect(cadre.grow(-10.0), Color(Dessin.TRAIT, 0.2), false, 1.0)


func _marteau(i: int) -> void:
	var cage := poste.cage
	var m := _milieu()
	var u := _vers(i)
	var n := -u.orthogonal()
	var demi := 0.5 * (_dessin.size.y - HAUT_PX - BAS_PX)
	var r := _contact_px(i)
	var face := r + (Cage.COURSE_M - cage.course_m[i]) * COURSE * _px
	# La tige, qui sort du cylindre, puis la tête, creusée à la forme de la pièce.
	var bout := demi - CYLINDRE_PX
	if face + TETE_PX < bout + 60.0:
		_dessin.draw_line(m + u * (face + TETE_PX - 8.0), m + u * (bout + 50.0), Color(0.32, 0.47, 0.66), 26.0)
		for cote: float in [-13.0, 13.0]:
			_dessin.draw_line(m + u * (face + TETE_PX) + n * cote, m + u * (bout + 50.0) + n * cote, Color(Dessin.TRAIT, 0.8), 1.5, true)
	var contour := PackedVector2Array()
	var centre := m + u * (face - r)
	var a0 := u.angle()
	for k in 13:
		var a := a0 + lerpf(-Ebauche.DEMI_FACE_RAD, Ebauche.DEMI_FACE_RAD, k / 12.0)
		contour.append(centre + Vector2.from_angle(a) * r)
	var large := sin(Ebauche.DEMI_FACE_RAD) * r
	var epaule := minf(large, 62.0)
	contour.append(m + u * (face + 14.0) + n * large)
	contour.append(m + u * (face + TETE_PX) + n * epaule)
	contour.append(m + u * (face + TETE_PX) - n * epaule)
	contour.append(m + u * (face + 14.0) - n * large)
	var corps := Color(0.20, 0.36, 0.56).lerp(Color(1.0, 0.95, 0.85), 0.5 * _flash[i])
	_dessin.draw_colored_polygon(contour, corps)
	contour.append(contour[0])
	_dessin.draw_polyline(contour, Dessin.TRAIT, 2.5, true)
	# Le cylindre, devant la tige : il s'éclaire quand le marteau a tout son élan.
	var q := PackedVector2Array([m + u * bout - n * 58.0, m + u * bout + n * 58.0, m + u * (demi - 4.0) + n * 58.0, m + u * (demi - 4.0) - n * 58.0])
	_dessin.draw_colored_polygon(q, Color(0.10, 0.27, 0.48))
	q.append(q[0])
	_dessin.draw_polyline(q, Dessin.TRAIT if cage.pret(i) >= 1.0 and not cage.lance[i] else Color(Dessin.TRAIT, 0.35), 2.0, true)


func _piece() -> void:
	var cage := poste.cage
	var e := cage.ebauche
	var m := _milieu() + Vector2(cage.decalage_m.x, -cage.decalage_m.y) * _px
	var bords := e.bords_rad()
	var nb := Ebauche.NB
	var r := e.rayon_m() * _px
	# Le noyau, en coins : reculé, on ne le voit presque plus.
	var la := 1.0 if cage.lieu == Ebauche.Milieu.CAGE else 1.0 - cage.trajet
	if cage.lieu == Ebauche.Milieu.CAGE and cage.trajet < 1.0:
		la = cage.trajet
	var trait_ := Color(Dessin.TRAIT, 0.15 + 0.45 * la)
	_dessin.draw_circle(m, r, Color(Dessin.FOND, 0.9))
	_dessin.draw_circle(m, r - 4.0, Color(0.12, 0.28, 0.47, 0.9 * la))
	_dessin.draw_arc(m, r - 4.0, 0.0, TAU, 64, trait_, 1.5, true)
	_dessin.draw_arc(m, 20.0, 0.0, TAU, 24, trait_, 1.5, true)
	for k in 6:
		var u := Vector2.from_angle(k * TAU / 6.0 - cage.angle_rad)
		_dessin.draw_line(m + u * 20.0, m + u * (r - 4.0), trait_, 1.5, true)
	var dedans := PackedVector2Array()
	var dehors := PackedVector2Array()
	for i in nb:
		var u := Vector2.from_angle(-(bords[i] + cage.angle_rad))
		var h := 0.5 * (e.epaisseur_m[i] + e.epaisseur_m[(i + nb - 1) % nb])
		if e.epaisseur_m[i] <= 0.0 or e.epaisseur_m[(i + nb - 1) % nb] <= 0.0:
			h = 0.0
		dedans.append(m + u * r)
		dehors.append(m + u * (r + GROSSI * h * _px))
	for i in nb:
		if e.epaisseur_m[i] <= 0.0:
			continue
		var j := (i + 1) % nb
		var c := _couleur(i)
		# Deux bandes : l'œil lit un anneau rond plutôt qu'un aplat.
		var a := dedans[i].lerp(dehors[i], 0.45)
		var b := dedans[j].lerp(dehors[j], 0.45)
		_quad(dedans[i], dedans[j], b, a, c.darkened(0.14))
		_quad(a, b, dehors[j], dehors[i], c)
		_dessin.draw_line(dehors[i], dehors[j], Dessin.TRAIT, 2.5, true)
		_dessin.draw_line(dedans[i], dedans[j], Color(Dessin.TRAIT, 0.8), 1.5, true)
		if e.fente[i] > 0.02:
			var haut := 0.5 * (dehors[i] + dehors[j])
			var fond := haut.lerp(0.5 * (dedans[i] + dedans[j]), e.fente[i])
			var cote := (dehors[j] - dehors[i]) * 0.22 * (1.0 if i % 2 else -1.0)
			_dessin.draw_polyline(PackedVector2Array([haut, haut.lerp(fond, 0.5) + cote, fond]), Color(0.03, 0.05, 0.12), 3.0, true)
	# Un repère gravé : on voit la pièce tourner.
	var repere := Vector2.from_angle(-cage.angle_rad)
	_dessin.draw_circle(m + repere * (r - 12.0), 4.0, trait_)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, couleur: Color) -> void:
	if a.distance_squared_to(d) + b.distance_squared_to(c) > 0.05:
		_dessin.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([couleur, couleur, couleur, couleur]), PackedVector2Array())


## Brûleurs et jets d'eau arrivent par les coins, entre les marteaux.
func _jets(derriere: bool) -> void:
	var cage := poste.cage
	var ici := cage.lieu if cage.lieu != Ebauche.Milieu.CAGE else cage.venant
	if ici == Ebauche.Milieu.CAGE:
		return
	var la := cage.trajet if cage.lieu != Ebauche.Milieu.CAGE else 1.0 - cage.trajet
	if la <= 0.0:
		return
	var m := _milieu()
	var r := _dehors_px()
	var feu := ici == Ebauche.Milieu.FEU
	for k in 4:
		var u := Vector2.from_angle(PI / 4.0 + k * PI / 2.0)
		var n := u.orthogonal()
		var bec := m + u * (r + lerpf(150.0, 74.0, la))
		if derriere:
			_dessin.draw_line(bec + u * 70.0, bec, Color(0.32, 0.47, 0.66), 22.0)
			_dessin.draw_line(bec + u * 12.0, bec, Dessin.TRAIT, 28.0)
			continue
		if la < 1.0:
			continue
		if feu:
			for bande: Array in [[1.0, Color(1.0, 0.45, 0.1, 0.35)], [0.7, Color(1.0, 0.72, 0.2, 0.5)], [0.35, Color(0.6, 0.85, 1.0, 0.8)]]:
				# La flamme s'écarte en touchant la pièce.
				for cote: float in [-1.0, 1.0]:
					var f := PackedVector2Array()
					for j in 9:
						var x := j / 8.0
						var a: float = u.angle() + cote * (0.05 + 0.62 * x * x) * bande[0]
						var d := lerpf(r + 74.0, r + 6.0, minf(1.0, 1.7 * x)) + 3.0 * sin(_t * 31.0 + 5.0 * j + k)
						f.append(m + Vector2.from_angle(a) * d)
					_dessin.draw_polyline(f, bande[1], 15.0 * bande[0] + 2.0 * sin(_t * 43.0 + k), true)
		else:
			for j in 5:
				var p := n * (j - 2) * 9.0
				var fin := m + u.rotated((j - 2) * 0.16) * r
				_dessin.draw_dashed_line(bec + 0.5 * p, fin.lerp(bec, 0.04 * absf(sin(_t * 40.0 + j))), Color(0.55, 0.85, 1.0, 0.85), 2.5, 7.0)


## La forme voulue, en pointillé : le tour, et la même épaisseur partout.
func _calque() -> void:
	if modele == 0:
		return
	var c := _cible()
	var m := _milieu()
	for r: float in [c.x * _px, (c.x + GROSSI * c.z) * _px]:
		_pointille(m, r)


## Rayon, longueur, épaisseur du modèle.
func _cible() -> Vector3:
	var r: float = MODELES[modele][1]
	var l: float = MODELES[modele][2]
	return Vector3(r, l, Ebauche.MASSE_KG / (Cuivre.RHO_KG_M3 * TAU * r * l))


func _pointille(m: Vector2, r: float) -> void:
	var nb := 48
	for k in nb:
		_dessin.draw_arc(m, r, k * TAU / nb, (k + 0.55) * TAU / nb, 4, Habillage.CHAUD, 2.0, true)


# --- Autour ---

func _etape() -> int:
	var cage := poste.cage
	var t := cage.ebauche.temperature_moyenne_k()
	if cage.lieu == Ebauche.Milieu.FEU:
		return 0
	if cage.lieu == Ebauche.Milieu.EAU:
		return 2
	return 1 if t > 820.0 else 2 if t < 480.0 else 0


func _etapes() -> void:
	var large := (_dessin.size.x - COTE_PX - 48.0) / 3.0
	var ici := _etape()
	for i in 3:
		var x := 24.0 + i * large
		var c := Habillage.CHAUD if i == ici else Color(Dessin.TRAIT, 0.45)
		_texte(Vector2(x, 34.0), "%d  %s" % [i + 1, ETAPES[i][0]], 23, c)
		_texte(Vector2(x + 24.0, 56.0), ETAPES[i][1], 16, Color(c, 0.9 if i == ici else 0.45))
		_dessin.draw_line(Vector2(x, 68.0), Vector2(x + large - 20.0, 68.0), c, 3.0 if i == ici else 1.0)
	_texte(Vector2(24.0, 96.0), _dire(), 18, Dessin.MAL if _alerte() else Dessin.TRAIT)


func _alerte() -> bool:
	return poste.vide or Array(poste.cage.ebauche.fente).max() > 0.0 or poste.cage.ebauche.temperature_k[0] > 1310.0


## Une ligne sur l'état du métal.
func _dire() -> String:
	if poste.vide:
		return "Plus de cuivre. Casse un filon à la pioche, pose les morceaux devant la cage ou garde-les dans ton sac, puis reviens."
	var cage := poste.cage
	var e := cage.ebauche
	var t := e.temperature_moyenne_k()
	if Array(e.temperature_k).max() >= Cuivre.T_FUSION_K - 1.0:
		return "Il fond et coule ! Lâche le feu."
	if cage.lieu == Ebauche.Milieu.FEU:
		return "Presque fondu : lâche le feu." if t > 1290.0 else "Bien chaud, prêt à frapper." if t > 1150.0 else "Il chauffe."
	if Array(e.fente).max() > 0.0:
		return "Fendu : trop martelé à froid. Il tient moins de pression à cet endroit."
	if cage.lieu == Ebauche.Milieu.EAU:
		return "Froid : tu peux le durcir au marteau." if t < 400.0 else "L'eau le refroidit d'un coup."
	if t > 1100.0:
		return "Mou : chaque coup l'écrase beaucoup."
	if t > 900.0:
		return "Il refroidit : les coups l'écrasent moins."
	if t > 480.0:
		return "Trop sombre pour l'étaler. Remets-le au feu, ou refroidis-le pour le durcir."
	return "Froid : les coups le durcissent, trop de coups le fendent." if Array(e.ecroui).max() < 0.75 * Ebauche.FENTE_DEBUT else "Bien durci. Encore un peu et il se fend."


func _cote() -> void:
	var x := _dessin.size.x - COTE_PX
	var large := COTE_PX - 44.0
	_dessin.draw_rect(Rect2(x, 0.0, COTE_PX, _dessin.size.y), Color(0.03, 0.12, 0.27, 0.75))
	_dessin.draw_line(Vector2(x, 0.0), Vector2(x, _dessin.size.y), Color(Dessin.TRAIT, 0.5), 1.5)
	x += 20.0
	_texte(Vector2(x, 34.0), "Vue de côté", 20, Dessin.TRAIT)
	if not poste.vide:
		_profil(Rect2(x, 48.0, large, 270.0))
	_texte(Vector2(x, 356.0), "Ce que fera ta pièce", 20, Dessin.TRAIT)
	for i in 3:
		var y := 388.0 + 84.0 * i
		_texte(Vector2(x, y), MESURES[i][0], 18, Dessin.TRAIT)
		_texte(Vector2(x, y), MESURES[i][1], 14, Color(Dessin.TRAIT, 0.6), large, HORIZONTAL_ALIGNMENT_RIGHT)
		var barre := Rect2(x, y + 10.0, large - 34.0, 20.0)
		_dessin.draw_rect(barre, Color(0.02, 0.08, 0.18))
		var ecart := _mesures[i] - _avant[i]
		var bas := minf(_mesures[i], _avant[i])
		_dessin.draw_rect(Rect2(barre.position, Vector2(barre.size.x * bas, barre.size.y)), Color(Dessin.TRAIT, 0.75))
		# Ce que les derniers coups ont changé.
		var c := Color(0.45, 0.95, 0.6) if ecart > 0.0 else Dessin.MAL
		_dessin.draw_rect(Rect2(barre.position + Vector2(barre.size.x * bas, 0.0), Vector2(barre.size.x * absf(ecart), barre.size.y)), c)
		_dessin.draw_rect(barre, Color(Dessin.TRAIT, 0.7), false, 1.5)
		if absf(ecart) > 0.002:
			var p := Vector2(barre.end.x + 20.0, y + 20.0)
			var s := -8.0 if ecart > 0.0 else 8.0
			_dessin.draw_colored_polygon(PackedVector2Array([p + Vector2(0.0, s), p + Vector2(-9.0, -s), p + Vector2(9.0, -s)]), c)


## La pièce couchée : ses bouts en dents de scie, ce qui sera coupé au scanner est pâle.
func _profil(cadre: Rect2) -> void:
	var e := poste.cage.ebauche
	var px := 620.0
	var long_max: float = Array(e.long_m).max()
	px = minf(px, cadre.size.x / maxf(long_max, _cible().y if modele else 0.0))
	px = minf(px, 0.5 * cadre.size.y / (maxf(e.rayon_m(), _cible().x if modele else 0.0) + 0.012))
	var m := cadre.get_center()
	var r := e.rayon_m() * px
	var bords := e.bords_rad()
	var coupe := 0.5 * e.longueur_m() * px
	for i in Ebauche.NB:
		if e.epaisseur_m[i] <= 0.0:
			continue
		# Seule la moitié tournée vers nous se voit.
		var a := wrapf(bords[i] + poste.cage.angle_rad, -PI, PI)
		var b := a + bords[i + 1] - bords[i]
		if cos(0.5 * (a + b)) < 0.0:
			continue
		var y0 := m.y - sin(a) * r
		var y1 := m.y - sin(b) * r
		var l := 0.5 * e.long_m[i] * px
		var c := _couleur(i).darkened(0.35 * absf(sin(0.5 * (a + b))))
		var h := absf(y1 - y0) + 0.6
		_dessin.draw_rect(Rect2(m.x - l, minf(y0, y1), 2.0 * l, h), Color(c, 0.35))
		_dessin.draw_rect(Rect2(m.x - coupe, minf(y0, y1), 2.0 * coupe, h), c)
		if e.fente[i] > 0.02:
			_dessin.draw_line(Vector2(m.x - 0.5 * coupe, 0.5 * (y0 + y1)), Vector2(m.x + 0.5 * coupe, 0.5 * (y0 + y1)), Color(0.03, 0.05, 0.12), 1.0 + 2.0 * e.fente[i])
	_dessin.draw_rect(Rect2(m - Vector2(coupe, r), Vector2(coupe, r) * 2.0), Dessin.TRAIT, false, 2.0)
	if modele:
		var c := _cible()
		var q := Rect2(m - Vector2(0.5 * c.y, c.x) * px, Vector2(c.y, 2.0 * c.x) * px)
		for bord: Array in [[q.position, Vector2(q.end.x, q.position.y)], [Vector2(q.end.x, q.position.y), q.end], [q.end, Vector2(q.position.x, q.end.y)], [Vector2(q.position.x, q.end.y), q.position]]:
			_dessin.draw_dashed_line(bord[0], bord[1], Habillage.CHAUD, 2.0, 8.0)
