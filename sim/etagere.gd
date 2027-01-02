extends RefCounted
## Les pièces faites par le joueur, par identifiant. Un plan ne garde que l'identifiant.
## Une seule étagère à la fois : chaque partie gardée a la sienne. Le verrou sert aux tests, qui tournent en même temps.

const PieceForgee := preload("res://sim/piece_forgee.gd")

static var _pieces: Dictionary[String, PieceForgee] = {}
static var _verrou := Mutex.new()


static func ranger(p: PieceForgee) -> void:
	_verrou.lock()
	if p.id == "":
		var n := 1
		while _pieces.has("f%d" % n):
			n += 1
		p.id = "f%d" % n
	_pieces[p.id] = p
	_verrou.unlock()


static func prendre(id: String) -> PieceForgee:
	_verrou.lock()
	var p: PieceForgee = _pieces.get(id)
	_verrou.unlock()
	return p


static func oter(id: String) -> void:
	_verrou.lock()
	_pieces.erase(id)
	_verrou.unlock()


## Dans l'ordre où elles ont été faites.
static func ids() -> Array[String]:
	_verrou.lock()
	var liste: Array[String] = _pieces.keys()
	_verrou.unlock()
	return liste


static func en_liste() -> Array:
	return ids().map(func(id: String) -> Dictionary: return prendre(id).en_dict())


static func vider() -> void:
	_verrou.lock()
	_pieces.clear()
	_verrou.unlock()


## Ajoute ce qui manque. Une pièce déjà là n'est pas remplacée.
static func lire(liste: Variant) -> void:
	if liste is Array:
		for d: Variant in liste:
			var p: PieceForgee = PieceForgee.lire(d)
			if p and prendre(p.id) == null:
				ranger(p)
