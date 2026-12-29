extends RefCounted
## Tests de la tâche 02 : verser, remplir, éteindre. Valeurs de taches/02-eau.md.

const Recipient := preload("res://sim/recipient.gd")
const Feu := preload("res://sim/feu.gd")

const PAS_S := 1.0 / 60.0
const SURFACE_M2 := PI * 0.1 * 0.1
const GRAVITE := Vector3(0.0, -9.81, 0.0)  # récipient droit
const T_20C_K := 293.15
const T_100C_K := 373.15


# pi x 0,096² x (0,104 - 0,096 x tan 20°) = 2,00 L
func test_volume_garde_a_20_degres() -> bool:
	var ok := true
	for cote: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3(1.0, 0.0, 1.0).normalized()]:
		var penchee := GRAVITE.rotated(cote, deg_to_rad(20.0))
		ok = _comparer("Volume gardé, penchée de 20° (L)", 2.0, _recipient(0.3, T_20C_K).volume_garde_m3(penchee) * 1000.0, 0.02) and ok
	return ok


func test_volume_garde_couchee() -> bool:
	var litres: float = _recipient(0.3, T_20C_K).volume_garde_m3(Vector3(9.81, 0.0, 0.0)) * 1000.0
	return _verifier("Volume gardé, couchée : %.5f L, attendu 0 à 1 mL près" % litres, absf(litres) <= 0.001)


# La formule change quand l'eau ne couvre plus tout le fond : pas de saut à cet endroit.
func test_volume_garde_continu() -> bool:
	var r := _recipient(0.3, T_20C_K)
	var avant: float = r.volume_garde_m3(GRAVITE)
	var ok := true
	for i in range(1, 901):
		var garde: float = r.volume_garde_m3(GRAVITE.rotated(Vector3.RIGHT, deg_to_rad(i * 0.1)))
		ok = ok and garde <= avant + 1e-12 and avant - garde < 1.5e-5
		avant = garde
	return _verifier("Volume gardé : baisse sans saut de 0 à 90°", ok)


# (100 + 15) / 2 = 57,5 °C
func test_melange() -> bool:
	var r := _recipient(0.3, T_100C_K)
	r.evaporation_active = false
	r.ajouter_eau(0.3, 288.15)
	return _comparer("0,3 kg à 100 °C + 0,3 kg à 15 °C (°C)", 57.5, r.temperature_k - 273.15, 0.01)


# (1255,8 x 100 + 500 x 100 + 1255,8 x 15) / (2 x 1255,8 + 500) = 64,6 °C
func test_melange_avec_metal() -> bool:
	var r := _recipient(0.3, T_100C_K)
	r.evaporation_active = false
	r.capacite_metal_j_k = 500.0
	r.ajouter_eau(0.3, 288.15)
	for i in roundi(300.0 / PAS_S):
		r.avancer(PAS_S)
	return _comparer("Même mélange avec le métal (°C)", 64.6, r.temperature_k - 273.15, 0.01)


func test_filet() -> bool:
	var r := _recipient(0.3, T_20C_K)
	r.ouverture_m2 = SURFACE_M2
	for i in roundi(10.0 / PAS_S):
		r.ajouter_eau(0.1 * PAS_S, 288.15)
		r.verser(PAS_S, GRAVITE)
		r.avancer(PAS_S)
	return _comparer("Filet de 0,1 kg/s pendant 10 s (kg)", 1.0, r.eau_kg + r.vapeur_kg + r.vapeur_echappee_kg - 0.3, 0.01)


func test_debordement() -> bool:
	var r := _recipient(0.3, T_20C_K)
	r.ouverture_m2 = SURFACE_M2
	for i in roundi(60.0 / PAS_S):
		r.ajouter_eau(0.1 * PAS_S, 288.15)
		r.verser(PAS_S, GRAVITE)
		r.avancer(PAS_S)
	return _comparer("Pleine, le surplus déborde (kg)", 3.0, r.eau_kg, 0.03)


func test_renversee_se_vide() -> bool:
	var r := _recipient(2.0, T_20C_K)
	r.ouverture_m2 = SURFACE_M2
	r.verser(PAS_S, -GRAVITE)
	var ok := _verifier("Retournée : pas vide en un seul pas (%.2f kg)" % r.eau_kg, r.eau_kg > 1.0)
	for i in roundi(5.0 / PAS_S):
		r.verser(PAS_S, -GRAVITE)
		r.avancer(PAS_S)
	return _verifier("Retournée : vide après 5 s (%.6f kg)" % r.eau_kg, r.eau_kg < 0.001) and ok


