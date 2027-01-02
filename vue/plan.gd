extends "res://vue/dessin.gd"
## L'aire de construction : papier, pièces, liens, vapeur et eau qui s'échappent.

const QUADRILLAGE := Color(1.0, 1.0, 1.0, 0.05)
const BOUFFEE_KG := 0.0002  # la plus petite bouffée dessinée
const BOUFFEE_VIE_S := 1.1
const JET_KG := 0.03
const NB_BOUFFEES_MAX := 400
const Textes := preload("res://vue/textes_bleu.gd")
const PIERRE := Color(0.85, 0.82, 0.76)
const CAILLOUX_KG := 0.4  # arrachés entre deux cailloux dessinés
const SECOUSSE_M := 0.03  # quand une paroi lâche avec 5 kJ de vapeur derrière

@export var bleu: MondeBleu

var _bouffees: Array[Dictionary] = []
var _secousse_m := 0.0
var _entieres := {}  # les pièces forgées qui tenaient encore à l'image d'avant
var _en_attente := {}  # masse sortie par chaque ouverture, pas encore dessinée
var _chemin := {}  # lien -> de combien ses points ont avancé, en mètres
var _z_m := 0.0  # la profondeur de ce qui souffle
var _coups := {}  # marteau -> ses coups déjà montrés
var _arraches := {}  # toupie -> ce qu'on a déjà montré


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
	var dt_s := delta * bleu.ralenti * bleu.rythme
	if dt_s > 0.0:
		_souffler(dt_s)
		for id: String in plan.liens:
			_chemin[id] = _chemin.get(id, 0.0) + _vitesse_m_s(id, get_physics_process_delta_time() * bleu.ralenti * bleu.rythme) * dt_s
	_secousse_m *= exp(-7.0 * delta)
	position = _secousse_m * Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_en_pixels = bleu.en_volume
	queue_redraw()


func _survole(id: String, nom := "") -> bool:
	return (bleu.survol.get("id", "") == id and bleu.survol.get("nom", "") == nom) or (nom == "" and id in bleu.choisis)


# --- Ce qui sort ---

