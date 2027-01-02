extends RefCounted
## Les grandes formes autour du départ : l'île, sa montagne, son grand lac, ses chemins, et les terres voisines.
## Tout est tiré au hasard à partir de la graine, selon des règles qui gardent chaque monde jouable :
## une plage et sa cale, un rocher à 700 m devant, une montagne qu'on gravit, tous les milieux accessibles,
## une langue de terre pour quitter l'île sans bateau.
## Tout est en mètres, dans un plan posé au départ : est vers la droite, nord vers le haut.
## Un azimut se compte depuis le nord, vers l'est.
## Le bruit, ajouté par monde/relief.gd, ne donne que l'irrégularité.

const Reglages := preload("res://monde/reglages.gd")

## Parts d'un lieu, de 0 à 1. Ce qui manque pour faire 1 est de la prairie.
enum { FORET, ROUGE, CIEL, FEU, GLACE, CHAMPI, SEL, SOURCES, MARAIS, CORAIL, NB }

## Direction de l'atelier, vers 35 degrés de latitude. L'axe de la planète est Y.
const DEPART_X := 0.0
const DEPART_Y := 0.5735764363510461
const DEPART_Z := 0.8191520442889918

const RAYON_M := 30000.0  # au-delà, le reste de la planète revient peu à peu
const RACCORD_M := 48000.0
const FOND_M := -150.0

const ILE_M := 3000.0
const PLAINE_M := 30.0
const SOMMET_A_M := 1490.0  # de l'atelier au sommet
const RECIF_M := 1000.0  # distance du récif à la côte

const ILE2_A_M := 19000.0  # cachée depuis la plage par la rondeur de la planète, visible du sommet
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
const BELVEDERE_M := 120.0  # autour du sommet

const PRAIRIE := -1  ## Le fond : là où aucun autre milieu ne gagne.
## Les milieux bizarres restent des poches rares. reglages.etrange règle leur nombre et leur largeur.
const BIZARRES := [CIEL, CHAMPI, SEL, SOURCES, CORAIL]

## Le grand lac : un rond autour de l'île, et un long bras jusqu'à la deuxième île.
const LAC_ROND_M := 5400.0
const LAC_BRAS_M := 2400.0  # demi-largeur
const LAC_BOUT_M := 3000.0
const LAC_FONDU_M := 700.0
const ISTHME_M := 260.0  # demi-largeur de la langue de terre
const RIVE_M := 900.0  # la plaine monte en pente douce sur cette distance

const ROUTE_CASE_M := 60.0  # finesse à laquelle un chemin cherche sa route

## Les voisins naturels de chaque milieu, sur les terres autour.
const VOISINS := {
	PRAIRIE: [FORET, FORET, MARAIS],
	ROUGE: [PRAIRIE, ROUGE, FEU],
	GLACE: [FORET, PRAIRIE, FORET],
	FORET: [PRAIRIE, PRAIRIE, MARAIS],
	CIEL: [FORET, PRAIRIE, FORET],
	FEU: [ROUGE, FORET, ROUGE],
}


## Un grand milieu de l'île, ou une poche : un trait épais d'un autre milieu, posé par-dessus les cellules.
class Zone:
	var milieu := 0
	var ou := Vector2.ZERO
	var rayon := 0.0  ## Demi-largeur.
	var poche := false
	var points := PackedVector2Array()  ## Les deux bouts du trait.
	var portee_m := 0.0
	var coeur := Vector2.ZERO  ## Où mène son sentier.

	func _init(p_milieu: int, p_ou: Vector2, p_rayon: float) -> void:
		milieu = p_milieu
		ou = p_ou
		coeur = p_ou
		rayon = p_rayon
		portee_m = p_rayon

	func allonger(cap: float, long_m: float) -> void:
		poche = true
		var demi := Vector2.from_angle(cap) * 0.5 * long_m
		points = PackedVector2Array([ou - demi, ou + demi])
		portee_m = rayon + 0.5 * long_m + 300.0


