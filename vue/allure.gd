extends RefCounted
## Fait bouger un squelette. Rien n'est joué d'avance : le pas vient du chemin parcouru, les bras de ce que tiennent les mains.
## Un pied posé recule exactement à la vitesse du sol : il ne glisse pas.
## Repère du corps : pieds à l'origine, Y en haut, regard vers -Z. Les os portent les noms de Meshy.
##
## Simplifications : le corps n'a pas de masse, et un pied ne sent pas le caillou sous lui, seulement la pente.

const COTES := {"Left": -1.0, "Right": 1.0}
const MARCHE_M_S := 2.5
const COURSE_M_S := 6.5
const PAUME_M := 0.075  # du poignet au creux de la main
const TRONC := ["Hips", "Spine02", "Spine01", "Spine"]

# Ce qu'on lui dit à chaque image.
var vitesse := Vector3.ZERO  ## Dans le repère du corps, à plat.
var montee_m_s := 0.0
var au_sol := true
var nage := 0.0  ## 0 : à pied, 1 : il flotte.
var pente := Vector3.UP  ## La normale du sol, dans le repère du corps.
var regard := Vector2.ZERO  ## Où va la tête : vers la gauche, vers le haut, en radians.
var buste := Vector3.ZERO  ## Ce que le geste ajoute au dos, en radians : penché, tourné, incliné.
var mains := {"Left": {}, "Right": {}}  ## Vide : la main est libre. Sinon {ou, manche} ; manche nul : la main est à plat.

var phase := 0.0  ## Un tour : deux pas.
var paumes := {"Left": Vector3.ZERO, "Right": Vector3.ZERO}  ## Où sont vraiment les mains, bras au plus long compris.

var _os: Skeleton3D
var _i := {}
var _parent := {}
var _local := {}
var _repos := {}
var _g := {}  # la pose en cours, dans le repère du corps
var _bouge := 0.0
var _air := 0.0
var _tient := {"Left": 0.0, "Right": 0.0}
var _vers := Vector3.FORWARD
var _temps_s := 0.0


func _init(squelette: Skeleton3D) -> void:
	_os = squelette
	for i in _os.get_bone_count():
		var nom := _os.get_bone_name(i)
		_i[nom] = i
		_parent[nom] = _os.get_bone_name(_os.get_bone_parent(i)) if _os.get_bone_parent(i) >= 0 else ""
		_local[nom] = _os.get_bone_rest(i)
		_repos[nom] = _os.get_bone_global_rest(i)


## Un tour complet des jambes, en mètres : on allonge le pas avant de l'accélérer.
static func foulee_m(v: float) -> float:
	return 0.8 + 0.32 * minf(v, MARCHE_M_S) + 0.43 * maxf(0.0, v - MARCHE_M_S)


## La part du tour où le pied est posé. Sous la moitié, les deux pieds quittent parfois le sol : on court.
static func appui(v: float) -> float:
	return lerpf(0.6, 0.52, clampf(v / MARCHE_M_S, 0.0, 1.0)) if v < MARCHE_M_S else lerpf(0.52, 0.27, clampf((v - MARCHE_M_S) / (COURSE_M_S - MARCHE_M_S), 0.0, 1.0))


## Où est la cheville par rapport à sa place au repos : [avance, hauteur, bascule du pied]. p : 0 quand le talon touche.
static func pied(p: float, v: float) -> Vector3:
	var s := appui(v)
	var pas_m := foulee_m(v) * s
	var course := clampf((v - MARCHE_M_S) / (COURSE_M_S - MARCHE_M_S), 0.0, 1.0)
	if p < s:
		var fin := smoothstep(0.55, 1.0, p / s)
		return Vector3(pas_m * (0.5 - p / s), 0.06 * fin, lerpf(0.22 * (1.0 - smoothstep(0.0, 0.25, p / s)), -0.6, fin))
	var q := (p - s) / (1.0 - s)
	var leve := lerpf(0.11, 0.34, course) * sin(PI * pow(q, 0.75)) + 0.06 * (1.0 - smoothstep(0.0, 0.5, q))
	return Vector3(pas_m * (smoothstep(0.0, 1.0, q) - 0.5), leve, lerpf(-0.6 - 0.5 * course, 0.22, smoothstep(0.1, 0.9, q)))


