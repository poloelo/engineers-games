extends RefCounted
## Les grandes formes autour du départ : l'île, sa montagne, ses chemins, et les autres terres.
## Tout est tiré au hasard à partir de la graine, selon des règles qui gardent chaque monde jouable :
## une plage et sa cale, un rocher à 700 m devant, une montagne qu'on gravit, tous les milieux accessibles.
## Tout est en mètres, dans un plan posé au départ : est vers la droite, nord vers le haut.
## Un azimut se compte depuis le nord, vers l'est.
## Le bruit, ajouté par monde/relief.gd, ne donne que l'irrégularité.

const Reglages := preload("res://monde/reglages.gd")

## Parts d'un lieu, de 0 à 1. Ce qui manque pour faire 1 est de la prairie.
enum { FORET, ROUGE, CIEL, FEU, GLACE, NB }

const RAYON_M := 30000.0  # au-delà, le reste de la planète revient peu à peu
const RACCORD_M := 48000.0
const FOND_M := -150.0

const ILE_M := 3000.0
const PLAINE_M := 30.0
const SOMMET_A_M := 1490.0  # de l'atelier au sommet
const RECIF_M := 1000.0  # distance du récif à la côte

const ILE2_A_M := 22000.0
const ILE2_RAYON_M := 1300.0
const ILE2_HAUT_M := 300.0

## Pitons en mer, le long de la route vers la deuxième île : distance, écart, hauteur, rayon.
const FILE_DE_PITONS: Array[Vector4] = [
	Vector4(4200.0, 1200.0, 95.0, 65.0),
	Vector4(5050.0, 750.0, 150.0, 85.0),
	Vector4(5380.0, 1180.0, 60.0, 45.0),
	Vector4(8820.0, 560.0, 190.0, 110.0),
	Vector4(11370.0, 340.0, 120.0, 75.0),
	Vector4(15570.0, 340.0, 170.0, 100.0),
]

const PHARE_RAYON_M := 45.0
const PHARE_HAUT_M := 14.0
const PHARE_A_M := 3332.0

const VOLCAN_HAUT_M := 640.0
const CRATERE_M := 210.0  # rayon
const LAC_DE_LAVE_M := 540.0  # altitude
const LAC_M := 230.0  # rayon du lac de la forêt, au niveau de la mer

const CHEMIN_PENTE := 0.27  # 15 degrés
const CHEMIN_PENTE_MAX := 0.33
const CHEMIN_PAS_M := 8.0
const CHEMIN_LARGE_M := 4.0  # demi-largeur plate
const CHEMIN_BORD_M := 24.0  # au-delà, le relief n'est plus touché
const MAILLE_M := 50.0

var sommet := Vector2.ZERO
var plage_azimut := 0.0
var lagon_azimut := 0.0
var rivage := Vector2.ZERO  ## Direction de la plage.
var cale := Vector2.ZERO  ## Où l'on construit le bateau, au bord de l'eau.
var cote_m := 0.0  ## Distance de l'atelier à l'eau, devant la plage.
var phare := Vector2.ZERO  ## Le rocher de la lumière : une bosse où un bateau peut s'échouer.
var ile2 := Vector2.ZERO
var pitons: Array[Vector4] = []  ## est, nord, hauteur, rayon
var lacs: Array[Vector2] = []
var regions: Array[Dictionary] = []  ## Sur l'île : {milieu, ou, rayon}
var terres: Array[Dictionary] = []  ## Au large : {milieu, ou, rayon, haut, falaise, phase}

## Du sommet à l'atelier : est, nord, altitude.
var chemin := PackedVector3Array()
## Tous les chemins, celui du sommet en premier.
var traces: Array[PackedVector3Array] = []

var _caps: Array[Vector3] = []  ## Avancées et criques de la côte : longueur, azimut, largeur.
var _sentiers: Array[PackedVector2Array] = []

var _segments: Dictionary[Vector2i, PackedInt32Array] = {}  ## Bouts de chemin proches de chaque maille.
var _points := PackedVector3Array()  ## Tous les chemins bout à bout.


