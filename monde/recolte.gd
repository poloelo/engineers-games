extends Node3D
## La hache, la pioche, les mains et le petit sac : couper, casser, porter, traîner.
## 1 : hache. 2 : pioche. Molette : l'un, l'autre, ou les mains. Clic gauche : lever l'outil tant
## qu'on appuie, l'abattre quand on lâche. E, ou clic gauche à mains nues : prendre, puis lâcher.
##
## Les mains tirent le point qu'on a saisi avec une force limitée. Assez léger, ça se soulève.
## Trop lourd, ça traîne ou ça roule.
##
## Simplifications :
## - Le joueur traverse ce qui bouge. Ce qui est lourd et immobile redevient solide : on monte dessus.
## - Un objet qui tombe ne blesse pas.
## - Ce qui est dans le sac n'a plus de forme, seulement une masse.

signal coup(quoi: Dictionary)  ## {matiere, ou, normale, direction, energie_j, entre, corps}
signal craque(corps: Node3D, effort: float)
signal tombe(corps: Node3D)
signal detache(ou: Vector3, kg: float, matiere: String)
signal choc(corps: RigidBody3D, energie_j: float)
signal feuilles(ou: Vector3, rayon_m: float, toutes: bool)
signal pris(quoi: String)  ## outil, sac, mains, lache, depot, refus
signal dans_le_vide
signal ronge(ou: Vector3, vers: Vector3, kg: float, matiere: String)  ## une toupie

const Jeu := preload("res://monde/jeu.gd")
const Decor := preload("res://monde/decor.gd")
const Semis := preload("res://monde/semis.gd")
const Outil := preload("res://sim/outil.gd")
const Tronc := preload("res://sim/tronc.gd")
const Roche := preload("res://sim/roche.gd")
const Arbres := preload("res://monde/arbres.gd")
const Blocs := preload("res://monde/blocs.gd")
const Bois := preload("res://monde/bois.gd")
const Bloc := preload("res://monde/bloc.gd")
const Formes := preload("res://monde/formes.gd")
const Position := preload("res://monde/position.gd")

const OUTILS := ["hache", "pioche"]
const ALLONGE_M := 2.7  # bras et manche
const MAIN_M := 2.6
const FORCE_N := 480.0  # deux bras solides : 49 kg soulevés, pas plus
const RAIDEUR := 9.0
const AMORTI := 7.0
const GLISSE_M := 2.0  # trop loin des mains, on lâche. Plus que la hauteur des yeux : on peut lever la tête d'un coup
const SAC_MAX_KG := 25.0
const SAC_PIECE_MAX_KG := 9.0
const LOURD_KG := 55.0
const POINTE_M := 0.03  # la pioche entre un peu avant de fendre
const ELAN_RENDU := 0.5  # part de l'élan de la tête qui passe au morceau détaché
const FILON_SUR := 5  # un bloc de la prairie sur tant est un filon

const REMPLACE := "rocher_b"
const REMPLACE_GROS := "rocher_c"
const TEINTE := Color(0.76, 0.71, 0.60)  # la roche de la prairie, dans monde/semis.gd

@export var jeu: Jeu
@export var decor: Decor

var outils := {"hache": Outil.hache(), "pioche": Outil.pioche()}
var possedes := {}
var en_main := ""  ## "hache", "pioche", ou rien.
var tenu: RigidBody3D
var prise := Vector3.ZERO  ## Le point saisi, dans le repère de l'objet.
var distance_m := 1.4
var sac := {"cuivre": 0.0, "pierre": 0.0}
var vivants: Array[RigidBody3D] = []
var outils_poses := {}  ## nom -> corps à ramasser

var _places: Dictionary[Node3D, Position] = {}  ## Ce qui ne bouge pas.
var _enleves := {}  ## Par cellule du décor, les pièces coupées ou cassées.
var _ancien_role := ""


func _ready() -> void:
	# Les blocs se taillent en une demi-seconde : avant la partie, pas au premier coup.
	Blocs.modele(0)
	decor.filtre = _filtrer
	jeu.planete.recentre.connect(_suivre)
	jeu.annexes["recolte"] = self
	commencer({})


