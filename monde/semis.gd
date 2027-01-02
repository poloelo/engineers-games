extends RefCounted
## Ce qui est posé sur le sol de la planète, selon le milieu : arbres, roches, arches, jardins suspendus.
## Une cellule est un carré du cube. Son contenu ne dépend que de la graine et de sa place.
## semer() peut tourner dans un autre fil.

const Relief := preload("res://monde/relief.gd")
const Biomes := preload("res://monde/biomes.gd")
const Archipel := preload("res://monde/archipel.gd")
const Cube := preload("res://monde/cube.gd")
const Morceau := preload("res://monde/morceau.gd")
const Position := preload("res://monde/position.gd")
const Grottes := preload("res://monde/grottes.gd")
const Blocs := preload("res://monde/blocs.gd")

const NIVEAU := 11  # cellules d'environ 120 m
const TAILLES := 4  # tailles différentes par modèle, pour partager les formes de collision
const PRAIRIE := Archipel.NB
const PLAGE := Archipel.NB + 1

## Par milieu : [modèle, nombre par cellule, taille min, taille max, à plat (1) ou pentu, enfoncé (m), en bosquets].
## Les grandes roches du désert laissent entre elles de quoi passer vite, mais pas tout droit.
const SEMIS := {
	PRAIRIE: [["prairie_arbre_a", 7.0, 0.8, 1.4, 0.85, 0.1, true], ["prairie_arbre_b", 4.0, 0.8, 1.3, 0.85, 0.1, true],
			["prairie_arbre_c", 2.5, 0.7, 1.3, 0.8, 0.1, true], ["prairie_fleurs", 42.0, 0.7, 1.4, 0.8, 0.02, true],
			["prairie_menhir", 0.8, 0.5, 1.5, 0.85, 0.4, false], ["forme_anneau", 0.010, 0.5, 0.9, 0.95, 0.0, false],
			["forme_vague", 0.016, 0.6, 1.0, 0.95, 0.4, false], ["forme_pont", 0.012, 0.6, 1.0, 0.93, 0.0, false],
			["prairie_buisson", 12.0, 0.6, 1.3, 0.8, 0.1, true], ["rocher_a", 1.6, 0.6, 1.5, 0.7, 0.5, false],
			["rocher_b", 2.5, 0.5, 1.2, 0.7, 0.2, false], ["rocher_c", 0.5, 0.8, 1.4, 0.85, 0.3, false],
			["tronc_double_b", 0.12, 0.9, 1.3, 0.85, 0.25, false], ["tronc_tordu_b", 0.12, 0.9, 1.3, 0.85, 0.25, false]],
	Archipel.FORET: [["foret_arbre_a", 62.0, 0.65, 1.35, 0.72, 0.4, false], ["foret_arbre_b", 42.0, 0.7, 1.3, 0.75, 0.3, false],
			["foret_tronc", 0.5, 0.6, 1.1, 0.85, 0.4, false], ["champi_petit", 2.0, 0.5, 1.1, 0.7, 0.03, true],
			["foret_fougere", 190.0, 0.7, 1.7, 0.6, 0.03, false], ["rocher_a", 3.0, 0.6, 1.8, 0.6, 0.7, false],
			["rocher_c", 1.5, 0.8, 1.5, 0.8, 0.4, false],
			["tronc_casse_a", 1.0, 0.9, 1.4, 0.75, 0.3, false], ["tronc_tordu_a", 0.8, 0.9, 1.4, 0.75, 0.3, false],
			["tronc_double_a", 0.6, 0.9, 1.4, 0.75, 0.3, false], ["tronc_droit_a", 0.6, 0.9, 1.4, 0.75, 0.3, false]],
	Archipel.ROUGE: [["desert_bloc_a", 1.1, 0.7, 1.4, 0.9, 0.8, false], ["desert_bloc_b", 0.45, 0.8, 1.5, 0.9, 1.2, false],
			["desert_bloc_c", 2.6, 0.5, 1.3, 0.85, 0.5, false], ["desert_champignon", 0.28, 0.6, 1.3, 0.93, 0.5, false],
			["desert_aiguille", 0.10, 0.7, 1.4, 0.93, 1.0, false], ["desert_arche", 0.12, 0.8, 1.6, 0.95, 0.8, false],
			["forme_anneau", 0.014, 0.6, 1.15, 0.94, 0.0, false], ["forme_vague", 0.03, 0.6, 1.15, 0.94, 0.4, false],
			["forme_pont", 0.016, 0.7, 1.1, 0.93, 0.0, false], ["desert_plante", 9.0, 0.5, 1.2, 0.9, 0.05, true], ["rocher_b", 3.5, 0.4, 1.2, 0.8, 0.2, false]],
	Archipel.CIEL: [["ciel_ballon", 0.3, 0.3, 0.7, 0.9, 0.1, false], ["prairie_arbre_a", 4.0, 0.7, 1.2, 0.85, 0.1, true],
			["prairie_fleurs", 24.0, 0.7, 1.4, 0.8, 0.02, true], ["prairie_arbre_b", 5.0, 0.7, 1.2, 0.85, 0.1, true],
			["prairie_buisson", 16.0, 0.6, 1.4, 0.8, 0.1, true], ["rocher_a", 1.3, 0.6, 1.5, 0.7, 0.5, false],
			["foret_fougere", 26.0, 0.7, 1.6, 0.8, 0.03, true]],
	Archipel.FEU: [["feu_aiguille", 3.4, 0.35, 1.5, 0.75, 0.6, false], ["feu_orgues", 0.5, 0.5, 1.3, 0.85, 1.0, false],
			["feu_arbre_mort", 4.0, 0.7, 1.4, 0.85, 0.1, true], ["rocher_b", 8.0, 0.4, 1.6, 0.7, 0.2, false],
			["rocher_a", 1.2, 0.6, 1.4, 0.7, 0.5, false],
			["tronc_droit_a", 1.0, 0.8, 1.2, 0.8, 0.25, true], ["tronc_droit_b", 1.0, 0.8, 1.2, 0.8, 0.25, true],
			["tronc_tordu_a", 1.0, 0.8, 1.2, 0.8, 0.25, true], ["tronc_tordu_b", 1.0, 0.8, 1.2, 0.8, 0.25, true],
			["tronc_double_a", 1.0, 0.8, 1.2, 0.8, 0.25, true], ["tronc_double_b", 1.0, 0.8, 1.2, 0.8, 0.25, true],
			["tronc_casse_a", 1.0, 0.8, 1.2, 0.8, 0.25, true], ["tronc_casse_b", 1.0, 0.8, 1.2, 0.8, 0.25, true]],
	Archipel.GLACE: [["glace_serac", 2.0, 0.35, 1.7, 0.8, 1.0, false], ["rocher_a", 0.5, 0.6, 1.6, 0.8, 0.6, false],
			["glace_serac", 3.0, 0.12, 0.3, 0.8, 0.2, false]],
	Archipel.CHAMPI: [["champi_a", 5.5, 0.35, 1.5, 0.75, 0.3, false], ["champi_b", 4.5, 0.4, 1.3, 0.75, 0.3, false],
			["champi_voile", 3.0, 0.5, 1.5, 0.75, 0.2, false], ["champi_bas", 5.0, 0.6, 1.5, 0.85, 0.1, false],
			["champi_petit", 75.0, 0.6, 1.7, 0.6, 0.03, true], ["foret_fougere", 40.0, 0.7, 1.5, 0.6, 0.03, true],
			["foret_tronc", 0.35, 0.6, 1.0, 0.85, 0.4, false], ["rocher_c", 1.0, 0.8, 1.4, 0.8, 0.3, false]],
	Archipel.SEL: [["sel_pilier", 1.1, 0.4, 1.5, 0.95, 0.1, true], ["sel_cube", 2.4, 0.4, 1.9, 0.95, 0.2, false],
			["forme_coquille", 0.018, 0.5, 0.9, 0.97, 0.1, false], ["forme_vague", 0.035, 0.5, 0.9, 0.97, 0.3, false],
			["forme_anneau", 0.012, 0.6, 1.0, 0.97, 0.0, false]],
	Archipel.SOURCES: [["source_cone", 2.0, 0.5, 1.4, 0.85, 0.2, false], ["source_tour", 0.7, 0.5, 1.3, 0.85, 0.4, false],
			["feu_arbre_mort", 2.5, 0.7, 1.2, 0.85, 0.1, true], ["rocher_b", 3.0, 0.5, 1.2, 0.8, 0.2, false], ["prairie_fleurs", 8.0, 0.6, 1.1, 0.85, 0.02, true]],
	Archipel.MARAIS: [["marais_arbre", 9.0, 0.6, 1.25, 0.7, 0.0, false], ["marais_roseau", 130.0, 0.6, 1.3, 0.6, 0.05, true],
			["marais_nenuphar", 16.0, 0.35, 1.15, 0.5, 0.0, false], ["foret_tronc", 0.4, 0.5, 0.9, 0.8, 0.5, false],
			["champi_petit", 8.0, 0.5, 1.0, 0.7, 0.03, true]],
	Archipel.CORAIL: [["corail_eventail", 6.0, 0.5, 1.5, 0.75, 0.1, false], ["corail_cerveau", 2.6, 0.5, 1.8, 0.75, 0.3, false],
			["corail_tubes", 4.5, 0.5, 1.5, 0.75, 0.2, false], ["corail_cornes", 7.0, 0.5, 1.5, 0.7, 0.1, false],
			["forme_coquille", 0.05, 0.5, 1.0, 0.92, 0.1, false], ["forme_anneau", 0.012, 0.5, 0.8, 0.93, 0.0, false], ["plage_palmier", 1.5, 0.7, 1.1, 0.85, 0.1, true]],
	PLAGE: [["plage_palmier", 7.0, 0.8, 1.25, 0.9, 0.1, true], ["rocher_c", 0.8, 0.8, 1.6, 0.9, 0.3, false],
			["rocher_b", 2.0, 0.6, 1.5, 0.85, 0.2, false]],
}

