extends RefCounted
## Le banc d'essai et l'air : ce qu'il mesure doit être ce que la machine fait vraiment.

const Exemples := preload("res://sim/exemples.gd")
const Carte := preload("res://sim/carte_moteur.gd")
const Banc := preload("res://sim/banc.gd")
const Air := preload("res://sim/air.gd")
const Axes := preload("res://sim/axes.gd")
const Chambre := preload("res://sim/chambre.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Plan := preload("res://sim/plan.gd")


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func test_air() -> bool:
	# À la main, 1000 m plus haut : 293,15 - 6,5 = 286,65 K, 289,9 K en moyenne.
	# 101325 x exp(-9,81 x 1000 / (287 x 289,9)) = 101325 x exp(-0,11791) = 90055 Pa.
	var haut: Air = Air.new().monte_de(1000.0, 9.81)
	var ok := _proche("Pression à 1000 m (Pa)", haut.pression_pa, 90055.0, 15.0)
	ok = _proche("Température à 1000 m (K)", haut.temperature_k, 286.65, 1e-9) and ok
	# 40000/101325 x 293,15/230 x 0,21/0,2095 = 0,3948 x 1,2746 x 1,0024 = 0,5044.
	ok = _proche("Feu dans l'air de la glace", Air.new(4.0e4, 230.0, 0.21).force_du_feu(), 0.5044, 1e-4) and ok
	return _proche("Sans oxygène", Air.new(1.0e5, 300.0, 0.1).force_du_feu(), 0.0, 0.0) and ok


func test_frein_du_banc() -> bool:
	# 2 kg.m2 de 10 à 6 rad/s : (100 - 36) x 2 / 2 = 64 J.
	var axes := Axes.new()
	var a := axes.ajouter(2.0, 0.0, 10.0)
	axes.assembler()
	var ok := _proche("Pris par le frein (J)", axes.imposer_vitesse(a, 6.0), 64.0, 1e-9)
	return _proche("Rendu (J)", axes.imposer_vitesse(a, 10.0), -64.0, 1e-9) and ok


## Un piston ne fait pas mieux que Carnot : sous 2 bar, 406,7 K contre 373,1 K dehors, 8,2 %.
func test_le_banc_ne_cree_rien() -> bool:
	var plan := Exemples.moteur()
	var r := Banc.mesurer(plan, Air.new(), 2.0e5, -10.0)
	var rendement: float = r.puissance_w / r.chaleur_w
	print("rendement %.2f %%" % (100.0 * rendement))
	# Dans un air plus mince, la même surpression donne une vapeur plus froide, qui demande moins de chaleur.
	var mince := Banc.mesurer(plan, Air.new(4.0e4, 230.0, 0.21), 2.0e5, -10.0)
	print("air mince : %.0f W pour %.0f W de chaleur, au lieu de %.0f pour %.0f" % [mince.puissance_w, mince.chaleur_w, r.puissance_w, r.chaleur_w])
	return rendement > 0.01 and rendement < 0.082 and mince.chaleur_w < r.chaleur_w


## La carte annonce où la machine se stabilise à vide. La vraie machine, mise là, doit y rester.
func test_la_carte_dit_vrai() -> bool:
	var air := Air.new()
	var plan := Exemples.moteur_serre()
	var carte := Carte.new(plan, air)
	while not carte.finie:
		carte.mesurer_un_point()
	var libre := carte.vitesse_libre_rad_s()
	var regime := carte.regime(libre)
	var chaudieres := {}
	var neuve := MachinePosee.new(plan).mecanisme
	for id: String in neuve.chaudieres:
		chaudieres[id] = {"eau_kg": MachinePosee.NIVEAU_VOULU * neuve.chaudieres[id].chambre.volume_m3 * 1000.0,
				"temperature_k": Chambre.temperature_ebullition_k(air.pression_pa + regime.pression_pa)}
	var posee := MachinePosee.new(plan, {"chaudieres": chaudieres, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true})
	var m := posee.mecanisme
	m.axes.imposer_vitesse(m.axe_de[posee.sortie], carte.sens * libre)
	for i in 300:
		posee.avancer(0.1)
	var ok := _proche("Vitesse à vide (rad/s)", absf(posee.vitesse_rad_s()), libre, 0.05 * libre)
	return _proche("Pression à vide (Pa)", posee.surpression_pa(), regime.pression_pa, 0.1 * regime.pression_pa) and ok


func test_rien_a_mesurer() -> bool:
	var vide := Carte.new(Plan.new(), Air.new())
	var eau := Carte.new(Exemples.roue_a_eau(), Air.new())
	return vide.finie and vide.defaut == "sans_moteur" and eau.defaut == "sans_moteur"


## Montée dans un air mince, une machine froide n'aspire ni ne souffle.
func test_montee_sur_place() -> bool:
	var m := MachinePosee.new(Exemples.moteur()).mecanisme
	m.respirer(Air.new(4.0e4, 230.0, 0.21), true)
	var ok := true
	for c: Dictionary in m.chaudieres.values() + m.cylindres.values():
		ok = _proche("Pression dedans (Pa)", c.chambre.pression_pa(), 4.0e4, 1.0) and ok
	return ok
