extends RefCounted
## Les grandes formes autour du départ : l'île, sa montagne, ses chemins, et les autres terres.
## Tout est tiré au hasard à partir de la graine, selon des règles qui gardent chaque monde jouable :
## une plage et sa cale, un rocher à 700 m devant, une montagne qu'on gravit, tous les milieux accessibles.
## Tout est en mètres, dans un plan posé au départ : est vers la droite, nord vers le haut.
## Un azimut se compte depuis le nord, vers l'est.
## Le bruit, ajouté par monde/relief.gd, ne donne que l'irrégularité.

const Reglages := preload("res://monde/reglages.gd")

## Parts d'un lieu, de 0 à 1. Ce qui manque pour faire 1 est de la prairie.
enum { FORET, ROUGE, CIEL, FEU, GLACE, CHAMPI, SEL, SOURCES, MARAIS, CORAIL, NB }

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

const PRAIRIE := -1  ## Le fond : là où aucun autre milieu ne gagne.
## Les milieux bizarres restent des poches rares. reglages.etrange règle leur nombre et leur largeur.
const BIZARRES := [CIEL, CHAMPI, SEL, SOURCES, CORAIL]

const ANNEAU_M := 55.0  # demi-épaisseur des sources chaudes autour d'un champ de lave

## Ce qui s'installe au cœur d'un autre milieu, ou à sa porte : [milieu, demi-largeur, longueur] en parts de la terre.
const VOISINS := {
	PRAIRIE: [[FORET, 0.20, 0.9], [FORET, 0.10, 0.8], [ROUGE, 0.13, 0.7], [MARAIS, 0.08, 0.5], [CHAMPI, 0.05, 0.3]],
	ROUGE: [[PRAIRIE, 0.15, 0.9], [FORET, 0.07, 0.9], [SEL, 0.06, 0.4], [PRAIRIE, 0.08, 0.7], [FEU, 0.04, 0.5]],
	GLACE: [[FORET, 0.14, 0.9], [PRAIRIE, 0.10, 0.7], [FORET, 0.08, 0.6], [SOURCES, 0.045, 0.3]],
	FORET: [[PRAIRIE, 0.20, 0.9], [MARAIS, 0.10, 0.6], [PRAIRIE, 0.12, 0.8], [CHAMPI, 0.06, 0.4], [CIEL, 0.07, 0.3]],
	CIEL: [[FORET, 0.20, 1.1], [PRAIRIE, 0.20, 0.9], [CORAIL, 0.08, 0.5]],
	FEU: [[ROUGE, 0.14, 0.9], [PRAIRIE, 0.10, 0.8], [FORET, 0.08, 0.7]],
}


