extends CanvasLayer
## Le monde bleu : une aire où on construit des machines, qui marchent pendant qu'on les construit.
## En mètres, y vers le haut. Le monde réel est en pause pendant ce temps.
##
## Tab : entrer et sortir. R : remettre la machine à zéro. Espace : pause. Ctrl+Z, Ctrl+Y : annuler, refaire.
## Clic maintenu sur une pièce de la bande : en poser une. Sur un point d'attache : relier.
## Sur une poignée ou un bord : régler. Dans une roue : la faire tourner. Ailleurs sur une pièce : la déplacer.
## Clic sur un robinet : l'ouvrir ou le fermer. Clic droit ou Suppr : retirer. Molette : zoom.
## Clic maintenu dans le vide : déplacer la vue. Avec Maj : choisir plusieurs pièces. Ctrl+D : les copier.
##
## Un modèle à calquer se dessine en transparence : ses pièces attirent les vraies, et donnent leurs réglages.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Exemples := preload("res://sim/exemples.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")
const Etagere := preload("res://sim/etagere.gd")

## Ces liens vont tout droit : ce sont des barres ou des bandes, pas des tuyaux.
const DIRECTS := ["pousse", "tourne", "courroie", "bras", "levier"]

enum Geste { RIEN, POSER, DEPLACER, RELIER, REGLER, MANETON, TOURNER, VUE, CHOISIR }

## La bande, par groupes : le titre, puis les pièces.
const GROUPES := [
	["Mouvement", ["roue_pales", "volant", "manivelle", "engrenage", "poulie", "excentrique"]],
	["Régler le mouvement", ["embrayage", "frein", "cliquet", "ressort", "balancier", "regulateur"]],
	["Feu et vapeur", ["foyer", "chaudiere", "robinet", "cylindre", "tiroir", "soupape"]],
	["Ce que ça fait marcher", ["marteau", "treuil", "pompe", "puits", "sifflet", "sirene", "aiguille"]],
	["Électricité", ["pile", "dynamo", "interrupteur", "ampoule", "lampe"]],
	["Entrées et sorties", ["trou_chute", "trou_charbon", "trou_fumee", "trou_eau", "trou_axe", "trou_levier"]],
]
const BANDE_COLONNES := 3
const CASE_MAX_PX := 92.0
const CASE_MIN_PX := 58.0  # plus petite, on ne lit plus : la bande défile
const CASE_ALLONGEE := 1.15  # plus large que haute, pour que le nom tienne dessous
const TITRE := 0.34  # hauteur d'un titre, en cases
const BARRE_PX := 84.0  # en haut : les boutons et le message
const PIED_PX := 30.0

## Les modèles à calquer ou à poser, du plus simple au plus compliqué.
const MODELES := ["roue_a_eau", "marmite_qui_siffle", "roue_a_vapeur", "moteur", "avec_marteau", "avec_pompe",
	"horloge", "marteau_a_ressort", "pile_et_moteur", "courant_au_loin", "sirene", "machine_reglee"]

## Dans quel ordre calquer : du feu vers ce qu'il fait marcher. Les autres pièces viennent après.
const ORDRE_CALQUE := ["trou_chute", "chaudiere", "foyer", "trou_charbon", "trou_fumee", "soupape", "robinet", "sifflet", "roue_pales",
	"cylindre", "manivelle", "excentrique", "tiroir", "volant"]

const VUE_DEPART := Rect2(-1.5, -1.12, 2.75, 1.95)
const ZOOM_MIN := 0.6
const ESSAI_ZOOM := 1.9
const ZOOM_MAX := 8.0

# Portée de la souris, en pixels
const PRES_ATTACHE_PX := 13.0
const PRES_PRISE_PX := 7.0  # une attache déjà reliée gêne moins
const PRES_BORD_PX := 8.0
const PRES_POIGNEE_PX := 12.0
const PRES_AIMANT_PX := 20.0
const PRES_CALQUE_PX := 70.0
const CLIC_PX := 4.0  # la main qui bouge moins que ça n'a fait que cliquer
const CLIC_MS := 350  # et sur une roue, si elle reste plus longtemps, elle la tient

const MANETON_LOIN_M := 0.06  # tiré plus loin que ça hors de sa roue, un maneton libre se relie au lieu de se régler

const RAPPEL_MAIN_S := 15.0
const GLISSE_RAD := 1.2  # au-delà de cet écart, la main glisse sur la roue
const MOYEU := 0.35  # part du rayon par où on déplace une roue
const ROUE_MIN_M := 0.05  # plus petite, on ne peut que la déplacer
const FEU_PAR_M := 85.0
const PUITS_ECHELLE := 0.01  # 30 m de profondeur sont dessinés sur 30 cm
const SOUPAPE_M_PA := 6.0e-8
const SOUPAPE_BASE_M := 0.03
const PISTON_M := 0.03
const RHO_PLOMB_KG_M3 := 11340.0
const POIDS_APLATI := 0.4  # le poids est plus profond que large : même volume qu'un cube
const POIDS_SOUS_TAMBOUR_M := 1.2

const FEU_BAS_M := -0.05  # où commencent les flammes
const LAMPE_BOBINE_M := 0.02
const LAMPE_M_PAR_TOUR := 1.0e-4
const MARTEAU_X_M := 0.13  # de l'axe de la came à celui du marteau
const MARTEAU_BAS_M := -0.34
const CHUTE_ECHELLE := 0.012  # 20 m de hauteur sont dessinés sur 24 cm
const SIFFLET_PIED_M := 0.03
const LEVIER_M := 0.055
const MANETTE_M := 0.075
const PENDULE := Vector2(0.0, Pieces.Mouvement.PIVOT_M)  # où pend le balancier, au-dessus de sa roue
const CLE_Y_M := 0.02  # la réglette qui remonte le ressort, au-dessus de lui
const CLE_M_PAR_TOUR := 0.012
const CLIQUET_HAUT_M := 0.072
const SIRENE_BASE_M := 0.045
const SIRENE_M_PAR_TROU := 0.001
const CONTREPOIDS_BASE_M := 0.02
const CONTREPOIDS_M_PAR_KG := 0.002
const MANCHON_Y_M := 0.065
const CALQUE_JUSTE_M := 0.012

const RALENTI := 0.2
const DIAGNOSTIC_S := 0.2
const CALCUL_MAX_S := 0.011  # par image : au-delà, le temps du monde bleu ralentit

var fichier := "user://plan.json"
var fichier_etagere := "user://etagere.json"
var plan := Plan.new()
var mecanisme: Mecanisme
var geste := Geste.RIEN
var tenu := {}  ## Ce que la main tient : {id, port ou nom}
var survol := {}  ## Ce qu'elle prendrait : {geste, id, port ou nom}
var souris := Vector2.ZERO
var souris_px := Vector2.ZERO
var aimant := {}  ## L'attache où le lien en cours se poserait : {id, port}
var ralenti := 1.0  ## 1 : temps réel. Plus bas quand le calcul ne suit pas.
var rythme := 1.0  ## Choisi par le joueur : 1, au ralenti, ou 0 en pause.
var choisis: Array[String] = []  ## Les pièces choisies ensemble.
var constats: Array[Dictionary] = []  ## Ce qui cloche : voir sim/diagnostic.gd.
var elan := {}  ## La roue à lancer à la main : {id, sens}.
var refus := {}  ## Le dernier lien refusé : {de, port, vers}. Effacé au geste suivant.
var calque: Plan = null  ## Le modèle dessiné en transparence.
var calque_nom := ""
var calque_faits := {}  ## Pièce du modèle -> pièce posée à sa place.
var calque_etape := 0  ## Combien de pièces et de liens du modèle sont en place.
var calque_total := 0
var suite := {}  ## Le prochain geste du modèle : {piece} ou {lien, de, port_de, vers, port_vers}.
var defile_px := 0.0