# --- Partie ---

func vider() -> void:
	lacher()
	for v in vivants.duplicate():
		_oublier(v)
	for nom: String in outils_poses:
		_places.erase(outils_poses[nom])
		outils_poses[nom].queue_free()
	outils_poses.clear()
	en_main = ""
	possedes = {}
	sac = {"cuivre": 0.0, "pierre": 0.0}
	if not _enleves.is_empty():
		_enleves = {}
		decor.recommencer()


func commencer(e: Dictionary) -> void:
	vider()
	if e.is_empty():
		_premiers()
		return
	_enleves = {}
	for cle: String in e.enleves:
		# Des parties ont été gardées avec « 0: » devant les cellules de la première planète.
		_enleves[cle.trim_prefix("0:")] = e.enleves[cle].map(func(i: float) -> int: return int(i))
	if _enleves:
		decor.recommencer()
	sac = e.sac.duplicate()
	for nom: String in e.possedes:
		possedes[nom] = true
	for nom: String in OUTILS:
		if nom not in possedes:
			_poser_outil(nom)
	for d: Dictionary in e.vivants:
		var v: RigidBody3D = Bois.lire(d) if d.type == "bois" else Bloc.lire(d)
		var base := Basis(Quaternion(d.q[0], d.q[1], d.q[2], d.q[3]).normalized())
		_ajouter(v, Transform3D(base, jeu.planete.point_de(Position.new(d.p[0], d.p[1], d.p[2]))))


func etat() -> Dictionary:
	var liste := []
	for v in vivants:
		var d: Dictionary = v.etat()
		var p: Position = _places.get(v, jeu.planete._positions.get(v, jeu.planete.position_de(v.global_position)))
		var q := v.global_basis.get_rotation_quaternion()
		d.merge({"p": [p.x_m, p.y_m, p.z_m], "q": [q.x, q.y, q.z, q.w]})
		liste.append(d)
	return {"sac": sac.duplicate(), "possedes": possedes.keys(), "enleves": _enleves.duplicate(true), "vivants": liste}


## Autour du départ : de quoi essayer tout de suite.
func _premiers() -> void:
	for nom: String in OUTILS:
		_poser_outil(nom)
	var h := RandomNumberGenerator.new()
	h.seed = jeu.planete.relief.reglages.graine
	# Deux gros rochers d'abord, qu'on voit du départ et que la pioche entame à peine.
	var g := RandomNumberGenerator.new()
	g.seed = h.seed + 7
	for i in 2:
		for essai in 60:
			var ou := Vector2.from_angle(g.randf_range(0.0, TAU)) * g.randf_range(28.0, 46.0)
			if jeu._libre(ou) and _plat(ou) and jeu.archipel().ecart_chemin_m(ou) > 5.0 and not jeu.arbres.any(func(a: Dictionary) -> bool: return Vector2(a.est, a.nord).distance_to(ou) < 5.0) \
					and not vivants.any(func(v: RigidBody3D) -> bool: return v.global_position.distance_to(jeu.point(ou.x, ou.y, jeu.sol_m(ou.x, ou.y))) < 15.0):
				poser_bloc(ou.x, ou.y, "gros", i)
				break
	for i in 9:
		for essai in 40:
			var ou := Vector2.from_angle(h.randf_range(0.0, TAU)) * h.randf_range(13.0, 48.0)
			var pris_ici := jeu.arbres.any(func(a: Dictionary) -> bool: return Vector2(a.est, a.nord).distance_to(ou) < 3.0)
			if jeu._libre(ou) and not pris_ici and not vivants.any(func(v: RigidBody3D) -> bool: return Blocs.est_gros(v.rang) and v.global_position.distance_to(jeu.point(ou.x, ou.y, jeu.sol_m(ou.x, ou.y))) < 5.0):
				poser_bloc(ou.x, ou.y, "cuivre" if i % 3 == 0 else "pierre", h.randi())
				break