## Teinte des roches claires selon le milieu, en couleurs d'écran.
const ROCHES := {
	PRAIRIE: Color(0.76, 0.71, 0.60), Archipel.FORET: Color(0.50, 0.56, 0.49), Archipel.ROUGE: Color(0.84, 0.47, 0.32),
	Archipel.CIEL: Color(0.74, 0.72, 0.62), Archipel.FEU: Color(0.27, 0.25, 0.29), Archipel.GLACE: Color(0.60, 0.70, 0.78),
	PLAGE: Color(0.80, 0.67, 0.52), Archipel.CHAMPI: Color(0.48, 0.44, 0.55), Archipel.SEL: Color(0.94, 0.84, 0.84),
	Archipel.SOURCES: Color(0.92, 0.77, 0.57), Archipel.MARAIS: Color(0.45, 0.42, 0.34), Archipel.CORAIL: Color(0.92, 0.72, 0.62),
}

const ROCHE_GROTTE := Color(0.50, 0.47, 0.44)  # le jour n'entre pas

## Ce qui ne se voit que de près : semé à part, dans des cellules qui ne vivent qu'à côté du joueur.
const PETITS := ["foret_fougere", "prairie_buisson", "prairie_fleurs", "champi_petit", "marais_roseau", "desert_plante"]
const FINE := 6  # ajouté à la face d'une cellule : celle des petites choses
## Altitudes permises, quand ce n'est pas « au sec ». Un nénuphar flotte : il se pose sur l'eau.
const ETAGES := {"marais_arbre": Vector2(-1.3, 3.0), "marais_roseau": Vector2(-0.6, 0.7), "marais_nenuphar": Vector2(-3.0, -0.3)}
## Rayon au sol des grandes formes, en mètres : on leur demande une vraie place.
const EMPRISES := {"forme_anneau": 22.0, "forme_vague": 22.0, "forme_pont": 34.0, "forme_coquille": 15.0, "foret_tronc": 9.0}
const A_TEINDRE := ["rocher_a", "rocher_b", "rocher_c", "desert_bloc_a", "desert_bloc_b", "desert_bloc_c", "desert_arche",
		"desert_champignon", "desert_aiguille", "feu_orgues", "feu_aiguille", "prairie_menhir", "forme_anneau", "forme_vague", "forme_pont"]

