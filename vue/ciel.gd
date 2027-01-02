extends RefCounted
## Le ciel de la planète où l'on est, et les autres planètes dans ce ciel.
## Leur image vient du même relief que leur sol : ce qu'on voit d'ici est ce qu'on trouve là-bas.

const Planete := preload("res://monde/planete.gd")
const Astres := preload("res://monde/astres.gd")
const Archipel := preload("res://monde/archipel.gd")
const Relief := preload("res://monde/relief.gd")

const LARGE := 256
const HAUT := 128
const NEIGE := Color(0.86, 0.91, 0.96)
## Couleur de chaque milieu vu de loin, à l'écran : la moyenne de vue/peinture.gdshaderinc.
const MILIEUX: Array[Color] = [Color(0.25, 0.40, 0.23), Color(0.83, 0.55, 0.40), Color(0.52, 0.66, 0.56), Color(0.30, 0.27, 0.29),
		Color(0.84, 0.90, 0.96), Color(0.36, 0.38, 0.46), Color(0.92, 0.83, 0.83), Color(0.93, 0.83, 0.65), Color(0.40, 0.44, 0.24), Color(0.92, 0.75, 0.66)]
const PRAIRIE := Color(0.54, 0.64, 0.35)
const MERS: Array[Color] = [Color(0.08, 0.36, 0.62), Color(0.93, 0.34, 0.07), Color(0.58, 0.66, 0.12), Color(0.80, 0.88, 0.96)]

var _planete: Planete
var _soleil: DirectionalLight3D
var _air: Environment
var _matiere: ShaderMaterial
var _tache := -1
var _a_peindre := false
var _images: Array[Image] = []


func _init(planete: Planete, soleil: DirectionalLight3D, air: Environment) -> void:
	_planete = planete
	_soleil = soleil
	_air = air
	_matiere = air.sky.sky_material as ShaderMaterial
	oublier()


func attendre() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


## Les planètes vues du ciel reprennent leur couleur moyenne, en attendant d'être peintes.
func oublier() -> void:
	attendre()
	_images.clear()
	for f in _planete.astres:
		var unie := Image.create(LARGE, HAUT, false, Image.FORMAT_RGB8)
		unie.fill(MERS[f.mer])
		_images.append(unie)
	_donner()
	_a_peindre = true


## Peint les planètes hors du fil principal, une fois que le sol autour du joueur est prêt : il passe avant.
func peindre_si_besoin() -> void:
	if not _a_peindre:
		return
	_a_peindre = false
	var reliefs := _planete.reliefs.duplicate()
	var fiches := _planete.astres.duplicate()
	var images := _images
	_tache = WorkerThreadPool.add_task(func() -> void:
		for i in reliefs.size():
			images[i] = _peindre_une(reliefs[i], fiches[i]))


static func _peindre_une(relief: Relief, f: Astres.Fiche) -> Image:
	var octets := PackedByteArray()
	octets.resize(3 * LARGE * HAUT)
	for j in HAUT:
		var y := cos(PI * (j + 0.5) / HAUT)
		var q := sqrt(1.0 - y * y)
		var avant := 0.0
		for i in LARGE:
			var a := TAU * (i + 0.5) / LARGE
			var trouvees := []
			var h := relief.altitude_m(q * cos(a), y, q * sin(a), trouvees)
			var c := MERS[f.mer]
			if h > 0.0:
				var parts := relief.milieux_en(q * cos(a), y, q * sin(a), h, trouvees if relief.fiche else [])
				var reste := 1.0
				c = Color(0.0, 0.0, 0.0)
				for m in Archipel.NB:
					c += MILIEUX[m] * parts[m]
					reste -= parts[m]
				c = (c + PRAIRIE * maxf(0.0, reste)) * f.teinte
				c = c.lerp(NEIGE, smoothstep(f.neige_m, f.neige_m + 60.0, h))
				if f.mer == Astres.Mer.LAVE and relief.lave(PackedFloat64Array([q * cos(a), y, q * sin(a)]), h) > 0.5:
					c = MERS[1]
				c *= clampf(1.0 + (h - avant) / (0.02 * f.rayon_m), 0.7, 1.25) if i else 1.0  # un peu de modelé
			elif f.mer == Astres.Mer.EAU:
				c = c.lerp(Color(0.24, 0.62, 0.70), smoothstep(-60.0, -5.0, h))
			avant = h
			var k := 3 * (j * LARGE + i)
			octets[k] = int(255.0 * clampf(c.r, 0.0, 1.0))
			octets[k + 1] = int(255.0 * clampf(c.g, 0.0, 1.0))
			octets[k + 2] = int(255.0 * clampf(c.b, 0.0, 1.0))
	return Image.create_from_data(LARGE, HAUT, false, Image.FORMAT_RGB8, octets)


func _donner() -> void:
	var copies: Array[Image] = []
	for image in _images:
		var copie := image.duplicate() as Image
		copie.generate_mipmaps()
		copies.append(copie)
	var cartes := Texture2DArray.new()
	cartes.create_from_images(copies)
	_matiere.set_shader_parameter("cartes", cartes)


## A appeler à chaque image. sans_sol : la planète où l'on est n'a pas encore de morceaux à montrer.
func suivre(oeil: Vector3, haut: Vector3, altitude_m: float, sans_sol: bool) -> void:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		attendre()
		_donner()
	var f := _planete.astres[_planete.ici]
	var est := _planete.repere_depart().basis.x
	var cote := (est - haut * est.dot(haut)).normalized() if absf(est.dot(haut)) < 0.99 else haut.cross(_planete.repere_depart().basis.z).normalized()
	_matiere.set_shader_parameter("haut", haut)
	_matiere.set_shader_parameter("cote", cote)
	var air := exp(-altitude_m / f.air_m)
	_matiere.set_shader_parameter("air", air)
	_matiere.set_shader_parameter("zenith", f.zenith)
	_matiere.set_shader_parameter("horizon", f.horizon)
	_matiere.set_shader_parameter("teinte_nuages", f.nuages)
	_matiere.set_shader_parameter("couverture", f.couverture)
	_matiere.set_shader_parameter("brume", clampf(f.brume_par_m / 0.0020, 0.0, 1.0) * air)
	_air.fog_density = f.brume_par_m * air * air
	_air.fog_light_color = f.horizon.lerp(f.zenith, 0.1)
	_air.ambient_light_color = f.ambiance
	_air.ambient_light_energy = f.ambiance_force
	# Ce qu'on voit des autres : une direction, et le sinus de leur demi-largeur.
	var vus: Array[Vector4] = []
	var airs: Array[Vector4] = []
	for i in _planete.astres.size():
		var g := _planete.astres[i]
		var o := _planete.origine
		var vers := Vector3(g.x_m - o.x_m - oeil.x, g.y_m - o.y_m - oeil.y, g.z_m - o.z_m - oeil.z)
		var d := vers / vers.length()
		vus.append(Vector4(d.x, d.y, d.z, minf(0.999, g.rayon_m / vers.length()) if i != _planete.ici or sans_sol and altitude_m > 0.3 * g.rayon_m else 0.0))
		airs.append(Vector4(g.horizon.r, g.horizon.g, g.horizon.b, clampf(0.35 + 400.0 * g.brume_par_m, 0.0, 0.8)))
	_matiere.set_shader_parameter("astres", vus)
	_matiere.set_shader_parameter("airs", airs)
