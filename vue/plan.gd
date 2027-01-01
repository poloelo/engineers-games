extends "res://vue/dessin.gd"
## L'aire de construction : papier, pièces, liens, vapeur et eau qui s'échappent.

const QUADRILLAGE := Color(1.0, 1.0, 1.0, 0.05)
const BOUFFEE_KG := 0.0002  # la plus petite bouffée dessinée
const BOUFFEE_VIE_S := 1.1
const JET_KG := 0.03
const NB_BOUFFEES_MAX := 400
const SECOUSSE_M := 0.03  # quand une paroi lâche avec 5 kJ de vapeur derrière

@export var bleu: MondeBleu

var _bouffees: Array[Dictionary] = []
var _secousse_m := 0.0
var _entieres := {}  # les pièces forgées qui tenaient encore à l'image d'avant
var _en_attente := {}  # masse sortie par chaque ouverture, pas encore dessinée


func _process(delta: float) -> void:
	if not bleu.visible:
		_bouffees.clear()
		_en_attente.clear()
		return
	monde = bleu
	plan = bleu.plan
	mecanisme = bleu.mecanisme
	# Le plan vient de changer : la machine est reconstruite au prochain pas de physique.
	if plan.version != bleu._version:
		return
	_px = 1.0 / bleu.transform.x.length()
	_souffler(delta * bleu.ralenti)
	_secousse_m *= exp(-7.0 * delta)
	position = _secousse_m * Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	queue_redraw()


func _survole(id: String, nom := "") -> bool:
	return bleu.survol.get("id", "") == id and bleu.survol.get("nom", "") == nom


# --- Ce qui sort ---

func _souffler(delta: float) -> void:
	var g := mecanisme.gaz
	for id: String in mecanisme.tiroirs:
		var u := Pieces.direction(plan, id)
		var n := Pieces.dessus(u)
		if not mecanisme._est_pris(id, "echappement"):
			_sortir(id + "e", g.debit_kg[mecanisme.tiroirs[id].echappement], Pieces.attache(plan, id, "echappement"), -n - 0.4 * u)
		if not mecanisme._est_pris(id, "admission"):
			_sortir(id + "a", -g.debit_kg[mecanisme.tiroirs[id].admission], Pieces.attache(plan, id, "admission"), n)
	for id: String in mecanisme.tuyaux:
		var lien: Dictionary = plan.liens[id]
		var points := bleu.trace(lien)
		if lien.vers == "":
			_sortir(id, g.debit_kg[mecanisme.tuyaux[id].passage], points[-1], points[-1] - points[-2])
		for j: Dictionary in mecanisme.tuyaux[id].joints:
			_sortir(id + "j" + j.chaudiere, g.debit_kg[j.passage], points[0] if lien.de == j.chaudiere else points[-1], Vector2(0.5, 1.0))
	for id: String in mecanisme.soupapes:
		_sortir(id, g.debit_kg[mecanisme.soupapes[id].passage], Pieces.position(plan.pieces[id]) + Vector2(0.0, 0.02),
				Vector2(1.0 if Engine.get_process_frames() % 2 else -1.0, 0.4))
	for id: String in mecanisme.chaudieres:
		if mecanisme.chaudieres[id].has("paroi") and mecanisme.chaudieres[id].paroi:
			_souffler_forgee(id, mecanisme.chaudieres[id])
			continue
		_sortir(id, g.debit_kg[mecanisme.chaudieres[id].trou], Pieces.position(plan.pieces[id]) + Vector2(0.0, plan.pieces[id].rayon_m), Vector2.UP * -1.0)
	for id: String in mecanisme.cylindres:
		var piece: Dictionary = plan.pieces[id]
		var u := Pieces.direction(plan, id)
		var n := Pieces.dessus(u)
		var ici := Pieces.position(piece)
		var etat: Dictionary = mecanisme.cylindres[id]
		_sortir(id + "f", g.debit_kg[etat.fuite], ici + u * (1.1 * piece.course_m + 0.04) - n * 0.5 * piece.diametre_m, u - 0.2 * n)
		_sortir(id + "t", g.debit_kg[etat.trou], ici + u * 0.35 * piece.course_m - n * 0.5 * piece.diametre_m, -n)
	for id: String in mecanisme.foyers:
		var f: Dictionary = mecanisme.foyers[id]
		if f.tirage < 1.0 and f.puissance_w > 0.0:
			# Sans conduit, la fumée ressort par la porte. 1 kg de charbon fait une dizaine de kg de fumée.
			_sortir(id, f.puissance_w * delta / Mecanisme.CHARBON_J_KG * 12.0, Pieces.attache(plan, id, "fumee"), Vector2(1.0, 0.6), 0.5)
	for id: String in mecanisme.pompes:
		if Pieces.voisin(plan, id, "refoulement").is_empty():
			_sortir(id, mecanisme.pompes[id].debit_kg, Pieces.attache(plan, id, "refoulement"),
					Pieces.dessus(Pieces.direction(plan, id)) + Vector2(0.35, 0.0), 1.0, true)
	for b in _bouffees:
		b.age += delta
		b.position += b.vitesse * delta
		if b.eau:
			b.vitesse += Vector2(0.0, -4.0 * delta)
		else:
			b.vitesse = b.vitesse * exp(-3.0 * delta) + Vector2(0.0, 0.25 * delta)
	_bouffees = _bouffees.filter(func(b: Dictionary) -> bool: return b.age < BOUFFEE_VIE_S)