func _souffler(delta: float) -> void:
	var g := mecanisme.gaz
	for id: String in mecanisme.tiroirs:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		var u := Pieces.direction(plan, id)
		var n := Pieces.dessus(u)
		if not mecanisme._est_pris(id, "echappement"):
			_sortir(id + "e", g.debit_kg[mecanisme.tiroirs[id].echappement], Pieces.attache(plan, id, "echappement"), -n - 0.4 * u)
		if not mecanisme._est_pris(id, "admission"):
			_sortir(id + "a", -g.debit_kg[mecanisme.tiroirs[id].admission], Pieces.attache(plan, id, "admission"), n)
	for id: String in mecanisme.tuyaux:
		var lien: Dictionary = plan.liens[id]
		var points := bleu.trace(lien)
		_z_m = bleu.z_attache_m(lien.de, lien.port_de)
		if lien.vers == "":
			_sortir(id, g.debit_kg[mecanisme.tuyaux[id].passage], points[-1], points[-1] - points[-2])
		for j: Dictionary in mecanisme.tuyaux[id].joints:
			_sortir(id + "j" + j.chaudiere, g.debit_kg[j.passage], points[0] if lien.de == j.chaudiere else points[-1], Vector2(0.5, 1.0))
	for id: String in mecanisme.soupapes:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		_sortir(id, g.debit_kg[mecanisme.soupapes[id].passage], Pieces.position(plan.pieces[id]) + Vector2(0.0, 0.02),
				Vector2(1.0 if Engine.get_process_frames() % 2 else -1.0, 0.4))
	for id: String in mecanisme.sifflets:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		_sortir(id, g.debit_kg[mecanisme.sifflets[id].passage], Pieces.position(plan.pieces[id]) + Vector2(0.018, 0.03), Vector2(1.0, 0.6))
	for id: String in mecanisme.sirenes:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		_sortir(id, g.debit_kg[mecanisme.sirenes[id].passage], Pieces.attache(plan, id, "entree") + Vector2(0.06, 0.0), Vector2(1.0, 0.3))
	for id: String in mecanisme.robinets:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		for port: String in ["entree", "sortie"]:
			if not mecanisme._est_pris(id, port):
				var sens := 1.0 if port == "sortie" else -1.0
				_sortir(id + port, sens * g.debit_kg[mecanisme.robinets[id].passage], Pieces.attache(plan, id, port), Vector2(sens, 0.2))
	for id: String in mecanisme.roues:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		var ici := Pieces.position(plan.pieces[id])
		var r: float = plan.pieces[id].rayon_m
		_sortir(id, g.debit_kg[mecanisme.roues[id].passage], ici + Vector2(0.06, r), Vector2(1.0, 0.1))
		_sortir(id + "e", mecanisme.roues[id].eau_kg_s * delta, ici + Vector2(r, -0.04), Vector2(-0.15, -1.0), 1.0, true)
	for id: String in mecanisme.marteaux:
		var coups: int = mecanisme.marteaux[id].coups
		if coups > _coups.get(id, coups):
			var couche: float = 0.5 * PI * plan.pieces[id].vise
			for cote: float in [-1.0, -0.6, 0.6, 1.0]:
				_bouffees.append({"position": Pieces.position(plan.pieces[id]) + Vector2(MondeBleu.MARTEAU_X_M + 0.06 * cote, MondeBleu.MARTEAU_BAS_M).rotated(couche),
						"age": 0.5, "rayon": 0.02, "eau": false, "clarte": 3.0, "z": Pieces.profondeur_m(plan.pieces[id]), "vitesse": Vector2(1.2 * cote, 0.5).rotated(couche)})
		_coups[id] = coups
	for id: String in mecanisme.toupies:
		# Les cailloux tombent de la roche d'essai.
		var t: Dictionary = mecanisme.toupies[id]
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		var u := Foreuse.sens(plan, plan.pieces[id], t.baisse)
		var ou: Vector2 = Pieces.position(plan.pieces[id]) + u * (plan.pieces[id].bras_m + plan.pieces[id].tete_m)
		var kg: float = _en_attente.get(id, 0.0) + 2500.0 * maxf(0.0, t.arrache_m3 - _arraches.get(id, t.arrache_m3))
		if kg > CAILLOUX_KG and _bouffees.size() < NB_BOUFFEES_MAX:
			_bouffees.append({"position": ou + Vector2(0.0, randf_range(-0.8, 0.5) * plan.pieces[id].tete_m), "age": 0.0, "rayon": randf_range(0.008, 0.018), "eau": true,
					"couleur": PIERRE, "clarte": 1.0, "z": _z_m, "vitesse": Vector2(-u.x * randf_range(0.2, 0.8), randf_range(-0.3, 0.3))})
			kg = 0.0
		_en_attente[id] = kg
		_arraches[id] = t.arrache_m3
	for id: String in mecanisme.chaudieres:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		if mecanisme.chaudieres[id].has("paroi") and mecanisme.chaudieres[id].paroi:
			_souffler_forgee(id, mecanisme.chaudieres[id])
			continue
		_sortir(id, g.debit_kg[mecanisme.chaudieres[id].trou], Pieces.position(plan.pieces[id]) + Vector2(0.0, plan.pieces[id].rayon_m), Vector2.UP * -1.0)
	for id: String in mecanisme.cylindres:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		var piece: Dictionary = plan.pieces[id]
		var u := Pieces.direction(plan, id)
		var n := Pieces.dessus(u)
		var ici := Pieces.position(piece)
		var etat: Dictionary = mecanisme.cylindres[id]
		_sortir(id + "f", g.debit_kg[etat.fuite], ici + u * (1.1 * piece.course_m + 0.04) - n * 0.5 * piece.diametre_m, u - 0.2 * n)
		_sortir(id + "t", g.debit_kg[etat.trou], ici + u * 0.35 * piece.course_m - n * 0.5 * piece.diametre_m, -n)
	for id: String in mecanisme.foyers:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
		var f: Dictionary = mecanisme.foyers[id]
		if f.tirage < 1.0 and f.puissance_w > 0.0:
			# Sans conduit, la fumée ressort par la porte. 1 kg de charbon fait une dizaine de kg de fumée.
			_sortir(id, f.puissance_w * delta / Mecanisme.CHARBON_J_KG * 12.0, Pieces.attache(plan, id, "fumee"), Vector2(1.0, 0.6), 0.5)
	for id: String in mecanisme.pompes:
		_z_m = Pieces.profondeur_m(plan.pieces[id])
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
			"z": _z_m, "vitesse": sens.normalized().rotated(randf_range(-0.3, 0.3)) * randf_range(0.5, 0.9) * vitesse,
		})
		masse = 0.0
	_en_attente[nom] = masse


