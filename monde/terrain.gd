extends StaticBody3D
## Sol vallonné : un relevé de hauteurs tiré d'un bruit, plat autour de l'atelier.
## Provisoire : un carré de 256 m, en attendant l'île. Tout est dans le repère du node.

const COTE_M := 256
const RELIEF_M := 2.5  # du creux au sommet, au plus
const TAILLE_COLLINES_M := 45.0
const RAYON_PLAT_M := 4.0
const RAYON_RELIEF_M := 22.0  # au-delà, le relief est entier

@export var graine := 7

## Une hauteur par mètre, ligne par ligne selon x puis z.
var hauteurs_m := PackedFloat32Array()


func _ready() -> void:
	var bruit := FastNoiseLite.new()
	bruit.seed = graine
	bruit.frequency = 1.0 / TAILLE_COLLINES_M
	bruit.fractal_octaves = 3
	var nb := COTE_M + 1
	hauteurs_m.resize(nb * nb)
	for j in nb:
		for i in nb:
			var x_m := i - 0.5 * COTE_M
			var z_m := j - 0.5 * COTE_M
			var relief := smoothstep(RAYON_PLAT_M, RAYON_RELIEF_M, Vector2(x_m, z_m).length())
			hauteurs_m[j * nb + i] = 0.5 * RELIEF_M * bruit.get_noise_2d(x_m, z_m) * relief
	var forme := HeightMapShape3D.new()
	forme.map_width = nb
	forme.map_depth = nb
	forme.map_data = hauteurs_m
	$Forme.shape = forme
