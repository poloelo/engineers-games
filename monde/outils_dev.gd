extends RefCounted
## Ce que le mode dev permet de faire à une partie : aller partout, changer de monde, se donner des choses.
## Le panneau est dans vue/panneau_dev.gd. Aucune autre partie du jeu n'appelle ce fichier.

const Jeu := preload("res://monde/jeu.gd")
const Archipel := preload("res://monde/archipel.gd")
const Relief := preload("res://monde/relief.gd")
const Reglages := preload("res://monde/reglages.gd")

## Dans l'ordre des milieux de monde/archipel.gd. La prairie est ce qui reste : elle vient en dernier.
const MILIEUX := ["Forêt géante", "Désert rouge", "Jardins suspendus", "Terres de feu", "Glacier",
		"Champignons géants", "Désert de sel", "Sources chaudes", "Marais", "Corail sec"]
const PRAIRIE := "Prairie"
## Teinte de chaque milieu sur la carte, prairie comprise.
const TEINTES := ["2f5a3a", "c9714c", "6fb7a6", "4a4048", "dce9f4",
		"7a5c8f", "f0d3d6", "efc78f", "5f6a35", "e89c8c", "8fae57"]

const VOL_ARRIVEE_M := 60.0
const PART_MIN := 0.8  # au cœur d'un milieu, pas sur son bord
const PAS_RECHERCHE_M := 120.0
const PAS_LOIN := [0.07, 0.02]  # part de la distance ; le second pas, plus fin, trouve les milieux rares et étroits
const DEJA_VU_M := 1500.0
const CHERCHE_MAX_M := 45000.0
const RESERVE_KG := 1000.0

var jeu: Jeu
var essai := "user://parties/essai_dev.json"
var vus: Dictionary[int, PackedVector2Array] = {}  ## Par milieu : où on a déjà sauté, pour que le clic suivant aille ailleurs.
var tours_de_lieu: Dictionary[String, int] = {}

var _retours: Array[Dictionary] = []


func _init(p_jeu: Jeu) -> void:
	jeu = p_jeu


# --- Aller ---

func ou_suis_je() -> Dictionary:
	var p := jeu.reperer(jeu.joueur.global_position)
	return {"est": p.x, "nord": p.y, "alt": p.z, "cap": jeu.joueur.cap_rad(jeu.repere(p.x, p.y, p.z).basis),
			"regard": jeu.joueur.hausse_rad(), "vol": jeu.joueur.en_vol}


## Pose le joueur au sol à cet endroit, ou en vol au-dessus.
func aller(ou: Vector2, en_vol := false, alt_m := NAN) -> void:
	_retours.append(ou_suis_je())
	var sol := maxf(jeu.sol_m(ou.x, ou.y), -1.0) if is_nan(alt_m) else alt_m
	var e := ou_suis_je()
	e.merge({"est": ou.x, "nord": ou.y, "alt": sol + (VOL_ARRIVEE_M if en_vol else jeu.pieds_m() + 0.05), "vol": en_vol}, true)
	_remettre(e)


func revenir() -> bool:
	if _retours.is_empty():
		return false
	_remettre(_retours.pop_back())
	return true


func _remettre(e: Dictionary) -> void:
	jeu.a_bord = false
	if jeu.pousse_brouette:
		jeu.lacher_brouette()
	jeu.joueur.voler(bool(e.vol))
	jeu.teleporter(e.est, e.nord, e.alt, e.cap)
	jeu.joueur.hausser(e.get("regard", 0.0))


## Le cœur de ce milieu le plus proche, hors de ceux déjà visités. Vector2.INF s'il n'y en a pas.
## On interroge le relief lui-même, en anneaux de plus en plus larges : aucune liste à tenir à jour.
func chercher_milieu(milieu: int) -> Vector2:
	var p := ou_suis_je()
	var ici := Vector2(p.est, p.nord)
	if not ici.is_finite() or ici.length() > CHERCHE_MAX_M:
		ici = Vector2.ZERO
	var deja: PackedVector2Array = vus.get(milieu, PackedVector2Array())
	for part: float in PAS_LOIN:
		var r := PAS_RECHERCHE_M
		while r < CHERCHE_MAX_M:
			var pas := maxf(PAS_RECHERCHE_M, part * r)
			var nb := ceili(TAU * r / pas)
			for i in nb:
				var ou := ici + Vector2.from_angle(TAU * i / nb) * r
				if ou.length() > CHERCHE_MAX_M or Array(deja).any(func(v: Vector2) -> bool: return v.distance_to(ou) < DEJA_VU_M):
					continue
				if part_de(milieu, ou) > PART_MIN:
					deja.append(ou)
					vus[milieu] = deja
					return ou
			r += pas
	vus.erase(milieu)  # on a fait le tour : on recommence
	return Vector2.INF


