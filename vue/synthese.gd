extends RefCounted
## Fabrique le son à partir de grandeurs simulées :
## - le couvercle : une plaque d'acier frappée, qui résonne sur ses fréquences propres ;
## - la fuite : un jet de gaz, dont le bruit monte très vite avec la vitesse (vitesse^3) ;
## - les bulles : chacune sonne comme une petite cloche, plus aiguë si elle est petite.
## - le sifflet : un tube fermé en haut, donc sa note et ses harmoniques impairs ;
## - l'eau qui tombe enferme des bulles d'air, l'eau sur le foyer siffle.
## Les niveaux sonores (constantes NIVEAU_*) sont réglés à l'oreille, pas calculés.

const FREQUENCE_HZ := 22050.0

# Plaque ronde à bord libre, acier, 20 cm, 0,5 kg donc 2 mm d'épaisseur :
# f = lambda / (2 pi a²) x racine(D / masse surfacique) = 48,4 Hz x lambda.
const MODES_HZ: Array[float] = [259.0, 435.0, 600.0, 992.0, 1055.0, 1621.0, 1708.0]
const COUPURE_CHOC_HZ := 800.0  # un choc à 0,1 m/s excite peu au-delà
const NIVEAU_CHOC := 1.2

const RHO_JET_KG_M3 := 0.6
const NIVEAU_JET := 6.0e-7

# Minnaert : f = 3,26 / rayon, donc des bulles de 7 à 0,7 mm de rayon.
const BULLES_HZ: Array[float] = [450.0, 720.0, 1150.0, 1850.0, 2950.0, 4700.0]
const TAILLE_CHAUDE := 1.2  # rang moyen dans la liste, pour les bulles qui montent
const TAILLE_FROIDE := 3.6  # elles s'écrasent avant de grandir
const DISPERSION_TAILLE := 1.1
const RESONANCE_BULLE := 0.96
const BULLES_PAR_J := 0.12
const NIVEAU_BULLE := 0.02
const BULLES_PAR_KG := 6000.0  # bulles d'air enfermées par l'eau qui tombe
const NIVEAU_SIFFLEMENT := 0.9
const NIVEAU_SIFFLET := 0.16
const SIFFLET_PLEIN_KG_S := 0.003  # au-delà, il ne chante guère plus fort
const HARMONIQUES := [[1.0, 1.0], [3.0, 0.22], [5.0, 0.07]]  # rang, part
const INAUDIBLE := 1e-5  # sous le dernier bit d'un son 16 bits

var debit_kg_s := 0.0
var surpression_pa := 0.0
var puissance_bulles_w := 0.0
var sous_ebullition_k := 0.0  ## Écart entre l'eau et sa température d'ébullition.
var eau_qui_tombe_kg_s := 0.0
var evaporation_kg_s := 0.0  ## Eau qui s'évapore d'un coup sur du métal très chaud.
var sifflets := {}  ## Chaque sifflet -> [fréquence en Hz, débit en kg/s].
var amortissement_s := 0.08
var niveau_jet := NIVEAU_JET

var _mode_1 := PackedFloat64Array()
var _mode_2 := PackedFloat64Array()
var _energie_modes := 0.0
var _jet := 0.0
var _bruit_avant := 0.0
var _chants := {}  # chaque sifflet -> {phase, niveau}
var _bulle_1 := PackedFloat64Array()
var _bulle_2 := PackedFloat64Array()


func _init() -> void:
	_mode_1.resize(MODES_HZ.size())
	_mode_2.resize(MODES_HZ.size())
	_bulle_1.resize(BULLES_HZ.size())
	_bulle_2.resize(BULLES_HZ.size())


## Les chocs s'ajoutent aux résonances en cours, ils ne les remplacent pas.
func frapper(vitesse_m_s: float) -> void:
	var coupure := COUPURE_CHOC_HZ * pow(vitesse_m_s / 0.1, 0.2)
	for i in MODES_HZ.size():
		var brillance := 1.0 / (1.0 + pow(MODES_HZ[i] / coupure, 2.0))
		# Le point de contact change à chaque choc, donc le dosage des modes aussi.
		var force := NIVEAU_CHOC * vitesse_m_s * brillance * randf_range(0.5, 1.5) / MODES_HZ.size()
		_mode_1[i] += force * sin(TAU * MODES_HZ[i] / FREQUENCE_HZ)
	_energie_modes = 1.0


## Rien ne sonne et rien ne résonne plus : inutile de calculer du silence.
func _est_muet() -> bool:
	if _energie_modes > 1e-5 or maxf(_jet, _jet_vise()) > INAUDIBLE:
		return false
	if puissance_bulles_w > 0.0 or eau_qui_tombe_kg_s > 0.0:
		return false
	if sifflets.values().any(func(s: Array) -> bool: return s[1] > 0.0) or _chants.values().any(func(c: Dictionary) -> bool: return c.niveau > INAUDIBLE):
		return false
	for m in _bulle_1.size():
		if absf(_bulle_1[m]) + absf(_bulle_2[m]) > INAUDIBLE:
			return false
	return true


