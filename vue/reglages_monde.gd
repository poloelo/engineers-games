extends VBoxContainer
## Les réglages d'un monde : sa graine, et un curseur par caractère de monde/reglages.gd.
## Sert à la page « Nouvelle partie » et au panneau de dev. Pour un réglage de plus : Reglages.CURSEURS et NOMS.

const Reglages := preload("res://monde/reglages.gd")
const Habillage := preload("res://vue/habillage.gd")

const NOMS := {"relief": "Relief", "densite": "Densité", "milieux": "Taille des biomes", "etrange": "Étrangeté", "hostile": "Danger",
		"feu_taille": "Feu : taille", "feu_gravite": "Feu : gravité", "feu_relief": "Feu : relief",
		"toxique_taille": "Toxique : taille", "toxique_gravite": "Toxique : gravité", "toxique_relief": "Toxique : relief", "toxique_brume": "Toxique : brume",
		"glace_taille": "Glace : taille", "glace_gravite": "Glace : gravité", "glace_relief": "Glace : relief"}

var graine := LineEdit.new()
var curseurs: Dictionary[String, HSlider] = {}


func _init() -> void:
	var h := HBoxContainer.new()
	graine.max_length = 24
	graine.custom_minimum_size.y = 40.0
	graine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(graine)
	h.add_child(Habillage.bouton("Au hasard", tirer, 40.0))
	add_child(Habillage.ligne("Graine", h))
	# Les curseurs des autres planètes sont repliés : il y en a dix.
	var autres := VBoxContainer.new()
	autres.add_theme_constant_override("separation", 12)
	autres.hide()
	var plier := Habillage.bouton("Les autres planètes", func() -> void: autres.visible = not autres.visible, 40.0)
	for nom: String in Reglages.CURSEURS:
		var b: Array = Reglages.CURSEURS[nom]
		var c := Habillage.curseur(b[0], b[1], 1.0)
		curseurs[nom] = c
		(autres if "_" in nom else self).add_child(Habillage.ligne(NOMS.get(nom, nom.capitalize()), c))
	add_child(plier)
	add_child(autres)


func tirer() -> void:
	graine.text = str(Reglages.au_hasard().graine)


## Un mot marche aussi comme graine.
func lire() -> Reglages:
	var d := {"graine": int(graine.text) if graine.text.is_valid_int() else absi(hash(graine.text)) % 1000000}
	for nom in curseurs:
		d[nom] = curseurs[nom].value
	return Reglages.lire(d)


func montrer(reglages: Reglages) -> void:
	graine.text = str(reglages.graine)
	for nom in curseurs:
		curseurs[nom].value = reglages.get(nom)
