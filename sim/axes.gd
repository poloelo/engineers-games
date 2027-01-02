extends RefCounted
## Des axes qui tournent, liés par des engrenages et des courroies.
##
## Des axes engrenés forment un groupe rigide : une seule vitesse, un rapport fixe par axe.
## Une boucle qui demande deux rapports différents bloque son groupe.
##
## Simplifications : dents sans jeu ni pertes, courroie sans masse et inextensible.

const PASSAGES := 30  # résolution des courroies et des frottements ensemble
const FROTTEMENT_COURROIE := 0.3
const TENSION_N := 100.0
const COURROIE_J_K := 150.0
const COURROIE_W_K := 1.5
const T_AMBIANTE_K := 293.15
const T_GLISSANTE_K := 360.0  # au-delà, la courroie accroche de moins en moins
const T_BRULEE_K := 480.0

# Par axe
var angle_rad := PackedFloat64Array()
var vitesse_rad_s := PackedFloat64Array()
var inertie_kg_m2 := PackedFloat64Array()

# Par courroie : axe et rayon de chaque côté, angle embrassé, température, glissement
var courroies: Array[Dictionary] = []

# Bilans
var frottement_j := 0.0
var glissement_j := 0.0  ## Chaleur donnée aux courroies.
var refroidi_j := 0.0  ## Chaleur que les courroies ont rendue à l'air.
var choc_j := 0.0  ## Perdue quand des axes de vitesses différentes sont engrenés.

var _engrenages: Array[Array] = []
var _bloques := {}
var _groupe := PackedInt32Array()  # le groupe de chaque axe
var _rapport := PackedFloat64Array()  # vitesse de l'axe / vitesse du groupe
var _inverse := PackedFloat64Array()  # 1 / inertie du groupe, 0 s'il est bloqué
var _omega := PackedFloat64Array()
var _part_plus := PackedFloat64Array()  # part des freins qui a servi au dernier pas, dans chaque sens
var _part_moins := PackedFloat64Array()


func ajouter(inertie: float, angle := 0.0, vitesse := 0.0) -> int:
	inertie_kg_m2.append(inertie)
	angle_rad.append(angle)
	vitesse_rad_s.append(vitesse)
	return angle_rad.size() - 1


## Les rayons, ou les nombres de dents.
func engrener(a: int, b: int, rayon_a: float, rayon_b: float) -> void:
	_engrenages.append([a, b, rayon_a, rayon_b])


## prise_n : la force qu'un embrayage laisse passer. Au-delà ses disques glissent, pas la courroie.
func relier_courroie(a: int, b: int, rayon_a_m: float, rayon_b_m: float, distance_m: float, prise_n := INF) -> int:
	var embrasse := PI - 2.0 * asin(clampf(absf(rayon_a_m - rayon_b_m) / maxf(1e-6, distance_m), 0.0, 1.0))
	courroies.append({"a": a, "b": b, "ra": rayon_a_m, "rb": rayon_b_m, "embrasse": embrasse,
			"prise_n": prise_n, "sol": false, "temperature_k": T_AMBIANTE_K, "glisse_m_s": 0.0, "force_n": 0.0})
	return courroies.size() - 1


## Une roue posée sur un sol qui avance en ligne droite. L'axe « sol » a pour inertie la masse de ce qui roule,
## et pour vitesse des mètres par seconde. Elle ne glisse que si l'effort dépasse prise_n.
## Une roue qui tourne dans le sens des aiguilles d'une montre avance vers la droite.
func poser_roue(a: int, sol: int, rayon_m: float, prise_n: float) -> int:
	courroies.append({"a": a, "b": sol, "ra": rayon_m, "rb": -1.0, "embrasse": 0.0,
			"prise_n": prise_n, "sol": true, "temperature_k": T_AMBIANTE_K, "glisse_m_s": 0.0, "force_n": 0.0})
	return courroies.size() - 1


## Le sol et ce qui roule dessus changent entre deux pas. Cet axe ne doit être engrené à aucun autre.
func imposer_sol(sol: int, masse_kg: float, vitesse_m_s: float) -> void:
	var g := _groupe[sol]
	inertie_kg_m2[sol] = masse_kg
	vitesse_rad_s[sol] = vitesse_m_s
	_inverse[g] = 1.0 / masse_kg
	_omega[g] = vitesse_m_s


func bloquer(a: int) -> void:
	_bloques[a] = true