## La vapeur sort par la fente, sur toute sa longueur, aussi vite que la pression la pousse.
func _souffler_forgee(id: String, c: Dictionary) -> void:
	var paroi: Mecanisme.Paroi = c.paroi
	var debit: float = mecanisme.gaz.debit_kg[c.trou]
	var pression: float = maxf(0.0, c.chambre.pression_pa() - 101325.0)
	var ici := Pieces.position(plan.pieces[id])
	var demi := 0.5 * Pieces.longueur_chaudiere_m(plan.pieces[id])
	if not paroi.eclatee:
		_entieres[id] = true
		_sortir(id, debit, ici + Vector2(0.0, paroi.piece.rayon_m + 0.02), Vector2.UP * -1.0)
		return
	if _entieres.erase(id):
		_secousse_m = SECOUSSE_M * minf(1.5, sqrt(paroi.plus_haute_pa * paroi.volume_m3 / 5000.0))
	var a := (float(paroi.fente.y) / Mecanisme.Paroi.NL * 2.0 - 1.0) * demi
	var b := (float(paroi.fente.z + 1) / Mecanisme.Paroi.NL * 2.0 - 1.0) * demi
	var vitesse := 1.0 + 3.0 * sqrt(pression / 1.0e6)
	for i in 6:
		_sortir("%s_%d" % [id, i], debit / 6.0, ici + Vector2(randf_range(a, b), paroi.piece.rayon_m + 0.02), Vector2(randf_range(-0.25, 0.25), 1.0), 1.6, false, vitesse)


func _sortir(nom: String, masse_kg: float, ou: Vector2, sens: Vector2, clarte := 1.0, eau := false, vitesse := 1.0) -> void:
	var masse: float = _en_attente.get(nom, 0.0) + maxf(0.0, masse_kg)
	if masse > (JET_KG if eau else BOUFFEE_KG) and _bouffees.size() < NB_BOUFFEES_MAX:
		# Volume de cette masse : vapeur à l'air libre à 0,6 kg/m³, ou eau.
		var rayon := pow(masse / (1000.0 if eau else 0.6) * 3.0 / (4.0 * PI), 1.0 / 3.0)
		_bouffees.append({
			"position": ou, "age": 0.0, "rayon": minf(rayon, 0.2), "eau": eau, "clarte": clarte,
			"vitesse": sens.normalized().rotated(randf_range(-0.3, 0.3)) * randf_range(0.5, 0.9) * vitesse,
		})
		masse = 0.0
	_en_attente[nom] = masse


# --- Dessin ---

func _draw() -> void:
	if plan == null:
		return
	_papier()
	_machine()
	_attaches()
	_cote()
	_dessiner_bouffees()


## Toutes les pièces et leurs liens, du fond vers l'avant.
func _machine() -> void:
	var par_type := {}
	for id: String in plan.pieces:
		var type: String = plan.pieces[id].type
		if not par_type.has(type):
			par_type[type] = []
		par_type[type].append(id)
	for type: String in ORDRE:
		if type == "cylindre":
			for id: String in plan.liens:
				if plan.nature(plan.liens[id].de, plan.liens[id].port_de) not in ["pousse", "tourne"]:
					_lien(id)
		for id: String in par_type.get(type, []):
			_dessiner(id)
	for id: String in plan.liens:
		if plan.nature(plan.liens[id].de, plan.liens[id].port_de) in ["pousse", "tourne"]:
			_lien(id)