var _version := -1
var _ecart := Vector2.ZERO
var _angle_souris := 0.0
var _angle_pris := 0.0
var _centre := VUE_DEPART.get_center()
var _zoom := 1.0
var _souris_avant := Input.MOUSE_MODE_CAPTURED
var _duree_s := 0.0
var _depart_px := Vector2.ZERO
var _a_bouge := false
var _pris_ms := 0
var _coin := Vector2.ZERO
var _prochain_diagnostic_s := 0.0
var _cases: Array[Dictionary] = []
var _cases_pour := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(fichier_etagere):
		Etagere.lire(JSON.parse_string(FileAccess.get_file_as_string(fichier_etagere)))
	visible = false
	set_physics_process(false)


func basculer() -> void:
	_lacher()
	visible = not visible
	set_physics_process(visible)
	get_tree().paused = visible
	get_viewport().disable_3d = visible
	get_viewport().msaa_2d = Viewport.MSAA_4X if visible else Viewport.MSAA_DISABLED
	if visible:
		if mecanisme == null:
			_ouvrir()
		_souris_avant = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		sauvegarder()
		Input.mouse_mode = _souris_avant
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_WM_CLOSE_REQUEST and visible:
		sauvegarder()


func sauvegarder() -> void:
	var f := FileAccess.open(fichier, FileAccess.WRITE)
	if f:
		f.store_string(plan.en_texte())
	f = FileAccess.open(fichier_etagere, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(Etagere.en_liste(), "", true, true))


## Ce que le joueur a fait de ses mains, dans l'ordre : "forgee:<identifiant>".
func pieces_du_joueur() -> Array:
	return Etagere.ids().map(func(id: String) -> String: return "forgee:" + id)


## La pièce qui sort de l'atelier est posée sur un feu, à la place la plus dégagée, et la vue s'en approche.
func essayer(piece: Etagere.PieceForgee) -> void:
	if not visible:
		basculer()
	var mieux := Vector2.ZERO
	var large := -1.0
	for y: float in [0.45, 0.75, 0.1, -0.5]:
		for x: float in [1.0, 1.4, 0.6, -0.1, -1.5]:
			var libre := 0.9
			for autre: Dictionary in plan.pieces.values():
				libre = minf(libre, Pieces.position(autre).distance_to(Vector2(x, y - 0.1)) - (0.42 if autre.type == "volant" else 0.2))
			if libre > large + 0.02:
				large = libre
				mieux = Vector2(x, y)
	Exemples.sur_le_feu(plan, piece, mieux.x, mieux.y)
	sauvegarder()
	_zoom = ESSAI_ZOOM
	_centre = mieux + Vector2(0.0, -0.02)


func _ouvrir() -> void:
	if FileAccess.file_exists(fichier):
		plan = Plan.lire(FileAccess.get_file_as_string(fichier))
	else:
		plan = Exemples.avec_pompe()
	remettre_a_zero()


func remettre_a_zero() -> void:
	mecanisme = Mecanisme.new(plan)
	_version = plan.version


