extends RefCounted
## 500 montages au hasard, 20 s simulées chacun. Rien d'infini, ni énergie ni matière créées.
## Répartis en 20 tests qui tournent en même temps. Le numéro d'un montage est sa graine.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Exemples := preload("res://sim/exemples.gd")

const Etagere := preload("res://sim/etagere.gd")

const PAS_S := 1.0 / 60.0
const NB_PAS := 1200
const PAR_TEST := 25


## Des pièces au hasard, mais souvent bien accrochées : sinon rien ne marcherait.
static func monter(graine: int) -> Plan:
	var h := RandomNumberGenerator.new()
	h.seed = graine
	var plan := Plan.new()
	if graine % 5 == 0:
		plan = [Exemples.avec_pompe(), Exemples.avec_treuil(h.randf_range(10.0, 2000.0)), Exemples.en_etoile(h.randf() * TAU)][h.randi() % 3]
	var types := Pieces.REGLAGES.keys()
	for i in h.randi_range(4, 16):
		var type: String = types[h.randi() % types.size()]
		var ou := Vector2(h.randf_range(-2.0, 2.0), h.randf_range(-1.3, 1.3))
		var reglages := {}
		for nom: String in Pieces.REGLAGES[type]:
			reglages[nom] = h.randf_range(Pieces.REGLAGES[type][nom][1], Pieces.REGLAGES[type][nom][2])
		if type == "forgee":
			reglages.forme = _martelee(h)
		if plan.pieces and h.randf() < 0.7:
			var autre: Dictionary = plan.pieces.values()[h.randi() % plan.pieces.size()]
			if type in Pieces.TOURNANTES and autre.type in Pieces.TOURNANTES:
				ou = Pieces.position(autre)
				if type == "engrenage" and autre.type == "engrenage":
					var dents := Pieces.borner(type, "dents", reglages.dents)
					ou += Vector2.from_angle(h.randf() * TAU) * 0.5 * Pieces.MODULE_M * (dents + autre.dents)
			elif type == "foyer" and Pieces.est_chaudiere(autre):
				ou = Vector2(autre.x, autre.y - autre.rayon_m - 0.08)
		plan.poser(type, ou.x, ou.y, reglages)
	for i in 20:
		var a: String = plan.pieces.keys()[h.randi() % plan.pieces.size()]
		var b: String = plan.pieces.keys()[h.randi() % plan.pieces.size()]
		for port_a: String in Pieces.ATTACHES.get(plan.pieces[a].type, {}):
			for port_b: String in Pieces.ATTACHES.get(plan.pieces[b].type, {}):
				if h.randf() < 0.5:
					plan.relier(a, port_a, b, port_b)
	return plan


## Une pièce forgée n'importe comment : mince, épaisse, percée, mal fermée.
static func _martelee(h: RandomNumberGenerator) -> String:
	var p := Etagere.PieceForgee.reguliere(h.randf_range(0.04, 0.12), h.randf_range(0.2, 0.5), h.randf_range(0.0004, 0.002))
	for k in p.epaisseur_m.size():
		p.epaisseur_m[k] *= h.randf_range(0.5, 1.5)
		p.ecroui[k] = h.randf_range(0.0, 0.3)
	if h.randf() < 0.2:
		p.epaisseur_m[h.randi() % p.epaisseur_m.size()] = 0.0
	if h.randf() < 0.3:
		p.fuite_m2 = h.randf_range(0.0, 1e-4)
	Etagere.ranger(p)
	return p.id


## Vide si tout va bien, sinon ce qui cloche.
static func essayer(graine: int, nb_pas := NB_PAS) -> String:
	var h := RandomNumberGenerator.new()
	h.seed = graine + 100000
	var plan := monter(graine)
	var m := Mecanisme.new(plan)
	for i in nb_pas:
		if i % 120 == 0:
			var roues := m.axe_de.keys()
			m.main_piece = roues[h.randi() % roues.size()] if roues and h.randf() < 0.5 else ""
			m.main_vitesse_rad_s = h.randf_range(-15.0, 15.0)
		if i > 0 and i % 300 == 0 and graine % 2 == 0:
			# On change quelque chose en marche.
			var defaut := verifier(m)
			if defaut:
				return defaut
			var id: String = plan.pieces.keys()[h.randi() % plan.pieces.size()]
			var noms: Array = Pieces.REGLAGES[plan.pieces[id].type].keys()
			if noms and h.randf() < 0.7:
				var bornes: Array = Pieces.REGLAGES[plan.pieces[id].type][noms[0]]
				plan.regler(id, noms[0], h.randf_range(bornes[1], bornes[2]))
			elif plan.pieces.size() > 2:
				plan.retirer(id)
			m = Mecanisme.new(plan, m)
		m.avancer(PAS_S)
	return verifier(m)


