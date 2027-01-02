extends Node
## Les câbles tirés d'une machine à l'autre. Le courant est dans sim/cablage.gd.
## On tire un câble d'une prise, on marche jusqu'à une autre, on le branche : il se paie en cuivre, à la longueur.
##
## Simplifications :
## - Un câble pend entre ses deux prises et se couche où le sol le touche. Il ne s'accroche à rien et n'arrête personne.
## - Il ne sort pas de la planète de départ, et le bateau n'en a pas.

const Jeu := preload("res://monde/jeu.gd")
const Machine := preload("res://monde/machine.gd")
const Cablage := preload("res://sim/cablage.gd")

const FLECHE := 0.05  # de combien il pend, en part de sa longueur
const FLECHE_MAX_M := 3.0
const SOL_M := 0.03
const PAS_M := 2.0  # entre deux points calculés
const POINTS := Vector2i(10, 90)

var jeu: Jeu
var liste: Array[Dictionary] = []  ## {de, prise_de, vers, prise_vers, longueur_m, courant_a, noeud, points}
var en_main := {}  ## Le câble qu'on tire : {machine, prise}.


func vider() -> void:
	en_main = {}
	liste.clear()  # leurs nœuds partent avec les autres ancres de la partie


func commencer(etat: Dictionary) -> void:
	for c: Dictionary in etat.get("liste", []):
		if maxi(c.de, c.vers) < jeu.machines.size():
			_creer(jeu.machines[c.de], c.prise_de, jeu.machines[c.vers], c.prise_vers, c.longueur_m)


func etat() -> Dictionary:
	return {"liste": liste.map(func(c: Dictionary) -> Dictionary: return {"de": jeu.machines.find(c.de), "prise_de": c.prise_de,
			"vers": jeu.machines.find(c.vers), "prise_vers": c.prise_vers, "longueur_m": c.longueur_m})}


func est_branchee(m: Machine, prise: String) -> bool:
	return liste.any(func(c: Dictionary) -> bool: return _touche(c, m, prise))


static func _touche(c: Dictionary, m: Machine, prise: String) -> bool:
	return c.de == m and c.prise_de == prise or c.vers == m and c.prise_vers == prise


# --- Les gestes ---

func tirer(m: Machine, prise: String) -> bool:
	if jeu.porte or not jeu.tient_en_place(m):
		return false
	en_main = {"machine": m, "prise": prise}
	return true


func lacher() -> void:
	en_main = {}


## Ce qu'il manque pour brancher ici : "" si rien, "deja", "cuivre".
func empeche(m: Machine, prise: String) -> String:
	if not jeu.tient_en_place(m) or m == en_main.machine and prise == en_main.prise:
		return "deja"
	if liste.any(func(c: Dictionary) -> bool: return _touche(c, m, prise) and _touche(c, en_main.machine, en_main.prise)):
		return "deja"
	var kg := Cablage.masse_kg(longueur_m(trace(prise_m(en_main.machine, en_main.prise), prise_m(m, prise))))
	return "" if jeu.assez(_payeur(), {"cuivre": kg}) else "cuivre"


func brancher(m: Machine, prise: String) -> bool:
	if empeche(m, prise):
		return false
	var longueur := longueur_m(trace(prise_m(en_main.machine, en_main.prise), prise_m(m, prise)))
	var cout := {"cuivre": Cablage.masse_kg(longueur)}
	var d := _payeur()
	if d.has("noeud"):
		jeu._payer(d, cout)
	else:
		var ici := jeu.reperer(jeu.joueur.global_position)
		jeu._prendre_autour(ici.x, ici.y, cout)
	_creer(en_main.machine, en_main.prise, m, prise, longueur)
	en_main = {}
	return true


## Le cuivre de tous les câbles de cette prise revient. Sans prise : tous ceux de la machine.
func debrancher(m: Machine, prise := "") -> void:
	if not en_main.is_empty() and en_main.machine == m:
		en_main = {}
	for c: Dictionary in liste.duplicate():
		if _touche(c, m, prise) if prise else m in [c.de, c.vers]:
			liste.erase(c)
			jeu._oter(c.noeud)
			for bout: Array in [[c.de, c.prise_de], [c.vers, c.prise_vers]]:
				bout[0].posee.mecanisme.prises[bout[1]].courant_a = 0.0
			jeu.rendre({"cuivre": Cablage.masse_kg(c.longueur_m)}, jeu.reperer(jeu.joueur.global_position), Jeu.CHANTIER_M)


func _payeur() -> Dictionary:
	var ici := jeu.reperer(jeu.joueur.global_position)
	var d := jeu.depot_pres(ici.x, ici.y, Jeu.CHANTIER_M)
	return d if d else {"stock": jeu.matieres_autour(ici.x, ici.y)}


func _creer(a: Machine, prise_a: String, b: Machine, prise_b: String, longueur: float) -> void:
	if not (a.posee.mecanisme.prises.has(prise_a) and b.posee.mecanisme.prises.has(prise_b)):
		return
	var points := trace(prise_m(a, prise_a), prise_m(b, prise_b))
	var milieu := points[points.size() / 2]
	var noeud := Node3D.new()
	jeu._ancrer(noeud, milieu.x, milieu.y, milieu.z)
	liste.append({"de": a, "prise_de": prise_a, "vers": b, "prise_vers": prise_b, "longueur_m": longueur, "courant_a": 0.0, "noeud": noeud, "points": points})


# --- Son tracé ---

## Est, nord, altitude d'une prise.
func prise_m(m: Machine, prise: String) -> Vector3:
	return jeu.reperer(m.global_transform * m.place_prise(prise))


## De a à b (est, nord, altitude) : il pend, et se couche sur le sol.
func trace(a: Vector3, b: Vector3) -> PackedVector3Array:
	var droit := a.distance_to(b)
	var nb := clampi(ceili(droit / PAS_M), POINTS.x, POINTS.y)
	var fleche := minf(FLECHE_MAX_M, FLECHE * droit)
	var points := PackedVector3Array([a])
	for i in range(1, nb):
		var t := float(i) / nb
		var p := a.lerp(b, t) - Vector3(0.0, 0.0, 4.0 * fleche * t * (1.0 - t))
		p.z = maxf(p.z, jeu.sol_m(p.x, p.y) + SOL_M)
		points.append(p)
	points.append(b)
	return points


static func longueur_m(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	return total


# --- Le courant ---

## Avant que les machines n'avancent. Une machine trop loin est en pause : rien ne passe par elle.
func avancer(duree_s: float, actives: Array[Machine]) -> void:
	if not en_main.is_empty() and (jeu.a_bord or jeu.planete.ici != 0
			or prise_m(en_main.machine, en_main.prise).distance_to(jeu.reperer(jeu.joueur.global_position)) > Cablage.LONGUEUR_MAX_M):
		lacher()
		jeu.evenement.emit("refus")
	if liste.is_empty():
		return
	var sims: Array = []
	var qui: Array[Dictionary] = []
	for c in liste:
		c.courant_a = 0.0
		if c.de in actives and c.vers in actives:
			qui.append(c)
			sims.append({"de": [c.de.posee.mecanisme, c.prise_de], "vers": [c.vers.posee.mecanisme, c.prise_vers], "longueur_m": c.longueur_m})
	Cablage.partager(jeu.machines.map(func(m: Machine) -> RefCounted: return m.posee.mecanisme), sims, duree_s)
	for i in qui.size():
		qui[i].courant_a = sims[i].courant_a
