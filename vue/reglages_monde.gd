extends VBoxContainer
## Les réglages d'un monde : sa graine, et un curseur par caractère de monde/reglages.gd.
## Sert à la page « Nouvelle partie » et au panneau de dev. Pour un réglage de plus : Reglages.CURSEURS et NOMS.

const Reglages := preload("res://monde/reglages.gd")
const Habillage := preload("res://vue/habillage.gd")

const NOMS := {"relief": "Relief", "densite": "Densité", "milieux": "Taille des biomes", "etrange": "Étrangeté", "hostile": "Danger"}

## Les autres planètes, selon le début du nom de leurs curseurs : une section repliée chacune.
const PLANETES := {"feu": "Planète de feu", "toxique": "Planète toxique", "glace": "Planète de glace"}
const NOMS_PLANETE := {"taille": "Taille", "gravite": "Gravité", "relief": "Relief", "brume": "Brume"}

var graine := LineEdit.new()
var sections: Dictionary[String, VBoxContainer] = {}
var curseurs: Dictionary[String, HSlider] = {}


func _init() -> void:
	var h := HBoxContainer.new()
	graine.max_length = 24
	graine.custom_minimum_size.y = 40.0
	graine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(graine)
	h.add_child(Habillage.bouton("Au hasard", tirer, 40.0))
	add_child(Habillage.ligne("Graine", h))
	for nom: String in Reglages.CURSEURS:
		var b: Array = Reglages.CURSEURS[nom]
		var c := Habillage.curseur(b[0], b[1], 1.0)
		curseurs[nom] = c
		var planete := nom.get_slice("_", 0)
		if planete in PLANETES and nom != planete:
			var reste := nom.trim_prefix(planete + "_")
			_section(planete).add_child(Habillage.ligne(NOMS_PLANETE.get(reste, reste.capitalize()), c))
		else:
			add_child(Habillage.ligne(NOMS.get(nom, nom.capitalize()), c))


func _section(planete: String) -> VBoxContainer:
	if planete not in sections:
		var b := Habillage.bouton(PLANETES[planete], func() -> void: _deplier(planete), 36.0)
		add_child(b)
		sections[planete] = VBoxContainer.new()
		sections[planete].hide()
		add_child(sections[planete])
	return sections[planete]


## Une seule section ouverte à la fois : la page garde à peu près sa hauteur.
func _deplier(planete: String) -> void:
	for nom in sections:
		sections[nom].visible = nom == planete and not sections[nom].visible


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