## Un milieu n'est pas un rond : c'est une ligne courbe avec une épaisseur, ou un anneau autour d'une ligne.
class Zone:
	var milieu := 0
	var ou := Vector2.ZERO
	var rayon := 0.0  ## Demi-largeur.
	var poids_m := 0.0  ## Avance sur ses voisins : ce qui est emboîté doit gagner sur ce qui l'entoure.
	var anneau_m := 0.0  ## Pour un anneau : sa distance à la ligne.
	var points := PackedVector2Array()
	var portee_m := 0.0
	var coeur := Vector2.ZERO  ## Où mène son sentier.

	func _init(p_milieu: int, p_ou: Vector2, p_rayon: float, p_poids_m := 0.0) -> void:
		milieu = p_milieu
		ou = p_ou
		rayon = p_rayon
		poids_m = p_poids_m

	## Une ligne courbe qui passe par ou, de chaque côté.
	func allonger(cap: float, long_m: float, courbe: float) -> void:
		var avant := PackedVector2Array()
		var arriere := PackedVector2Array()
		var a := ou
		var b := ou
		for i in 2:
			a += Vector2.from_angle(cap + courbe * (i + 0.5)) * long_m / 4.0
			b -= Vector2.from_angle(cap - courbe * (i + 0.5)) * long_m / 4.0
			avant.append(a)
			arriere.append(b)
		points = PackedVector2Array([arriere[1], arriere[0], ou, avant[0], avant[1]])
		_mesurer()

	func _mesurer() -> void:
		portee_m = 0.0
		for p in points:
			portee_m = maxf(portee_m, p.distance_to(ou))
		portee_m += rayon + anneau_m + poids_m + 950.0

	## Combien on est à l'intérieur, en mètres. Négatif dehors.
	func dedans_m(est: float, nord: float) -> float:
		var ex := est - ou.x
		var ey := nord - ou.y
		if ex * ex + ey * ey > portee_m * portee_m:
			return -1e4
		var mini := INF
		for i in points.size() - 1:
			var ax := points[i].x
			var ay := points[i].y
			var ux := points[i + 1].x - ax
			var uy := points[i + 1].y - ay
			var t := clampf(((est - ax) * ux + (nord - ay) * uy) / (ux * ux + uy * uy), 0.0, 1.0)
			var dx := est - ax - t * ux
			var dy := nord - ay - t * uy
			mini = minf(mini, dx * dx + dy * dy)
		return rayon + poids_m - absf(sqrt(mini) - anneau_m)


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
var regions: Array[Zone] = []  ## Sur l'île, les grands milieux, chacun avec son sentier.
var zones: Array[Zone] = []  ## Sur l'île, tous, avec ceux qui sont emboîtés.
var terres: Array[Dictionary] = []  ## Au large : {milieu, ou, rayon, haut, falaise, phase, zones}

## Du sommet à l'atelier : est, nord, altitude.
var chemin := PackedVector3Array()
## Tous les chemins, celui du sommet en premier.
var traces: Array[PackedVector3Array] = []

var _eau_en: Callable  ## Altitude de l'eau d'une rivière à cet endroit, ou -INF.
var _caps: Array[Vector3] = []  ## Avancées et criques de la côte : longueur, azimut, largeur.
var _sentiers: Array[PackedVector2Array] = []
var _fin_sommet := 0  ## Les premiers segments sont ceux du chemin du sommet.
var _prevus: Array[PackedVector2Array] = []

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


## De grands milieux de tailles très inégales autour de la plaine, puis d'autres emboîtés dedans.
## Jamais devant la plage.
func _tirer_regions(hasard: RandomNumberGenerator, reglages: Reglages) -> void:
	var milieux := [FORET, FORET, ROUGE]
	if reglages.hostile > 0.2:
		milieux.append(FEU)
	if reglages.etrange > 0.1:
		milieux.append(CIEL)
	_melanger(milieux, hasard)
	var parts: Array[float] = []
	var somme := 0.0
	for i in milieux.size():
		parts.append(hasard.randf_range(0.55, 1.5))
		somme += parts[i]
	var azimut := plage_azimut + 0.72
	for i in milieux.size():
		var angle := (TAU - 1.44) * parts[i] / somme
		azimut += 0.5 * angle
		var r := hasard.randf_range(1650.0, 2150.0)
		if absf(wrapf(azimut - sommet_azimut(), -PI, PI)) < 0.5:
			r = 2450.0  # derrière la montagne, pas dessus
		var maxi_m := 760.0
		if milieux[i] == FEU:
			maxi_m = 300.0
		elif milieux[i] == CIEL:
			maxi_m = 300.0 * _poche(reglages)
		var rayon := minf(maxf(0.42 * angle * r, 330.0), maxi_m) * reglages.milieux
		var z := Zone.new(milieux[i], vers(azimut) * r, rayon)
		# Une langue vers le large, une bande le long de la côte, ou n'importe quoi entre les deux.
		z.allonger(PI / 2.0 - azimut + hasard.randf_range(-1.3, 1.3), hasard.randf_range(1.1, 2.6) * rayon + (500.0 if maxi_m > 500.0 else 250.0), hasard.randf_range(-0.9, 0.9))
		regions.append(z)
		zones.append(z)
		z.coeur = z.ou - vers(azimut) * 0.25 * z.rayon
		if z.milieu == FORET and z.ou.distance_to(sommet) > 1100.0:
			lacs.append(z.ou)
			z.coeur = z.ou - vers(azimut) * 2.5 * LAC_M
		_sentier_vers(z, azimut, hasard)
		azimut += 0.5 * angle
	_emboiter(hasard, reglages)