## Un jardin suspendu pèse environ 13,6 t : un tapis de racines et de mousse sèche, 452 m2 à 30 kg/m2.
## Quatorze plantes-ballons de 11 m de large, pleines d'hydrogène, en soulèvent 985 kg chacune : 884 m3 x 1,115 kg.
const JARDIN_RAYON_M := 11.0
const BALLONS := 14
const GRAND_JARDIN := 1.5  # fois plus large, donc 2,25 fois plus lourd : il lui faut plus de ballons
const GRAND_BALLONS := 32


class Cellule:
	var id: Vector4i
	var centre := Position.new()
	var rayon_m := Relief.RAYON_M  ## De la planète.
	## [modèle, place, teinte, part de mousse]
	var pieces: Array[Array] = []
	## Les ponts de racines : deux bouts, dans le repère de la cellule.
	var ponts: Array[PackedVector3Array] = []
	var grottes: Array[Dictionary] = []


var _relief: Relief


func _init(relief: Relief) -> void:
	_relief = relief


func semer(id: Vector4i) -> Cellule:
	var c := Cellule.new()
	c.id = id
	var milieu := _direction(id, 0.5, 0.5)
	var h0 := _relief.altitude_m(milieu[0], milieu[1], milieu[2])
	var r0 := _relief.rayon_m + h0
	c.rayon_m = _relief.rayon_m
	c.centre = Position.new(roundf(milieu[0] * r0), roundf(milieu[1] * r0), roundf(milieu[2] * r0))
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash([id, _relief.reglages.graine])
	var fine := id.x >= FINE
	# Quels milieux y a-t-il ici ? Cinq points suffisent pour ne rien tirer pour rien.
	var presents := {}
	var sec := false
	for q: Vector2 in [Vector2(0.5, 0.5), Vector2(0.05, 0.05), Vector2(0.95, 0.05), Vector2(0.05, 0.95), Vector2(0.95, 0.95)]:
		var d := _direction(id, q.x, q.y)
		var h := _relief.altitude_m(d[0], d[1], d[2])
		sec = sec or h > -1.3
		for m in _parts(d, h):
			presents[m] = true
	if sec:
		for m: int in presents:
			for semis: Array in SEMIS[m]:
				if fine != (semis[0] in PETITS):
					continue
				var nb: float = semis[1] * _relief.reglages.densite
				for i in int(nb + hasard.randf()):
					_poser(c, m, semis, hasard)
	if fine:
		_eboulis(c, hasard)
	else:
		_lieux(c, hasard)
	return c