func _physics_process(delta: float) -> void:
	if plan.version != _version:
		_version = plan.version
		mecanisme = Mecanisme.new(plan, mecanisme)
		_prochain_diagnostic_s = 0.0
	_tenir_la_roue()
	if rythme == 0.0:
		return
	var debut := Time.get_ticks_usec()
	mecanisme.avancer(delta * ralenti * rythme)
	# Trop de pièces : on simule moins de temps par image, plutôt que de saccader.
	_duree_s = lerpf(_duree_s, (Time.get_ticks_usec() - debut) * 1e-6 / (ralenti * rythme), 0.1)
	ralenti = clampf(CALCUL_MAX_S / maxf(1e-6, _duree_s), 0.1, 1.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_cadrer()
	_comparer_au_calque()
	_prochain_diagnostic_s -= delta
	if _prochain_diagnostic_s <= 0.0 and plan.version == _version:
		_prochain_diagnostic_s = DIAGNOSTIC_S
		constats = Diagnostic.lire(plan, mecanisme)
		elan = Diagnostic.a_lancer(plan, mecanisme)
	souris = _vers_plan(souris_px)
	survol = tenu if geste != Geste.RIEN else viser(souris)
	var curseur := Input.CURSOR_ARROW
	match survol.get("geste", Geste.RIEN):
		Geste.REGLER:
			curseur = Input.CURSOR_CROSS
		Geste.RELIER, Geste.TOURNER:
			curseur = Input.CURSOR_POINTING_HAND
		Geste.DEPLACER, Geste.POSER, Geste.MANETON:
			curseur = Input.CURSOR_MOVE
	Input.set_default_cursor_shape(curseur)


# --- Souris et clavier ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.physical_keycode == KEY_TAB and not event.alt_pressed and not event.echo:
			basculer()
			get_viewport().set_input_as_handled()
		elif visible:
			_touche(event)
	elif not visible:
		return
	elif event is InputEventMouseMotion:
		var avant := _vers_plan(souris_px)
		souris_px = event.position
		souris = _vers_plan(souris_px)
		if geste == Geste.VUE:
			_centre -= souris - avant
			_cadrer()
			souris = _vers_plan(souris_px)
		else:
			_tirer()
	elif event is InputEventMouseButton:
		souris_px = event.position
		souris = _vers_plan(souris_px)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_prendre(event.shift_pressed)
			else:
				_lacher()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_retirer_sous_la_souris()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_rouler(1.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_rouler(-1.0)


func _touche(event: InputEventKey) -> void:
	# Ces lettres-là se lisent sur le clavier : Z est à une autre place en AZERTY.
	if event.ctrl_pressed and event.keycode == KEY_Z:
		if event.shift_pressed:
			refaire()
		else:
			annuler()
	elif event.ctrl_pressed and event.keycode == KEY_Y:
		refaire()
	elif event.ctrl_pressed and event.keycode == KEY_D:
		copier()
	elif event.keycode == KEY_SPACE and not event.echo:
		pause()
	elif event.keycode == KEY_ESCAPE:
		_lacher()
		choisis.clear()
	elif event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		if choisis:
			retirer_choisis()
		else:
			_retirer_sous_la_souris()
	elif event.keycode == KEY_R and not event.ctrl_pressed and not event.echo:
		_lacher()
		remettre_a_zero()


## Les actions des boutons, aussi au clavier.
func annuler() -> void:
	_lacher()
	plan.annuler()
	_oublier_disparus()


func refaire() -> void:
	_lacher()
	plan.refaire()
	_oublier_disparus()


func pause() -> void:
	rythme = 0.0 if rythme > 0.0 else 1.0


func au_ralenti() -> void:
	rythme = 1.0 if rythme == RALENTI else RALENTI


func peut_annuler() -> bool:
	return not plan._faits.is_empty()


func peut_refaire() -> bool:
	return not plan._defaits.is_empty()


func effacer() -> void:
	_lacher()
	choisis.clear()
	plan.vider()


func retirer_choisis() -> void:
	_lacher()
	plan.commencer_geste()
	for id in choisis:
		plan.retirer(id)
	plan.finir_geste()
	choisis.clear()


## Une copie des pièces choisies, liens compris, posée un peu à côté.
func copier() -> void:
	_lacher()
	if choisis.is_empty():
		return
	var copie := Plan.new()
	for id in choisis:
		copie.pieces[id] = plan.pieces[id].duplicate()
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		if lien.de in choisis and (lien.vers in choisis or lien.vers == ""):
			copie.liens[id] = lien.duplicate()
	var avant := plan.pieces.keys()
	plan.inserer(copie, 0.12, -0.12)
	choisis.assign(plan.pieces.keys().filter(func(i: String) -> bool: return not i in avant))


func _oublier_disparus() -> void:
	choisis = choisis.filter(func(id: String) -> bool: return plan.pieces.has(id))


func modele(nom: String) -> Plan:
	return Exemples.new().call(nom)


## Une feuille neuve avec le modèle en transparence. Ctrl+Z rend l'ancienne machine.
func calquer(nom: String) -> void:
	effacer()
	calque = modele(nom)
	calque_nom = nom
	_recentrer()


func poser_modele(nom: String) -> void:
	_lacher()
	plan.commencer_geste()
	effacer()
	plan.inserer(modele(nom), 0.0, 0.0)
	plan.finir_geste()
	calque = null
	_recentrer()


func quitter_calque() -> void:
	calque = null


func _recentrer() -> void:
	_centre = VUE_DEPART.get_center()
	_zoom = 1.0


func _prendre(avec_maj := false) -> void:
	_lacher()
	refus = {}
	_depart_px = souris_px
	_pris_ms = Time.get_ticks_msec()
	_a_bouge = false
	var case := case_sous(souris_px)
	if case != "":
		choisis.clear()
		_prendre_dans_la_bande(case)
		return
	if souris_px.x < largeur_bande_px():
		return
	tenu = {} if avec_maj else viser(souris)
	geste = tenu.get("geste", Geste.CHOISIR if avec_maj else Geste.VUE)
	_coin = souris
	if geste == Geste.DEPLACER and tenu.id in choisis:
		tenu.ids = choisis.duplicate()
		tenu.groupe = true
	elif geste != Geste.CHOISIR:
		choisis.clear()
	match geste:
		Geste.DEPLACER:
			plan.commencer_geste()
			_ecart = Pieces.position(plan.pieces[tenu.id]) - souris
		Geste.REGLER:
			plan.commencer_geste()
			_ecart = Vector2.ZERO
			_ecart.x = valeur(tenu.id, tenu.nom) - _demandee(tenu.id, tenu.nom)
		Geste.MANETON:
			tenu.libre = not _est_prise(tenu.id, "maneton")
			tenu.avant = plan.pieces[tenu.id]
			plan.commencer_geste()
			var bras := souris - Pieces.position(plan.pieces[tenu.id])
			_ecart.x = Pieces.rayon_m(plan.pieces[tenu.id]) - bras.length()
			_angle_souris = bras.angle()
		Geste.TOURNER:
			_angle_souris = (souris - Pieces.position(plan.pieces[tenu.id])).angle()
			_angle_pris = _angle_axe(tenu.id)


func _prendre_dans_la_bande(case: String) -> void:
	plan.commencer_geste()
	geste = Geste.POSER
	_ecart = Vector2.ZERO
	var type := case.get_slice(":", 0)
	var id := plan.poser(type, souris.x, souris.y, {"forme": case.trim_prefix("forgee:")} if type == "forgee" else {})
	tenu = {"geste": geste, "id": id, "ids": [id]}


func _tirer() -> void:
	if not _a_bouge and souris_px.distance_to(_depart_px) < CLIC_PX:
		return
	_a_bouge = true
	match geste:
		Geste.POSER, Geste.DEPLACER:
			_deplacer(souris + _ecart)
		Geste.REGLER:
			_garder_colle(func() -> void: _regler(tenu.id, tenu.nom, _demandee(tenu.id, tenu.nom) + _ecart.x))
		Geste.MANETON:
			var bras := souris - Pieces.position(plan.pieces[tenu.id])
			var max_m: float = Pieces.REGLAGES[plan.pieces[tenu.id].type].get("rayon_m", [0.0, 0.0, Machine.EXCENTRIQUE_M])[2]
			if tenu.libre and bras.length() > max_m + MANETON_LOIN_M:
				_relier_au_lieu_de_regler()
				return
			# L'axe tourne : seul compte de combien la main a fait glisser le maneton.
			var glisse := wrapf(bras.angle() - _angle_souris, -PI, PI)
			_angle_souris = bras.angle()
			plan.regler(tenu.id, "phase_rad", plan.pieces[tenu.id].phase_rad + glisse)
			plan.regler(tenu.id, "rayon_m", bras.length() + _ecart.x)
		Geste.RELIER:
			aimant = _ou_relier()


func _relier_au_lieu_de_regler() -> void:
	for nom: String in Pieces.REGLAGES[tenu.avant.type]:
		plan.regler(tenu.id, nom, tenu.avant[nom])
	plan.finir_geste()
	geste = Geste.RELIER
	tenu = {"geste": geste, "id": tenu.id, "port": "maneton"}
	aimant = _ou_relier()


func _lacher() -> void:
	if not _a_bouge and plan.pieces.has(tenu.get("id", "")):
		if geste in [Geste.DEPLACER, Geste.REGLER, Geste.RELIER] or (geste == Geste.TOURNER and Time.get_ticks_msec() - _pris_ms < CLIC_MS):
			_cliquer(tenu.id)
	match geste:
		Geste.POSER, Geste.DEPLACER:
			if souris_px.x < largeur_bande_px():
				for id: String in tenu.ids:
					plan.retirer(id)
			else:
				_accrocher(tenu.ids)
				if geste == Geste.POSER:
					_caler(tenu.id)
					_copier_le_calque(tenu.id)
			plan.finir_geste()
		Geste.REGLER, Geste.MANETON:
			plan.finir_geste()
		Geste.RELIER:
			if aimant:
				plan.relier(tenu.id, tenu.port, aimant.id, aimant.port)
			elif souris.distance_to(place_attache(tenu.id, tenu.port)) > 0.04:
				var dessus := _piece_sous(souris)
				if dessus != "" and dessus != tenu.id:
					refus = {"de": tenu.id, "port": tenu.port, "vers": dessus}
				elif not plan.ouvrir_tuyau(tenu.id, tenu.port, souris.x, souris.y):
					refus = {"de": tenu.id, "port": tenu.port, "vers": ""}
		Geste.CHOISIR:
			if _a_bouge:
				var r := cadre_choix()
				choisis.assign(plan.pieces.keys().filter(func(i: String) -> bool: return r.has_point(Pieces.position(plan.pieces[i]))))
			else:
				_ajouter_au_choix(_piece_sous(souris))
	geste = Geste.RIEN
	tenu = {}
	aimant = {}
	if mecanisme:
		mecanisme.main_piece = ""


## Un clic manœuvre ce qui a un levier, et pousse un balancier.
func _cliquer(id: String) -> void:
	var piece: Dictionary = plan.pieces[id]
	var nom: String = Pieces.COMMANDES.get(piece.type, "")
	if est_tringlee(id):
		# Le levier et sa manette bougent ensemble.
		var l: Dictionary = mecanisme.leviers[id]
		for manette: String in l.manettes:
			plan.regler(manette, "position", 0.0 if l.tenue > 0.5 else 1.0)
	elif nom != "":
		var bornes: Array = Pieces.REGLAGES[piece.type][nom]
		plan.regler(id, nom, bornes[1] if piece[nom] > 0.5 * (bornes[1] + bornes[2]) else bornes[2])
	elif mecanisme and mecanisme.balanciers.has(id):
		mecanisme.pousser_balancier(id)


func _retirer_sous_la_souris() -> void:
	if geste in [Geste.POSER, Geste.DEPLACER]:
		var ids: Array = tenu.ids
		for id: String in ids:
			plan.retirer(id)
		plan.finir_geste()
		geste = Geste.RIEN
		tenu = {}
		return
	_lacher()
	var vise := viser(souris, true)
	if vise:
		plan.retirer(vise.id)


func cadre_choix() -> Rect2:
	return Rect2(_coin, Vector2.ZERO).expand(souris)


## Maj et un clic : ajoute une pièce au choix, ou l'enlève.
func _ajouter_au_choix(id: String) -> void:
	if id == "":
		choisis.clear()
	elif id in choisis:
		choisis.erase(id)
	else:
		choisis.append(id)


## Lâcher n'importe où sur une pièce suffit : on prend son attache libre la plus proche qui convient.
func _ou_relier() -> Dictionary:
	var pres := _attache_pres(souris, PRES_AIMANT_PX, tenu)
	if pres:
		return pres
	var trouvee := {}
	var plus_pres := INF
	for id: String in plan.pieces:
		if not is_finite(_taille_si_dedans(id, souris)):
			continue
		for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
			if not plan.peut_relier(tenu.id, tenu.port, id, port):
				continue
			var ecart := place_attache(id, port).distance_to(souris) + (10.0 if _est_prise(id, port) else 0.0)
			if ecart < plus_pres:
				plus_pres = ecart
				trouvee = {"id": id, "port": port}
	return trouvee


func _est_prise(id: String, port: String) -> bool:
	return plan.liens.values().any(func(l: Dictionary) -> bool: return Plan._touche(l, id, port))


func _piece_sous(p: Vector2) -> String:
	var meilleure := ""
	var plus_petite := INF
	var ids := plan.pieces.keys()
	ids.reverse()
	for id: String in ids:
		var taille := _taille_si_dedans(id, p)
		if taille < plus_petite:
			plus_petite = taille
			meilleure = id
	return meilleure


## La main tient un point de la roue et le ramène sous la souris.
func _tenir_la_roue() -> void:
	mecanisme.main_piece = ""
	if geste != Geste.TOURNER or not mecanisme.axe_de.has(tenu.id):
		return
	var vise := (souris - Pieces.position(plan.pieces[tenu.id])).angle()
	_angle_pris += wrapf(vise - _angle_souris, -PI, PI)
	_angle_souris = vise
	var angle := _angle_axe(tenu.id)
	var retard := clampf(_angle_pris - angle, -GLISSE_RAD, GLISSE_RAD)
	_angle_pris = angle + retard
	mecanisme.main_piece = tenu.id
	mecanisme.main_vitesse_rad_s = retard * RAPPEL_MAIN_S


# --- Déplacer et accrocher ---

## Tout ce qui est sur le même axe se déplace ensemble. Ce qui est bridé suit.
func _deplacer(vers: Vector2) -> void:
	var piece: Dictionary = plan.pieces[tenu.id]
	if not tenu.has("groupe"):
		vers = _aimanter(tenu.ids, vers)
	var pas := vers - Pieces.position(piece)
	_garder_colle(func() -> void:
		for id: String in tenu.ids:
			var p := Pieces.position(plan.pieces[id]) + pas
			plan.deplacer(id, clampf(p.x, Pieces.AIRE.position.x, Pieces.AIRE.end.x), clampf(p.y, Pieces.AIRE.position.y, Pieces.AIRE.end.y)))


## Les places qui tombent juste attirent la pièce : même axe, dents qui se touchent, brides, foyer.
func _aimanter(ids: Array, vers: Vector2) -> Vector2:
	var id: String = ids[0]
	var piece: Dictionary = plan.pieces[id]
	var portee := PRES_AIMANT_PX * pixel_m()
	var type: String = piece.type
	var modele_la := _place_du_calque(type, vers)
	if modele_la.is_finite():
		return modele_la
	var autres := plan.pieces.keys().filter(func(i: String) -> bool: return not i in ids)
	if type in Pieces.TROUS:
		return _au_bord(vers)
	if type in Pieces.TOURNANTES:
		for autre: String in autres:
			var a: Dictionary = plan.pieces[autre]
			if a.type in Pieces.TOURNANTES and Pieces.position(a).distance_to(vers) < portee:
				return Pieces.position(a)
		for i: String in ids:
			if plan.pieces[i].type != "engrenage":
				continue
			for autre: String in autres:
				var a: Dictionary = plan.pieces[autre]
				if a.type != "engrenage":
					continue
				var bras := vers - Pieces.position(a)
				var juste := Pieces.rayon_m(plan.pieces[i]) + Pieces.rayon_m(a)
				if absf(bras.length() - juste) < portee and bras.length() > 0.0:
					return Pieces.position(a) + bras.normalized() * juste
	for autre: String in autres:
		var a: Dictionary = plan.pieces[autre]
		var place := vers
		if type == "foyer" and Pieces.est_chaudiere(a):
			place = Vector2(a.x, a.y - a.rayon_m - 0.5 * Pieces.FOYER_M.y)
		elif Pieces.est_chaudiere(piece) and a.type == "foyer":
			place = Vector2(a.x, a.y + piece.rayon_m + 0.5 * Pieces.FOYER_M.y)
		elif type == "tiroir" and a.type == "cylindre":
			place = Pieces.attache(plan, autre, "lumiere") + Pieces.dessus(Pieces.direction(plan, autre)) * 0.02
		elif type == "soupape" and Pieces.est_chaudiere(a):
			place = Vector2(a.x, a.y + a.rayon_m)
			if vers.distance_to(place) >= 2.0 * portee:
				place = Pieces.attache(plan, autre, "vapeur")
		if place != vers and vers.distance_to(place) < 2.0 * portee:
			return place
	return vers


## Le bord de ce qu'on voit, pour qu'une entrée ne parte pas hors de l'écran.
func _au_bord(p: Vector2) -> Vector2:
	var ecran := get_viewport().get_visible_rect().size
	var coin := _vers_plan(Vector2(largeur_bande_px(), BARRE_PX))
	var vue := Rect2(coin, Vector2.ZERO).expand(_vers_plan(ecran - Vector2(0.0, PIED_PX))).grow(-0.06)
	var a := Pieces.AIRE.intersection(vue)
	if not a.has_area():
		a = Pieces.AIRE
	var x := clampf(p.x, a.position.x, a.end.x)
	var y := clampf(p.y, a.position.y, a.end.y)
	var ecarts := [x - a.position.x, a.end.x - x, y - a.position.y, a.end.y - y]
	match ecarts.find(ecarts.min()):
		0: x = a.position.x
		1: x = a.end.x
		2: y = a.position.y
		3: y = a.end.y
	return Vector2(x, y)


## Un excentrique posé sur l'axe d'une manivelle se cale un peu en avance sur elle, et l'inverse.
## C'est un réglage de départ : avec le même angle, la vapeur entrerait au pire moment.
func _caler(id: String) -> void:
	if not plan.pieces.has(id):
		return
	var type: String = plan.pieces[id].type
	var autre_type: String = {"excentrique": "manivelle", "manivelle": "excentrique"}.get(type, "")
	for autre: String in _sur_le_meme_axe(id) if autre_type else []:
		if plan.pieces[autre].type == autre_type:
			var avance := Exemples.CALAGE_RAD if type == "excentrique" else -Exemples.CALAGE_RAD
			plan.regler(id, "phase_rad", plan.pieces[autre].phase_rad + avance)
			return


# --- Le modèle à calquer ---

func _comparer_au_calque() -> void:
	calque_faits = {}
	suite = {}
	if calque == null:
		return
	calque_total = calque.pieces.size() + calque.liens.size()
	for g: String in calque.pieces:
		for id: String in plan.pieces:
			if (plan.pieces[id].type == calque.pieces[g].type and not (geste == Geste.POSER and id == tenu.id)
					and Pieces.position(plan.pieces[id]).distance_to(Pieces.position(calque.pieces[g])) < CALQUE_JUSTE_M):
				calque_faits[g] = id
				break
	calque_etape = calque_faits.size()
	# D'abord relier ce qui est posé, puis la pièce suivante.
	for l: String in calque.liens:
		var lien: Dictionary = calque.liens[l]
		if calque_faits.has(lien.de) and calque_faits.has(lien.vers):
			var de: String = calque_faits[lien.de]
			var vers: String = calque_faits[lien.vers]
			if plan.liens.values().any(func(r: Dictionary) -> bool:
					return Plan._touche(r, de, lien.port_de) and Plan._touche(r, vers, lien.port_vers)):
				calque_etape += 1
			elif suite.is_empty():
				suite = {"lien": l, "de": de, "port_de": lien.port_de, "vers": vers, "port_vers": lien.port_vers}
	if suite:
		return
	var rang := ORDRE_CALQUE.size() + 1
	for g: String in calque.pieces:
		var ici := ORDRE_CALQUE.find(calque.pieces[g].type)
		ici = ORDRE_CALQUE.size() if ici < 0 else ici
		if not calque_faits.has(g) and ici < rang:
			rang = ici
			suite = {"piece": g}


func calque_fini() -> bool:
	return calque != null and suite.is_empty()


func _place_du_calque(type: String, vers: Vector2) -> Vector2:
	var trouvee := Vector2.INF
	if calque == null:
		return trouvee
	var plus_pres := PRES_CALQUE_PX * pixel_m()
	for g: String in calque.pieces:
		if calque.pieces[g].type == type and not calque_faits.has(g):
			var ecart := Pieces.position(calque.pieces[g]).distance_to(vers)
			if ecart < plus_pres:
				plus_pres = ecart
				trouvee = Pieces.position(calque.pieces[g])
	return trouvee


## Posée sur le modèle, une pièce prend ses réglages.
func _copier_le_calque(id: String) -> void:
	if calque == null or not plan.pieces.has(id):
		return
	for piece: Dictionary in calque.pieces.values():
		if piece.type == plan.pieces[id].type and Pieces.position(piece).distance_to(Pieces.position(plan.pieces[id])) < 1e-4:
			for nom: String in Pieces.REGLAGES[piece.type]:
				plan.regler(id, nom, piece[nom])
			return


## Une pièce posée contre l'attache d'une autre s'y relie toute seule.
func _accrocher(ids: Array) -> void:
	for id: String in ids:
		if not plan.pieces.has(id) or not plan.pieces[id].type in ["tiroir", "soupape"]:
			continue
		var port := "cylindre" if plan.pieces[id].type == "tiroir" else "entree"
		if Pieces.voisin(plan, id, port):
			continue
		var cible := _attache_pres(Pieces.attache(plan, id, port), Pieces.BRIDE_M / pixel_m(), {"id": id, "port": port})
		if cible:
			plan.relier(id, port, cible.id, cible.port)
		elif port == "entree":
			for autre: String in plan.pieces:
				var a: Dictionary = plan.pieces[autre]
				if Pieces.est_chaudiere(a) and Vector2(a.x, a.y + a.rayon_m).distance_to(Pieces.position(plan.pieces[id])) < Pieces.BRIDE_M:
					plan.relier(id, port, autre, "vapeur")


## Pendant ce changement, ce qui est bridé ou posé dessous garde sa place par rapport à son support.
func _garder_colle(changer: Callable) -> void:
	var colles: Array[Array] = []  # satellite, support, écart
	for lien: Dictionary in plan.liens.values():
		if lien.vers == "" or not lien.has("aire_m2") or not Pieces.est_bride(plan, lien):
			continue
		for sens: Array in [[lien.de, lien.port_de, lien.vers, lien.port_vers], [lien.vers, lien.port_vers, lien.de, lien.port_de]]:
			if plan.pieces[sens[0]].type in ["tiroir", "soupape"] and plan.pieces[sens[2]].type in ["cylindre", "chaudiere", "forgee"]:
				colles.append(sens)
	var foyers: Array[Array] = []
	for f: String in plan.pieces:
		for c: String in plan.pieces:
			if plan.pieces[f].type == "foyer" and Pieces.est_chaudiere(plan.pieces[c]) and Pieces.chauffe(plan.pieces[f], plan.pieces[c]):
				foyers.append([f, c, _sous(c) - Pieces.position(plan.pieces[f])])
	changer.call()
	for s: Array in colles:
		if tenu.id == s[0] or s[0] in tenu.get("ids", []):
			continue
		# Deux fois : en bougeant, un tiroir peut changer un peu de direction.
		for i in 2:
			var p := Pieces.position(plan.pieces[s[0]]) + Pieces.attache(plan, s[2], s[3]) - Pieces.attache(plan, s[0], s[1])
			plan.deplacer(s[0], p.x, p.y)
	for s: Array in foyers:
		if tenu.id != s[0] and not s[0] in tenu.get("ids", []):
			var p: Vector2 = _sous(s[1]) - s[2]
			plan.deplacer(s[0], p.x, p.y)


func _sous(chaudiere: String) -> Vector2:
	var c: Dictionary = plan.pieces[chaudiere]
	return Vector2(c.x, c.y - c.rayon_m)


# --- Régler ---

func valeur(id: String, nom: String) -> float:
	if plan.liens.has(id):
		return 2.0 * sqrt(plan.liens[id].aire_m2 / PI)
	if nom == "poids_kg":
		return largeur_poids_m(plan.pieces[id].poids_kg)
	if nom == "masse_kg":
		return largeur_marteau_m(plan.pieces[id].masse_kg)
	return plan.pieces[id][nom]


## La valeur que demande la souris.
func _demandee(id: String, nom: String) -> float:
	if plan.liens.has(id):
		return 0.3 * souris.y
	var piece: Dictionary = plan.pieces[id]
	var ici := souris - Pieces.position(piece)
	var u := Pieces.direction(plan, id)
	match nom:
		"feu":
			return (ici.y - FEU_BAS_M) * FEU_PAR_M
		"diametre_m":
			return 2.0 * absf(ici.dot(Pieces.dessus(u)))
		"course_m":
			return (ici.dot(u) - PISTON_M - 0.01) / 1.1
		"dents":
			return _dents_justes(id, 2.0 * ici.length() / Pieces.MODULE_M)
		"poids_kg":
			return 2.0 * absf(souris.x - poids(id).get_center().x)
		"pression_pa":
			return (ici.y - SOUPAPE_BASE_M) / SOUPAPE_M_PA
		"profondeur_m":
			return -ici.y / PUITS_ECHELLE
		"hauteur_m":
			return (ici.y - 0.04) / CHUTE_ECHELLE
		"longueur_m":
			return ici.distance_to(PENDULE) if piece.type == "balancier" else ici.y - SIFFLET_PIED_M
		"serrage":
			return ici.y / Pieces.LEVIER_COURSE_M + 0.5
		"position":
			return (130.0 - rad_to_deg((ici + Vector2(0.0, Pieces.MANETTE_PIED_M)).angle())) / 80.0
		"raideur_nm_rad":
			return pow(ici.length() / Pieces.Mouvement.rayon_ressort_m(1.0), 2.0)  # son rayon suit la racine de sa raideur
		"remonte_tours":
			return ici.x / CLE_M_PAR_TOUR
		"sens":
			return ici.x
		"contrepoids_kg":
			return (absf(ici.x) - CONTREPOIDS_BASE_M) / CONTREPOIDS_M_PAR_KG
		"trous":
			return (ici.length() - SIRENE_BASE_M) / SIRENE_M_PAR_TROU
		"etages":
			return (ici.y + Pieces.PILE_BAS_M - 0.03) / 0.004
		"masse_kg":
			return 2.0 * absf(ici.x - MARTEAU_X_M)
		"tours":
			return (ici.length() - LAMPE_BOBINE_M) / LAMPE_M_PAR_TOUR
		"ouverture":
			return 1.0 - clampf(ici.angle(), 0.0, 0.5 * PI) / (0.5 * PI)
	return absf(ici.y) if piece.type == "chaudiere" else ici.length()


## Une roue qu'on agrandit s'arrête un peu quand elle touche une voisine.
func _dents_justes(id: String, dents: float) -> float:
	for autre: String in plan.pieces:
		var a: Dictionary = plan.pieces[autre]
		if autre == id or a.type != "engrenage":
			continue
		var juste := 2.0 * (Pieces.position(a).distance_to(Pieces.position(plan.pieces[id])) - Pieces.rayon_m(a)) / Pieces.MODULE_M
		if absf(juste - dents) * 0.5 * Pieces.MODULE_M < 0.5 * PRES_AIMANT_PX * pixel_m():
			return juste
	return dents


func _regler(id: String, nom: String, nouvelle: float) -> void:
	if plan.liens.has(id):
		plan.regler(id, "aire_m2", PI * pow(0.5 * maxf(0.0, nouvelle), 2.0))
	elif nom == "poids_kg":
		plan.regler(id, nom, RHO_PLOMB_KG_M3 * pow(maxf(0.0, nouvelle), 3.0))
	elif nom == "masse_kg":
		plan.regler(id, nom, Machine.RHO_ACIER_KG_M3 * pow(maxf(0.0, nouvelle), 3.0))
	else:
		plan.regler(id, nom, nouvelle)


# --- Où sont les choses ---

func pixel_m() -> float:
	return 1.0 / transform.x.length()


func _cadrer() -> void:
	var ecran := get_viewport().get_visible_rect().size
	var bande := largeur_bande_px()
	var haut := ecran.y - BARRE_PX - PIED_PX
	var px_par_m := minf((ecran.x - bande) / VUE_DEPART.size.x, haut / VUE_DEPART.size.y) * _zoom
	_centre = _centre.clamp(Pieces.AIRE.position, Pieces.AIRE.end)
	transform = Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m),
			Vector2(0.5 * (ecran.x + bande), BARRE_PX + 0.5 * haut) + Vector2(-_centre.x, _centre.y) * px_par_m)