func _dessiner_bouffees() -> void:
	for b in _bouffees:
		var usure: float = b.age / BOUFFEE_VIE_S
		if b.eau:
			draw_circle(b.position, b.rayon, Color(0.6, 0.85, 1.0, 0.8 * (1.0 - usure)))
		else:
			draw_circle(b.position, b.rayon * (0.4 + 0.8 * usure), Color(TRAIT, 0.3 * b.clarte * (1.0 - usure)))


func _papier() -> void:
	var coin := bleu.transform.affine_inverse() * Vector2.ZERO
	var autre := bleu.transform.affine_inverse() * get_viewport_rect().size
	draw_rect(Rect2(coin, autre - coin).abs(), FOND.darkened(0.25))
	var aire := Pieces.AIRE
	draw_rect(aire, FOND)
	for i in range(1, roundi(aire.size.x * 20.0)):
		var x := aire.position.x + i / 20.0
		draw_line(Vector2(x, aire.position.y), Vector2(x, aire.end.y), QUADRILLAGE, _px * (2.0 if i % 10 == 0 else 1.0))
	for i in range(1, roundi(aire.size.y * 20.0)):
		var y := aire.position.y + i / 20.0
		draw_line(Vector2(aire.position.x, y), Vector2(aire.end.x, y), QUADRILLAGE, _px * (2.0 if i % 10 == 0 else 1.0))
	_boite(aire, 3.0)


## Les points d'attache de la pièce survolée. Pendant qu'on relie : tous ceux qui conviennent.
func _attaches() -> void:
	var g := bleu.geste
	if g == MondeBleu.Geste.RELIER:
		var depart := bleu.place_attache(bleu.tenu.id, bleu.tenu.port)
		var bout := bleu.souris
		for id: String in plan.pieces:
			for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
				if plan.peut_relier(bleu.tenu.id, bleu.tenu.port, id, port):
					var vise: bool = bleu.aimant.get("id", "") == id and bleu.aimant.get("port", "") == port
					if vise:
						bout = bleu.place_attache(id, port)
					_point(bleu.place_attache(id, port), 9.0 if vise else 6.0)
		_trait(MondeBleu.coudes(depart, bout, plan.nature(bleu.tenu.id, bleu.tenu.port)), 2.0)
		return
	if g not in [MondeBleu.Geste.RIEN, MondeBleu.Geste.VUE]:
		return
	for id: String in plan.pieces:
		var pres := bleu.souris.distance_to(Pieces.position(plan.pieces[id])) < 0.35
		for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
			if plan.nature(id, port) == "tourne":
				continue
			var ici := bleu.place_attache(id, port)
			if bleu.survol.get("id", "") == id and bleu.survol.get("port", "") == port:
				_point(ici, 9.0)
			elif pres or not mecanisme._est_pris(id, port):
				_point(ici, 4.0)


func _point(ici: Vector2, rayon_px: float) -> void:
	draw_circle(ici, rayon_px * _px, FOND)
	draw_circle(ici, (rayon_px - 1.5) * _px, Color(TRAIT, 0.9))


## Ligne de cote, comme sur un plan, quand on survole ou tire un bord. Sans chiffre.
func _cote() -> void:
	var id: String = bleu.survol.get("id", "")
	if not plan.pieces.has(id):
		return
	var piece: Dictionary = plan.pieces[id]
	var ici := Pieces.position(piece)
	var u := Pieces.direction(plan, id)
	var n := Pieces.dessus(u)
	match bleu.survol.get("nom", ""):
		"diametre_m":
			var x: Vector2 = ici + u * (1.1 * piece.course_m + 0.07)
			_fleches(x - n * 0.5 * piece.diametre_m, x + n * 0.5 * piece.diametre_m)
		"course_m":
			var y: Vector2 = ici - n * (0.5 * piece.diametre_m + 0.05) + u * 0.1 * piece.course_m
			_fleches(y, y + u * piece.course_m)
		"rayon_m":
			_fleches(ici, ici + Vector2(0.0, -piece.rayon_m))
		"dents":
			_fleches(ici, ici + Vector2(0.0, -Pieces.rayon_m(piece)))
		"poids_kg":
			var p := bleu.poids(id)
			_fleches(Vector2(p.position.x, p.end.y + 0.03), Vector2(p.end.x, p.end.y + 0.03))
		"profondeur_m":
			var x := ici + Vector2(0.09, 0.0)
			_fleches(x, x + Vector2(0.0, -piece.profondeur_m * MondeBleu.PUITS_ECHELLE))
