extends RefCounted
## Ce que le mode dev permet de faire à une partie : aller partout, changer de monde, se donner des choses.
## Le panneau est dans vue/panneau_dev.gd. Aucune autre partie du jeu n'appelle ce fichier.

const Jeu := preload("res://monde/jeu.gd")
const Archipel := preload("res://monde/archipel.gd")
const Relief := preload("res://monde/relief.gd")
const Reglages := preload("res://monde/reglages.gd")
const Position := preload("res://monde/position.gd")
const Machine := preload("res://monde/machine.gd")
const Exemples := preload("res://sim/exemples.gd")
const Tronc := preload("res://sim/tronc.gd")
const Bois := preload("res://monde/bois.gd")

## Dans l'ordre des milieux de monde/archipel.gd. La prairie est ce qui reste : elle vient en dernier.
const MILIEUX := ["Forêt géante", "Désert rouge", "Jardins suspendus", "Terres de feu", "Glacier",
		"Champignons géants", "Désert de sel", "Sources chaudes", "Marais", "Corail sec"]
const PRAIRIE := "Prairie"
## Teinte de chaque milieu sur la carte, prairie comprise.
const TEINTES := ["2f5a3a", "c9714c", "6fb7a6", "4a4048", "dce9f4",
		"7a5c8f", "f0d3d6", "efc78f", "5f6a35", "e89c8c", "8fae57"]

## Les autres planètes, dans l'ordre de monde/astres.gd, à partir de 1.
const PLANETES := ["Feu", "Toxique", "Glace"]

const VOL_ARRIVEE_M := 60.0
const PART_MIN := 0.8  # au cœur d'un milieu, pas sur son bord
const PART_PROCHE := 0.05  # au bord d'une petite poche : on cherche alors son cœur
const PAS_RECHERCHE_M := 120.0
const DEJA_VU_M := 1500.0
const PAS_PART := 0.035  # de la distance : les milieux rares sont de petites poches
const CHERCHE_MAX_M := 140000.0
const RESERVE_KG := 1000.0
const ESSAIS_PLANETE := 10000

## Les machines toutes faites : ce qu'on pose devant soi, de gauche à droite, tous les ECART_M.
const MACHINES := {
	"Chariot": ["chariot_a_vapeur"],
	"Chariot à râteau": ["tracteur_a_rateau"],
	"Chariot à plateau": ["chariot_a_plateau"],
	"Foreuse": ["foreuse"],
	"Chariot à marteau": ["chariot_a_marteau"],
	"Treuil": ["treuil_a_vapeur"],
	"Centrale et lampadaire": ["centrale", "lampadaire"],
}
const DEVANT_M := 4.5
const ECART_M := 5.0
## Les troncs à ramasser : où est leur bout, [à droite, derrière, longueur, rayon] depuis la machine, en mètres.
const TRONCS := {
	"Chariot à râteau": [[-4.0, -0.9, 0.9, 0.1], [-4.7, 0.3, 0.9, 0.12], [-5.4, -0.5, 0.9, 0.1], [-6.1, 0.6, 0.9, 0.11]],
	"Chariot à plateau": [[6.3, 0.2, 1.5, 0.275]],
	"Treuil": [[7.0, 0.3, 1.5, 0.275]],
}

var jeu: Jeu
var essai := "user://parties/essai_dev.json"
var vus: Dictionary[int, PackedVector2Array] = {}  ## Par milieu : où on a déjà sauté, pour que le clic suivant aille ailleurs.
var tours_de_lieu: Dictionary[String, int] = {}

var _retours: Array[Dictionary] = []
var _essais_planete: Dictionary[int, int] = {}
var _machines: Array[Machine] = []  # posées d'ici
var _troncs: Array[RigidBody3D] = []


func _init(p_jeu: Jeu) -> void:
	jeu = p_jeu


# --- Aller ---

