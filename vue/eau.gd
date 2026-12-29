extends MeshInstance3D
## Eau dans la casserole : le volume est celui de la simulation, la surface est
## perpendiculaire à la gravité. Le mesh est refait quand l'un des deux change.

const Casserole := preload("res://monde/casserole.gd")
const Recipient := preload("res://sim/recipient.gd")

const NB_TOURS := 8
const NB_COTES := 32
const NB_BANDES := 24
const PENTE_MAX := 12.0  # presque couchée
const RAYON_M := Casserole.RAYON_INTERIEUR_M - 0.0005
const HAUTEUR_M := Casserole.HAUTEUR_BORD_M - Casserole.FOND_M

@export var casserole: Casserole

var _volume_m3 := -1.0
var _pente := Vector2.ZERO


func _ready() -> void:
	mesh = ArrayMesh.new()


func _process(_delta: float) -> void:
	global_transform = casserole.global_transform.translated_local(Vector3(0.0, Casserole.FOND_M, 0.0))
	var volume_m3 := casserole.recipient.eau_kg / Recipient.RHO_EAU_KG_M3
	visible = volume_m3 > 1e-7
	var haut := casserole.global_basis.inverse() * casserole.haut()
	# Hauteur de l'eau en (x, z) : milieu + pente . (x, z)
	var pente := (-Vector2(haut.x, haut.z) / maxf(haut.y, 1e-3)).limit_length(PENTE_MAX)
	if visible and (absf(volume_m3 - _volume_m3) > 1e-7 or pente.distance_to(_pente) > 0.002):
		_volume_m3 = volume_m3
		_pente = pente
		_construire(_trouver_milieu(volume_m3, pente.length()))


## Cherche la hauteur au centre qui donne le bon volume.
func _trouver_milieu(volume_m3: float, pente: float) -> float:
	var bas := -pente * RAYON_M
	var haut := HAUTEUR_M + pente * RAYON_M
	for i in 24:
		var milieu := 0.5 * (bas + haut)
		var volume := 0.0
		for b in NB_BANDES:
			var x := RAYON_M * ((b + 0.5) / NB_BANDES * 2.0 - 1.0)
			volume += clampf(milieu + pente * x, 0.0, HAUTEUR_M) * 2.0 * sqrt(RAYON_M * RAYON_M - x * x)
		volume *= 2.0 * RAYON_M / NB_BANDES
		if volume > volume_m3:
			haut = milieu
		else:
			bas = milieu
	return 0.5 * (bas + haut)


func _construire(milieu: float) -> void:
	var normale := Vector3(-_pente.x, 1.0, -_pente.y).normalized()
	var points := PackedVector3Array()
	var normales := PackedVector3Array()
	var indices := PackedInt32Array()
	for t in NB_TOURS + 1:
		for c in NB_COTES:
			var angle := TAU * c / NB_COTES
			var plan := Vector2(cos(angle), sin(angle)) * RAYON_M * t / NB_TOURS
			# Là où le fond est sec, la surface passe sous le métal et ne se voit pas.
			points.append(Vector3(plan.x, clampf(milieu + _pente.dot(plan), -0.002, HAUTEUR_M), plan.y))
			normales.append(normale)
			if t < NB_TOURS:
				var i := t * NB_COTES + c
				var j := t * NB_COTES + (c + 1) % NB_COTES
				indices.append_array([i, i + NB_COTES, j, j, i + NB_COTES, j + NB_COTES])
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = points
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_INDEX] = indices
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
