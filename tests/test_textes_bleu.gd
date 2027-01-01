extends RefCounted
## Chaque objet du monde bleu a son nom et sa description, et chaque réglage et chaque attache son explication.

const Pieces := preload("res://sim/pieces.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Textes := preload("res://vue/textes_bleu.gd")


func _verifier(cas: String, ok: bool) -> bool:
	print("%s %s" % ["ok    " if ok else "ECART ", cas])
	return ok


func _complete(fiche: Dictionary, reglages: Array, attaches: Array) -> bool:
	return (fiche.nom != "" and fiche.quoi != "" and fiche.reglages.keys() == reglages
			and fiche.get("attaches", {}).keys() == attaches)


func test_textes_des_pieces() -> bool:
	var ok := _verifier("une fiche par case, dans les deux sens", Textes.PIECES.size() == MondeBleu.BANDE.size())
	for type: String in MondeBleu.BANDE:
		ok = _verifier(type, Textes.PIECES.has(type) and Textes.PIECES[type].court != "" and _complete(Textes.PIECES[type],
				Pieces.REGLAGES.get(type, {}).keys(), Pieces.ATTACHES.get(type, {}).keys())) and ok
	return ok


func test_textes_des_liens() -> bool:
	var ok := true
	for nature: String in Pieces.COMPATIBLES:
		ok = _verifier(nature, _complete(Textes.lien(nature), ["aire_m2"] if nature == "gaz" else [], [])) and ok
	return ok
