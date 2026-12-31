extends RefCounted
## Les formes dessinées autour du départ : l'île, sa montagne, son chemin, les pitons, la deuxième île.
## Tout est en mètres, dans un plan posé au départ : est vers la droite, nord vers le haut.
## Le bruit, ajouté par monde/relief.gd, ne donne que l'irrégularité.

const RAYON_M := 30000.0  # au-delà, le reste de la planète revient peu à peu
const RACCORD_M := 48000.0
const FOND_M := -150.0

const PLAINE_M := 30.0
const SOMMET := Vector2(350.0, 1450.0)
const PLAGE_AZIMUT := 2.9  # radians depuis le nord, vers l'est : sud-sud-est
const LAGON_AZIMUT := 2.25  # sud-est
const RECIF_M := 1000.0  # distance du récif à la côte

const ILE2 := Vector2(9500.0, -19800.0)  # à 22 km
const ILE2_RAYON_M := 1300.0
const ILE2_HAUT_M := 300.0

## Pitons en mer : est, nord, hauteur, rayon. Ils mènent l'œil vers la deuxième île.
const PITONS: Array[Vector4] = [
	Vector4(700.0, -4300.0, 95.0, 65.0),
	Vector4(1500.0, -4900.0, 150.0, 85.0),
	Vector4(1250.0, -5350.0, 60.0, 45.0),
	Vector4(3300.0, -8200.0, 190.0, 110.0),
	Vector4(4600.0, -10400.0, 120.0, 75.0),
	Vector4(6400.0, -14200.0, 170.0, 100.0),
]

## Le rocher de la lumière, à 700 m devant la plage : une bosse où un bateau peut s'échouer.
const PHARE := Vector2(797.0, -3235.0)
const PHARE_RAYON_M := 45.0
const PHARE_HAUT_M := 14.0

const CHEMIN_PENTE := 0.27  # 15 degrés
const CHEMIN_PENTE_MAX := 0.33
const CHEMIN_PAS_M := 8.0
const CHEMIN_LARGE_M := 4.0  # demi-largeur plate
const CHEMIN_BORD_M := 24.0  # au-delà, le relief n'est plus touché
const MAILLE_M := 50.0

## Du sommet à l'atelier : est, nord, altitude.
var chemin := PackedVector3Array()

var _segments: Dictionary[Vector2i, PackedInt32Array] = {}  ## Bouts de chemin proches de chaque maille.


## Altitude des grandes formes, sans bruit ni chemin.
## grain : petit décalage donné par le bruit, pour que côtes et arêtes ne soient pas lisses.
## large : le même, en plus étalé, pour les caps et les criques.
func forme_m(est: float, nord: float, grain := 0.0, large := 0.0) -> float:
	var r := sqrt(est * est + nord * nord)
	var altitude := FOND_M
	if r < 6500.0:
		altitude = _ile_m(est, nord, r, grain, large)
	for piton in PITONS:
		var ecart := Vector2(est - piton.x, nord - piton.y).length() + 0.25 * grain
		if ecart < 3.0 * piton.w:
			# Un socle sous l'eau, puis une colonne presque verticale au dos bombé.
			var socle := lerpf(-12.0, FOND_M, smoothstep(piton.w, 3.0 * piton.w, ecart))
			var dos := piton.z * (1.0 - 0.35 * pow(minf(ecart / piton.w, 1.0), 2.0))
			altitude = maxf(altitude, lerpf(dos, socle, smoothstep(0.72 * piton.w, piton.w, ecart)))
	var vers_phare := Vector2(est, nord).distance_to(PHARE)
	if vers_phare < 200.0:
		altitude = maxf(altitude, PHARE_HAUT_M * (1.0 - pow(vers_phare / PHARE_RAYON_M, 2.0)))
	var vers_ile2 := Vector2(est, nord) - ILE2
	if vers_ile2.length() < 3.0 * ILE2_RAYON_M:
		altitude = maxf(altitude, _ile2_m(vers_ile2, grain))
	return altitude


