extends RefCounted
## Tests de sim/recipient.gd. Chaque valeur attendue est calculée à la main.

const Recipient := preload("res://sim/recipient.gd")

const PAS_S := 1.0 / 60.0
const VOLUME_M3 := 0.003
const SURFACE_M2 := PI * 0.1 * 0.1  # couvercle de 20 cm de diamètre
const GRAVITE_M_S2 := 9.81
const T_20C_K := 293.15
const T_100C_K := 373.15


# --- Tableau « Tests attendus » de taches/01-casserole.md ---

# 1 kg x 4186 J/(kg.K) x 80 K / 2000 W = 167,4 s
func test_chauffe_sans_evaporation() -> bool:
	var r := _sans_pertes(1.0, T_20C_K)
	r.evaporation_active = false
	r.ouverture_m2 = SURFACE_M2
	r.puissance_w = 2000.0
	var duree_s := 0.0
	while r.temperature_k < T_100C_K and duree_s < 400.0:
		r.avancer(PAS_S)
		duree_s += PAS_S
	return _comparer("1 kg de 20 à 100 °C, 2000 W (s)", 167.0, duree_s, 0.02)


# 2000 W / 2,257e6 J/kg = 0,886 g/s
func test_evaporation_air_libre() -> bool:
	var r := _sans_pertes(1.0, T_100C_K)
	r.ouverture_m2 = SURFACE_M2
	r.puissance_w = 2000.0
	var avant_kg: float = r.eau_kg  # sans la vapeur déjà présente au départ
	_simuler(r, 60.0)
	return _comparer("Évaporation à 100 °C, 2000 W (g/s)", 0.89, (avant_kg - r.eau_kg) * 1000.0 / 60.0, 0.03)


func test_pression_saturante_120c() -> bool:
	return _comparer("Pression saturante à 120 °C (kPa)", 199.0,
			Recipient.pression_saturante_pa(393.15) / 1000.0, 0.03)


# 0,5 kg x 9,81 / 0,031416 m² = 156,1 Pa
func test_surpression_couvercle_seul() -> bool:
	return _comparer("Surpression, couvercle seul (Pa)", 156.0, _surpression_qui_souleve_pa(0.5), 0.02)


# 5,5 kg x 9,81 / 0,031416 m² = 1717,4 Pa
func test_surpression_avec_pierre() -> bool:
	return _comparer("Surpression, pierre de 5 kg (Pa)", 1717.0, _surpression_qui_souleve_pa(5.5), 0.02)


func test_masse_eau_constante() -> bool:
	var r := _sans_pertes(0.3, T_20C_K)
	r.puissance_w = 3000.0
	var pire_kg := 0.3
	for i in roundi(300.0 / PAS_S):
		# Le couvercle s'entrouvre de 1 mm une demi-seconde sur deux.
		r.ouverture_m2 = 0.00063 if i % 60 < 30 else 0.0
		r.avancer(PAS_S)
		var total_kg: float = r.eau_kg + r.vapeur_kg + r.vapeur_echappee_kg
		if not absf(total_kg - 0.3) <= absf(pire_kg - 0.3):
			pire_kg = total_kg
	var ok := _verifier("de la vapeur s'est échappée", r.vapeur_echappee_kg > 0.1)
	return _comparer("Eau + vapeur + échappée, 5 min (kg)", 0.3, pire_kg, 0.001) and ok


# --- Autres lois de sim/ ---

func test_air_libre_plafonne_a_100c() -> bool:
	var r := _sans_pertes(0.3, T_20C_K)
	r.ouverture_m2 = SURFACE_M2
	r.puissance_w = 3000.0
	var max_k := 0.0
	for i in roundi(120.0 / PAS_S):
		r.avancer(PAS_S)
		max_k = maxf(max_k, r.temperature_k)
	return _comparer("Température max à l'air libre (°C)", 100.0, max_k - 273.15, 0.0005)


# Air sec dans 3 L, volume fermé : p x 353,15 / 293,15. L'eau est absente.
func test_gaz_parfait() -> bool:
	var r := _sans_pertes(0.0, T_20C_K)
	r.puissance_w = 10.0
	while r.temperature_k < 353.15:
		r.avancer(0.001)
	return _comparer("Air fermé de 20 à 80 °C (Pa)", 122063.0, r.pression_pa(), 0.002)


