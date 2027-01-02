extends RefCounted
## Les planètes : celle du départ, puis trois autres. Une fiche par planète, et le même générateur pour toutes.
##
## Simplifications : elles ne tournent pas et ne bougent pas, et une seule attire à la fois, celle dont
## l'attraction est la plus forte. Comme celle du départ, elles sont très denses : quelques dizaines de
## kilomètres de rayon, et pourtant une vraie pesanteur. Leurs mers n'ont pas de houle et ne brûlent pas.

const Relief := preload("res://monde/relief.gd")
const Archipel := preload("res://monde/archipel.gd")
const Reglages := preload("res://monde/reglages.gd")
const Air := preload("res://sim/air.gd")

enum Mer { EAU, LAVE, ACIDE, GLACE }

const G_M_S2 := 9.81

## L'air au niveau zéro : pression, température, part d'oxygène. Le feu de la planète rouge mange l'oxygène, l'air toxique
## n'en a presque pas assez pour une flamme, et la petite planète de glace retient peu d'air.
const AIRS := {
	"depart": [Air.PRESSION_PA, Air.TEMPERATURE_K, Air.OXYGENE],
	"feu": [7.0e4, 340.0, 0.17],
	"toxique": [1.15e5, 303.0, 0.135],
	"glace": [4.0e4, 230.0, 0.21],
}

## Sur la planète du départ, ce que le milieu ajoute à la température.
const ECARTS_K := {Archipel.FEU: 25.0, Archipel.ROUGE: 12.0, Archipel.SEL: 8.0, Archipel.SOURCES: 8.0, Archipel.GLACE: -30.0}


class Fiche:
	var nom := ""
	var rayon_m := 159155.0
	var g_m_s2 := G_M_S2  ## Au niveau zéro.
	## Le centre, depuis celui de la planète du départ. En 64 bits.
	var x_m := 0.0
	var y_m := 0.0
	var z_m := 0.0
	var mer := Mer.EAU
	var cote := 0.02  ## Valeur du bruit des continents au bord de la mer. Plus bas, moins de mer.
	var milieux := {}  ## Milieu : avance sur les autres. Vide : la planète du départ, avec ses climats.
	var continents_m := 600.0  ## Hauteur des terres, puis celle des montagnes et des chaînes.
	var montagnes_m := 1100.0
	var volcans := 0
	var crateres := 0
	var geant := 1.0  ## Taille des plantes.
	# L'air, en couleurs d'écran.
	var zenith := Color(0.16, 0.38, 0.74)
	var horizon := Color(0.70, 0.84, 0.94)
	var nuages := Color(1.0, 1.0, 1.0)
	var couverture := 0.5
	var brume_par_m := 0.00016
	var air_m := 12000.0  ## Hauteur où l'air a presque disparu.
	var ambiance := Color(0.56, 0.68, 0.92)
	var ambiance_force := 0.62
	# Le sol.
	var teinte := Color(1.0, 1.0, 1.0)
	var sable := Color(0.95, 0.87, 0.67)
	var neige_m := 740.0  ## Au-dessus, la neige.


static func air_de(nom: String) -> Air:
	var a: Array = AIRS[nom]
	return Air.new(a[0], a[1], a[2])


