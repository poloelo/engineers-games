extends StaticBody3D
## Une machine posée dehors ou dans le bateau. La simulation est dans sim/machine_posee.gd.
## L'origine est au milieu du bas. Le plan est debout, face à +Z.

const MachinePosee := preload("res://sim/machine_posee.gd")
const Pieces := preload("res://sim/pieces.gd")
const Plan := preload("res://sim/plan.gd")
const Formes := preload("res://monde/formes.gd")
const Casseur := preload("res://monde/casseur.gd")

const DEMI_EPAIS_M := 0.2  # autour de la pièce la plus loin et de la plus proche
const POUSSEE_RAD_S := 6.0
const POUSSEE_S := 3.0
const MANETTE_Z_M := 0.04  # elle dépasse devant le bâti
const REPOS_PA := 500.0
const REPOS_K := 1.0

var posee: MachinePosee
var cadre: Rect2
var profond: Vector2  ## De l'arrière à l'avant, en mètres.
var plan_origine: Plan  ## Tel qu'il a été payé, pour tout rendre.
var cout_kg := {}
var chariot := false  ## Elle roule : monde/chariot.gd la porte.
var x_soute := 0.0  ## Où sont le bois et l'eau : à gauche, ou devant un chariot, ou derrière son conducteur.
var plancher_m := 0.0  ## Le bas du bâti : par terre, ou porté par un chariot.
var endormie := false  ## Plus rien ne change dedans.
var casseur: Casseur  ## Ses toupies et ses marteaux, si elle en a. Un chariot fait le sien.

var _pousse_s := 0.0
var _sens := -1.0
var _deja_poussee := false
var _a_respire := false


func _init(plan: Plan, etat := {}) -> void:
	set_meta("role", "machine")
	collision_layer = Formes.SOLIDE
	collision_mask = 0
	plan_origine = plan
	cout_kg = MachinePosee.cout_kg(plan)
	posee = MachinePosee.new(plan, etat)
	cadre = cadre_de(posee.plan)
	x_soute = -(0.5 * cadre.size.x + 0.2)
	var f := BoxShape3D.new()
	profond = profondeur_de(posee.plan)
	f.size = Vector3(cadre.size.x, cadre.size.y, profond.y - profond.x)
	Formes.solide(self, f, Formes.en(0.0, 0.5 * cadre.size.y, 0.5 * (profond.x + profond.y)))
	if Casseur.utile(posee.plan):
		casseur = Casseur.new(self, self, posee, place, 0.5 * (profond.x + profond.y))
	for id: String in posee.mecanisme.manettes:
		var manette := Formes.corps("manette")
		manette.collision_mask = 0
		manette.set_meta("manette", id)
		var boite := BoxShape3D.new()
		boite.size = Vector3(0.14, 0.2, 0.1)
		Formes.solide(manette, boite, Transform3D())
		manette.position = place(Pieces.position(posee.plan.pieces[id]), profond.y + MANETTE_Z_M)
		add_child(manette)
	for id: String in posee.mecanisme.prises:
		var prise := Formes.corps("prise")
		prise.collision_mask = 0
		prise.set_meta("prise", id)
		var boite := BoxShape3D.new()
		boite.size = Vector3(0.14, 0.14, 0.1)
		Formes.solide(prise, boite, Transform3D())
		prise.position = place(Pieces.position(posee.plan.pieces[id]), profond.y + MANETTE_Z_M)
		add_child(prise)
	for id: String in posee.mecanisme.cordes:
		var crochet := Formes.corps("crochet")
		crochet.collision_mask = 0
		crochet.set_meta("crochet", id)
		var boite := BoxShape3D.new()
		boite.size = Vector3(0.18, 0.18, 0.1)
		Formes.solide(crochet, boite, Transform3D())
		crochet.position = place_crochet(id)
		add_child(crochet)


## Le rectangle du plan qui contient toutes les pièces, tuyaux exclus.
static func cadre_de(plan: Plan) -> Rect2:
	var r := Rect2()
	var vide := true
	for piece: Dictionary in plan.pieces.values():
		if piece.type in Pieces.TROUS and not piece.type in ["trou_axe", "trou_levier", "trou_fil"]:
			continue
		var demi := Vector2.ONE * maxf(0.1, Pieces.rayon_m(piece))
		if Pieces.est_chaudiere(piece):
			demi = Vector2(0.5 * Pieces.longueur_chaudiere_m(piece), piece.rayon_m)
		elif piece.type == "foyer":
			demi = 0.5 * Pieces.FOYER_M
		var ici := Rect2(Pieces.position(piece) - demi, 2.0 * demi)
		if piece.type == "marteau" and piece.vise == 0.0:
			ici = ici.expand(ici.get_center() + Vector2(Casseur.MARTEAU_X_M, Casseur.MARTEAU_BAS_M))  # debout, il pend sous son axe
		r = ici if vide else r.merge(ici)
		vide = false
	return Rect2(-0.3, -0.3, 0.6, 0.6) if vide else r.grow(0.03)


