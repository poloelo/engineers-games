extends RefCounted
## Les autres planètes : mêmes réglages, mêmes mondes, un sol continu, et rien qui se touche.

const Astres := preload("res://monde/astres.gd")
const Relief := preload("res://monde/relief.gd")
const Reglages := preload("res://monde/reglages.gd")
const Archipel := preload("res://monde/archipel.gd")
const Semis := preload("res://monde/semis.gd")
const Cube := preload("res://monde/cube.gd")


func _reliefs(graine: int) -> Array[Relief]:
	var r := Reglages.new(graine)
	var s := Astres.systeme(r)
	var liste: Array[Relief] = []
	for i in range(1, s.size()):
		liste.append(Relief.new(0, Astres.reglages_de(s[i], i, r), s[i]))
	return liste


func _direction(i: int, nb: int) -> PackedFloat64Array:
	var y := 1.0 - 2.0 * (i + 0.5) / nb
	var q := sqrt(1.0 - y * y)
	var angle := i * PI * (3.0 - sqrt(5.0))
	return PackedFloat64Array([q * cos(angle), y, q * sin(angle)])


## Visibles au-dessus de l'horizon de l'atelier, loin les unes des autres, même avec les plus grosses.
func test_places_dans_le_ciel() -> bool:
	var r := Reglages.new(8)
	for nom in ["feu_taille", "toxique_taille", "glace_taille"]:
		r.set(nom, Reglages.CURSEURS[nom][1])
	var s := Astres.systeme(r)
	for i in s.size():
		if i:
			var loin := sqrt(s[i].x_m ** 2 + s[i].y_m ** 2 + s[i].z_m ** 2)
			var hauteur := asin((s[i].y_m * Relief.DEPART_Y + s[i].z_m * Relief.DEPART_Z) / loin)
			if hauteur < deg_to_rad(15.0):
				return false
		for j in i:
			var d := sqrt((s[i].x_m - s[j].x_m) ** 2 + (s[i].y_m - s[j].y_m) ** 2 + (s[i].z_m - s[j].z_m) ** 2)
			if d < 2.0 * (s[i].rayon_m + s[j].rayon_m):
				return false
	return true


func test_meme_graine_memes_planetes() -> bool:
	var a := _reliefs(21)
	var b := _reliefs(21)
	var c := _reliefs(22)
	var autres := 0
	for k in a.size():
		for i in 200:
			var d := _direction(i, 200)
			if a[k].altitude_m(d[0], d[1], d[2]) != b[k].altitude_m(d[0], d[1], d[2]):
				return false
			autres += int(a[k].altitude_m(d[0], d[1], d[2]) != c[k].altitude_m(d[0], d[1], d[2]))
	return autres > 400


## D'un millimètre à l'autre, le sol ne saute pas. Une paroi à pic monte d'environ deux centimètres.
func test_sol_continu() -> bool:
	var ok := true
	for relief in _reliefs(8):
		var pire := 0.0
		for i in 1500:
			var d := _direction(i, 1500)
			var e := 0.001 / relief.rayon_m
			var x := d[0] + 0.6 * e
			var y := d[1] - 0.8 * e
			var l := sqrt(x * x + y * y + d[2] * d[2])
			pire = maxf(pire, absf(relief.altitude_m(x / l, y / l, d[2] / l) - relief.altitude_m(d[0], d[1], d[2])))
		print("  %s : au pire %.4f m sur 1 mm" % [relief.fiche.nom, pire])
		ok = pire < 0.03 and ok
	return ok


## Chacune a ses milieux, et rien que les siens. La glace n'a pas de mer liquide.
func test_chacune_son_caractere() -> bool:
	for relief in _reliefs(1234):
		var vus := {}
		for i in 3000:
			var d := _direction(i, 3000)
			var h := relief.altitude_m(d[0], d[1], d[2])
			if relief.fiche.mer == Astres.Mer.GLACE and h < 0.0:
				print("  de l'eau sous la banquise : %.2f m" % h)
				return false
			if h > 2.0:
				var parts := relief.milieux_en(d[0], d[1], d[2], h)
				var total := 0.0
				for m in Archipel.NB:
					total += parts[m]
					if parts[m] > 0.5:
						vus[m] = vus.get(m, 0) + 1
				if absf(total - 1.0) > 1e-4:
					return false
		for m: int in vus:
			if m not in relief.fiche.milieux:
				return false
		if vus.size() < 2:
			return false
	return true


## La même maille de sol partout, un sommet par mètre environ, et du décor sur chaque planète.
func test_maille_et_decor() -> bool:
	for relief in _reliefs(8):
		var maille := 0.5 * PI * relief.rayon_m / (1 << relief.niveau_fin) / 32.0
		if maille < 0.6 or maille > 1.4:
			return false
		var semis := Semis.new(relief)
		var nb := 0
		for i in 60:
			var d := _direction(i, 60)
			nb += semis.semer(Cube.trouver(d[0], d[1], d[2], Semis.NIVEAU + relief.niveau_fin - 13)).pieces.size()
		print("  %s : %d pièces de décor dans 60 cellules" % [relief.fiche.nom, nb])
		if nb < 60:
			return false
	return true
