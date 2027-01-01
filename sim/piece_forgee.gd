extends RefCounted
## Une pièce faite par le joueur : des données, relevées par le scanner.
##
## Pour l'instant une seule famille, le tube fermé par deux fonds. Le même relevé (rayon, longueur,
## épaisseur en chaque point du tour et de la longueur) décrit aussi un tuyau, un cylindre ou une poulie.
## Une pièce découpée à plat, comme un engrenage, demandera une autre famille : un contour.

const Cuivre := preload("res://sim/cuivre.gd")

const NT := 40  # autour
const NL := 20  # d'un fond à l'autre
const NB := NT * NL
const FOND_M := 0.002
const PERCEE_M := 0.00005  # plus mince, c'est un trou

var id := ""
var nom := ""  ## Choisi par le joueur.
var famille := "tube"
var rayon_m := 0.1
var longueur_m := 0.32
var epaisseur_m := PackedFloat64Array()
var ecroui := PackedFloat64Array()
var masse_tole_kg := 0.0
var fuite_m2 := 0.0  ## Couture restée ouverte.


func _init() -> void:
	epaisseur_m.resize(NB)
	ecroui.resize(NB)


## Un tube régulier, pour les tests.
static func reguliere(rayon: float, longueur: float, epaisseur: float) -> RefCounted:
	var p := new()
	p.rayon_m = rayon
	p.longueur_m = longueur
	p.epaisseur_m.fill(epaisseur)
	p.masse_tole_kg = TAU * rayon * longueur * epaisseur * Cuivre.RHO_KG_M3
	return p


func volume_m3() -> float:
	return PI * rayon_m * rayon_m * longueur_m


func masse_kg() -> float:
	return masse_tole_kg + 2.0 * PI * rayon_m * rayon_m * FOND_M * Cuivre.RHO_KG_M3


func plus_mince_m() -> float:
	var e := INF
	for h in epaisseur_m:
		e = minf(e, h)
	return e


# --- Sauvegarde ---

## Épaisseurs au micromètre : bien plus fin que ce qu'un marteau peut faire.
func en_dict() -> Dictionary:
	var e := PackedInt32Array()
	var c := PackedInt32Array()
	for k in NB:
		e.append(roundi(epaisseur_m[k] * 1e6))
		c.append(roundi(ecroui[k] * 1e3))
	return {"id": id, "nom": nom, "famille": famille, "rayon_m": rayon_m, "longueur_m": longueur_m,
			"masse_tole_kg": masse_tole_kg, "fuite_m2": fuite_m2, "epaisseur_um": Array(e), "ecroui_millieme": Array(c)}


## Renvoie null si ce n'est pas une pièce lisible.
static func lire(d: Variant) -> RefCounted:
	if not (d is Dictionary and d.get("id") is String and d.id != "" and d.get("nom") is String and d.get("famille") == "tube"):
		return null
	for cle: String in ["rayon_m", "longueur_m", "masse_tole_kg", "fuite_m2"]:
		if not (d.get(cle) is float or d.get(cle) is int) or not is_finite(d[cle]):
			return null
	for cle: String in ["epaisseur_um", "ecroui_millieme"]:
		if not (d.get(cle) is Array and d[cle].size() == NB and d[cle].all(func(v: Variant) -> bool: return v is float or v is int)):
			return null
	var p := new()
	p.id = d.id
	p.nom = d.nom
	p.rayon_m = clampf(d.rayon_m, 0.01, 0.5)
	p.longueur_m = clampf(d.longueur_m, 0.02, 2.0)
	p.masse_tole_kg = maxf(0.0, d.masse_tole_kg)
	p.fuite_m2 = maxf(0.0, d.fuite_m2)
	for k in NB:
		p.epaisseur_m[k] = maxf(0.0, d.epaisseur_um[k] * 1e-6)
		p.ecroui[k] = maxf(0.0, d.ecroui_millieme[k] * 1e-3)
	return p