func _plat(ou: Vector2) -> bool:
	var z := jeu.sol_m(ou.x, ou.y)
	return [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)].all(func(e: Vector2) -> bool: return absf(jeu.sol_m(ou.x + e.x, ou.y + e.y) - z) < 0.5)


const PLACES_OUTILS := {"hache": Vector3(-1.2, 0.0, 2.9), "pioche": Vector3(2.45, 0.0, 2.3)}  # dans le repère de l'atelier


## Devant l'atelier : la hache dans un billot, la pioche plantée dans l'herbe.
func _poser_outil(nom: String) -> void:
	var ou := jeu.pres_de_l_atelier(PLACES_OUTILS[nom])
	var corps := Formes.corps("outil", Formes.VISABLE)
	corps.set_meta("outil", nom)
	var f := BoxShape3D.new()
	f.size = Vector3(0.5, 1.0, 0.5)
	Formes.solide(corps, f, Formes.en(0.0, 0.5, 0.0))
	add_child(corps)
	corps.global_transform = jeu.repere(ou.x, ou.y, jeu.sol_m(ou.x, ou.y), 0.6)
	_places[corps] = jeu.planete.position_de(corps.global_position)
	outils_poses[nom] = corps


func donner_outils() -> void:
	for nom: String in OUTILS:
		_prendre_outil(nom)


func _prendre_outil(nom: String) -> void:
	possedes[nom] = true
	if nom in outils_poses:
		_places.erase(outils_poses[nom])
		outils_poses[nom].queue_free()
		outils_poses.erase(nom)
	choisir(nom)


func poser_bloc(est: float, nord: float, matiere := "pierre", tirage := 0) -> RigidBody3D:
	var k := tirage % Blocs.PIERRES
	if matiere == "cuivre":
		k = Blocs.PIERRES + tirage % Blocs.FILONS
	elif matiere == "gros":
		k = Blocs.NB + tirage % Blocs.GROS
	var b := Bloc.creer(Blocs.neuf(k), k, true, TEINTE)
	_ajouter(b, jeu.repere(est, nord, jeu.sol_m(est, nord), fposmod(tirage * 0.7, TAU)))
	return b


func poser_arbre(est: float, nord: float, nom := "prairie_arbre_b", taille := 1.0) -> RigidBody3D:
	var b := Bois.creer(Arbres.tronc(nom, taille), nom, taille, true, true)
	_ajouter(b, jeu.repere(est, nord, jeu.sol_m(est, nord) - 0.1))
	return b


func _ajouter(v: RigidBody3D, place: Transform3D) -> void:
	v.transform = place
	add_child(v)
	vivants.append(v)
	if v.ancre:
		_places[v] = jeu.planete.position_de(place.origin)
	else:
		jeu.planete.objets.append(v)
	v.secoue.connect(func(e: float) -> void: choc.emit(v, e))
	if v is Bois:
		v.branches_cassees.connect(func() -> void:
			feuilles.emit(v.global_transform * (Arbres.espece(v.nom).centre * v.taille), Arbres.espece(v.nom).rayon_m * v.taille, true))


func _oublier(v: RigidBody3D) -> void:
	vivants.erase(v)
	_places.erase(v)
	jeu.planete.oublier(v)
	v.queue_free()


func _suivre(_d: Vector3) -> void:
	for n in _places:
		n.global_position = jeu.planete.point_de(_places[n])
	for v in vivants:
		if v is Bois:
			v.lacher_souche()


# --- Le décor ---

## Les autres planètes ont les mêmes numéros de cellule : le leur vient devant.
func _cle(id: Vector4i) -> String:
	return ("%d:" % jeu.planete.ici if jeu.planete.ici else "") + "%d,%d,%d,%d" % [id.x, id.y, id.z, id.w]


