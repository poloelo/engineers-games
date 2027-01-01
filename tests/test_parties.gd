extends RefCounted
## Les parties gardées, le personnage et les listes du menu et du mode dev.

const Parties := preload("res://monde/parties.gd")
const Aspect := preload("res://monde/aspect.gd")
const Reglages := preload("res://monde/reglages.gd")
const Archipel := preload("res://monde/archipel.gd")
const Outils := preload("res://monde/outils_dev.gd")
const ReglagesMonde := preload("res://vue/reglages_monde.gd")

const DOSSIER := "user://test_parties/"


func _ecrire(fichier: String, contenu: String) -> void:
	var f := FileAccess.open(fichier, FileAccess.WRITE)
	f.store_string(contenu)
	f.close()


## Deux parties, un fichier cassé et un fichier étranger : on n'en montre que deux, chacune avec ses valeurs.
func test_liste_des_parties() -> bool:
	var p := Parties.new()
	p.dossier = DOSSIER
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	for f in DirAccess.get_files_at(DOSSIER):
		DirAccess.remove_absolute(DOSSIER + f)
	var a := p.nouveau_fichier()
	_ecrire(a, '{"nom": "Une", "joueur": {}, "monde": {"graine": 12}, "duree_s": 61.5, "personnage": {"nom": "Ada"}}')
	var b := p.nouveau_fichier()
	_ecrire(b, '{"joueur": {}, "monde": {"graine": 7}}')
	_ecrire(DOSSIER + "cassee.json", '{"joueur": ')
	_ecrire(DOSSIER + "image.png", "rien")
	var liste := p.lister()
	var ok := a != b and liste.size() == 2
	for e in liste:
		if e.fichier == a:
			ok = ok and e.nom == "Une" and e.personnage == "Ada" and e.graine == 12 and e.duree_s == 61.5
		else:
			ok = ok and e.fichier == b and e.nom == "" and e.graine == 7
	for f in DirAccess.get_files_at(DOSSIER):
		DirAccess.remove_absolute(DOSSIER + f)
	DirAccess.remove_absolute(DOSSIER)
	return ok


## Un personnage abîmé ou d'une autre version reste montrable, et un bon passe par le JSON sans changer.
func test_personnage_lu() -> bool:
	var a := Aspect.lire({"cheveux": 99, "peau": -3, "carrure": 7.0, "nom": "x".repeat(50), "inconnu": 1})
	var ok: bool = a.cheveux == Aspect.FORMES.cheveux.size() - 1 and a.peau == 0 and a.carrure == 1.0 and a.nom.length() == Aspect.NOM_MAX and not a.has("inconnu")
	for i in 50:
		var h := Aspect.au_hasard()
		ok = ok and Aspect.lire(JSON.parse_string(JSON.stringify(h, "", true, true))) == Aspect.lire(h) and Aspect.lire(h).nom == h.nom
	return ok


## Chaque forme proposée existe dans le modèle, sinon le choix ne montrerait rien.
func test_modele_du_personnage() -> bool:
	var scene: Node = (load("res://monde/modeles/personnage.glb") as PackedScene).instantiate()
	var noms := scene.find_children("*", "MeshInstance3D", true, false).map(func(n: Node) -> String: return n.name)
	scene.free()
	for liste: Array in Aspect.FORMES.values():
		for nom: String in liste:
			if nom and nom not in noms:
				print("  il manque ", nom)
				return false
	return true


## Un biome ou un curseur ajouté doit avoir son nom ici aussi.
func test_rien_d_oublie_dans_les_listes() -> bool:
	var ok := Outils.MILIEUX.size() == Archipel.NB and Outils.TEINTES.size() == Archipel.NB + 1
	for nom: String in Reglages.CURSEURS:
		var planete := nom.get_slice("_", 0)
		if nom not in ReglagesMonde.NOMS and not (planete in ReglagesMonde.PLANETES and nom.trim_prefix(planete + "_") in ReglagesMonde.NOMS_PLANETE):
			print("  curseur sans nom : ", nom)
			ok = false
	return ok


func test_endroit_illisible() -> bool:
	for texte: String in ["", "bonjour", "{}", "{\"monde\": {}}", "{\"monde\": {}, \"est\": \"a\", \"nord\": 1, \"alt\": 1, \"cap\": 1}", "} {",
			"{\"monde\": {}, \"est\": 1e9, \"nord\": 1, \"alt\": 1, \"cap\": 1}"]:
		if not Outils.lire_endroit(texte).is_empty():
			return false
	return Outils.lire_endroit("regarde ici : {\"monde\": {\"graine\": 3}, \"est\": 1, \"nord\": 2, \"alt\": 3, \"cap\": 0} merci").nord == 2.0