func _init(reglages: Reglages) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(reglages.graine)
	plage_azimut = hasard.randf_range(-PI, PI)
	lagon_azimut = plage_azimut + 0.65 * (1.0 if hasard.randf() < 0.5 else -1.0)
	rivage = vers(plage_azimut)
	phare = rivage * PHARE_A_M
	sommet = vers(plage_azimut + PI + hasard.randf_range(-1.1, 1.1)) * SOMMET_A_M
	var ile2_azimut := plage_azimut + hasard.randf_range(-0.25, 0.25)
	ile2 = vers(ile2_azimut) * ILE2_A_M
	var cote := 1.0 if hasard.randf() < 0.5 else -1.0
	for p in FILE_DE_PITONS:
		var ou := vers(ile2_azimut) * p.x + vers(ile2_azimut + PI / 2.0) * p.y * cote
		pitons.append(Vector4(ou.x, ou.y, p.z, p.w))
	for i in 6:
		var azimut := plage_azimut + 0.95 + (TAU - 1.9) * (i + hasard.randf_range(0.2, 0.8)) / 6.0
		_caps.append(Vector3(hasard.randf_range(200.0, 420.0) * (1.0 if i % 2 else -1.0), azimut, hasard.randf_range(0.15, 0.3)))
	_tirer_regions(hasard, reglages)
	_tirer_terres(hasard, reglages, ile2_azimut)


static func vers(azimut: float) -> Vector2:
	return Vector2(sin(azimut), cos(azimut))


## Quatre ou cinq milieux autour de la plaine, jamais devant la plage.
func _tirer_regions(hasard: RandomNumberGenerator, reglages: Reglages) -> void:
	var milieux := [FORET, ROUGE, CIEL]
	if reglages.hostile > 0.2:
		milieux.append(FEU)
	while milieux.size() < 4 or (milieux.size() < 5 and hasard.randf() < 0.5):
		milieux.append([FORET, ROUGE, CIEL][hasard.randi_range(0, 2)])
	_melanger(milieux, hasard)
	for i in milieux.size():
		var azimut := plage_azimut + 0.75 + (TAU - 1.5) * (i + hasard.randf_range(0.35, 0.65)) / milieux.size()
		var rayon := hasard.randf_range(1080.0, 1320.0) * reglages.milieux * sqrt(4.0 / milieux.size())
		var ou := vers(azimut) * hasard.randf_range(1750.0, 2050.0)
		regions.append({"milieu": milieux[i], "ou": ou, "rayon": rayon})
		if milieux[i] == FORET and ou.distance_to(sommet) > 1100.0:
			lacs.append(ou)
		# Un sentier mène au cœur de chaque milieu. Il contourne la montagne.
		var passages := PackedVector2Array([vers(azimut) * 30.0, vers(azimut) * 260.0])
		var devant := wrapf(azimut - sommet_azimut(), -PI, PI)
		if absf(devant) < 0.8:
			passages.append(vers(sommet_azimut() + 0.95 * (1.0 if devant >= 0.0 else -1.0)) * 1350.0)
		else:
			for k in [0.33, 0.66]:
				passages.append(vers(azimut) * ou.length() * k + vers(azimut + PI / 2.0) * hasard.randf_range(-170.0, 170.0))
		passages.append(ou - vers(azimut) * 0.25 * rayon)
		_sentiers.append(passages)


## Au large, une terre de chaque milieu : elles se partagent l'horizon sans se toucher.
func _tirer_terres(hasard: RandomNumberGenerator, reglages: Reglages, ile2_azimut: float) -> void:
	var tirees: Array = [
		{"milieu": ROUGE, "rayon": hasard.randf_range(6900.0, 7900.0), "haut": 55.0, "falaise": 55.0},
		{"milieu": GLACE, "rayon": hasard.randf_range(4200.0, 5200.0), "haut": 540.0, "falaise": 220.0},
		{"milieu": FORET, "rayon": hasard.randf_range(2800.0, 3900.0), "haut": 45.0, "falaise": 35.0},
		{"milieu": CIEL, "rayon": hasard.randf_range(2500.0, 3300.0), "haut": 35.0, "falaise": 30.0},
	]
	if reglages.hostile > 0.2:
		tirees.append({"milieu": FEU, "rayon": hasard.randf_range(3000.0, 3700.0), "haut": 60.0, "falaise": 35.0})
	_melanger(tirees, hasard)
	var occupe := 0.9  # la route de la deuxième île reste ouverte
	for t: Dictionary in tirees:
		t.loin = 1.2 * ILE_M + 1.2 * t.rayon + hasard.randf_range(2600.0, 3800.0)
		t.demi = asin(1.17 * t.rayon / t.loin)
		occupe += 2.0 * t.demi
	var libre := maxf(0.0, TAU - occupe) / (tirees.size() + 1)
	var azimut := ile2_azimut + 0.45 + libre * hasard.randf_range(0.3, 1.0)
	for t: Dictionary in tirees:
		azimut += t.demi
		terres.append({"milieu": t.milieu, "ou": vers(azimut) * t.loin, "rayon": t.rayon, "haut": t.haut,
				"falaise": t.falaise, "phase": hasard.randf_range(0.0, TAU)})
		azimut += t.demi + libre