func avancer(delta: float) -> void:
	_temps_s += delta
	var v := vitesse.length()
	_bouge = lerpf(_bouge, smoothstep(0.1, 0.8, v), 1.0 - exp(-10.0 * delta))
	_air = lerpf(_air, 0.0 if au_sol or nage > 0.5 else 1.0, 1.0 - exp(-9.0 * delta))
	if v > 0.1:
		_vers = vitesse / v
	if nage > 0.5:
		phase = fposmod(phase + (0.5 + 0.5 * v) * delta, 1.0)
	elif au_sol:
		phase = fposmod(phase + v / foulee_m(v) * delta, 1.0)
	_g.clear()
	_tronc(v)
	for cote: String in COTES:
		_jambe(cote, v)
		_bras(cote, v, delta)
	for nom: String in _i:
		if not _g.has(nom):
			_tourner(nom, Basis())
		var p: String = _parent[nom]
		var l: Transform3D = (_g[p] as Transform3D).affine_inverse() * _g[nom] if p else _g[nom]
		_os.set_bone_pose_position(_i[nom], l.origin)
		_os.set_bone_pose_rotation(_i[nom], l.basis.get_rotation_quaternion())


## L'os suit son parent, puis tourne autour des axes du corps.
func _tourner(nom: String, de: Basis) -> void:
	var p: String = _parent[nom]
	if p and not _g.has(p):
		_tourner(p, Basis())
	var t: Transform3D = (_g[p] if p else Transform3D()) * _local[nom]
	_g[nom] = Transform3D(de * t.basis, t.origin)


func _tronc(v: float) -> void:
	var course := clampf((v - MARCHE_M_S) / (COURSE_M_S - MARCHE_M_S), 0.0, 1.0)
	var tour := phase * TAU
	# Il se penche vers où il va, et rebondit deux fois par tour.
	var penche := _bouge * lerpf(0.05, 0.20, course) * (1.0 - nage)
	var axe := Vector3.UP.cross(_vers)
	_tourner("Hips", Basis(axe, 0.4 * penche) * Basis(Vector3.UP, _bouge * 0.10 * cos(tour)) * Basis(Vector3.RIGHT, -1.15 * nage * _bouge))
	var bas := _bouge * (lerpf(0.045, 0.075, course) + lerpf(0.016, 0.035, course) * cos(2.0 * tour - 0.9)) + 0.05 * _air
	var h: Transform3D = _g.Hips
	h.origin.y -= bas * (1.0 - nage)
	# Le bassin descend assez pour que la jambe posée touche le sol : c'est ce qui fait monter et descendre en marchant.
	for cote: String in COTES:
		var p := _p(cote)
		if p < appui(v) and au_sol and nage <= 0.0:
			var t := pied(p, v)
			var hanche: Vector3 = h * (_local[cote + "UpLeg"] as Transform3D).origin
			var cheville: Vector3 = _repos[cote + "Foot"].origin + _vers * t.x * _bouge + Vector3.UP * t.y * _bouge
			var jambe: float = (_local[cote + "Leg"] as Transform3D).origin.length() + (_local[cote + "Foot"] as Transform3D).origin.length() - 0.006
			var ecart := Vector2(cheville.x - hanche.x, cheville.z - hanche.z).length()
			h.origin.y -= maxf(0.0, hanche.y - cheville.y - sqrt(maxf(0.1, jambe * jambe - ecart * ecart)))
	h.origin += Vector3(0.0, 0.25, 0.0) * nage * _bouge
	_g.Hips = h
	var souffle := 0.012 * sin(1.7 * _temps_s) * (1.0 - _bouge)
	for nom: String in ["Spine02", "Spine01", "Spine"]:
		_tourner(nom, Basis(axe, 0.2 * penche) * Basis(Vector3.UP, buste.y / 3.0 - _bouge * 0.06 * cos(tour)) * Basis(Vector3.RIGHT, buste.x / 3.0 + souffle) * Basis(Vector3.BACK, buste.z / 3.0))
	# La tête garde le regard droit, même si le dos se penche.
	var cou := Basis(Vector3.UP, 0.4 * (regard.x - buste.y)) * Basis(Vector3.RIGHT, 0.4 * (regard.y - buste.x) + 0.35 * penche + 0.45 * nage * _bouge)
	_tourner("neck", cou)
	_tourner("Head", cou)


