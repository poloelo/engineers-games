extends RefCounted
## Fabrique les sons de la forge, une fois pour toutes, sans aucun fichier.
## Chaque choc est une somme de résonances qui s'éteignent, plus un bref claquement.
## Ce qui change d'un coup à l'autre (force, épaisseur, chaleur) règle le volume et la hauteur au moment de jouer.
## Fréquences et niveaux sont réglés au jugé, pas calculés.

const HZ := 22050

static var _faits := {}
static var _verrou := Mutex.new()


static func prendre(nom: String) -> AudioStreamWAV:
	_verrou.lock()
	if nom not in _faits:
		_faits[nom] = _faire(nom)
	var s: AudioStreamWAV = _faits[nom]
	_verrou.unlock()
	return s


## À lancer dans un fil à part : le premier coup n'attend pas.
static func preparer() -> void:
	for nom in ["enclume", "cuivre", "mat", "feu", "chalumeau", "goutte", "anneau", "pose", "refus", "grince", "boum", "piston", "eau", "fend"]:
		prendre(nom)


static func _faire(nom: String) -> AudioStreamWAV:
	match nom:
		"enclume":  # un gros bloc et une masse de fer : aigu, long
			return _choc(1.3, [[412.0, 0.5, 0.10], [1130.0, 0.9, 0.22], [1874.0, 0.8, 0.34], [2741.0, 0.6, 0.30], [3960.0, 0.45, 0.20], [5230.0, 0.3, 0.12]], 0.5, 0.002)
		"cuivre":  # la plaque seule, qui vibre : plus grave, plus courte
			return _choc(0.7, [[318.0, 0.8, 0.09], [596.0, 0.7, 0.13], [873.0, 0.6, 0.11], [1391.0, 0.4, 0.07], [2010.0, 0.25, 0.05]], 0.25, 0.003)
		"mat":  # ce que le cuivre absorbe, et la souche dessous
			return _choc(0.35, [[62.0, 1.6, 0.06], [97.0, 1.2, 0.05], [171.0, 0.7, 0.03]], 1.1, 0.012)
		"pose":
			return _choc(0.5, [[240.0, 0.5, 0.04], [733.0, 0.5, 0.08], [1290.0, 0.35, 0.06]], 0.5, 0.008)
		"refus":
			return _choc(0.25, [[130.0, 1.0, 0.03], [205.0, 0.6, 0.03]], 0.5, 0.01)
		"goutte":  # une perle de brasure qui prend
			return _choc(0.35, [[880.0, 0.5, 0.06], [1766.0, 0.35, 0.05], [2640.0, 0.15, 0.03]], 0.05, 0.002)
		"piston":  # la vapeur lâchée d'un coup dans le cylindre
			return _choc(0.18, [[74.0, 0.5, 0.03]], 1.0, 0.03)
		"fend":  # le cuivre froid qui s'ouvre : sec et aigu
			return _choc(0.3, [[2310.0, 0.4, 0.02], [3650.0, 0.3, 0.015]], 1.0, 0.004)
		"eau":
			return _boucle(1.5, _chuinte)
		"boum":  # la paroi lâche : un claquement, puis l'air poussé
			return _souffle_de_rupture()
		"grince":
			return _grincement()
		"feu":
			return _boucle(3.0, _feu)
		"chalumeau":
			return _boucle(1.5, _chalumeau)
		"anneau":
			return _balayage()
	return null


## modes : [fréquence Hz, niveau, durée en s avant d'être 2,7 fois plus faible].
static func _choc(duree_s: float, modes: Array, claque: float, claque_s: float) -> AudioStreamWAV:
	var h := RandomNumberGenerator.new()
	h.seed = 7
	var son := PackedFloat32Array()
	son.resize(int(duree_s * HZ))
	for m: Array in modes:
		# Un résonateur : chaque point se déduit des deux d'avant, sans calculer de sinus.
		var r := exp(-1.0 / (m[2] * HZ))
		var a := 2.0 * r * cos(TAU * m[0] / HZ)
		var b := -r * r
		var y1: float = 0.0
		var y2: float = -m[1] * sin(TAU * m[0] / HZ)
		for i in son.size():
			var y := a * y1 + b * y2
			son[i] += y
			y2 = y1
			y1 = y
	var doux := 0.0
	for i in mini(son.size(), int(8.0 * claque_s * HZ)):
		doux = lerpf(doux, h.randf_range(-1.0, 1.0), 0.6)
		son[i] += claque * doux * exp(-i / (claque_s * HZ))
	return _wav(son, false)