func est_bloque(a: int) -> bool:
	return _inverse[_groupe[a]] == 0.0


## À appeler une fois tout ajouté.
func assembler() -> void:
	var nb := angle_rad.size()
	var voisins: Array[Array] = []
	for i in nb:
		voisins.append([])
	for e in _engrenages:
		voisins[e[0]].append([e[1], -e[2] / e[3]])
		voisins[e[1]].append([e[0], -e[3] / e[2]])
	_groupe.resize(nb)
	_groupe.fill(-1)
	_rapport.resize(nb)
	_inverse.clear()
	_omega.clear()
	for depart in nb:
		if _groupe[depart] >= 0:
			continue
		var g := _omega.size()
		var membres := [depart]
		var bloque := false
		_groupe[depart] = g
		_rapport[depart] = 1.0
		var k := 0
		while k < membres.size():
			var a: int = membres[k]
			k += 1
			bloque = bloque or _bloques.has(a)
			for v in voisins[a]:
				var rapport: float = _rapport[a] * v[1]
				if _groupe[v[0]] < 0:
					_groupe[v[0]] = g
					_rapport[v[0]] = rapport
					membres.append(v[0])
				elif absf(_rapport[v[0]] - rapport) > 1e-9 * absf(rapport):
					bloque = true
		var inertie := 0.0
		var elan := 0.0
		for a: int in membres:
			inertie += inertie_kg_m2[a] * _rapport[a] * _rapport[a]
			elan += inertie_kg_m2[a] * _rapport[a] * vitesse_rad_s[a]
			choc_j += 0.5 * inertie_kg_m2[a] * vitesse_rad_s[a] * vitesse_rad_s[a]
		_omega.append(0.0 if bloque else elan / inertie)
		_inverse.append(0.0 if bloque else 1.0 / inertie)
		for a: int in membres:
			vitesse_rad_s[a] = _omega[g] * _rapport[a]
	choc_j -= energie_cinetique_j()


## Engrenés ensemble ou sur le même axe.
func sont_lies(a: int, b: int) -> bool:
	return _groupe[a] == _groupe[b]


## Ce qu'on sent en poussant cet axe : toute la masse qui tourne avec lui. Infinie s'il est bloqué.
func inertie_sentie_kg_m2(a: int) -> float:
	var g := _groupe[a]
	return 1.0 / (_inverse[g] * _rapport[a] * _rapport[a]) if _inverse[g] > 0.0 else 1e12


func energie_cinetique_j() -> float:
	var total := 0.0
	for a in angle_rad.size():
		total += 0.5 * inertie_kg_m2[a] * vitesse_rad_s[a] * vitesse_rad_s[a]
	return total


func energie_courroies_j() -> float:
	var total := 0.0
	for c in courroies:
		total += COURROIE_J_K * c.temperature_k
	return total


## Force maximale qu'une courroie transmet avant de glisser. Formule d'Eytelwein.
static func force_max_n(embrasse_rad: float, temperature_k: float) -> float:
	var tenue := clampf((T_BRULEE_K - temperature_k) / (T_BRULEE_K - T_GLISSANTE_K), 0.0, 1.0)
	var e := exp(FROTTEMENT_COURROIE * tenue * embrasse_rad)
	return 2.0 * TENSION_N * (e - 1.0) / (e + 1.0)


