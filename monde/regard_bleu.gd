extends RefCounted
## D'où on regarde le monde bleu en volume : une caméra qui tourne autour d'un point, et le passage
## entre les pixels et la feuille. La feuille est en x, y ; z vient vers celui qui regarde.

const OUVERTURE_RAD := 0.6
const DEPART := Vector3(-0.1, -0.14, 0.0)
const LACET_RAD := 0.45
const TANGAGE_RAD := 0.28
const LACET_MAX_RAD := 1.3  # au-delà on verrait la feuille par la tranche, et la souris n'y viserait plus rien
const TANGAGE_MIN_RAD := -0.5
const LOIN_M := 3.6
const LOIN_MIN_M := 0.35
const LOIN_MAX_M := 7.0
const RAD_PAR_PX := 0.006

var cible := DEPART
var lacet_rad := LACET_RAD
var tangage_rad := TANGAGE_RAD
var loin_m := LOIN_M
var cadre := Rect2(0.0, 0.0, 1152.0, 648.0)  ## Où la vue se dessine, en pixels.


func recentrer() -> void:
	cible = DEPART
	lacet_rad = LACET_RAD
	tangage_rad = TANGAGE_RAD
	loin_m = LOIN_M


## Se place pour voir tout cela.
func montrer(b: AABB) -> void:
	_viser(b.get_center())
	var large := maxf(b.size.y + 0.5 * b.size.z, (b.size.x + 0.5 * b.size.z) * cadre.size.y / cadre.size.x)
	loin_m = clampf(1.12 * 0.5 * large / tan(0.5 * OUVERTURE_RAD) + 0.5 * b.size.z, LOIN_MIN_M, LOIN_MAX_M)


func camera() -> Transform3D:
	var b := Basis(Vector3.UP, lacet_rad) * Basis(Vector3.RIGHT, -tangage_rad)
	return Transform3D(b, cible + b.z * loin_m)


func _focale_px() -> float:
	return 0.5 * cadre.size.y / tan(0.5 * OUVERTURE_RAD)


func projeter(p: Vector3) -> Vector2:
	var q := camera().affine_inverse() * p
	return cadre.get_center() + Vector2(q.x, -q.y) * _focale_px() / maxf(0.01, -q.z)


func metres_par_px(p: Vector3) -> float:
	return maxf(0.01, -(camera().affine_inverse() * p).z) / _focale_px()


## Où le regard qui passe par ce pixel traverse la feuille placée à cette profondeur.
func sur(pixel: Vector2, z_m: float) -> Vector2:
	var c := camera()
	var e := (pixel - cadre.get_center()) / _focale_px()
	var d := c.basis * Vector3(e.x, -e.y, -1.0)
	var p := c.origin + d * clampf((z_m - c.origin.z) / minf(-1e-3, d.z), 0.0, 50.0)
	return Vector2(p.x, p.y)


func tourner(pas_px: Vector2) -> void:
	lacet_rad = clampf(lacet_rad - pas_px.x * RAD_PAR_PX, -LACET_MAX_RAD, LACET_MAX_RAD)
	tangage_rad = clampf(tangage_rad + pas_px.y * RAD_PAR_PX, TANGAGE_MIN_RAD, LACET_MAX_RAD)


func glisser(pas_px: Vector2) -> void:
	var b := camera().basis
	_viser(cible - (b.x * pas_px.x - b.y * pas_px.y) * loin_m / _focale_px())


## Le point visé reste sous la souris.
func approcher(facteur: float, vers: Vector3) -> void:
	var avant := loin_m
	loin_m = clampf(loin_m / facteur, LOIN_MIN_M, LOIN_MAX_M)
	_viser(vers + (cible - vers) * loin_m / avant)


func _viser(p: Vector3) -> void:
	cible = p.clamp(Vector3(-2.0, -1.3, -0.8), Vector3(2.0, 1.3, 0.8))