func _poser(c: Cellule, milieu: int, semis: Array, hasard: RandomNumberGenerator) -> void:
	var d := _direction(c.id, hasard.randf(), hasard.randf())
	var tirage := hasard.randf()
	var tour := hasard.randf_range(0.0, TAU)
	var taille: float = lerpf(semis[2], semis[3], roundf(hasard.randf() * (TAILLES - 1)) / (TAILLES - 1))
	var nuance := hasard.randf_range(0.88, 1.1)
	if _relief.fiche and milieu in [Archipel.CHAMPI, Archipel.MARAIS, Archipel.CORAIL]:
		taille *= _relief.fiche.geant
	if semis[6] and not _relief.bosquet(d, 0.35 * (tirage - 0.5)):
		return
	var h := _relief.altitude_m(d[0], d[1], d[2])
	var etage: Vector2 = ETAGES.get(semis[0], Vector2(1.3, 1e4))
	if milieu == Archipel.MARAIS and semis[0] not in ETAGES:
		etage.x = 0.3
	if h < etage.x or h > etage.y or tirage > _parts(d, h).get(milieu, 0.0):
		return
	if milieu != Archipel.GLACE and h > 640.0 and not _relief.fiche and semis[0] not in A_TEINDRE:
		return  # au-dessus, plus rien ne pousse
	var plan := _relief.place(d)
	var emprise: float = EMPRISES.get(semis[0], 0.0) * taille
	if is_finite(plan.x):
		var large: float = maxf((4.0 if semis[2] < 3.0 else 9.0) + taille, emprise + 4.0)
		if _relief.archipel.ecart_chemin_m(plan) < (large if semis[0] != "desert_arche" else 0.0):
			return
		if milieu != Archipel.MARAIS and _relief.rivieres.ecart_m(plan.x, plan.y) < 0.8 + 0.6 * taille + (0.5 * emprise if semis[0] != "forme_pont" else 0.0):
			return
		if plan.length() < 62.0 + 3.0 * emprise or plan.distance_to(_relief.archipel.cale) < 64.0:
			return
		if absf(plan.angle_to(_relief.archipel.rivage)) < 0.05 and plan.length() < 2700.0 and milieu == PLAGE:
			return
		for g in _relief.grottes.entrees_pres(plan.x, plan.y, 8.0):
			return
	if milieu == Archipel.FEU and _relief.lave(d, h) > 0.0:
		return
	if milieu == Archipel.SOURCES and _relief.bassin(d, h) > 0.0:
		return
	var base := _base(d)
	var normale := _normale(d, h, base, maxf(1.5, 0.6 * emprise))
	if normale.dot(base.y) < semis[4]:
		return
	var roche: bool = semis[0] in A_TEINDRE
	if semis[0] == "marais_nenuphar":
		h = 0.03
	if roche and not emprise:
		# Une roche suit la pente, un arbre pousse droit.
		base = Basis(Quaternion(base.y, base.y.slerp(normale, 0.7).normalized())) * base
	base = base * Basis(Vector3.UP, tour)
	var teinte := Color(nuance, nuance, nuance)
	var mousse := 0.0
	if roche:
		teinte = ROCHES[milieu] * nuance
		mousse = {PRAIRIE: 0.8, Archipel.FORET: 1.0, Archipel.CIEL: 0.9, Archipel.GLACE: 1.0, Archipel.CHAMPI: 1.0, Archipel.MARAIS: 1.0}.get(milieu, 0.0)
	c.pieces.append([semis[0], Transform3D(base * taille, _point(c, d, h - semis[5] * taille)), teinte, mousse, milieu])