# Air à 20 °C, +100 Pa : 0,6 x 1e-6 m² x racine(2 x 1,205 kg/m³ x 100 Pa) = 9,31e-6 kg/s
func test_debit_de_fuite() -> bool:
	var r := _sans_pertes(0.0, T_20C_K)
	r.air_kg *= 1.0 + 100.0 / 101325.0
	var avant_kg: float = r.air_kg
	r.ouverture_m2 = 1e-6
	r.avancer(0.001)
	return _comparer("Débit de fuite sous 100 Pa (mg/s)", 9.31, (avant_kg - r.air_kg) * 1e9, 0.01)


# 1 kg d'eau à 60 °C, 2 W/K, air à 20 °C, 600 s : 20 + 40 x exp(-2 x 600 / 4186) = 50,03 °C
func test_pertes_de_chaleur() -> bool:
	var r := Recipient.new(VOLUME_M3, SURFACE_M2, 1.0, 333.15)
	_ideal(r)
	r.evaporation_active = false
	r.pertes_w_par_k = 2.0
	_simuler(r, 600.0)
	return _comparer("Refroidissement, 2 W/K, 600 s (°C)", 50.03, r.temperature_k - 273.15, 0.005)


# Fermé et sans pertes, toute l'énergie du feu reste dedans : 3000 W x 60 s = 180 kJ
func test_energie_conservee() -> bool:
	var r := _sans_pertes(0.3, T_20C_K)
	var avant_j: float = r.energie_interne_j()
	r.puissance_w = 3000.0
	_simuler(r, 60.0)
	return _comparer("Énergie gagnée, fermé, 60 s (kJ)", 180.0, (r.energie_interne_j() - avant_j) / 1000.0, 0.0001)


# Métal 500 J/K à 60 °C, 1 kg d'eau à 20 °C, sans pertes. Couplage 600 x 0,031416 = 18,85 W/K.
# tau = 1 / (18,85 x (1/500 + 1/4186)) = 23,70 s. Écart après 20 s : 40 x exp(-20/23,70) = 17,20 K
func test_metal_vers_eau() -> bool:
	var r := _sans_pertes(1.0, T_20C_K)
	r.evaporation_active = false
	r.capacite_metal_j_k = 500.0
	r.temperature_metal_k = 333.15
	_simuler(r, 20.0)
	return _comparer("Écart métal - eau après 20 s (K)", 17.20, r.temperature_metal_k - r.temperature_k, 0.01)


# À ébullition, 2000 W traversent le fond : 18,85 x + 3,1416 x^3 = 2000, soit x = 8,37 K
func test_surchauffe_du_fond() -> bool:
	var r := _sans_pertes(1.0, T_100C_K)
	r.capacite_metal_j_k = 500.0
	r.ouverture_m2 = SURFACE_M2
	r.puissance_w = 2000.0
	_simuler(r, 30.0)
	return _comparer("Surchauffe du fond, 2000 W (K)", 8.37, r.temperature_metal_k - r.temperature_k, 0.01)


# Feu + énergie de départ = contenu + métal, récipient fermé : 3000 W x 60 s = 180 kJ
func test_energie_avec_metal() -> bool:
	var r := _sans_pertes(0.3, T_20C_K)
	r.capacite_metal_j_k = 500.0
	var avant_j: float = r.energie_interne_j() + 500.0 * r.temperature_metal_k
	r.puissance_w = 3000.0
	_simuler(r, 60.0)
	var apres_j: float = r.energie_interne_j() + 500.0 * r.temperature_metal_k
	return _comparer("Énergie gagnée avec le métal, 60 s (kJ)", 180.0, (apres_j - avant_j) / 1000.0, 0.0001)


# Eau à 60 °C, ouvert : 0,008 m/s x 0,031416 m² x 0,1296 kg/m³ de vapeur saturée = 32,57 mg/s.
# L'eau refroidit de 0,2 K pendant l'essai, d'où la tolérance.
func test_eau_chaude_fume() -> bool:
	var r := _sans_pertes(1.0, 333.15)
	r.vitesse_renouvellement_m_s = 0.008
	r.ouverture_m2 = SURFACE_M2
	_simuler(r, 1.0)
	var avant_kg: float = r.vapeur_echappee_kg
	_simuler(r, 10.0)
	return _comparer("Eau à 60 °C qui fume (mg/s)", 32.57, (r.vapeur_echappee_kg - avant_kg) * 1e5, 0.02)