func _vers_plan(pixel: Vector2) -> Vector2:
	_cadrer()
	return transform.affine_inverse() * pixel


## La molette fait défiler la bande si la souris est dessus, et zoome sinon.
func _rouler(cran: float) -> void:
	if souris_px.x < largeur_bande_px():
		defile_px -= cran * 0.5 * case_px()
		_ranger_les_cases()
	else:
		_zoomer(pow(1.15, cran))


## Le point sous la souris reste sous la souris.
func _zoomer(facteur: float) -> void:
	_zoom = clampf(_zoom * facteur, ZOOM_MIN, ZOOM_MAX)
	_centre += souris - _vers_plan(souris_px)
	souris = _vers_plan(souris_px)


func groupes() -> Array:
	var tous := GROUPES.duplicate()
	if pieces_du_joueur():
		tous.append(["Mes pièces", pieces_du_joueur()])
	return tous


## Hauteur d'une case.
func case_px() -> float:
	var hauteur := 0.0
	for g: Array in groupes():
		hauteur += TITRE + ceilf(g[1].size() / float(BANDE_COLONNES))
	return clampf(get_viewport().get_visible_rect().size.y / hauteur, CASE_MIN_PX, CASE_MAX_PX)


## Place chaque titre et chaque case : {titre ou cle, rect}.
func _ranger_les_cases() -> void:
	var cote := case_px()
	var large := cote * CASE_ALLONGEE
	_cases.clear()
	var y := 0.0
	for g: Array in groupes():
		_cases.append({"titre": g[0], "rect": Rect2(0.0, y, large * BANDE_COLONNES, TITRE * cote)})
		y += TITRE * cote
		for i: int in g[1].size():
			_cases.append({"cle": g[1][i], "rect": Rect2(large * (i % BANDE_COLONNES), y + cote * (i / BANDE_COLONNES), large, cote)})
		y += cote * ceilf(g[1].size() / float(BANDE_COLONNES))
	defile_px = clampf(defile_px, 0.0, maxf(0.0, y - get_viewport().get_visible_rect().size.y))
	for c in _cases:
		c.rect.position.y -= defile_px


