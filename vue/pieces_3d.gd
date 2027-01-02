extends Node3D
## Les pièces et les liens d'un plan, en volume. Sert au monde bleu et aux machines posées dehors.
## Tout ce qui bouge est lu dans la simulation. Les corps creux sont en verre : on voit l'eau, la vapeur et le piston.
## x et y sont ceux du plan, z est la profondeur de chaque pièce.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Moteur := preload("res://sim/machine_vapeur.gd")
const Mouvement := preload("res://sim/mouvement.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")
const Solides := preload("res://vue/solides.gd")
const Roulage := preload("res://sim/roulage.gd")
const Rateau := preload("res://sim/rateau.gd")
const Plateau := preload("res://sim/plateau.gd")
const Foreuse := preload("res://sim/foreuse.gd")

const ATM_PA := 101325.0
const PRESSION_PLEINE_PA := 1.0e6
const JAUGE_MAX_PA := 1.2e6
const JAUGE_FORGEE_PA := 2.4e6
const JAUGE_M := 0.045
const ROTATION_AVANT := Basis(Vector3.RIGHT, 0.5 * PI)  # un cylindre de Godot est debout : le voici couché vers nous
const LUMIERE_K := 1300.0  # un filament plus froid n'éclaire rien autour
const RESSORT_REPOS_TOURS := 2.5

const RATEAU_BLEU_M := 0.3
const PLATEAU_BLEU_M := 0.3
const TOUPIE_BLEU_M := 0.3

var plan: Plan
var mecanisme: Mecanisme
var fantome := Color(0.0, 0.0, 0.0, 0.0)  ## Opaque ou non : tout se dessine de cette seule couleur, comme un modèle à suivre.
var carter := false  ## Dehors, les corps creux sont en cuivre : le verre ne sert qu'à comprendre.
var z_de := {}  ## pièce -> sa profondeur, quand elle n'est pas celle du plan.
var marques := {}  ## pièce ou lien -> la matière posée par-dessus : survolée, choisie.

var _vues := {}  # id -> {cle, noeud, tourne, anime}
var _liens := {}
var _axes := {}  # "x,y" -> {cle, noeud}


## À rappeler à chaque image. Ne refait que ce qui a changé de forme.
func suivre(p: Plan, m: Mecanisme, sauf := {}) -> void:
	plan = p
	mecanisme = m
	for id: String in _vues.keys():
		if not plan.pieces.has(id) or sauf.has(id):
			_vues[id].noeud.queue_free()
			_vues.erase(id)
	for id: String in plan.pieces:
		if not sauf.has(id) and _est_monte(id):
			_suivre_piece(id)
	for id: String in _liens.keys():
		if not plan.liens.has(id) or sauf.has(id):
			_liens[id].noeud.queue_free()
			_liens.erase(id)
	for id: String in plan.liens:
		if not sauf.has(id) and _est_monte(plan.liens[id].de) and (plan.liens[id].vers == "" or _est_monte(plan.liens[id].vers)):
			_suivre_lien(id)
	_suivre_axes(sauf)


func _est_monte(id: String) -> bool:
	return not plan.pieces[id].type in Pieces.TOURNANTES or mecanisme.axe_de.has(id)


func _suivre_piece(id: String) -> void:
	var piece: Dictionary = plan.pieces[id]
	var cle := piece.duplicate()
	for nom: String in ["x", "y", "rang", "ouverture", "serrage", "position", "ferme", "feu", "remonte_tours"]:
		cle.erase(nom)
	cle.sens_u = Pieces.direction(plan, id)
	cle.tringle = mecanisme._est_pris(id, "levier")
	if not _vues.has(id) or _vues[id].cle != cle:
		if _vues.has(id):
			_vues[id].noeud.queue_free()
		var noeud := Node3D.new()
		var tourne := Node3D.new()
		noeud.add_child(tourne)
		add_child(noeud)
		_vues[id] = {"cle": cle, "noeud": noeud, "tourne": tourne, "marque": null}
		_vues[id].anime = call("_" + piece.type, id, piece, noeud, tourne)
		if fantome.a > 0.0:
			_peindre(noeud, Solides.lisse(fantome))
	var v: Dictionary = _vues[id]
	v.noeud.position = Vector3(piece.x, piece.y, _z(id))
	if mecanisme.axe_de.has(id):
		v.tourne.rotation.z = mecanisme.axes.angle_rad[mecanisme.axe_de[id]]
	if v.anime is Callable and v.anime.is_valid():
		v.anime.call()
	_marquer(v, id)


func _z(id: String) -> float:
	return z_de.get(id, Pieces.profondeur_m(plan.pieces[id]))


func _corps_creux() -> Material:
	return Solides.cuivre() if carter else Solides.verre()


func _marquer(v: Dictionary, id: String) -> void:
	var marque: Material = marques.get(id)
	if v.marque != marque:
		v.marque = marque
		for m: MeshInstance3D in v.noeud.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = marque


func _peindre(noeud: Node3D, matiere: Material) -> void:
	for m: MeshInstance3D in noeud.find_children("*", "MeshInstance3D", true, false):
		m.material_override = matiere
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Un seul arbre traverse toutes les pièces enfilées au même endroit, de la plus loin à la plus proche.
func _suivre_axes(sauf: Dictionary) -> void:
	var vus := {}
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		if not piece.type in Pieces.TOURNANTES or sauf.has(id) or not mecanisme.axe_de.has(id):
			continue
		var lieu: int = mecanisme.axe_de[id]
		var e := MondeBleu.epaisseur_m(piece) + Vector2.ONE * Pieces.profondeur_m(piece)
		if vus.has(lieu):
			vus[lieu].z = minf(vus[lieu].z, e.x)
			vus[lieu].w = maxf(vus[lieu].w, e.y)
		else:
			vus[lieu] = Vector4(piece.x, piece.y, e.x, e.y)
	for lieu: int in _axes.keys():
		if not vus.has(lieu):
			_axes[lieu].queue_free()
			_axes.erase(lieu)
	for lieu: int in vus:
		if not _axes.has(lieu):
			_axes[lieu] = Solides.rondin(self, 0.0115, 1.0, Solides.lisse(fantome) if fantome.a > 0.0 else Solides.acier())
		var v: Vector4 = vus[lieu]
		_axes[lieu].transform = Transform3D(ROTATION_AVANT.scaled_local(Vector3(0.0115, v.w - v.z + 0.012, 0.0115)), Vector3(v.x, v.y, 0.5 * (v.z + v.w)))


# --- Pièces qui tournent ---

