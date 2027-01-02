extends RefCounted
## La forge et sa cage dans le vrai jeu : d'où vient leur cuivre. Calculs dans taches/18-cuivre-de-la-forge.md.

const Jeu := preload("res://monde/jeu.gd")
const Forge := preload("res://monde/forge.gd")
const Etagere := preload("res://sim/etagere.gd")

var scene: Node
var jeu: Jeu
var arbre: SceneTree


func _ouvrir(p_arbre: SceneTree) -> void:
	arbre = p_arbre
	scene = load("res://vue/principal.tscn").instantiate()
	jeu = scene.get_node("Jeu")
	jeu.fichier = "user://test_forge.json"
	scene.get_node("MondeBleu").fichier = "user://test_forge_plan.json"
	scene.get_node("Planete").set_process(false)
	await arbre.process_frame
	arbre.root.add_child(scene)
	jeu.commencer({"monde": {"graine": 8}})
	scene.get_node("Menu")._fermer()
	await _attendre(5)


func _fermer() -> void:
	scene.free()
	Etagere.lire([])
	arbre.paused = false
	for f: String in ["user://test_forge.json", "user://test_forge_plan.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _attendre(pas: int) -> void:
	for i in pas:
		await arbre.physics_frame


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s  %s : %s" % ["ok   " if ok else "ECART", nom, valeur])
	return ok


func _autour_kg() -> float:
	var ici := jeu.reperer(jeu.forge.global_position)
	return jeu.matieres_autour(ici.x, ici.y).cuivre


## Tout le cuivre : dehors, au creuset, sur l'enclume, dans la cage.
func _total_kg() -> float:
	var f := jeu.forge
	return _autour_kg() + f.creuset_kg + (0.0 if f.vide else f.tole.masse_totale_kg()) + (0.0 if f.cage.vide else f.cage.cage.ebauche.masse_totale_kg())


func _finir(poste: Node) -> float:
	if poste is Forge:
		poste.tole.lieu = Forge.Tole.Lieu.FORME
		poste.tole.rouler(1.0)
	poste.en_attente = poste.tole.scanner() if poste is Forge else poste.cage.ebauche.scanner()
	var kg: float = poste.en_attente.masse_tole_kg
	poste.nommer("essai")
	return kg


## La première plaque est là. Une pièce finie emporte son cuivre, et sans cuivre il n'y en a pas d'autre.
func test_le_cuivre_se_rapporte(p_arbre: SceneTree) -> bool:
	await _ouvrir(p_arbre)
	var f := jeu.forge
	var ok := _dire("Au départ, une plaque et un anneau attendent", not f.vide and not f.cage.vide, [f.vide, f.cage.vide])
	var avant := _total_kg()
	ok = _dire("Cuivre en tout (kg), attendu 5", absf(avant - 5.0) < 1e-6, avant) and ok
	f.neuve()
	f.cage.refondre()
	ok = _dire("Refondre ne coûte rien", not f.vide and not f.cage.vide and absf(_total_kg() - avant) < 1e-9, _total_kg()) and ok
	var parti := _finir(f) + _finir(f.cage)
	ok = _dire("Plus de cuivre : les deux postes sont vides", f.vide and f.cage.vide, [f.vide, f.cage.vide]) and ok
	ok = _dire("Il ne manque que ce que les pièces ont emporté (kg)", absf(_total_kg() + parti - avant) < 1e-6, _total_kg()) and ok
	f.cage.frapper(0)
	ok = _dire("Un marteau ne frappe pas dans le vide", not f.cage.cage.lance[0], f.cage.cage.lance) and ok

	var garde := jeu.etat()
	jeu.commencer(garde)
	f = jeu.forge
	ok = _dire("La partie s'en souvient", f.vide and f.cage.vide, [f.vide, f.cage.vide]) and ok

	# 1 kg ne suffit pas pour une plaque de 2 kg, et il reste par terre.
	var ici := jeu.reperer(f.to_global(Vector3(0.0, 0.0, 3.0)))
	jeu.etaler({"cuivre": 1.0}, ici.x, ici.y)
	f.entrer(jeu.joueur)
	ok = _dire("1 kg : trop peu, on n'y touche pas", f.vide and absf(_autour_kg() - 1.0) < 1e-6, _autour_kg()) and ok
	f.sortir()
	jeu.etaler({"cuivre": 5.0}, ici.x, ici.y)
	avant = _total_kg()
	f.entrer(jeu.joueur)
	ok = _dire("6 kg devant l'atelier : une plaque, il en reste 4", not f.vide and absf(_autour_kg() - 4.0) < 1e-6, _autour_kg()) and ok
	f.sortir()
	f.cage.entrer(jeu.joueur)
	ok = _dire("Puis un anneau, il en reste 1", not f.cage.vide and absf(_autour_kg() - 1.0) < 1e-6, _autour_kg()) and ok
	f.cage.sortir()
	ok = _dire("Le compte y est (kg)", absf(_total_kg() - avant) < 1e-6, [_total_kg(), avant]) and ok

	# Et avec le sac.
	_finir(f)
	scene.get_node("Recolte").sac.cuivre += 1.5
	f.entrer(jeu.joueur)
	ok = _dire("Le sac complète ce qui traîne", not f.vide and absf(_autour_kg() - 0.5) < 1e-6, _autour_kg()) and ok
	f.sortir()
	_fermer()
	return ok