func test_dix_minutes() -> bool:
	# Fermé 5 min (récipient étanche), puis couvercle retiré 5 min. Feu allumé, pertes actives.
	var r := Recipient.new(VOLUME_M3, SURFACE_M2, 0.3, T_20C_K)
	r.puissance_w = 3000.0
	var valide := true
	var max_k := 0.0
	var max_pa := 0.0
	for i in roundi(600.0 / PAS_S):
		if i == roundi(300.0 / PAS_S):
			r.ouverture_m2 = SURFACE_M2
		r.avancer(PAS_S)
		valide = valide and _etat_valide(r)
		max_k = maxf(max_k, r.temperature_k)
		max_pa = maxf(max_pa, r.pression_pa())
	print("       10 min : max %.0f °C, max %.0f kPa, fin %.0f °C, eau %.4f kg"
			% [max_k - 273.15, max_pa / 1000.0, r.temperature_k - 273.15, r.eau_kg])
	return _verifier("10 min : ni infini, ni NaN, ni masse négative", valide)


# --- Outils ---

func _sans_pertes(eau_kg: float, temperature_k: float) -> Recipient:
	var r := Recipient.new(VOLUME_M3, SURFACE_M2, eau_kg, temperature_k)
	_ideal(r)
	r.pertes_w_par_k = 0.0
	return r


## Les calculs à la main de la fiche ignorent le métal et l'air ambiant.
func _ideal(r: Recipient) -> void:
	r.capacite_metal_j_k = 0.0
	r.vitesse_renouvellement_m_s = 0.0


func _simuler(r: Recipient, duree_s: float) -> void:
	for i in roundi(duree_s / PAS_S):
		r.avancer(PAS_S)


## Chauffe doucement, fermé, jusqu'à ce que la force dépasse le poids posé dessus.
func _surpression_qui_souleve_pa(masse_kg: float) -> float:
	var r := _sans_pertes(0.3, T_20C_K)
	r.puissance_w = 300.0
	for i in 100000:
		if r.force_couvercle_n >= masse_kg * GRAVITE_M_S2:
			return r.pression_pa() - Recipient.PRESSION_ATM_PA
		r.avancer(0.001)
	return NAN


# Juste à la limite où la dernière goutte s'évapore, l'énergie demandée doit être l'énergie obtenue.
func test_derniere_goutte_sans_energie_perdue() -> bool:
	var pire_j := 0.0
	for i in 400:
		var r := Recipient.new(0.00127456, 0.05, 0.0, 390.7478)
		r.air_kg = 2.88e-6
		r.vapeur_kg = 0.0013004
		var visee_j := 2650.0 + 0.5 * i
		r._equilibrer(visee_j)
		pire_j = maxf(pire_j, absf(r.energie_interne_j() - visee_j))
	return _verifier("Dernière goutte : pire écart %s J (tolérance 0.00001 J)" % pire_j, pire_j <= 1e-5)


func _etat_valide(r: Recipient) -> bool:
	for valeur: float in [r.eau_kg, r.vapeur_kg, r.air_kg, r.vapeur_echappee_kg, r.temperature_k, r.pression_pa()]:
		if not is_finite(valeur) or valeur < 0.0:
			return false
	return is_finite(r.force_couvercle_n) and is_finite(r.energie_recue_j)


func _comparer(cas: String, attendu: float, obtenu: float, tolerance: float) -> bool:
	var ecart := (obtenu - attendu) / attendu
	var ok := absf(ecart) <= tolerance  # faux si NaN
	print("%s  %s : attendu %s, obtenu %.5f, écart %+.3f %% (tolérance %s %%)"
			% ["ok   " if ok else "ECHEC", cas, attendu, obtenu, ecart * 100.0, tolerance * 100.0])
	return ok


func _verifier(cas: String, ok: bool) -> bool:
	print("%s  %s" % ["ok   " if ok else "ECHEC", cas])
	return ok
