extends RefCounted
## Les câbles entre les machines posées dehors. Calculs à la main dans taches/12-cables.md.

const Plan := preload("res://sim/plan.gd")
const Exemples := preload("res://sim/exemples.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const MachinePosee := preload("res://sim/machine_posee.gd")
const Cablage := preload("res://sim/cablage.gd")

const PAS_S := 1.0 / 60.0


func _proche(nom: String, valeur: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(valeur - attendu) <= tolerance
	print("%s %s : attendu %s, obtenu %s (tolérance %s)" % ["ok    " if ok else "ECART ", nom, String.num(attendu, 6), String.num(valeur, 6), String.num(tolerance, 9)])
	return ok


func _bilan(m: Mecanisme) -> bool:
	var passe := m.chaleur_j + absf(m.travail_main_j) + absf(m.pile_j) + absf(m.prise_j) + absf(m.depart_j)
	return _proche("Énergie (J)", m.energie_j() - m.depart_j, m.energie_attendue_j() - m.depart_j, 1e-6 * passe + 1e-6)


## La seule pièce de ce type.
func _piece(m: MachinePosee, type: String) -> String:
	for id: String in m.plan.pieces:
		if m.plan.pieces[id].type == type:
			return id
	return ""


func _seule(type: String, reglages := {}) -> MachinePosee:
	var plan := Plan.new()
	plan.relier(plan.poser(type, 0.0, 0.0, reglages), "fil", plan.poser("trou_fil", 0.4, 0.0), "fil")
	return MachinePosee.new(plan)


func _cable(a: MachinePosee, b: MachinePosee, longueur_m: float) -> Dictionary:
	return {"de": [a.mecanisme, _piece(a, "trou_fil")], "vers": [b.mecanisme, _piece(b, "trou_fil")], "longueur_m": longueur_m, "courant_a": 0.0}


func _avancer(machines: Array[MachinePosee], cables: Array, duree_s: float) -> void:
	for i in roundi(duree_s / PAS_S):
		Cablage.partager(machines.map(func(m: MachinePosee) -> Mecanisme: return m.mecanisme), cables, PAS_S)
		for m in machines:
			m.avancer(PAS_S)


## Ce que les machines ont donné et qu'aucune n'a reçu : la chaleur du câble.
func _perdu_j(machines: Array[MachinePosee]) -> float:
	var total := 0.0
	for m in machines:
		total -= m.mecanisme.prise_j
	return total


# 1,68e-8 x 100 / 2,5e-6 = 0,672 ohm, et 8960 x 2,5e-6 x 100 = 2,24 kg.
func test_le_cable() -> bool:
	return _proche("100 m (ohm)", Cablage.ohm(100.0), 0.672, 1e-9) and _proche("100 m (kg)", Cablage.masse_kg(100.0), 2.24, 1e-9)


# Pile de 20 étages : 20 V derrière 2 ohms. Ampoule : 6 ohms. Câble : 0,672. 20 / 8,672 = 2,3063 A, soit 13,838 V à l'ampoule,
# 31,91 W de lumière, et 0,672 x 2,3063² = 3,574 W perdus en route. Filament : (31,91 / (0,35 x 5,67e-8 x 2,3e-5))^(1/4) = 2892 K.
func test_ampoule_au_bout_du_cable() -> bool:
	var pile := _seule("pile", {"etages": 20.0})
	var ampoule := _seule("ampoule")
	var cable := _cable(pile, ampoule, 100.0)
	var deux: Array[MachinePosee] = [pile, ampoule]
	_avancer(deux, [cable], 10.0)
	var ok := _proche("Courant (A)", cable.courant_a, 2.3063, 0.0002)
	ok = _proche("Tension au bout (V)", ampoule.mecanisme.fils[0].tension_v, 13.838, 0.001) and ok
	ok = _proche("Filament (K)", ampoule.mecanisme.ampoules[_piece(ampoule, "ampoule")].temperature_k, 2892.0, 3.0) and ok
	ok = _proche("Chaleur du câble en 10 s (J)", _perdu_j(deux), 35.74, 0.02) and ok
	ok = _bilan(pile.mecanisme) and _bilan(ampoule.mecanisme) and ok
	# Débranchée, elle s'éteint et la pile ne s'use plus.
	_avancer(deux, [], 20.0)
	var reste: float = pile.mecanisme.piles[_piece(pile, "pile")].reste_c
	_avancer(deux, [], 1.0)
	ok = _proche("Charge gardée (C)", pile.mecanisme.piles[_piece(pile, "pile")].reste_c, reste, 1e-9) and ok
	var filament: float = ampoule.mecanisme.ampoules[_piece(ampoule, "ampoule")].temperature_k
	print("       filament à %.0f K, 21 s après" % filament)
	return filament < 800.0 and ok


# Une pile, une machine vide qui sert de relais, deux ampoules au bout, 100 m entre chaque.
# Les deux branches font (0,672 + 6) / 2 = 3,336 ohms. 20 / (2 + 0,672 + 3,336) = 3,3289 A, partagés en deux.
func test_relais_et_partage() -> bool:
	var pile := _seule("pile", {"etages": 20.0})
	var plan := Plan.new()
	plan.poser("trou_fil", 0.0, 0.0)
	var relais := MachinePosee.new(plan)
	var toutes: Array[MachinePosee] = [pile, relais, _seule("ampoule"), _seule("ampoule")]
	var cables := [_cable(pile, relais, 100.0), _cable(toutes[2], relais, 100.0), _cable(relais, toutes[3], 100.0)]
	_avancer(toutes, cables, 1.0)
	return (_proche("Dans la ligne (A)", cables[0].courant_a, 3.3289, 1e-4) and _proche("Vers la première (A)", -cables[1].courant_a, 1.66445, 1e-4)
			and _proche("Vers la deuxième (A)", cables[2].courant_a, 1.66445, 1e-4))


# La main tient une dynamo de 200 tours (0,6 V par rad/s, 1 ohm) à 30 rad/s : 18 V. Au bout de 50 m (0,336 ohm),
# un moteur léger de 100 tours (0,3 V par rad/s, 0,5 ohm) presque libre s'approche de 18 / 0,3 = 60 rad/s.
# Il pourrait s'affoler : il change de vitesse plus vite que le câble n'est calculé.
func test_moteur_leger_au_bout_du_cable() -> bool:
	var dynamo := _seule("dynamo", {"tours": 200.0})
	var moteur := _seule("dynamo", {"tours": 100.0})
	var plan := dynamo.plan
	plan.poser("volant", 0.0, 0.0)  # sans lui, la main tient la dynamo par à-coups
	dynamo = MachinePosee.new(plan)
	var deux: Array[MachinePosee] = [dynamo, moteur]
	dynamo.pousser(-30.0)
	var cable := _cable(dynamo, moteur, 50.0)
	_avancer(deux, [cable], 40.0)
	var vitesse := absf(moteur.vitesse_rad_s())
	var haut := vitesse
	var bas := vitesse
	for i in 60:
		_avancer(deux, [cable], PAS_S)
		haut = maxf(haut, absf(moteur.vitesse_rad_s()))
		bas = minf(bas, absf(moteur.vitesse_rad_s()))
	print("       moteur à %.2f rad/s, %.4f A" % [vitesse, cable.courant_a])
	var ok := _proche("Le moteur reste calme (rad/s)", haut - bas, 0.0, 0.05)
	ok = vitesse > 50.0 and vitesse < 60.0 and ok
	print("       perdu dans le câble : %.3f J" % _perdu_j(deux))
	return _perdu_j(deux) > 0.0 and _bilan(dynamo.mecanisme) and _bilan(moteur.mecanisme) and ok


## Dans le bleu, la prise a un courant d'essai. Dehors, le lampadaire reste éteint tant qu'aucun câble n'arrive.
func test_lampadaire() -> bool:
	var plan := Exemples.lampadaire()
	var bleu := Mecanisme.new(plan)
	for i in 300:
		bleu.avancer(PAS_S)
	var dehors := MachinePosee.new(plan)
	dehors.avancer(1.0)
	var ampoule := _piece(dehors, "ampoule")
	# 15 V derrière 1 ohm : 15 x 6 / 7 = 12,857 V, 27,55 W, 2788 K.
	return (_proche("Filament dans le bleu (K)", bleu.ampoules[ampoule].temperature_k, 2788.0, 3.0) and _bilan(bleu)
			and _proche("Filament dehors (K)", dehors.mecanisme.ampoules[ampoule].temperature_k, 293.15, 1e-6))


## La centrale à vapeur allume sa lampe témoin et deux lampadaires à 100 m, sans caler.
func test_centrale() -> bool:
	var plan := Exemples.centrale()
	var neuve := Mecanisme.new(plan)
	var chaudieres := {}
	for id: String in neuve.chaudieres:
		chaudieres[id] = {"eau_kg": 0.5 * neuve.chaudieres[id].chambre.volume_m3 * 1000.0, "temperature_k": 393.15}
	var centrale := MachinePosee.new(plan, {"chaudieres": chaudieres, "bois_kg": 30.0, "eau_kg": 20.0, "allumee": true})
	var toutes: Array[MachinePosee] = [centrale, MachinePosee.new(Exemples.lampadaire()), MachinePosee.new(Exemples.lampadaire())]
	var cables := [_cable(toutes[0], toutes[1], 100.0), _cable(toutes[1], toutes[2], 100.0)]
	centrale.pousser(-6.0)
	_avancer(toutes, cables, 3.0)
	centrale.pousser(0.0)
	_avancer(toutes, cables, 90.0)
	var filaments := toutes.map(func(m: MachinePosee) -> float: return m.mecanisme.ampoules[_piece(m, "ampoule")].temperature_k)
	print("       axe à %.1f rad/s, %.2f bar, filaments %s, câbles %.2f et %.2f A" % [centrale.vitesse_rad_s(), centrale.surpression_pa() / 1e5,
			filaments, cables[0].courant_a, cables[1].courant_a])
	# Plus loin, moins de tension : on voit la ligne qui coûte.
	return filaments[0] > filaments[1] and filaments[1] > filaments[2] and filaments[2] > 1800.0 and filaments[0] < 3300.0 and _bilan(centrale.mecanisme)