func sommet_azimut() -> float:
	return atan2(sommet.x, sommet.y)


static func _melanger(liste: Array, hasard: RandomNumberGenerator) -> void:
	for i in range(liste.size() - 1, 0, -1):
		var j := hasard.randi_range(0, i)
		var x: Variant = liste[i]
		liste[i] = liste[j]
		liste[j] = x


## Altitude des grandes formes, sans bruit ni chemin.
## grain : petit décalage donné par le bruit, pour que côtes et arêtes ne soient pas lisses.
## large : le même, en plus étalé, pour les caps et les criques.
func forme_m(est: float, nord: float, grain := 0.0, large := 0.0) -> float:
	var r := sqrt(est * est + nord * nord)
	var altitude := FOND_M
	if r < 6500.0:
		altitude = _ile_m(est, nord, r, grain, large)
	for piton in pitons:
		var ecart := Vector2(est - piton.x, nord - piton.y).length() + 0.25 * grain
		if ecart < 3.0 * piton.w:
			# Un socle sous l'eau, puis une colonne presque verticale au dos bombé.
			var socle := lerpf(-12.0, FOND_M, smoothstep(piton.w, 3.0 * piton.w, ecart))
			var dos := piton.z * (1.0 - 0.35 * pow(minf(ecart / piton.w, 1.0), 2.0))
			altitude = maxf(altitude, lerpf(dos, socle, smoothstep(0.72 * piton.w, piton.w, ecart)))
	var vers_phare := Vector2(est, nord).distance_to(phare)
	if vers_phare < 200.0:
		altitude = maxf(altitude, PHARE_HAUT_M * (1.0 - pow(vers_phare / PHARE_RAYON_M, 2.0)))
	var vers_ile2 := Vector2(est, nord) - ile2
	if vers_ile2.length() < 3.0 * ILE2_RAYON_M:
		altitude = maxf(altitude, _ile2_m(vers_ile2, grain))
	for terre in terres:
		altitude = maxf(altitude, _terre_m(est, nord, terre, grain, large))
	return altitude


## Un plateau bordé de falaises, avec des anses où le sol descend doucement jusqu'à l'eau.
func _terre_m(est: float, nord: float, terre: Dictionary, grain: float, large: float) -> float:
	var e := Vector2(est, nord) - (terre.ou as Vector2)
	var r := e.length()
	var rayon: float = terre.rayon
	if r > rayon + 3500.0:
		return -INF
	var azimut := atan2(e.x, e.y) + (terre.phase as float)
	var haut: float = terre.haut
	var falaise: float = terre.falaise
	var bord := rayon * (1.0 + 0.10 * sin(3.0 * azimut + 1.0) + 0.05 * sin(5.0 * azimut + 0.4) + 0.02 * sin(11.0 * azimut))
	var d := bord - r + 1.3 * grain + 1.2 * large
	if d < 0.0:
		return -14.0 * smoothstep(0.0, 120.0, -d) + (FOND_M + 14.0) * smoothstep(250.0, 2200.0, -d)
	# Cinq anses : là, pas de falaise, une plage puis une pente qu'on monte à pied.
	var anse := smoothstep(0.45, 0.8, sin(5.0 * azimut + 1.9))
	var abrupt := falaise * smoothstep(0.0, 40.0, d) + (haut - falaise) * smoothstep(40.0, 1400.0, d)
	var doux := 2.5 * minf(d / 60.0, 1.0) + (haut - 2.5) * smoothstep(60.0, 400.0 + 4.5 * haut, d)
	var sol := lerpf(abrupt, doux, anse)
	if terre.milieu == FEU:
		sol += _volcan_m(e, r, haut, grain)
	return sol