## Un sentier mène au cœur d'un milieu. Il contourne la montagne.
func _sentier_vers(z: Zone, azimut: float, hasard: RandomNumberGenerator) -> void:
	var passages := PackedVector2Array([vers(azimut) * 30.0, vers(azimut) * 260.0])
	var devant := wrapf(azimut - sommet_azimut(), -PI, PI)
	if absf(devant) < 0.8:
		passages.append(vers(sommet_azimut() + 0.95 * (1.0 if devant >= 0.0 else -1.0)) * 1350.0)
	else:
		for k in [0.33, 0.66]:
			passages.append(vers(azimut) * z.ou.length() * k + vers(azimut + PI / 2.0) * hasard.randf_range(-170.0, 170.0))
	passages.append(z.coeur)
	_sentiers.append(passages)


## La largeur d'un milieu bizarre. 1 au réglage de départ.
static func _poche(reglages: Reglages) -> float:
	return 0.4 + 0.6 * reglages.etrange


## Par endroits : des sources autour de la lave, du sel au fond du désert, des champignons sous la forêt, du corail sur
## la côte, un marais dans un creux. Un passage relie chacun au grand milieu d'à côté.
func _emboiter(hasard: RandomNumberGenerator, reglages: Reglages) -> void:
	var k := reglages.milieux
	var poche := _poche(reglages)
	for z in regions.duplicate():
		if hasard.randf() > 0.65 * reglages.etrange:
			continue
		var azimut := atan2(z.ou.x, z.ou.y)
		var cap := PI / 2.0 - azimut
		var n: Zone = null
		match z.milieu:
			FEU:
				n = Zone.new(SOURCES, z.ou, ANNEAU_M * k * poche, 30.0)
				n.anneau_m = z.rayon + 0.6 * ANNEAU_M * k * poche
				n.points = z.points
				n._mesurer()
				zones.append(n)
				continue
			ROUGE:
				n = Zone.new(SEL, z.ou + Vector2.from_angle(hasard.randf_range(0.0, TAU)) * 0.55 * z.rayon, 0.15 * poche * z.rayon, 0.75 * z.rayon)
			FORET:
				n = Zone.new(CHAMPI, z.ou + vers(azimut + PI / 2.0) * z.rayon * (1.0 if hasard.randf() < 0.5 else -1.0), 0.13 * poche * z.rayon, 0.45 * z.rayon)
			CIEL:
				n = Zone.new(CORAIL, vers(azimut + hasard.randf_range(-0.2, 0.2)) * 2750.0, 70.0 * k * poche, 260.0 * k)
				cap += PI / 2.0
		if n and n.ou.distance_to(sommet) > 800.0:
			n.allonger(cap + hasard.randf_range(-0.7, 0.7), hasard.randf_range(3.0, 6.0) * n.rayon, hasard.randf_range(-1.1, 1.1))
			zones.append(n)
			_sentiers.append(PackedVector2Array([z.coeur, 0.5 * (z.ou + n.ou) + vers(azimut) * 60.0, n.ou]))
	# Le marais prend la place la plus loin de la montagne, à cheval sur deux milieux.
	var mieux := 0.0
	var creux := Vector2.ZERO
	for i in 24:
		var azimut := plage_azimut + 0.85 + (TAU - 1.7) * i / 23.0
		var ou := vers(azimut) * 1950.0
		var libre := ou.distance_to(sommet)
		for z in regions:
			if z.milieu == FEU:
				libre = minf(libre, ou.distance_to(z.ou))
		for lac in lacs:
			libre = minf(libre, 600.0 + ou.distance_to(lac))
		if libre > mieux:
			mieux = libre
			creux = ou
	var marais := Zone.new(MARAIS, creux, 115.0 * k, 420.0 * k)
	marais.allonger(hasard.randf_range(0.0, TAU), hasard.randf_range(700.0, 1100.0) * k, hasard.randf_range(-1.2, 1.2))
	marais.coeur = creux
	zones.append(marais)
	_sentier_vers(marais, atan2(creux.x, creux.y), hasard)