# --- Dessin ---

func _draw() -> void:
	if plan == null:
		return
	if not bleu.en_volume:  # sinon, vue/volume_bleu.gd les montre
		_papier()
		_machine()
	for id: String in plan.liens:
		if _chemin.has(id) and plan.nature(plan.liens[id].de, plan.liens[id].port_de) not in MondeBleu.DIRECTS:
			_points(id, _chemin[id])
	_dessiner_bouffees()
	_choix()
	_manques()
	_poignees()
	_attaches()
	_cote()
	_lien_du_calque()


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
		var loupe := 1.0 / bleu.regard.metres_par_px(Vector3(b.position.x, b.position.y, b.z)) if bleu.en_volume else 1.0
		if b.eau:
			draw_circle(bleu.toile(b.position, b.z), b.rayon * loupe, Color(b.get("couleur", Color(0.6, 0.85, 1.0)), 0.8 * (1.0 - usure)))
		else:
			draw_circle(bleu.toile(b.position, b.z), b.rayon * loupe * (0.4 + 0.8 * usure), Color(TRAIT, 0.3 * b.clarte * (1.0 - usure)))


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


## Les pièces choisies ensemble, et le cadre en train de les choisir.
func _choix() -> void:
	for id in bleu.choisis:
		if plan.pieces.has(id):
			_couleur = MOUVEMENT
			_cercle(_ici(id), 16.0 * _px, 2.0)
			_couleur = TRAIT
	if bleu.geste == MondeBleu.Geste.CHOISIR:
		var r := bleu.cadre_choix()
		draw_rect(r, Color(MOUVEMENT, 0.1))
		draw_rect(r, MOUVEMENT, false, 1.5 * _px)


## Ce qui manque ou bloque : un rond orange qui bat, à l'attache en cause ou sur la pièce.
func _manques() -> void:
	if bleu.geste not in [MondeBleu.Geste.RIEN, MondeBleu.Geste.VUE, MondeBleu.Geste.RELIER] or plan.version != bleu._version:
		return
	var bat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	for c in bleu.constats:
		if not c.grave or not plan.pieces.has(c.id):
			continue
		var ici := _la(c.id, c.port) if c.port != "" else _ici(c.id)
		_couleur = Color(MAL, 0.55 + 0.45 * bat)
		_cercle(ici, (11.0 + 3.0 * bat) * _px, 2.5)
		_couleur = TRAIT
	# La roue à lancer, et dans quel sens.
	if bleu.elan and plan.pieces.has(bleu.elan.id):
		var centre := Pieces.position(plan.pieces[bleu.elan.id])
		var r := maxf(0.06, Pieces.rayon_m(plan.pieces[bleu.elan.id])) + 0.04
		var depart: float = 0.5 * PI + 0.5 * bat * bleu.elan.sens
		var fin: float = depart + 1.1 * bleu.elan.sens
		var z := bleu.z_poignee_m(bleu.elan.id)
		var arc := PackedVector2Array()
		for i in 25:
			arc.append(bleu.toile(centre + Vector2.from_angle(lerpf(depart, fin, i / 24.0)) * r, z))
		_trait(arc, 3.0, MOUVEMENT)
		var bout := centre + Vector2.from_angle(fin) * r
		var u: Vector2 = Vector2.from_angle(fin).orthogonal() * bleu.elan.sens * 0.035
		for cote: float in [-0.5, 0.5]:
			_ligne(bleu.toile(bout, z), bleu.toile(bout - u.rotated(cote), z), 3.0, MOUVEMENT)


## Ce qu'on peut tirer sur la pièce survolée : un petit carré par réglage.
func _poignees() -> void:
	if bleu.geste not in [MondeBleu.Geste.RIEN, MondeBleu.Geste.REGLER]:
		return
	var id: String = bleu.survol.get("id", "")
	var points := bleu.poignees(id)
	for nom: String in points:
		points[nom] = bleu.toile(points[nom], bleu.z_poignee_m(id))
		var demi := (7.0 if bleu.survol.get("nom", "") == nom else 5.0) * _px
		var carre := Rect2(points[nom] - Vector2(demi, demi), 2.0 * Vector2(demi, demi))
		draw_rect(carre, MOUVEMENT if bleu.survol.get("nom", "") == nom else FOND)
		draw_rect(carre, MOUVEMENT, false, 1.5 * _px)
	if bleu.survol.get("nom", "") != "" and points.has(bleu.survol.nom):
		_mot(points[bleu.survol.nom], _nom_de(plan.pieces[id].type, "reglages", bleu.survol.nom), MOUVEMENT)