# Refroidir le foyer de 600 à 300 °C : 500 x 300 / (4186 x 80 + 2,257e6) = 58 g
func test_eteindre() -> bool:
	var bas_kg := 0.0
	var haut_kg := 0.1
	for i in 20:
		var essai_kg := 0.5 * (bas_kg + haut_kg)
		if _feu_apres(essai_kg).allume:
			bas_kg = essai_kg
		else:
			haut_kg = essai_kg
	return _comparer("Eau à 20 °C qui éteint le foyer (g)", 58.0, haut_kg * 1000.0, 0.05)


func test_feu_repart_ou_se_rallume() -> bool:
	var f := _feu_apres(0.03)
	var ok := _verifier("30 g d'eau : le feu reste allumé", f.allume)
	ok = _verifier("30 g d'eau : il est revenu à 600 °C (%.0f °C)" % (f.temperature_k - 273.15), f.temperature_k > 863.0) and ok
	f.recevoir_eau(1.0, T_20C_K)
	for i in 180:
		f.avancer(PAS_S)
	ok = _verifier("1 kg d'eau : éteint", not f.allume) and ok
	f.basculer()
	ok = _verifier("Encore mouillé : ne se rallume pas", not f.allume) and ok
	for i in roundi(60.0 / PAS_S):
		f.avancer(PAS_S)
	f.basculer()
	return _verifier("Sec : se rallume", f.allume) and ok


func test_dix_minutes_au_hasard() -> bool:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 2
	var r := Recipient.new(0.003, SURFACE_M2, 0.3, T_20C_K)
	var gravite := GRAVITE
	var filet_kg_s := 0.0
	var valide := true
	var pire := 0.0
	var versee_5_min := 0.0
	for i in roundi(600.0 / PAS_S):
		if i % 120 == 0:
			gravite = GRAVITE.rotated(Vector3.RIGHT, hasard.randf_range(0.0, PI) if hasard.randf() < 0.2 else 0.0)
			filet_kg_s = 0.1 if hasard.randf() < 0.4 else 0.0
			r.puissance_w = 3000.0 if hasard.randf() < 0.6 else 0.0
			r.ouverture_m2 = SURFACE_M2 if hasard.randf() < 0.7 else 20e-6
		if r.ouverture_m2 == SURFACE_M2:
			r.ajouter_eau(filet_kg_s * PAS_S, 288.15)
			r.verser(PAS_S, gravite)
		r.avancer(PAS_S)
		for valeur: float in [r.eau_kg, r.vapeur_kg, r.air_kg, r.temperature_k, r.temperature_metal_k, r.pression_pa(), r.eau_versee_kg]:
			valide = valide and is_finite(valeur) and valeur >= 0.0
		var attendu_kg: float = 0.3 + r.eau_ajoutee_kg
		pire = maxf(pire, absf(r.eau_kg + r.vapeur_kg + r.vapeur_echappee_kg + r.eau_versee_kg - attendu_kg) / attendu_kg)
		if i == roundi(300.0 / PAS_S):
			versee_5_min = r.eau_versee_kg
	print("       10 min au hasard : ajoutée %.1f kg, versée %.1f kg (%.1f à 5 min), échappée %.2f kg" % [r.eau_ajoutee_kg, r.eau_versee_kg, versee_5_min, r.vapeur_echappee_kg])
	var ok := _verifier("Bilan d'eau, écart max %.7f %% (tolérance 0.1 %%)" % (pire * 100.0), pire <= 0.001 and versee_5_min > 0.5)
	return _verifier("10 min au hasard : valeurs valides", valide) and ok


# --- Outils ---

## Sans pertes, sans métal, sans air ambiant.
func _recipient(eau_kg: float, temperature_k: float) -> Recipient:
	var r := Recipient.new(0.003, SURFACE_M2, eau_kg, temperature_k)
	r.pertes_w_par_k = 0.0
	r.capacite_metal_j_k = 0.0
	r.vitesse_renouvellement_m_s = 0.0
	return r


## Foyer bien chaud qui reçoit cette eau d'un coup, une minute plus tard.
func _feu_apres(eau_kg: float) -> Feu:
	var f := Feu.new()
	f.basculer()
	f.temperature_k = Feu.T_FOYER_ALLUME_K
	f.recevoir_eau(eau_kg, T_20C_K)
	for i in roundi(120.0 / PAS_S):
		f.avancer(PAS_S)
	return f


func _comparer(cas: String, attendu: float, obtenu: float, tolerance: float) -> bool:
	var ecart := (obtenu - attendu) / attendu
	var ok := absf(ecart) <= tolerance  # faux si NaN
	print("%s  %s : attendu %s, obtenu %.5f, écart %+.3f %% (tolérance %s %%)"
			% ["ok   " if ok else "ECHEC", cas, attendu, obtenu, ecart * 100.0, tolerance * 100.0])
	return ok


func _verifier(cas: String, ok: bool) -> bool:
	print("%s  %s" % ["ok   " if ok else "ECHEC", cas])
	return ok
