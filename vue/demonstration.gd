extends "res://vue/plan.gd"
## Ce que fait une pièce, montré : une petite machine marche au ralenti dans le haut de la fiche.
## La pièce est en pleine lumière, le reste est estompé, des points suivent ce qui entre et ce qui sort.
## C'est une vraie simulation, comme celle du plan.

const Exemples := preload("res://sim/exemples.gd")

const RALENTI := 0.25  # un volant à 6 tours par seconde ne se lit pas
const VITESSES := {"soupape": 1.0, "foyer": 0.5, "trou_charbon": 0.5, "trou_fumee": 0.5, "robinet": 1.0, "sifflet": 1.0,
		"balancier": 1.0, "aiguille": 1.0, "horloge": 1.0, "ressort": 0.5, "cliquet": 0.5, "pile": 1.0, "ampoule": 1.0, "interrupteur": 1.0, "trou_fil": 1.0, "lampadaire": 1.0}  # là, rien ne tourne vite
const DEJA_LANCEE_S := {"lampe": 3.0, "roue_a_eau": 3.0, "roue_a_vapeur": 3.0, "dynamo": 3.0, "courant_au_loin": 3.0, "sirene": 3.0}  # une lampe met du temps à s'allumer
const DUREE_S := 10.0  # de simulation, puis on recommence : un poids finit par être en haut
const ESTOMPE := 0.66
const PROPORTION := 0.72  # hauteur sur largeur

## Ce que le cadre montre, en mètres.
const CADRES := {
	"foyer": Rect2(-1.5, 0.15, 1.05, 0.72), "chaudiere": Rect2(-1.45, 0.1, 1.1, 0.75),
	"tiroir": Rect2(-0.95, -0.22, 0.75, 0.52), "cylindre": Rect2(-0.95, -0.35, 1.15, 0.8),
	"manivelle": Rect2(-0.85, -0.38, 1.25, 0.76), "excentrique": Rect2(-0.9, -0.24, 1.05, 0.5),
	"volant": Rect2(-1.0, -0.42, 1.45, 0.95), "trou_axe": Rect2(-1.0, -0.42, 1.45, 0.95),
	"soupape": Rect2(-0.5, -0.34, 1.0, 0.7), "engrenage": Rect2(-0.36, -0.33, 0.72, 0.5),
	"pompe": Rect2(-0.4, -1.32, 1.75, 1.22), "puits": Rect2(-0.4, -1.32, 1.75, 1.22),
	"poulie": Rect2(-0.8, -1.28, 2.25, 1.64), "treuil": Rect2(-0.95, -1.28, 2.25, 1.64),
	"trou_eau": Rect2(-0.35, -0.75, 1.4, 0.98), "trou_charbon": Rect2(-1.5, 0.1, 1.0, 0.72),
	"trou_fumee": Rect2(-1.35, 0.15, 1.1, 0.78),
	"roue_pales": Rect2(-0.4, -0.42, 1.65, 1.15), "lampe": Rect2(-0.4, -0.42, 1.1, 0.8), "trou_chute": Rect2(-0.4, -0.42, 1.65, 1.15),
	"robinet": Rect2(-1.0, -0.3, 1.4, 1.0), "sifflet": Rect2(-0.4, 0.15, 0.9, 0.55), "marteau": Rect2(-0.5, -0.64, 1.1, 0.8),
	"roue_a_eau": Rect2(-0.45, -0.75, 1.75, 1.55), "marmite_qui_siffle": Rect2(-1.5, -0.45, 2.0, 1.3), "roue_a_vapeur": Rect2(-1.5, -0.5, 2.25, 1.35),
	"embrayage": Rect2(-0.8, -1.28, 2.25, 1.64), "ressort": Rect2(-0.24, -0.23, 0.48, 0.4), "cliquet": Rect2(-0.24, -0.23, 0.48, 0.4),
	"frein": Rect2(-0.6, -0.42, 1.1, 0.8), "balancier": Rect2(0.04, 0.2, 0.32, 0.23), "aiguille": Rect2(-0.38, 0.1, 0.76, 0.54), "trou_levier": Rect2(-0.6, -0.42, 1.1, 0.8), "trou_fil": Rect2(-0.6, -0.72, 1.2, 0.42), "lampadaire": Rect2(-1.35, -0.95, 2.7, 1.9), "roue": Rect2(-1.5, -0.85, 2.7, 1.9), "chariot_a_vapeur": Rect2(-1.5, -0.85, 2.7, 1.9), "plateau": Rect2(-1.5, -0.95, 5.0, 2.0), "chariot_a_plateau": Rect2(-1.5, -0.95, 5.0, 2.0), "rateau": Rect2(-2.0, -0.85, 3.2, 1.9), "tracteur_a_rateau": Rect2(-2.0, -0.85, 3.2, 1.9), "centrale": Rect2(-1.5, -0.45, 2.1, 1.35), "treuil_a_vapeur": Rect2(-1.5, -1.28, 2.5, 2.2), "regulateur": Rect2(-0.95, -0.45, 1.4, 1.0),
	"sirene": Rect2(-0.1, -0.3, 0.9, 0.65), "pile": Rect2(-0.4, -0.12, 0.8, 0.45), "ampoule": Rect2(-0.4, -0.12, 0.8, 0.45),
	"interrupteur": Rect2(-0.4, -0.12, 0.8, 0.45), "dynamo": Rect2(-1.25, -0.6, 2.3, 1.4),
	"horloge": Rect2(-0.65, -0.75, 1.5, 1.35), "marteau_a_ressort": Rect2(-0.6, -0.42, 1.1, 0.8), "pile_et_moteur": Rect2(-0.95, -1.1, 1.6, 1.7),
	"courant_au_loin": Rect2(-1.25, -0.65, 2.4, 1.5), "machine_reglee": Rect2(-1.5, -0.45, 1.9, 1.3),
	"moteur_serre": Rect2(-1.0, -0.45, 1.45, 1.0), "moteur": Rect2(-1.5, -0.45, 1.9, 1.3), "avec_marteau": Rect2(-1.5, -0.75, 1.9, 1.6),
}

