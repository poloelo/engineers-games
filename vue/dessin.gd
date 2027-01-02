extends Node2D
## Dessine les pièces du monde bleu, en mètres. Tout ce qui bouge est lu dans la simulation.
## Le remplissage blanc d'une chambre montre sa pression. En orange : ce qui bloque, glisse ou casse.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Axes := preload("res://sim/axes.gd")
const Mouvement := preload("res://sim/mouvement.gd")
const Rateau := preload("res://sim/rateau.gd")
const Plateau := preload("res://sim/plateau.gd")
const Foreuse := preload("res://sim/foreuse.gd")
const Roulage := preload("res://sim/roulage.gd")

const FOND := Color(0.055, 0.2, 0.42)
const TRAIT := Color(0.93, 0.97, 1.0)
const FIN := Color(0.93, 0.97, 1.0, 0.55)
const EAU := Color(0.35, 0.65, 1.0, 0.35)
const MAL := Color(1.0, 0.55, 0.2)
const MOUVEMENT := Color(1.0, 0.86, 0.45)
## La couleur de ce qui passe par une attache ou un lien.
const COULEURS := {"gaz": TRAIT, "eau": Color(0.45, 0.78, 1.0), "chute": Color(0.45, 0.78, 1.0), "pousse": MOUVEMENT,
		"tourne": MOUVEMENT, "courroie": MOUVEMENT, "charbon": Color(0.72, 0.72, 0.78), "fumee": Color(0.72, 0.72, 0.78),
		"bras": MOUVEMENT, "levier": MOUVEMENT, "fil": Color(0.55, 1.0, 0.65)}
const PRESSION_PLEINE_PA := 1.0e6  # surpression dessinée en blanc presque plein
const JAUGE_MAX_PA := 1.2e6
const JAUGE_RAYON_M := 0.045
const JAUGE_FORGEE_PA := 2.4e6
const PAROI_M := 0.008  # dessinée plus épaisse qu'en vrai, sinon on ne la verrait pas
const RESSORT_REPOS_TOURS := 2.5  # dessinée avec peu de spires, sinon elle ne se lit pas. Chaque tour de l'axe en ajoute bien un.
const RAMPE_SEULE_M := 0.45  # le sol sous un plateau sans roues
const PAS_POINTS_M := 0.05
const LUMIERE_M := Machine.EXCENTRIQUE_M - Machine.RECOUVREMENT_M

## Du fond vers l'avant.
const ORDRE := ["trou_charbon", "trou_eau", "trou_fumee", "trou_chute", "trou_axe", "trou_levier", "trou_fil", "puits", "foyer", "chaudiere", "forgee", "volant", "roue_pales", "roue", "plateau", "rateau", "toupie", "poulie", "embrayage",
		"engrenage", "frein", "sirene", "ressort", "dynamo", "aiguille", "balancier", "cliquet", "treuil", "marteau", "lampe", "regulateur",
		"pile", "ampoule", "interrupteur", "robinet", "sifflet", "cylindre", "pompe", "tiroir", "soupape", "manivelle", "excentrique"]

var plan: Plan
var mecanisme: Mecanisme
var monde: MondeBleu

var _px := 0.002  # un pixel, en mètres
var _base := Transform2D.IDENTITY
var _en_pixels := false  # y descend : voir toile() dans monde/monde_bleu.gd
var _couleur := TRAIT


func _survole(id: String, nom := "") -> bool:
	return false


func _dessiner(id: String) -> void:
	var piece: Dictionary = plan.pieces[id]
	var ici := Pieces.position(piece)
	match piece.type:
		"cylindre", "tiroir", "pompe":
			var u := Pieces.direction(plan, id)
			_repere(Transform2D(u, Pieces.dessus(u), ici))
		_:
			_repere(Transform2D(0.0, ici))
	call("_" + piece.type, id, piece)
	_repere(Transform2D.IDENTITY)
	_couleur = TRAIT


func _repere(t: Transform2D) -> void:
	draw_set_transform_matrix(_base * t)


func _angle(id: String) -> float:
	return mecanisme.axes.angle_rad[mecanisme.axe_de[id]]


## Une pièce dont l'axe ne peut pas tourner se dessine en orange.
func _marquer_blocage(id: String) -> void:
	if mecanisme.axes.est_bloque(mecanisme.axe_de[id]):
		_couleur = MAL


# --- Trous ---

func _trou(remplir: Callable) -> void:
	draw_circle(Vector2.ZERO, 0.04, FOND.darkened(0.45))
	_cercle(Vector2.ZERO, 0.04, 2.5)
	remplir.call()


func _trou_charbon(_id: String, _piece: Dictionary) -> void:
	_trou(func() -> void:
		for p: Vector2 in [Vector2(-0.014, -0.01), Vector2(0.013, -0.012), Vector2(0.0, 0.012)]:
			var bloc := PackedVector2Array()
			for i in 6:
				bloc.append(p + Vector2.from_angle(i * TAU / 5.0 + p.x * 40.0) * 0.011)
			_trait(bloc, 1.5))


func _trou_eau(_id: String, _piece: Dictionary) -> void:
	_trou(func() -> void:
		for y: float in [-0.012, 0.004]:
			var vague := PackedVector2Array()
			for i in 13:
				vague.append(Vector2(-0.024 + 0.004 * i, y + 0.004 * sin(i * TAU / 6.0)))
			_trait(vague, 1.5))


func _trou_fumee(_id: String, _piece: Dictionary) -> void:
	_trou(func() -> void:
		for p: Vector2 in [Vector2(-0.01, -0.012), Vector2(0.006, 0.0), Vector2(-0.004, 0.015)]:
			_cercle(p, 0.009 + 0.2 * absf(p.y) * 0.3, 1.5))


func _trou_axe(id: String, _piece: Dictionary) -> void:
	_marquer_blocage(id)
	_trou(func() -> void:
		var angle := _angle(id)
		_cercle(Vector2.ZERO, 0.02, 2.0)
		_ligne(Vector2.from_angle(angle) * 0.02, Vector2.from_angle(angle + PI) * 0.02, 1.5))


## Une manette : sa tringle part du pied, et va bouger un levier dans la machine.
func _trou_levier(id: String, _piece: Dictionary) -> void:
	var position: float = mecanisme.manettes[id].position
	var pied := Vector2(0.0, -Pieces.MANETTE_PIED_M)
	_boite(Rect2(-0.022, pied.y - 0.016, 0.044, 0.02), _gras(id), 0.2)
	draw_arc(pied, MondeBleu.MANETTE_M, Pieces.manette_rad(1.0), Pieces.manette_rad(0.0), 16, FIN, _px)
	for butee: float in [0.0, 1.0]:
		var u := Vector2.from_angle(Pieces.manette_rad(butee))
		_ligne(pied + u * (MondeBleu.MANETTE_M - 0.006), pied + u * (MondeBleu.MANETTE_M + 0.006), 1.0, FIN)
	var bout := MondeBleu.bout_manette_m(position)
	_ligne(pied, bout, _gras(id, "position") + 2.0, MOUVEMENT)
	draw_circle(bout, 0.012, MOUVEMENT)


# --- Feu, eau, vapeur ---

func _foyer(id: String, _piece: Dictionary) -> void:
	var f := Rect2(-0.5 * Pieces.FOYER_M, Pieces.FOYER_M)
	_boite(f, _gras(id, "feu"))
	var grille := f.position.y + 0.03
	_ligne(Vector2(f.position.x, grille), Vector2(f.end.x, grille), 1.0, FIN)
	var etat: Dictionary = mecanisme.foyers[id]
	# La hauteur des flammes suit la puissance, le tas la quantité de charbon.
	var part: float = etat.puissance_w / (3000.0 * Machine.FEU_MAX)
	var charbon: float = 1.0 if etat.alimente else etat.charbon_kg / Mecanisme.CHARBON_KG
	for i in 7:
		var x := f.position.x + (i + 0.5) * f.size.x / 7.0
		if charbon > i / 7.0:
			draw_arc(Vector2(x, grille), 0.012, 0.0, PI, 8, FIN, _px)
		var haut := (f.size.y - 0.035) * clampf(sqrt(maxf(0.0, part)) * randf_range(0.8, 1.0), 0.0, 1.0)
		if haut > 0.004:
			_trait(PackedVector2Array([Vector2(x - 0.014, grille), Vector2(x - 0.008, grille + 0.5 * haut),
					Vector2(x, grille + haut), Vector2(x + 0.008, grille + 0.5 * haut), Vector2(x + 0.014, grille)]), 1.5)


func _chaudiere(id: String, piece: Dictionary) -> void:
	var etat: Dictionary = mecanisme.chaudieres[id]
	var surpression: float = etat.chambre.pression_pa() - 101325.0
	var r: float = piece.rayon_m
	var longueur := Pieces.longueur_chaudiere_m(piece)
	var corps := Rect2(-0.5 * longueur, -r, longueur, 2.0 * r)
	# Le niveau d'eau d'un cylindre couché : on cherche la hauteur qui donne le bon volume.
	var part := clampf(etat.chambre.eau_kg / 1000.0 / etat.chambre.volume_m3, 0.0, 1.0)
	var bas := 0.0
	var haut := 2.0 * r
	for i in 16:
		var h := 0.5 * (bas + haut)
		var demi := acos(1.0 - h / r)
		if (demi - sin(demi) * cos(demi)) / PI < part:
			bas = h
		else:
			haut = h
	draw_rect(corps, FOND)
	draw_rect(corps, _gaz(surpression))
	draw_rect(Rect2(corps.position, Vector2(corps.size.x, bas)), EAU)
	_ligne(corps.position + Vector2(0.0, bas), corps.position + Vector2(corps.size.x, bas), 1.0)
	var trou := 0.0
	var contour := PackedVector2Array([Vector2(trou + 0.05, r), corps.end, Vector2(corps.end.x, -r),
			corps.position, Vector2(corps.position.x, r), Vector2(trou - 0.05, r)])
	if etat.eclatee:
		_couleur = MAL
		contour.insert(0, Vector2(trou + 0.03, r + 0.05))
		contour.append(Vector2(trou - 0.035, r + 0.04))
	else:
		contour.append(contour[0])
	_trait(contour, _gras(id, "rayon_m") + 1.0)
	# Manomètre : l'aiguille est la pression, le trait épais ce que tient la paroi.
	var centre := Vector2(corps.position.x + 0.05, r + 0.02 + JAUGE_RAYON_M)
	_ligne(Vector2(centre.x, r), centre - Vector2(0.0, JAUGE_RAYON_M), 2.0)
	_cercle(centre, JAUGE_RAYON_M, 2.0)
	for i in 7:
		var bras := _jauge(i * JAUGE_MAX_PA / 6.0)
		_ligne(centre + bras * 0.85, centre + bras, 1.0, FIN)
	var tient := mecanisme.tenue_chaudiere_pa(id)
	var limite := _jauge(tient)
	_ligne(centre + limite * 0.65, centre + limite, 4.0, MAL)
	_ligne(centre, centre + _jauge(surpression) * 0.8, 2.0, MAL if surpression > 0.8 * tient else TRAIT)