func cases() -> Array[Dictionary]:
	var pour: Array = [get_viewport().get_visible_rect().size, pieces_du_joueur()]
	if pour != _cases_pour:
		_cases_pour = pour
		_ranger_les_cases()
	return _cases


func largeur_bande_px() -> float:
	return case_px() * CASE_ALLONGEE * BANDE_COLONNES


func case_de(cle: String) -> Rect2:
	for c in cases():
		if c.get("cle", "") == cle:
			return c.rect
	return Rect2()


func case_sous(pixel: Vector2) -> String:
	for c in cases():
		if c.has("cle") and c.rect.has_point(pixel):
			return c.cle
	return ""


func _angle_axe(id: String) -> float:
	return mecanisme.axes.angle_rad[mecanisme.axe_de[id]] if mecanisme and mecanisme.axe_de.has(id) else 0.0


## Où se trouve une attache en ce moment, manivelles et tiges en mouvement comprises.
func place_attache(id: String, port: String) -> Vector2:
	if port == "tige" and plan.pieces[id].type in ["cylindre", "pompe"]:
		return Pieces.position(plan.pieces[id]) + Pieces.direction(plan, id) * crosse_m(id)
	return Pieces.attache(plan, id, port, _angle_axe(id))


## Du fond du cylindre à la face du piston.
func piston_m(id: String) -> float:
	var etat: Dictionary = mecanisme.cylindres.get(id, mecanisme.pompes.get(id, {}))
	return Machine.VOLUME_MORT * plan.pieces[id].course_m + etat.get("course_faite_m", 0.0)


