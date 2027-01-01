extends RefCounted
## Chaque objet du monde bleu a son nom et sa description, chaque réglage et chaque attache son explication,
## et chaque chose que le diagnostic peut trouver, sa phrase.

const Pieces := preload("res://sim/pieces.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Textes := preload("res://vue/textes_bleu.gd")


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


func _complete(fiche: Dictionary, reglages: Array, attaches: Array) -> bool:
	return (fiche.nom != "" and fiche.quoi != "" and fiche.reglages.keys() == reglages
			and fiche.get("attaches", {}).keys() == attaches)


func test_textes_des_pieces() -> bool:
	var types: Array = []
	types.append("forgee")  # celle du joueur, sans case fixe
	for g: Array in MondeBleu.GROUPES:
		types.append_array(g[1])
	var ok := _verifier("une case et une fiche par pièce de la simulation",
			types.size() == Pieces.REGLAGES.size() and Textes.PIECES.size() == types.size())
	for type: String in types:
		ok = _verifier(type, Textes.PIECES.has(type) and Textes.PIECES[type].court != "" and _complete(Textes.PIECES[type],
				Pieces.REGLAGES.get(type, {}).keys(), Pieces.ATTACHES.get(type, {}).keys())) and ok
	return ok


func test_textes_des_liens() -> bool:
	var ok := true
	for nature: String in Pieces.COMPATIBLES:
		ok = _verifier(nature, _complete(Textes.lien(nature), ["aire_m2"] if nature == "gaz" else [], [])) and ok
	return ok


## Les codes sont lus dans le fichier du diagnostic : en oublier un ferait échouer ce test.
func test_textes_du_diagnostic() -> bool:
	var source := FileAccess.get_file_as_string("res://sim/diagnostic.gd")
	var ok := _verifier("le diagnostic se lit", source.length() > 0)
	var trouves := {}
	for type: String in Diagnostic.INDISPENSABLES:
		for port: String in Diagnostic.INDISPENSABLES[type]:
			trouves["%s_%s" % [type, port]] = true
	var entre_guillemets := RegEx.create_from_string("\"([a-z_]+)\"")
	for ligne in source.split("\n"):
		if ligne.contains("append(_constat("):
			for c in entre_guillemets.search_all(ligne):
				if c.get_string(1) not in ["tige", "jet", "charbon", "fumee"]:
					trouves[c.get_string(1)] = true
	for code: String in trouves:
		ok = _verifier(code, Textes.CONSTATS.has(code)) and ok
	return _verifier("aucune phrase ne reste sans emploi", trouves.size() == Textes.CONSTATS.size()) and ok


func test_textes_des_modeles() -> bool:
	return _verifier("un nom et une ligne par modèle", Textes.MODELES.keys() == MondeBleu.MODELES)