static func verifier(m: Mecanisme) -> String:
	for v in m.axes.vitesse_rad_s + m.axes.angle_rad:
		if not is_finite(v) or absf(v) > 1e6:
			return "axe à %s" % v
	for c: Dictionary in m.chaudieres.values() + m.cylindres.values():
		for v: float in [c.chambre.pression_pa(), c.chambre.temperature_k, c.chambre.temperature_metal_k, c.chambre.eau_kg, c.chambre.vapeur_kg, c.chambre.air_kg]:
			if not is_finite(v) or v < 0.0 or v > 1e9:
				return "chambre : %s" % v
	for c in m.axes.courroies:
		if not is_finite(c.temperature_k) or c.temperature_k < 293.0:
			return "courroie à %s K" % c.temperature_k
	var passe := (m.chaleur_j + absf(m.travail_main_j) + absf(m.travail_piston_j) + absf(m.travail_atmosphere_j)
			+ m.axes.frottement_j + absf(m.travail_pompe_j) + absf(m.gaz.energie_sortie_j))
	var ecart := m.energie_j() - m.energie_attendue_j()
	if not absf(ecart) <= 1e-6 * passe + 1e-3:
		return "%s J d'écart pour %s J échangés" % [ecart, passe]
	if not absf(m.eau_kg() - m.depart_eau_kg) <= 1e-8:
		return "%s kg d'eau d'écart" % (m.eau_kg() - m.depart_eau_kg)
	if m.axes.frottement_j < -1e-6 or m.axes.glissement_j < -1e-3 or m.axes.choc_j < -1e-6:
		return "frottement qui rend de l'énergie : %s, %s, %s" % [m.axes.frottement_j, m.axes.glissement_j, m.axes.choc_j]
	return ""


func _lot(numero: int) -> bool:
	var ok := true
	for i in PAR_TEST:
		var graine := numero * PAR_TEST + i
		var defaut := essayer(graine)
		if defaut:
			print("ECART  montage %d : %s" % [graine, defaut])
			ok = false
	return ok


func test_montages_00() -> bool:
	return _lot(0)


func test_montages_01() -> bool:
	return _lot(1)


func test_montages_02() -> bool:
	return _lot(2)


func test_montages_03() -> bool:
	return _lot(3)


func test_montages_04() -> bool:
	return _lot(4)


func test_montages_05() -> bool:
	return _lot(5)


func test_montages_06() -> bool:
	return _lot(6)


func test_montages_07() -> bool:
	return _lot(7)


func test_montages_08() -> bool:
	return _lot(8)


func test_montages_09() -> bool:
	return _lot(9)


func test_montages_10() -> bool:
	return _lot(10)


func test_montages_11() -> bool:
	return _lot(11)


func test_montages_12() -> bool:
	return _lot(12)


func test_montages_13() -> bool:
	return _lot(13)


func test_montages_14() -> bool:
	return _lot(14)


func test_montages_15() -> bool:
	return _lot(15)


func test_montages_16() -> bool:
	return _lot(16)


func test_montages_17() -> bool:
	return _lot(17)


func test_montages_18() -> bool:
	return _lot(18)


func test_montages_19() -> bool:
	return _lot(19)


## Chaque pièce a sa petite machine, qui marche sans rien casser : c'est elle que montre la fiche au survol.
func test_demonstrations() -> bool:
	var ok := true
	for type: String in Pieces.REGLAGES:
		if type == "forgee":
			continue  # chacune est différente : elle n'a pas de démonstration
		var plan := Exemples.demonstration(type)
		var m := Mecanisme.new(plan)
		var marche := false
		for i in roundi(4.0 / PAS_S):
			m.avancer(PAS_S)
			for v: float in m.axes.vitesse_rad_s:
				marche = marche or absf(v) > 3.0
			for s: Dictionary in m.soupapes.values():
				marche = marche or m.gaz.debit_kg[s.passage] > 0.0
			for s: Dictionary in m.sifflets.values():
				marche = marche or m.gaz.debit_kg[s.passage] > 0.0
			for b: Dictionary in m.balanciers.values():
				marche = marche or b.tics > 2
			for a: Dictionary in m.ampoules.values():
				marche = marche or a.temperature_k > 2000.0
		var presente := plan.pieces.values().any(func(p: Dictionary) -> bool: return p.type == type)
		var entiere := m.chaudieres.values().all(func(c: Dictionary) -> bool: return not c.eclatee)
		if not (marche and presente and entiere):
			print("ECHEC  démonstration de ", type, " : marche ", marche, ", présente ", presente, ", entière ", entiere)
			ok = false
	return ok
