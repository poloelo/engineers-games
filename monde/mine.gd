extends StaticBody3D
## La mine : une butte creuse près du départ. On y entre par une rampe, le couloir plonge
## dans un creux noyé sous un linteau, puis remonte vers la salle du cuivre.
## L'eau et la pompe sont dans sim/galerie.gd. L'avant est vers -Z.

const Formes := preload("res://monde/formes.gd")
const Galerie := preload("res://sim/galerie.gd")

const SEUIL_M := Galerie.HAUTEUR_M  # hauteur du bord de l'eau au-dessus du terrain
const RAMPE := Vector2(0.0, 5.0)  # début, fin, le long du couloir
const DESCENTE_M := Galerie.HAUTEUR_M / Galerie.PENTE
const CREUX := 6.0
const FOND := CREUX + DESCENTE_M
const REMONTE := FOND + Galerie.FOND_LONG_M
const SALLE := REMONTE + DESCENTE_M
const BOUT := SALLE + 6.0
const PLAFOND_M := SEUIL_M + 2.3
const LINTEAU_M := 1.9  # au-dessus du fond du creux
const MUR_M := 0.7
const LARGE_SALLE_M := 4.0
const POMPE := Vector3(1.9, 1.2, -4.4)  # l'axe que la machine entraîne

var galerie := Galerie.new()
var angle_pompe_rad := 0.0

var _eau: MeshInstance3D
var _axe: Node3D


func _init() -> void:
	set_meta("role", "mine")
	collision_layer = Formes.SOLIDE
	collision_mask = 0
	var demi := 0.5 * Galerie.LARGE_M
	var roc := Color(0.42, 0.38, 0.34)
	_sol(RAMPE.x - 1.0, -0.45, RAMPE.y, SEUIL_M, 1.6, Formes.BOIS)
	_sol(RAMPE.y, SEUIL_M, CREUX, SEUIL_M, Galerie.LARGE_M, roc)
	_sol(CREUX, SEUIL_M, FOND, 0.0, Galerie.LARGE_M, roc)
	_sol(FOND, 0.0, REMONTE, 0.0, Galerie.LARGE_M, roc)
	_sol(REMONTE, 0.0, SALLE, SEUIL_M, Galerie.LARGE_M, roc)
	_sol(SALLE, SEUIL_M, BOUT, SEUIL_M, LARGE_SALLE_M, roc)
	var haut := PLAFOND_M + 1.5
	for cote: float in [-1.0, 1.0]:
		_bloc(Vector3(MUR_M, haut, SALLE - RAMPE.y), Vector3(cote * (demi + 0.5 * MUR_M), 0.5 * haut - 1.0, -0.5 * (SALLE + RAMPE.y)), roc)
		_bloc(Vector3(MUR_M, haut, BOUT - SALLE + 0.7), Vector3(cote * (0.5 * LARGE_SALLE_M + 0.35), 0.5 * haut - 1.0, -0.5 * (SALLE + BOUT)), roc)
		var coin := 0.5 * LARGE_SALLE_M - demi
		_bloc(Vector3(coin, haut, 0.4), Vector3(cote * (demi + 0.5 * coin), 0.5 * haut - 1.0, -SALLE + 0.2), roc)
	_bloc(Vector3(LARGE_SALLE_M + 1.4, haut, 0.7), Vector3(0.0, 0.5 * haut - 1.0, -BOUT - 0.35), roc)
	_bloc(Vector3(Galerie.LARGE_M + 1.4, 0.5, SALLE - RAMPE.y), Vector3(0.0, PLAFOND_M + 0.25, -0.5 * (SALLE + RAMPE.y)), roc)
	_bloc(Vector3(LARGE_SALLE_M + 1.4, 0.5, BOUT - SALLE + 0.7), Vector3(0.0, PLAFOND_M + 0.25, -0.5 * (SALLE + BOUT)), roc)
	var linteau := PLAFOND_M - LINTEAU_M
	_bloc(Vector3(Galerie.LARGE_M, linteau, 0.4), Vector3(0.0, LINTEAU_M + 0.5 * linteau, -0.5 * (FOND + REMONTE)), roc)
	_eau = MeshInstance3D.new()
	_eau.mesh = BoxMesh.new()
	_eau.material_override = Formes.matiere(Formes.EAU)
	add_child(_eau)
	# La pompe : un axe sur deux pieds, et sa gouttière.
	Formes.boite(self, Vector3(0.12, 1.9, 0.12), Formes.BOIS, Formes.en(POMPE.x, 0.3, POMPE.z - 0.5))
	Formes.boite(self, Vector3(0.12, 1.9, 0.12), Formes.BOIS, Formes.en(POMPE.x, 0.3, POMPE.z + 0.5))
	_axe = Node3D.new()
	_axe.position = POMPE
	add_child(_axe)
	Formes.rond(_axe, 0.03, 1.2, Formes.PIERRE, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), false)
	for i in 3:
		Formes.boite(_axe, Vector3(0.9, 0.08, 0.05), Formes.BOIS, Transform3D(Basis(Vector3.BACK, i * PI / 3.0), Vector3.ZERO), false)
	# Une lampe au fond : on voit le cuivre briller de l'autre côté de l'eau.
	var lampe := OmniLight3D.new()
	lampe.light_color = Color(1.0, 0.75, 0.45)
	lampe.omni_range = 9.0
	lampe.position = Vector3(0.0, SEUIL_M + 1.9, -SALLE - 2.5)
	add_child(lampe)


func _process(_delta: float) -> void:
	var h := galerie.hauteur_m()
	var long := Galerie.FOND_LONG_M + 2.0 * h / Galerie.PENTE
	_eau.visible = h > 0.01
	(_eau.mesh as BoxMesh).size = Vector3(Galerie.LARGE_M, 0.02, long)
	_eau.position = Vector3(0.0, h, -0.5 * (FOND + REMONTE))
	_axe.rotation.z = angle_pompe_rad


## Hauteur d'eau au-dessus de ce point, en mètres. Point dans le repère de la mine.
func immersion_m(p: Vector3) -> float:
	if absf(p.x) > 0.5 * Galerie.LARGE_M + 0.1 or -p.z < CREUX or -p.z > SALLE:
		return -INF
	return galerie.hauteur_m() - p.y


## Ce point est-il sous la butte, couloir et salle compris ? Point dans le repère de la mine.
func dedans(p: Vector3) -> bool:
	return -p.z > RAMPE.y and -p.z < BOUT and absf(p.x) < 0.5 * LARGE_SALLE_M and p.y < PLAFOND_M


## Où tombent les pépites de la salle.
func place_pepite(i: int) -> Vector3:
	return Vector3(-1.6 + 0.64 * (i % 6), SEUIL_M, -SALLE - 1.0 - 0.8 * (i / 6))


func _bloc(taille: Vector3, centre: Vector3, couleur: Color) -> void:
	Formes.boite(self, taille, couleur, Transform3D(Basis(), centre))


## Un plancher, plat ou en pente, d'un point du couloir à un autre.
func _sol(s0: float, y0: float, s1: float, y1: float, large: float, couleur: Color) -> void:
	var a := Vector3(0.0, y0, -s0)
	var b := Vector3(0.0, y1, -s1)
	var angle := atan2(y1 - y0, s1 - s0)
	var base := Basis(Vector3.RIGHT, angle)
	var epais := 0.4
	Formes.boite(self, Vector3(large, epais, a.distance_to(b) + 0.02), couleur, Transform3D(base, 0.5 * (a + b) - base.y * 0.5 * epais))