## Du fond du cylindre au bout de la tige.
func crosse_m(id: String) -> float:
	return piston_m(id) + plan.pieces[id].course_m + Pieces.TIGE_M


static func largeur_poids_m(poids_kg: float) -> float:
	return pow(poids_kg / RHO_PLOMB_KG_M3, 1.0 / 3.0)


static func largeur_marteau_m(masse_kg: float) -> float:
	return pow(masse_kg / Machine.RHO_ACIER_KG_M3, 1.0 / 3.0)


func poids(id: String) -> Rect2:
	var piece: Dictionary = plan.pieces[id]
	var largeur := largeur_poids_m(piece.poids_kg)
	var monte := 0.0
	var cote := 1.0
	if mecanisme and mecanisme.treuils.has(id):
		monte = mecanisme.hauteur_poids_m(id)
		cote = -1.0 if mecanisme.treuils[id].corde_m < 0.0 else 1.0
	return Rect2(piece.x + cote * Machine.TAMBOUR_M - 0.5 * largeur, piece.y - POIDS_SOUS_TAMBOUR_M + monte,
			largeur, POIDS_APLATI * largeur)


## Le tracé d'un lien, d'une attache à l'autre.
func trace(lien: Dictionary) -> PackedVector2Array:
	var a := place_attache(lien.de, lien.port_de)
	var b := place_attache(lien.vers, lien.port_vers) if lien.vers != "" else Vector2(lien.x, lien.y)
	return coudes(a, b, plan.nature(lien.de, lien.port_de))


