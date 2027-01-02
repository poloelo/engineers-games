extends RefCounted
## Ce qui suit le joueur d'une partie à l'autre : sa souris, son écran, son dernier personnage.

const BORNES := {  # minimum, maximum, normal
	"souris": [0.2, 3.0, 1.0],
	"champ": [55.0, 100.0, 70.0],  # degrés, de haut en bas
	"volume": [0.0, 1.0, 1.0],
}

static var fichier := "user://preferences.cfg"
static var valeurs := {"souris": 1.0, "champ": 70.0, "volume": 1.0, "plein_ecran": false}
static var personnage := {}


static func charger() -> void:
	var f := ConfigFile.new()
	if f.load(fichier) != OK:
		return
	for nom: String in BORNES:
		valeurs[nom] = clampf(float(f.get_value("reglages", nom, BORNES[nom][2])), BORNES[nom][0], BORNES[nom][1])
	valeurs.plein_ecran = bool(f.get_value("reglages", "plein_ecran", false))
	personnage = f.get_value("joueur", "personnage", {})


static func garder() -> void:
	var f := ConfigFile.new()
	for nom: String in valeurs:
		f.set_value("reglages", nom, valeurs[nom])
	f.set_value("joueur", "personnage", personnage)
	f.save(fichier)