## Au pied des parois, les blocs qui en sont tombés.
func _eboulis(c: Cellule, hasard: RandomNumberGenerator) -> void:
	for i in int(16.0 * _relief.reglages.densite):
		var d := _direction(c.id, hasard.randf(), hasard.randf())
		var tour := hasard.randf_range(0.0, TAU)
		var h := _relief.altitude_m(d[0], d[1], d[2])
		if h < 2.0:
			continue
		var base := _base(d)
		var n := _normale(d, h, base, 11.0)
		if n.dot(base.y) > 0.86 or _normale(d, h, base, 1.5).dot(base.y) < 0.72:
			continue  # il faut une paroi au-dessus, et un sol où s'arrêter
		var plan := _relief.place(d)
		if is_finite(plan.x) and (_relief.archipel.ecart_chemin_m(plan) < 7.0 or _relief.rivieres.ecart_m(plan.x, plan.y) < 1.0
				or not _relief.grottes.entrees_pres(plan.x, plan.y, 8.0).is_empty()):
			continue
		var milieu := _milieu_dominant(d, h)
		for k in hasard.randi_range(2, 6):
			var taille := lerpf(0.25, 1.1, roundf(pow(hasard.randf(), 2.0) * 4.0) / 4.0)
			var ecart := (base.x * hasard.randfn(0.0, 3.0) + base.z * hasard.randfn(0.0, 3.0)) / _relief.rayon_m
			var l := sqrt(pow(d[0] + ecart.x, 2.0) + pow(d[1] + ecart.y, 2.0) + pow(d[2] + ecart.z, 2.0))
			var q := PackedFloat64Array([(d[0] + ecart.x) / l, (d[1] + ecart.y) / l, (d[2] + ecart.z) / l])
			var penche := base * Basis(Vector3(cos(tour), 0.0, sin(tour)), hasard.randf_range(0.0, 0.7)) * Basis(Vector3.UP, tour + k)
			c.pieces.append([["rocher_a", "rocher_b"][k % 2], Transform3D(penche * taille, _point(c, q, _relief.altitude_m(q[0], q[1], q[2]) - 0.25 * taille)),
					ROCHES[milieu] * hasard.randf_range(0.85, 1.05), 0.0, milieu])


