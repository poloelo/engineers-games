extends Node3D
## La corde des treuils dehors et son crochet : au repos sur la machine, dans la main, ou accroché à ce qu'elle traîne.
## Tout est lu dans monde/cordes.gd. Une corde trop longue pend : sa flèche vient de ce qu'elle a en trop.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Solides := preload("res://vue/solides.gd")

const BOUTS := 10
const MAIN := Vector3(0.22, -0.28, -0.6)  # depuis les yeux
const MOU := 0.01  # part de longueur en trop, quand elle suit la main
const EPAIS_M := 0.016
const SOL_M := 0.02

var jeu: Jeu
var camera: Camera3D
var _cordes := {}  # [machine, treuil] -> {bouts, crochet}


func _init(p_jeu: Jeu, p_camera: Camera3D) -> void:
	jeu = p_jeu
	camera = p_camera


func _process(_delta: float) -> void:
	var vues := {}
	for m in jeu.machines:
		for id: String in m.posee.mecanisme.cordes:
			var cle := [m, id]
			vues[cle] = true
			if not _cordes.has(cle):
				_cordes[cle] = _neuve()
			_suivre(_cordes[cle], m, id)
	for cle: Array in _cordes.keys():
		if not vues.has(cle):
			for n: Node in _cordes[cle].bouts + [_cordes[cle].crochet]:
				n.queue_free()
			_cordes.erase(cle)


func _neuve() -> Dictionary:
	var bouts: Array[MeshInstance3D] = []
	for i in BOUTS:
		bouts.append(Solides.boite(self, Vector3(EPAIS_M, EPAIS_M, 1.0), Solides.chanvre()))
	var crochet := Node3D.new()
	add_child(crochet)
	# Un anneau ouvert, la pointe vers le haut.
	for i in 8:
		var a := PI * (0.75 + 1.25 * i / 7.0)
		var b := Basis(Vector3.BACK, a)
		Solides.boite(crochet, Vector3(0.012, 0.028, 0.012), Solides.fonte(), b * Vector3(0.032, 0.0, 0.0) + Vector3(0.0, -0.045, 0.0), b)
	Solides.boite(crochet, Vector3(0.014, 0.05, 0.014), Solides.fonte(), Vector3(-0.022, -0.005, 0.0))
	return {"bouts": bouts, "crochet": crochet}


func _suivre(c: Dictionary, m: Machine, id: String) -> void:
	var de: Vector3 = jeu.cordes.tambour(m, id)
	var base := m.global_basis
	var tenu: Dictionary = jeu.cordes.en_main
	if not tenu.is_empty() and tenu.machine == m and tenu.treuil == id:
		var main := camera.global_transform * MAIN
		_tendre(c, de, main, de.distance_to(main) * (1.0 + MOU), base)
		return
	for a in jeu.cordes.liste:
		if a.machine == m and a.treuil == id and is_instance_valid(a.corps):
			_tendre(c, de, a.corps.to_global(a.point), a.corde.longueur_m(m.posee.mecanisme.cordes[id].enroule_m), base)
			return
	# Au repos, il pend devant le bâti, sous le tambour.
	var bout := m.global_transform * m.place_crochet(id)
	_tendre(c, de, bout, de.distance_to(bout), base)


func _tendre(c: Dictionary, de: Vector3, a: Vector3, longueur_m: float, base: Basis) -> void:
	var haut := jeu.joueur.up_direction
	var droit := de.distance_to(a)
	# Une corde peu lâche fait une parabole : longueur = droit + 8 f² / (3 droit).
	var fleche := sqrt(maxf(0.0, 0.375 * droit * (longueur_m - droit)))
	var avant := de
	for i in BOUTS:
		var t := (i + 1.0) / BOUTS
		var p := de.lerp(a, t) - haut * 4.0 * fleche * t * (1.0 - t)
		if fleche > 0.02 and i < BOUTS - 1:
			var ici := jeu.reperer(p)
			p += haut * maxf(0.0, jeu.sol_m(ici.x, ici.y) + SOL_M - ici.z)
		Solides.entre(c.bouts[i], avant, p)
		avant = p
	c.crochet.global_transform = Transform3D(base, a)