static func coudes(a: Vector2, b: Vector2, nature: String) -> PackedVector2Array:
	if nature in DIRECTS or a.distance_to(b) < Pieces.BRIDE_M:
		return PackedVector2Array([a, b])
	# Le tuyau part à plat du point le plus haut, puis descend.
	var coude := Vector2(b.x, a.y) if a.y >= b.y else Vector2(a.x, b.y)
	return PackedVector2Array([a, coude, b])


static func milieu(points: PackedVector2Array) -> Vector2:
	var plus_long := 0
	for i in points.size() - 1:
		if points[i].distance_to(points[i + 1]) > points[plus_long].distance_to(points[plus_long + 1]):
			plus_long = i
	return 0.5 * (points[plus_long] + points[plus_long + 1])


## L'attache la plus proche. Avec un départ : seulement celles qui peuvent s'y relier.
func _attache_pres(p: Vector2, portee_px: float, depart := {}) -> Dictionary:
	var trouvee := {}
	var plus_pres := portee_px * pixel_m()
	for id: String in plan.pieces:
		for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
			if depart and not plan.peut_relier(depart.id, depart.port, id, port):
				continue
			if not depart and plan.nature(id, port) == "tourne":
				continue
			var ecart := place_attache(id, port).distance_to(p)
			if not depart and ecart > PRES_PRISE_PX * pixel_m() and _est_prise(id, port):
				continue
			if ecart < plus_pres:
				plus_pres = ecart
				trouvee = {"id": id, "port": port}
	return trouvee


## Les points qu'on tire pour régler une pièce.
func poignees(id: String) -> Dictionary:
	if not plan.pieces.has(id):
		return {}
	var piece: Dictionary = plan.pieces[id]
	var ici := Pieces.position(piece)
	var de_biais := Vector2.from_angle(-0.25 * PI)
	match piece.type:
		"cylindre", "pompe":
			var u := Pieces.direction(plan, id)
			var bout: float = 1.1 * piece.course_m + PISTON_M + 0.01
			return {"course_m": ici + u * bout + Pieces.dessus(u) * 0.5 * piece.diametre_m,
					"diametre_m": ici + u * 0.55 * bout - Pieces.dessus(u) * 0.5 * piece.diametre_m}
		"volant", "poulie", "roue_pales", "aiguille":
			return {"rayon_m": ici + de_biais * piece.rayon_m}
		"embrayage":
			var points := {"rayon_m": ici + de_biais * piece.rayon_m}
			if not est_tringlee(id):
				points.serrage = ici + levier_m(piece, piece.serrage)
			return points
		"frein":
			return {} if est_tringlee(id) else {"serrage": ici + levier_m(piece, piece.serrage)}
		"trou_levier":
			return {"position": ici + bout_manette_m(piece.position)}
		"ressort":
			return {"raideur_nm_rad": ici + de_biais * Pieces.rayon_m(piece), "remonte_tours": ici + Vector2(piece.remonte_tours * CLE_M_PAR_TOUR, cle_y_m(piece))}
		"cliquet":
			return {"sens": ici + Vector2(0.03 * piece.sens, CLIQUET_HAUT_M)}
		"balancier":
			return {"longueur_m": ici + bout_balancier_m(id)}
		"regulateur":
			return {"contrepoids_kg": ici + Vector2(-CONTREPOIDS_BASE_M - piece.contrepoids_kg * CONTREPOIDS_M_PAR_KG, MANCHON_Y_M)}
		"sirene":
			return {"trous": ici + de_biais * (SIRENE_BASE_M + piece.trous * SIRENE_M_PAR_TROU)}
		"pile":
			return {"etages": ici + Vector2(0.03, Pieces.hauteur_pile_m(piece) - Pieces.PILE_BAS_M)}
		"engrenage":
			return {"dents": ici + de_biais * Pieces.rayon_m(piece)}
		"chaudiere":
			return {"rayon_m": ici + Vector2(0.06, piece.rayon_m)}
		"treuil":
			var p := poids(id)
			return {"poids_kg": Vector2(p.end.x, p.get_center().y)}
		"soupape":
			return {"pression_pa": ici + Vector2(0.0, SOUPAPE_BASE_M + piece.pression_pa * SOUPAPE_M_PA)}
		"puits":
			return {"profondeur_m": ici + Vector2(0.0, -piece.profondeur_m * PUITS_ECHELLE)}
		"foyer":
			return {"feu": ici + Vector2(0.1, FEU_BAS_M + piece.feu / FEU_PAR_M)}
		"trou_chute":
			return {"hauteur_m": ici + Vector2(0.0, 0.04 + piece.hauteur_m * CHUTE_ECHELLE)}
		"sifflet":
			return {"longueur_m": ici + Vector2(0.0, SIFFLET_PIED_M + piece.longueur_m)}
		"marteau":
			return {"masse_kg": ici + Vector2(MARTEAU_X_M + 0.5 * largeur_marteau_m(piece.masse_kg), marteau_m(id) + 0.03)}
		"lampe", "dynamo":
			return {"tours": ici + de_biais * (LAMPE_BOBINE_M + piece.tours * LAMPE_M_PAR_TOUR)}
		"robinet":
			return {} if est_tringlee(id) else {"ouverture": ici + Vector2.from_angle((1.0 - piece.ouverture) * 0.5 * PI) * LEVIER_M}
	return {}


## Le levier d'un frein est à gauche, celui d'un embrayage à droite : ils tiennent sur le même axe.
static func levier_m(piece: Dictionary, serrage: float) -> Vector2:
	var x := Pieces.rayon_m(piece) + Pieces.LEVIER_ECART_M
	return Vector2(-x if piece.type == "frein" else x, (serrage - 0.5) * Pieces.LEVIER_COURSE_M)


static func bout_manette_m(position: float) -> Vector2:
	return Vector2(0.0, -Pieces.MANETTE_PIED_M) + Vector2.from_angle(Pieces.manette_rad(position)) * MANETTE_M


static func cle_y_m(piece: Dictionary) -> float:
	return Pieces.rayon_m(piece) + CLE_Y_M


## Une manette tient son levier : c'est elle qu'on règle.
func est_tringlee(id: String) -> bool:
	return mecanisme != null and mecanisme.leviers.has(id) and not mecanisme.leviers[id].manettes.is_empty()


func bout_balancier_m(id: String) -> Vector2:
	var angle: float = mecanisme.balanciers[id].angle_rad if mecanisme and mecanisme.balanciers.has(id) else 0.0
	return PENDULE + Vector2.from_angle(angle - 0.5 * PI) * plan.pieces[id].longueur_m


## Le bas du marteau, sous l'axe de sa came.
func marteau_m(id: String) -> float:
	var leve: float = mecanisme.marteaux[id].hauteur_m if mecanisme and mecanisme.marteaux.has(id) else 0.0
	return MARTEAU_BAS_M + leve