static func _souffle_de_rupture() -> AudioStreamWAV:
	var h := RandomNumberGenerator.new()
	h.seed = 3
	var son := PackedFloat32Array()
	son.resize(int(2.2 * HZ))
	var grave := 0.0
	var moyen := 0.0
	var phase := 0.0
	for i in son.size():
		var t := float(i) / HZ
		var b := h.randf_range(-1.0, 1.0)
		grave = lerpf(grave, b, 0.02)
		moyen = lerpf(moyen, b, 0.25)
		phase += TAU * (38.0 + 55.0 * exp(-t / 0.07)) / HZ
		son[i] = 1.4 * sin(phase) * exp(-t / 0.28) + 1.5 * b * exp(-t / 0.006) + 1.6 * moyen * exp(-t / 0.11) + 5.0 * grave * exp(-t / 0.55)
	return _wav(son, false)


## Le métal qui s'étire : des petites ruptures serrées, de plus en plus graves.
static func _grincement() -> AudioStreamWAV:
	var h := RandomNumberGenerator.new()
	h.seed = 11
	var son := PackedFloat32Array()
	son.resize(int(0.8 * HZ))
	var phase := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var a := 2.0 * 0.995 * cos(TAU * 610.0 / HZ)
	for i in son.size():
		var t := float(i) / HZ
		phase += (95.0 - 50.0 * t + 12.0 * sin(t * 31.0)) / HZ
		var coup := 0.0
		if phase >= 1.0:
			phase -= 1.0
			coup = h.randf_range(0.5, 1.0)
		var y := a * y1 - 0.990 * y2 + coup
		y2 = y1
		y1 = y
		son[i] = y * 0.25 * sin(PI * minf(1.0, t / 0.8))
	return _wav(son, false)


static func _balayage() -> AudioStreamWAV:
	var son := PackedFloat32Array()
	son.resize(int(1.9 * HZ))
	var p := 0.0
	for i in son.size():
		var t := float(i) / HZ
		p += TAU * (196.0 + 98.0 * t / 1.7) / HZ
		var force := minf(1.0, t / 0.15) * clampf((1.9 - t) / 0.3, 0.0, 1.0)
		son[i] = force * (0.5 * sin(p) + 0.3 * sin(1.5 * p + 0.4 * sin(TAU * 5.0 * t)) + 0.12 * sin(4.0 * p))
	return _wav(son, false)


static func _feu(h: RandomNumberGenerator, son: PackedFloat32Array) -> PackedFloat32Array:
	var grave := 0.0
	var craque := 0.0
	for i in son.size():
		var b := h.randf_range(-1.0, 1.0)
		grave = lerpf(grave, b, 0.03)
		if h.randf() < 9.0 / HZ:
			craque = h.randf_range(0.15, 0.8)
		craque *= 0.992
		son[i] = 2.2 * grave * (1.0 + 0.3 * sin(TAU * 2.0 * i / HZ)) + craque * b
	return son


static func _chalumeau(h: RandomNumberGenerator, son: PackedFloat32Array) -> PackedFloat32Array:
	var avant := 0.0
	var moyen := 0.0
	for i in son.size():
		var b := h.randf_range(-1.0, 1.0)
		moyen = lerpf(moyen, b, 0.18)
		son[i] = 0.35 * (b - avant) + 0.9 * moyen
		avant = b
	return son


static func _chuinte(h: RandomNumberGenerator, son: PackedFloat32Array) -> PackedFloat32Array:
	var avant := 0.0
	for i in son.size():
		var b := h.randf_range(-1.0, 1.0)
		son[i] = b - avant
		avant = lerpf(avant, b, 0.8)
	return son


## Un bruit qui se mord la queue : la fin est fondue dans le début.
static func _boucle(duree_s: float, faire: Callable) -> AudioStreamWAV:
	var h := RandomNumberGenerator.new()
	h.seed = 5
	var nb := int(duree_s * HZ)
	var fondu := HZ / 4
	var long := PackedFloat32Array()
	long.resize(nb + fondu)
	long = faire.call(h, long)
	for i in fondu:
		var k := float(i) / fondu
		long[i] = long[i] * sqrt(k) + long[nb + i] * sqrt(1.0 - k)
	return _wav(long.slice(0, nb), true)


static func _wav(son: PackedFloat32Array, boucle: bool) -> AudioStreamWAV:
	var haut := 1e-6
	for v in son:
		haut = maxf(haut, absf(v))
	var octets := PackedByteArray()
	octets.resize(son.size() * 2)
	for i in son.size():
		octets.encode_s16(2 * i, int(son[i] / haut * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = HZ
	s.data = octets
	if boucle:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = son.size()
	return s