## Retire ce qui a déjà été coupé, et met des blocs cassables à la place des rochers de la prairie.
## Chaque pièce garde son numéro d'origine, en dernier : c'est lui qu'on note dans la partie.
func _filtrer(c: Semis.Cellule) -> void:
	var partis: Array = _enleves.get(_cle(c.id), [])
	var gardees: Array[Array] = []
	for i in c.pieces.size():
		if i in partis:
			continue
		var piece := c.pieces[i].duplicate()
		if piece[0] in [REMPLACE, REMPLACE_GROS] and piece[4] == Semis.PRAIRIE:
			var place: Transform3D = piece[1]
			var k := absi(hash([c.id, i]))
			if piece[0] == REMPLACE_GROS:
				k = Blocs.NB + k % Blocs.GROS
			else:
				k = Blocs.PIERRES + k % Blocs.FILONS if (k / 97) % FILON_SUR == 0 else k % Blocs.PIERRES
			piece[0] = Blocs.nom(k)
			# Posé droit, à la hauteur du sol.
			var haut := Decor._haut(c)
			var base := place.basis.orthonormalized()
			piece[1] = Transform3D((Basis(Quaternion(base.y, haut)) * base).orthonormalized(), place.origin + base.y * 0.2 * place.basis.x.length())
			piece[3] = 0.0
		piece.append(i)
		gardees.append(piece)
	c.pieces = gardees


## Ce que le rayon a touché, prêt à recevoir un coup : un arbre ou un bloc du décor prend vie.
func _eveiller(v: Dictionary) -> RigidBody3D:
	var corps: Node3D = v.collider
	if corps is RigidBody3D and corps in vivants:
		return corps
	match corps.get_meta("role", ""):
		"arbre":
			var a := jeu.arbres[corps.get_meta("rang")]
			var taille: float = (corps.get_child(1) as Node3D).scale.x
			var b := Bois.creer(Arbres.tronc("prairie_arbre_b", taille), "prairie_arbre_b", taille, true, true)
			var place := corps.global_transform
			jeu._oter(corps)
			corps.get_parent().remove_child(corps)
			a.noeud = null
			a.coupe = true
			_ajouter(b, place)
			return b
		"decor":
			var trouve := decor.piece_touchee(corps, v.shape)
			if trouve.is_empty():
				return null
			var c: Semis.Cellule = trouve[0]
			var piece: Array = c.pieces[trouve[1]]
			var place: Transform3D = piece[1]
			place.origin += jeu.planete.point_local(c.centre)
			var b: RigidBody3D
			if piece[0] in Arbres.COUPABLES:
				var taille := place.basis.x.length()
				place.basis = place.basis.orthonormalized()
				b = Bois.creer(Arbres.tronc(piece[0], taille), piece[0], taille, true, true)
			elif piece[0].begins_with("bloc_"):
				var k := int(piece[0].trim_prefix("bloc_"))
				b = Bloc.creer(Blocs.neuf(k), k, true, piece[2])
			else:
				return null
			_enleves.get_or_add(_cle(c.id), []).append(piece[-1])
			decor.retirer(c, trouve[1])
			_ajouter(b, place)
			return b
	return null


# --- Les gestes ---

func libre() -> bool:
	return jeu.en_cours and not jeu.a_bord and not jeu.pose_en_cours and not jeu.bleu.visible and not (jeu.forge and jeu.forge.occupee())