## Ce que la souris prendrait ici.
func viser(p: Vector2, pour_retirer := false) -> Dictionary:
	if souris_px.x < largeur_bande_px() or souris_px.y < BARRE_PX:
		return {}
	var px := pixel_m()
	var bord := PRES_BORD_PX * px
	if not pour_retirer:
		var attache := _attache_pres(p, PRES_ATTACHE_PX)
		# Au milieu d'une toute petite pièce, c'est elle qu'on veut prendre.
		if attache and place_attache(attache.id, attache.port).distance_to(p) <= Pieces.position(plan.pieces[attache.id]).distance_to(p):
			return {"geste": Geste.RELIER, "id": attache.id, "port": attache.port}
		var poignee := _poignee_pres(p)
		if poignee:
			return poignee
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if piece.type in ["manivelle", "excentrique"] and place_attache(id, "maneton").distance_to(p) < PRES_ATTACHE_PX * px:
			return {"geste": Geste.MANETON, "id": id}
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		var points := trace(lien)
		if lien.has("aire_m2") and points.size() > 2 and milieu(points).distance_to(p) < PRES_ATTACHE_PX * px:
			return {"geste": Geste.REGLER, "id": id, "nom": "aire_m2"}
	var ids := plan.pieces.keys()
	ids.reverse()
	for id: String in ids:
		var nom := _bord_vise(id, p, bord)
		if nom != "":
			return {"geste": Geste.REGLER, "id": id, "nom": nom}
	var meilleure := _piece_sous(p)
	if meilleure != "":
		var piece: Dictionary = plan.pieces[meilleure]
		if piece.type in Pieces.TOURNANTES:
			var ecart := Pieces.position(piece).distance_to(p)
			if Pieces.rayon_m(piece) > ROUE_MIN_M and ecart > MOYEU * Pieces.rayon_m(piece) and not pour_retirer:
				return {"geste": Geste.TOURNER, "id": meilleure}
			return {"geste": Geste.DEPLACER, "id": meilleure, "ids": _sur_le_meme_axe(meilleure)}
		return {"geste": Geste.DEPLACER, "id": meilleure, "ids": [meilleure]}
	for id: String in plan.liens:
		var points := trace(plan.liens[id])
		for i in points.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1]).distance_to(p) < bord:
				return {"geste": Geste.RIEN if pour_retirer else Geste.VUE, "id": id}
	return {}


func _poignee_pres(p: Vector2) -> Dictionary:
	var trouvee := {}
	var plus_pres := PRES_POIGNEE_PX * pixel_m()
	for id: String in plan.pieces:
		var points := poignees(id)
		for nom: String in points:
			var ecart: float = points[nom].distance_to(p)
			if ecart < plus_pres:
				plus_pres = ecart
				trouvee = {"geste": Geste.REGLER, "id": id, "nom": nom}
	return trouvee


func _sur_le_meme_axe(id: String) -> Array:
	var ici := Pieces.position(plan.pieces[id])
	var ids := [id]
	for autre: String in plan.pieces:
		var a: Dictionary = plan.pieces[autre]
		if autre != id and a.type in Pieces.TOURNANTES and Pieces.position(a).distance_to(ici) < Pieces.MEME_AXE_M:
			ids.append(autre)
	return ids


## Le réglage dont le bord est sous la souris, ou rien.
func _bord_vise(id: String, p: Vector2, bord: float) -> String:
	var piece: Dictionary = plan.pieces[id]
	var ici := p - Pieces.position(piece)
	match piece.type:
		"cylindre", "pompe":
			var u := Pieces.direction(plan, id)
			var x := ici.dot(u)
			var y := absf(ici.dot(Pieces.dessus(u)))
			var bout: float = 1.1 * piece.course_m + PISTON_M + 0.01
			if y < 0.5 * piece.diametre_m + bord and absf(x - bout) < bord:
				return "course_m"
			if x > 0.0 and x < bout and absf(y - 0.5 * piece.diametre_m) < bord:
				return "diametre_m"
		"volant", "poulie", "roue_pales", "embrayage", "aiguille":
			return "rayon_m" if absf(ici.length() - piece.rayon_m) < bord else ""
		"engrenage":
			return "dents" if absf(ici.length() - Pieces.rayon_m(piece)) < bord else ""
		"chaudiere":
			if absf(ici.x) < 0.5 * Pieces.longueur_chaudiere_m(piece) and absf(absf(ici.y) - piece.rayon_m) < bord:
				return "rayon_m"
		"treuil":
			return "poids_kg" if poids(id).grow(bord).has_point(p) else ""
		"soupape":
			var haut: float = SOUPAPE_BASE_M + piece.pression_pa * SOUPAPE_M_PA
			return "pression_pa" if ici.distance_to(Vector2(0.0, haut)) < 1.5 * bord else ""
		"puits":
			return "profondeur_m" if absf(ici.x) < 0.06 and absf(ici.y + piece.profondeur_m * PUITS_ECHELLE) < bord else ""
		"foyer":
			return "feu" if Rect2(-0.13, -0.045, 0.26, 0.10).has_point(ici) else ""
	return ""


## La taille de la pièce si la souris est dessus, infinie sinon : la plus petite se prend d'abord.
func _taille_si_dedans(id: String, p: Vector2) -> float:
	var piece: Dictionary = plan.pieces[id]
	var ici := p - Pieces.position(piece)
	var u := Pieces.direction(plan, id)
	var x := ici.dot(u)
	var y := ici.dot(Pieces.dessus(u))
	match piece.type:
		"cylindre", "pompe":
			var bout: float = 1.1 * piece.course_m + PISTON_M
			return bout if x > -0.03 and x < bout and absf(y) < 0.5 * piece.diametre_m else INF
		"tiroir":
			return 0.05 if x > -0.17 and x < 0.08 and absf(y) < 0.025 else INF
		"chaudiere", "forgee":
			return 0.3 if absf(ici.x) < 0.5 * Pieces.longueur_chaudiere_m(piece) and absf(ici.y) < piece.rayon_m else INF
		"foyer":
			return 0.25 if absf(ici.x) < 0.5 * Pieces.FOYER_M.x and absf(ici.y) < 0.5 * Pieces.FOYER_M.y else INF
		"soupape":
			return 0.04 if absf(ici.x) < 0.03 and ici.y > -0.01 and ici.y < 0.1 else INF
		"robinet":
			return 0.05 if Rect2(-0.045, -0.025, 0.09, 0.05).has_point(ici) else INF
		"sifflet":
			return 0.04 if Rect2(-0.025, -0.005, 0.05, SIFFLET_PIED_M + piece.longueur_m + 0.01).has_point(ici) else INF
		"marteau":
			var demi := 0.5 * largeur_marteau_m(piece.masse_kg)
			if Rect2(MARTEAU_X_M - demi, marteau_m(id), 2.0 * demi, 0.06).has_point(ici):
				return 0.06
		"lampe":
			if ici.distance_to(Vector2(0.0, -0.33)) < 0.05:
				return 0.05
		"balancier":
			if ici.distance_to(bout_balancier_m(id)) < 0.04:
				return 0.04
		"regulateur":
			if Rect2(-0.1, 0.0, 0.2, 0.27).has_point(ici):
				return 0.05
		"pile":
			return 0.06 if Rect2(-0.035, -Pieces.PILE_BAS_M, 0.07, Pieces.hauteur_pile_m(piece)).has_point(ici) else INF
		"interrupteur":
			return 0.045 if Rect2(-0.045, -0.03, 0.09, 0.08).has_point(ici) else INF
		"puits":
			return 0.2 if absf(ici.x) < 0.06 and ici.y < 0.02 and ici.y > -piece.profondeur_m * PUITS_ECHELLE else INF
	var rayon := maxf(0.035, Pieces.rayon_m(piece))
	return rayon if ici.length() < rayon else INF