var sommet := Vector2.ZERO
var plage_azimut := 0.0
var lagon_azimut := 0.0
var cote_foret := 1.0  ## De quel côté de la montagne est la forêt : 1 vers les azimuts croissants.
var ouverture := PI  ## Angle entre la montagne et la plage, de ce côté-là.
var isthme_azimut := 0.0
var isthme := Vector2.ZERO  ## Où la langue de terre touche l'autre rive.
var rivage := Vector2.ZERO  ## Direction de la plage.
var cale := Vector2.ZERO  ## Où l'on construit le bateau, au bord de l'eau.
var cote_m := 0.0  ## Distance de l'atelier à l'eau, devant la plage.
var phare := Vector2.ZERO  ## Le rocher de la lumière : une bosse où un bateau peut s'échouer.
var ile2 := Vector2.ZERO
var pitons: Array[Vector4] = []  ## est, nord, hauteur, rayon
var lacs: Array[Vector2] = []  ## Le petit lac de la forêt.
var grands_lacs: Array[Vector3] = []  ## Sur les terres autour : est, nord, rayon.
var regions: Array[Zone] = []  ## Sur l'île, les grands milieux, chacun avec son sentier.
var zones: Array[Zone] = []  ## Sur l'île, tous, avec les poches.
var terres: Array[Dictionary] = []  ## Autour du lac : {milieu, ou, rayon, haut, phase}

## Du sommet à l'atelier : est, nord, altitude.
var chemin := PackedVector3Array()
## Tous les chemins, celui du sommet en premier.
var traces: Array[PackedVector3Array] = []

var _eau_en: Callable  ## Altitude de l'eau d'une rivière à cet endroit, ou -INF.
var _caps: Array[Vector3] = []  ## Avancées et criques de la côte : longueur, azimut, largeur.
var _fin_sommet := 0  ## Les premiers segments sont ceux du chemin du sommet.
var _cercles := PackedVector3Array()  ## Les terres : est, nord, rayon.
var _phases := Vector3.ZERO  ## Le contour du grand lac.
var _bras := Vector2.ZERO  ## Direction de la deuxième île.

var _segments: Dictionary[Vector2i, PackedInt32Array] = {}  ## Bouts de chemin proches de chaque maille.
var _points := PackedVector3Array()  ## Tous les chemins bout à bout.


func _init(reglages: Reglages) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = hash(reglages.graine)
	plage_azimut = hasard.randf_range(-PI, PI)
	lagon_azimut = plage_azimut + 0.65 * (1.0 if hasard.randf() < 0.5 else -1.0)
	rivage = vers(plage_azimut)
	phare = rivage * PHARE_A_M
	var decale := hasard.randf_range(-1.1, 1.1)
	sommet = vers(plage_azimut + PI + decale) * SOMMET_A_M
	cote_foret = 1.0 if decale < 0.0 else -1.0
	ouverture = PI + absf(decale)
	isthme_azimut = sommet_azimut() + cote_foret * 0.55 * ouverture
	isthme = vers(isthme_azimut) * (LAC_ROND_M + 250.0)
	var ile2_azimut := plage_azimut + hasard.randf_range(-0.25, 0.25)
	_bras = vers(ile2_azimut)
	ile2 = _bras * ILE2_A_M
	var cote := 1.0 if hasard.randf() < 0.5 else -1.0
	for p in FILE_DE_PITONS:
		var ou := vers(ile2_azimut) * p.x + vers(ile2_azimut + PI / 2.0) * p.y * cote
		pitons.append(Vector4(ou.x, ou.y, p.z, p.w))
	for i in 6:
		var azimut := plage_azimut + 0.95 + (TAU - 1.9) * (i + hasard.randf_range(0.2, 0.8)) / 6.0
		_caps.append(Vector3(hasard.randf_range(200.0, 420.0) * (1.0 if i % 2 else -1.0), azimut, hasard.randf_range(0.15, 0.3)))
	_phases = Vector3(hasard.randf_range(0.0, TAU), hasard.randf_range(0.0, TAU), hasard.randf_range(0.0, TAU))
	_tirer_regions(hasard, reglages)
	_tirer_terres(hasard, reglages, ile2_azimut)


static func vers(azimut: float) -> Vector2:
	return Vector2(sin(azimut), cos(azimut))