func _jauge(pression_pa: float, plein_pa := JAUGE_MAX_PA) -> Vector2:
	var part := clampf(pression_pa / plein_pa, 0.0, 1.0)
	return Vector2.from_angle(lerpf(1.25 * PI, -0.25 * PI, part)) * JAUGE_RAYON_M


func _soupape(id: String, piece: Dictionary) -> void:
	var levee := mecanisme.gaz.aire_m2[mecanisme.soupapes[id].passage] / Mecanisme.SOUPAPE_M2 * 0.008
	var haut: float = MondeBleu.SOUPAPE_BASE_M + piece.pression_pa * MondeBleu.SOUPAPE_M_PA
	_ligne(Vector2(-0.012, 0.0), Vector2(-0.012, 0.014), 2.0)
	_ligne(Vector2(0.012, 0.0), Vector2(0.012, 0.014), 2.0)
	_ligne(Vector2(-0.018, 0.015 + levee), Vector2(0.018, 0.015 + levee), 3.0)
	# Le ressort, serré par la vis du haut.
	var ressort := PackedVector2Array()
	for i in 9:
		ressort.append(Vector2(0.01 * (1.0 if i % 2 == 0 else -1.0), lerpf(0.017 + levee, haut, i / 8.0)))
	_trait(ressort, 1.5)
	_ligne(Vector2(-0.016, haut), Vector2(0.016, haut), _gras(id, "pression_pa") + 1.0)


func _tiroir(id: String, _piece: Dictionary) -> void:
	var b := 0.02
	var demi := 0.5 * LUMIERE_M
	var plein := demi + Machine.RECOUVREMENT_M
	var tiroir := -mecanisme.tiroir_m(id)
	draw_rect(Rect2(-0.18, -b, 0.255, 2.0 * b), FOND)
	# À droite du plein, la vapeur de la chaudière. À gauche, l'échappement.
	draw_rect(Rect2(tiroir, -b, 0.075 - tiroir, 2.0 * b), _gaz(_pression_admission(id)))
	_trait(PackedVector2Array([Vector2(demi, -b), Vector2(0.075, -b), Vector2(0.075, b), Vector2(-0.18, b),
			Vector2(-0.18, -b), Vector2(-0.075, -b), Vector2(-0.075, -b - 0.04)]), _gras(id))
	_trait(PackedVector2Array([Vector2(-demi, -b), Vector2(-0.055, -b), Vector2(-0.055, -b - 0.04)]), _gras(id))
	for centre: float in [tiroir, tiroir - 0.13]:
		var bloc := Rect2(centre - plein, -b, 2.0 * plein, 2.0 * b)
		draw_rect(bloc, FOND)
		_boite(bloc, 1.5, 0.2)
		_hachures(bloc)
	_ligne(Vector2(tiroir - 0.13 + plein, 0.0), Vector2(tiroir - plein, 0.0), 2.0)
	_ligne(Vector2(tiroir + plein, 0.0), Vector2(tiroir + 0.3, 0.0), 2.0)
	_cercle(Vector2(tiroir + 0.3, 0.0), 0.006, 1.5)


func _pression_admission(id: String) -> float:
	var bout := Pieces.voisin(plan, id, "admission")
	return mecanisme.chaudieres[bout[0]].chambre.pression_pa() - 101325.0 if bout and mecanisme.chaudieres.has(bout[0]) else 0.0


func _cylindre(id: String, piece: Dictionary) -> void:
	var etat: Dictionary = mecanisme.cylindres[id]
	var demi: float = 0.5 * piece.diametre_m
	var piston: float = Machine.VOLUME_MORT * piece.course_m + etat.course_faite_m
	draw_rect(Rect2(0.0, -demi, piston, 2.0 * demi), _gaz(etat.chambre.pression_pa() - 101325.0))
	# Le passage vers le tiroir débouche dans le volume mort.
	var ouvert := minf(LUMIERE_M, Machine.VOLUME_MORT * piece.course_m)
	var arrivee := demi + PAROI_M + 0.02
	_ligne(Vector2(0.0, arrivee), Vector2(0.0, demi), 2.0)
	_ligne(Vector2(LUMIERE_M, arrivee), Vector2(ouvert, demi), 2.0)
	_corps(id, piece, piston, ouvert, etat)


func _pompe(id: String, piece: Dictionary) -> void:
	var etat: Dictionary = mecanisme.pompes[id]
	var demi: float = 0.5 * piece.diametre_m
	var piston: float = Machine.VOLUME_MORT * piece.course_m + etat.course_faite_m
	var plein: float = etat.contenu_kg / 1000.0 / etat.aire_m2
	draw_rect(Rect2(0.0, -demi, minf(piston, plein + Machine.VOLUME_MORT * piece.course_m), 2.0 * demi), EAU)
	for y: float in [demi, -demi - 0.02]:
		_ligne(Vector2(0.002, y), Vector2(0.002, y + 0.02), 2.0)
		_ligne(Vector2(0.022, y), Vector2(0.022, y + 0.02), 2.0)
	_corps(id, piece, piston, 0.0, etat)


## La boîte, le piston et sa tige : pareil pour un cylindre et une pompe.
func _corps(id: String, piece: Dictionary, piston: float, ouvert: float, etat: Dictionary) -> void:
	var demi: float = 0.5 * piece.diametre_m
	var e := PAROI_M
	var bout: float = 1.1 * piece.course_m + MondeBleu.PISTON_M + 0.01
	var gras := _gras(id, "diametre_m")
	if etat.get("eclate", false):
		_couleur = MAL
	_paroi(Rect2(ouvert, demi, bout - ouvert, e), gras)
	if etat.get("eclate", false):
		var trou: float = 0.35 * piece.course_m
		var large: float = 0.15 * piece.course_m
		_paroi(Rect2(0.0, -demi - e, trou - large, e), gras)
		_paroi(Rect2(trou + large, -demi - e, bout - trou - large, e), gras)
		_ligne(Vector2(trou - large, -demi - e), Vector2(trou - 0.6 * large, -demi - 0.035), 2.5)
		_ligne(Vector2(trou + large, -demi - e), Vector2(trou + 0.5 * large, -demi - 0.03), 2.5)
	else:
		_paroi(Rect2(0.0, -demi - e, bout, e), gras)
	_paroi(Rect2(-e, -demi - e, e, 2.0 * (demi + e)), 2.0)
	for y: float in [demi, -demi - e]:
		_paroi(Rect2(bout, y - 0.004, 0.006, e + 0.008), _gras(id, "course_m"))
	_couleur = MAL if etat.impossible or etat.course_faite_m > piece.course_m else TRAIT
	var bloc := Rect2(piston, -demi, MondeBleu.PISTON_M, 2.0 * demi)
	draw_rect(bloc, FOND)
	_boite(bloc, _gras(id), 0.2)
	_hachures(bloc)
	var crosse: float = piston + piece.course_m + Pieces.TIGE_M
	for y: float in [-0.005, 0.005]:
		_ligne(Vector2(piston + MondeBleu.PISTON_M, y), Vector2(crosse, y), 1.5)
	_boite(Rect2(crosse - 0.015, -0.018, 0.03, 0.036), 2.0, 0.2)


func _puits(id: String, piece: Dictionary) -> void:
	var fond: float = -piece.profondeur_m * MondeBleu.PUITS_ECHELLE
	var part: float = mecanisme.puits[id].eau_kg / Mecanisme.PUITS_EAU_KG
	# La nappe est au fond : 4 cm d'eau quand il est plein.
	draw_rect(Rect2(-0.05, fond, 0.1, 0.04 * part), Color(EAU, 0.7))
	_ligne(Vector2(-0.05, fond + 0.04 * part), Vector2(0.05, fond + 0.04 * part), 1.0)
	_ligne(Vector2(-0.05, 0.01), Vector2(-0.05, fond), 2.0)
	_ligne(Vector2(0.05, 0.01), Vector2(0.05, fond), 2.0)
	_ligne(Vector2(-0.05, fond), Vector2(0.05, fond), _gras(id, "profondeur_m"))
	_ligne(Vector2(0.0, 0.0), Vector2(0.0, fond + 0.01), 1.0, FIN)
	for x: float in [-0.05, 0.05]:
		for i in 4:
			var a := Vector2(x + signf(x) * 0.012 * i, 0.0)
			_ligne(a, a + Vector2(signf(x) * 0.012, -0.015), 1.0, FIN)
		_ligne(Vector2(x, 0.0), Vector2(x + signf(x) * 0.05, 0.0), 2.0)