## couples : ce qui pousse chaque axe. freins : le couple de frottement maximal de chaque axe.
## retenues : pareil, mais dans un seul sens. Deux par axe : contre le sens positif, contre le négatif.
## Renvoie de combien chaque axe a tourné. Le travail de chaque couple est couple x ce tour.
func avancer(couples_nm: PackedFloat64Array, freins_nm: PackedFloat64Array, dt_s: float,
		retenues_nm := PackedFloat64Array()) -> PackedFloat64Array:
	var nb_groupes := _omega.size()
	var avant := _omega.duplicate()
	# Impulsion maximale qui s'oppose au sens positif, et au sens négatif.
	var contre_plus := PackedFloat64Array()
	var contre_moins := PackedFloat64Array()
	contre_plus.resize(nb_groupes)
	contre_moins.resize(nb_groupes)
	for a in angle_rad.size():
		var g := _groupe[a]
		_omega[g] += couples_nm[a] * _rapport[a] * _inverse[g] * dt_s
		var frein := freins_nm[a] * absf(_rapport[a]) * dt_s
		contre_plus[g] += frein
		contre_moins[g] += frein
		if retenues_nm:
			# Deux cases par axe : contre le sens positif, puis contre le sens négatif.
			var plus := retenues_nm[2 * a] * absf(_rapport[a]) * dt_s
			var moins := retenues_nm[2 * a + 1] * absf(_rapport[a]) * dt_s
			contre_plus[g] += plus if _rapport[a] > 0.0 else moins
			contre_moins[g] += moins if _rapport[a] > 0.0 else plus
	var freine := PackedFloat64Array()  # impulsion de frottement de chaque groupe
	freine.resize(nb_groupes)
	var limites := PackedFloat64Array()
	for c in courroies:
		limites.append((c.prise_n if c.sol else minf(c.prise_n, force_max_n(c.embrasse, c.temperature_k))) * dt_s)
		c.force_n = clampf(c.force_n * dt_s, -limites[-1], limites[-1])
		_tirer(c, c.force_n)
	# Ce qui ne change pas d'un passage à l'autre est sorti des dictionnaires : cette boucle est la plus lourde du jeu.
	var nb_courroies := courroies.size()
	var kas := PackedFloat64Array()
	var kbs := PackedFloat64Array()
	var gas := PackedInt32Array()
	var gbs := PackedInt32Array()
	var souplesses := PackedFloat64Array()
	var forces := PackedFloat64Array()
	for c in courroies:
		var ka: float = c.ra * _rapport[c.a]
		var kb: float = c.rb * _rapport[c.b]
		var ga := _groupe[c.a]
		var gb := _groupe[c.b]
		kas.append(ka)
		kbs.append(kb)
		gas.append(ga)
		gbs.append(gb)
		souplesses.append((ka - kb) * (ka - kb) * _inverse[ga] if ga == gb else ka * ka * _inverse[ga] + kb * kb * _inverse[gb])
		forces.append(c.force_n)
	for passage in (PASSAGES if courroies else 1):
		var change := 0.0
		for i in nb_courroies:
			if souplesses[i] <= 1e-12:
				continue
			var ga := gas[i]
			var gb := gbs[i]
			var force := forces[i]
			var total := clampf(force - (kas[i] * _omega[ga] - kbs[i] * _omega[gb]) / souplesses[i], -limites[i], limites[i])
			var ecart := total - force
			change = maxf(change, absf(ecart))
			_omega[ga] += ecart * kas[i] * _inverse[ga]
			_omega[gb] -= ecart * kbs[i] * _inverse[gb]
			forces[i] = total
		for g in nb_groupes:
			if _inverse[g] == 0.0:
				continue
			var total := clampf(freine[g] - _omega[g] / _inverse[g], -contre_plus[g], contre_moins[g])
			_omega[g] += (total - freine[g]) * _inverse[g]
			freine[g] = total
		if change < 1e-9:
			break
	for i in nb_courroies:
		courroies[i].force_n = forces[i]

	# De combien chaque groupe a tourné, et ce que les frottements y ont pris.
	_part_plus.resize(nb_groupes)
	_part_moins.resize(nb_groupes)
	var tour := PackedFloat64Array()
	tour.resize(nb_groupes)
	for g in nb_groupes:
		tour[g] = 0.5 * (avant[g] + _omega[g]) * dt_s
		_part_plus[g] = -minf(0.0, freine[g]) / maxf(1e-30, contre_plus[g])
		_part_moins[g] = maxf(0.0, freine[g]) / maxf(1e-30, contre_moins[g])
		if freine[g] * avant[g] > 0.0:
			# Il a fait demi-tour pendant le pas. Un frottement ne peut pas aider : l'axe ralentit,
			# frottement au maximum, et ce pas finit à l'instant où il s'arrête.
			var limite := contre_plus[g] if avant[g] > 0.0 else contre_moins[g]
			var elan := absf(avant[g]) / _inverse[g]
			var pousse := (_omega[g] - avant[g]) / _inverse[g] - freine[g]
			tour[g] = 0.5 * avant[g] * dt_s * elan / (absf(pousse) + limite)
			_omega[g] = 0.0
			_part_plus[g] = 1.0 if avant[g] > 0.0 else 0.0
			_part_moins[g] = 1.0 - _part_plus[g]
			frottement_j += limite / dt_s * absf(tour[g])
		else:
			frottement_j -= freine[g] / dt_s * tour[g]
	var a_rendre := []
	for c in courroies:
		var ka: float = c.ra * _rapport[c.a]
		var kb: float = c.rb * _rapport[c.b]
		c.force_n /= dt_s
		c.glisse_m_s = ka * _omega[_groupe[c.a]] - kb * _omega[_groupe[c.b]]
		var chaleur_j: float = -c.force_n * (ka * tour[_groupe[c.a]] - kb * tour[_groupe[c.b]])
		var perdue_j: float = COURROIE_W_K * (c.temperature_k - T_AMBIANTE_K) * dt_s
		if c.sol or c.prise_n < force_max_n(c.embrasse, c.temperature_k):
			frottement_j += maxf(0.0, chaleur_j)  # dans le sol, ou dans les disques de l'embrayage, puis dans l'air
			if chaleur_j < 0.0:
				# Au pas où ça accroche, l'effort est compté sur le glissement moyen, un peu trop : un frottement ne
				# rend rien, c'est donc l'élan qui paie ce microjoule.
				a_rendre.append([c.b, c.a, -chaleur_j])
			chaleur_j = 0.0
		glissement_j += chaleur_j
		refroidi_j += perdue_j
		c.temperature_k += (chaleur_j - perdue_j) / COURROIE_J_K

	var tours := PackedFloat64Array()
	tours.resize(angle_rad.size())
	for a in angle_rad.size():
		var g := _groupe[a]
		tours[a] = tour[g] * _rapport[a]
		angle_rad[a] += tours[a]
		vitesse_rad_s[a] = _omega[g] * _rapport[a]
	for r: Array in a_rendre:
		frottement_j -= _payer(r[1], _payer(r[0], r[2]))
	return tours


