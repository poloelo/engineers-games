extends RefCounted
## Les toupies et les marteaux d'une machine posée, face à la vraie roche : ce qu'ils touchent, ce qu'ils y font,
## et ce que la machine reçoit en retour. Leurs lois sont dans sim/foreuse.gd, sim/recepteurs.gd et sim/roche.gd.
##
## Simplifications :
## - La toupie est un cylindre lisse pour Jolt, ses dents comprises. Son ressort pousse dans l'axe du bras.
## - Ce qu'elle arrache part d'un seul morceau à la fois, celui qui dépasse le plus, et tombe en tas juste dessous.
## - Son ressort rentré à fond, c'est un patin du bras qui s'appuie sur la roche : les dents ne reçoivent jamais plus que lui.
## - Sur la terre ou la montagne, elle frotte et chauffe sans rien arracher : le sol ne se creuse pas.
## - Le recul d'un marteau couché n'est pas senti : ce qu'il tire en armant, il le rend en partant.

const MachinePosee := preload("res://sim/machine_posee.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")
const Foreuse := preload("res://sim/foreuse.gd")
const Roulage := preload("res://sim/roulage.gd")
const Pieces := preload("res://sim/pieces.gd")
const Formes := preload("res://monde/formes.gd")
const Bloc := preload("res://monde/bloc.gd")

const RECUL_M := 0.1  # on la cherche d'un peu derrière : une forme déjà dans la roche ne la verrait pas
const GARDE_M := 0.11  # les deux glissières d'un marteau touchent la roche quand il lui reste cette course
const TOUCHE_M := 0.02  # elle touche déjà, si elle est aussi près
const GLISSE_RAD_S := 0.5  # plus lente, ses dents se posent sans traîner
const COPEAU_M3 := 0.004  # 10 kg : on ne retaille pas la roche pour moins
const COPEAU_PART := 0.02  # ni pour moins que ça du morceau
const TAS_S := 0.5  # entre deux regards sur ce qui traîne
const TAS_M := 6.0
const COUP_MIN_J := 5.0  # sa tête qui se repose sur la roche n'est pas un coup
const MARTEAU_X_M := 0.13  # de l'axe de sa came à sa tige, comme dans monde/monde_bleu.gd
const MARTEAU_BAS_M := -0.34
const TETE_M := 0.1  # du milieu de sa tête aux points qui peuvent toucher

var toupies: Array[Dictionary] = []  ## {id, pivot, cote, sort_m : de combien le bras est sorti, touche, ou, sens : du bras, dans le monde}
var marteaux: Array[Dictionary] = []  ## {id, haut : sa tête levée, sens, touche, ou}

var _porteur: CollisionObject3D  # le chariot, ou la machine
var _machine: Node3D
var _posee: MachinePosee
var _exclus: Array[RID] = []
var _depuis_s := INF


static func utile(plan: MachinePosee.Plan) -> bool:
	return plan.pieces.values().any(func(p: Dictionary) -> bool: return p.type in ["toupie", "marteau"])


## place : d'un point du plan et de sa profondeur vers le repère de la machine.
func _init(porteur: CollisionObject3D, machine: Node3D, posee: MachinePosee, place: Callable, milieu_z: float) -> void:
	_porteur = porteur
	_machine = machine
	_posee = posee
	for id: String in posee.plan.pieces:
		var piece: Dictionary = posee.plan.pieces[id]
		if piece.type == "toupie":
			toupies.append({"id": id, "pivot": place.call(Pieces.position(piece), milieu_z), "cote": Roulage.cote(posee.plan, piece), "sort_m": Foreuse.COURSE_M,
					"touche": false, "ou": Vector3.ZERO, "sens": Vector3.ZERO, "vu_m3": 0.0, "attend_m3": 0.0})
		elif piece.type == "marteau":
			var tour: float = 0.5 * PI * piece.vise
			var haut := Pieces.position(piece) + Vector2(MARTEAU_X_M, MARTEAU_BAS_M + Recepteurs.MARTEAU_HAUT_M).rotated(tour)
			var sens := Vector2(0.0, -1.0).rotated(tour)
			marteaux.append({"id": id, "haut": place.call(haut, Pieces.profondeur_m(piece)), "sens": Vector3(sens.x, sens.y, 0.0), "touche": {}, "coups": 0})


## Le milieu du rouleau, dans le repère de la machine. sort_m : de combien son bras est sorti.
func rouleau(t: Dictionary, sort_m: float) -> Vector3:
	var piece: Dictionary = _posee.plan.pieces[t.id]
	return t.pivot + sens_du_bras(t) * (piece.bras_m - Foreuse.COURSE_M + sort_m)


func sens_du_bras(t: Dictionary) -> Vector3:
	var u := Foreuse.sens(_posee.plan, _posee.plan.pieces[t.id], _posee.mecanisme.toupies[t.id].baisse)
	return Vector3(u.x, u.y, 0.0)


## Avant que la machine tourne : ce qu'elle touche décide de ce qui la retient. part : voir monde/chariot.gd.
func avancer(duree_s: float, recolte: Node, part := 1.0) -> void:
	_depuis_s += duree_s
	if _depuis_s > TAS_S:
		_depuis_s = 0.0
		_exclure(recolte)
	for t in toupies:
		_forer(t, duree_s, recolte, part)
	for m in marteaux:
		_marteler(m, recolte)