func _robinet(id: String, _piece: Dictionary) -> void:
	var ouvert: float = mecanisme.leviers[id].tenue
	_trait(PackedVector2Array([Vector2(-0.04, 0.016), Vector2(-0.04, -0.016), Vector2(0.04, 0.016), Vector2(0.04, -0.016), Vector2(-0.04, 0.016)]), _gras(id))
	draw_circle(Vector2.ZERO, 0.011, FOND)
	_cercle(Vector2.ZERO, 0.011, 2.0)
	# Le levier est dans le sens du tuyau quand il est ouvert, en travers quand il est fermé.
	var bout := Vector2.from_angle((1.0 - ouvert) * 0.5 * PI) * MondeBleu.LEVIER_M
	_ligne(Vector2.ZERO, bout, _gras(id, "ouverture") + 1.5, TRAIT if ouvert > 0.02 else MAL)
	if mecanisme.leviers[id].manettes:
		_ligne(bout, Vector2(0.0, 0.055), 2.0, MOUVEMENT)
	if mecanisme.leviers[id].regulateurs:
		# Ce que le régulateur en ferme : un volet qui descend dans le passage.
		var reste: float = mecanisme.gaz.aire_m2[mecanisme.robinets[id].passage] / Mecanisme.ROBINET_M2
		_ligne(Vector2(0.0, 0.016), Vector2(0.0, 0.055), 2.0, MOUVEMENT)
		_ligne(Vector2(0.0, 0.016), Vector2(0.0, 0.016 - 0.032 * (1.0 - reste)), 4.0, MOUVEMENT)


func _sifflet(id: String, piece: Dictionary) -> void:
	var bas := MondeBleu.SIFFLET_PIED_M
	var haut: float = bas + piece.longueur_m
	_ligne(Vector2(-0.006, 0.0), Vector2(-0.006, bas - 0.01), 2.0)
	_ligne(Vector2(0.006, 0.0), Vector2(0.006, bas - 0.01), 2.0)
	_ligne(Vector2(-0.017, bas - 0.01), Vector2(0.017, bas - 0.01), 2.5)
	_trait(PackedVector2Array([Vector2(-0.015, bas), Vector2(-0.015, haut), Vector2(0.015, haut), Vector2(0.015, bas)]), _gras(id, "longueur_m"))
	# L'onde dans le tube : un quart de longueur, large en bas et nulle au fond.
	if _siffle(id) > 0.0:
		for cote: float in [-1.0, 1.0]:
			var onde := PackedVector2Array()
			for i in 13:
				var part := i / 12.0
				onde.append(Vector2(cote * 0.011 * cos(part * 0.5 * PI), lerpf(bas, haut, part)))
			_trait(onde, 1.5, EAU.lightened(0.5))


func _siffle(id: String) -> float:
	return maxf(0.0, mecanisme.gaz.debit_kg[mecanisme.sifflets[id].passage]) if mecanisme.sifflets.has(id) else 0.0


func _trou_chute(id: String, piece: Dictionary) -> void:
	# La colonne d'eau au-dessus : sa hauteur fait la vitesse du jet.
	var haut: float = 0.04 + piece.hauteur_m * MondeBleu.CHUTE_ECHELLE
	draw_rect(Rect2(-0.018, 0.03, 0.036, haut - 0.03), EAU)
	_ligne(Vector2(-0.018, 0.03), Vector2(-0.018, haut), 1.5)
	_ligne(Vector2(0.018, 0.03), Vector2(0.018, haut), 1.5)
	_ligne(Vector2(-0.018, haut), Vector2(0.018, haut), _gras(id, "hauteur_m"))
	_trou_eau(id, piece)


# --- Pièces qui tournent ---