func _p(cote: String) -> float:
	return fposmod(phase + (0.5 if cote == "Left" else 0.0), 1.0)


func _jambe(cote: String, v: float) -> void:
	var p := _p(cote)
	var t := pied(p, v)
	var repos: Transform3D = _repos[cote + "Foot"]
	var ou := repos.origin + _vers * t.x * _bouge + Vector3.UP * t.y * _bouge
	# Le pied suit la pente du sol.
	ou.y -= clampf((pente.x * ou.x + pente.z * ou.z) / maxf(0.5, pente.y), -0.3, 0.3)
	var bascule := t.z * _bouge
	if _air > 0.01:
		var devant := 1.0 if cote == "Right" else -1.0
		var l := lerpf(0.20, 0.06, clampf(-0.25 * montee_m_s, 0.0, 1.0))  # il tend les jambes pour retomber
		ou = ou.lerp(repos.origin + Vector3(0.0, l + 0.06 * devant, -0.14 * devant), _air)
		bascule = lerpf(bascule, -0.35, _air)
	var hanche: Vector3 = (_g.Hips * (_local[cote + "UpLeg"] as Transform3D)).origin
	if nage > 0.0:
		var bat := sin(phase * TAU + (PI if cote == "Left" else 0.0))
		var droit: Vector3 = _g.Hips.basis * (_repos.Hips as Transform3D).basis.inverse() * Vector3.DOWN
		ou = ou.lerp(hanche + droit * 0.76 + (Vector3.UP if _bouge > 0.5 else Vector3.FORWARD) * 0.16 * bat, nage)
		bascule = lerpf(bascule, -0.8 - 1.1 * _bouge, nage)
	_plier(cote + "UpLeg", cote + "Leg", cote + "Foot", ou, Vector3(0.12 * COTES[cote], 0.0, -1.0))
	var sol := Basis(Quaternion(Vector3.UP, pente.lerp(Vector3.UP, 1.0 if t.y > 0.08 else 0.0).normalized()))
	var f: Transform3D = _g[cote + "Foot"]
	_g[cote + "Foot"] = Transform3D(sol * Basis(Vector3.RIGHT, bascule) * repos.basis, f.origin)
	if _i.has(cote + "ToeBase"):
		_tourner(cote + "ToeBase", Basis(Vector3.RIGHT, clampf(-0.7 * bascule, 0.0, 0.5) * float(p < appui(v)) * _bouge))


