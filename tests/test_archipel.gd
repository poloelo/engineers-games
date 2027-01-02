extends RefCounted
## L'île de départ : hauteurs, chemin, et ce qu'on voit ou non par-dessus l'horizon.

const Archipel := preload("res://monde/archipel.gd")
const Relief := preload("res://monde/relief.gd")

const OEIL_M := 1.7

var _relief := Relief.new()


func _sol_m(est: float, nord: float) -> float:
	var d := Relief.direction(est, nord)
	return _relief.altitude_m(d[0], d[1], d[2])


func _entre(nom: String, valeur: float, mini_: float, maxi_: float) -> bool:
	if valeur >= mini_ and valeur <= maxi_:
		return true
	print("  %s : %.2f, attendu entre %.2f et %.2f" % [nom, valeur, mini_, maxi_])
	return false


## Position d'un point dans le plan vertical du regard : distance x et hauteur y, sur une planète ronde.
func _vers(depart_m: float, distance_m: float, altitude_m: float) -> float:
	var angle := distance_m / Relief.RAYON_M
	var r := Relief.RAYON_M + altitude_m
	return atan2(r * cos(angle) - Relief.RAYON_M - depart_m, r * sin(angle))


## Partie de la deuxième île qui dépasse de tout ce qu'il y a devant, en degrés.
func _ile2_visible_deg(oeil: Vector2) -> float:
	var h := _sol_m(oeil.x, oeil.y) + OEIL_M
	var mieux := 0.0
	for k in range(-12, 13):  # plusieurs directions, d'un bord de l'île à l'autre
		var cote := (_relief.archipel.ile2 - oeil).orthogonal().normalized()
		var but := _relief.archipel.ile2 + cote * k * 100.0
		var total := but.distance_to(oeil) + 1500.0
		var sens := (but - oeil).normalized()
		var devant := -INF
		var ile := -INF
		var d := 3.0
		while d < total:
			var p := oeil + sens * d
			var angle := _vers(h, d, maxf(0.0, _sol_m(p.x, p.y)))
			if p.distance_to(_relief.archipel.ile2) < Archipel.ILE2_RAYON_M:
				ile = maxf(ile, angle)
			else:
				devant = maxf(devant, angle)
			d += maxf(3.0, 0.01 * d)
		mieux = maxf(mieux, rad_to_deg(ile - devant))
	return mieux


func test_horizon_calcule_a_la_main() -> bool:
	# Œil à 2 m : horizon à racine(2 x 127324 x 2) = 713,7 m. Un sommet de 300 m se cache
	# 8740,4 m plus loin. Total : 9,45 km, moins que les 19 km de la deuxième île.
	var horizon := sqrt(2.0 * Relief.RAYON_M * 2.0) + sqrt(2.0 * Relief.RAYON_M * Archipel.ILE2_HAUT_M)
	# De 1000 m : 15 957 + 8740 = 24,7 km, plus que 19 km et le recul du sommet.
	var du_sommet := sqrt(2.0 * Relief.RAYON_M * 1000.0) + sqrt(2.0 * Relief.RAYON_M * Archipel.ILE2_HAUT_M)
	return (_entre("distance de l'île 2", _relief.archipel.ile2.length(), 18900.0, 19100.0)
			and _entre("portée de la plage", horizon, 9444.0, 9464.0)
			and _entre("portée du sommet", du_sommet, 24682.0, 24712.0))


func test_ile2_invisible_de_la_plage() -> bool:
	for est in [-600.0, 0.0, 600.0, 1200.0]:
		var nord := -1500.0
		while _sol_m(est, nord) > 1.5:
			nord -= 5.0
		if not _entre("île 2 vue de la plage (°)", _ile2_visible_deg(Vector2(est, nord)), 0.0, 0.0):
			return false
	return true


func test_ile2_visible_du_sommet() -> bool:
	return _entre("île 2 vue du sommet (°)", _ile2_visible_deg(_relief.archipel.sommet), 0.4, 0.8)


func test_hauteurs_de_l_ile() -> bool:
	var ok := _entre("plaine", _sol_m(0.0, 0.0), 29.0, 31.0)
	ok = _entre("montagne", _sol_m(_relief.archipel.sommet.x, _relief.archipel.sommet.y), 950.0, 1050.0) and ok
	var plus_haut := 0.0
	var lagon := 0.0
	for i in 40:
		var angle := TAU * i / 40.0
		var p := _relief.archipel.ile2 + Vector2.from_angle(angle) * 800.0
		plus_haut = maxf(plus_haut, _sol_m(p.x, p.y))
		var q := Vector2(sin(_relief.archipel.lagon_azimut), cos(_relief.archipel.lagon_azimut)) * (3150.0 + 10.0 * i)
		lagon = minf(lagon, _sol_m(q.x, q.y))
	ok = _entre("deuxième île", plus_haut, 270.0, 330.0) and ok
	ok = _entre("fond du lagon", lagon, -6.0, -2.0) and ok
	for piton in _relief.archipel.pitons:
		ok = _entre("piton", _sol_m(piton.x, piton.y), 0.8 * piton.z, 1.25 * piton.z) and ok
		ok = _entre("mer autour du piton", _sol_m(piton.x + 2.0 * piton.w, piton.y), -200.0, -5.0) and ok
	return ok


## Le chemin se monte à pied : jamais plus de 22 degrés, et le sol le suit vraiment.
func test_chemin_praticable_jusqu_au_sommet() -> bool:
	var chemin := _relief.archipel.chemin
	var ok := _entre("haut du chemin", chemin[0].z, 950.0, 1050.0)
	ok = _entre("bas du chemin", chemin[-1].z, 28.0, 34.0) and ok
	var pire := 0.0
	var devers := 0.0
	for i in chemin.size() - 1:
		var a := Vector2(chemin[i].x, chemin[i].y)
		var b := Vector2(chemin[i + 1].x, chemin[i + 1].y)
		pire = maxf(pire, absf(_sol_m(a.x, a.y) - _sol_m(b.x, b.y)) / a.distance_to(b))
		var cote := (b - a).orthogonal().normalized() * 1.5
		devers = maxf(devers, absf(_sol_m(a.x + cote.x, a.y + cote.y) - _sol_m(a.x - cote.x, a.y - cote.y)) / 3.0)
	return _entre("pente du chemin", pire, 0.0, tan(deg_to_rad(22.0))) and _entre("dévers", devers, 0.0, tan(deg_to_rad(22.0))) and ok
