extends RefCounted
## Tests de sim/couvercle.gd et sim/feu.gd : 0,3 kg d'eau, feu de 3000 W au départ.

const Recipient := preload("res://sim/recipient.gd")
const Couvercle := preload("res://sim/couvercle.gd")
const Feu := preload("res://sim/feu.gd")

const PAS_S := 1.0 / 60.0
const SURFACE_M2 := PI * 0.1 * 0.1
const MASSE_COUVERCLE_KG := 0.5
const GRAVITE_M_S2 := Vector3(0.0, -9.81, 0.0)  # récipient droit

## Un simple rebond après un choc n'est pas compté comme un soulèvement :
## il faut repartir de la position posée et dépasser cette hauteur.
const HAUTEUR_COMPTEE_M := 0.0001


# --- Tests demandés par la fiche ---

func test_premier_soulevement() -> bool:
	var essai := _chauffer_jusqu_au_soulevement(0.0)
	return _entre("Premier soulèvement (°C)", essai.temperature_c, 80.0, 97.0)


func test_tremblement_a_ebullition() -> bool:
	var m := _mesurer_a_ebullition(0.0)
	var ok := _entre("Soulèvements par seconde", m.par_seconde, 5.0, INF)
	return _entre("Hauteur max à ébullition (mm)", m.hauteur_max_mm, 0.3, 5.0) and ok


func test_avec_pierre_de_5_kg() -> bool:
	var seul := _chauffer_jusqu_au_soulevement(0.0)
	var charge := _chauffer_jusqu_au_soulevement(5.0)
	var ok := _entre("Retard du soulèvement avec 5 kg (s)", charge.duree_s - seul.duree_s, 0.001, INF)
	return _entre("Surpression max avec 5 kg (Pa)", _mesurer_a_ebullition(5.0).surpression_max_pa, 1700.0, INF) and ok


func test_feu_eteint() -> bool:
	var r := _recipient()
	var c := _couvercle(r, 0.0)
	_chauffer(r, c, 60.0)
	var ok := _entre("Avant extinction : le couvercle bouge (mm)", _hauteur_max_mm(r, c, 1.0, true), 0.1, INF)
	r.puissance_w = 0.0
	_hauteur_max_mm(r, c, 30.0, false)
	ok = _entre("Feu éteint 30 s : hauteur max ensuite (mm)", _hauteur_max_mm(r, c, 30.0, false), 0.0, 0.0) and ok
	return _entre("Feu éteint 60 s : surpression (Pa)", r.pression_pa() - Recipient.PRESSION_ATM_PA, -10.0, 10.0) and ok


# --- Lois ---

# 3000 x (1200 - 100) / (1200 - 20) = 2796,6 W
func test_puissance_du_feu() -> bool:
	var ok := _entre("Feu à 20 °C (W)", Feu.puissance_w(293.15), 2999.99, 3000.01)
	ok = _entre("Feu à 100 °C (W)", Feu.puissance_w(373.15), 2796.5, 2796.7) and ok
	return _entre("Feu à 1300 °C (W)", Feu.puissance_w(1573.15), 0.0, 0.0) and ok


# Chute de 4 mm sans pression : v = racine(2 x 9,81 x 0,004) = 0,2801 m/s
func test_choc_apres_chute_libre() -> bool:
	var r := Recipient.new(0.003, SURFACE_M2, 0.0, 293.15)
	r.pertes_w_par_k = 0.0
	r.capacite_metal_j_k = 0.0
	var c := _couvercle(r, 1000.0)  # si lourd que la pression ne compte pas
	c.poser(0.004, 0.0)
	var choc_m_s := 0.0
	for i in 60:
		c.avancer(PAS_S, GRAVITE_M_S2)
		choc_m_s = maxf(choc_m_s, c.vitesse_choc_m_s)
	return _entre("Vitesse du choc, chute de 4 mm (m/s)", choc_m_s, 0.2801 * 0.97, 0.2801 * 1.03)


# Récipient penché de 60° : il reste 9,81 x cos(60°) = 4,905 m/s² le long de l'axe.
# Chute de 4 mm : v = racine(2 x 4,905 x 0,004) = 0,1981 m/s, quel que soit le côté où il penche.
func test_gravite_penchee() -> bool:
	var ok := true
	for cote: Vector3 in [Vector3.RIGHT, Vector3.FORWARD]:
		var r := Recipient.new(0.003, SURFACE_M2, 0.0, 293.15)
		r.pertes_w_par_k = 0.0
		r.capacite_metal_j_k = 0.0
		var c := _couvercle(r, 1000.0)
		c.poser(0.004, 0.0)
		var choc_m_s := 0.0
		for i in 60:
			c.avancer(PAS_S, GRAVITE_M_S2.rotated(cote, PI / 3.0))
			choc_m_s = maxf(choc_m_s, c.vitesse_choc_m_s)
		ok = _entre("Choc, récipient penché de 60° (m/s)", choc_m_s, 0.1981 * 0.97, 0.1981 * 1.03) and ok
	return ok