func _bras(cote: String, v: float, delta: float) -> void:
	var s: float = COTES[cote]
	var course := clampf((v - MARCHE_M_S) / (COURSE_M_S - MARCHE_M_S), 0.0, 1.0)
	# Le bras part avec la jambe d'en face.
	var va := cos(phase * TAU + (0.0 if cote == "Left" else PI))
	var leve := _bouge * (lerpf(0.42, 0.75, course) * va - 0.15 * course)
	var plie := 0.16 + _bouge * lerpf(0.30, 1.35, course) + _bouge * 0.25 * maxf(0.0, va)
	var ecarte := 0.05 + 0.7 * _air + 0.25 * nage
	if nage > 0.0:
		leve = lerpf(leve, 1.1 + 0.7 * _bouge + 0.5 * sin(phase * TAU), nage)
		ecarte += nage * 0.5 * (0.5 + 0.5 * cos(phase * TAU))
	_tourner(cote + "Shoulder", Basis())
	_tourner(cote + "Arm", Basis(Vector3.BACK, s * ecarte) * Basis(Vector3.RIGHT, leve))
	_tourner(cote + "ForeArm", Basis(Vector3.RIGHT, plie))
	_tourner(cote + "Hand", Basis())
	var but: Dictionary = mains[cote]
	_tient[cote] = move_toward(_tient[cote], 1.0 if but else 0.0, 6.0 * delta)
	if but:
		var libre: Vector3 = _g[cote + "Hand"].origin
		var manche: Vector3 = but.get("manche", Vector3.ZERO)
		var part := smoothstep(0.0, 1.0, _tient[cote])
		var coude := Vector3(0.75 * s, -0.9, 0.35)
		_plier(cote + "Arm", cote + "ForeArm", cote + "Hand", libre.lerp(but.ou, part), coude)
		# La paume, pas le poignet, arrive au but.
		var doigts := _doigts(cote, manche)
		_plier(cote + "Arm", cote + "ForeArm", cote + "Hand", libre.lerp(but.ou - doigts * PAUME_M, part), coude)
		if manche:
			doigts = _doigts(cote, manche)
			# Au repos les doigts pendent et le pouce est devant : le pouce va vers le bout du manche.
			var de := Basis(Vector3.DOWN.cross(Vector3.FORWARD), Vector3.DOWN, Vector3.FORWARD)
			var vers := Basis(doigts.cross(manche), doigts, manche)
			var h: Transform3D = _g[cote + "Hand"]
			var tenu := Basis((vers * de.transposed()).get_rotation_quaternion()) * (_repos[cote + "Hand"] as Transform3D).basis
			_g[cote + "Hand"] = Transform3D(h.basis.orthonormalized().slerp(tenu.orthonormalized(), part), h.origin)
	var main: Transform3D = _g[cote + "Hand"]
	paumes[cote] = main.origin + main.basis.orthonormalized() * (_repos[cote + "Hand"] as Transform3D).basis.orthonormalized().inverse() * Vector3.DOWN * PAUME_M


func _doigts(cote: String, manche: Vector3) -> Vector3:
	var d: Vector3 = (_g[cote + "Hand"].origin - _g[cote + "ForeArm"].origin).normalized()
	if manche:
		d = d - manche * d.dot(manche)
		d = d.normalized() if d.length() > 0.05 else manche.cross(Vector3.RIGHT).normalized()
	return d


## Deux os et un genou, ou un coude : le bout va au but, ou aussi loin que possible. sens : de quel côté ça plie.
func _plier(haut: String, bas: String, bout: String, but: Vector3, sens: Vector3) -> void:
	_g.erase(haut)
	_tourner(haut, Basis())
	var a: Vector3 = _g[haut].origin
	var l1: float = (_local[bas] as Transform3D).origin.length()
	var l2: float = (_local[bout] as Transform3D).origin.length()
	var vers := but - a
	var d := clampf(vers.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.003)
	var u := vers.normalized()
	var n := (sens - u * sens.dot(u)).normalized()
	var x := (d * d + l1 * l1 - l2 * l2) / (2.0 * d)
	var pli := a + u * x + n * sqrt(maxf(0.0, l1 * l1 - x * x))
	_diriger(haut, bas, pli)
	_tourner(bas, Basis())
	_diriger(bas, bout, a + u * d)
	_tourner(bout, Basis())


func _diriger(nom: String, suivant: String, vers: Vector3) -> void:
	var t: Transform3D = _g[nom]
	var est := (t.basis * (_local[suivant] as Transform3D).origin).normalized()
	_g[nom] = Transform3D(Basis(Quaternion(est, (vers - t.origin).normalized())) * t.basis, t.origin)
