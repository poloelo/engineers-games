extends RefCounted
## À quoi ressemble le personnage d'une partie. Des nombres et des textes seulement, pour la sauvegarde.

## Ce qu'on choisit dans une liste de formes. Chaque nom est un mesh de monde/modeles/personnage.glb ; vide : rien.
const FORMES := {
	"cheveux": ["", "cheveux_ras", "cheveux_court", "cheveux_long", "cheveux_attache", "cheveux_boucles"],
	"barbe": ["", "barbe_courte", "barbe_longue"],
	"tete": ["", "lunettes_cuir", "chapeau_casquette", "chapeau_large", "chapeau_bonnet"],
}

## Ce qu'on choisit dans une liste de couleurs.
const COULEURS := {
	"peau": ["f0cdb0", "dcab86", "c08a63", "9a6644", "6f4630", "4a2f23"],
	"poil": ["1e1a1a", "4a3226", "7c5233", "b98d4f", "a4492a", "b9b4ab"],
	"veste": ["a8803f", "8c4a32", "4e6650", "4a6076", "6f6a63", "c9b899"],
	"pantalon": ["4b4a4d", "5b4a3a", "414a55", "7a6c50", "474f3b", "2c2b30"],
}

const NOM_MAX := 18
const PRENOMS := ["Ada", "Basile", "Camille", "Denis", "Élie", "Farah", "Gustave", "Hedy", "Inès", "Joseph",
		"Katia", "Lise", "Marc", "Nour", "Olga", "Pascal", "Rosa", "Sadi", "Thomas", "Yael"]


static func au_hasard() -> Dictionary:
	var a := {"nom": PRENOMS.pick_random()}
	for quoi: String in FORMES:
		a[quoi] = randi_range(0, FORMES[quoi].size() - 1)
	a.cheveux = randi_range(1, FORMES.cheveux.size() - 1)
	a.barbe = maxi(0, randi_range(-3, FORMES.barbe.size() - 1))
	for quoi: String in COULEURS:
		a[quoi] = randi_range(0, COULEURS[quoi].size() - 1)
	a.carrure = snappedf(randf_range(0.2, 0.8), 0.05)
	return a


## Remet dans les bornes ce qui vient d'un fichier. Ce qui manque prend la première valeur utile.
static func lire(d: Dictionary) -> Dictionary:
	var a := {"nom": str(d.get("nom", "")).strip_edges().left(NOM_MAX), "carrure": clampf(float(d.get("carrure", 0.5)), 0.0, 1.0)}
	for quoi: String in FORMES:
		a[quoi] = clampi(int(d.get(quoi, 2 if quoi == "cheveux" else 0)), 0, FORMES[quoi].size() - 1)
	for quoi: String in COULEURS:
		a[quoi] = clampi(int(d.get(quoi, 1)), 0, COULEURS[quoi].size() - 1)
	return a


static func couleur(a: Dictionary, quoi: String) -> Color:
	return Color(COULEURS[quoi][a[quoi]])