func _roue_pales(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = piece.rayon_m
	var angle := _angle(id)
	_cercle(Vector2.ZERO, 0.72 * r, _gras(id))
	for i in 12:
		var u := Vector2.from_angle(angle + i * TAU / 12.0)
		_ligne(u * 0.72 * r, u * r, _gras(id, "rayon_m") + 1.0)
		if i % 2 == 0:
			_ligne(u * 0.02, u * 0.72 * r, 1.0, Color(_couleur, 0.55))
	_ligne(Vector2.from_angle(angle) * 0.72 * r, Vector2.from_angle(angle) * r, 5.0, MOUVEMENT)
	_moyeu(id)
	_couleur = TRAIT
	var etat: Dictionary = mecanisme.roues[id]
	# Les deux buses et leurs jets : la force de chacun fait sa largeur.
	var vapeur := Vector2(-0.1, r - 0.01)
	_trait(PackedVector2Array([vapeur + Vector2(0.0, 0.012), vapeur + Vector2(0.045, 0.005), vapeur + Vector2(0.045, -0.005), vapeur + Vector2(0.0, -0.012)]), 2.0)
	if etat.couple_vapeur_nm < 0.0:
		_ligne(vapeur + Vector2(0.05, 0.0), vapeur + Vector2(0.14, 0.0), 2.0 + 6.0 * sqrt(-etat.couple_vapeur_nm), Color(TRAIT, 0.7))
	var eau := Vector2(r - 0.01, 0.1)
	_trait(PackedVector2Array([eau + Vector2(0.012, 0.0), eau + Vector2(0.007, -0.04), eau + Vector2(-0.007, -0.04), eau + Vector2(-0.012, 0.0)]), 2.0)
	if etat.couple_eau_nm < 0.0:
		_ligne(eau + Vector2(0.0, -0.045), eau + Vector2(0.0, -0.13), 3.0 + 3.0 * sqrt(-etat.couple_eau_nm), Color(0.55, 0.8, 1.0, 0.8))


func _lampe(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var etat: Dictionary = mecanisme.lampes[id]
	# La bobine de la dynamo, grosse de ses tours de fil.
	var r: float = MondeBleu.LAMPE_BOBINE_M + piece.tours * MondeBleu.LAMPE_M_PAR_TOUR
	draw_circle(Vector2.ZERO, r, Color(FOND, 0.8))
	_cercle(Vector2.ZERO, r, _gras(id, "tours"))
	for i in 6:
		var u := Vector2.from_angle(_angle(id) + i * TAU / 6.0)
		_ligne(u * 0.0125, u * r, 1.0)
	_moyeu(id)
	_couleur = MAL if etat.grillee else TRAIT
	var bulbe := Vector2(0.0, -0.33)
	_ligne(Vector2(-0.006, -r), bulbe + Vector2(-0.006, 0.05), 1.0, FIN)
	_ligne(Vector2(0.006, -r), bulbe + Vector2(0.006, 0.05), 1.0, FIN)
	_bulbe(bulbe, etat, id)


## L'éclat suit la température du filament : presque rien sous 1000 K, puis très vite.
func _bulbe(bulbe: Vector2, etat: Dictionary, id: String) -> void:
	var eclat := clampf(pow(etat.temperature_k / 2700.0, 5.0), 0.0, 1.6)
	var teinte := Color(1.0, 0.35, 0.1).lerp(Color(1.0, 0.95, 0.75), clampf((etat.temperature_k - 1000.0) / 1900.0, 0.0, 1.0))
	for i in 5:
		draw_circle(bulbe, 0.035 + 0.03 * i, Color(teinte, 0.16 * eclat))
	draw_circle(bulbe, 0.035, Color(teinte, minf(1.0, 0.75 * eclat)))
	_cercle(bulbe, 0.035, _gras(id))
	_boite(Rect2(bulbe + Vector2(-0.014, 0.033), Vector2(0.028, 0.018)), 2.0)
	if etat.grillee:
		_trait(PackedVector2Array([bulbe + Vector2(-0.012, 0.03), bulbe + Vector2(-0.014, 0.0)]), 1.5)
		_trait(PackedVector2Array([bulbe + Vector2(0.012, 0.03), bulbe + Vector2(0.01, 0.01)]), 1.5)
	else:
		_trait(PackedVector2Array([bulbe + Vector2(-0.01, 0.03), bulbe + Vector2(-0.012, 0.0), bulbe + Vector2(-0.004, 0.01),
				bulbe + Vector2(0.004, 0.0), bulbe + Vector2(0.012, 0.01), bulbe + Vector2(0.01, 0.03)]), 1.5)


func _marteau(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var etat: Dictionary = mecanisme.marteaux[id]
	_cercle(Vector2.ZERO, 0.03, _gras(id))
	# La dent passe sous le taquet au milieu de sa course, donc à plat.
	for i in 2:
		var u := Vector2.from_angle(_angle(id) + i * PI)
		var n := u.orthogonal() * 0.012
		_trait(PackedVector2Array([u * 0.028 + n, u * 0.095 + 0.4 * n, u * 0.095 - 0.4 * n, u * 0.028 - n]), 2.0)
	_moyeu(id)
	_couleur = TRAIT
	_repere(Transform2D(0.5 * PI * piece.vise, Pieces.position(piece)))
	var x := MondeBleu.MARTEAU_X_M
	var bas: float = MondeBleu.MARTEAU_BAS_M + etat.hauteur_m
	var large := MondeBleu.largeur_marteau_m(piece.masse_kg)
	var taquet: float = etat.hauteur_m - 0.5 * Mecanisme.Recepteurs.MARTEAU_HAUT_M
	_ligne(Vector2(x, bas + 0.06), Vector2(x, 0.14 + etat.hauteur_m), 3.0 + _gras(id, "vise") - _gras(id))
	if piece.vise != 0.0:
		# Couché, c'est un ressort qui le lance.
		_zigzag(Vector2(x, bas + 0.06), Vector2(x, -0.16), 0.03)
	_ligne(Vector2(x, taquet), Vector2(x - 0.055, taquet), 4.0)
	for y: float in [0.11, -0.16]:
		_ligne(Vector2(x - 0.02, y), Vector2(x - 0.008, y), 2.0, FIN)
		_ligne(Vector2(x + 0.008, y), Vector2(x + 0.02, y), 2.0, FIN)
	var tete := Rect2(x - 0.5 * large, bas, large, 0.06)
	draw_rect(tete, FOND)
	_boite(tete, _gras(id, "masse_kg"), 0.2)
	_hachures(tete)
	var enclume := MondeBleu.MARTEAU_BAS_M
	_trait(PackedVector2Array([Vector2(x - 0.07, enclume), Vector2(x + 0.07, enclume), Vector2(x + 0.035, enclume - 0.03),
			Vector2(x + 0.05, enclume - 0.06), Vector2(x - 0.05, enclume - 0.06), Vector2(x - 0.035, enclume - 0.03), Vector2(x - 0.07, enclume)]), 2.0)
	# La pierre d'essai : sa fente s'allonge avec ce qu'elle a reçu.
	var usure := clampf(etat.essai_j / Foreuse.ESSAI_J, 0.0, 1.0)
	_trait(PackedVector2Array([Vector2(x - 0.11, enclume), Vector2(x - 0.13, enclume - 0.06), Vector2(x - 0.1, enclume - 0.12), Vector2(x + 0.09, enclume - 0.12),
			Vector2(x + 0.13, enclume - 0.05), Vector2(x + 0.1, enclume), Vector2(x - 0.11, enclume)]), 1.5, FIN)
	if usure > 0.0:
		_ligne(Vector2(x, enclume), Vector2(x + 0.012, enclume - 0.05 * usure), 2.5, MAL)
		_ligne(Vector2(x + 0.012, enclume - 0.05 * usure), Vector2(x - 0.006, enclume - 0.12 * usure), 2.5, MAL)


func _zigzag(a: Vector2, b: Vector2, demi: float) -> void:
	var points := PackedVector2Array([a])
	var n := (b - a).normalized().orthogonal() * demi
	for i in 8:
		points.append(a.lerp(b, (i + 0.5) / 8.0) + n * (1.0 if i % 2 else -1.0))
	points.append(b)
	_trait(points, 1.5)



# --- Ce qui règle un mouvement ---

## Le levier d'un frein ou d'un embrayage : en haut il serre, en bas il lâche.
func _levier(id: String, piece: Dictionary) -> void:
	var bout := MondeBleu.levier_m(piece, mecanisme.leviers[id].valeur)
	var demi := 0.5 * Pieces.LEVIER_COURSE_M
	if mecanisme._est_pris(id, "levier"):
		_ligne(bout, Pieces.attache(plan, id, "levier") - Pieces.position(piece), 2.0, MOUVEMENT)
	_ligne(Vector2(bout.x, -demi), Vector2(bout.x, demi), 1.0, FIN)
	for y: float in [-demi, demi]:
		_ligne(Vector2(bout.x - 0.006, y), Vector2(bout.x + 0.006, y), 1.0, FIN)
	_ligne(Vector2(bout.x - signf(bout.x) * 0.035, 0.0), bout, _gras(id, "serrage") + 1.5, MOUVEMENT)
	draw_circle(bout, 0.009, MOUVEMENT)


func _embrayage(id: String, piece: Dictionary) -> void:
	_poulie(id, piece)
	var serrage: float = mecanisme.leviers[id].valeur
	# Les deux disques : plus ils sont serrés, plus ils se touchent.
	var r := maxf(0.018, 0.6 * piece.rayon_m)
	draw_circle(Vector2.ZERO, r, Color(MOUVEMENT, 0.3 * serrage))
	_cercle(Vector2.ZERO, r, 2.0)
	_cercle(Vector2.ZERO, r - 0.003 - 0.006 * (1.0 - serrage), 1.5)
	_moyeu(id)
	_levier(id, piece)


func _frein(id: String, piece: Dictionary) -> void:
	var r := Pieces.rayon_m(piece)
	var vitesse: float = absf(mecanisme.axes.vitesse_rad_s[mecanisme.axe_de[id]])
	_cercle(Vector2.ZERO, r, _gras(id))
	for i in 8:
		draw_circle(Vector2.from_angle(_angle(id) + i * TAU / 8.0) * 0.75 * r, 0.005, FIN)
	# Les mâchoires rougissent quand elles frottent : le travail du frein devient de la chaleur.
	var serrage: float = mecanisme.leviers[id].valeur
	var chaud := clampf(serrage * vitesse * Mouvement.FREIN_NM / 200.0, 0.0, 1.0)
	var ecart: float = r + 0.005 + 0.01 * (1.0 - serrage)
	for i in 2:
		draw_arc(Vector2.ZERO, ecart + 0.005, i * PI + 0.25 * PI, i * PI + 0.75 * PI, 16, TRAIT.lerp(MAL, chaud), 0.01)
	_moyeu(id)
	_levier(id, piece)


## La spirale est tenue au bâti par son bout de dehors. Remontée, elle fait plus de tours.
func _ressort(id: String, piece: Dictionary) -> void:
	var r := Pieces.rayon_m(piece)
	var tordu: float = mecanisme.ressorts[id].tordu_rad
	var spire := PackedVector2Array()
	var nb := 200
	for i in nb + 1:
		var part := float(i) / nb
		spire.append(Vector2.from_angle(-0.5 * PI + part * (RESSORT_REPOS_TOURS * TAU + tordu)) * lerpf(r, 0.014, part))
	_trait(spire, 0.8 + 0.7 * piece.raideur_nm_rad + (1.5 if _survole(id) or _survole(id, "raideur_nm_rad") else 0.0))
	_ligne(Vector2(0.0, -r), Vector2(0.0, -r - 0.02), 3.0)
	_ligne(Vector2(-0.02, -r - 0.02), Vector2(0.02, -r - 0.02), 2.0)
	_moyeu(id)
	# La réglette de la clé, et ce qu'il reste de tours dans le ressort.
	var y := MondeBleu.cle_y_m(piece)
	var bout := Mouvement.RESSORT_TOURS * MondeBleu.CLE_M_PAR_TOUR
	_ligne(Vector2(-bout, y), Vector2(bout, y), 1.0, FIN)
	for i in range(-6, 7):
		_ligne(Vector2(i * MondeBleu.CLE_M_PAR_TOUR, y), Vector2(i * MondeBleu.CLE_M_PAR_TOUR, y + (0.008 if i else 0.014)), 1.0, FIN)
	_ligne(Vector2(0.0, y), Vector2(clampf(tordu / TAU * MondeBleu.CLE_M_PAR_TOUR, -bout, bout), y), 4.0, MOUVEMENT)


func _cliquet(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r := Pieces.rayon_m(piece)
	var sens: float = piece.sens
	# Une dent passe sous le doigt quand la roue avance ; il monte dessus, puis retombe derrière et la retient.
	var pas := TAU / Mouvement.CLIQUET_DENTS
	var jeu: float = mecanisme.cliquets[id].jeu_rad
	var contour := PackedVector2Array()
	for i in Mouvement.CLIQUET_DENTS + 1:
		var face := 0.5 * PI + sens * (jeu - i * pas)
		contour.append(Vector2.from_angle(face) * (r - 0.009))
		contour.append(Vector2.from_angle(face - sens * pas) * r)
	_trait(contour, _gras(id))
	for i in 3:
		_ligne(Vector2.from_angle(_angle(id) + i * TAU / 3.0) * 0.0125, Vector2.from_angle(_angle(id) + i * TAU / 3.0) * (r - 0.011), 1.0, FIN)
	_moyeu(id)
	var pied := Vector2(0.03 * sens, MondeBleu.CLIQUET_HAUT_M)
	_couleur = MOUVEMENT
	_ligne(pied, Vector2(0.0, r - 0.009 + 0.009 * jeu / pas), 3.0 + (2.0 if _survole(id, "sens") else 0.0))
	_cercle(pied, 0.006, 2.0)
	_couleur = TRAIT


## La roue d'échappement, et au-dessus l'ancre qui bascule avec le balancier : ses deux becs arrêtent une dent chacun leur tour.
func _balancier(id: String, _piece: Dictionary) -> void:
	_marquer_blocage(id)
	var etat: Dictionary = mecanisme.balanciers[id]
	var r := Mouvement.ECHAPPEMENT_M
	# Le bec posé est à droite ou à gauche, à un huitième de tour du haut. La dent y arrive, y glisse, et le quitte.
	var dent: float = (0.25 if etat.vers > 0.0 else 0.75) * PI + etat.sens * (etat.avance_rad - Mouvement.CHUTE_RAD)
	var contour := PackedVector2Array()
	for i in Mouvement.ECHAPPEMENT_DENTS + 1:
		var a: float = dent + i * TAU / Mouvement.ECHAPPEMENT_DENTS
		contour.append(Vector2.from_angle(a) * r)
		contour.append(Vector2.from_angle(a + Mouvement.CRAN_RAD) * (r - 0.011))
	_trait(contour, 1.3)
	for i in 4:
		var u := Vector2.from_angle(_angle(id) + i * 0.5 * PI)
		_ligne(u * 0.0125, u * (r - 0.011), 1.0, Color(_couleur, 0.55))
	_moyeu(id)
	_couleur = TRAIT
	var pivot := MondeBleu.PENDULE
	var bout := pivot + Vector2.from_angle(etat.angle_rad - 0.5 * PI) * float(etat.longueur_m)
	_ligne(pivot, bout, 2.0)
	draw_circle(bout, 0.032, FOND)
	draw_circle(bout, 0.032, Color(TRAIT, 0.25))
	_cercle(bout, 0.032, maxf(_gras(id), _gras(id, "longueur_m")))
	# Chaque bec est un arc centré sur le pivot : la dent posée n'y pousse rien. Son bout est en pente : là, elle pousse.
	for cote: float in [-1.0, 1.0]:
		var loin: float = r - cote * etat.sens * Mouvement.GLISSE_RAD * r
		var bas: float = (cote * 0.25 - 0.5) * PI + etat.angle_rad
		var dos := bas + cote * 0.3
		var bec := PackedVector2Array([_polaire(pivot, r, bas + cote * Mouvement.LEVEE_RAD), _polaire(pivot, loin, bas - cote * Mouvement.LEVEE_RAD),
				_polaire(pivot, loin, bas + cote * 0.15), _polaire(pivot, loin, dos), _polaire(pivot, r, dos), _polaire(pivot, r, bas + cote * 0.15)])
		draw_colored_polygon(bec, Color(MOUVEMENT, 0.6))
		_trait(PackedVector2Array([pivot, _polaire(pivot, 0.5 * r, dos + cote * 0.2), _polaire(pivot, 0.5 * (r + loin), dos)]), 3.0, MOUVEMENT)
	_cercle(pivot, 0.007, 2.5)


## Un cadran gradué en soixante. L'aiguille tourne avec son axe, rien d'autre ne la pousse.
func _aiguille(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r := Pieces.rayon_m(piece)
	draw_circle(Vector2.ZERO, r, Color(FOND, 0.6))
	_cercle(Vector2.ZERO, r, _gras(id, "rayon_m"))
	for i in 60:
		var u := Vector2.from_angle(i * TAU / 60.0)
		_ligne(u * (r - (0.012 if i % 5 == 0 else 0.006)), u * (r - 0.002), 2.0 if i % 5 == 0 else 1.0, FIN)
	var vers := Vector2.from_angle(0.5 * PI + _angle(id))
	_ligne(-vers * 0.014, vers * (r - 0.014), 3.0, MOUVEMENT)
	draw_circle(Vector2.ZERO, 0.005, MOUVEMENT)


## Deux boules au bout de deux bras. Quand elles s'écartent, le manchon monte et tire le levier.
func _regulateur(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	_cercle(Vector2.ZERO, 0.03, _gras(id))
	draw_circle(Vector2.from_angle(_angle(id)) * 0.022, 0.005, MOUVEMENT)
	_moyeu(id)
	_couleur = TRAIT
	var etat: Dictionary = mecanisme.regulateurs[id]
	var cos_bras: float = etat.cos
	var sin_bras := sqrt(maxf(0.0, 1.0 - cos_bras * cos_bras))
	var haut := Vector2(0.0, 0.25)
	var manchon := haut - Vector2(0.0, 2.0 * Mouvement.BRAS_M * cos_bras)
	_ligne(Vector2(0.0, 0.03), haut, 2.0)
	# Les bras tournent autour de l'arbre : vus de côté, ils passent devant puis derrière.
	var large := sin_bras * cos(_angle(id))
	for cote: float in [-1.0, 1.0]:
		var boule := haut + Vector2(cote * large, -cos_bras) * Mouvement.BRAS_M
		_ligne(haut, boule, 2.0)
		_ligne(boule, manchon, 1.0, FIN)
		draw_circle(boule, 0.016, FOND.lightened(0.2))
		_cercle(boule, 0.016, 2.0)
	var demi: float = MondeBleu.CONTREPOIDS_BASE_M + piece.contrepoids_kg * MondeBleu.CONTREPOIDS_M_PAR_KG
	var bloc := Rect2(-demi, manchon.y, 2.0 * demi, 0.022)
	draw_rect(bloc, FOND)
	_boite(bloc, maxf(_gras(id), _gras(id, "contrepoids_kg")), 0.2)
	_ligne(Vector2(demi, manchon.y + 0.011), Vector2(0.075, 0.065), 2.0, MOUVEMENT)


func _sirene(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = MondeBleu.SIRENE_BASE_M + piece.trous * MondeBleu.SIRENE_M_PAR_TROU
	draw_circle(Vector2.ZERO, r, Color(FOND, 0.7))
	_cercle(Vector2.ZERO, r, maxf(_gras(id), _gras(id, "trous")))
	for i in int(piece.trous):
		_cercle(Vector2.from_angle(_angle(id) + i * TAU / piece.trous) * (r - 0.011), 0.0042, 1.0)
	_moyeu(id)
	_couleur = TRAIT
	# Le tuyau souffle sur la ronde des trous.
	var buse := Vector2(-0.1, 0.065)
	var vise := buse.normalized() * (r - 0.005)
	_ligne(buse, vise, 4.0)
	var hz := Mouvement.sirene_hz(piece.trous, mecanisme.axes.vitesse_rad_s[mecanisme.axe_de[id]])
	if mecanisme.gaz.debit_kg[mecanisme.sirenes[id].passage] > 0.0 and hz > 20.0:
		# Les ondes sont d'autant plus serrées que la note est haute.
		var pas := clampf(4.0 / hz, 0.006, 0.04)
		for i in 4:
			draw_arc(vise, 0.03 + i * pas, 0.15 * PI, 0.75 * PI, 12, EAU.lightened(0.5), 1.5 * _px)


# --- Électricité ---

## Le retour du courant passe par le bâti : trois traits, comme sur un schéma.
func _masse(ou: Vector2) -> void:
	for i in 3:
		_ligne(ou + Vector2(-0.016 + 0.005 * i, -0.007 * i), ou + Vector2(0.016 - 0.005 * i, -0.007 * i), 1.5, FIN)


func _pile(id: String, piece: Dictionary) -> void:
	var bas := -Pieces.PILE_BAS_M
	var haut: float = bas + Pieces.hauteur_pile_m(piece)
	var fil: Color = COULEURS.fil
	var reste: float = mecanisme.piles[id].reste_c / Mecanisme.Electricite.PILE_CHARGE_C
	_ligne(Vector2(-0.034, bas), Vector2(0.034, bas), 3.0)
	_ligne(Vector2(-0.034, haut), Vector2(0.034, haut), _gras(id, "etages") + 1.0)
	for x: float in [-0.03, 0.03]:
		_ligne(Vector2(x, bas), Vector2(x, haut), _gras(id) - 0.5, FIN)
	for i in int(piece.etages):
		# Un disque de cuivre, un de zinc. Le zinc s'use.
		var y := bas + 0.016 + 0.004 * i
		_ligne(Vector2(-0.026, y), Vector2(0.026, y), 1.2, Color(1.0, 0.72, 0.5) if i % 2 else Color(TRAIT, 0.25 + 0.6 * reste))
	_ligne(Vector2(0.0, haut), Vector2(0.0, haut + 0.015), 2.0, fil)
	_masse(Vector2(0.0, bas - 0.008))


func _dynamo(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = MondeBleu.LAMPE_BOBINE_M + piece.tours * MondeBleu.LAMPE_M_PAR_TOUR
	var etat: Dictionary = mecanisme.dynamos[id]
	# Deux aimants, et entre eux la bobine. Elle s'allume avec le courant qui y passe.
	for i in 2:
		draw_arc(Vector2.ZERO, 0.07, i * PI + 0.75 * PI, i * PI + 1.25 * PI, 14, _couleur, 0.008)
	draw_circle(Vector2.ZERO, r, Color(FOND, 0.8))
	draw_circle(Vector2.ZERO, r, Color(COULEURS.fil, clampf(0.12 * absf(etat.courant_a), 0.0, 0.6)))
	_cercle(Vector2.ZERO, r, maxf(_gras(id), _gras(id, "tours")))
	for i in 6:
		var u := Vector2.from_angle(_angle(id) + i * TAU / 6.0)
		_ligne(u * 0.0125, u * r, 1.5 if i else 4.0, _couleur if i else MOUVEMENT)
	_moyeu(id)
	_couleur = TRAIT
	_ligne(Vector2(0.05, -0.05), Vector2(0.065, -0.065), 2.0, COULEURS.fil)
	_masse(Vector2(-0.03, -0.085))


## Une prise : son trou, et au-dessus la réglette du courant d'essai.
func _trou_fil(id: String, piece: Dictionary) -> void:
	var fil: Color = COULEURS.fil
	_boite(Rect2(-0.035, -0.035, 0.07, 0.07), _gras(id), 0.2)
	_cercle(Vector2.ZERO, 0.02, 2.0)
	draw_circle(Vector2.ZERO, 0.009, Color(fil, 0.25 + 0.75 * clampf(0.3 * absf(mecanisme.prises[id].essai_a), 0.0, 1.0)))
	_ligne(Vector2(0.0, -0.035), Vector2(0.0, -0.05), 2.0, fil)
	var haut := MondeBleu.ESSAI_BAS_M + Pieces.REGLAGES.trou_fil.essai_v[2] * MondeBleu.ESSAI_M_PAR_V
	_ligne(Vector2(0.0, 0.035), Vector2(0.0, haut), 1.0, FIN)
	var y: float = MondeBleu.ESSAI_BAS_M + piece.essai_v * MondeBleu.ESSAI_M_PAR_V
	_ligne(Vector2(0.0, 0.035), Vector2(0.0, y), 2.5, fil if piece.essai_v > 0.0 else FIN)
	_ligne(Vector2(-0.016, y), Vector2(0.016, y), _gras(id, "essai_v") + 2.0, MOUVEMENT)


func _ampoule(id: String, _piece: Dictionary) -> void:
	var etat: Dictionary = mecanisme.ampoules[id]
	_couleur = MAL if etat.grillee else TRAIT
	_repere(Transform2D(PI, Pieces.position(plan.pieces[id])))
	_bulbe(Vector2.ZERO, etat, id)
	_repere(Transform2D(0.0, Pieces.position(plan.pieces[id])))
	_couleur = TRAIT
	_ligne(Vector2(0.0, -0.051), Vector2(0.0, -0.07), 2.0, COULEURS.fil)
	_masse(Vector2(0.03, -0.055))


func _interrupteur(id: String, _piece: Dictionary) -> void:
	var gauche := Vector2(-0.03, 0.0)
	for x: float in [-1.0, 1.0]:
		_ligne(Vector2(0.05 * x, 0.0), Vector2(0.03 * x, 0.0), 2.0, COULEURS.fil)
		_cercle(Vector2(0.03 * x, 0.0), 0.005, 2.0)
	var bout := gauche + Vector2.from_angle(0.0 if mecanisme.leviers[id].ferme else 0.7) * 0.06
	if mecanisme._est_pris(id, "levier"):
		_ligne(0.5 * (gauche + bout), Vector2(0.0, -0.045), 2.0, MOUVEMENT)
	_ligne(gauche, bout, _gras(id) + 1.5, MOUVEMENT)
	_ligne(Vector2(-0.042, -0.014), Vector2(0.042, -0.014), 1.5, FIN)


func _volant(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = piece.rayon_m
	var angle := _angle(id)
	_cercle(Vector2.ZERO, r, _gras(id, "rayon_m"))
	_cercle(Vector2.ZERO, r - 0.025, _gras(id))
	for i in 6:
		var u := Vector2.from_angle(angle + i * TAU / 6.0)
		var n := u.orthogonal() * 0.006
		_ligne(u * 0.03 + n, u * (r - 0.025) + n, 1.0, Color(_couleur, 0.55))
		_ligne(u * 0.03 - n, u * (r - 0.025) - n, 1.0, Color(_couleur, 0.55))
	# Un repère sur la jante : on voit le sens de rotation.
	draw_circle(Vector2.from_angle(angle) * (r - 0.0125), 0.008, _couleur)
	_moyeu(id)


## Une roue, et sous elle le rouleau qui fait la route. Un té au-dessus : elle pivote avec la barre du conducteur.
func _roue(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = piece.rayon_m
	var angle := _angle(id)
	_cercle(Vector2.ZERO, r, _gras(id, "rayon_m"))
	_cercle(Vector2.ZERO, r - 0.035, 1.0)
	_cercle(Vector2.ZERO, 0.045, 1.5)
	for i in 8:
		var u := Vector2.from_angle(angle + i * TAU / 8.0)
		_ligne(u * 0.045, u * (r - 0.035), 2.5 if i else 4.0)
	var rouleau := Vector2(0.0, -r - MondeBleu.ROULEAU_M)
	_cercle(rouleau, MondeBleu.ROULEAU_M, 1.0)
	var route: float = mecanisme.axes.angle_rad[mecanisme.axe_sol] / MondeBleu.ROULEAU_M
	for i in 3:
		_ligne(rouleau, rouleau + Vector2.from_angle(route + i * TAU / 3.0) * MondeBleu.ROULEAU_M, 1.0, FIN)
	if piece.directrice > 0.5:
		_ligne(Vector2(0.0, r + 0.015), Vector2(0.0, r + 0.07), 3.0, MOUVEMENT)
		_ligne(Vector2(-0.06, r + 0.07), Vector2(0.06, r + 0.07), 3.0, MOUVEMENT)
	_moyeu(id)


## Le fond, sa ridelle, et la rampe qui tourne au bout.
func _plateau(id: String, piece: Dictionary) -> void:
	var cote := Roulage.cote(plan, piece)
	var baisse := monde.baisse(id) if monde else float(piece.baisse)
	var bout := Vector2(cote * piece.longueur_m, 0.0)
	if mecanisme._est_pris(id, "levier"):
		_ligne(Vector2.ZERO, Vector2(0.0, 0.1), 2.0, MOUVEMENT)
	_ligne(Vector2.ZERO, bout, _gras(id, "longueur_m") + 2.0)
	_ligne(Vector2.ZERO, Vector2(0.0, Plateau.RIDELLE_M), _gras(id))
	_ligne(Vector2(0.0, Plateau.RIDELLE_M), bout + Vector2(0.0, Plateau.RIDELLE_M), 1.0)
	_ligne(bout, bout + Vector2(0.0, Plateau.RIDELLE_M), 1.0)
	var angle := Plateau.rampe_rad(piece.y - Roulage.sol_m(plan, piece, RAMPE_SEULE_M), baisse)
	_ligne(bout, bout + Plateau.RAMPE_M * Vector2(cote * cos(angle), sin(angle)), _gras(id, "baisse") + 2.0, MOUVEMENT)


## Ses bras, la poutre vue en bout, et une dent courbe. Le levier est sur l'axe des bras.
func _rateau(id: String, piece: Dictionary) -> void:
	var baisse := monde.baisse(id) if monde else float(piece.baisse)
	var bout := Rateau.bout_m(plan, piece, baisse)
	if mecanisme._est_pris(id, "levier"):
		_ligne(Vector2.ZERO, Vector2(0.0, 0.1), 2.0, MOUVEMENT)
	_ligne(Vector2.ZERO, bout, _gras(id, "bras_m") + 2.0)
	_cercle(Vector2.ZERO, 0.03, 1.5)
	draw_rect(Rect2(bout - Vector2.ONE * 0.04, Vector2.ONE * 0.08), TRAIT, false, 2.0 * _px)
	var dent := PackedVector2Array()
	for p in Rateau.dent(signf(bout.x)):
		dent.append(bout + p)
	draw_polyline(dent, MOUVEMENT, (_gras(id, "baisse") + 1.5) * _px)


## Le bras, son ressort, la courroie qui le longe, le rouleau et ses dents. Devant, la roche d'essai, dont les couches reculent.
func _toupie(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var etat: Dictionary = mecanisme.toupies.get(id, {"baisse": piece.baisse, "arrache_m3": 0.0})
	var u := Foreuse.sens(plan, piece, etat.baisse)
	var n := u.orthogonal()
	var bout: Vector2 = u * piece.bras_m
	var r: float = piece.tete_m
	if mecanisme._est_pris(id, "levier"):
		_ligne(Vector2.ZERO, Vector2(0.0, 0.1), 2.0, MOUVEMENT)
	_ligne(Vector2.ZERO, bout, _gras(id, "bras_m") + 2.0)
	for c: float in [-0.03, 0.03]:
		_ligne(n * c, bout + n * c, 1.0, MOUVEMENT)
	var ressort: float = MondeBleu.TOUPIE_RESSORT_M + piece.appui_n * MondeBleu.TOUPIE_M_PAR_N
	_zigzag(u * ressort + Vector2(0.0, -MondeBleu.TOUPIE_A_COTE_M), u * (piece.bras_m - r) + Vector2(0.0, -MondeBleu.TOUPIE_A_COTE_M), 0.018)
	_ligne(u * ressort, u * ressort + Vector2(0.0, -1.6 * MondeBleu.TOUPIE_A_COTE_M), _gras(id, "appui_n") + 1.5)
	_moyeu(id)
	_cercle(bout, r, _gras(id, "tete_m"))
	_cercle(bout, 0.03, 1.5)
	for i in 8:
		var d := Vector2.from_angle(_angle(id) + i * TAU / 8.0)
		var t := d.orthogonal() * 0.014
		_trait(PackedVector2Array([bout + d * r + t, bout + d * (r + Foreuse.DENTS_M), bout + d * r - t]), 1.5)
		_ligne(bout + d * 0.03, bout + d * (r - 0.02), 1.0, Color(TRAIT, 0.4))
	var face := bout + u * (r + Foreuse.DENTS_M)
	var epais := MondeBleu.TOUPIE_ESSAI_M
	var haut := n * (r + 0.05)
	_trait(PackedVector2Array([face + haut + u * epais, face + haut, face - haut, face - haut + u * epais]), 2.0, FIN)
	var recul := fposmod(float(etat.arrache_m3) / (2.0 * r * Foreuse.LARGE_M), 0.1)
	for i in 3:
		var la := face + u * (0.1 * (i + 1) - recul)
		_ligne(la + haut, la - haut, 1.0, Color(FIN, 0.5))


func _poulie(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r: float = piece.rayon_m
	_cercle(Vector2.ZERO, r, _gras(id, "rayon_m"))
	if r > 0.03:
		_cercle(Vector2.ZERO, r - 0.008, 1.0)
		for i in 4:
			var u := Vector2.from_angle(_angle(id) + i * TAU / 4.0)
			_ligne(u * 0.016, u * (r - 0.008), 1.0, Color(_couleur, 0.55))
	_moyeu(id)


func _engrenage(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	var r := Pieces.rayon_m(piece)
	var dents := int(piece.dents)
	var angle := _angle(id) + _calage_dents(id)
	var contour := PackedVector2Array()
	var creux := 0.5 * Pieces.MODULE_M * 1.6
	for i in dents:
		for c: Array in [[-0.32, -1.0], [-0.14, 1.0], [0.14, 1.0], [0.32, -1.0]]:
			contour.append(Vector2.from_angle(angle + (i + c[0]) * TAU / dents) * (r + c[1] * creux))
	contour.append(contour[0])
	_trait(contour, maxf(1.0, _gras(id, "dents") - 0.7))
	if r > 0.04:
		_cercle(Vector2.ZERO, r - 0.014, 1.0)
		for i in 5:
			var u := Vector2.from_angle(_angle(id) + i * TAU / 5.0)
			_ligne(u * 0.016, u * (r - 0.014), 1.0, Color(_couleur, 0.55))
	_moyeu(id)


## Décale le dessin des dents pour qu'elles tombent dans les creux de la voisine.
## Le jeu entre les dents n'est pas simulé : c'est seulement le dessin qui s'ajuste.
func _calage_dents(id: String) -> float:
	var piece: Dictionary = plan.pieces[id]
	for autre: String in plan.pieces:
		if autre == id:
			return 0.0
		var a: Dictionary = plan.pieces[autre]
		if a.type != "engrenage" or not Pieces.s_engrenent(piece, a):
			continue
		var vers := (Pieces.position(a) - Pieces.position(piece)).angle()
		# Au point de contact, un creux d'ici fait face à une dent de là-bas.
		var la: float = (vers + PI - _angle(autre) - _calage_dents(autre)) * a.dents / TAU
		return vers - _angle(id) - (0.5 - fposmod(la, 1.0)) * TAU / piece.dents
	return 0.0


func _treuil(id: String, piece: Dictionary) -> void:
	_marquer_blocage(id)
	_cercle(Vector2.ZERO, Machine.TAMBOUR_M, _gras(id))
	var u := Vector2.from_angle(_angle(id))
	_ligne(u * 0.012, u * Machine.TAMBOUR_M, 1.5)
	var p := monde.poids(id) if monde else Rect2(-0.12, -0.35, 0.3, 0.12)
	p.position -= Pieces.position(piece) if monde else Vector2.ZERO
	_ligne(Vector2(p.get_center().x, 0.0), Vector2(p.get_center().x, p.end.y), 1.5)
	_boite(p, _gras(id, "poids_kg"), 0.12)
	_hachures(p)
	if monde:
		var sol := -MondeBleu.POIDS_SOUS_TAMBOUR_M
		_ligne(Vector2(-0.3, sol), Vector2(0.36, sol), 2.0)
		for i in 22:
			_ligne(Vector2(-0.29 + 0.03 * i, sol), Vector2(-0.305 + 0.03 * i, sol - 0.02), 1.0, FIN)
	_moyeu(id)


func _manivelle(id: String, _piece: Dictionary) -> void:
	_marquer_blocage(id)
	_barre(Vector2.ZERO, _maneton(id), 0.012, _gras(id))
	_cercle(Vector2.ZERO, 0.0155, 2.5)
	_cercle(_maneton(id), 0.009, _gras(id) + 0.5)


func _excentrique(id: String, _piece: Dictionary) -> void:
	_marquer_blocage(id)
	var m := _maneton(id)
	_cercle(m, 0.02, _gras(id) - 0.5)
	_cercle(m, 0.007, 1.5)
	_ligne(Vector2.ZERO, m, 1.5)
	_moyeu(id)


func _maneton(id: String) -> Vector2:
	return Pieces.attache(plan, id, "maneton", _angle(id)) - Pieces.position(plan.pieces[id])


func _moyeu(id: String) -> void:
	_cercle(Vector2.ZERO, 0.0125, _gras(id))


# --- Liens ---

func _lien(id: String) -> void:
	var lien: Dictionary = plan.liens[id]
	var nature := plan.nature(lien.de, lien.port_de)
	var points := monde.trace(lien)
	var gras := 1.5 if _survole(id) else 0.0
	match nature:
		"gaz":
			if points.size() < 3:
				return
			_double(points, sqrt(lien.aire_m2 / PI), 1.5 + gras)
			# La vanne : la tirer change l'ouverture du tuyau.
			var m := MondeBleu.milieu(points)
			draw_circle(m, 0.011, FOND)
			_cercle(m, 0.011, _gras(id, "aire_m2"))
			for j: Dictionary in mecanisme.tuyaux[id].joints:
				_joint(points[0] if lien.de == j.chaudiere else points[-1], points[1], j.passage)
		"eau", "chute":
			_double(points, 0.008, 1.0 + gras, Color(0.55, 0.8, 1.0))
		"charbon", "fumee":
			_double(points, 0.014, 1.0 + gras, FIN)
		"fil":
			# Plus la tension est forte, plus le fil est vif.
			var volts: float = mecanisme.fils[mecanisme.fil_de[lien.de + "/" + lien.port_de]].tension_v
			_trait(points, 2.0 + gras, Color(COULEURS.fil, 0.55 + 0.45 * clampf(absf(volts) / 12.0, 0.0, 1.0)))
		"bras", "levier":
			_ligne(points[0], points[-1], 2.0 + gras, Color(MOUVEMENT, 0.8))
		"courroie":
			_courroie(id, lien, gras)
		"pousse", "tourne":
			var fautif: Dictionary = mecanisme.cylindres.get(_pousseur(lien), mecanisme.pompes.get(_pousseur(lien), {}))
			_couleur = MAL if fautif.get("impossible", false) else TRAIT
			var a := points[0]
			var b := points[-1]
			if plan.pieces[_pousseur(lien)].type == "tiroir":
				# La simulation suppose une bielle très longue : ici sa longueur varie d'un rien.
				var t := _pousseur(lien)
				var decale := -mecanisme.tiroir_m(t) * Pieces.direction(plan, t)
				if lien.port_de == "tige":
					a += decale
				else:
					b += decale
				_ligne(a, b, 2.0 + gras)
			else:
				_barre(a, b, 0.009, 2.0 + gras)
				_cercle(a, 0.007, 2.0)
				_cercle(b, 0.007, 2.0)
			_couleur = TRAIT


func _pousseur(lien: Dictionary) -> String:
	return lien.de if lien.port_de == "tige" else lien.vers


## Le joint s'entrouvre avec la pression.
func _joint(bout: Vector2, vers: Vector2, passage: int) -> void:
	var u := (vers - bout).normalized() if bout.distance_to(vers) > 0.001 else Vector2.RIGHT
	var ouvert := mecanisme.gaz.aire_m2[passage]
	var jeu := minf(0.01, 0.003 + ouvert * 400.0)
	_couleur = MAL if ouvert > 0.0 else TRAIT
	for cote: float in [-1.0, 1.0]:
		var c := bout + u * (0.02 + cote * jeu)
		_ligne(c + u.orthogonal() * 0.018, c - u.orthogonal() * 0.018, 2.5)
	_couleur = TRAIT


## Les deux brins sont les tangentes communes aux poulies. Orange quand elle glisse ou surchauffe.
func _courroie(id: String, lien: Dictionary, gras: float) -> void:
	var a := Pieces.position(plan.pieces[lien.de])
	var b := Pieces.position(plan.pieces[lien.vers])
	if not mecanisme.courroies.has(id) or a.distance_to(b) < 0.001:
		return
	var etat: Dictionary = mecanisme.axes.courroies[mecanisme.courroies[id]]
	var mal := maxf(clampf(absf(etat.glisse_m_s) / 0.3, 0.0, 1.0), clampf((etat.temperature_k - 320.0) / 60.0, 0.0, 1.0))
	var ouverture := acos(clampf((etat.ra - etat.rb) / a.distance_to(b), -1.0, 1.0))
	for cote: float in [-1.0, 1.0]:
		var n := (b - a).normalized().rotated(cote * ouverture)
		_ligne(a + n * etat.ra, b + n * etat.rb, 2.0 + gras, TRAIT.lerp(MAL, mal))


# --- Outils de dessin ---

func _gras(id: String, nom := "") -> float:
	return 4.0 if _survole(id, nom) else 2.0


func _gaz(surpression_pa: float) -> Color:
	return Color(TRAIT, 0.75 * sqrt(clampf(surpression_pa / PRESSION_PLEINE_PA, 0.0, 1.0)))


func _ligne(a: Vector2, b: Vector2, largeur := 2.0, couleur := _couleur) -> void:
	draw_line(a, b, couleur, largeur * _px)


func _trait(points: PackedVector2Array, largeur := 2.0, couleur := _couleur) -> void:
	draw_polyline(points, couleur, largeur * _px)


static func _polaire(centre: Vector2, rayon: float, angle: float) -> Vector2:
	return centre + Vector2.from_angle(angle) * rayon


func _cercle(centre: Vector2, rayon: float, largeur := 2.0) -> void:
	draw_arc(centre, rayon, 0.0, TAU, 24 + int(rayon * 200.0), _couleur, largeur * _px)


func _boite(r: Rect2, largeur := 2.0, plein := 0.0) -> void:
	if plein > 0.0:
		draw_rect(r, Color(_couleur, plein))
	draw_rect(r, _couleur, false, largeur * _px)


func _paroi(r: Rect2, largeur: float) -> void:
	_boite(r, largeur, 0.35)


## Un tuyau vu de côté : ses deux bords, coudes compris.
func _double(points: PackedVector2Array, demi: float, largeur: float, couleur := TRAIT) -> void:
	for cote: float in [-demi, demi]:
		var bord := PackedVector2Array()
		for i in points.size():
			var avant := (points[i] - points[maxi(0, i - 1)]).normalized()
			var apres := (points[mini(points.size() - 1, i + 1)] - points[i]).normalized()
			if avant.is_zero_approx():
				avant = apres
			if apres.is_zero_approx():
				apres = avant
			var n := avant.orthogonal() + apres.orthogonal()
			bord.append(points[i] + n / maxf(0.5, 0.5 * n.length_squared()) * cote)
		_trait(bord, largeur, couleur)


func _barre(a: Vector2, b: Vector2, demi: float, largeur := 2.0) -> void:
	if a.distance_to(b) < 0.001:
		return
	var n := (b - a).normalized().orthogonal() * demi
	var coins := PackedVector2Array([a + n, b + n, b - n, a - n, a + n])
	draw_colored_polygon(coins.slice(0, 4), Color(FOND, 0.8))
	_trait(coins, largeur)


## Hachures à 45 degrés : la matière coupée.
func _hachures(r: Rect2) -> void:
	var pas := 0.012
	var d := pas
	while d < r.size.x + r.size.y:
		var a := Vector2(maxf(0.0, d - r.size.y), minf(d, r.size.y))
		var b := Vector2(minf(d, r.size.x), maxf(0.0, d - r.size.x))
		_ligne(r.position + a, r.position + b, 1.0, Color(_couleur, 0.35))
		d += pas


func _fleches(a: Vector2, b: Vector2) -> void:
	_ligne(a, b, 1.0)
	var u := (b - a).normalized() * 0.014
	for cote: float in [-0.4, 0.4]:
		_ligne(a, a + u.rotated(cote), 1.0)
		_ligne(b, b - u.rotated(cote), 1.0)


## Des points qui suivent un lien : à la vitesse de ce qui y passe.
func _points(id: String, chemin_m: float) -> void:
	var lien: Dictionary = plan.liens[id]
	if plan.nature(lien.de, lien.port_de) in MondeBleu.DIRECTS:
		return  # une barre ne transporte rien
	var couleur: Color = COULEURS[plan.nature(lien.de, lien.port_de)]
	var trace := Array(monde.trace_en_volume(lien)).map(func(v: Vector3) -> Vector2: return monde.toile(Vector2(v.x, v.y), v.z))
	var pas := PAS_POINTS_M / (monde.pixel_m() if monde.en_volume else 1.0)
	var reste := fposmod(chemin_m, PAS_POINTS_M) / PAS_POINTS_M * pas
	for i in trace.size() - 1:
		var long: float = trace[i].distance_to(trace[i + 1])
		while reste < long:
			draw_circle(trace[i].lerp(trace[i + 1], reste / long), 2.5 * _px, couleur)
			reste += pas
		reste -= long


## À quelle vitesse les points avancent, de « de » vers « vers ». Elle suit le débit simulé ; sans débit, ils s'arrêtent.
func _vitesse_m_s(id: String, dt_s: float) -> float:
	var lien: Dictionary = plan.liens[id]
	var debit := 0.0
	match plan.nature(lien.de, lien.port_de):
		"gaz":
			debit = 60.0 * mecanisme.gaz.debit_kg[mecanisme.tuyaux[id].passage] / dt_s
		"eau":
			var pompe: String = lien.de if mecanisme.pompes.has(lien.de) else lien.vers
			if mecanisme.pompes.has(pompe):
				var port: String = lien.port_de if pompe == lien.de else lien.port_vers
				debit = 0.6 * mecanisme.pompes[pompe].debit_kg / dt_s
				debit *= 1.0 if (port == "refoulement") == (pompe == lien.de) else -1.0
		"chute":
			var roue: String = lien.de if mecanisme.roues.has(lien.de) else lien.vers
			debit = 0.1 * mecanisme.roues[roue].eau_kg_s * (-1.0 if roue == lien.de else 1.0)
		"fil":
			debit = 0.08 * _courant_a(lien.de, lien.port_de)
			if debit == 0.0:
				debit = -0.08 * _courant_a(lien.vers, lien.port_vers)
		"charbon", "fumee":
			var foyer: String = lien.de if mecanisme.foyers.has(lien.de) else lien.vers
			if mecanisme.foyers.has(foyer):
				debit = mecanisme.foyers[foyer].puissance_w / Mecanisme.CHARBON_J_KG * 300.0
				var sort := plan.nature(lien.de, lien.port_de) == "fumee"
				debit *= 1.0 if sort == (foyer == lien.de) else -1.0
	return clampf(debit, -0.35, 0.35)


## Le courant qui sort d'une pièce vers le fil.
func _courant_a(id: String, port: String) -> float:
	if mecanisme.piles.has(id):
		return mecanisme.piles[id].courant_a
	if mecanisme.dynamos.has(id):
		return mecanisme.dynamos[id].courant_a
	if mecanisme.prises.has(id):
		return mecanisme.prises[id].essai_a + mecanisme.prises[id].courant_a
	if mecanisme.ampoules.has(id) and not mecanisme.ampoules[id].grillee:
		return -mecanisme.fils[mecanisme.fil_de[id + "/" + port]].tension_v / Mecanisme.Recepteurs.FILAMENT_OHM
	return 0.0


## Un mot écrit à l'endroit, dans un repère où y monte.
func _mot(ou: Vector2, texte: String, couleur := TRAIT, taille_px := 13) -> void:
	var police := ThemeDB.fallback_font
	var large := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_px).x
	draw_set_transform_matrix(_base * Transform2D(Vector2(_px, 0.0), Vector2(0.0, _px if _en_pixels else -_px), ou))
	draw_rect(Rect2(8.0, -0.62 * taille_px, large + 8.0, 1.35 * taille_px), Color(FOND.darkened(0.35), 0.9))
	draw_string(police, Vector2(12.0, 0.4 * taille_px), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_px, couleur)
	_repere(Transform2D.IDENTITY)


# --- Pièces forgées par le joueur ---

const EPAISSEUR_X := 9.0  # une tôle de 1 mm dessinée à l'échelle ne se verrait pas
const LEVRE_M := 0.05

## La coupe passe par le point le plus faible, tourné vers le haut. Le bas montre le côté opposé.
## L'épaisseur est grossie, le gonflement est à l'échelle.
func _forgee(id: String, piece: Dictionary) -> void:
	var etat: Dictionary = mecanisme.chaudieres[id]
	var paroi: Mecanisme.Paroi = etat.paroi
	var surpression: float = etat.chambre.pression_pa() - 101325.0
	var r: float = piece.rayon_m
	var demi := 0.5 * Pieces.longueur_chaudiere_m(piece)
	var coupe := paroi.fente.x if paroi.eclatee else paroi.faible % Mecanisme.Paroi.NT
	var haut := _profil(paroi, coupe, 1.0, demi)
	var bas := _profil(paroi, (coupe + Mecanisme.Paroi.NT / 2) % Mecanisme.Paroi.NT, -1.0, demi)
	var dedans := haut[0].duplicate()
	var retour := bas[0].duplicate()
	retour.reverse()
	dedans.append_array(retour)
	draw_colored_polygon(dedans, FOND)
	draw_colored_polygon(dedans, _gaz(surpression))
	# Le niveau d'eau d'un cylindre couché.
	var part := clampf(etat.chambre.eau_kg / 1000.0 / etat.chambre.volume_m3, 0.0, 1.0)
	var y0 := 0.0
	var y1 := 2.0 * r
	for i in 16:
		var h := 0.5 * (y0 + y1)
		var a := acos(1.0 - h / r)
		if (a - sin(a) * cos(a)) / PI < part:
			y0 = h
		else:
			y1 = h
	if y0 > 0.002:
		draw_rect(Rect2(-demi, -r, 2.0 * demi, y0), EAU)
		_ligne(Vector2(-demi, y0 - r), Vector2(demi, y0 - r), 1.0)
	var t_k: float = etat.chambre.temperature_metal_k
	_tole(paroi, haut, coupe, surpression, t_k, paroi.eclatee, id)
	_tole(paroi, bas, (coupe + Mecanisme.Paroi.NT / 2) % Mecanisme.Paroi.NT, surpression, t_k, false, id)
	for x: float in [-demi, demi]:
		_ligne(Vector2(x, -r - 0.006), Vector2(x, r + 0.006), _gras(id) + 2.5)
	if etat.paroi.piece.fuite_m2 > 0.0:
		for i in 5:
			_ligne(Vector2(-0.05 + 0.025 * i, -r - 0.02), Vector2(-0.04 + 0.025 * i, -r - 0.02), 1.5, MAL)
	# Le manomètre. L'aiguille fine reste à la pression la plus haute. Rien ne dit où est la limite.
	var centre := Vector2(-demi + 0.03, r + 0.035 + JAUGE_RAYON_M)
	_ligne(Vector2(centre.x, r), centre - Vector2(0.0, JAUGE_RAYON_M), 2.0)
	draw_circle(centre, JAUGE_RAYON_M, Color(FOND, 0.85))
	_cercle(centre, JAUGE_RAYON_M, 2.0)
	for i in 9:
		var bras := _jauge(i * JAUGE_FORGEE_PA / 8.0, JAUGE_FORGEE_PA)
		_ligne(centre + bras * 0.85, centre + bras, 1.0, FIN)
	_ligne(centre, centre + _jauge(paroi.plus_haute_pa, JAUGE_FORGEE_PA) * 0.92, 1.0, FIN)
	_ligne(centre, centre + _jauge(surpression, JAUGE_FORGEE_PA) * 0.8, 2.0)


## Les bords intérieur et extérieur de la paroi le long de la pièce, d'un fond à l'autre.
func _profil(paroi: Mecanisme.Paroi, i: int, cote: float, demi: float) -> Array[PackedVector2Array]:
	var nl := Mecanisme.Paroi.NL
	var dedans := PackedVector2Array()
	var dehors := PackedVector2Array()
	for j in range(-1, nl + 1):
		var k := clampi(j, 0, nl - 1) * Mecanisme.Paroi.NT + i
		var x := clampf(((j + 0.5) / nl - 0.5) * 2.0 * demi, -demi, demi)
		# Les fonds retiennent les bouts : la bosse s'y éteint.
		var rayon: float = paroi.piece.rayon_m if j < 0 or j == nl else paroi.rayon_en(k)
		dedans.append(Vector2(x, cote * rayon))
		dehors.append(Vector2(x, cote * (rayon + paroi.epaisseur_en(k) * EPAISSEUR_X)))
	return [dedans, dehors]


func _tole(paroi: Mecanisme.Paroi, bords: Array[PackedVector2Array], i: int, surpression: float, t_k: float, fendue: bool, id: String) -> void:
	var gras := _gras(id) - 0.5
	for j in bords[0].size() - 1:
		var rang := clampi(j, 0, Mecanisme.Paroi.NL - 1)
		if fendue and rang >= paroi.fente.y and rang <= paroi.fente.z:
			continue
		var effort := paroi.effort_en(rang * Mecanisme.Paroi.NT + i, surpression, t_k) if not paroi.eclatee else 0.0
		var couleur := TRAIT.lerp(MAL, smoothstep(0.7, 1.0, effort))
		var q := PackedVector2Array([bords[0][j], bords[0][j + 1], bords[1][j + 1], bords[1][j]])
		if absf(q[0].y - q[3].y) + absf(q[1].y - q[2].y) > 1e-4:
			draw_colored_polygon(q, Color(couleur, 0.35 + 0.35 * smoothstep(0.7, 1.0, effort)))
		_ligne(q[0], q[1], gras, couleur)
		_ligne(q[3], q[2], gras, couleur)
		# Hachures serrées : la matière coupée.
		_ligne(q[0], q[2], 1.0, Color(couleur, 0.5))
	if fendue:
		# Les lèvres de la fente, retournées vers l'extérieur.
		var large := minf(LEVRE_M, 0.3 * paroi.longueur_fente_m() + 0.01)
		for bout: Array in [[paroi.fente.y, -1.0], [paroi.fente.z + 1, 1.0]]:
			var a: Vector2 = bords[0][bout[0]]
			var b: Vector2 = bords[1][bout[0]]
			var sens: float = bout[1]
			var levre := PackedVector2Array([a, a + Vector2(-sens * 0.25 * large, 0.5 * large), a + Vector2(sens * 0.05 * large, large),
					b + Vector2(sens * 0.15 * large, large), b + Vector2(-sens * 0.05 * large, 0.45 * large), b])
			_trait(levre, gras + 0.5, MAL)