func _ile_m(est: float, nord: float, r: float, grain: float, large: float) -> float:
	var azimut := atan2(est, nord)
	var plage := _secteur(azimut, PLAGE_AZIMUT, 0.75, 0.25)
	var lagon := _secteur(azimut, LAGON_AZIMUT, 0.5, 0.25)
	# Contour : une baie devant la plage, un cap à l'ouest d'elle, une crique au nord-ouest.
	var cote := 3000.0 - 380.0 * _bosse(azimut, PLAGE_AZIMUT, 0.5) + 320.0 * _bosse(azimut, 3.95, 0.3)
	cote += 350.0 * _bosse(azimut, 1.35, 0.22) - 520.0 * _bosse(azimut, 5.15, 0.2) + 300.0 * _bosse(azimut, 5.75, 0.16)
	cote -= 260.0 * _bosse(azimut, 0.75, 0.18)
	var d := cote - r + (1.3 * grain + large) * lerpf(1.0, 0.3, plage)  # vers l'intérieur

	var falaise := 0.0
	var sable := 0.0
	# Falaises de 40 à 160 m : hautes au nord-ouest et à l'est, basses entre les deux.
	var rebord := 45.0 + 75.0 * _bosse(azimut, 5.6, 0.4) + 60.0 * _bosse(azimut, 1.35, 0.3) + 0.2 * large
	if d > 0.0:
		# Le terrain remonte vers le bord, puis tombe d'un coup.
		falaise = smoothstep(0.0, 45.0, d) * (PLAINE_M + rebord * (1.0 - smoothstep(60.0, 1200.0, d)))
		sable = 2.5 * minf(d / 70.0, 1.0) + (PLAINE_M - 2.5) * smoothstep(90.0, 1000.0, d)
	else:
		falaise = -40.0 * smoothstep(0.0, 70.0, -d) + (FOND_M + 40.0) * smoothstep(200.0, 1600.0, -d)
		var ouvert := -0.035 * minf(-d, 700.0) + (FOND_M + 24.5) * smoothstep(600.0, 2400.0, -d)
		var ferme := -3.2 * smoothstep(0.0, 160.0, -d) + 3.0 * (1.0 - smoothstep(0.0, 130.0, absf(-d - RECIF_M)))
		ferme += (FOND_M + 3.2) * smoothstep(RECIF_M + 60.0, RECIF_M + 900.0, -d)
		sable = lerpf(ouvert, ferme, lagon)
	return lerpf(falaise, sable, plage) + _montagne_m(est, nord, grain) * smoothstep(0.0, 220.0, d)


## Un large pied, une épaule vers 500 m, puis une tour décalée : une silhouette qui ne se confond pas.
func _montagne_m(est: float, nord: float, grain: float) -> float:
	var dx := est - SOMMET.x
	var dn := nord - SOMMET.y
	var r := sqrt(dx * dx + dn * dn)
	if r > 2600.0:
		return 0.0
	var azimut := atan2(dx, dn)
	# Trois crêtes : la montagne descend moins vite dans ces directions.
	var crete := 0.30 * _bosse(azimut, 2.2, 0.35) + 0.22 * _bosse(azimut, 4.4, 0.3) + 0.2 * _bosse(azimut, 0.4, 0.3)
	crete *= smoothstep(80.0, 700.0, r)
	var pied := maxf(0.0, 1.0 - (r * (1.0 - crete) + 0.8 * grain) / 1500.0)
	pied = pow(pied, 1.6)
	# La face ouest de la tour est plus raide.
	var tour := r * (1.0 + 0.35 * _bosse(azimut, 4.9, 0.6)) + 1.2 * grain * smoothstep(20.0, 200.0, r)
	# Une deuxième pointe, plus basse, au nord-ouest.
	var pointe := Vector2(dx + 520.0, dn - 330.0).length() + 0.9 * grain
	return 510.0 * pied + maxf(460.0 * (1.0 - smoothstep(30.0, 560.0, tour)), 330.0 * (1.0 - smoothstep(20.0, 330.0, pointe)))


## Une plaque penchée : pente douce au nord-ouest, falaise au sud-est.
func _ile2_m(p: Vector2, grain: float) -> float:
	var r := p.length() + grain
	var penche := clampf(0.5 + 0.5 * p.dot(Vector2(0.6, -0.8)) / (0.7 * ILE2_RAYON_M), 0.0, 1.0)
	var dessus := lerpf(6.0, ILE2_HAUT_M, penche * penche * (3.0 - 2.0 * penche))
	var bord := lerpf(500.0, 90.0, penche)
	var terre := 1.0 - smoothstep(ILE2_RAYON_M - bord, ILE2_RAYON_M, r)
	return lerpf(lerpf(-25.0, FOND_M, smoothstep(ILE2_RAYON_M, 2.8 * ILE2_RAYON_M, r)), dessus, terre)


## Taille aplanie du chemin. Renvoie l'altitude corrigée.
func tailler_m(est: float, nord: float, altitude: float) -> float:
	var maille := Vector2i(floori(est / MAILLE_M), floori(nord / MAILLE_M))
	if maille not in _segments:
		return altitude
	var proche := INF
	var somme := 0.0
	var poids := 0.0
	for i in _segments[maille]:
		var a := chemin[i]
		var b := chemin[i + 1]
		var ux: float = b.x - a.x
		var uy: float = b.y - a.y
		var t := clampf(((est - a.x) * ux + (nord - a.y) * uy) / (ux * ux + uy * uy), 0.0, 1.0)
		var ex := est - a.x - t * ux
		var ey := nord - a.y - t * uy
		var ecart := sqrt(ex * ex + ey * ey)
		if ecart < CHEMIN_BORD_M:
			# Moyenne et non plus proche : sinon le sol sauterait entre deux lacets.
			var p := pow((1.0 - ecart / CHEMIN_BORD_M), 2.0) / (ecart * ecart + 1.0)
			somme += p * lerpf(a.z, b.z, t)
			poids += p
			proche = minf(proche, ecart)
	if poids <= 0.0:
		return altitude
	return lerpf(somme / poids, altitude, smoothstep(CHEMIN_LARGE_M, CHEMIN_BORD_M, proche))


