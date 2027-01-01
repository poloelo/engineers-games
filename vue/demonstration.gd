extends "res://vue/plan.gd"
## Ce que fait une pièce, montré : une petite machine marche au ralenti, dans la fiche.
## La pièce est en pleine lumière, le reste est estompé, des points suivent ce qui entre et ce qui sort.
## C'est une vraie simulation, comme celle du plan.

const Exemples := preload("res://sim/exemples.gd")

const RALENTI := 0.25  # un volant à 6 tours par seconde ne se lit pas
const VITESSES := {"soupape": 1.0, "foyer": 0.5, "trou_charbon": 0.5, "trou_fumee": 0.5}  # là, rien ne tourne vite
const DUREE_S := 10.0  # de simulation, puis on recommence : un poids finit par être en haut
const ESTOMPE := 0.66
const PAS_POINTS_M := 0.05

## Ce que le cadre montre, en mètres.
const CADRES := {
	"foyer": Rect2(-1.5, 0.15, 1.05, 0.72), "chaudiere": Rect2(-1.45, 0.1, 1.1, 0.75),
	"tiroir": Rect2(-0.95, -0.22, 0.75, 0.52), "cylindre": Rect2(-0.95, -0.35, 1.15, 0.8),
	"manivelle": Rect2(-0.85, -0.38, 1.25, 0.76), "excentrique": Rect2(-0.9, -0.24, 1.05, 0.5),
	"volant": Rect2(-1.0, -0.42, 1.45, 0.95), "trou_axe": Rect2(-1.0, -0.42, 1.45, 0.95),
	"soupape": Rect2(-0.5, -0.34, 1.0, 0.7), "engrenage": Rect2(-0.36, -0.33, 0.72, 0.5),
	"pompe": Rect2(-0.4, -1.32, 1.75, 1.22), "puits": Rect2(-0.4, -1.32, 1.75, 1.22),
	"poulie": Rect2(-0.8, -1.28, 2.25, 1.64), "treuil": Rect2(-0.95, -1.28, 2.25, 1.64),
	"trou_eau": Rect2(-0.35, -0.75, 1.4, 0.98), "trou_charbon": Rect2(-2.05, -0.1, 1.45, 0.95),
	"trou_fumee": Rect2(-1.4, 0.15, 1.5, 1.2), "exemple": Rect2(-1.5, -1.3, 2.9, 2.05),
}

var taille := Vector2.ZERO  ## Du dessin, en pixels.

var _type := ""
var _duree_s := 0.0
var _chemin := {}  # lien -> de combien ses points ont avancé, en mètres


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
	if is_visible_in_tree():
		queue_redraw()


## Une pièce sans machine, comme un lien ou la feuille blanche, ne montre rien.
func montrer(type: String) -> void:
	if type == _type:
		return
	_type = type if CADRES.has(type) else ""
	visible = _type != ""
	if visible:
		_recommencer()


func _recommencer() -> void:
	bleu.plan = Exemples.demonstration(_type)
	bleu.remettre_a_zero()
	plan = bleu.plan
	mecanisme = bleu.mecanisme
	_duree_s = 0.0
	_chemin.clear()
	_bouffees.clear()
	_en_attente.clear()


func _physics_process(delta: float) -> void:
	if _type == "" or not is_visible_in_tree():
		return
	var dt_s: float = delta * VITESSES.get(_type, RALENTI)
	_duree_s += dt_s
	if _duree_s > DUREE_S:
		_recommencer()
	mecanisme.avancer(dt_s)
	_souffler(dt_s)
	for id: String in plan.liens:
		_chemin[id] = _chemin.get(id, 0.0) + _vitesse_m_s(id, dt_s) * delta


## À quelle vitesse les points avancent, de « de » vers « vers ». Elle suit le débit simulé ; sans débit, ils s'arrêtent.
func _vitesse_m_s(id: String, dt_s: float) -> float:
	var lien: Dictionary = plan.liens[id]
	var debit := 0.0
	match plan.nature(lien.de, lien.port_de):
		"gaz":
			debit = 60.0 * mecanisme.gaz.debit_kg[mecanisme.tuyaux[id].passage] / dt_s
		"eau":
			var pompe: String = lien.de if mecanisme.pompes.has(lien.de) else lien.vers
			if mecanisme.pompes.has(pompe):
				var port: String = lien.port_de if pompe == lien.de else lien.port_vers
				debit = 0.6 * mecanisme.pompes[pompe].debit_kg / dt_s
				debit *= 1.0 if (port == "refoulement") == (pompe == lien.de) else -1.0
		"charbon", "fumee":
			var foyer: String = lien.de if mecanisme.foyers.has(lien.de) else lien.vers
			if mecanisme.foyers.has(foyer):
				debit = mecanisme.foyers[foyer].puissance_w / Mecanisme.CHARBON_J_KG * 300.0
				var sort := plan.nature(lien.de, lien.port_de) == "fumee"
				debit *= 1.0 if sort == (foyer == lien.de) else -1.0
	return clampf(debit, -0.35, 0.35)


# --- Dessin ---

func _draw() -> void:
	if _type == "":
		return
	var cadre := Rect2(Vector2.ZERO, taille)
	# Rien ne déborde du cadre.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, cadre)
	RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
	_repere_ecran()
	draw_rect(cadre, FOND)
	_base = _cadrer()
	_px = 1.0 / _base.x.length()
	_repere(Transform2D.IDENTITY)
	_machine()
	if _type != "exemple":
		_repere_ecran()
		draw_rect(cadre, Color(FOND, ESTOMPE))
		_repere(Transform2D.IDENTITY)
		_mettre_en_avant()
	_dessiner_bouffees()
	_repere_ecran()
	draw_rect(cadre.grow(-0.5), FIN, false, 1.0)


func _repere_ecran() -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _cadrer() -> Transform2D:
	var ou := Rect2(Vector2.ZERO, taille)
	var vue: Rect2 = CADRES[_type]
	var px_par_m := minf(ou.size.x / vue.size.x, ou.size.y / vue.size.y)
	var centre := vue.get_center()
	return Transform2D(Vector2(px_par_m, 0.0), Vector2(0.0, -px_par_m), ou.get_center() + Vector2(-centre.x, centre.y) * px_par_m)


func _mettre_en_avant() -> void:
	var siennes: Array = plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == _type)
	var liens: Array = plan.liens.keys().filter(func(id: String) -> bool:
		return plan.liens[id].de in siennes or plan.liens[id].vers in siennes)
	for id: String in liens:
		if plan.nature(plan.liens[id].de, plan.liens[id].port_de) not in ["pousse", "tourne"]:
			_lien(id)
			_points(id)
	for id: String in siennes:
		_dessiner(id)
	for id: String in liens:
		if plan.nature(plan.liens[id].de, plan.liens[id].port_de) in ["pousse", "tourne"]:
			_lien(id)


## Des points qui suivent le tuyau.
func _points(id: String) -> void:
	var lien: Dictionary = plan.liens[id]
	var couleur: Color = {"gaz": TRAIT, "eau": Color(0.55, 0.8, 1.0), "charbon": MAL, "fumee": FIN}.get(plan.nature(lien.de, lien.port_de), Color.TRANSPARENT)
	var trace := bleu.trace(lien)
	var reste := fposmod(_chemin.get(id, 0.0), PAS_POINTS_M)
	for i in trace.size() - 1:
		var long := trace[i].distance_to(trace[i + 1])
		while reste < long:
			draw_circle(trace[i].lerp(trace[i + 1], reste / long), 3.5 * _px, couleur)
			reste += PAS_POINTS_M
		reste -= long