## Sur une autre planète : son numéro, la direction depuis son centre, la hauteur au-dessus du sol, et vers où on regarde.
func ou_suis_je() -> Dictionary:
	var planete := jeu.planete
	if planete.ici != 0:
		var ou := jeu.joueur.global_position
		var l := planete.locale_de(ou)
		var r := l.rayon_m()
		var devant := -jeu.joueur.global_basis.z
		return {"est": 0.0, "nord": 0.0, "alt": 0.0, "cap": 0.0, "astre": planete.ici, "direction": [l.x_m / r, l.y_m / r, l.z_m / r],
				"haut": planete.altitude_m(ou) - maxf(0.0, planete.altitude_sol_m(ou)), "devant": [devant.x, devant.y, devant.z],
				"regard": jeu.joueur.hausse_rad(), "vol": jeu.joueur.en_vol}
	var p := jeu.reperer(jeu.joueur.global_position)
	return {"est": p.x, "nord": p.y, "alt": p.z, "cap": jeu.joueur.cap_rad(jeu.repere(p.x, p.y, p.z).basis),
			"regard": jeu.joueur.hausse_rad(), "vol": jeu.joueur.en_vol}


## Pose le joueur au sol à cet endroit, ou en vol au-dessus.
func aller(ou: Vector2, en_vol := false, alt_m := NAN) -> void:
	_retours.append(ou_suis_je())
	var sol := maxf(jeu.sol_m(ou.x, ou.y), -1.0) if is_nan(alt_m) else alt_m
	var e := ou_suis_je()
	e.erase("astre")
	e.merge({"est": ou.x, "nord": ou.y, "alt": sol + (VOL_ARRIVEE_M if en_vol else jeu.pieds_m() + 0.05), "vol": en_vol}, true)
	_remettre(e)


## Sur la terre ferme d'une autre planète, dans son milieu le plus courant. Chaque appel va à un autre endroit.
## soleil : la direction d'où vient la lumière, pour arriver de jour.
func aller_planete(numero: int, en_vol := false, soleil := Vector3.ZERO) -> bool:
	var relief: Relief = jeu.planete.reliefs[numero]
	var milieux: Dictionary = jeu.planete.astres[numero].milieux
	var milieu: int = milieux.keys().reduce(func(a: int, b: int) -> int: return a if milieux[a] >= milieux[b] else b)
	var i: int = _essais_planete.get(numero, 0)
	for essai in ESSAIS_PLANETE:
		i += 1
		# Des directions bien réparties sur la sphère.
		var y := 1.0 - 2.0 * fposmod(i * 0.754877666, 1.0)
		var d := Vector3(sqrt(1.0 - y * y) * cos(2.399963 * i), y, sqrt(1.0 - y * y) * sin(2.399963 * i)).normalized()
		if soleil and d.dot(soleil) < 0.4:
			continue
		var h := relief.altitude_m(d.x, d.y, d.z)
		if h > 5.0 and relief.milieux_en(d.x, d.y, d.z, h)[milieu] > 0.5 and _degage(relief, d, h):
			_essais_planete[numero] = i
			_retours.append(ou_suis_je())
			var devant := d.cross(Vector3.UP)
			_remettre({"astre": numero, "direction": [d.x, d.y, d.z], "haut": VOL_ARRIVEE_M if en_vol else jeu.pieds_m() + 0.05,
					"devant": [devant.x, devant.y, devant.z], "regard": 0.0, "vol": en_vol})
			return true
	return false


func revenir() -> bool:
	if _retours.is_empty():
		return false
	_remettre(_retours.pop_back())
	return true


func _remettre(e: Dictionary) -> void:
	jeu.a_bord = false
	jeu.joueur.voler(bool(e.vol))
	if e.get("astre", 0):
		var d: Array = e.direction
		var devant := Vector3(e.devant[0], e.devant[1], e.devant[2])
		jeu.planete.aller(int(e.astre), Vector3(d[0], d[1], d[2]), e.haut)
		# La même place en 64 bits : à 100 km du centre, une direction en 32 bits perd des centimètres.
		var n := sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2])
		var r: float = (jeu.planete.sol.rayon_m + maxf(0.0, jeu.planete.sol.altitude_m(d[0] / n, d[1] / n, d[2] / n)) + e.haut) / n
		jeu.joueur.global_position = jeu.planete.point_local(Position.new(d[0] * r, d[1] * r, d[2] * r))
		var haut := jeu.planete.haut_en(jeu.joueur.global_position)
		devant -= haut * devant.dot(haut)
		if devant.length() > 0.01:
			jeu.joueur.global_basis = Basis.looking_at(devant.normalized(), haut)
		jeu.joueur.up_direction = haut
		jeu.joueur.hausser(e.get("regard", 0.0))
		return
	jeu.teleporter(e.est, e.nord, e.alt, e.cap)
	jeu.joueur.hausser(e.get("regard", 0.0))


