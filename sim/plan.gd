extends RefCounted
## Le plan d'une machine : des pièces, leurs réglages et leurs liens. Rien que des données.
## Rien n'est interdit : un mauvais montage se construit, et marche mal.

const Pieces := preload("res://sim/pieces.gd")

var pieces := {}  ## id -> {type, x, y, réglages...}
var liens := {}  ## id -> {de, port_de, vers, port_vers, aire_m2}. vers = "" : bout ouvert, en x, y.
var version := 0  ## Change à chaque modification.

var _suivant := 1
var _faits: Array[Array] = []  # chaque action : une liste de [table, id, avant, après]
var _defaits: Array[Array] = []
var _action: Array = []
var _profondeur := 0


# --- Actions ---

## Tout ce qui se passe jusqu'à finir_geste() s'annule d'un coup.
func commencer_geste() -> void:
	_profondeur += 1


func finir_geste() -> void:
	_profondeur = maxi(0, _profondeur - 1)
	if _profondeur == 0 and _action:
		_faits.append(_action)
		_defaits.clear()
		_action = []


func poser(type: String, x: float, y: float, reglages := {}) -> String:
	if not Pieces.REGLAGES.has(type) or not is_finite(x) or not is_finite(y):
		return ""
	var piece := {"type": type, "x": Pieces.arrondir(x), "y": Pieces.arrondir(y), "rang": _rang(reglages.get("rang", 0))}
	for nom: String in Pieces.REGLAGES[type]:
		piece[nom] = Pieces.borner(type, nom, reglages.get(nom, Pieces.REGLAGES[type][nom][0]))
	if type == "forgee":
		var forme := Pieces.forgee(reglages.get("forme"))
		if forme.is_empty():
			return ""
		piece.merge(forme)
	return _ajouter("pieces", piece)


func deplacer(id: String, x: float, y: float) -> void:
	if pieces.has(id) and is_finite(x) and is_finite(y):
		var piece: Dictionary = pieces[id].duplicate()
		piece.x = Pieces.arrondir(x)
		piece.y = Pieces.arrondir(y)
		_changer("pieces", id, piece)


## Plus loin derrière, ou plus près devant.
func enfoncer(id: String, rang: int) -> void:
	if pieces.has(id):
		var piece: Dictionary = pieces[id].duplicate()
		piece.rang = _rang(rang)
		_changer("pieces", id, piece)


func regler(id: String, nom: String, valeur: float) -> void:
	if liens.has(id):
		if nom == "aire_m2" and liens[id].has(nom) and is_finite(valeur):
			var lien: Dictionary = liens[id].duplicate()
			lien.aire_m2 = Pieces.arrondir(clampf(valeur, Pieces.TUYAU_MIN_M2, Pieces.TUYAU_MAX_M2))
			_changer("liens", id, lien)
	elif pieces.has(id) and Pieces.REGLAGES[pieces[id].type].has(nom):
		var piece: Dictionary = pieces[id].duplicate()
		piece[nom] = Pieces.borner(piece.type, nom, valeur)
		_changer("pieces", id, piece)


func nature(id: String, port: String) -> String:
	return Pieces.ATTACHES.get(pieces[id].type, {}).get(port, "") if pieces.has(id) else ""


func peut_relier(a: String, port_a: String, b: String, port_b: String) -> bool:
	return a != b and nature(a, port_a) != "" and Pieces.COMPATIBLES[nature(a, port_a)] == nature(b, port_b)


## Renvoie l'identifiant du lien, vide si ces attaches ne vont pas ensemble.
func relier(a: String, port_a: String, b: String, port_b: String) -> String:
	if not peut_relier(a, port_a, b, port_b):
		return ""
	for lien: Dictionary in liens.values():
		if _touche(lien, a, port_a) and _touche(lien, b, port_b):
			return ""
	commencer_geste()
	for bout: Array in [[a, port_a], [b, port_b]]:
		if nature(bout[0], bout[1]) in Pieces.EXCLUSIVES:
			for id: String in liens.keys():
				if _touche(liens[id], bout[0], bout[1]):
					_changer("liens", id, null)
	var nouveau := {"de": a, "port_de": port_a, "vers": b, "port_vers": port_b}
	if nature(a, port_a) == "gaz":
		nouveau.aire_m2 = Pieces.TUYAU_M2
	var id_lien := _ajouter("liens", nouveau)
	finir_geste()
	return id_lien


## Un tuyau de vapeur dont l'autre bout est à l'air.
func ouvrir_tuyau(a: String, port_a: String, x: float, y: float) -> String:
	if nature(a, port_a) != "gaz" or not is_finite(x) or not is_finite(y):
		return ""
	return _ajouter("liens", {"de": a, "port_de": port_a, "vers": "", "port_vers": "",
			"x": Pieces.arrondir(x), "y": Pieces.arrondir(y), "aire_m2": Pieces.TUYAU_M2})


## Retire une pièce et ses liens, ou un seul lien.
func retirer(id: String) -> void:
	commencer_geste()
	if liens.has(id):
		_changer("liens", id, null)
	elif pieces.has(id):
		for lien: String in liens.keys():
			if liens[lien].de == id or liens[lien].vers == id:
				_changer("liens", lien, null)
		_changer("pieces", id, null)
	finir_geste()