## reglages : ceux de la partie. La première fiche est la planète du départ.
static func systeme(reglages: Reglages) -> Array[Fiche]:
	var depart := Fiche.new()
	depart.nom = "depart"

	var feu := Fiche.new()
	feu.nom = "feu"
	feu.rayon_m = 86000.0 * reglages.feu_taille
	feu.g_m_s2 = 0.9 * G_M_S2 * reglages.feu_gravite
	_placer(feu, 300.0, 22.0, 1.8e6)
	feu.mer = Mer.LAVE
	feu.cote = -0.06
	feu.milieux = {Archipel.FEU: 0.22, Archipel.ROUGE: 0.05, Archipel.SOURCES: -0.06, Archipel.SEL: -0.12}
	feu.continents_m = 500.0
	feu.montagnes_m = 1500.0
	feu.volcans = 26
	feu.zenith = Color(0.34, 0.17, 0.20)
	feu.horizon = Color(0.93, 0.56, 0.33)
	feu.nuages = Color(0.52, 0.40, 0.38)
	feu.couverture = 0.62
	feu.brume_par_m = 0.00022
	feu.air_m = 7000.0
	feu.ambiance = Color(0.95, 0.66, 0.54)
	feu.ambiance_force = 0.62
	feu.teinte = Color(1.0, 0.86, 0.80)
	feu.sable = Color(0.20, 0.17, 0.18)
	feu.neige_m = 1e6

	var toxique := Fiche.new()
	toxique.nom = "toxique"
	toxique.rayon_m = 110000.0 * reglages.toxique_taille
	toxique.g_m_s2 = 1.05 * G_M_S2 * reglages.toxique_gravite
	_placer(toxique, 335.0, 36.0, 3.0e6)
	toxique.mer = Mer.ACIDE
	toxique.cote = 0.0
	toxique.milieux = {Archipel.CHAMPI: 0.14, Archipel.MARAIS: 0.24, Archipel.CORAIL: 0.02, Archipel.FORET: -0.02, Archipel.SOURCES: -0.10}
	toxique.continents_m = 260.0
	toxique.montagnes_m = 700.0
	toxique.geant = 2.2
	toxique.zenith = Color(0.45, 0.52, 0.20)
	toxique.horizon = Color(0.80, 0.82, 0.44)
	toxique.nuages = Color(0.84, 0.86, 0.56)
	toxique.couverture = 0.82
	toxique.brume_par_m = 0.0020 * reglages.toxique_brume
	toxique.air_m = 5000.0
	toxique.ambiance = Color(0.74, 0.86, 0.52)
	toxique.ambiance_force = 0.60
	toxique.teinte = Color(0.97, 1.0, 0.72)
	toxique.sable = Color(0.56, 0.55, 0.30)
	toxique.neige_m = 1e6

	var glace := Fiche.new()
	glace.nom = "glace"
	glace.rayon_m = 27000.0 * reglages.glace_taille
	glace.g_m_s2 = 0.16 * G_M_S2 * reglages.glace_gravite
	_placer(glace, 262.0, 30.0, 1.0e6)
	glace.mer = Mer.GLACE
	glace.cote = -0.06
	glace.milieux = {Archipel.GLACE: 0.26, Archipel.SEL: -0.10, Archipel.SOURCES: -0.08}
	glace.continents_m = 900.0
	glace.montagnes_m = 2000.0
	glace.crateres = 40
	glace.zenith = Color(0.05, 0.07, 0.20)
	glace.horizon = Color(0.56, 0.72, 0.92)
	glace.couverture = 0.12
	glace.brume_par_m = 0.00007
	glace.air_m = 3500.0
	glace.ambiance = Color(0.58, 0.70, 1.0)
	glace.ambiance_force = 0.66
	glace.teinte = Color(0.88, 0.95, 1.0)
	glace.sable = Color(0.80, 0.90, 0.97)
	return [depart, feu, toxique, glace]


## Azimut et hauteur en degrés dans le ciel de l'atelier, distance entre les centres.
static func _placer(f: Fiche, azimut_deg: float, hauteur_deg: float, distance_m: float) -> void:
	var a := deg_to_rad(azimut_deg)
	var h := deg_to_rad(hauteur_deg)
	var est := sin(a) * cos(h)
	var nord := cos(a) * cos(h)
	# Est vers +X, et le nord penche vers le pôle +Y.
	f.x_m = distance_m * est
	f.y_m = distance_m * (sin(h) * Relief.DEPART_Y + nord * Relief.DEPART_Z)
	f.z_m = distance_m * (sin(h) * Relief.DEPART_Z - nord * Relief.DEPART_Y)


## Les réglages du générateur pour une planète. Chacune tire son propre hasard de la même graine.
static func reglages_de(f: Fiche, numero: int, reglages: Reglages) -> Reglages:
	if numero == 0:
		return reglages
	var r := Reglages.new(hash(Vector2i(reglages.graine, numero)))
	r.densite = reglages.densite
	r.milieux = reglages.milieux
	r.etrange = reglages.etrange
	r.hostile = reglages.hostile
	r.relief = reglages.get(f.nom + "_relief") * {"feu": 1.25, "toxique": 1.0, "glace": 2.3}[f.nom]
	return r