## Le son monte et s'éteint en quelques centièmes de seconde, le temps que le tube se mette à vibrer.
func _chanter(sortie: PackedVector2Array) -> void:
	for id: String in _chants.keys():
		if not sifflets.has(id):
			_chants.erase(id)
	for id: String in sifflets:
		if not _chants.has(id):
			_chants[id] = {"phase": 0.0, "niveau": 0.0}
		var chant: Dictionary = _chants[id]
		var vise := NIVEAU_SIFFLET * sqrt(clampf(sifflets[id][1] / SIFFLET_PLEIN_KG_S, 0.0, 1.0))
		var pas: float = TAU * sifflets[id][0] / FREQUENCE_HZ
		var phase: float = chant.phase
		var niveau: float = chant.niveau
		if maxf(vise, niveau) < INAUDIBLE:
			continue
		for i in sortie.size():
			niveau += (vise - niveau) * 0.0015
			phase = fmod(phase + pas, TAU)
			var son := 0.0
			for h: Array in HARMONIQUES:
				if h[0] * pas < PI:
					son += h[1] * sin(h[0] * phase)
			sortie[i] += Vector2.ONE * son * niveau
		chant.phase = phase
		chant.niveau = niveau


func _jet_vise() -> float:
	var vitesse_m_s := sqrt(2.0 * absf(surpression_pa) / RHO_JET_KG_M3)
	var aire_mm2 := absf(debit_kg_s) / maxf(1.0, RHO_JET_KG_M3 * vitesse_m_s) * 1e6
	return minf(0.3, niveau_jet * sqrt(aire_mm2) * pow(vitesse_m_s, 3.0) / 10.0
			+ NIVEAU_SIFFLEMENT * sqrt(evaporation_kg_s))


func generer(nb: int) -> PackedVector2Array:
	var sortie := PackedVector2Array()
	sortie.resize(nb)
	if _est_muet():
		return sortie  # des zéros
	var modes_actifs := _energie_modes > 1e-5
	var rayon := exp(-1.0 / (amortissement_s * FREQUENCE_HZ))
	var a1 := PackedFloat64Array()
	for f in MODES_HZ:
		a1.append(2.0 * rayon * cos(TAU * f / FREQUENCE_HZ))
	var a2 := -rayon * rayon

	var jet_vise := _jet_vise()

	var bulles_ebullition := puissance_bulles_w * BULLES_PAR_J
	var bulles_chute := eau_qui_tombe_kg_s * BULLES_PAR_KG
	var bulles_par_s := bulles_ebullition + bulles_chute
	# Les bulles d'air de la chute ont une taille moyenne, entre l'eau chaude et l'eau froide.
	var froid := clampf(sous_ebullition_k / 10.0, 0.0, 1.0)
	froid = (froid * bulles_ebullition + 0.6 * bulles_chute) / maxf(1e-6, bulles_par_s)
	var chance := minf(0.5, bulles_par_s / FREQUENCE_HZ)
	var b1 := PackedFloat64Array()
	for f in BULLES_HZ:
		b1.append(2.0 * RESONANCE_BULLE * cos(TAU * f / FREQUENCE_HZ))
	var b2 := -RESONANCE_BULLE * RESONANCE_BULLE

	for i in nb:
		var son := 0.0
		if modes_actifs:
			for m in a1.size():
				var y := _mode_1[m]
				son += y
				_mode_1[m] = a1[m] * y + a2 * _mode_2[m]
				_mode_2[m] = y
		_jet += (jet_vise - _jet) * 0.005
		var bruit := randf_range(-1.0, 1.0)
		son += (bruit - _bruit_avant) * _jet  # surtout des aigus : l'ouverture est très fine
		_bruit_avant = bruit

		if randf() < chance:
			var rang := roundi(randfn(lerpf(TAILLE_CHAUDE, TAILLE_FROIDE, froid), DISPERSION_TAILLE))
			# Dans l'eau froide, la bulle s'écrase : c'est plus bruyant qu'une bulle qui monte.
			_bulle_1[clampi(rang, 0, b1.size() - 1)] += randf_range(-1.0, 1.0) * NIVEAU_BULLE * (1.0 + froid)
		for m in b1.size():
			var y := _bulle_1[m]
			son += y
			_bulle_1[m] = b1[m] * y + b2 * _bulle_2[m]
			_bulle_2[m] = y
		son = tanh(son)  # adoucit les crêtes au lieu de les couper
		sortie[i] = Vector2(son, son)
	_energie_modes *= exp(-nb / (amortissement_s * FREQUENCE_HZ))
	if not modes_actifs:
		_mode_1.fill(0.0)
		_mode_2.fill(0.0)
	_chanter(sortie)
	return sortie