func vider() -> void:
	commencer_geste()
	for id: String in pieces.keys():
		retirer(id)
	finir_geste()


## Ajoute une copie de tout un autre plan.
func inserer(autre: RefCounted, x: float, y: float) -> void:
	commencer_geste()
	var nouveaux := {"": ""}
	for id: String in autre.pieces:
		var piece: Dictionary = autre.pieces[id].duplicate()
		piece.x = Pieces.arrondir(piece.x + x)
		piece.y = Pieces.arrondir(piece.y + y)
		nouveaux[id] = _ajouter("pieces", piece)
	for lien: Dictionary in autre.liens.values():
		var copie := lien.duplicate()
		copie.de = nouveaux[lien.de]
		copie.vers = nouveaux[lien.vers]
		if copie.has("x"):
			copie.x = Pieces.arrondir(copie.x + x)
			copie.y = Pieces.arrondir(copie.y + y)
		_ajouter("liens", copie)
	finir_geste()


func annuler() -> bool:
	return _rejouer(_faits, _defaits, true)


func refaire() -> bool:
	return _rejouer(_defaits, _faits, false)


# --- Sauvegarde ---

func en_texte() -> String:
	return JSON.stringify({"pieces": pieces, "liens": liens}, "\t", true, true)


## Recharge un plan. Ce qui est abîmé ou inconnu est laissé de côté.
static func lire(texte: String) -> RefCounted:
	var plan := new()
	var json := JSON.new()
	if json.parse(texte) != OK or not json.data is Dictionary:
		return plan
	var lues: Variant = json.data.get("pieces")
	if lues is Dictionary:
		for id: String in lues:
			var p: Variant = lues[id]
			if not (p is Dictionary and p.get("type") is String and Pieces.REGLAGES.has(p.type)
					and _nombre(p.get("x")) and _nombre(p.get("y"))):
				continue
			var piece := {"type": p.type, "x": Pieces.arrondir(p.x), "y": Pieces.arrondir(p.y), "rang": _rang(p.get("rang"))}
			for nom: String in Pieces.REGLAGES[p.type]:
				var valeur: float = p[nom] if _nombre(p.get(nom)) else Pieces.REGLAGES[p.type][nom][0]
				piece[nom] = Pieces.borner(p.type, nom, valeur)
			if p.type == "forgee":
				var forme := Pieces.forgee(p.get("forme"))
				if forme.is_empty():
					continue
				piece.merge(forme)
			plan.pieces[id] = piece
			plan._suivant = maxi(plan._suivant, id.to_int() + 1)
	var lus: Variant = json.data.get("liens")
	if lus is Dictionary:
		for id: String in lus:
			var l: Variant = lus[id]
			if not (l is Dictionary and l.get("de") is String and l.get("port_de") is String
					and l.get("vers") is String and l.get("port_vers") is String):
				continue
			var lien := {"de": l.de, "port_de": l.port_de, "vers": l.vers, "port_vers": l.port_vers}
			if l.vers == "":
				if plan.nature(l.de, l.port_de) != "gaz" or not (_nombre(l.get("x")) and _nombre(l.get("y"))):
					continue
				lien.x = Pieces.arrondir(l.x)
				lien.y = Pieces.arrondir(l.y)
			elif not plan.peut_relier(l.de, l.port_de, l.vers, l.port_vers):
				continue
			if plan.nature(l.de, l.port_de) == "gaz":
				var aire: float = l.aire_m2 if _nombre(l.get("aire_m2")) else Pieces.TUYAU_M2
				lien.aire_m2 = Pieces.arrondir(clampf(aire, Pieces.TUYAU_MIN_M2, Pieces.TUYAU_MAX_M2))
			plan.liens[id] = lien
			plan._suivant = maxi(plan._suivant, id.to_int() + 1)
	return plan


static func _rang(v: Variant) -> int:
	return clampi(roundi(v), -Pieces.RANG_MAX, Pieces.RANG_MAX) if _nombre(v) else 0


static func _nombre(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(v)


# --- Interne ---

static func _touche(lien: Dictionary, id: String, port: String) -> bool:
	return (lien.de == id and lien.port_de == port) or (lien.vers == id and lien.port_vers == port)


func _ajouter(table: String, valeur: Dictionary) -> String:
	var id := str(_suivant)
	_suivant += 1
	_changer(table, id, valeur)
	return id


func _changer(table: String, id: String, apres: Variant) -> void:
	var tout: Dictionary = get(table)
	var avant: Variant = tout.get(id)
	if avant == apres:
		return
	commencer_geste()
	# Tirer une pièce la change cent fois : on ne garde que le début et la fin.
	var deja := false
	for c: Array in _action:
		if c[0] == table and c[1] == id:
			c[3] = apres
			deja = true
	if not deja:
		_action.append([table, id, avant, apres])
	_ecrire(table, id, apres)
	finir_geste()


func _ecrire(table: String, id: String, valeur: Variant) -> void:
	version += 1
	if valeur == null:
		get(table).erase(id)
	else:
		get(table)[id] = valeur


func _rejouer(source: Array[Array], cible: Array[Array], en_arriere: bool) -> bool:
	if source.is_empty() or _profondeur > 0:
		return false
	var action: Array = source.pop_back()
	for c: Array in action:
		_ecrire(c[0], c[1], c[2] if en_arriere else c[3])
	cible.append(action)
	return true