## Part de ce milieu à cet endroit, de 0 à 1. 0 dans l'eau.
func part_de(milieu: int, ou: Vector2) -> float:
	var d := Relief.direction(ou.x, ou.y)
	var relief := jeu.planete.relief
	var h := relief.altitude_m(d[0], d[1], d[2])
	if h < 0.1:
		return 0.0
	var parts := relief.milieux_en(d[0], d[1], d[2], h)
	if milieu < parts.size():
		return parts[milieu]
	var reste := 1.0
	for part in parts:
		reste -= part
	return reste


func aller_milieu(milieu: int, en_vol := false) -> bool:
	var ou := chercher_milieu(milieu)
	if ou.is_finite():
		aller(ou, en_vol)
	return ou.is_finite()


## nom -> endroits, en (est, nord, altitude du sol ou NAN).
func lieux() -> Dictionary:
	var a := jeu.archipel()
	var l := {"Atelier": [Vector2(0.5, 6.0)], "Forge": [_devant_forge()], "Mine": [Vector2(jeu.MINE.x, jeu.MINE.y + 3.0)], "Plage": [jeu.plage(4.0, 8.0)],
			"Sommet": [a.sommet], "Lumière": [a.phare + Vector2(6.0, 0.0)], "Deuxième île": [a.ile2],
			"Lac": Array(a.lacs).map(func(v: Vector2) -> Vector2: return v + Vector2(1.9 * Archipel.LAC_M, 0.0)),
			"Arbre géant": Array(jeu.planete.relief.geants).map(func(v: Vector2) -> Vector2: return v + Vector2(14.0, 0.0)),
			"Grotte": jeu.planete.relief.grottes.liste.map(func(g: Dictionary) -> Vector2: return g.ou - g.sens * 6.0),
			"Rivière": jeu.planete.relief.rivieres.liste.map(_au_bord),
			"Volcan": a.terres.filter(func(t: Dictionary) -> bool: return t.milieu == Archipel.FEU).map(
					func(t: Dictionary) -> Vector2: return t.ou + Vector2(1.35 * Archipel.CRATERE_M, 0.0))}
	for nom: String in l.keys():
		if l[nom].is_empty():
			l.erase(nom)
	return l


## Du côté ouvert de l'abri, qui regarde l'atelier.
func _devant_forge() -> Vector2:
	var p := jeu.reperer(jeu.forge.global_position)
	var ou := Vector2(p.x, p.y)
	return ou - ou.normalized() * 2.6


## Sur la berge, à mi-cours.
static func _au_bord(r: RefCounted) -> Vector2:
	var i: int = r.points.size() / 2
	var p := Vector2(r.points[i].x, r.points[i].y)
	var q := Vector2(r.points[i + 1].x, r.points[i + 1].y)
	return p + (q - p).normalized().orthogonal() * (r.larges[i] + 4.0)


## Chaque appel va au suivant, s'il y en a plusieurs.
func aller_lieu(nom: String, en_vol := false) -> void:
	var liste: Array = lieux().get(nom, [])
	if liste.is_empty():
		return
	var i: int = tours_de_lieu.get(nom, 0)
	tours_de_lieu[nom] = i + 1
	aller(liste[i % liste.size()], en_vol)


# --- Le monde ---

## Un autre monde, sans quitter le jeu : on reste au même endroit de la carte. Il va dans une partie
## d'essai à part : la partie qu'on jouait est gardée telle quelle.
func refaire(reglages: Reglages) -> void:
	var ici := ou_suis_je()
	if jeu.fichier != essai:
		jeu.sauvegarder()
		jeu.fichier = essai
		DirAccess.make_dir_recursive_absolute(essai.get_base_dir())
	jeu.commencer({"nom": "Essai de dev", "personnage": jeu.personnage, "monde": reglages.en_texte()})
	vus.clear()
	tours_de_lieu.clear()
	_retours.clear()
	if Vector2(ici.est, ici.nord).is_finite():
		aller(Vector2(ici.est, ici.nord), ici.vol)
		jeu.joueur.hausser(ici.regard)
	_retours.clear()