## Arches sur les sentiers, arbre géant, jardins suspendus, entrées de grotte : ce qu'on remarque de loin.
func _lieux(c: Cellule, hasard: RandomNumberGenerator) -> void:
	var centre := _relief.place(_direction(c.id, 0.5, 0.5))
	if not is_finite(centre.x) or centre.length() > Archipel.RAYON_M:
		return
	for ou in _relief.geants:
		if _dedans(c, ou):
			var d := Relief.direction(ou.x, ou.y)
			var h := _relief.altitude_m(d[0], d[1], d[2])
			var base := _base(d) * Basis(Vector3.UP, hasard.randf_range(0.0, TAU))
			c.pieces.append(["foret_arbre_geant", Transform3D(base, _point(c, d, h - 1.0)), Color.WHITE, 0.0, Archipel.FORET])
			c.pieces.append(["geant_rampe", Transform3D(base, _point(c, d, h - 0.2)), Color.WHITE, 0.0, Archipel.FORET])
	for g in _relief.grottes.liste:
		if _dedans(c, g.ou):
			c.grottes.append(g)
			var d := Relief.direction(g.ou.x, g.ou.y)
			# L'extérieur du modèle est vers +Z, et le nord vers -Z.
			var base := _base(d) * Basis(Vector3.UP, atan2(-g.sens.x, g.sens.y))
			c.pieces.append(["mine_entree", Transform3D(base, _point(c, d, g.sol_m + 0.02)), Color.WHITE, 0.0, _milieu_dominant(d, g.sol_m)])
			_cristaux(c, g, hasard)
			_roches(c, g)
	var maille := Biomes.MAILLE_CIEL_M
	var ici := Vector2i((centre / maille).floor())
	for i in range(-1, 2):
		for j in range(-1, 2):
			var t := _relief.biomes.tour(ici + Vector2i(i, j), maille)
			if t.w > 34.0 and _dedans(c, Vector2(t.x, t.y)):
				_jardin(c, t)


func _jardin(c: Cellule, t: Vector4) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash([t, _relief.reglages.graine])
	if hasard.randf() > 0.9 * minf(1.0, _relief.reglages.etrange):
		return
	var tour := Vector2(t.x, t.y)
	var d0 := Relief.direction(tour.x, tour.y)
	var h0 := _relief.altitude_m(d0[0], d0[1], d0[2])
	if _relief.milieux_en(d0[0], d0[1], d0[2], h0)[Biomes.TOURS] < 0.8:
		return
	var azimut := hasard.randf_range(0.0, TAU)
	var depart := tour + Archipel.vers(azimut) * 0.8 * t.z
	var bord := 0.8 * t.z
	var altitude := h0
	# Une file de jardins, chacun plus haut que le précédent, et qui tourne un peu.
	var ici := tour
	for k in 4:
		if k > 0 and hasard.randf() > 0.55 + 0.15 * _relief.reglages.etrange:
			return
		var grand := hasard.randf() < 0.35
		var echelle := GRAND_JARDIN if grand else 1.0
		var rayon := JARDIN_RAYON_M * echelle
		var ou := ici + Archipel.vers(azimut) * (bord + 21.0 + rayon)
		var d := Relief.direction(ou.x, ou.y)
		if _relief.altitude_m(d[0], d[1], d[2]) > altitude - 16.0 * echelle:
			return  # la roche est trop près dessous
		var haut := altitude + hasard.randf_range(1.0, 5.0)
		var arrivee := ou - Archipel.vers(azimut) * (rayon - 2.0)
		c.ponts.append(PackedVector3Array([_au(c, depart, altitude + 0.1), _au(c, depart.lerp(arrivee, 0.5), 0.5 * (altitude + haut) - 1.0), _au(c, arrivee, haut + 0.1)]))
		var base := _base(d) * Basis(Vector3.UP, hasard.randf_range(0.0, TAU))
		c.pieces.append(["ciel_jardin", Transform3D(base * echelle, _point(c, d, haut)), Color.WHITE, 0.0, Archipel.CIEL])
		var ballons := GRAND_BALLONS if grand else BALLONS
		for i in ballons:
			# En grappes autour du bord. Plus un ballon est droit, plus sa tige est longue : ils ne se touchent pas.
			var a := 2.39996 * i
			var droit := (i + 0.5) / ballons
			var penche := Basis(base.x * sin(a) - base.z * cos(a), lerpf(1.05, 0.12, droit))
			c.pieces.append(["ciel_ballon", Transform3D(penche.orthonormalized() * base, _point(c, d, haut - 0.3) + base * Vector3(cos(a), 0.0, sin(a)) * (rayon - 2.0)),
					Color.WHITE, 0.0, Archipel.CIEL])
		for i in (9 if grand else 4):
			var a := hasard.randf_range(0.0, TAU)
			var quoi: String = ["prairie_buisson", "foret_fougere", "prairie_arbre_b", "prairie_fleurs", "prairie_arbre_c"][i % 5]
			c.pieces.append([quoi, Transform3D(base * 0.8, _point(c, d, haut - 0.05) + base * Vector3(cos(a), 0.0, sin(a)) * (0.42 * rayon + 0.8 * (i % 3))), Color.WHITE, 0.0, Archipel.CIEL])
		azimut += hasard.randf_range(-0.7, 0.7)
		ici = ou
		bord = rayon - 2.0 - 1.7
		depart = ici + Archipel.vers(azimut) * bord
		bord += 1.7
		altitude = haut