## Le chemin descend du sommet à pente constante, en lacets sur la face sud, celle qu'on voit de l'atelier.
## altitude_en : altitude du sol sans chemin, pour un point (est, nord).
func tracer_chemin(altitude_en: Callable) -> void:
	var p := SOMMET
	var cap := Vector2(0.0, -1.0)
	var sens := 1.0
	var points := PackedVector2Array([p])
	for i in 2000:
		var h: float = altitude_en.call(p.x, p.y)
		if h < PLAINE_M + 14.0:
			break
		var descente := -Vector2(altitude_en.call(p.x + 15.0, p.y) - altitude_en.call(p.x - 15.0, p.y),
				altitude_en.call(p.x, p.y + 15.0) - altitude_en.call(p.x, p.y - 15.0)) / 30.0
		var pente := descente.length()
		if pente > 1e-3:
			descente /= pente
		else:
			descente = Vector2(0.0, -1.0)
		var ecart_sud := wrapf(atan2(p.x - SOMMET.x, p.y - SOMMET.y) - 3.0, -PI, PI)
		var r := p.distance_to(SOMMET)
		if r > 60.0 and ecart_sud * sens > lerpf(1.0, 0.45, smoothstep(200.0, 1000.0, r)):
			sens = -sens
		var part := minf(1.0, CHEMIN_PENTE / maxf(pente, 1e-3))
		# Azimut croissant : on tourne vers la gauche en regardant vers le bas.
		var travers := Vector2(descente.y, -descente.x) * sens
		var voulu := descente * part + travers * sqrt(1.0 - part * part)
		cap = cap.rotated(clampf(cap.angle_to(voulu), -1.2, 1.2))
		p += cap * CHEMIN_PAS_M
		points.append(p)
	# Dans la plaine, jusqu'à côté de l'atelier.
	var bas := p
	var arrivee := Vector2(14.0, 26.0)
	var nb := ceili(bas.distance_to(arrivee) / CHEMIN_PAS_M)
	var cote := (arrivee - bas).orthogonal().normalized()
	for i in range(1, nb + 1):
		var t := float(i) / nb
		points.append(bas.lerp(arrivee, t) + cote * 45.0 * sin(TAU * t) * sin(PI * t))
	var hauteurs := PackedFloat64Array()
	for q in points:
		hauteurs.append(altitude_en.call(q.x, q.y))
	var lisses := PackedFloat64Array()
	for i in points.size():
		var moyenne := 0.0
		var n := mini(12, mini(i, points.size() - 1 - i))
		for k in range(-n, n + 1):
			moyenne += hauteurs[i + k]
		lisses.append(moyenne / (2 * n + 1))
	# Là où ça reste trop raide, dans les lacets : le haut baisse et le bas monte d'autant.
	for passe in 300:
		for i in points.size() - 1:
			var permis := CHEMIN_PENTE_MAX * points[i].distance_to(points[i + 1])
			var trop := absf(lisses[i] - lisses[i + 1]) - permis
			if trop > 0.0:
				var part := 0.5 * trop * signf(lisses[i] - lisses[i + 1])
				lisses[i] -= part
				lisses[i + 1] += part
	for i in points.size():
		chemin.append(Vector3(points[i].x, points[i].y, lisses[i]))
	for i in chemin.size() - 1:
		var a := chemin[i]
		for x in range(floori((a.x - 34.0) / MAILLE_M), floori((a.x + 34.0) / MAILLE_M) + 1):
			for y in range(floori((a.y - 34.0) / MAILLE_M), floori((a.y + 34.0) / MAILLE_M) + 1):
				var maille := Vector2i(x, y)
				var liste: PackedInt32Array = _segments.get(maille, PackedInt32Array())
				liste.append(i)
				_segments[maille] = liste


## 1 dans le secteur, 0 en dehors, avec un passage doux.
static func _secteur(azimut: float, centre: float, demi: float, doux: float) -> float:
	return 1.0 - smoothstep(demi, demi + doux, absf(wrapf(azimut - centre, -PI, PI)))


static func _bosse(azimut: float, centre: float, large: float) -> float:
	var e := wrapf(azimut - centre, -PI, PI) / large
	return exp(-e * e)