func _volant(_id: String, piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	var r: float = piece.rayon_m
	Solides.couronne(t, Solides.cercle(r, 64), r - 0.028, -0.145, -0.095, Solides.fonte())
	for i in 6:
		var b := Basis(Vector3.BACK, i * TAU / 6.0)
		Solides.boite(t, Vector3(r - 0.04, 0.016, 0.02), Solides.fonte(), b * Vector3(0.5 * r, 0.0, -0.12), b)
	Solides.rondin(t, 0.028, 0.06, Solides.fonte(), Vector3(0.0, 0.0, -0.12), ROTATION_AVANT)
	# Un repère sur la jante : on voit le sens de rotation.
	Solides.boite(t, Vector3(0.026, 0.02, 0.004), Solides.rouge(), Vector3(r - 0.014, 0.0, -0.094))
	return null


## Une roue de charron, et sous elle le rouleau qui fait la route. Une fourche à pivot : elle tourne avec la barre du conducteur.
func _roue(_id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r: float = piece.rayon_m
	roue_de_charron(t, r)
	if piece.directrice > 0.5:
		fourche(n, r)
	var rouleau := Node3D.new()
	n.add_child(rouleau)
	rouleau.position.y = -r - MondeBleu.ROULEAU_M
	Solides.rondin(rouleau, MondeBleu.ROULEAU_M, 0.12, Solides.fonte(), Vector3.ZERO, ROTATION_AVANT)
	Solides.boite(rouleau, Vector3(0.03, 0.014, 0.004), Solides.rouge(), Vector3(0.03, 0.0, 0.061))
	return func() -> void:
		rouleau.rotation.z = mecanisme.axes.angle_rad[mecanisme.axe_sol] / MondeBleu.ROULEAU_M


## En bois, cerclée de fer. Un rayon est peint : on voit le sens de rotation.
static func roue_de_charron(t: Node3D, r: float) -> void:
	var e := 0.5 * Roulage.JANTE_M
	Solides.couronne(t, Solides.cercle(r, 48), r - 0.012, -e, e, Solides.fonte())
	Solides.couronne(t, Solides.cercle(r - 0.012, 48), r - 0.05, -0.8 * e, 0.8 * e, Solides.bois())
	for i in 8:
		var b := Basis(Vector3.BACK, i * TAU / 8.0)
		Solides.boite(t, Vector3(r - 0.08, 0.026, 0.026), Solides.bois_clair() if i else Solides.rouge(), b * Vector3(0.5 * r, 0.0, 0.0), b)
	Solides.rondin(t, 0.045, 2.6 * e, Solides.bois(), Vector3.ZERO, ROTATION_AVANT)


static func fourche(n: Node3D, r: float) -> void:
	var z := 0.5 * Roulage.JANTE_M + 0.02
	for cote: float in [-1.0, 1.0]:
		Solides.boite(n, Vector3(0.03, r + 0.05, 0.014), Solides.fonte(), Vector3(0.0, 0.5 * (r + 0.05), cote * z))
	Solides.boite(n, Vector3(0.04, 0.02, 2.0 * z + 0.014), Solides.fonte(), Vector3(0.0, r + 0.05, 0.0))
	Solides.rondin(n, 0.016, 0.08, Solides.laiton(), Vector3(0.0, r + 0.09, 0.0))


## Ici il est étroit, comme le râteau.
func _plateau(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var cote := Roulage.cote(plan, piece)
	var rampe := Node3D.new()
	n.add_child(rampe)
	rampe.position.x = cote * piece.longueur_m
	plateau_en_bois(n, rampe, piece.longueur_m, PLATEAU_BLEU_M, cote)
	var haut: float = piece.y - Roulage.sol_m(plan, piece, 0.45)
	return func() -> void:
		rampe.rotation.z = cote * Plateau.rampe_rad(haut, mecanisme.leviers[id].valeur)


## Le fond, les ridelles ajourées et la rampe, dont la charnière est à l'origine de son node.
static func plateau_en_bois(n: Node3D, rampe: Node3D, long: float, large: float, cote: float) -> void:
	var e := Plateau.PLANCHE_M
	var nb := maxi(2, roundi(large / 0.16))
	for i in nb:
		var z := large * ((i + 0.5) / nb - 0.5)
		Solides.boite(n, Vector3(long, e, large / nb - 0.008), Solides.bois_clair(), Vector3(0.5 * cote * long, -0.5 * e, z))
	for z: float in [-0.5, 0.5]:
		for k in 2:
			Solides.boite(n, Vector3(long, 0.11, e), Solides.bois(), Vector3(0.5 * cote * long, 0.09 + 0.19 * k, z * (large + e)))
		for k in 3:
			Solides.boite(n, Vector3(0.05, Plateau.RIDELLE_M, e), Solides.bois(), Vector3(cote * (0.03 + 0.5 * k * (long - 0.06)), 0.5 * Plateau.RIDELLE_M, z * (large + 3.0 * e)))
	for k in 2:
		Solides.boite(n, Vector3(e, 0.11, large), Solides.bois(), Vector3(-0.5 * cote * e, 0.09 + 0.19 * k, 0.0))
	for i in nb:
		var z := large * ((i + 0.5) / nb - 0.5)
		Solides.boite(rampe, Vector3(Plateau.RAMPE_M, e, large / nb - 0.01), Solides.bois(), Vector3(0.5 * cote * Plateau.RAMPE_M, -0.5 * e, z))
	for x: float in [0.15, 1.15]:
		Solides.boite(rampe, Vector3(0.05, 0.012, large - 0.02), Solides.fonte(), Vector3(cote * x, 0.004, 0.0))


## Ici il est étroit : dehors, il prend toute la largeur du chariot et plus.
func _rateau(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var bras := Node3D.new()
	var peigne := Node3D.new()
	n.add_child(bras)
	n.add_child(peigne)
	var cote := Roulage.cote(plan, piece)
	bras_de_rateau(bras, piece.bras_m, 0.0)
	dents_de_rateau(peigne, RATEAU_BLEU_M, 5, cote)
	Solides.boite(peigne, Vector3(0.08, 0.08, RATEAU_BLEU_M), Solides.bois())
	return func() -> void:
		var bout := Rateau.bout_m(plan, piece, mecanisme.leviers[id].valeur)
		bras.rotation.z = bout.angle()
		peigne.position = Vector3(bout.x, bout.y, 0.0)


static func bras_de_rateau(n: Node3D, bras_m: float, z: float) -> void:
	Solides.boite(n, Vector3(bras_m, 0.06, 0.05), Solides.bois(), Vector3(0.5 * bras_m, 0.0, z))
	Solides.rondin(n, 0.03, 0.08, Solides.fonte(), Vector3(0.0, 0.0, z), ROTATION_AVANT)


## Des dents de fer courbées vers les roues.
static func dents_de_rateau(n: Node3D, large_m: float, nb: int, cote: float) -> void:
	var points := Rateau.dent(cote)
	for i in nb:
		var z := large_m * ((i + 0.5) / nb - 0.5)
		for k in points.size() - 1:
			var m := Solides.boite(n, Vector3(0.018, 0.018, 1.0), Solides.fonte())
			Solides.entre(m, Vector3(points[k].x, points[k].y, z), Vector3(points[k + 1].x, points[k + 1].y, z))


## Dehors, son bras et son rouleau sont dans vue/casseur.gd : ils font toute la largeur.
func _toupie(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	Solides.rondin(t, 0.045, 0.06, Solides.fonte(), Vector3.ZERO, ROTATION_AVANT)
	if carter:
		return null
	var bras := Node3D.new()
	var rouleau := Node3D.new()
	n.add_child(bras)
	n.add_child(rouleau)
	bras_de_toupie(bras, piece.bras_m, 0.05, 0.0)
	rouleau_a_dents(rouleau, piece.tete_m, TOUPIE_BLEU_M)
	var r: float = piece.tete_m + Foreuse.DENTS_M
	# Le ressort, d'autant plus serré qu'il appuie fort.
	var debut: float = MondeBleu.TOUPIE_RESSORT_M + piece.appui_n * MondeBleu.TOUPIE_M_PAR_N
	var fin: float = piece.bras_m - r
	for i in 9:
		Solides.couronne(bras, Solides.cercle(0.035, 20), 0.026, -0.004, 0.004, Solides.acier()).transform = Transform3D(Basis(Vector3.UP, 0.5 * PI), Vector3(lerpf(debut, fin, i / 8.0), 0.0, 0.0))
	Solides.boite(bras, Vector3(0.012, 0.1, 0.07), Solides.rouge(), Vector3(debut, 0.0, 0.0))
	var epais := MondeBleu.TOUPIE_ESSAI_M
	var haut := 2.0 * r + 0.06
	Solides.boite(bras, Vector3(epais, haut, TOUPIE_BLEU_M + 0.04), Solides.pierre(), Vector3(piece.bras_m + r + 0.5 * epais, 0.0, 0.0))
	var couches: Array[MeshInstance3D] = []
	for i in 3:
		couches.append(Solides.boite(bras, Vector3(0.012, haut + 0.004, TOUPIE_BLEU_M + 0.044), Solides.fonte()))
	return func() -> void:
		var etat: Dictionary = mecanisme.toupies[id]
		var u := Foreuse.sens(plan, piece, etat.baisse)
		bras.rotation.z = u.angle()
		rouleau.position = Vector3(u.x, u.y, 0.0) * piece.bras_m
		rouleau.rotation.z = mecanisme.axes.angle_rad[etat.axe]
		var recul := fposmod(float(etat.arrache_m3) / (2.0 * piece.tete_m * Foreuse.LARGE_M), 0.1)
		for i in 3:
			couches[i].position.x = piece.bras_m + r + 0.1 * (i + 1) - recul


static func bras_de_toupie(n: Node3D, bras_m: float, large_m: float, z: float) -> void:
	Solides.boite(n, Vector3(bras_m, 0.07, large_m), Solides.bois(), Vector3(0.5 * bras_m, 0.0, z))
	Solides.rondin(n, 0.035, large_m + 0.03, Solides.fonte(), Vector3(0.0, 0.0, z), ROTATION_AVANT)
	Solides.rondin(n, 0.035, large_m + 0.03, Solides.fonte(), Vector3(bras_m, 0.0, z), ROTATION_AVANT)


## Un tronc cerclé, hérissé de pointes de cuivre en hélice.
static func rouleau_a_dents(n: Node3D, tete_m: float, large_m: float) -> void:
	Solides.rondin(n, tete_m, large_m, Solides.bois(), Vector3.ZERO, ROTATION_AVANT)
	for z: float in [-0.5, 0.5]:
		Solides.rondin(n, tete_m + 0.004, 0.02, Solides.fonte(), Vector3(0.0, 0.0, z * (large_m - 0.02)), ROTATION_AVANT)
	var rangs := maxi(3, roundi(large_m / 0.09))
	for i in rangs:
		for k in 8:
			var a := (k + 0.5 * (i % 2) + 0.12 * i) * TAU / 8.0
			var d := Vector3(cos(a), sin(a), 0.0)
			Solides.rondin(n, 0.018, Foreuse.DENTS_M + 0.01, Solides.cuivre(), d * (tete_m + 0.5 * Foreuse.DENTS_M) + Vector3(0.0, 0.0, large_m * ((i + 0.5) / rangs - 0.5)),
					Basis(Vector3.BACK, a - 0.5 * PI), 0.004)


func _roue_a_rayons(t: Node3D, r: float, jante: float, z0: float, z1: float, matiere: Material) -> void:
	for i in 5:
		var b := Basis(Vector3.BACK, (i + 0.5) * TAU / 5.0)
		Solides.boite(t, Vector3(r - jante, 0.01, 0.5 * (z1 - z0)), matiere, b * Vector3(0.5 * (r - 0.5 * jante), 0.0, 0.5 * (z0 + z1)), b)
	Solides.rondin(t, 0.02, z1 - z0, matiere, Vector3(0.0, 0.0, 0.5 * (z0 + z1)), ROTATION_AVANT)


func _engrenage(id: String, piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	var dents := int(piece.dents)
	var creux := 0.5 * Pieces.MODULE_M * 1.6
	var contour := PackedVector2Array()
	for i in dents:
		for c: Array in [[-0.32, -1.0], [-0.14, 1.0], [0.14, 1.0], [0.32, -1.0]]:
			contour.append(Vector2.from_angle((i + c[0]) * TAU / dents) * (r + c[1] * creux))
	var roue := Node3D.new()
	t.add_child(roue)
	var ajouree := r > 0.05
	Solides.couronne(roue, contour, r - 0.018 if ajouree else 0.005, -0.065, -0.035, Solides.laiton())
	if ajouree:
		_roue_a_rayons(roue, r, 0.018, -0.06, -0.04, Solides.laiton())
	Solides.boite(t, Vector3(minf(0.012, 0.4 * r), 0.006, 0.002), Solides.rouge(), Vector3(r - 0.01, 0.0, -0.034))
	return func() -> void: roue.rotation.z = _calage_dents(id)


## Décale les dents pour qu'elles tombent dans les creux de la voisine.
## Le jeu entre les dents n'est pas simulé : c'est seulement le dessin qui s'ajuste.
func _calage_dents(id: String) -> float:
	var piece: Dictionary = plan.pieces[id]
	for autre: String in plan.pieces:
		if autre == id:
			return 0.0
		var a: Dictionary = plan.pieces[autre]
		if a.type != "engrenage" or not Pieces.s_engrenent(piece, a) or not mecanisme.axe_de.has(autre):
			continue
		var vers := (Pieces.position(a) - Pieces.position(piece)).angle()
		var la: float = (vers + PI - _angle(autre) - _calage_dents(autre)) * a.dents / TAU
		return vers - _angle(id) - (0.5 - fposmod(la, 1.0)) * TAU / piece.dents
	return 0.0


func _angle(id: String) -> float:
	return mecanisme.axes.angle_rad[mecanisme.axe_de[id]]


func _vitesse(id: String) -> float:
	return mecanisme.axes.vitesse_rad_s[mecanisme.axe_de[id]]


func _poulie(_id: String, piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	var r: float = piece.rayon_m
	var creuse := r > 0.05
	Solides.couronne(t, Solides.cercle(r, 48), r - 0.012 if creuse else 0.005, -0.062, -0.038, Solides.bois())
	for z: float in [-0.065, -0.038]:
		Solides.couronne(t, Solides.cercle(r + 0.005, 48), r - 0.006 if creuse else 0.005, z, z + 0.003, Solides.bois())
	if creuse:
		_roue_a_rayons(t, r, 0.012, -0.06, -0.04, Solides.bois())
	Solides.boite(t, Vector3(0.01, 0.006, 0.002), Solides.rouge(), Vector3(r - 0.006, 0.0, -0.034))
	return null


func _embrayage(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	_poulie(id, piece, n, t)
	var r := maxf(0.018, 0.6 * piece.rayon_m)
	Solides.couronne(t, Solides.cercle(r, 40), 0.005, -0.034, -0.028, Solides.cuivre())
	var disque := Solides.couronne(t, Solides.cercle(r, 40), 0.005, 0.0, 0.006, Solides.acier())
	var levier := _levier(id, piece, n)
	return func() -> void:
		# Serré, le disque touche l'autre.
		disque.position.z = -0.027 + 0.014 * (1.0 - mecanisme.leviers[id].valeur)
		levier.call()


## Le levier d'un frein ou d'un embrayage : en haut il serre, en bas il lâche.
func _levier(id: String, piece: Dictionary, n: Node3D) -> Callable:
	var bras := Solides.boite(n, Vector3(0.01, 0.01, 1.0), Solides.fonte())
	var boule := Solides.boule(n, 0.011, Solides.rouge())
	return func() -> void:
		var p := MondeBleu.levier_m(piece, mecanisme.leviers[id].valeur)
		boule.position = Vector3(p.x, p.y, 0.05)
		Solides.entre(bras, Vector3(p.x - signf(p.x) * 0.04, 0.0, 0.05), boule.position)


func _frein(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	Solides.couronne(t, Solides.cercle(r, 48), 0.005, 0.045, 0.055, Solides.acier())
	for i in 8:
		Solides.rondin(t, 0.005, 0.012, Solides.fonte(), Vector3(0.75 * r * cos(i * TAU / 8.0), 0.75 * r * sin(i * TAU / 8.0), 0.05), ROTATION_AVANT)
	var chaude := StandardMaterial3D.new()
	chaude.albedo_color = Solides.BOIS
	var machoires: Array[Node3D] = []
	for i in 2:
		var m := Node3D.new()
		n.add_child(m)
		for k in 7:
			var b := Basis(Vector3.BACK, (0.28 + 0.44 * k / 6.0 + i) * PI)
			Solides.boite(m, Vector3(0.014, 0.022, 0.03), chaude, b * Vector3(r + 0.008, 0.0, 0.0) + Vector3(0.0, 0.0, 0.05), b)
		machoires.append(m)
	var levier := _levier(id, piece, n)
	return func() -> void:
		# Les mâchoires rougissent quand elles frottent : le travail du frein devient de la chaleur.
		var serrage: float = mecanisme.leviers[id].valeur
		var chaud := clampf(serrage * absf(_vitesse(id)) * Mouvement.FREIN_NM / 200.0, 0.0, 1.0)
		chaude.emission_enabled = chaud > 0.02
		chaude.emission = Color(1.0, 0.3, 0.05) * chaud
		for i in 2:
			machoires[i].position.y = (0.012 if i == 0 else -0.012) * (1.0 - serrage)
		levier.call()


func _manivelle(_id: String, piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	var b := Basis(Vector3.BACK, piece.phase_rad)
	Solides.boite(t, Vector3(piece.rayon_m, 0.026, 0.022), Solides.fonte(), b * Vector3(0.5 * piece.rayon_m, 0.0, 0.0), b)
	Solides.rondin(t, 0.022, 0.03, Solides.fonte(), Vector3.ZERO, ROTATION_AVANT)
	Solides.rondin(t, 0.016, 0.026, Solides.fonte(), b * Vector3(piece.rayon_m, 0.0, 0.0), ROTATION_AVANT)
	Solides.rondin(t, 0.008, 0.06, Solides.acier(), b * Vector3(piece.rayon_m, 0.0, 0.025), ROTATION_AVANT)
	return null


func _excentrique(_id: String, piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	var ou := Vector3(Moteur.EXCENTRIQUE_M, 0.0, 0.0).rotated(Vector3.BACK, piece.phase_rad)
	Solides.rondin(t, 0.032, 0.016, Solides.cuivre(), ou + Vector3(0.0, 0.0, 0.035), ROTATION_AVANT)
	Solides.rondin(t, 0.007, 0.03, Solides.acier(), ou + Vector3(0.0, 0.0, 0.045), ROTATION_AVANT)
	return null


func _roue_pales(_id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r: float = piece.rayon_m
	for z: float in [-0.02, 0.055]:
		Solides.couronne(t, Solides.cercle(0.74 * r, 48), 0.6 * r, z, z + 0.006, Solides.bois())
	_roue_a_rayons(t, 0.66 * r, 0.05 * r, 0.0, 0.04, Solides.bois())
	for i in 12:
		var b := Basis(Vector3.BACK, i * TAU / 12.0)
		Solides.boite(t, Vector3(0.3 * r, 0.008, 0.078), Solides.rouge() if i == 0 else Solides.bois_clair(), b * Vector3(0.85 * r, 0.0, 0.02), b)
	# Les deux buses.
	Solides.entre(Solides.boite(n, Vector3(0.022, 0.022, 1.0), Solides.cuivre()), Vector3(-0.1, r - 0.01, 0.0), Vector3(-0.055, r - 0.01, 0.01))
	Solides.entre(Solides.boite(n, Vector3(0.022, 0.022, 1.0), Solides.cuivre()), Vector3(r - 0.01, 0.1, 0.0), Vector3(r - 0.01, 0.06, 0.01))
	return null


func _trou_axe(_id: String, _piece: Dictionary, _n: Node3D, t: Node3D) -> Variant:
	# Un manchon : c'est là que l'effort sort de la machine.
	Solides.couronne(t, Solides.cercle(0.03, 24), 0.012, 0.0, 0.08, Solides.cuivre())
	for i in 4:
		var b := Basis(Vector3.BACK, i * TAU / 4.0)
		Solides.boite(t, Vector3(0.014, 0.012, 0.02), Solides.cuivre(), b * Vector3(0.034, 0.0, 0.07), b)
	return null


func _treuil(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	Solides.rondin(t, r, 0.1, Solides.bois(), Vector3.ZERO, ROTATION_AVANT)
	for z: float in [-0.055, 0.055]:
		Solides.rondin(t, r + 0.02, 0.008, Solides.fonte(), Vector3(0.0, 0.0, z), ROTATION_AVANT)
	Solides.boite(t, Vector3(0.014, 0.01, 0.002), Solides.rouge(), Vector3(r + 0.008, 0.0, 0.06))
	if mecanisme.cordes.has(id):
		# Dehors : la corde enroulée. Ce qui pend ou qui tire est dans vue/cordes.gd.
		for i in 7:
			Solides.rondin(t, r + 0.005, 0.011, Solides.chanvre(), Vector3(0.0, 0.0, -0.036 + 0.012 * i), ROTATION_AVANT)
		return null
	var corde := Solides.boite(n, Vector3(0.008, 0.008, 1.0), Solides.chanvre())
	var large := MondeBleu.largeur_poids_m(piece.poids_kg)
	var poids := Solides.boite(n, Vector3(large, MondeBleu.POIDS_APLATI * large, large), Solides.fonte())
	Solides.boite(n, Vector3(0.66, 0.02, 0.4), Solides.papier(), Vector3(0.03, -MondeBleu.POIDS_SOUS_TAMBOUR_M - 0.01, 0.0))
	return func() -> void:
		var monte := mecanisme.hauteur_poids_m(id)
		var x := (-1.0 if mecanisme.treuils[id].corde_m < 0.0 else 1.0) * r
		poids.position = Vector3(x, -MondeBleu.POIDS_SOUS_TAMBOUR_M + monte + 0.5 * MondeBleu.POIDS_APLATI * large, 0.0)
		Solides.entre(corde, Vector3(x, 0.0, 0.0), poids.position)


func _marteau(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	Solides.rondin(t, 0.03, 0.04, Solides.fonte(), Vector3.ZERO, ROTATION_AVANT)
	for i in 2:
		var b := Basis(Vector3.BACK, i * PI)
		Solides.boite(t, Vector3(0.07, 0.018, 0.034), Solides.fonte(), b * Vector3(0.06, 0.0, 0.0), b)
	var x := MondeBleu.MARTEAU_X_M
	var bas := MondeBleu.MARTEAU_BAS_M
	var large := MondeBleu.largeur_marteau_m(piece.masse_kg)
	var couche := Node3D.new()
	couche.rotation.z = 0.5 * PI * piece.vise
	n.add_child(couche)
	n = couche
	var coulisse := Node3D.new()
	n.add_child(coulisse)
	if piece.vise != 0.0:
		for i in 7:
			Solides.couronne(n, Solides.cercle(0.03, 20), 0.02, -0.004, 0.004, Solides.laiton()).transform = Transform3D(Basis(Vector3.RIGHT, 0.5 * PI), Vector3(x, lerpf(-0.17, bas + 0.1, i / 6.0), 0.0))
	Solides.boite(coulisse, Vector3(0.022, 0.14 - bas, 0.022), Solides.bois(), Vector3(x, 0.5 * (0.14 + bas), 0.0))
	Solides.boite(coulisse, Vector3(0.06, 0.014, 0.034), Solides.fonte(), Vector3(x - 0.03, -0.5 * Recepteurs.MARTEAU_HAUT_M, 0.0))
	Solides.boite(coulisse, Vector3(large, 0.06, large), Solides.acier(), Vector3(x, bas + 0.03, 0.0))
	for y: float in [0.11, -0.16]:
		for z: float in [-0.018, 0.018]:
			Solides.boite(n, Vector3(0.05, 0.016, 0.01), Solides.fonte(), Vector3(x, y, z))
	if carter:
		return func() -> void: coulisse.position.y = mecanisme.marteaux[id].hauteur_m
	# L'enclume, et la pierre d'essai dessus.
	Solides.boite(n, Vector3(0.14, 0.03, 0.09), Solides.fonte(), Vector3(x, bas - 0.015, 0.0))
	Solides.boite(n, Vector3(0.07, 0.03, 0.06), Solides.fonte(), Vector3(x, bas - 0.045, 0.0))
	var moities: Array[MeshInstance3D] = []
	for cote: float in [-1.0, 1.0]:
		moities.append(Solides.boite(n, Vector3(0.12, 0.1, 0.18), Solides.pierre(), Vector3(x + 0.06 * cote, bas - 0.05, 0.0)))
	return func() -> void:
		var etat: Dictionary = mecanisme.marteaux[id]
		coulisse.position.y = etat.hauteur_m
		# Ses deux moitiés s'écartent à mesure que la fente s'ouvre.
		var ecart: float = 0.061 + 0.012 * etat.essai_j / Foreuse.ESSAI_J
		moities[0].position.x = x - ecart
		moities[1].position.x = x + ecart


func _bobine(t: Node3D, tours: float, z0: float, z1: float) -> void:
	var r: float = MondeBleu.LAMPE_BOBINE_M + tours * MondeBleu.LAMPE_M_PAR_TOUR
	Solides.rondin(t, r, z1 - z0, Solides.cuivre(), Vector3(0.0, 0.0, 0.5 * (z0 + z1)), ROTATION_AVANT)
	for z: float in [z0, z1]:
		Solides.rondin(t, r + 0.004, 0.005, Solides.fonte(), Vector3(0.0, 0.0, z), ROTATION_AVANT)
	Solides.boite(t, Vector3(0.6 * r, 0.006, 0.002), Solides.rouge(), Vector3(0.5 * r, 0.0, z1 + 0.003))


func _lampe(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	_bobine(t, piece.tours, -0.025, 0.025)
	for x: float in [-0.006, 0.006]:
		Solides.entre(Solides.boite(n, Vector3(0.003, 0.003, 1.0), Solides.cuivre()), Vector3(x, -0.03, 0.0), Vector3(x, -0.28, 0.0))
	return _bulbe(n, Vector3(0.0, -0.33, 0.0), 1.0, func() -> Dictionary: return mecanisme.lampes[id])


## L'éclat suit la température du filament : presque rien sous 1000 K, puis très vite.
func _bulbe(n: Node3D, ou: Vector3, culot: float, etat: Callable) -> Callable:
	Solides.boule(n, 0.035, Solides.verre(), ou)
	Solides.rondin(n, 0.014, 0.024, Solides.laiton(), ou + Vector3(0.0, 0.044 * culot, 0.0))
	var chaud := StandardMaterial3D.new()
	chaud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var fil := Solides.boite(n, Vector3(0.02, 0.004, 0.004), chaud, ou)
	var halo := Solides.boule(n, 0.034, Solides.neuve(Color(1.0, 0.8, 0.5, 0.0), true), ou)
	var lumiere := OmniLight3D.new()
	lumiere.position = ou
	lumiere.omni_range = 9.0 if carter else 3.0
	n.add_child(lumiere)
	return func() -> void:
		var e: Dictionary = etat.call()
		var eclat := clampf(pow(e.temperature_k / 2700.0, 5.0), 0.0, 1.6)
		var teinte := Color(1.0, 0.35, 0.1).lerp(Color(1.0, 0.95, 0.75), clampf((e.temperature_k - 1000.0) / 1900.0, 0.0, 1.0))
		chaud.albedo_color = Color(0.1, 0.1, 0.1).lerp(teinte, minf(1.0, 3.0 * eclat))
		fil.visible = not e.grillee
		(halo.material_override as StandardMaterial3D).albedo_color = Color(teinte, minf(0.95, eclat))
		lumiere.visible = e.temperature_k > LUMIERE_K and not e.grillee and fantome.a == 0.0
		lumiere.light_color = teinte
		lumiere.light_energy = eclat


func _dynamo(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	_bobine(t, piece.tours, -0.035, 0.035)
	# Deux aimants autour, le rouge et le gris, et leur socle.
	for i in 2:
		for k in 7:
			var b := Basis(Vector3.BACK, (0.75 + 0.5 * k / 6.0 + i) * PI)
			Solides.boite(n, Vector3(0.014, 0.02, 0.09), Solides.rouge() if i else Solides.acier(), b * Vector3(0.072, 0.0, 0.0), b)
	Solides.boite(n, Vector3(0.13, 0.016, 0.1), Solides.bois(), Vector3(0.0, -0.085, 0.0))
	Solides.entre(Solides.boite(n, Vector3(0.006, 0.006, 1.0), Solides.fil()), Vector3(0.05, -0.05, 0.0), Vector3(0.065, -0.065, 0.0))
	var _rien := id
	return null


func _ampoule(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	Solides.boite(n, Vector3(0.05, 0.012, 0.05), Solides.bois(), Vector3(0.0, -0.062, 0.0))
	return _bulbe(n, Vector3.ZERO, -1.0, func() -> Dictionary: return mecanisme.ampoules[id])


## Le trou de la prise regarde devant. Dehors, la réglette d'essai n'existe pas.
func _trou_fil(_id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	Solides.boite(n, Vector3(0.07, 0.07, 0.03), Solides.bois())
	Solides.rondin(n, 0.02, 0.014, Solides.laiton(), Vector3(0.0, 0.0, 0.016), ROTATION_AVANT)
	Solides.rondin(n, 0.01, 0.002, Solides.noir(), Vector3(0.0, 0.0, 0.0235), ROTATION_AVANT)
	Solides.rondin(n, 0.004, 0.02, Solides.fil(), Vector3(0.0, -0.042, 0.0))
	if not carter:
		var haut: float = MondeBleu.ESSAI_BAS_M + Pieces.REGLAGES.trou_fil.essai_v[2] * MondeBleu.ESSAI_M_PAR_V
		Solides.boite(n, Vector3(0.004, haut - 0.035, 0.004), Solides.fonte(), Vector3(0.0, 0.5 * (haut + 0.035), 0.0))
		Solides.boite(n, Vector3(0.034, 0.008, 0.014), Solides.rouge(), Vector3(0.0, MondeBleu.ESSAI_BAS_M + piece.essai_v * MondeBleu.ESSAI_M_PAR_V, 0.0))
	return null


func _aiguille(_id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	Solides.rondin(n, r, 0.006, Solides.papier(), Vector3(0.0, 0.0, 0.063), ROTATION_AVANT)
	Solides.couronne(n, Solides.cercle(r + 0.006, 64), r - 0.003, 0.058, 0.074, Solides.laiton())
	for i in 60:
		var b := Basis(Vector3.BACK, i * TAU / 60.0)
		var long := 0.014 if i % 5 == 0 else 0.007
		Solides.boite(n, Vector3(long, 0.004 if i % 5 == 0 else 0.0015, 0.001), Solides.noir(), b * Vector3(r - 0.006 - 0.5 * long, 0.0, 0.0667), b)
	# L'aiguille tourne avec son axe, rien d'autre ne la pousse.
	Solides.boite(t, Vector3(0.005, r, 0.003), Solides.rouge(), Vector3(0.0, 0.5 * r - 0.016, 0.07))
	Solides.rondin(t, 0.008, 0.01, Solides.laiton(), Vector3(0.0, 0.0, 0.071), ROTATION_AVANT)
	return null


## La spirale est tenue au bâti par son bout de dehors. Remontée, elle fait plus de tours.
func _ressort(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	var spire := MeshInstance3D.new()
	spire.material_override = Solides.lame()
	n.add_child(spire)
	Solides.boite(n, Vector3(0.02, 0.03, 0.03), Solides.fonte(), Vector3(0.0, -r - 0.012, 0.045))
	var bout := Mouvement.RESSORT_TOURS * MondeBleu.CLE_M_PAR_TOUR
	var y := MondeBleu.cle_y_m(piece)
	Solides.boite(n, Vector3(2.0 * bout, 0.004, 0.004), Solides.fonte(), Vector3(0.0, y, 0.05))
	var cle := Solides.boite(n, Vector3(0.006, 0.018, 0.012), Solides.rouge())
	var vu := [INF]
	return func() -> void:
		var tordu: float = mecanisme.ressorts[id].tordu_rad
		cle.position = Vector3(clampf(tordu / TAU * MondeBleu.CLE_M_PAR_TOUR, -bout, bout), y, 0.05)
		if absf(tordu - vu[0]) < 0.03:
			return
		vu[0] = tordu
		var points := PackedVector2Array()
		for i in 201:
			points.append(Vector2.from_angle(-0.5 * PI + i / 200.0 * (RESSORT_REPOS_TOURS * TAU + tordu)) * lerpf(r, 0.012, i / 200.0))
		spire.mesh = Solides.bande(points, 0.032, 0.058)


func _cliquet(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r := Pieces.rayon_m(piece)
	var sens: float = piece.sens
	var pas := TAU / Mouvement.CLIQUET_DENTS
	var contour := PackedVector2Array()
	for i in Mouvement.CLIQUET_DENTS:
		contour.append(Vector2.from_angle(-sens * i * pas) * (r - 0.009))
		contour.append(Vector2.from_angle(-sens * (i + 1) * pas) * r)
	if sens > 0.0:
		contour.reverse()
	var roue := Solides.couronne(t, contour, 0.005, 0.043, 0.055, Solides.acier())
	var pied := Vector3(0.03 * sens, MondeBleu.CLIQUET_HAUT_M, 0.05)
	Solides.rondin(n, 0.007, 0.03, Solides.fonte(), pied, ROTATION_AVANT)
	var doigt := Solides.boite(n, Vector3(0.012, 0.008, 1.0), Solides.rouge())
	return func() -> void:
		# Une dent passe sous le doigt quand la roue avance ; il monte dessus, puis retombe derrière et la retient.
		var jeu: float = mecanisme.cliquets[id].jeu_rad
		roue.rotation.z = 0.5 * PI + sens * jeu - _angle(id)
		Solides.entre(doigt, pied, Vector3(0.0, r - 0.007 + 0.009 * jeu / pas, 0.05))


## La roue d'échappement, et au-dessus l'ancre qui bascule avec le balancier : ses deux becs arrêtent une dent chacun leur tour.
func _balancier(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r := Mouvement.ECHAPPEMENT_M
	var contour := PackedVector2Array()
	for i in Mouvement.ECHAPPEMENT_DENTS:
		contour.append(Vector2.from_angle(i * TAU / Mouvement.ECHAPPEMENT_DENTS) * r)
		contour.append(Vector2.from_angle(i * TAU / Mouvement.ECHAPPEMENT_DENTS + Mouvement.CRAN_RAD) * (r - 0.011))
	var roue := Solides.couronne(t, contour, r - 0.018, 0.035, 0.041, Solides.laiton())
	for i in 4:
		var b := Basis(Vector3.BACK, i * TAU / 4.0)
		Solides.boite(t, Vector3(r - 0.016, 0.005, 0.005), Solides.laiton(), b * Vector3(0.5 * (r - 0.016), 0.0, 0.038), b)
	var pivot := Vector3(MondeBleu.PENDULE.x, MondeBleu.PENDULE.y, 0.0)
	var pendule := Node3D.new()
	pendule.position = pivot
	n.add_child(pendule)
	Solides.rondin(n, 0.007, 0.06, Solides.acier(), pivot + Vector3(0.0, 0.0, 0.035), ROTATION_AVANT)
	Solides.boite(pendule, Vector3(0.007, piece.longueur_m, 0.004), Solides.acier(), Vector3(0.0, -0.5 * piece.longueur_m, 0.056))
	Solides.rondin(pendule, 0.032, 0.014, Solides.laiton(), Vector3(0.0, -piece.longueur_m, 0.056), ROTATION_AVANT)
	var ancre := MeshInstance3D.new()
	ancre.material_override = Solides.acier()
	pendule.add_child(ancre)
	var vu := [0.0]
	return func() -> void:
		var etat: Dictionary = mecanisme.balanciers[id]
		pendule.rotation.z = etat.angle_rad
		roue.rotation.z = (0.25 if etat.vers > 0.0 else 0.75) * PI + etat.sens * (etat.avance_rad - Mouvement.CHUTE_RAD) - _angle(id)
		if vu[0] == etat.sens:
			return
		vu[0] = etat.sens
		# Chaque bec est un arc centré sur le pivot : la dent posée n'y pousse rien. Son bout est en pente : là, elle pousse.
		var formes: Array[PackedVector2Array] = []
		for cote: float in [-1.0, 1.0]:
			var loin: float = r - cote * etat.sens * Mouvement.GLISSE_RAD * r
			var bas: float = (cote * 0.25 - 0.5) * PI
			var dos := bas + cote * 0.3
			var bec := PackedVector2Array()
			for p: Vector2 in [Vector2(r, bas + cote * Mouvement.LEVEE_RAD), Vector2(loin, bas - cote * Mouvement.LEVEE_RAD), Vector2(loin, bas + cote * 0.15),
					Vector2(loin, dos), Vector2(r, dos), Vector2(r, bas + cote * 0.15)]:
				bec.append(Vector2.from_angle(p.y) * p.x)
			formes.append(bec)
			var coude := Vector2.from_angle(dos + cote * 0.2) * 0.5 * r
			var bout := Vector2.from_angle(dos) * 0.5 * (r + loin)
			formes.append(Solides.barreau(Vector2.ZERO, coude, 0.003))
			formes.append(Solides.barreau(coude, bout, 0.003))
		ancre.mesh = Solides.plaques(formes, 0.034, 0.043)


## Deux boules au bout de deux bras. Quand elles s'écartent, le manchon monte et tire le levier.
func _regulateur(id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	# Un renvoi d'angle au pied : l'axe de la feuille fait tourner l'arbre debout.
	Solides.rondin(t, 0.03, 0.014, Solides.laiton(), Vector3(0.0, 0.0, 0.02), ROTATION_AVANT, 0.018)
	Solides.boite(t, Vector3(0.012, 0.006, 0.002), Solides.rouge(), Vector3(0.02, 0.0, 0.028))
	var arbre := Node3D.new()
	arbre.position = Vector3(0.0, 0.0, 0.055)
	n.add_child(arbre)
	Solides.rondin(arbre, 0.024, 0.012, Solides.laiton(), Vector3(0.0, 0.028, 0.0))
	Solides.rondin(arbre, 0.006, 0.23, Solides.acier(), Vector3(0.0, 0.14, 0.0))
	var demi: float = MondeBleu.CONTREPOIDS_BASE_M + piece.contrepoids_kg * MondeBleu.CONTREPOIDS_M_PAR_KG
	var manchon := Solides.rondin(arbre, demi, 0.022, Solides.fonte())
	var bras: Array[MeshInstance3D] = []
	var boules: Array[MeshInstance3D] = []
	for i in 2:
		boules.append(Solides.boule(arbre, 0.018, Solides.laiton()))
		for k in 2:
			bras.append(Solides.boite(arbre, Vector3(0.006, 0.006, 1.0), Solides.acier()))
	var tringle := Solides.boite(n, Vector3(0.007, 0.007, 1.0), Solides.fonte())
	return func() -> void:
		var cos_bras: float = mecanisme.regulateurs[id].cos
		var haut := Vector3(0.0, 0.25, 0.0)
		var bas := haut - Vector3(0.0, 2.0 * Mouvement.BRAS_M * cos_bras, 0.0)
		arbre.rotation.y = _angle(id)
		manchon.position = bas + Vector3(0.0, 0.011, 0.0)
		for i in 2:
			boules[i].position = haut + Vector3((2.0 * i - 1.0) * sqrt(maxf(0.0, 1.0 - cos_bras * cos_bras)), -cos_bras, 0.0) * Mouvement.BRAS_M
			Solides.entre(bras[2 * i], haut, boules[i].position)
			Solides.entre(bras[2 * i + 1], boules[i].position, bas + Vector3(0.0, 0.02, 0.0))
		Solides.entre(tringle, Vector3(demi, bas.y + 0.011, 0.055), Vector3(0.075, 0.065, 0.0))


func _sirene(_id: String, piece: Dictionary, n: Node3D, t: Node3D) -> Variant:
	var r: float = MondeBleu.SIRENE_BASE_M + piece.trous * MondeBleu.SIRENE_M_PAR_TROU
	Solides.rondin(t, r, 0.006, Solides.cuivre(), Vector3(0.0, 0.0, 0.05), ROTATION_AVANT)
	for i in int(piece.trous):
		var a: float = i * TAU / piece.trous
		Solides.rondin(t, 0.0042, 0.0075, Solides.noir(), Vector3(cos(a), sin(a), 0.0) * (r - 0.011) + Vector3(0.0, 0.0, 0.05), ROTATION_AVANT)
	var buse := Vector3(-0.1, 0.065, 0.0)
	var vise := buse.normalized() * (r - 0.011) + Vector3(0.0, 0.0, 0.04)
	Solides.entre(Solides.boite(n, Vector3(0.014, 0.014, 1.0), Solides.cuivre()), buse, vise)
	return null


# --- Feu, eau et vapeur ---

func _foyer(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var f := Pieces.FOYER_M
	var p := Pieces.FOYER_PROFOND_M
	var e := 0.012
	# Une caisse de fonte ouverte devant, pour voir le feu.
	Solides.boite(n, Vector3(f.x, e, p), Solides.fonte(), Vector3(0.0, -0.5 * f.y + 0.5 * e, 0.0))
	Solides.boite(n, Vector3(f.x, e, p), Solides.fonte(), Vector3(0.0, 0.5 * f.y - 0.5 * e, 0.0))
	Solides.boite(n, Vector3(f.x, f.y, e), Solides.fonte(), Vector3(0.0, 0.0, -0.5 * p + 0.5 * e))
	for x: float in [-1.0, 1.0]:
		Solides.boite(n, Vector3(e, f.y, p), Solides.fonte(), Vector3(x * (0.5 * f.x - 0.5 * e), 0.0, 0.0))
	var tas: Array[MeshInstance3D] = []
	for i in 14:
		tas.append(Solides.boite(n, Vector3.ONE * 0.03, Solides.noir(), Vector3(-0.12 + 0.04 * (i % 7), -0.5 * f.y + 0.027, 0.11 - 0.07 * (i / 7)), Basis(Vector3(1.0, 0.7, 0.3).normalized(), i * 1.7)))
	var flammes: Array[MeshInstance3D] = []
	var chaud := Solides.neuve(Color(1.0, 0.6, 0.15, 0.85), true)
	for i in 7:
		flammes.append(Solides.rondin(n, 0.02, 1.0, chaud, Vector3.ZERO, Basis(), 0.001))
	var lueur := OmniLight3D.new()
	lueur.position = Vector3(0.0, 0.0, 0.1)
	lueur.light_color = Color(1.0, 0.5, 0.15)
	lueur.omni_range = 0.7
	n.add_child(lueur)
	return func() -> void:
		var etat: Dictionary = mecanisme.foyers[id]
		# La hauteur des flammes suit la puissance, le tas la quantité de charbon.
		var part := clampf(sqrt(maxf(0.0, etat.puissance_w / (3000.0 * Moteur.FEU_MAX))), 0.0, 1.0)
		var charbon: float = 1.0 if etat.alimente else etat.charbon_kg / Mecanisme.CHARBON_KG
		for i in tas.size():
			tas[i].visible = charbon > float(i % 7) / 7.0
		for i in flammes.size():
			var haut := (f.y - 0.05) * part * randf_range(0.75, 1.0)
			flammes[i].visible = haut > 0.004
			flammes[i].transform = Transform3D(Basis().scaled(Vector3(0.02, maxf(0.001, haut), 0.02)), Vector3(-0.12 + 0.04 * i, -0.5 * f.y + 0.035 + 0.5 * haut, 0.1 - 0.04 * (i % 3)))
		lueur.visible = part > 0.05 and fantome.a == 0.0
		lueur.light_energy = 1.2 * part * randf_range(0.9, 1.0)


func _niveau_part(chambre: RefCounted) -> float:
	return clampf(chambre.eau_kg / 1000.0 / chambre.volume_m3, 0.0, 1.0)


## La hauteur d'eau d'un cylindre couché, en parts de son rayon, qui donne le bon volume.
static func _hauteur_eau(part: float) -> float:
	var bas := 0.0
	var haut := 2.0
	for i in 16:
		var h := 0.5 * (bas + haut)
		var demi := acos(1.0 - h)
		if (demi - sin(demi) * cos(demi)) / PI < part:
			bas = h
		else:
			haut = h
	return bas


## L'eau couchée dans un cylindre le long de x. Refaite quand son niveau change.
func _eau(n: Node3D, r: float, long: float, part: Callable) -> Callable:
	var eau := MeshInstance3D.new()
	eau.material_override = Solides.eau()
	eau.basis = Basis(Vector3.UP, 0.5 * PI)
	eau.position.x = -0.5 * long
	n.add_child(eau)
	var vu := [-1.0]
	return func() -> void:
		var h := _hauteur_eau(part.call())
		if absf(h - vu[0]) < 0.01:
			return
		vu[0] = h
		eau.visible = h > 0.02
		var coupe := PackedVector2Array()
		var demi := acos(clampf(1.0 - h, -1.0, 1.0))
		for i in 25:
			coupe.append(Vector2.from_angle(-0.5 * PI + lerpf(-demi, demi, i / 24.0)) * r)
		if eau.visible:
			eau.mesh = Solides.plaques([coupe], 0.0, long)


func _manometre(n: Node3D, ou: Vector3, plein_pa: float, tient: Callable, lu: Callable) -> Callable:
	Solides.rondin(n, 0.006, JAUGE_M, Solides.cuivre(), ou - Vector3(0.0, JAUGE_M, 0.0))
	Solides.rondin(n, JAUGE_M, 0.016, Solides.papier(), ou, ROTATION_AVANT)
	Solides.couronne(n, Solides.cercle(JAUGE_M + 0.004, 40), JAUGE_M - 0.003, ou.z - 0.01, ou.z + 0.012, Solides.laiton()).position = Vector3(ou.x, ou.y, 0.0)
	var limite: float = tient.call()
	for i in 13:
		var a := lerpf(1.25 * PI, -0.25 * PI, i / 12.0)
		# Le secteur rouge commence là où la paroi cède.
		Solides.boite(n, Vector3(0.01, 0.004, 0.001), Solides.rouge() if i / 12.0 * plein_pa > limite else Solides.noir(),
				ou + Vector3(cos(a), sin(a), 0.0) * 0.034 + Vector3(0.0, 0.0, 0.009), Basis(Vector3.BACK, a))
	var aiguille := Node3D.new()
	aiguille.position = ou + Vector3(0.0, 0.0, 0.0105)
	n.add_child(aiguille)
	Solides.boite(aiguille, Vector3(0.036, 0.004, 0.002), Solides.rouge(), Vector3(0.014, 0.0, 0.0))
	return func() -> void: aiguille.rotation.z = lerpf(1.25 * PI, -0.25 * PI, clampf(lu.call() / plein_pa, 0.0, 1.0))


func _chaudiere(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var r: float = piece.rayon_m
	var long := Pieces.longueur_chaudiere_m(piece)
	var couche := Basis(Vector3.BACK, 0.5 * PI)
	# Une virole de verre cerclée de cuivre : on voit l'eau et la vapeur.
	Solides.rondin(n, r, long, _corps_creux(), Vector3.ZERO, couche)
	for x: float in [-0.5, -0.17, 0.17, 0.5]:
		var bout := absf(x) == 0.5
		var c := Solides.couronne(n, Solides.cercle(r + 0.004, 48), 0.005 if bout else r - 0.002, -0.007, 0.007, Solides.cuivre())
		c.transform = Transform3D(Basis(Vector3.UP, 0.5 * PI), Vector3(x * long, 0.0, 0.0))
	var vapeur := Solides.rondin(n, 0.97 * r, 0.98 * long, Solides.neuve(Color(1.0, 1.0, 1.0, 0.0)), Vector3.ZERO, couche)
	var eau := _eau(n, 0.96 * r, 0.98 * long, func() -> float: return _niveau_part(mecanisme.chaudieres[id].chambre))
	var jauge := _manometre(n, Vector3(-0.5 * long + 0.05, r + 0.02 + JAUGE_M, 0.0), JAUGE_MAX_PA,
			func() -> float: return mecanisme.tenue_chaudiere_pa(id), func() -> float: return mecanisme.chaudieres[id].chambre.pression_pa() - ATM_PA)
	var fente := Solides.boite(n, Vector3(0.12, 0.05, 0.05), Solides.noir(), Vector3(0.0, r, 0.0), Basis(Vector3.BACK, 0.3))
	return func() -> void:
		var c: Dictionary = mecanisme.chaudieres[id]
		_blanchir(vapeur, c.chambre.pression_pa() - ATM_PA)
		fente.visible = c.eclatee
		eau.call()
		jauge.call()


## La vapeur blanchit avec sa pression.
func _blanchir(m: MeshInstance3D, surpression_pa: float) -> void:
	var matiere := m.material_override as StandardMaterial3D
	if fantome.a == 0.0:
		matiere.albedo_color.a = 0.6 * sqrt(clampf(surpression_pa / PRESSION_PLEINE_PA, 0.0, 1.0))


## Une paroi faite par le joueur : sa vraie forme, gonflée là où elle est trop fine, et orange là où elle va céder.
func _forgee(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var long := Pieces.longueur_chaudiere_m(piece)
	var peau := MeshInstance3D.new()
	peau.material_override = Solides.cuivre_peint()
	n.add_child(peau)
	for x: float in [-0.5, 0.5]:
		var c := Solides.couronne(n, Solides.cercle(piece.rayon_m + 0.005, 48), 0.005, -0.005, 0.005, Solides.cuivre())
		c.transform = Transform3D(Basis(Vector3.UP, 0.5 * PI), Vector3(x * long, 0.0, 0.0))
	var eau := _eau(n, 0.95 * piece.rayon_m, 0.98 * long, func() -> float: return _niveau_part(mecanisme.chaudieres[id].chambre))
	var jauge := _manometre(n, Vector3(-0.5 * long + 0.03, piece.rayon_m + 0.035 + JAUGE_M, 0.0), JAUGE_FORGEE_PA,
			func() -> float: return INF, func() -> float: return mecanisme.chaudieres[id].chambre.pression_pa() - ATM_PA)
	var vu := [-1]
	return func() -> void:
		eau.call()
		jauge.call()
		var moment := Time.get_ticks_msec() / 200
		if moment != vu[0]:
			vu[0] = moment
			peau.mesh = _peau(mecanisme.chaudieres[id], long)


func _peau(etat: Dictionary, long: float) -> ArrayMesh:
	var paroi: Mecanisme.Paroi = etat.paroi
	var nt: int = Mecanisme.Paroi.NT
	var nl: int = Mecanisme.Paroi.NL
	var surpression: float = etat.chambre.pression_pa() - ATM_PA
	# Le point le plus faible est tourné vers le haut, un peu vers nous.
	var coupe: int = paroi.fente.x if paroi.eclatee else paroi.faible % nt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(-1, nl + 1):
		for i in nt + 1:
			var k := clampi(j, 0, nl - 1) * nt + i % nt
			var r: float = paroi.piece.rayon_m if j < 0 or j == nl else paroi.rayon_en(k)
			var a := 0.5 * PI - 0.5 + (i - coupe) * TAU / nt
			var effort: float = paroi.effort_en(k, surpression, etat.chambre.temperature_metal_k) if not paroi.eclatee else 0.0
			st.set_color(Solides.CUIVRE.lerp(Color(1.0, 0.45, 0.05), smoothstep(0.7, 1.0, effort)))
			st.add_vertex(Vector3(clampf(((j + 0.5) / nl - 0.5) * long, -0.5 * long, 0.5 * long), r * sin(a), r * cos(a)))
	for j in nl + 1:
		for i in nt:
			if paroi.eclatee and i == paroi.fente.x and j - 1 >= paroi.fente.y and j - 1 <= paroi.fente.z:
				continue
			var a := j * (nt + 1) + i
			for s: int in [a, a + 1, a + nt + 1, a + 1, a + nt + 2, a + nt + 1]:
				st.add_index(s)
	st.generate_normals()
	return st.commit()


func _vers(u: Vector2) -> Basis:
	return Basis(Vector3(u.x, u.y, 0.0), Vector3(-u.y, u.x, 0.0), Vector3.BACK)


func _cylindre(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	return _corps(id, piece, n, false)


func _pompe(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	return _corps(id, piece, n, true)


## Une chemise de verre, le piston et sa tige : pareil pour un cylindre et une pompe.
func _corps(id: String, piece: Dictionary, n: Node3D, pompe: bool) -> Callable:
	var u := Pieces.direction(plan, id)
	var c := Node3D.new()
	c.basis = _vers(u)
	n.add_child(c)
	var r: float = 0.5 * piece.diametre_m
	var bout: float = 1.1 * piece.course_m + MondeBleu.PISTON_M + 0.01
	var couche := Basis(Vector3.BACK, -0.5 * PI)
	var de_bout := Basis(Vector3.UP, 0.5 * PI)
	Solides.rondin(c, r + 0.006, bout, _corps_creux(), Vector3(0.5 * bout, 0.0, 0.0), couche)
	for x: float in [0.0, bout]:
		Solides.couronne(c, Solides.cercle(r + 0.014, 40), 0.01, -0.006, 0.006, Solides.fonte()).transform = Transform3D(de_bout, Vector3(x, 0.0, 0.0))
	for i in 4:
		var a := (i + 0.5) * TAU / 4.0
		Solides.rondin(c, 0.004, bout, Solides.acier(), Vector3(0.5 * bout, cos(a) * (r + 0.01), sin(a) * (r + 0.01)), couche)
	# Le côté où arrive la vapeur ou l'eau.
	var haut := Pieces.dessus(u).dot(Vector2(-u.y, u.x))
	for cote: float in [1.0, -1.0] if pompe else [1.0]:
		Solides.boite(c, Vector3(0.024, 0.03, 0.024), Solides.cuivre(), Vector3(0.012, haut * cote * (r + 0.014), 0.0))
	var dedans := Solides.rondin(c, 1.0, 1.0, Solides.eau() if pompe else Solides.neuve(Color(1.0, 1.0, 1.0, 0.0)))
	var mobile := Node3D.new()
	c.add_child(mobile)
	Solides.rondin(mobile, 0.985 * r, MondeBleu.PISTON_M, Solides.acier(), Vector3(0.5 * MondeBleu.PISTON_M, 0.0, 0.0), couche)
	Solides.rondin(mobile, 0.007, piece.course_m + Pieces.TIGE_M, Solides.acier(), Vector3(0.5 * (piece.course_m + Pieces.TIGE_M), 0.0, 0.0), couche)
	var crosse := Vector3(piece.course_m + Pieces.TIGE_M, 0.0, 0.0)
	Solides.boite(mobile, Vector3(0.032, 0.032, 0.024), Solides.fonte(), crosse)
	Solides.rondin(mobile, 0.007, 0.045, Solides.acier(), crosse + Vector3(0.0, 0.0, 0.02), ROTATION_AVANT)
	return func() -> void:
		var piston := MondeBleu.fond_au_piston_m(plan, mecanisme, id)
		mobile.position.x = piston
		var plein := piston
		if pompe:
			var etat: Dictionary = mecanisme.pompes[id]
			plein = minf(piston, etat.contenu_kg / 1000.0 / etat.aire_m2 + Moteur.VOLUME_MORT * piece.course_m)
		else:
			_blanchir(dedans, mecanisme.cylindres[id].chambre.pression_pa() - ATM_PA)
		dedans.transform = Transform3D(couche.scaled_local(Vector3(0.98 * r, maxf(0.001, plein), 0.98 * r)), Vector3(0.5 * plein, 0.0, 0.0))


func _tiroir(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var c := Node3D.new()
	c.basis = _vers(Pieces.direction(plan, id))
	n.add_child(c)
	var couche := Basis(Vector3.BACK, -0.5 * PI)
	Solides.rondin(c, 0.021, 0.255, _corps_creux(), Vector3(-0.0525, 0.0, 0.0), couche)
	for x: float in [-0.18, 0.075]:
		Solides.rondin(c, 0.025, 0.008, Solides.fonte(), Vector3(x, 0.0, 0.0), couche)
	Solides.rondin(c, 0.011, 0.045, Solides.cuivre(), Vector3(-0.065, -0.042 * Pieces.dessus(Vector2(c.basis.x.x, c.basis.x.y)).dot(Vector2(c.basis.y.x, c.basis.y.y)), 0.0))
	var mobile := Node3D.new()
	c.add_child(mobile)
	for x: float in [0.0, -0.13]:
		Solides.rondin(mobile, 0.0195, 2.0 * Moteur.EXCENTRIQUE_M * 0.5 + 0.012, Solides.cuivre(), Vector3(x, 0.0, 0.0), couche)
	Solides.rondin(mobile, 0.005, 0.43, Solides.acier(), Vector3(0.085, 0.0, 0.0), couche)
	Solides.rondin(mobile, 0.006, 0.045, Solides.acier(), Vector3(0.3, 0.0, 0.02), ROTATION_AVANT)
	return func() -> void: mobile.position.x = -mecanisme.tiroir_m(id)


func _soupape(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var haut: float = MondeBleu.SOUPAPE_BASE_M + piece.pression_pa * MondeBleu.SOUPAPE_M_PA
	Solides.rondin(n, 0.013, 0.014, Solides.cuivre(), Vector3(0.0, 0.007, 0.0))
	for z: float in [-0.016, 0.016]:
		Solides.boite(n, Vector3(0.004, haut, 0.004), Solides.laiton(), Vector3(0.0, 0.5 * haut, z))
	Solides.rondin(n, 0.018, 0.006, Solides.laiton(), Vector3(0.0, haut, 0.0))
	Solides.rondin(n, 0.006, 0.02, Solides.rouge(), Vector3(0.0, haut + 0.012, 0.0))
	var clapet := Solides.rondin(n, 0.018, 0.005, Solides.laiton())
	var spires: Array[MeshInstance3D] = []
	for i in 5:
		spires.append(Solides.couronne(n, Solides.cercle(0.011, 20), 0.008, -0.0015, 0.0015, Solides.acier()))
		spires[i].basis = ROTATION_AVANT
	return func() -> void:
		var levee := mecanisme.gaz.aire_m2[mecanisme.soupapes[id].passage] / Mecanisme.SOUPAPE_M2 * 0.008
		clapet.position.y = 0.017 + levee
		for i in 5:
			spires[i].position.y = lerpf(0.022 + levee, haut - 0.004, i / 4.0)


func _robinet(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var couche := Basis(Vector3.BACK, 0.5 * PI)
	Solides.rondin(n, 0.013, 0.08, Solides.laiton(), Vector3.ZERO, couche)
	for x: float in [-0.036, 0.036]:
		Solides.rondin(n, 0.018, 0.008, Solides.laiton(), Vector3(x, 0.0, 0.0), couche)
	Solides.boule(n, 0.02, Solides.laiton())
	Solides.rondin(n, 0.006, 0.03, Solides.acier(), Vector3(0.0, 0.0, 0.025), ROTATION_AVANT)
	# Le levier est dans le sens du tuyau quand il est ouvert, en travers quand il est fermé.
	var levier := Node3D.new()
	n.add_child(levier)
	Solides.boite(levier, Vector3(MondeBleu.LEVIER_M, 0.012, 0.006), Solides.rouge(), Vector3(0.5 * MondeBleu.LEVIER_M, 0.0, 0.04))
	var tringle := Solides.boite(n, Vector3(0.006, 0.006, 1.0), Solides.fonte())
	return func() -> void:
		levier.rotation.z = (1.0 - mecanisme.leviers[id].valeur) * 0.5 * PI
		var bout := Vector2.from_angle(levier.rotation.z) * MondeBleu.LEVIER_M
		tringle.visible = mecanisme._est_pris(id, "levier")
		if tringle.visible:
			Solides.entre(tringle, Vector3(bout.x, bout.y, 0.04), Vector3(0.0, 0.055, 0.0))


func _sifflet(_id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var bas := MondeBleu.SIFFLET_PIED_M
	Solides.rondin(n, 0.007, bas, Solides.laiton(), Vector3(0.0, 0.5 * bas, 0.0))
	Solides.rondin(n, 0.018, 0.006, Solides.laiton(), Vector3(0.0, bas - 0.01, 0.0))
	Solides.rondin(n, 0.016, piece.longueur_m, Solides.laiton(), Vector3(0.0, bas + 0.5 * piece.longueur_m, 0.0))
	Solides.boule(n, 0.016, Solides.laiton(), Vector3(0.0, bas + piece.longueur_m, 0.0))
	return null


func _puits(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var prof: float = piece.profondeur_m * MondeBleu.PUITS_ECHELLE
	Solides.couronne(n, Solides.cercle(0.064, 28), 0.05, -0.012, 0.012, Solides.pierre()).basis = ROTATION_AVANT
	Solides.rondin(n, 0.05, prof, Solides.verre(), Vector3(0.0, -0.5 * prof, 0.0))
	Solides.rondin(n, 0.052, 0.008, Solides.pierre(), Vector3(0.0, -prof, 0.0))
	Solides.rondin(n, 0.005, prof - 0.01, Solides.cuivre(), Vector3(0.0, -0.5 * prof, 0.0))
	var eau := Solides.rondin(n, 0.047, 1.0, Solides.eau())
	return func() -> void:
		# La nappe est au fond : 4 cm d'eau quand il est plein.
		var h: float = maxf(0.0005, 0.04 * mecanisme.puits[id].eau_kg / Mecanisme.PUITS_EAU_KG)
		eau.transform = Transform3D(Basis().scaled(Vector3(0.047, h, 0.047)), Vector3(0.0, -prof + 0.5 * h, 0.0))


# --- Électricité ---

func _pile(id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var bas := -Pieces.PILE_BAS_M
	var haut: float = bas + Pieces.hauteur_pile_m(piece)
	Solides.rondin(n, 0.038, 0.012, Solides.bois(), Vector3(0.0, bas + 0.004, 0.0))
	Solides.rondin(n, 0.034, 0.008, Solides.bois(), Vector3(0.0, haut, 0.0))
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		Solides.rondin(n, 0.003, haut - bas, Solides.verre(), Vector3(cos(a) * 0.032, 0.5 * (bas + haut), sin(a) * 0.032))
	var zinc := Solides.neuve(Color(0.7, 0.74, 0.8))
	for i in int(piece.etages):
		# Un disque de cuivre, un de zinc. Le zinc s'use.
		Solides.rondin(n, 0.027, 0.0032, Solides.cuivre() if i % 2 else zinc, Vector3(0.0, bas + 0.016 + 0.004 * i, 0.0))
	Solides.rondin(n, 0.004, 0.016, Solides.fil(), Vector3(0.0, haut + 0.01, 0.0))
	return func() -> void:
		var reste: float = mecanisme.piles[id].reste_c / Mecanisme.Electricite.PILE_CHARGE_C
		zinc.albedo_color = Color(0.25, 0.25, 0.27).lerp(Color(0.7, 0.74, 0.8), reste)


func _interrupteur(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	Solides.boite(n, Vector3(0.11, 0.05, 0.012), Solides.bois(), Vector3(0.0, 0.0, -0.014))
	for x: float in [-0.03, 0.03]:
		Solides.boite(n, Vector3(0.01, 0.016, 0.018), Solides.laiton(), Vector3(x, 0.0, 0.0))
		Solides.rondin(n, 0.005, 0.02, Solides.fil(), Vector3(x * 5.0 / 3.0, 0.0, 0.0), ROTATION_AVANT)
	var couteau := Node3D.new()
	couteau.position = Vector3(-0.03, 0.0, 0.004)
	n.add_child(couteau)
	Solides.boite(couteau, Vector3(0.064, 0.006, 0.006), Solides.cuivre(), Vector3(0.032, 0.0, 0.0))
	Solides.boule(couteau, 0.009, Solides.rouge(), Vector3(0.068, 0.0, 0.0))
	return func() -> void: couteau.rotation.z = 0.0 if mecanisme.leviers[id].ferme else 0.7


# --- Entrées et sorties ---

func _trou_charbon(_id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	# Une trémie.
	Solides.rondin(n, 0.02, 0.07, Solides.fonte(), Vector3(0.0, 0.03, 0.0), Basis(), 0.06)
	for i in 9:
		Solides.boite(n, Vector3.ONE * 0.026, Solides.noir(), Vector3(0.03 * cos(i * 2.4), 0.064 + 0.004 * (i % 3), 0.03 * sin(i * 2.4)), Basis(Vector3(1.0, 0.7, 0.3).normalized(), i * 1.7))
	return null


func _trou_eau(_id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	Solides.rondin(n, 0.05, 0.05, Solides.bois(), Vector3(0.0, 0.025, 0.0))
	Solides.rondin(n, 0.046, 0.004, Solides.eau(), Vector3(0.0, 0.052, 0.0))
	return null


func _trou_fumee(_id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	Solides.couronne(n, Solides.cercle(0.028, 24), 0.022, 0.0, 0.16, Solides.fonte()).basis = Basis(Vector3.RIGHT, -0.5 * PI)
	Solides.couronne(n, Solides.cercle(0.036, 24), 0.022, 0.15, 0.17, Solides.fonte()).basis = Basis(Vector3.RIGHT, -0.5 * PI)
	return null


func _trou_chute(_id: String, piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	# La colonne d'eau au-dessus : sa hauteur fait la vitesse du jet.
	var haut: float = 0.04 + piece.hauteur_m * MondeBleu.CHUTE_ECHELLE
	Solides.rondin(n, 0.022, haut, Solides.verre(), Vector3(0.0, 0.5 * haut, 0.0))
	Solides.rondin(n, 0.019, haut - 0.006, Solides.eau(), Vector3(0.0, 0.5 * haut - 0.004, 0.0))
	for y: float in [0.0, haut]:
		Solides.rondin(n, 0.026, 0.008, Solides.laiton(), Vector3(0.0, y, 0.0))
	return null


func _trou_levier(id: String, _piece: Dictionary, n: Node3D, _t: Node3D) -> Variant:
	var pied := Vector3(0.0, -Pieces.MANETTE_PIED_M, 0.0)
	Solides.boite(n, Vector3(0.06, 0.018, 0.05), Solides.fonte(), pied - Vector3(0.0, 0.008, 0.0))
	var levier := Node3D.new()
	levier.position = pied
	n.add_child(levier)
	Solides.boite(levier, Vector3(0.011, MondeBleu.MANETTE_M, 0.011), Solides.acier(), Vector3(0.0, 0.5 * MondeBleu.MANETTE_M, 0.0))
	Solides.boule(levier, 0.017, Solides.rouge(), Vector3(0.0, MondeBleu.MANETTE_M, 0.0))
	return func() -> void: levier.rotation.z = Pieces.manette_rad(mecanisme.manettes[id].position) - 0.5 * PI


# --- Liens ---

func _suivre_lien(id: String) -> void:
	var lien: Dictionary = plan.liens[id]
	var nature := plan.nature(lien.de, lien.port_de)
	var de := _z(lien.de) + float(MondeBleu.Z_ATTACHES.get(lien.port_de, 0.0))
	var vers := de
	var a := MondeBleu.bout_m(plan, mecanisme, lien.de, lien.port_de)
	var b := Vector2(lien.get("x", 0.0), lien.get("y", 0.0))
	if lien.vers != "":
		vers = _z(lien.vers) + float(MondeBleu.Z_ATTACHES.get(lien.port_vers, 0.0))
		b = MondeBleu.bout_m(plan, mecanisme, lien.vers, lien.port_vers)
	# Une bielle bouge à chaque image, le reste non.
	var bouge := nature in ["pousse", "tourne"]
	var cle := [nature] if bouge else [nature, a, b, de, vers, lien.get("aire_m2", 0.0)]
	if nature == "courroie":
		cle.append_array([plan.pieces[lien.de].rayon_m, plan.pieces[lien.vers].rayon_m])
	if not _liens.has(id) or _liens[id].cle != cle:
		if _liens.has(id):
			_liens[id].noeud.queue_free()
		var noeud := Node3D.new()
		add_child(noeud)
		_liens[id] = {"cle": cle, "noeud": noeud, "marque": null, "barre": null}
		if bouge:
			_liens[id].barre = Solides.boite(noeud, Vector3(0.02, 0.014, 1.0), Solides.acier())
		else:
			_batir_lien(noeud, nature, MondeBleu.en_profondeur(MondeBleu.coudes(a, b, nature), de, vers), lien)
		if fantome.a > 0.0:
			_peindre(noeud, Solides.lisse(fantome))
	var v: Dictionary = _liens[id]
	if bouge:
		var t: String = lien.de if lien.port_de == "tige" else lien.vers
		if plan.pieces[t].type == "tiroir":
			# La simulation suppose une bielle très longue : ici sa longueur varie d'un rien.
			var decale := -mecanisme.tiroir_m(t) * Pieces.direction(plan, t)
			a += decale if t == lien.de else Vector2.ZERO
			b += decale if t == lien.vers else Vector2.ZERO
		Solides.entre(v.barre, Vector3(a.x, a.y, de), Vector3(b.x, b.y, vers))
	_marquer(v, id)


func _batir_lien(n: Node3D, nature: String, points: PackedVector3Array, lien: Dictionary) -> void:
	match nature:
		"courroie":
			_batir_courroie(n, lien)
		"bras", "levier":
			Solides.entre(Solides.boite(n, Vector3(0.007, 0.007, 1.0), Solides.fonte()), points[0], points[-1])
		"fil":
			Solides.tuyau(n, points, 0.0035, Solides.fil())
		"gaz":
			Solides.tuyau(n, points, maxf(0.004, sqrt(lien.aire_m2 / PI)), Solides.cuivre())
			if points.size() > 2:
				# La vanne : la tirer change l'ouverture du tuyau.
				var m := MondeBleu.milieu(MondeBleu.trait_plat(points))
				Solides.boule(n, maxf(0.012, 1.3 * sqrt(lien.aire_m2 / PI)), Solides.laiton(), Vector3(m.x, m.y, points[0].z))
		"eau", "chute":
			Solides.tuyau(n, points, 0.009, Solides.bleu())
		_:
			Solides.tuyau(n, points, 0.014, Solides.fonte())


## Les deux brins sont les tangentes communes aux poulies, et la bande passe autour de chacune.
func _batir_courroie(n: Node3D, lien: Dictionary) -> void:
	var pa: Dictionary = plan.pieces[lien.de]
	var pb: Dictionary = plan.pieces[lien.vers]
	var a := Pieces.position(pa)
	var b := Pieces.position(pb)
	if a.distance_to(b) < 0.001:
		return
	var za := Pieces.profondeur_m(pa) - 0.05
	var zb := Pieces.profondeur_m(pb) - 0.05
	var ra: float = pa.rayon_m + 0.002
	var rb: float = pb.rayon_m + 0.002
	var vers := (b - a).angle()
	var ouverture := acos(clampf((ra - rb) / a.distance_to(b), -1.0, 1.0))
	var points := PackedVector3Array()
	for i in 25:
		var p := a + Vector2.from_angle(vers + lerpf(ouverture, TAU - ouverture, i / 24.0)) * ra
		points.append(Vector3(p.x, p.y, za))
	for i in 25:
		var p := b + Vector2.from_angle(vers + lerpf(-ouverture, ouverture, i / 24.0)) * rb
		points.append(Vector3(p.x, p.y, zb))
	points.append(points[0])
	var bande := MeshInstance3D.new()
	bande.mesh = Solides.ruban(points, 0.02)
	bande.material_override = Solides.cuir()
	n.add_child(bande)