## Un cœur de ce milieu, hors de ceux déjà visités. Vector2.INF s'il n'y en a pas.
## D'abord les poches que le monde a tirées, de la plus proche à la plus lointaine : certaines sont trop petites
## pour qu'on tombe dessus. Puis on interroge le relief lui-même, en anneaux de plus en plus larges.
func chercher_milieu(milieu: int) -> Vector2:
	var p := ou_suis_je()
	var ici := Vector2(p.est, p.nord)
	if not ici.is_finite() or ici.length() > CHERCHE_MAX_M:
		ici = Vector2.ZERO
	var poches := _poches(milieu)
	poches.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(ici) < b.distance_to(ici))
	for ou in poches:
		var la := _essayer(milieu, ou)
		if la.is_finite():
			return la
	var r := PAS_RECHERCHE_M
	while r < CHERCHE_MAX_M:
		var pas := maxf(PAS_RECHERCHE_M, PAS_PART * r)
		var nb := ceili(TAU * r / pas)
		for i in nb:
			var la := _essayer(milieu, ici + Vector2.from_angle(TAU * i / nb) * r)
			if la.is_finite():
				return la
		r += pas
	vus.erase(milieu)  # on a fait le tour : on recommence
	return Vector2.INF


func _poches(milieu: int) -> Array[Vector2]:
	var a := jeu.archipel()
	var zones: Array = a.zones.duplicate()
	for t in a.terres:
		zones.append_array(t.zones)
	var liste: Array[Vector2] = []
	for z: Archipel.Zone in zones:
		if z.milieu != milieu:
			continue
		for ou in z.points if z.points else PackedVector2Array([z.ou]):
			if z.anneau_m > 0.0:
				for k in 8:
					liste.append(ou + Vector2.from_angle(TAU * k / 8.0) * z.anneau_m)
			else:
				liste.append(ou)
	return liste


## Cet endroit, ou le cœur tout proche. Vector2.INF si ce milieu n'y est pas, ou si on y est déjà allé.
func _essayer(milieu: int, ou: Vector2) -> Vector2:
	var deja: PackedVector2Array = vus.get(milieu, PackedVector2Array())
	var neuf := func(q: Vector2) -> bool:
		return q.length() < CHERCHE_MAX_M and not Array(deja).any(func(v: Vector2) -> bool: return v.distance_to(q) < DEJA_VU_M)
	if not neuf.call(ou):
		return Vector2.INF
	var part := part_de(milieu, ou)
	if part <= PART_PROCHE:
		return Vector2.INF
	ou = _grimper(milieu, ou, part)
	if not neuf.call(ou) or part_de(milieu, ou) <= PART_MIN:
		return Vector2.INF
	deja.append(ou)
	vus[milieu] = deja
	return ou


## Un sol à peu près plat, et pas au fond d'une crevasse : rien de haut juste autour.
static func _degage(relief: Relief, d: Vector3, h: float) -> bool:
	var base := Basis(Quaternion(Vector3.UP, d))
	for i in 8:
		var cote := base * Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0))
		for portee: Vector2 in [Vector2(20.0, 8.0), Vector2(120.0, 30.0)]:
			var q := (d + cote * portee.x / relief.rayon_m).normalized()
			var ecart := relief.altitude_m(q.x, q.y, q.z) - h
			if ecart > portee.y or portee.x < 50.0 and ecart < -portee.y:
				return false
	return true


## Du bord d'une poche vers son cœur, à pas de plus en plus petits.
func _grimper(milieu: int, ou: Vector2, part: float) -> Vector2:
	var pas := 80.0
	while pas > 5.0 and part <= PART_MIN:
		var mieux := ou
		for i in 8:
			var essai := ou + Vector2.from_angle(TAU * i / 8.0) * pas
			var p := part_de(milieu, essai)
			if p > part:
				part = p
				mieux = essai
		if mieux == ou:
			pas *= 0.5
		ou = mieux
	return ou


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
	var deja_vu := milieu in vus
	var ou := chercher_milieu(milieu)
	if deja_vu and not ou.is_finite():
		ou = chercher_milieu(milieu)  # on a fait le tour : retour au premier
	if ou.is_finite():
		aller(ou, en_vol)
	return ou.is_finite()