# Air sec, compression adiabatique de 3 à 2,7 L : 293,15 x (3 / 2,7)^0,39982 = 305,76 K
func test_travail_du_gaz() -> bool:
	var r := Recipient.new(0.003, SURFACE_M2, 0.0, 293.15)
	for i in 1000:
		r.changer_volume(0.003 - 0.0003 * (i + 1) / 1000.0)
	return _entre("Air comprimé de 3 à 2,7 L (K)", r.temperature_k, 305.70, 305.82)


func test_dix_minutes_avec_couvercle() -> bool:
	var r := _recipient()
	var c := _couvercle(r, 0.0)
	var valide := true
	for i in roundi(600.0 / PAS_S):
		r.puissance_w = Feu.puissance_w(r.temperature_paroi_k())
		c.avancer(PAS_S, GRAVITE_M_S2)
		for valeur: float in [r.eau_kg, r.vapeur_kg, r.air_kg, r.temperature_k, r.pression_pa(), c.hauteur_m]:
			valide = valide and is_finite(valeur) and valeur >= 0.0
	print("       10 min avec couvercle : fin %.0f °C, eau %.4f kg" % [r.temperature_k - 273.15, r.eau_kg])
	print("%s  10 min avec couvercle : valeurs valides" % ("ok   " if valide else "ECHEC"))
	return valide


# --- Outils ---

func _recipient() -> Recipient:
	return Recipient.new(0.003, SURFACE_M2, 0.3, 293.15)


func _couvercle(r: Recipient, charge_kg: float) -> Couvercle:
	var c := Couvercle.new(r)
	c.masse_kg = MASSE_COUVERCLE_KG + charge_kg
	return c


func _chauffer(r: Recipient, c: Couvercle, duree_s: float) -> void:
	for i in roundi(duree_s / PAS_S):
		r.puissance_w = Feu.puissance_w(r.temperature_paroi_k())
		c.avancer(PAS_S, GRAVITE_M_S2)


func _chauffer_jusqu_au_soulevement(charge_kg: float) -> Dictionary:
	var r := _recipient()
	var c := _couvercle(r, charge_kg)
	var duree_s := 0.0
	while c.hauteur_max_m <= 0.0 and duree_s < 120.0:
		_chauffer(r, c, PAS_S)
		duree_s += PAS_S
	return {
		"temperature_c": r.temperature_k - 273.15 if c.hauteur_max_m > 0.0 else NAN,
		"duree_s": duree_s if c.hauteur_max_m > 0.0 else NAN,
	}


## Chauffe 60 s, vérifie que l'eau bout, puis observe 5 s à pas fin.
func _mesurer_a_ebullition(charge_kg: float) -> Dictionary:
	var r := _recipient()
	var c := _couvercle(r, charge_kg)
	_chauffer(r, c, 60.0)
	if r.temperature_k < 372.65:
		print("ECHEC  l'eau ne bout pas après 60 s")
		return {"par_seconde": NAN, "hauteur_max_mm": NAN, "surpression_max_pa": NAN}
	var soulevements := 0
	var depuis_pose := true
	var hauteur_max_m := 0.0
	var surpression_max_pa := 0.0
	var pas_s: float = Couvercle.SOUS_PAS_S
	for i in roundi(5.0 / pas_s):
		r.puissance_w = Feu.puissance_w(r.temperature_paroi_k())
		c.avancer(pas_s, GRAVITE_M_S2)
		if c.hauteur_m <= 0.0:
			depuis_pose = true
		elif depuis_pose and c.hauteur_m > HAUTEUR_COMPTEE_M:
			soulevements += 1
			depuis_pose = false
		hauteur_max_m = maxf(hauteur_max_m, c.hauteur_max_m)
		surpression_max_pa = maxf(surpression_max_pa, r.pression_pa() - Recipient.PRESSION_ATM_PA)
	return {
		"par_seconde": soulevements / 5.0,
		"hauteur_max_mm": hauteur_max_m * 1000.0,
		"surpression_max_pa": surpression_max_pa,
	}


func _hauteur_max_mm(r: Recipient, c: Couvercle, duree_s: float, feu: bool) -> float:
	var hauteur_max_m := 0.0
	for i in roundi(duree_s / PAS_S):
		if feu:
			r.puissance_w = Feu.puissance_w(r.temperature_paroi_k())
		c.avancer(PAS_S, GRAVITE_M_S2)
		hauteur_max_m = maxf(hauteur_max_m, c.hauteur_max_m)
	return hauteur_max_m * 1000.0


func _entre(cas: String, obtenu: float, mini: float, maxi: float) -> bool:
	var ok := obtenu >= mini and obtenu <= maxi  # faux si NaN
	print("%s  %s : attendu entre %s et %s, obtenu %.4f" % ["ok   " if ok else "ECHEC", cas, mini, maxi, obtenu])
	return ok
