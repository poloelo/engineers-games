extends RefCounted
## Les parties gardées : un fichier par partie, et une petite image à côté.

const ANCIENNE := "user://monde.json"  ## Du temps où il n'y avait qu'une partie.

var dossier := "user://parties/"


## De la dernière jouée à la plus ancienne : {fichier, nom, personnage, monde, graine, dev, duree_s, date_s, image}.
func lister() -> Array[Dictionary]:
	_reprendre_l_ancienne()
	var liste: Array[Dictionary] = []
	for f in DirAccess.get_files_at(dossier) if DirAccess.dir_exists_absolute(dossier) else PackedStringArray():
		if f.get_extension() != "json":
			continue
		var json := JSON.new()
		var e: Variant = json.data if json.parse(FileAccess.get_file_as_string(dossier + f)) == OK else null
		if e is not Dictionary or not e.has("joueur") or not e.has("monde"):
			continue
		liste.append({"fichier": dossier + f, "nom": e.get("nom", ""), "personnage": e.get("personnage", {}).get("nom", ""),
				"monde": e.monde, "graine": int(e.monde.get("graine", 0)), "dev": bool(e.get("dev", true)), "duree_s": float(e.get("duree_s", 0.0)),
				"date_s": FileAccess.get_modified_time(dossier + f), "image": image(dossier + f)})
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.date_s > b.date_s or a.date_s == b.date_s and a.fichier > b.fichier)
	return liste


static func image(fichier: String) -> String:
	return fichier.get_basename() + ".png"


func nouveau_fichier() -> String:
	DirAccess.make_dir_recursive_absolute(dossier)
	var base := Time.get_datetime_string_from_system().replace(":", "-")
	var f := dossier + base + ".json"
	var i := 2
	while FileAccess.file_exists(f):
		f = "%s%s_%d.json" % [dossier, base, i]
		i += 1
	return f


## À la corbeille du système quand il y en a une : on peut encore la reprendre.
func jeter(fichier: String) -> void:
	for f: String in [fichier, image(fichier)]:
		if FileAccess.file_exists(f) and OS.move_to_trash(ProjectSettings.globalize_path(f)) != OK:
			DirAccess.remove_absolute(f)


## Copiée une seule fois, l'originale reste en place.
func _reprendre_l_ancienne() -> void:
	if DirAccess.dir_exists_absolute(dossier) or not FileAccess.file_exists(ANCIENNE):
		return
	DirAccess.make_dir_recursive_absolute(dossier)
	DirAccess.copy_absolute(ANCIENNE, dossier + "ancienne.json")