static func profondeur_de(plan: Plan) -> Vector2:
	var p := Vector2.ZERO
	var vide := true
	for piece: Dictionary in plan.pieces.values():
		if piece.type in ["rateau", "plateau", "toupie"]:
			continue  # il passe de chaque côté
		var z := Pieces.profondeur_m(piece)
		p = Vector2(z, z) if vide else Vector2(minf(p.x, z), maxf(p.y, z))
		vide = false
	return p + Vector2(-DEMI_EPAIS_M, DEMI_EPAIS_M)


## Un point du plan dans le repère de la machine.
func place(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x - cadre.get_center().x, p.y - cadre.position.y, z)


func place_treuil(id: String) -> Vector3:
	return place(Pieces.position(posee.plan.pieces[id]), Pieces.profondeur_m(posee.plan.pieces[id]))


## Le crochet au repos, devant le bâti.
func place_crochet(id: String) -> Vector3:
	return place(Pieces.position(posee.plan.pieces[id]), profond.y + MANETTE_Z_M)


## Où le câble se branche, devant le bâti.
func place_prise(id: String) -> Vector3:
	return place(Pieces.position(posee.plan.pieces[id]), profond.y + MANETTE_Z_M + 0.025)


func place_sortie() -> Vector3:
	return place(Pieces.position(posee.plan.pieces[posee.sortie]), profond.x - 0.1) if posee.sortie else Vector3.ZERO


## Éteinte : on l'allume. Allumée : on lance le volant.
func utiliser() -> void:
	if not posee.allumee:
		posee.allumer()
	if posee.allumee or posee.surpression_pa() > 1.0e4:
		# Elle n'est pas partie la dernière fois : on essaie dans l'autre sens.
		if _deja_poussee and absf(posee.vitesse_rad_s()) < 1.0:
			_sens = -_sens
		_deja_poussee = true
		_pousse_s = POUSSEE_S


## L'air de l'endroit où elle est : il change le feu, la poussée des pistons et le refroidissement.
func respirer(air: MachinePosee.Mecanisme.Air) -> void:
	posee.mecanisme.respirer(air, not _a_respire)
	_a_respire = true


func avancer(duree_s: float, couple := Callable()) -> float:
	endormie = _dort()
	if endormie and not chariot:
		return 0.0
	_pousse_s = maxf(0.0, _pousse_s - duree_s)
	posee.pousser(_sens * POUSSEE_RAD_S if _pousse_s > 0.0 else 0.0)
	return posee.avancer(duree_s, couple)


## Éteinte, froide, arrêtée et servie en eau : plus rien ne changerait, on ne la calcule pas.
## Simplification : la dernière fraction de degré ne se perd pas.
func _dort() -> bool:
	if chariot and posee.mecanisme.axes.vitesse_rad_s.size() > 0 and absf(posee.mecanisme.axes.vitesse_rad_s[posee.mecanisme.axe_sol]) > 0.01:
		return false
	if posee.allumee or _pousse_s > 0.0 or posee.manettes_bougent() or posee.courant_passe() or absf(posee.vitesse_rad_s()) > 1e-3:
		return false
	var m := posee.mecanisme
	for id: String in m.chaudieres:
		if posee.eau_kg > 0.0 and posee._niveau_de(id) < 0.99 * MachinePosee.NIVEAU_VOULU:
			return false
	for c: Dictionary in m.chaudieres.values() + m.cylindres.values():
		var ch: MachinePosee.Chambre = c.chambre
		if absf(ch.pression_pa() - m.air.pression_pa) > REPOS_PA:
			return false
		# Dans le froid, l'eau tiède se refroidit encore, mais il ne se passe plus rien.
		if maxf(ch.temperature_k, ch.temperature_metal_k) > maxf(ch.temperature_ext_k, MachinePosee.EAU_K) + REPOS_K:
			return false
	return true


func masse_kg() -> float:
	var total: float = cout_kg.bois + cout_kg.pierre + cout_kg.cuivre + posee.bois_kg + posee.eau_kg
	for ch: Dictionary in posee.mecanisme.chaudieres.values():
		total += ch.chambre.eau_kg
	return total


func etat() -> Dictionary:
	var e := posee.etat()
	e.plan = plan_origine.en_texte()
	return e
