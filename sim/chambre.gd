extends "res://sim/recipient.gd"
## Récipient relié à un autre, ou à l'air libre, par des passages de gaz : chaudière, cylindre.
##
## Le débit de recipient.gd ignore le mur du son et surestime le débit au-delà de 2 atmosphères
## environ. Ici ouverture_m2 reste à 0, et le gaz passe par echanger() : débit d'un gaz
## compressible, bloqué quand la pression en aval descend sous 55 % de celle en amont.
##
## Simplification : l'indice GAMMA est celui de la vapeur, même s'il reste un peu d'air.

const GAMMA := 1.3
const RAPPORT_CRITIQUE := 0.5457  # (2 / (GAMMA + 1)) ^ (GAMMA / (GAMMA - 1))
const PART_MAX := 0.5  # part du contenu qui peut sortir en un pas

## L'eau condensée part avec la vapeur, comme un brouillard. Faux pour une chaudière : l'eau reste au fond.
var brume := false


## Débit en kg/s à travers un orifice, d'une pression à une autre plus basse.
static func debit_orifice_kg_s(aire_m2: float, amont_pa: float, rho_kg_m3: float, aval_pa: float) -> float:
	if aire_m2 <= 0.0 or amont_pa <= aval_pa:
		return 0.0
	var rapport := maxf(aval_pa / amont_pa, RAPPORT_CRITIQUE)
	var detente := pow(rapport, 2.0 / GAMMA) - pow(rapport, (GAMMA + 1.0) / GAMMA)
	return COEF_DEBIT * aire_m2 * sqrt(rho_kg_m3 * amont_pa * 2.0 * GAMMA / (GAMMA - 1.0) * maxf(0.0, detente))


## Laisse passer le gaz de la chambre la plus comprimée vers l'autre. Sans autre : l'air libre.
## Renvoie [masse sortie d'ici en kg, énergie sortie d'ici en J], négatives si ça rentre.
func echanger(autre: RefCounted, aire_m2: float, duree_s: float) -> PackedFloat64Array:
	var p := pression_pa()
	var p_autre: float = autre.pression_pa() if autre else PRESSION_ATM_PA
	if aire_m2 <= 0.0 or p == p_autre:
		return PackedFloat64Array([0.0, 0.0])
	if p < p_autre:
		if autre:
			var recu: PackedFloat64Array = autre.echanger(self, aire_m2, duree_s)
			return PackedFloat64Array([-recu[0], -recu[1]])
		return _aspirer(aire_m2, p, duree_s)
	var masse_kg := _masse_mobile_kg()
	if masse_kg <= 0.0:
		return PackedFloat64Array([0.0, 0.0])
	var raideur: float = raideur_pa_kg() + (autre.raideur_pa_kg() if autre else 0.0)
	var debit := debit_orifice_kg_s(aire_m2, p, masse_kg / _volume_gaz_m3(), p_autre)
	var paquet := _prendre(minf(_vers_equilibre_kg(debit, (p - p_autre) / raideur, duree_s) / masse_kg, PART_MAX))
	if autre:
		autre._recevoir(paquet)
	return PackedFloat64Array([paquet[0] + paquet[1] + paquet[2], paquet[3]])


## Une paroi a bougé, et le gaz a donné ce travail-là.
func detendre(nouveau_m3: float, travail_j: float) -> void:
	var energie_j := energie_interne_j() - travail_j
	volume_m3 = nouveau_m3
	_equilibrer(energie_j)


## Combien la pression monte par kg de gaz ajouté. Estimation pour un gaz sec : si de la vapeur
## se condense la pression monte moins, donc on s'approche de l'équilibre sans le dépasser.
func raideur_pa_kg() -> float:
	return GAMMA * R_VAPEUR_J_KG_K * temperature_k / _volume_gaz_m3()


## Exposant n de pression x volume^n constant, pour une détente sans échange de chaleur.
## Mouillée, la vapeur se condense en se détendant : la pression baisse moins vite (Zeuner).
func indice_detente() -> float:
	if eau_kg > 0.0:
		return 1.13
	var cp := air_kg * CP_AIR_J_KG_K + vapeur_kg * CP_VAPEUR_J_KG_K
	return cp / (cp - air_kg * R_AIR_J_KG_K - vapeur_kg * R_VAPEUR_J_KG_K)