## Un cône qui se creuse vers le haut, puis un cratère au bord ébréché.
func _volcan_m(e: Vector2, r: float, bas: float, grain: float) -> float:
	var cone := maxf(0.0, 1.0 - (r + 0.4 * grain) / 2300.0)
	var haut := VOLCAN_HAUT_M * 1.28 * pow(cone, 1.7)
	haut = minf(haut, VOLCAN_HAUT_M - 95.0 * _bosse(atan2(e.x, e.y), plage_azimut, 0.25) + 0.25 * grain)
	return lerpf(LAC_DE_LAVE_M - 8.0 - bas, haut, smoothstep(CRATERE_M - 50.0, CRATERE_M + 45.0, r + 0.25 * grain))


func _ile_m(est: float, nord: float, r: float, grain: float, large: float) -> float:
	var azimut := atan2(est, nord)
	var plage := secteur(azimut, plage_azimut, 0.75, 0.25)
	var lagon := secteur(azimut, lagon_azimut, 0.5, 0.25)
	# Contour : une baie devant la plage, puis des caps et des criques.
	var cote := ILE_M - 380.0 * _bosse(azimut, plage_azimut, 0.5)
	for cap in _caps:
		cote += cap.x * _bosse(azimut, cap.y, cap.z)
	var d := cote - r + (1.3 * grain + large) * lerpf(1.0, 0.3, plage)  # vers l'intérieur

	var falaise := 0.0
	var sable := 0.0
	# Falaises de 40 à 160 m : hautes par endroits, basses entre les deux.
	var rebord := 45.0 + 75.0 * _bosse(azimut, _caps[1].y, 0.4) + 60.0 * _bosse(azimut, _caps[4].y, 0.3) + 0.2 * large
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
	var sol := lerpf(falaise, sable, plage) + montagne_m(est, nord, grain) * smoothstep(0.0, 220.0, d)
	for lac in lacs:
		var vers_lac := Vector2(est, nord).distance_to(lac) + 0.8 * grain
		if vers_lac < 2.2 * LAC_M:
			sol = lerpf(-9.0, sol, smoothstep(0.55 * LAC_M, 2.2 * LAC_M, vers_lac))
	return sol


## Un large pied, une épaule vers 500 m, puis une tour décalée : une silhouette qui ne se confond pas.
func montagne_m(est: float, nord: float, grain: float) -> float:
	var dx := est - sommet.x
	var dn := nord - sommet.y
	var r := sqrt(dx * dx + dn * dn)
	if r > 2600.0:
		return 0.0
	var azimut := atan2(dx, dn) - sommet_azimut()
	# Trois crêtes : la montagne descend moins vite dans ces directions.
	var crete := 0.30 * _bosse(azimut, 2.2, 0.35) + 0.22 * _bosse(azimut, 4.4, 0.3) + 0.2 * _bosse(azimut, 0.4, 0.3)
	crete *= smoothstep(80.0, 700.0, r)
	var pied := maxf(0.0, 1.0 - (r * (1.0 - crete) + 0.8 * grain) / 1500.0)
	pied = pow(pied, 1.6)
	# La face ouest de la tour est plus raide.
	var tour := r * (1.0 + 0.35 * _bosse(azimut, 4.9, 0.6)) + 1.2 * grain * smoothstep(20.0, 200.0, r)
	# Une deuxième pointe, plus basse, à côté.
	var pointe := (Vector2(dx, dn) - Vector2(-520.0, 330.0).rotated(-sommet_azimut())).length() + 0.9 * grain
	return 510.0 * pied + maxf(460.0 * (1.0 - smoothstep(30.0, 560.0, tour)), 330.0 * (1.0 - smoothstep(20.0, 330.0, pointe)))


## Une plaque penchée : pente douce vers le départ, falaise de l'autre côté.
func _ile2_m(p: Vector2, grain: float) -> float:
	var r := p.length() + grain
	var penche := clampf(0.5 + 0.5 * p.dot(ile2 / ILE2_A_M) / (0.7 * ILE2_RAYON_M), 0.0, 1.0)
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
		var a := _points[i]
		var b := _points[i + 1]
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