## nom -> endroits, en (est, nord, altitude du sol ou NAN).
func lieux() -> Dictionary:
	var a := jeu.archipel()
	var l := {"Départ": [jeu.reveil()], "Forge": [_devant_forge()], "Mine": [Vector2(jeu.MINE.x, jeu.MINE.y + 3.0)], "Plage": [jeu.plage(4.0, 8.0)],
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


## Du côté ouvert de l'abri, qui regarde le départ.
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
	jeu.commencer({"nom": "Essai de dev", "dev": true, "personnage": jeu.personnage, "monde": reglages.en_texte()})
	vus.clear()
	tours_de_lieu.clear()
	_retours.clear()
	if ici.has("astre"):
		_remettre(ici)
	elif Vector2(ici.est, ici.nord).is_finite():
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
	if e.get("astre", 0.0):
		for nom: String in ["direction", "devant"]:
			var v: Variant = e.get(nom)
			if v is not Array or v.size() != 3 or not v.all(func(x: Variant) -> bool: return x is float):
				return {}
		if e.get("haut") is not float or int(e.astre) not in range(1, PLANETES.size() + 1):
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


## Une machine toute faite devant soi, chaudière chaude et déjà lancée, sans rien payer, et de quoi l'essayer.
## La suivante remplace celle d'avant. Faux s'il y a déjà trop de machines, ou ailleurs que sur la première planète.
func poser_machine(nom: String) -> bool:
	_ranger_machines()
	var plans := (MACHINES[nom] as Array).map(func(m: String) -> Machine.Plan: return Exemples.new().call(m))
	if jeu.planete.ici != 0 or plans.any(jeu.trop_de_machines):
		jeu.evenement.emit("refus")
		return false
	var joueur := jeu.reperer(jeu.joueur.global_position)
	var cap := jeu.joueur.cap_rad(jeu.repere(joueur.x, joueur.y, joueur.z).basis)
	var ici := jeu.repere(joueur.x, joueur.y, jeu.sol_m(joueur.x, joueur.y), cap)
	for i in plans.size():
		var chaudieres := {}
		for id: String in plans[i].pieces:
			if plans[i].pieces[id].type == "chaudiere":
				chaudieres[id] = {"eau_kg": 8.0, "temperature_k": 415.0}
		var etat := {"chaudieres": chaudieres, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true, "vitesses": [-25.0]} if chaudieres else {}
		var ou := jeu.reperer(ici * Vector3(ECART_M * i, 0.0, -DEVANT_M))
		jeu._creer_machine(plans[i], etat, ou.x, ou.y, jeu.sol_m(ou.x, ou.y), cap)
		_machines.append(jeu.machines[-1])
	var recolte := jeu.get_parent().get_node_or_null("Recolte")
	for t: Array in TRONCS.get(nom, []) if recolte else []:
		var ou := jeu.reperer(ici * Vector3(t[0], 0.0, t[1] - DEVANT_M))
		var b: Bois = Bois.creer(Tronc.new(PackedVector2Array([Vector2(0.0, t[3]), Vector2(t[2], t[3])])), "prairie_arbre_b", 1.0, false, false)
		recolte._ajouter(b, jeu.repere(ou.x, ou.y, jeu.sol_m(ou.x, ou.y) + t[3] + 0.05, cap) * Transform3D(Basis(Vector3.BACK, -0.5 * PI), Vector3.ZERO))
		_troncs.append(b)
	jeu.evenement.emit("construit")
	return true


func _ranger_machines() -> void:
	for m in _machines:
		if is_instance_valid(m) and m in jeu.machines:
			jeu.cables.debrancher(m)
			jeu.cordes.quitter(m)
			jeu.machines.erase(m)
			jeu._retirer(m)
	_machines.clear()
	for b in _troncs:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			jeu.cordes.decrocher(b)
			b.get_parent()._oublier(b)
	_troncs.clear()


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