## Toujours dans le même ordre en tournant : la montagne, la forêt, la langue de terre, le marais, la plage.
## Dans le dos de la montagne, à l'abri de la pluie, le désert. Les milieux bizarres ne sont que des poches.
func _tirer_regions(hasard: RandomNumberGenerator, reglages: Reglages) -> void:
	var s := sommet_azimut()
	var taille := reglages.milieux
	var foret := Zone.new(FORET, vers(s + cote_foret * 0.36 * ouverture) * hasard.randf_range(1800.0, 2000.0), 620.0 * taille)
	lacs.append(foret.ou)
	foret.coeur = foret.ou - foret.ou.normalized() * 2.5 * LAC_M
	regions.append(foret)
	var desert := Zone.new(ROUGE, vers(s + hasard.randf_range(-0.12, 0.12)) * 2450.0, 480.0 * taille)
	regions.append(desert)
	var marais := Zone.new(MARAIS, vers(s + cote_foret * 0.69 * ouverture) * hasard.randf_range(1850.0, 2050.0), 170.0 * taille)
	marais.allonger(hasard.randf_range(0.0, TAU), hasard.randf_range(350.0, 600.0) * taille)
	regions.append(marais)
	if reglages.etrange > 0.1:
		var jardins := Zone.new(CIEL, vers(s - cote_foret * 0.5 * (TAU - ouverture)) * hasard.randf_range(1750.0, 2000.0), 250.0 * poche(reglages) * taille)
		jardins.allonger(hasard.randf_range(0.0, TAU), hasard.randf_range(200.0, 400.0) * taille)
		regions.append(jardins)
	regions.sort_custom(func(a: Zone, b: Zone) -> bool: return a.coeur.length() < b.coeur.length())
	zones = regions.duplicate()
	if hasard.randf() < 0.7 * reglages.etrange:
		var k := 1.0 if hasard.randf() < 0.5 else -1.0
		var champi := Zone.new(CHAMPI, foret.ou + vers(atan2(foret.ou.x, foret.ou.y) + 0.5 * PI * k) * 720.0, 110.0 * poche(reglages) * taille)
		champi.allonger(hasard.randf_range(0.0, TAU), 260.0 * taille)
		zones.append(champi)
	if hasard.randf() < 0.6 * reglages.etrange:
		var sel := Zone.new(SEL, desert.ou + desert.ou.normalized().orthogonal() * 330.0, 110.0 * poche(reglages) * taille)
		sel.allonger(hasard.randf_range(0.0, TAU), 240.0 * taille)
		zones.append(sel)


## La largeur d'un milieu bizarre. 1 au réglage de départ.
static func poche(reglages: Reglages) -> float:
	return 0.4 + 0.6 * reglages.etrange


## Autour du grand lac, une terre de chaque grand milieu, et une petite de jardins suspendus. Elles ne se touchent pas :
## entre elles, des prairies et des bois.
func _tirer_terres(hasard: RandomNumberGenerator, reglages: Reglages, ile2_azimut: float) -> void:
	var tirees: Array = [
		{"milieu": ROUGE, "rayon": hasard.randf_range(6900.0, 7900.0), "haut": 55.0},
		{"milieu": GLACE, "rayon": hasard.randf_range(4200.0, 5200.0), "haut": 540.0},
		{"milieu": PRAIRIE, "rayon": hasard.randf_range(4000.0, 4900.0), "haut": 50.0},
		{"milieu": FORET, "rayon": hasard.randf_range(3300.0, 4200.0), "haut": 45.0},
	]
	if reglages.etrange > 0.1:
		tirees.append({"milieu": CIEL, "rayon": hasard.randf_range(1400.0, 1800.0), "haut": 35.0})
	if reglages.hostile > 0.2:
		tirees.append({"milieu": FEU, "rayon": hasard.randf_range(3000.0, 3700.0), "haut": 60.0})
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
		var ou: Vector2 = vers(azimut) * t.loin
		terres.append({"milieu": t.milieu, "ou": ou, "rayon": t.rayon, "haut": t.haut, "phase": hasard.randf_range(0.0, TAU)})
		_cercles.append(Vector3(ou.x, ou.y, t.rayon))
		if t.milieu in [PRAIRIE, FORET, GLACE]:
			var lac: Vector2 = ou + Vector2.from_angle(hasard.randf_range(0.0, TAU)) * 0.62 * t.rayon
			grands_lacs.append(Vector3(lac.x, lac.y, hasard.randf_range(0.18, 0.28) * t.rayon))
		azimut += t.demi + libre