## Au large, une terre de chaque grand milieu, et une petite de jardins suspendus : elles se partagent l'horizon sans se toucher.
func _tirer_terres(hasard: RandomNumberGenerator, reglages: Reglages, ile2_azimut: float) -> void:
	var tirees: Array = [
		{"milieu": ROUGE, "rayon": hasard.randf_range(6900.0, 7900.0), "haut": 55.0, "falaise": 55.0},
		{"milieu": GLACE, "rayon": hasard.randf_range(4200.0, 5200.0), "haut": 540.0, "falaise": 220.0},
		{"milieu": PRAIRIE, "rayon": hasard.randf_range(4000.0, 4900.0), "haut": 50.0, "falaise": 30.0},
		{"milieu": FORET, "rayon": hasard.randf_range(3300.0, 4200.0), "haut": 45.0, "falaise": 35.0},
	]
	if reglages.etrange > 0.1:
		tirees.append({"milieu": CIEL, "rayon": hasard.randf_range(1400.0, 1800.0), "haut": 35.0, "falaise": 30.0})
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
				"falaise": t.falaise, "phase": hasard.randf_range(0.0, TAU), "zones": _zones_de(t.milieu, vers(azimut) * t.loin, t.rayon, hasard, reglages)})
		azimut += t.demi + libre


## Sur une terre du large, les voisins serpentent autour de son centre sans jamais le couvrir.
func _zones_de(milieu: int, ou: Vector2, rayon: float, hasard: RandomNumberGenerator, reglages: Reglages) -> Array[Zone]:
	var liste: Array[Zone] = []
	var phase := hasard.randf_range(0.0, TAU)
	var voisins: Array = VOISINS[milieu]
	for i in voisins.size():
		var v: Array = voisins[i]
		if (v[0] == FEU and reglages.hostile <= 0.2) or (v[0] in BIZARRES and reglages.etrange <= 0.1):
			continue
		var a := phase + TAU * (i + hasard.randf_range(-0.25, 0.25)) / voisins.size()
		var loin := rayon * (0.66 if milieu == FEU else hasard.randf_range(0.42, 0.72))
		var z := Zone.new(v[0], ou + Vector2.from_angle(a) * loin, v[1] * rayon * reglages.milieux * (_poche(reglages) if v[0] in BIZARRES else 1.0), 0.0)
		z.allonger(a + hasard.randf_range(0.5, 2.6), v[2] * rayon, hasard.randf_range(-1.1, 1.1))
		liste.append(z)
		if z.milieu == FEU and reglages.etrange > 0.1:
			var s := Zone.new(SOURCES, z.ou, 0.45 * z.rayon + 60.0, 0.0)
			s.anneau_m = z.rayon + 60.0
			s.points = z.points
			s._mesurer()
			liste.append(s)
	return liste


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
func tracer_chemins(altitude_en: Callable, eau_en: Callable) -> void:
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
	for passages in _sentiers:
		_inscrire(_courbe(passages), altitude_en)
	var droite := rivage.orthogonal()
	_inscrire(_courbe([rivage * 24.0, rivage * 420.0 + droite * 130.0, rivage * 950.0 - droite * 170.0,
			rivage * 1550.0 + droite * 120.0, rivage * 2100.0 - droite * 60.0, cale - rivage * 45.0]), altitude_en)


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


## Distance au sentier prévu le plus proche, avant que les chemins ne soient tracés.
func ecart_sentier_m(ou: Vector2) -> float:
	if _prevus.is_empty():
		for passages in _sentiers:
			_prevus.append(_courbe(passages))
	var mieux := INF
	for ligne in _prevus:
		for p in ligne:
			mieux = minf(mieux, p.distance_to(ou))
	return mieux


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