## Tout ce qu'il faut pour revoir la même chose ailleurs : le monde, la place et le regard. Du JSON sur une ligne.
func copier_endroit(en_plus := {}) -> String:
	var e := ou_suis_je()
	for nom: String in ["est", "nord", "alt"]:
		e[nom] = snappedf(e[nom], 0.01)
	for nom: String in ["cap", "regard"]:
		e[nom] = snappedf(e[nom], 0.001)
	e.monde = jeu.planete.relief.reglages.en_texte()
	e.merge(en_plus)
	return JSON.stringify(e, "", false)


## Lit ce que copier_endroit() a donné, même au milieu d'un message. Rien, si ce n'en est pas un.
static func lire_endroit(texte: String) -> Dictionary:
	var debut := texte.find("{")
	var fin := texte.rfind("}")
	if debut < 0 or fin < debut:
		return {}
	var e: Variant = JSON.parse_string(texte.substr(debut, fin - debut + 1))
	if e is not Dictionary or e.get("monde") is not Dictionary:
		return {}
	for nom: String in ["est", "nord", "alt", "cap"]:
		if e.get(nom) is not float:
			return {}
	if Vector2(e.est, e.nord).length() > 0.99 * Relief.RAYON_M:
		return {}
	return e


func coller_endroit(texte: String) -> Dictionary:
	var e := lire_endroit(texte)
	if e:
		var reglages := Reglages.lire(e.monde)
		if reglages.en_texte() != jeu.planete.relief.reglages.en_texte():
			refaire(reglages)
		_retours.append(ou_suis_je())
		e.vol = bool(e.get("vol", false))
		_remettre(e)
	return e


# --- Se donner ---

func donner(quoi: String) -> void:
	if jeu.pousse_brouette:
		jeu.lacher_brouette()
	jeu.porte = {"quoi": quoi, "kg": jeu.UNITE_KG.get(quoi, jeu.SEAU_KG)}
	if quoi == "seau":
		jeu.porte.eau_kg = jeu.SEAU_EAU_KG


func remplir_depots() -> void:
	for d in jeu.depots:
		for quoi: String in d.stock:
			d.stock[quoi] = maxf(d.stock[quoi], RESERVE_KG)
		jeu._montrer_stock(d)


func vider_mine() -> void:
	jeu.mine.galerie.eau_kg = 0.0


## Le bateau, à l'eau, sans rien payer.
func donner_bateau() -> void:
	if not jeu.bateau:
		var ou := jeu._au_mouillage()
		jeu._creer_bateau({"est": ou.x, "nord": ou.y, "cap": -jeu.archipel().plage_azimut})


# --- La carte ---

## Vue de dessus, nord en haut : milieux, mer et ombres du relief. À calculer dans un autre fil.
static func peindre_carte(relief: Relief, centre: Vector2, demi_m: float, cote: int, ligne: int) -> PackedByteArray:
	var octets := PackedByteArray()
	octets.resize(cote * 3)
	var pas := 2.0 * demi_m / cote
	var nord := centre.y + demi_m - (ligne + 0.5) * pas
	var avant := NAN
	for i in cote:
		var est := centre.x - demi_m + (i + 0.5) * pas
		var c := Color(0.05, 0.09, 0.15)
		if est * est + nord * nord < 0.9 * Relief.RAYON_M * Relief.RAYON_M:
			var d := Relief.direction(est, nord)
			var h := relief.altitude_m(d[0], d[1], d[2])
			if h < 0.0:
				c = Color("399fb8").lerp(Color("0d3a5c"), smoothstep(0.0, 90.0, -h))
			else:
				var parts := relief.milieux_en(d[0], d[1], d[2], h)
				var reste := 1.0
				c = Color(0.0, 0.0, 0.0)
				for k in parts.size():
					c += Color(TEINTES[mini(k, TEINTES.size() - 2)]) * parts[k]
					reste -= parts[k]
				c += Color(TEINTES[-1]) * maxf(0.0, reste)
				if relief.rivieres.ecart_m(est, nord) < 0.4 * pas:
					c = Color("399fb8")
				c *= 1.0 + clampf(0.0 if is_nan(avant) else 1.1 * (h - avant) / pas, -0.45, 0.35)
			avant = h
		octets[3 * i] = int(clampf(c.r, 0.0, 1.0) * 255.0)
		octets[3 * i + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
		octets[3 * i + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)
	return octets