func sommet_azimut() -> float:
	return atan2(sommet.x, sommet.y)


static func _melanger(liste: Array, hasard: RandomNumberGenerator) -> void:
	for i in range(liste.size() - 1, 0, -1):
		var j := hasard.randi_range(0, i)
		var x: Variant = liste[i]
		liste[i] = liste[j]
		liste[j] = x


## Combien on est dans le grand lac, en mètres. Négatif sur la terre ferme autour.
func lac_m(est: float, nord: float, large: float) -> float:
	var azimut := atan2(est, nord)
	var d := LAC_ROND_M * (1.0 + 0.055 * sin(2.0 * azimut + _phases.x) + 0.04 * sin(3.0 * azimut + _phases.y) + 0.025 * sin(5.0 * azimut + _phases.z)) - sqrt(est * est + nord * nord)
	var long := est * _bras.x + nord * _bras.y
	if long > 0.0:
		var t := minf(long, ILE2_A_M)
		var bras := lerpf(LAC_BRAS_M, LAC_BOUT_M, smoothstep(0.75 * ILE2_A_M, ILE2_A_M, t)) - sqrt(pow(est - t * _bras.x, 2.0) + pow(nord - t * _bras.y, 2.0))
		var cote := signf(est * _bras.y - nord * _bras.x)
		bras += smoothstep(0.0, 800.0, absf(est * _bras.y - nord * _bras.x)) * (420.0 * sin(t / 1900.0 + cote * _phases.x) + 260.0 * sin(t / 830.0 + cote * _phases.y))
		# Les deux rives se rejoignent en arrondi.
		var e := maxf(0.0, LAC_FONDU_M - absf(d - bras))
		d = maxf(d, bras) + 0.25 * e * e / LAC_FONDU_M
	d += 1.2 * large
	var i := vers(isthme_azimut)
	if d > -RIVE_M and est * i.x + nord * i.y > 0.0:
		var long_i := est * i.x + nord * i.y
		var tortille := (150.0 * sin(long_i / 420.0 + _phases.z) + 90.0 * sin(long_i / 190.0 + _phases.x)) * smoothstep(3000.0, 3600.0, long_i) * smoothstep(5900.0, 5200.0, long_i)
		var bord := absf(est * i.y - nord * i.x + tortille) - ISTHME_M + 0.3 * large
		var e := maxf(0.0, LAC_FONDU_M - absf(d - bord))
		d = minf(d, bord) - 0.25 * e * e / LAC_FONDU_M * smoothstep(0.0, 800.0, d + RIVE_M)
	return d


