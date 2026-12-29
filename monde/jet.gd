extends RefCounted
## Filet d'eau qui tombe selon la gravité, jusqu'à ce qu'il touche quelque chose.
## Simplification : chute droite et immédiate.

const PORTEE_M := 5.0

var debit_kg_s := 0.0
var debut := Vector3.ZERO
var fin := Vector3.ZERO
var touche: Node3D  ## Ce que le jet atteint, ou null.


func couper() -> void:
	debit_kg_s = 0.0
	touche = null


func couler(espace: PhysicsDirectSpaceState3D, p_debit_kg_s: float, depart: Vector3, gravite: Vector3, ignores: Array[RID] = []) -> void:
	couper()
	if gravite.is_zero_approx():
		return
	debit_kg_s = p_debit_kg_s
	debut = depart
	fin = depart + gravite.normalized() * PORTEE_M
	var rayon := PhysicsRayQueryParameters3D.create(debut, fin)
	rayon.exclude = ignores
	var impact := espace.intersect_ray(rayon)
	if impact:
		fin = impact.position
		touche = impact.collider