func _cristaux(c: Cellule, g: Dictionary, hasard: RandomNumberGenerator) -> void:
	var points: PackedVector3Array = g.points
	for i in range(9, points.size() - 2, 7):
		var p := points[i]
		var avant := points[i + 1] - points[i - 1]
		var cote := Vector2(avant.x, avant.y).orthogonal().normalized() * (1.0 if hasard.randf() < 0.5 else -1.0)
		var large: float = Grottes.LARGE_M if i < points.size() - 14 else 0.55 * g.salle_m
		var ou := Vector2(p.x, p.y) + cote * (large - 0.35)
		var d := Relief.direction(ou.x, ou.y)
		var taille := 0.5 if i < points.size() - 14 else 1.5
		c.pieces.append(["grotte_cristal", Transform3D(_base(d) * Basis(Vector3.UP, hasard.randf_range(0.0, TAU)) * taille, _point(c, d, p.z)), Color.WHITE, 0.0, PRAIRIE])


## Ce qui se casse dans une grotte : les filons des parois, le bouchon, et les gros rochers de la salle.
func _roches(c: Cellule, g: Dictionary) -> void:
	var points: PackedVector3Array = g.points
	var poser := func(k: int, ou: Vector2, altitude: float, face: Vector2) -> void:
		# Le devant du bloc est vers son +Z. Le nord est vers -Z.
		var d := Relief.direction(ou.x, ou.y)
		c.pieces.append([Blocs.nom(k), Transform3D(_base(d) * Basis(Vector3.UP, atan2(face.x, -face.y)), _point(c, d, altitude)), ROCHE_GROTTE, 0.0, PRAIRIE])
	for f in Grottes.filons(g):
		var i: int = f.rang
		var p := points[i]
		var droite := -Grottes.cap(g, i).orthogonal()
		var large := Grottes.LARGE_M * Grottes.bosse(g, i, 0 if f.cote > 0.0 else Grottes.TOUR / 2)
		poser.call(Blocs.PAROI + i % Blocs.PAROIS, Vector2(p.x, p.y) + droite * f.cote * large, p.z + Grottes.MILIEU_Y * Grottes.HAUT_M, -droite * f.cote)
	var b := points[Grottes.bouchon(g)]
	poser.call(Blocs.BOUCHON, Vector2(b.x, b.y), b.z, -Grottes.cap(g, Grottes.bouchon(g)))
	for i in 3:
		var q := points[points.size() - 9 + 2 * i]
		var cote := Grottes.cap(g, points.size() - 9 + 2 * i).orthogonal() * (1.0 if i % 2 else -1.0)
		poser.call(Blocs.NB + i, Vector2(q.x, q.y) + cote * 0.5 * g.salle_m, q.z, -cote)