## Altitude des grandes formes, sans bruit ni chemin.
## grain : petit décalage donné par le bruit, pour que côtes et arêtes ne soient pas lisses.
## large : le même, en plus étalé, pour les caps et les criques.
func forme_m(est: float, nord: float, grain := 0.0, large := 0.0) -> float:
	var r := sqrt(est * est + nord * nord)
	var d := lac_m(est, nord, large) + 0.5 * grain
	var altitude := 0.0
	if d < 0.0:
		altitude = 2.5 * minf(-d / 60.0, 1.0) + (PLAINE_M - 2.5) * smoothstep(60.0, RIVE_M, -d)
	else:
		altitude = -2.5 * minf(d / 60.0, 1.0) + (FOND_M + 2.5) * smoothstep(60.0, 1500.0, d)
	if r < 6500.0:
		altitude = maxf(altitude, _ile_m(est, nord, r, grain, large))
		var vers_phare := Vector2(est, nord).distance_to(phare)
		if vers_phare < 200.0:
			altitude = maxf(altitude, PHARE_HAUT_M * (1.0 - pow(vers_phare / PHARE_RAYON_M, 2.0)))
	if d > 0.0 and r > 3000.0:
		for piton in pitons:
			var ecart := Vector2(est - piton.x, nord - piton.y).length() + 0.25 * grain
			if ecart < 3.0 * piton.w:
				# Un socle sous l'eau, puis une colonne presque verticale au dos bombé.
				var socle := lerpf(-12.0, FOND_M, smoothstep(piton.w, 3.0 * piton.w, ecart))
				var dos := piton.z * (1.0 - 0.35 * pow(minf(ecart / piton.w, 1.0), 2.0))
				altitude = maxf(altitude, lerpf(dos, socle, smoothstep(0.72 * piton.w, piton.w, ecart)))
		var vers_ile2 := Vector2(est, nord) - ile2
		if vers_ile2.length() < 3.0 * ILE2_RAYON_M:
			altitude = maxf(altitude, _ile2_m(vers_ile2, grain))
	elif r > LAC_ROND_M:
		for i in _cercles.size():
			var ex := est - _cercles[i].x
			var ey := nord - _cercles[i].y
			var portee := 1.3 * _cercles[i].z + 300.0
			if ex * ex + ey * ey < portee * portee:
				altitude += _terre_m(Vector2(ex, ey), terres[i], grain, large) * smoothstep(0.0, RIVE_M, -d)
		for lac in grands_lacs:
			var l := lac.z - Vector2(est - lac.x, nord - lac.y).length() + 0.8 * large + 0.6 * grain
			var berge := 900.0 + 3.0 * maxf(0.0, altitude - PLAINE_M)
			if l > -berge:
				var rive := 2.5 * minf(-l / 60.0, 1.0) if l < 0.0 else -2.5 * minf(l / 60.0, 1.0) - 27.0 * smoothstep(60.0, 600.0, l)
				altitude = lerpf(altitude, rive, smoothstep(-berge, 0.0, l))
	return altitude


func sur_un_piton(est: float, nord: float) -> bool:
	if est * est + nord * nord < 9.0e6:
		return false
	for p in pitons:
		if Vector2(est - p.x, nord - p.y).length() < 3.0 * p.w:
			return true
	return false


## Combien une terre s'élève au-dessus de la plaine : un large dos, sans falaise. Un volcan en plus sur la terre de feu.
func _terre_m(e: Vector2, terre: Dictionary, grain: float, large: float) -> float:
	var r := e.length()
	var azimut := atan2(e.x, e.y) + (terre.phase as float)
	var bord: float = terre.rayon * (1.0 + 0.10 * sin(3.0 * azimut + 1.0) + 0.05 * sin(5.0 * azimut + 0.4))
	var haut: float = terre.haut * smoothstep(0.0, 0.6 * terre.rayon, bord - r + grain + 1.2 * large)
	if terre.milieu == FEU:
		haut += _volcan_m(e, r, PLAINE_M + haut, grain)
	return haut


## Un cône qui se creuse vers le haut, puis un cratère au bord ébréché.
func _volcan_m(e: Vector2, r: float, bas: float, grain: float) -> float:
	var cone := maxf(0.0, 1.0 - (r + 0.4 * grain) / 2300.0)
	var haut := VOLCAN_HAUT_M * 1.28 * pow(cone, 1.7)
	haut = minf(haut, VOLCAN_HAUT_M - 95.0 * _bosse(atan2(e.x, e.y), plage_azimut, 0.25) + 0.25 * grain)
	return lerpf(LAC_DE_LAVE_M - 8.0 - bas, haut, smoothstep(CRATERE_M - 50.0, CRATERE_M + 45.0, r + 0.25 * grain))