func mains_prises() -> bool:
	return tenu != null or not jeu.porte.is_empty() or not libre()


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not libre():
		return
	var fait := false
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				fait = appuyer() if event.pressed else relacher()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_tourner(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				fait = true
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: fait = choisir("" if en_main == "hache" else "hache")
			KEY_2: fait = choisir("" if en_main == "pioche" else "pioche")
			KEY_E: fait = not event.shift_pressed and utiliser()
	if fait:
		get_viewport().set_input_as_handled()


func choisir(nom: String) -> bool:
	if nom and nom not in possedes:
		return true
	if en_main:
		outils[en_main].ranger()
	en_main = nom
	pris.emit("outil")
	return true


func _tourner(sens: int) -> void:
	var choix := [""]
	choix.append_array(OUTILS.filter(func(n: String) -> bool: return n in possedes))
	choisir(choix[posmod(choix.find(en_main) + sens, choix.size())])


func viser() -> Dictionary:
	return jeu._toucher(jeu.joueur.oeil().origin, -jeu.joueur.oeil().basis.z * ALLONGE_M)


## Clic gauche enfoncé. Renvoie faux si c'est à la partie de répondre.
func appuyer() -> bool:
	if tenu:
		if not _deposer():
			lacher()
		return true
	if jeu.porte or jeu.tire_un_fil():
		return false
	var role := jeu.role_vise()
	if role == "outil" or (not en_main and role in ["bois", "bloc"]):
		return utiliser()
	if role in ["objet", "tas", "bateau", "machine", "manette", "prise", "crochet", "siege", "cale", "phare"]:
		return false
	if en_main:
		outils[en_main].lever()
		return true
	if role == "arbre":
		pris.emit("refus")  # à mains nues, un arbre ne bouge pas
		return true
	return false


func relacher() -> bool:
	if en_main and not mains_prises():
		outils[en_main].abattre()
	return false


## Touche E : prendre, ranger dans le sac, lâcher, vider le sac sur un dépôt.
func utiliser() -> bool:
	if tenu:
		lacher()
		return true
	if jeu.porte or jeu.tire_un_fil():
		return false
	var v := jeu.viser()
	if not v:
		return false
	match v.collider.get_meta("role", ""):
		"outil":
			_prendre_outil(v.collider.get_meta("outil"))
			return true
		"bois", "bloc":
			saisir(v.collider, v.position)
			return true
		"tas":
			if sac_kg() > 0.0:
				vider_sac(jeu.depots[v.collider.get_meta("depot")])
				return true
	return false


func sac_kg() -> float:
	return sac.cuivre + sac.pierre


func vider_sac(d: Dictionary) -> void:
	for quoi: String in sac:
		if sac[quoi] > 0.0:
			jeu._ranger(d, quoi, sac[quoi])
			sac[quoi] = 0.0
	pris.emit("depot")


func saisir(corps: RigidBody3D, ou: Vector3) -> void:
	if corps.ancre:
		pris.emit("refus")
		return
	if corps is Bloc and corps.mass <= SAC_PIECE_MAX_KG and sac_kg() + corps.mass <= SAC_MAX_KG:
		var m: Array[float] = corps.sim.masses_kg()
		sac.pierre += m[Roche.PIERRE]
		sac.cuivre += m[Roche.CUIVRE]
		_oublier(corps)
		pris.emit("sac")
		return
	if en_main:
		outils[en_main].ranger()
	tenu = corps
	# Ce qui se porte se prend par le milieu, ce qui se traîne par où on l'a saisi.
	prise = corps.center_of_mass if corps.mass * 9.81 < FORCE_N else corps.to_local(ou)
	distance_m = clampf(jeu.joueur.oeil().origin.distance_to(ou), 1.1, 1.8)
	corps.sleeping = false
	pris.emit("mains")


func lacher() -> void:
	if tenu:
		tenu = null
		pris.emit("lache")
	jeu.charge_kg = 0.0


## Ce qu'on regarde, sans compter ce qu'on tient.
func derriere_tenu() -> Node:
	var v := _viser_derriere()
	return v.collider if v else null


func _viser_derriere() -> Dictionary:
	var v := jeu.viser()
	if v and v.collider == tenu:
		var rayon := PhysicsRayQueryParameters3D.create(jeu.joueur.oeil().origin, jeu.joueur.oeil().origin - jeu.joueur.oeil().basis.z * Jeu.PORTEE_M)
		rayon.exclude = [jeu.joueur.get_rid(), tenu.get_rid()]
		v = get_world_3d().direct_space_state.intersect_ray(rayon)
	return v


## Donne ce qu'on tient à ce qu'on regarde : dépôt, machine, bateau.
func _deposer() -> bool:
	var v := _viser_derriere()
	if not v:
		return false
	var role: String = v.collider.get_meta("role", "")
	if role not in ["tas", "machine", "manette", "prise", "crochet", "siege", "bateau"]:
		return false
	var lots := []
	var kg := _matieres_kg(tenu)
	for quoi: String in kg:
		if kg[quoi] > 0.0:
			lots.append({"quoi": quoi, "kg": kg[quoi]})
	if role in ["machine", "manette", "prise", "crochet", "siege"] and lots.size() > 1:
		pris.emit("refus")
		return true
	for lot: Dictionary in lots:
		jeu.porte = lot
		jeu._donner(v.collider, role, v)
		if jeu.porte:
			jeu.porte = {}
			return true  # refusé : il reste en main
	var parti := tenu
	lacher()
	_oublier(parti)
	pris.emit("depot")
	return true


static func _matieres_kg(v: RigidBody3D) -> Dictionary:
	if v is Bois:
		return {"bois": v.masse_bois_kg()}
	var m: Array[float] = v.sim.masses_kg()
	return {"pierre": m[Roche.PIERRE], "cuivre": m[Roche.CUIVRE]}


## Pour un chantier : le sac, et les morceaux détachés que deux bras soulèvent, ou qui ne se cassent plus. Voir jeu._lots_autour().
func lots_autour(centre: Vector3, rayon_m: float) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	if sac_kg() > 0.0:
		lots.append({"kg": sac.duplicate(), "prendre": func() -> void: sac = {"cuivre": 0.0, "pierre": 0.0},
				"rendre": func(kg: Dictionary) -> void:
					for quoi: String in kg:
						sac[quoi] += kg[quoi]})
	for v in vivants:
		var milieu := v.global_transform * v.center_of_mass
		var entier: bool = v is Bloc and v.sim.presents.size() == 1 and Blocs.recoupe(v.rang, v.sim.presents[0]) < 0  # la pioche n'en fera pas plus petit
		if v.ancre or v.mass * 9.81 > FORCE_N and not entier or milieu.distance_to(centre) > rayon_m:
			continue
		var ici := jeu.reperer(milieu)
		lots.append({"kg": _matieres_kg(v), "rendre": jeu.etaler.bind(ici.x, ici.y), "prendre": func() -> void:
			if v == tenu:
				lacher()
			_oublier(v)})
	return lots


func _physics_process(duree: float) -> void:
	if not jeu.en_cours:
		return
	if en_main:
		if mains_prises():
			outils[en_main].ranger()
		elif outils[en_main].avancer(duree):
			_arriver(outils[en_main])
	if tenu:
		_tirer()
	else:
		jeu.charge_kg = sac_kg()
	var joueur: Vector3 = jeu.joueur.global_position
	for v in vivants:
		if v.ancre:
			continue
		# Lourd et immobile : on peut monter dessus.
		var dur: bool = v != tenu and v.mass > LOURD_KG and v.linear_velocity.length_squared() < 0.06 and (v.collision_layer == 3 or v.loin_de(joueur))
		v.collision_layer = Formes.SOLIDE | Formes.VISABLE if dur else Formes.VISABLE


func _tirer() -> void:
	var oeil: Transform3D = jeu.joueur.oeil()
	var point := tenu.global_transform * prise
	var ecart := oeil.origin - oeil.basis.z * distance_m - point
	if ecart.length() > GLISSE_M + (0.0 if tenu.mass * 9.81 < FORCE_N else 0.6):
		lacher()
		return
	var v := tenu.linear_velocity + tenu.angular_velocity.cross(point - tenu.global_transform * tenu.center_of_mass)
	var poids_n := tenu.get_gravity().length() * tenu.mass
	# La masse que les mains sentent, plafonnée : au-delà, la force limite décide.
	var m := minf(tenu.mass, 60.0)
	var force := (ecart * RAIDEUR * RAIDEUR * m + (jeu.joueur.velocity - v) * AMORTI * 2.0 * m).limit_length(FORCE_N)
	# Ce qui reste de force soulève, sans dépasser le poids.
	var haut: Vector3 = jeu.joueur.up_direction
	var cote := force - haut * force.dot(haut)
	var leve := force.dot(haut) + poids_n
	force = cote + haut * clampf(leve, -FORCE_N, sqrt(maxf(0.0, FORCE_N * FORCE_N - cote.length_squared())))
	tenu.apply_force(force, point - tenu.global_position)
	if tenu.mass * 9.81 < FORCE_N:
		# Les poignets empêchent l'objet de tourner sur lui-même.
		tenu.apply_torque(-tenu.angular_velocity * 0.8 * tenu.mass * 0.3)
	tenu.sleeping = false
	# Ce que les bras portent ralentit les jambes.
	jeu.charge_kg = sac_kg() + force.length() / 9.81


## La tête de l'outil arrive au bout de sa course.
func _arriver(o: Outil) -> void:
	var v := viser()
	if not v:
		o.reprendre(0.0)
		dans_le_vide.emit()
		return
	frapper(o, v)


## Le choc : v est ce que le rayon a touché. Sert aussi aux tests.
func frapper(o: Outil, v: Dictionary) -> void:
	var direction: Vector3 = -jeu.joueur.oeil().basis.z
	var info := {"matiere": "autre", "ou": v.position, "normale": v.normal, "direction": direction, "energie_j": o.energie_j(), "entre": 0.0, "corps": v.collider}
	var corps := _eveiller(v)
	info.corps = corps if corps else v.collider
	if corps is Bois:
		_entamer(corps, o, info)
	elif corps is Bloc:
		_fendre(corps, o, info)
	else:
		if v.collider.get_meta("role", "") == "decor":
			var t := decor.piece_touchee(v.collider, v.shape)
			if t:
				info.matiere = "bois" if t[0].pieces[t[1]][0].contains("arbre") else "pierre"
		elif v.collider.has_meta("centre"):
			info.matiere = "terre"
		o.reprendre(0.02)
	coup.emit(info)


func _entamer(b: Bois, o: Outil, info: Dictionary) -> void:
	info.matiere = "bois"
	var c := b.entailler(info.ou, info.direction, o.energie_j() * o.coupe)
	info.entre = o.coupe
	info.profondeur_m = c.profondeur_m
	info.aire_m2 = c.aire_m2
	o.reprendre(c.profondeur_m)
	if b.ancre and b.couronne.w > 0.0:
		feuilles.emit(b.global_transform * Vector3(b.couronne.x, b.couronne.y, b.couronne.z), Arbres.espece(b.nom).rayon_m * b.taille, false)
	if c.casse:
		_separer(b, c.casse)
	else:
		craque.emit(b, b.effort)


func _separer(b: Bois, ou: Dictionary) -> void:
	var bouts := b.sim.separer(ou.y)
	var haut := Bois.creer(bouts[1], b.nom, b.taille, false, b.couronne.w > 0.0)
	var debout := b.ancre
	b.sim = bouts[0]
	b.couronne = Vector4.ZERO
	b._pli = Vector2.ZERO
	if b._feuilles:
		b._feuilles.queue_free()
		b._feuilles = null
	b.refaire()
	_ajouter(haut, b.global_transform)
	haut.linear_velocity = b.linear_velocity
	haut.angular_velocity = b.angular_velocity
	if debout:
		haut.basculer(b, ou.y, ou.pli)
		tombe.emit(haut)
	else:
		detache.emit(b.global_transform * Vector3(b.sim.axe_en(ou.y).x, ou.y, b.sim.axe_en(ou.y).y), haut.mass, "bois")


func _fendre(b: Bloc, o: Outil, info: Dictionary) -> void:
	var elan_ns := o.tete_kg * o.vitesse_m_s * ELAN_RENDU
	_casser(b, info, o.energie_j() * o.casse, elan_ns)
	info.entre *= o.casse
	o.reprendre(0.0)


## Un coup sur un bloc, d'une pioche ou d'un marteau.
func _casser(b: Bloc, info: Dictionary, energie_j: float, elan_ns: float) -> void:
	info.matiere = "cuivre" if b.matiere_en(info.ou) == Roche.CUIVRE else "pierre"
	b.recouper()
	var pointe := b.to_local(info.ou + info.direction * POINTE_M)
	var c := b.sim.frapper(pointe, energie_j)
	b.marquer(info.ou, info.normale, 0.05 * sqrt(energie_j / 165.0))
	info.entre = 1.0 if c.rompus else 0.5
	info.usure = 1.0 if c.rompus else b.sim.usure(c.atteints[0]) if c.atteints else 0.0
	_detacher(b, info.direction * elan_ns, info.ou)


## Le coup d'un marteau de machine. v : ce que sa tête a rencontré.
func coup_de_machine(v: Dictionary, direction: Vector3, energie_j: float, elan_ns: float) -> void:
	var info := {"matiere": "autre", "ou": v.position, "normale": v.normal, "direction": direction, "energie_j": energie_j, "entre": 0.0, "corps": v.collider}
	if not is_instance_valid(v.collider):
		return
	var b := bloc_touche(v)
	if b:
		info.corps = b
		_casser(b, info, energie_j, elan_ns * ELAN_RENDU)
	elif v.collider is RigidBody3D:
		v.collider.apply_impulse(direction * elan_ns * ELAN_RENDU, v.position - v.collider.global_position)
	coup.emit(info)


## Le bloc que cette forme touche, ou null. Un bloc du décor prend vie : ses morceaux se verront au pas suivant.
func bloc_touche(v: Dictionary) -> Bloc:
	if v.collider is Bloc:
		return v.collider if v.collider in vivants else null
	if v.collider is Node3D and v.collider.get_meta("role", "") == "decor":
		var t := decor.piece_touchee(v.collider, v.shape)
		if t and t[0].pieces[t[1]][0].begins_with("bloc_"):
			return _eveiller(v) as Bloc
	return null


## Une toupie qui va dans ce sens, vu du bloc, arrache ce volume à ce morceau. Les cailloux tombent en tas.
## Renvoie ce qui est vraiment parti.
func ronger(b: Bloc, i: int, sens: Vector3, volume_m3: float, ou: Vector3, vers: Vector3) -> float:
	var matiere: int = b.sim.morceaux[i].matiere
	var parti := b.sim.ronger(i, sens, volume_m3)
	var kg := parti * Roche.MASSE_VOLUMIQUE_KG_M3[matiere]
	var nom := "cuivre" if matiere == Roche.CUIVRE else "pierre"
	jeu.entasser(nom, kg, ou + vers * 0.3)
	ronge.emit(ou, vers, kg, nom)
	if b.sim.presents.is_empty():
		_oublier(b)
	elif i in b.sim.presents:
		b.refaire()
	else:
		_detacher(b, Vector3.ZERO, ou, true)
	return parti


## Ce qui ne tient plus à rien s'en va.
func _detacher(b: Bloc, elan: Vector3, ou: Vector3, change := false) -> void:
	var groupes: Array[Array] = b.sim.groupes()
	if groupes.size() == 1 and (not b.ancre or b.sim.au_sol()):
		if change:
			b.refaire()
		else:
			b.redessiner()
		return
	# Le groupe encore en terre, sinon le plus lourd, garde ce corps. Les autres s'en vont.
	var parts := groupes.map(func(g: Array) -> Roche: return b.sim.extraire(g))
	var note := func(r: Roche) -> float: return r.masse_kg() + (1e6 if b.ancre and r.au_sol() else 0.0)
	parts.sort_custom(func(x: Roche, y: Roche) -> bool: return note.call(x) > note.call(y))
	for i in parts.size():
		var r: Roche = parts[i]
		if i == 0 and (not b.ancre or r.au_sol()):
			b.sim = r
			b.refaire()
			continue
		var libre_ici := Bloc.creer(r, b.rang, b.ancre and r.au_sol(), b.teinte)
		_ajouter(libre_ici, b.global_transform)
		if not libre_ici.ancre:
			libre_ici.linear_velocity = b.linear_velocity
			libre_ici.apply_impulse(elan / parts.size(), ou - libre_ici.global_position)
			var m := r.masses_kg()
			detache.emit(libre_ici.global_transform * libre_ici.center_of_mass, libre_ici.mass, "cuivre" if m[1] > m[0] else "pierre")
	if b.ancre and not b.sim.au_sol():
		_oublier(b)