# --- Se repérer ---

func _dedans(c: Cellule, ou: Vector2) -> bool:
	var d := Relief.direction(ou.x, ou.y)
	return Cube.trouver(d[0], d[1], d[2], NIVEAU) == c.id


func _au(c: Cellule, ou: Vector2, altitude: float) -> Vector3:
	return _point(c, Relief.direction(ou.x, ou.y), altitude)


static func _point(c: Cellule, d: PackedFloat64Array, altitude: float) -> Vector3:
	var r := c.rayon_m + altitude
	return Vector3(d[0] * r - c.centre.x_m, d[1] * r - c.centre.y_m, d[2] * r - c.centre.z_m)


## Le haut vers +Y, le nord vers -Z, comme le repère de l'atelier.
static func _base(d: PackedFloat64Array) -> Basis:
	return base_en(Vector3(d[0], d[1], d[2]))


static func base_en(haut: Vector3) -> Basis:
	var depart := Vector3(Relief.DEPART_X, Relief.DEPART_Y, Relief.DEPART_Z).normalized()
	if haut.dot(depart) < -0.999:
		return Basis(Quaternion(Vector3.UP, haut))
	return Basis(Quaternion(depart, haut)) * Basis(Quaternion(Vector3.UP, depart))


func _normale(d: PackedFloat64Array, h: float, base: Basis, pas: float) -> Vector3:
	var dx := _hauteur_a_cote(d, base.x, pas) - h
	var dz := _hauteur_a_cote(d, base.z, pas) - h
	return (base.y * pas - base.x * dx - base.z * dz).normalized()


func _hauteur_a_cote(d: PackedFloat64Array, sens: Vector3, pas: float) -> float:
	var x := d[0] + sens.x * pas / _relief.rayon_m
	var y := d[1] + sens.y * pas / _relief.rayon_m
	var z := d[2] + sens.z * pas / _relief.rayon_m
	var l := sqrt(x * x + y * y + z * z)
	return _relief.altitude_m(x / l, y / l, z / l)


## Les milieux d'un point, avec la prairie et la plage. Seulement ceux qui comptent.
func _parts(d: PackedFloat64Array, h: float) -> Dictionary:
	var liste := _relief.milieux_en(d[0], d[1], d[2], h)
	var plage := 0.0 if _relief.fiche else 1.0 - smoothstep(5.0, 9.0, h)
	var total := {}
	var reste := 1.0
	plage *= 1.0 - smoothstep(0.3, 0.6, liste[Archipel.MARAIS])
	for i in Archipel.NB:
		reste -= liste[i]
		var part := liste[i] * (1.0 if i == Archipel.GLACE else 1.0 - plage)
		if part > 0.03:
			total[i] = part
	if reste * (1.0 - plage) > 0.03:
		total[PRAIRIE] = reste * (1.0 - plage)
	if plage > 0.03:
		total[PLAGE] = plage
	return total


func _milieu_dominant(d: PackedFloat64Array, h: float) -> int:
	var parts := _parts(d, h)
	return parts.keys().reduce(func(a: int, b: int) -> int: return a if parts[a] >= parts[b] else b)


## Direction du point (u, v), de 0 à 1, dans la cellule.
static func _direction(id: Vector4i, u: float, v: float) -> PackedFloat64Array:
	var n: Vector3i = Cube.FACES[id.x % FINE][0]
	var a: Vector3i = Cube.FACES[id.x % FINE][1]
	var b: Vector3i = Cube.FACES[id.x % FINE][2]
	var cu := Cube.coordonnee(id.z + u, 1 << id.y)
	var cv := Cube.coordonnee(id.w + v, 1 << id.y)
	var x := n.x + cu * a.x + cv * b.x
	var y := n.y + cu * a.y + cv * b.y
	var z := n.z + cu * a.z + cv * b.z
	var l := sqrt(x * x + y * y + z * z)
	return PackedFloat64Array([x / l, y / l, z / l])