func _ile_m(est: float, nord: float, r: float, grain: float, large: float) -> float:
	var azimut := atan2(est, nord)
	var plage := maxf(secteur(azimut, plage_azimut, 0.75, 0.25), secteur(azimut, isthme_azimut, 0.2, 0.25))  # la langue de terre arrive aussi en pente douce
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
		var vers_lac := Vector2(est, nord).distance_to(lac) + 0.8 * grain + 0.2 * large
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
	var r := p.length() + 0.8 * grain + 60.0  # le bruit rogne le bord, il ne le pousse pas dehors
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
	# Le chemin du sommet passe après les autres : un sentier qui le croise ne le déforme pas.
	var sommet_proche := INF
	var sommet_somme := 0.0
	var sommet_poids := 0.0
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
			if i < _fin_sommet:
				sommet_somme += p * lerpf(a.z, b.z, t)
				sommet_poids += p
				sommet_proche = minf(sommet_proche, ecart)
			else:
				somme += p * lerpf(a.z, b.z, t)
				poids += p
				proche = minf(proche, ecart)
	if poids > 0.0:
		altitude = lerpf(somme / poids, altitude, smoothstep(CHEMIN_LARGE_M, CHEMIN_BORD_M, proche))
	if sommet_poids > 0.0:
		altitude = lerpf(sommet_somme / sommet_poids, altitude, smoothstep(CHEMIN_LARGE_M, CHEMIN_BORD_M, sommet_proche))
		# Le sommet est un dôme : aucune bosse n'y cache la vue sur la deuxième île.
		var loin := Vector2(est, nord).distance_to(sommet)
		if loin < BELVEDERE_M and not chemin.is_empty():
			var dome := chemin[0].z - 0.16 * (sqrt(loin * loin + 625.0) - 25.0)
			var trop := altitude - dome
			var rase := dome + 0.5 * (trop - sqrt(trop * trop + 1.0))
			altitude = lerpf(rase, altitude, smoothstep(0.6 * BELVEDERE_M, BELVEDERE_M, loin))
	return altitude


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
## route_en : de 0 à 1, combien un chemin évite cet endroit. Infini : il n'y passe pas.
func tracer_chemins(altitude_en: Callable, eau_en: Callable, route_en: Callable) -> void:
	_eau_en = eau_en
	var p := sommet
	var vers_bas := sommet_azimut() + PI
	var cap := vers(vers_bas)
	var sens := 1.0
	var points := PackedVector2Array([p])
	var plus_bas := INF
	var depuis := 0
	var tourne := 0.0
	var tout_droit := 0
	for i in 2000:
		var h: float = altitude_en.call(p.x, p.y)
		depuis += 1
		if h < plus_bas - 0.5:
			plus_bas = h
			depuis = 0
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
		# Enfermé dans un creux : il en sort tout droit vers l'atelier, en remontant le bord.
		tout_droit -= 1
		if depuis > 12 or tout_droit > 0:
			voulu = -p.normalized()
		var virage := clampf(cap.angle_to(voulu), -1.2, 1.2)
		cap = cap.rotated(virage)
		# Un lacet fait un demi-tour. Au-delà, il s'enroule sur lui-même.
		tourne = 0.88 * tourne + virage
		if absf(tourne) > 3.6:
			tourne = 0.0
			tout_droit = 14
		p += cap * CHEMIN_PAS_M
		points.append(p)
	points = _sans_boucles(points)
	# Dans la plaine, jusqu'à côté de l'atelier.
	var bas := p
	var arrivee := vers(sommet_azimut() + 0.3) * 30.0
	var nb := ceili(bas.distance_to(arrivee) / CHEMIN_PAS_M)
	var cote := (arrivee - bas).orthogonal().normalized()
	for i in range(1, nb + 1):
		var t := float(i) / nb
		points.append(bas.lerp(arrivee, t) + cote * 45.0 * sin(TAU * t) * sin(PI * t))
	chemin = _inscrire(points, altitude_en)
	_fin_sommet = _points.size()
	var droite := rivage.orthogonal()
	var plage := _inscrire(_courbe([rivage * 24.0, rivage * 420.0 + droite * 130.0, rivage * 950.0 - droite * 170.0,
			rivage * 1550.0 + droite * 120.0, rivage * 2100.0 - droite * 60.0, cale - rivage * 45.0]), altitude_en)
	_tracer_sentiers(altitude_en, route_en)
	# Rangé à la fin : les chemins des grands milieux suivent celui du sommet, dans l'ordre des régions.
	traces.erase(plage)
	traces.append(plage)


