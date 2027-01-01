extends RefCounted
## Les bruits de la récolte, calculés une fois au lancement : des objets frappés qui résonnent sur
## leurs fréquences propres, plus un souffle de bruit pour ce qui s'écrase. Le jeu choisit ensuite
## la force et la hauteur d'après l'énergie et la masse. Fréquences et durées réglées à vue, pas mesurées.

const HZ := 22050

static var _sons := {}


static func son(nom: String) -> AudioStreamWAV:
	if _sons.is_empty():
		_fabriquer()
	return _sons[nom]


static func _fabriquer() -> void:
	var h := RandomNumberGenerator.new()
	h.seed = 1
	_sons.hache_bois = _wav(_frappe(h, 0.35, [[118.0, 1.0, 0.055], [205.0, 0.8, 0.045], [342.0, 0.5, 0.030], [610.0, 0.3, 0.018]], 0.5, 0.010, 0.35))
	_sons.pioche_bois = _wav(_frappe(h, 0.3, [[150.0, 1.0, 0.045], [270.0, 0.6, 0.030]], 0.35, 0.008, 0.2))
	_sons.pioche_pierre = _wav(_frappe(h, 0.7, [[230.0, 0.8, 0.030], [1870.0, 0.30, 0.16], [3120.0, 0.22, 0.12], [4730.0, 0.14, 0.08], [6900.0, 0.08, 0.05]], 0.6, 0.006, 0.9))
	_sons.cuivre = _wav(_frappe(h, 0.6, [[310.0, 0.7, 0.05], [940.0, 0.35, 0.10], [1480.0, 0.25, 0.09], [2600.0, 0.10, 0.05]], 0.3, 0.005, 0.6))
	_sons.terre = _wav(_frappe(h, 0.25, [[82.0, 1.0, 0.045], [140.0, 0.5, 0.03]], 0.5, 0.03, 0.08))
	_sons.sol_bois = _wav(_frappe(h, 0.5, [[74.0, 1.0, 0.10], [133.0, 0.8, 0.08], [248.0, 0.4, 0.05]], 0.5, 0.05, 0.08))
	_sons.sol_pierre = _wav(_frappe(h, 0.35, [[120.0, 1.0, 0.05], [390.0, 0.5, 0.025], [820.0, 0.3, 0.015]], 0.6, 0.02, 0.3))
	_sons.prise = _wav(_frappe(h, 0.15, [[210.0, 0.5, 0.02], [420.0, 0.3, 0.012]], 0.3, 0.012, 0.15))
	_sons.fente = _wav(_craquements(h, 0.22, 9, 1500.0, 0.006, 0.6))
	_sons.rupture = _wav(_craquements(h, 0.9, 34, 620.0, 0.014, 1.0))
	_sons.grince = _wav(_grincement(h, 0.9))
	_sons.souffle = _wav(_souffle(h, 0.28, 0.25))
	_sons.feuilles = _wav(_souffle(h, 1.3, 0.55))


## modes : [fréquence, force, durée en s]. bruit : ce qui s'écrase, pendant bruit_s. clair : de 0 sourd à 1 aigu.
static func _frappe(h: RandomNumberGenerator, duree: float, modes: Array, bruit: float, bruit_s: float, clair: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(duree * HZ))
	var filtre := 0.0
	for i in s.size():
		var t := float(i) / HZ
		var v := 0.0
		for m: Array in modes:
			v += m[1] * exp(-t / m[2]) * sin(TAU * m[0] * t)
		filtre += (h.randf_range(-1, 1) - filtre) * clampf(clair, 0.02, 1.0)
		v += bruit * exp(-t / bruit_s) * filtre / sqrt(maxf(clair, 0.05))
		s[i] = v * minf(1.0, t / 0.0006)
	return s


## Des fibres ou des grains qui lâchent l'un après l'autre, de moins en moins serrés.
static func _craquements(h: RandomNumberGenerator, duree: float, nb: int, hz: float, chacun_s: float, grave: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(duree * HZ))
	for k in nb:
		var debut := int(pow(h.randf(), 1.8) * 0.85 * s.size())
		var f := hz * h.randf_range(0.5, 2.2)
		var force := h.randf_range(0.25, 1.0) * (1.0 - 0.6 * debut / s.size())
		for i in mini(int(8.0 * chacun_s * HZ), s.size() - debut):
			var t := float(i) / HZ
			s[debut + i] += force * exp(-t / chacun_s) * (sin(TAU * f * t) + 0.6 * h.randf_range(-1, 1) + 0.5 * grave * sin(TAU * 0.31 * f * t))
	return s


## Le bois qui plie : il colle et glisse, de plus en plus vite.
static func _grincement(h: RandomNumberGenerator, duree: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(duree * HZ))
	var phase := 0.0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	for i in s.size():
		var t := float(i) / s.size()
		phase += lerpf(38.0, 74.0, t * t) * (1.0 + 0.10 * sin(31.0 * t)) / HZ
		var impulsion := 0.0
		if phase >= 1.0:
			phase -= 1.0
			impulsion = h.randf_range(0.5, 1.0)
		var ya := 2.0 * 0.985 * cos(TAU * 430.0 / HZ) * a.x - 0.985 * 0.985 * a.y + impulsion
		a = Vector2(ya, a.x)
		var yb := 2.0 * 0.98 * cos(TAU * 790.0 / HZ) * b.x - 0.98 * 0.98 * b.y + impulsion
		b = Vector2(yb, b.x)
		s[i] = (ya + 0.6 * yb) * sin(PI * t)
	return s


static func _souffle(h: RandomNumberGenerator, duree: float, clair: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(duree * HZ))
	var bas := 0.0
	var haut := 0.0
	for i in s.size():
		var t := float(i) / s.size()
		bas += (h.randf_range(-1, 1) - bas) * clair
		haut += (bas - haut) * 0.06
		s[i] = (bas - haut) * pow(sin(PI * pow(t, 0.6)), 2.0)
	return s


static func _wav(s: PackedFloat32Array) -> AudioStreamWAV:
	var pire := 1e-6
	for v in s:
		pire = maxf(pire, absf(v))
	var octets := PackedByteArray()
	octets.resize(2 * s.size())
	for i in s.size():
		var fin := minf(1.0, (s.size() - i) / 200.0)
		octets.encode_s16(2 * i, int(30000.0 * s[i] / pire * fin))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = HZ
	w.data = octets
	return w