## Comme prendre_elan(), mais donne au moins ce qu'il a : l'axe peut s'arrêter. Renvoie ce qui manque.
func _payer(a: int, energie_j: float) -> float:
	var g := _groupe[a]
	if energie_j <= 0.0 or _inverse[g] == 0.0:
		return energie_j
	var elan_j := 0.5 * _omega[g] * _omega[g] / _inverse[g]
	if elan_j > energie_j:
		return prendre_elan(a, energie_j)
	_omega[g] = 0.0
	for b in vitesse_rad_s.size():
		if _groupe[b] == g:
			vitesse_rad_s[b] = 0.0
	return energie_j - elan_j


## Prend cette énergie sur l'élan d'un axe. Renvoie ce qu'il n'a pas pu donner.
func prendre_elan(a: int, energie_j: float) -> float:
	var g := _groupe[a]
	var carre := _omega[g] * _omega[g] - 2.0 * energie_j * _inverse[g]
	if _inverse[g] == 0.0 or _omega[g] == 0.0 or carre <= 0.0:
		return energie_j
	var facteur := sqrt(carre) / absf(_omega[g])
	_omega[g] *= facteur
	for b in vitesse_rad_s.size():
		if _groupe[b] == g:
			vitesse_rad_s[b] = _omega[g] * _rapport[b]
	return 0.0


## Un frein de banc d'essai : met l'axe à cette vitesse. Renvoie l'énergie qu'il a prise, négative s'il a dû pousser.
func imposer_vitesse(a: int, vitesse: float) -> float:
	var g := _groupe[a]
	if _inverse[g] == 0.0:
		return 0.0
	var avant := _omega[g]
	_omega[g] = vitesse / _rapport[a]
	for b in vitesse_rad_s.size():
		if _groupe[b] == g:
			vitesse_rad_s[b] = _omega[g] * _rapport[b]
	return 0.5 * (avant * avant - _omega[g] * _omega[g]) / _inverse[g]


## Le couple qu'une retenue a vraiment exercé au dernier pas. Positive : contre le sens positif.
## Quand l'axe est arrêté, frottements et retenues se partagent l'effort.
func retenue_exercee_nm(a: int, retenue_nm: float) -> float:
	var g := _groupe[a]
	return retenue_nm * (_part_plus[g] if retenue_nm * _rapport[a] > 0.0 else _part_moins[g])


func _tirer(c: Dictionary, impulsion: float) -> void:
	var ga := _groupe[c.a]
	var gb := _groupe[c.b]
	_omega[ga] += impulsion * c.ra * _rapport[c.a] * _inverse[ga]
	_omega[gb] -= impulsion * c.rb * _rapport[c.b] * _inverse[gb]