## Un seul réseau, comme un arbre : chaque lieu rejoint le chemin existant le plus facile à atteindre et s'y arrête.
## Deux sentiers ne se croisent donc jamais, et chacun mène quelque part.
func _tracer_sentiers(altitude_en: Callable, route_en: Callable) -> void:
	var demi := ceili(1.1 * LAC_ROND_M / ROUTE_CASE_M)
	var n := 2 * demi + 1
	var sols := PackedFloat32Array()
	sols.resize(n * n)
	var rang := func(j: int) -> void:
		for i in n:
			var ou := Vector2(i - demi, j - demi) * ROUTE_CASE_M
			if absf(wrapf(atan2(ou.x, ou.y) - isthme_azimut, -PI, PI)) < 0.35 or ou.length() < 1.15 * ILE_M:
				sols[j * n + i] = altitude_en.call(ou.x, ou.y)
			else:
				sols[j * n + i] = FOND_M
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(rang, n, -1, true))
	else:
		for j in n:
			rang.call(j)
	var carte := AStarGrid2D.new()
	carte.region = Rect2i(0, 0, n, n)
	carte.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	carte.update()
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			var k := j * n + i
			if sols[k] < -1.5:
				carte.set_point_solid(Vector2i(i, j))
				continue
			var pente := Vector2(sols[k + 1] - sols[k - 1], sols[k + n] - sols[k - n]).length() / (2.0 * ROUTE_CASE_M)
			var gene: float = route_en.call(Vector2(i - demi, j - demi) * ROUTE_CASE_M)
			if is_finite(gene):
				var boue := 1.0 - smoothstep(0.0, 2.5, sols[k])
				carte.set_point_weight_scale(Vector2i(i, j), 3.0 * (1.0 + pow(pente / 0.2, 2.0) + 3.0 * gene + 2.0 * boue))
			else:
				carte.set_point_solid(Vector2i(i, j))
	var case := func(ou: Vector2) -> Vector2i: return Vector2i((ou / ROUTE_CASE_M).round()) + Vector2i.ONE * demi
	var reseau: Dictionary[Vector2i, bool] = {}
	var compter := func(trace: PackedVector3Array) -> void:
		for p in trace:
			var c: Vector2i = case.call(Vector2(p.x, p.y))
			for k in 9:
				reseau[c + Vector2i(k % 3 - 1, k / 3 - 1)] = true  # à une case près, il est rejoint
			carte.set_point_solid(c, false)
			carte.set_point_weight_scale(c, 1.0)
	for trace in traces:
		compter.call(trace)
	var atelier: Vector2i = case.call(Vector2(chemin[-1].x, chemin[-1].y))
	var buts := PackedVector2Array()
	for z in regions:
		buts.append(z.coeur)
	buts.append(isthme)
	for z in zones:
		if z not in regions:
			buts.append(z.coeur)
	for but in buts:
		carte.set_point_solid(case.call(but), false)
		var cases := carte.get_id_path(case.call(but), atelier, true)
		var passages := PackedVector2Array([but])
		var fin := but
		for c in cases:
			var ici := Vector2(c - Vector2i.ONE * demi) * ROUTE_CASE_M
			if c in reseau:
				# Il finit exactement sur le chemin qu'il rejoint.
				var mieux := INF
				for trace in traces:
					for p in trace:
						var e := ici.distance_squared_to(Vector2(p.x, p.y))
						if e < mieux:
							mieux = e
							fin = Vector2(p.x, p.y)
				break
			if c != cases[0]:
				passages.append(ici)
		passages.append(fin)
		passages.reverse()
		# La grille ne connaît que huit directions : on arrondit.
		for passe in 3:
			var doux := passages.duplicate()
			for i in range(1, passages.size() - 1):
				doux[i] = 0.25 * passages[i - 1] + 0.5 * passages[i] + 0.25 * passages[i + 1]
			passages = doux
		compter.call(_inscrire(_courbe(passages), altitude_en))