## Énergie du contenu et du métal.
func energie_totale_j() -> float:
	return energie_interne_j() + capacite_metal_j_k * temperature_metal_k


func _aspirer(aire_m2: float, p: float, duree_s: float) -> PackedFloat64Array:
	var rho := PRESSION_ATM_PA / (R_AIR_J_KG_K * temperature_ext_k)
	var debit := debit_orifice_kg_s(aire_m2, PRESSION_ATM_PA, rho, p)
	var masse_kg := _vers_equilibre_kg(debit, (PRESSION_ATM_PA - p) / raideur_pa_kg(), duree_s)
	var energie_j := masse_kg * _enthalpie_air_j_kg(temperature_ext_k)
	_recevoir(PackedFloat64Array([0.0, masse_kg, 0.0, energie_j]))
	return PackedFloat64Array([-masse_kg, -energie_j])


## Les pressions s'égalisent parfois en moins d'un pas : on tend vers l'égalité, jamais au-delà.
static func _vers_equilibre_kg(debit_kg_s: float, equilibre_kg: float, duree_s: float) -> float:
	return equilibre_kg * (1.0 - exp(-debit_kg_s * duree_s / equilibre_kg))


func _masse_mobile_kg() -> float:
	return vapeur_kg + air_kg + (eau_kg if brume else 0.0)


## Retire cette part du gaz. Renvoie [vapeur, air, eau, énergie]. Le gaz emporte son enthalpie.
func _prendre(part: float) -> PackedFloat64Array:
	var vapeur := part * vapeur_kg
	var air := part * air_kg
	var eau := part * eau_kg if brume else 0.0
	var energie_j := (vapeur * _enthalpie_vapeur_j_kg(temperature_k) + air * _enthalpie_air_j_kg(temperature_k)
			+ eau * C_EAU_J_KG_K * (temperature_k - T_REF_K))
	var reste_j := energie_interne_j() - energie_j
	vapeur_kg -= vapeur
	air_kg -= air
	eau_kg -= eau
	_equilibrer(reste_j)
	return PackedFloat64Array([vapeur, air, eau, energie_j])


func _recevoir(paquet: PackedFloat64Array) -> void:
	var energie_j := energie_interne_j() + paquet[3]
	vapeur_kg += paquet[0]
	air_kg += paquet[1]
	eau_kg += paquet[2]
	_equilibrer(energie_j)


## Juste quand la dernière goutte s'évapore, la recherche de recipient.gd peut osciller sans fin
## entre deux températures et rendre une énergie fausse. On finit alors par dichotomie.
func _equilibrer(energie_j: float) -> void:
	super(energie_j)
	var eau_totale := eau_kg + vapeur_kg
	if eau_totale + air_kg <= 0.0 or absf(energie_interne_j() - energie_j) < 1e-9 * (1.0 + absf(energie_j)):
		return
	var bas_k := temperature_k
	var haut_k := temperature_k
	var marge_k := 1.0
	while bas_k > 1.0 and _energie_a_j(eau_totale, bas_k) > energie_j:
		bas_k = maxf(1.0, bas_k - marge_k)
		marge_k *= 2.0
	while haut_k < 1e7 and _energie_a_j(eau_totale, haut_k) < energie_j:
		haut_k += marge_k
		marge_k *= 2.0
	for i in 60:
		var milieu_k := 0.5 * (bas_k + haut_k)
		if _energie_a_j(eau_totale, milieu_k) > energie_j:
			haut_k = milieu_k
		else:
			bas_k = milieu_k
	temperature_k = 0.5 * (bas_k + haut_k)
	vapeur_kg = _vapeur_equilibre_kg(eau_totale, temperature_k) if evaporation_active else vapeur_kg
	eau_kg = eau_totale - vapeur_kg


func _energie_a_j(eau_totale: float, t_k: float) -> float:
	var vapeur := _vapeur_equilibre_kg(eau_totale, t_k) if evaporation_active else vapeur_kg
	return _energie_j(eau_totale - vapeur, vapeur, t_k)
