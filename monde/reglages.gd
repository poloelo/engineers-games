extends RefCounted
## Ce qu'on choisit avant de créer un monde. Mêmes réglages, même monde.
## 1 est la valeur normale de chaque curseur.

const CURSEURS := {  # nom : [minimum, maximum]
	"relief": [0.4, 1.8],  # hauteur des plateaux, des tours et des ravins
	"densite": [0.3, 2.0],  # rochers, arbres, arches
	"milieux": [0.6, 1.5],  # taille des biomes
	"etrange": [0.0, 2.0],  # jardins suspendus, plantes-ballons, tours
	"hostile": [0.0, 2.0],  # lave, crevasses, terres de feu
	# Les autres planètes : voir monde/astres.gd.
	"feu_taille": [0.5, 1.6],
	"feu_gravite": [0.3, 2.0],
	"feu_relief": [0.4, 1.8],
	"toxique_taille": [0.5, 1.6],
	"toxique_gravite": [0.3, 2.0],
	"toxique_relief": [0.4, 1.8],
	"toxique_brume": [0.0, 2.0],
	"glace_taille": [0.6, 2.0],
	"glace_gravite": [0.4, 3.0],
	"glace_relief": [0.4, 1.8],
}

var graine := 8
var relief := 1.0
var densite := 1.0
var milieux := 1.0
var etrange := 1.0
var hostile := 1.0
var feu_taille := 1.0
var feu_gravite := 1.0
var feu_relief := 1.0
var toxique_taille := 1.0
var toxique_gravite := 1.0
var toxique_relief := 1.0
var toxique_brume := 1.0
var glace_taille := 1.0
var glace_gravite := 1.0
var glace_relief := 1.0


func _init(p_graine := 8) -> void:
	graine = p_graine


static func au_hasard() -> RefCounted:
	return new(randi_range(1, 999999))


func en_texte() -> Dictionary:
	var d := {"graine": graine}
	for nom: String in CURSEURS:
		d[nom] = get(nom)
	return d


static func lire(d: Dictionary) -> RefCounted:
	var r := new(int(d.get("graine", 8)))
	for nom: String in CURSEURS:
		r.set(nom, clampf(float(d.get(nom, 1.0)), CURSEURS[nom][0], CURSEURS[nom][1]))
	return r