func _nom_de(type: String, partie: String, nom: String) -> String:
	return Textes.PIECES[type][partie][nom][0] if Textes.PIECES.has(type) and Textes.PIECES[type][partie].has(nom) else ""


## Le lien que le modèle demande : un trait pointillé entre les deux attaches.
func _lien_du_calque() -> void:
	if not bleu.suite.has("lien") or bleu.geste == MondeBleu.Geste.RELIER:
		return
	var a := _la(bleu.suite.de, bleu.suite.port_de)
	var b := _la(bleu.suite.vers, bleu.suite.port_vers)
	draw_dashed_line(a, b, MOUVEMENT, 2.5 * _px, 10.0 * _px)
	_couleur = MOUVEMENT
	for p: Vector2 in [a, b]:
		_cercle(p, (10.0 + 3.0 * sin(Time.get_ticks_msec() * 0.006)) * _px, 2.5)
	_couleur = TRAIT


## Les points d'attache de la pièce survolée. Pendant qu'on relie : tous ceux qui conviennent.
func _attaches() -> void:
	var g := bleu.geste
	if g == MondeBleu.Geste.RELIER:
		var depart := _la(bleu.tenu.id, bleu.tenu.port)
		var bout := bleu.souris_px if bleu.en_volume else bleu.souris
		var couleur: Color = COULEURS[plan.nature(bleu.tenu.id, bleu.tenu.port)]
		var bat := 1.5 * sin(Time.get_ticks_msec() * 0.008)
		if bleu.aimant:
			bout = _la(bleu.aimant.id, bleu.aimant.port)
		_trait(PackedVector2Array([depart, bout]) if bleu.en_volume else MondeBleu.coudes(depart, bout, plan.nature(bleu.tenu.id, bleu.tenu.port)), 3.0, couleur)
		_point(depart, 7.0, couleur)
		for id: String in plan.pieces:
			for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
				if plan.peut_relier(bleu.tenu.id, bleu.tenu.port, id, port):
					var vise: bool = bleu.aimant.get("id", "") == id and bleu.aimant.get("port", "") == port
					_point(_la(id, port), 11.0 if vise else 8.0 + bat, couleur)
					if vise:
						_mot(_la(id, port), _nom_de(plan.pieces[id].type, "attaches", port), couleur)
		return
	if g not in [MondeBleu.Geste.RIEN, MondeBleu.Geste.VUE]:
		return
	for id: String in plan.pieces:
		var pres := bleu._loin_m(Pieces.position(plan.pieces[id]), Pieces.profondeur_m(plan.pieces[id]), bleu.souris) < 0.35
		for port: String in Pieces.ATTACHES.get(plan.pieces[id].type, {}):
			if plan.nature(id, port) == "tourne":
				continue
			var ici := _la(id, port)
			var couleur: Color = COULEURS[plan.nature(id, port)]
			if bleu.survol.get("id", "") == id and bleu.survol.get("port", "") == port:
				_point(ici, 9.0, couleur)
				_mot(ici, _nom_de(plan.pieces[id].type, "attaches", port), couleur)
			elif not mecanisme._est_pris(id, port) and (pres or plan.nature(id, port) != "levier"):  # un robinet s'en passe très bien
				_point(ici, 6.0, couleur)
			elif pres:
				_point(ici, 4.0, couleur)


## Où une pièce, ou une de ses attaches, se dessine.
func _ici(id: String) -> Vector2:
	return bleu.toile(Pieces.position(plan.pieces[id]), Pieces.profondeur_m(plan.pieces[id]))


func _la(id: String, port: String) -> Vector2:
	return bleu.toile(bleu.place_attache(id, port), bleu.z_attache_m(id, port))


func _point(ici: Vector2, rayon_px: float, couleur := TRAIT) -> void:
	draw_circle(ici, rayon_px * _px, FOND)
	draw_circle(ici, (rayon_px - 1.5) * _px, couleur)


## Ligne de cote, comme sur un plan, quand on survole ou tire un bord. Sans chiffre.
func _cote() -> void:
	if bleu.en_volume:
		return  # les poignées suffisent : en biais, une ligne de cote se lit mal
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