## Distance au chemin le plus proche, ou une trentaine de mètres s'il est loin.
func ecart_chemin_m(ou: Vector2) -> float:
	var ecart := CHEMIN_BORD_M + 10.0
	for i: int in _segments.get(Vector2i((ou / MAILLE_M).floor()), PackedInt32Array()):
		var a := Vector2(_points[i].x, _points[i].y)
		var b := Vector2(_points[i + 1].x, _points[i + 1].y)
		ecart = minf(ecart, ou.distance_to(Geometry2D.get_closest_point_to_segment(ou, a, b)))
	return ecart


## Le chemin descend du sommet à pente constante, en lacets sur la face qu'on voit de l'atelier.
## altitude_en : altitude du sol sans chemin, pour un point (est, nord).
func tracer_chemins(altitude_en: Callable) -> void:
	var p := sommet
	var vers_bas := sommet_azimut() + PI
	var cap := vers(vers_bas)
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
			descente = vers(vers_bas)
		var ecart_face := wrapf(atan2(p.x - sommet.x, p.y - sommet.y) - vers_bas, -PI, PI)
		var r := p.distance_to(sommet)
		if r > 60.0 and ecart_face * sens > lerpf(1.0, 0.45, smoothstep(200.0, 1000.0, r)):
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
	var arrivee := vers(sommet_azimut() + 0.3) * 30.0
	var nb := ceili(bas.distance_to(arrivee) / CHEMIN_PAS_M)
	var cote := (arrivee - bas).orthogonal().normalized()
	for i in range(1, nb + 1):
		var t := float(i) / nb
		points.append(bas.lerp(arrivee, t) + cote * 45.0 * sin(TAU * t) * sin(PI * t))
	chemin = _inscrire(points, altitude_en)
	for passages in _sentiers:
		_inscrire(_courbe(passages), altitude_en)
	var droite := rivage.orthogonal()
	_inscrire(_courbe([rivage * 24.0, rivage * 420.0 + droite * 130.0, rivage * 950.0 - droite * 170.0,
			rivage * 1550.0 + droite * 120.0, rivage * 2100.0 - droite * 60.0, cale - rivage * 45.0]), altitude_en)


## Où la plage rencontre l'eau. À appeler avant tout le reste : la cale en dépend.
func trouver_cale(altitude_en: Callable) -> void:
	cote_m = 1800.0
	while altitude_en.call(rivage.x * cote_m, rivage.y * cote_m) > 0.0:
		cote_m += 0.5
	cale = rivage * (cote_m - 34.0)


## Une courbe douce par des points de passage, un point tous les CHEMIN_PAS_M environ.
func _courbe(passages: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in passages.size() - 1:
		var avant := passages[maxi(0, i - 1)]
		var apres := passages[mini(passages.size() - 1, i + 2)]
		var nb := ceili(passages[i].distance_to(passages[i + 1]) / CHEMIN_PAS_M)
		for k in nb:
			points.append(passages[i].cubic_interpolate(passages[i + 1], avant, apres, float(k) / nb))
	points.append(passages[-1])
	return points


## Pose un chemin sur le sol, adoucit ses pentes et le range par mailles.
func _inscrire(points: PackedVector2Array, altitude_en: Callable) -> PackedVector3Array:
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
	var trace := PackedVector3Array()
	for i in points.size():
		trace.append(Vector3(points[i].x, points[i].y, lisses[i]))
	var premier := _points.size()
	_points.append_array(trace)
	traces.append(trace)
	for i in trace.size() - 1:
		var a := trace[i]
		for x in range(floori((a.x - 34.0) / MAILLE_M), floori((a.x + 34.0) / MAILLE_M) + 1):
			for y in range(floori((a.y - 34.0) / MAILLE_M), floori((a.y + 34.0) / MAILLE_M) + 1):
				var maille := Vector2i(x, y)
				var liste: PackedInt32Array = _segments.get(maille, PackedInt32Array())
				liste.append(premier + i)
				_segments[maille] = liste
	return trace


## 1 dans le secteur, 0 en dehors, avec un passage doux.
static func secteur(azimut: float, centre: float, demi: float, doux: float) -> float:
	return 1.0 - smoothstep(demi, demi + doux, absf(wrapf(azimut - centre, -PI, PI)))


static func _bosse(azimut: float, centre: float, large: float) -> float:
	var e := wrapf(azimut - centre, -PI, PI) / large
	return exp(-e * e)