var _type := ""
var _duree_s := 0.0
var _cadre_px := Rect2()


func _ready() -> void:
	bleu = MondeBleu.new()
	monde = bleu
	hide()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(bleu):
		bleu.free()


func _survole(_id: String, _nom := "") -> bool:
	return false


func _process(_delta: float) -> void:
	if _type != "":
		queue_redraw()


static func connait(type: String) -> bool:
	return CADRES.has(type) or type in MondeBleu.MODELES


## Une pièce, ou un des modèles. Vide : plus rien.
func montrer(type: String) -> void:
	if type == _type:
		return
	_type = type
	visible = _type != ""
	if visible:
		_recommencer()


## Où dessiner, en pixels, dans le repère de ce node.
func placer(cadre: Rect2) -> void:
	_cadre_px = cadre


func _recommencer() -> void:
	bleu.plan = bleu.modele(_type) if _type in MondeBleu.MODELES else Exemples.demonstration(_type)
	bleu.remettre_a_zero()
	plan = bleu.plan
	mecanisme = bleu.mecanisme
	for i in roundi(60.0 * DEJA_LANCEE_S.get(_type, 0.0)):
		mecanisme.avancer(1.0 / 60.0)
	_duree_s = 0.0
	_chemin.clear()
	_bouffees.clear()
	_en_attente.clear()


func _physics_process(delta: float) -> void:
	if _type == "":
		return
	var dt_s: float = delta * VITESSES.get(_type, RALENTI)
	_duree_s += dt_s
	if _duree_s > DUREE_S:
		_recommencer()
	mecanisme.avancer(dt_s)
	_souffler(dt_s)
	for id: String in plan.liens:
		_chemin[id] = _chemin.get(id, 0.0) + _vitesse_m_s(id, dt_s) * delta


# --- Dessin ---

func _draw() -> void:
	if _type == "":
		return
	# Rien ne déborde du cadre.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, _cadre_px)
	RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
	_repere_ecran()
	draw_rect(_cadre_px, FOND)
	var vue: Rect2 = CADRES.get(_type, MondeBleu.VUE_DEPART)
	var px_par_m := minf(_cadre_px.size.x / vue.size.x, _cadre_px.size.y / vue.size.y)
	var centre := vue.get_center()
	_base = Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m), _cadre_px.get_center() + Vector2(-centre.x, centre.y) * px_par_m)
	_px = 1.0 / px_par_m
	_repere(Transform2D.IDENTITY)
	_machine()
	if not _type in MondeBleu.MODELES:
		_repere_ecran()
		draw_rect(_cadre_px, Color(FOND, ESTOMPE))
		_repere(Transform2D.IDENTITY)
		_mettre_en_avant()
	_dessiner_bouffees()
	_repere_ecran()


func _repere_ecran() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _mettre_en_avant() -> void:
	var siennes: Array = plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == _type)
	var liens: Array = plan.liens.keys().filter(func(id: String) -> bool:
		return plan.liens[id].de in siennes or plan.liens[id].vers in siennes)
	for id: String in liens:
		if plan.nature(plan.liens[id].de, plan.liens[id].port_de) not in ["pousse", "tourne"]:
			_lien(id)
			_points(id, _chemin.get(id, 0.0))
	for id: String in siennes:
		_dessiner(id)
	for id: String in liens:
		if plan.nature(plan.liens[id].de, plan.liens[id].port_de) in ["pousse", "tourne"]:
			_lien(id)