## La machine elle-même, le joueur, et les tas de cailloux, que les dents écartent sans effort.
func _exclure(recolte: Node) -> void:
	_exclus = [_porteur.get_rid(), recolte.jeu.joueur.get_rid()]
	for n: Node in [_porteur, _machine] + _porteur.get_children() + _machine.get_children():
		if n is CollisionObject3D:
			_exclus.append(n.get_rid())
	for p: Dictionary in recolte.jeu.poses:
		if p.noeud.global_position.distance_to(_machine.global_position) < TAS_M:
			_exclus.append(p.noeud.get_rid())


func _forer(t: Dictionary, duree_s: float, recolte: Node, part: float) -> void:
	var piece: Dictionary = _posee.plan.pieces[t.id]
	var etat: Dictionary = _posee.mecanisme.toupies[t.id]
	var arrache: float = etat.arrache_m3 - t.vu_m3
	t.vu_m3 = etat.arrache_m3
	var g := _machine.global_transform
	t.sens = (g.basis * sens_du_bras(t)).normalized()
	var forme := CylinderShape3D.new()
	forme.radius = piece.tete_m + 0.7 * Foreuse.DENTS_M
	forme.height = Foreuse.LARGE_M
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Formes.SOLIDE | Formes.VISABLE
	q.exclude = _exclus
	q.transform = Transform3D(g.basis.orthonormalized() * Basis(Vector3.RIGHT, 0.5 * PI), g * rouleau(t, -RECUL_M))
	var loin := RECUL_M + Foreuse.COURSE_M + TOUCHE_M
	q.motion = t.sens * loin
	var espace := _machine.get_world_3d().direct_space_state
	var libre := espace.cast_motion(q)
	if libre[1] >= 1.0 and espace.intersect_shape(q, 1).is_empty():
		t.sort_m = Foreuse.COURSE_M
		t.touche = false
		etat.appui_n = 0.0
		return
	t.sort_m = clampf(libre[0] * loin - RECUL_M, 0.0, Foreuse.COURSE_M) if libre[1] < 1.0 else 0.0
	t.touche = true
	etat.appui_n = piece.appui_n
	t.ou = g * rouleau(t, t.sort_m) + t.sens * piece.tete_m
	var tourne: float = _posee.mecanisme.axes.vitesse_rad_s[etat.axe]
	# Le ressort repousse la machine, et les dents la tirent vers où elles vont.
	var traine: Vector3 = -g.basis.z.normalized().cross(t.sens) * signf(tourne) * minf(1.0, absf(tourne) / GLISSE_RAD_S) * Foreuse.MORD * piece.appui_n
	_recevoir((traine - t.sens * piece.appui_n) * part, t.ou)
	q.transform.origin = g * rouleau(t, t.sort_m) + t.sens * TOUCHE_M
	q.motion = Vector3.ZERO
	var choisi := {}
	var pres := INF
	for v in espace.intersect_shape(q, 12):
		if v.collider is RigidBody3D and not v.collider.freeze:
			v.collider.apply_impulse(t.sens * piece.appui_n * duree_s, t.ou - v.collider.global_position)
		var bloc: Bloc = recolte.bloc_touche(v)
		if bloc == null:
			continue
		var i := bloc.morceau_de(v.shape) if bloc == v.collider else -1
		if i < 0:
			continue
		var sens: Vector3 = bloc.global_basis.inverse() * t.sens
		var d := INF
		for p: Vector3 in bloc.sim.morceau(i).points:
			d = minf(d, sens.dot(p - bloc.to_local(t.ou)))
		if d < pres:
			pres = d
			choisi = {"bloc": bloc, "i": i, "sens": sens}
	if choisi.is_empty():
		return  # de la terre, du bois, la montagne : elle frotte
	t.attend_m3 += arrache
	var entier: float = choisi.bloc.sim.morceau(choisi.i).volume_m3
	if t.attend_m3 > maxf(COPEAU_M3, COPEAU_PART * entier):
		t.attend_m3 -= recolte.ronger(choisi.bloc, choisi.i, choisi.sens, t.attend_m3, t.ou, -t.sens)


func _marteler(m: Dictionary, recolte: Node) -> void:
	var etat: Dictionary = _posee.mecanisme.marteaux[m.id]
	if etat.coups > m.coups and m.touche and etat.dernier_j > COUP_MIN_J:
		recolte.coup_de_machine(m.touche, m.touche.sens, etat.dernier_j, sqrt(2.0 * etat.dernier_j * etat.masse_kg))
	m.coups = etat.coups
	var g := _machine.global_transform
	var sens: Vector3 = (g.basis * m.sens).normalized()
	var loin := Recepteurs.MARTEAU_HAUT_M + TOUCHE_M
	var pres := INF
	m.touche = {}
	var cote := sens.cross(g.basis.z).normalized()
	for ecart: Vector3 in [Vector3.ZERO, cote, -cote, g.basis.z.normalized(), -g.basis.z.normalized()]:
		var de: Vector3 = g * m.haut + ecart * TETE_M
		var r := PhysicsRayQueryParameters3D.create(de, de + sens * loin, Formes.SOLIDE | Formes.VISABLE, _exclus)
		r.hit_from_inside = true
		var v := _machine.get_world_3d().direct_space_state.intersect_ray(r)
		if v and de.distance_to(v.position) < pres:
			pres = de.distance_to(v.position)
			m.touche = v
			m.touche.sens = sens
			if v.normal == Vector3.ZERO:
				m.touche.normal = -sens
	_posee.mecanisme.buter_marteau(m.id, Recepteurs.MARTEAU_HAUT_M - pres if pres < INF else 0.0)


func _recevoir(force: Vector3, ou: Vector3) -> void:
	if _porteur.has_method("tirer") and not (_porteur.freeze and _machine.endormie):
		_porteur.tirer(force, ou)