## Coupe les petites boucles, là où la descente a tourné dans un creux.
static func _sans_boucles(points: PackedVector2Array) -> PackedVector2Array:
	var nets := PackedVector2Array()
	var i := 0
	while i < points.size():
		nets.append(points[i])
		var suivant := i + 1
		for j in range(i + 4, mini(i + 40, points.size())):
			if points[j].distance_to(points[i]) < 11.0:
				suivant = j
		i = suivant
	return nets


## Un sentier du chemin le plus proche jusqu'à ce lieu, à l'altitude donnée. Faux si le terrain ne s'y prête pas :
## trop raide, une tour ou un ravin en travers, ou un des lieux à éviter dessous.
func relier(ou: Vector2, altitude: float, altitude_en: Callable, eviter: PackedVector2Array) -> bool:
	var depart := Vector3.ZERO
	var mieux := INF
	for trace in traces:
		for p in trace:
			var e := ou.distance_to(Vector2(p.x, p.y))
			if e < mieux:
				mieux = e
				depart = p
	if mieux < 10.0:
		return true
	if absf(depart.z - altitude) > 0.3 * mieux:
		return false
	var d := Vector2(depart.x, depart.y)
	var travers := (ou - d).orthogonal() * 0.08
	var points := _courbe([d, d.lerp(ou, 0.35) + travers, d.lerp(ou, 0.7) - travers, ou])
	for i in range(0, points.size(), 2):
		var droite := lerpf(depart.z, altitude, float(i) / points.size())
		if absf(altitude_en.call(points[i].x, points[i].y) - droite) > 14.0:
			return false
	for q in eviter:
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, d, ou)) < 45.0:
			return false
	_inscrire(points, altitude_en, altitude)
	return true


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
func _inscrire(points: PackedVector2Array, altitude_en: Callable, arrivee_m := NAN) -> PackedVector3Array:
	var hauteurs := PackedFloat64Array()
	# Là où un autre chemin passe déjà, le nouveau prend son niveau et n'y touche plus.
	var fixes := PackedByteArray()
	for q in points:
		fixes.append(int(ecart_chemin_m(q) < CHEMIN_LARGE_M))
		hauteurs.append(maxf(0.9, tailler_m(q.x, q.y, altitude_en.call(q.x, q.y))))  # croise les autres chemins à leur niveau, et fait une digue dans les marais
	if is_finite(arrivee_m):
		hauteurs[-1] = arrivee_m
		fixes[-1] = 1
	var lisses := PackedFloat64Array()
	for i in points.size():
		var moyenne := 0.0
		var n := mini(12, mini(i, points.size() - 1 - i))
		for k in range(-n, n + 1):
			moyenne += hauteurs[i + k]
		lisses.append(hauteurs[i] if fixes[i] else moyenne / (2 * n + 1))
	# Là où ça reste trop raide, dans les lacets : le haut baisse et le bas monte d'autant.
	for passe in 300:
		for i in points.size() - 1:
			var permis := CHEMIN_PENTE_MAX * points[i].distance_to(points[i + 1])
			var trop := absf(lisses[i] - lisses[i + 1]) - permis
			if trop > 0.0:
				var part := trop * signf(lisses[i] - lisses[i + 1])
				if fixes[i] and fixes[i + 1]:
					continue
				var haut := 0.0 if fixes[i] else (1.0 if fixes[i + 1] else 0.5)
				lisses[i] -= haut * part
				lisses[i + 1] += (1.0 - haut) * part
	# Un gué à chaque rivière : le chemin y plonge de trente centimètres, et s'abaisse de part et d'autre.
	for i in points.size():
		var eau: float = _eau_en.call(points[i].x, points[i].y)
		if eau > -1.0 and not fixes[i]:
			lisses[i] = eau - 0.3
	for i in range(1, points.size()):
		if not fixes[i]:
			lisses[i] = minf(lisses[i], lisses[i - 1] + CHEMIN_PENTE_MAX * points[i].distance_to(points[i - 1]))
	for i in range(points.size() - 2, -1, -1):
		if not fixes[i]:
			lisses[i] = minf(lisses[i], lisses[i + 1] + CHEMIN_PENTE_MAX * points[i].distance_to(points[i + 1]))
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
