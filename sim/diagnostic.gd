extends RefCounted
## Pourquoi une machine ne marche pas : ce qui manque, ce qui bloque, ce qui attend.
## Lit le plan et la simulation, ne change rien. Les phrases sont dans vue/textes_bleu.gd.
##
## Chaque constat : {id, code, port, grave}. port : l'attache en cause, ou "". grave : cette pièce ne peut pas servir.

const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Mouvement := preload("res://sim/mouvement.gd")
const Chambre := preload("res://sim/chambre.gd")
const Rateau := preload("res://sim/rateau.gd")
const Foreuse := preload("res://sim/foreuse.gd")
const Roulage := preload("res://sim/roulage.gd")

## Écart d'angle entre tiroir et piston hors duquel la vapeur entre au mauvais moment.
## Mesuré sur la machine d'exemple : en dehors, elle cale.
const CALAGE_MIN_RAD := 0.15
const CALAGE_MAX_RAD := 2.5
const RESTENT := ["puits", "pompe", "marteau", "ressort", "balancier", "aiguille"]  # dans le monde bleu, quand la machine en sort
const PRESSION_UTILE_PA := 2.0e4
const ARRET_RAD_S := 0.5
const GLISSE_M_S := 0.3
const ROUE_ECART_M := 0.3  # plus près, le chariot bascule
const ROUE_HAUTE_M := 0.06
const PLATEAU_BAS_M := 0.15
const DETENDU_RAD := 0.6

## Les attaches sans lesquelles une pièce ne sert à rien, dans l'ordre où on les cherche.
const INDISPENSABLES := {
	"cylindre": ["lumiere", "tige"],
	"tiroir": ["cylindre", "admission", "tige"],
	"pompe": ["tige", "aspiration"],
	"soupape": ["entree"],
	"sifflet": ["entree"],
	"robinet": ["entree", "sortie"],
	"poulie": ["gorge"],
	"embrayage": ["gorge"],
	"regulateur": ["bras"],
	"trou_levier": ["tringle"],
	"trou_fil": ["fil"],
	"sirene": ["entree"],
	"pile": ["fil"],
	"dynamo": ["fil"],
	"ampoule": ["fil"],
	"interrupteur": ["gauche", "droite"],
	"manivelle": ["maneton"],
	"excentrique": ["maneton"],
}


static func lire(plan: Plan, m: Mecanisme) -> Array[Dictionary]:
	var trouves: Array[Dictionary] = []
	for id: String in plan.pieces:
		var piece: Dictionary = plan.pieces[id]
		for port: String in INDISPENSABLES.get(piece.type, []):
			if not m._est_pris(id, port):
				trouves.append(_constat(id, "%s_%s" % [piece.type, port], port))
		match piece.type:
			"foyer":
				_foyer(trouves, id, m.foyers[id])
			"chaudiere", "forgee":
				_chaudiere(trouves, id, m)
			"cylindre":
				_cylindre(trouves, id, piece, m.cylindres[id])
				if m.cylindres[id].eclate:
					trouves.append(_constat(id, "eclate"))
			"pompe":
				_cylindre(trouves, id, piece, m.pompes[id])
			"tiroir":
				_tiroir(trouves, id, plan, m)
			"robinet":
				if m.leviers[id].tenue < 0.02:
					trouves.append(_constat(id, "robinet_ferme", "", false))
			"roue_pales":
				if not m._est_pris(id, "jet") and not m._est_pris(id, "eau"):
					trouves.append(_constat(id, "roue_sans_jet", "jet"))
			"lampe":
				if m.lampes[id].grillee:
					trouves.append(_constat(id, "lampe_grillee"))
			"embrayage":
				if m.leviers[id].tenue < 0.02:
					trouves.append(_constat(id, "embrayage_ouvert", "", false))
			"frein":
				if m.leviers[id].tenue > 0.02 and absf(m.axes.vitesse_rad_s[m.axe_de[id]]) < ARRET_RAD_S:
					trouves.append(_constat(id, "frein_serre", "", false))
			"ressort":
				if absf(m.ressorts[id].tordu_rad) < DETENDU_RAD and absf(m.axes.vitesse_rad_s[m.axe_de[id]]) < ARRET_RAD_S:
					trouves.append(_constat(id, "ressort_detendu", "", false))
			"balancier":
				if Mouvement.amplitude_rad(m.balanciers[id], m.gravite_m_s2) < Mouvement.LEVEE_RAD:
					trouves.append(_constat(id, "balancier_arrete"))
			"sirene":
				if m._est_pris(id, "entree") and absf(m.axes.vitesse_rad_s[m.axe_de[id]]) < ARRET_RAD_S:
					trouves.append(_constat(id, "sirene_arretee", "", false))
			"pile":
				if m.piles[id].reste_c <= 0.0:
					trouves.append(_constat(id, "pile_vide"))
			"interrupteur":
				if m.leviers[id].tenue < 0.5:
					trouves.append(_constat(id, "interrupteur_ouvert", "", false))
			"ampoule":
				if m.ampoules[id].grillee:
					trouves.append(_constat(id, "lampe_grillee"))
			"engrenage":
				if m.axes.est_bloque(m.axe_de[id]) and not _bielle_coincee(m, m.axe_de[id]):
					trouves.append(_constat(id, "engrenages_coinces"))
			"rateau":
				_rateau(trouves, id, plan)
			"toupie":
				_toupie(trouves, id, plan, m)
			"plateau":
				if plan.pieces.values().all(func(p: Dictionary) -> bool: return p.type != "roue"):
					trouves.append(_constat(id, "plateau_sans_roues"))
				elif plan.pieces[id].y - Roulage.sol_m(plan, plan.pieces[id], 0.0) < PLATEAU_BAS_M:
					trouves.append(_constat(id, "plateau_bas"))
	_roues(trouves, plan, m)
	for id: String in plan.liens:
		var lien: Dictionary = plan.liens[id]
		if plan.nature(lien.de, lien.port_de) == "courroie" and not Pieces.meme_rang(plan.pieces[lien.de], plan.pieces[lien.vers]):
			trouves.append(_constat(lien.vers, "courroie_travers", lien.port_vers))
	var roues: Array = plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == "engrenage")
	for i in roues.size():
		if roues.any(func(r: String) -> bool: return r != roues[i] and Pieces.s_engrenent(plan.pieces[r], plan.pieces[roues[i]])):
			continue
		if roues.any(func(r: String) -> bool: return r != roues[i] and Pieces.se_font_face(plan.pieces[r], plan.pieces[roues[i]])):
			trouves.append(_constat(roues[i], "engrenage_decale", "", false))
	for id: String in m.courroies:
		if absf(m.axes.courroies[m.courroies[id]].glisse_m_s) > GLISSE_M_S:
			trouves.append(_constat(id, "courroie_glisse", "", false))
	return trouves


static func _constat(id: String, code: String, port := "", grave := true) -> Dictionary:
	return {"id": id, "code": code, "port": port, "grave": grave}


## Celles qui portent la machine : assez écartées, toutes par terre, et plus bas que le reste.
static func _roues(trouves: Array[Dictionary], plan: Plan, m: Mecanisme) -> void:
	var bas := INF
	var x := Vector2(INF, -INF)
	for id: String in m.roues_sol:
		var piece: Dictionary = plan.pieces[id]
		bas = minf(bas, piece.y - piece.rayon_m)
		x = Vector2(minf(x.x, piece.x), maxf(x.y, piece.x))
	for id: String in m.roues_sol:
		var piece: Dictionary = plan.pieces[id]
		if x.y - x.x < ROUE_ECART_M:
			trouves.append(_constat(id, "roue_seule"))
		elif piece.y - piece.rayon_m > bas + ROUE_HAUTE_M:
			trouves.append(_constat(id, "roue_haute"))
		elif plan.pieces.values().any(func(p: Dictionary) -> bool: return not p.type in ["roue", "rateau", "plateau", "toupie"] and not p.type in Pieces.TROUS and not p.type in RESTENT and _bas_m(p) < bas):
			trouves.append(_constat(id, "roue_frotte", "", false))
		elif plan.pieces.values().all(func(p: Dictionary) -> bool: return p.type != "roue" or p.directrice < 0.5):
			trouves.append(_constat(id, "roue_tout_droit", "", false))
		if absf(m.axes.courroies[m.roues_sol[id].pneu].glisse_m_s) > GLISSE_M_S:
			trouves.append(_constat(id, "roue_patine", "", false))


static func _rateau(trouves: Array[Dictionary], id: String, plan: Plan) -> void:
	var piece: Dictionary = plan.pieces[id]
	var cote := Roulage.cote(plan, piece)
	var roues := plan.pieces.values().filter(func(p: Dictionary) -> bool: return p.type == "roue")
	if roues.is_empty():
		trouves.append(_constat(id, "rateau_sans_roues"))
	elif not Rateau.touche(plan, piece):
		trouves.append(_constat(id, "rateau_haut"))
	elif roues.any(func(p: Dictionary) -> bool: return cote * (p.x - piece.x) + p.rayon_m > cote * Rateau.bout_m(plan, piece, 1.0).x):
		trouves.append(_constat(id, "rateau_court"))


static func _toupie(trouves: Array[Dictionary], id: String, plan: Plan, m: Mecanisme) -> void:
	var piece: Dictionary = plan.pieces[id]
	var cote := Roulage.cote(plan, piece)
	var rentree: float = piece.bras_m * absf(Foreuse.sens(plan, piece, 1.0).x) - Foreuse.COURSE_M - piece.tete_m - Foreuse.DENTS_M
	if plan.pieces.values().any(func(p: Dictionary) -> bool: return p.type == "roue" and cote * (p.x - piece.x) + p.rayon_m > rentree):
		trouves.append(_constat(id, "toupie_courte"))
	if piece.appui_n < 1.2 * Foreuse.EFFLEURE_N:
		trouves.append(_constat(id, "toupie_effleure", "", false))
	elif absf(m.axes.vitesse_rad_s[m.toupies[id].axe]) < 0.05 and range(m.axes.vitesse_rad_s.size()).any(func(a: int) -> bool: return a != m.axe_sol and absf(m.axes.vitesse_rad_s[a]) > 2.0):
		trouves.append(_constat(id, "toupie_cale", "", false))


static func _bas_m(piece: Dictionary) -> float:
	return piece.y - (0.5 * Pieces.FOYER_M.y if piece.type == "foyer" else Pieces.rayon_m(piece))


static func _foyer(trouves: Array[Dictionary], id: String, f: Dictionary) -> void:
	if f.chaudiere == "":
		trouves.append(_constat(id, "foyer_seul"))
	if not f.alimente:
		trouves.append(_constat(id, "foyer_eteint" if f.charbon_kg <= 0.0 else "foyer_charbon", "charbon", f.charbon_kg <= 0.0))
	if f.tirage < 1.0:
		trouves.append(_constat(id, "foyer_fumee", "fumee", false))


static func _chaudiere(trouves: Array[Dictionary], id: String, m: Mecanisme) -> void:
	var c: Dictionary = m.chaudieres[id]
	if c.eclatee:
		trouves.append(_constat(id, "eclate"))
	elif c.chambre.eau_kg < 0.02 * c.chambre.volume_m3 * Chambre.RHO_EAU_KG_M3:
		trouves.append(_constat(id, "chaudiere_vide"))
	elif not m.foyers.values().any(func(f: Dictionary) -> bool: return f.chaudiere == id):
		trouves.append(_constat(id, "chaudiere_sans_feu"))


static func _cylindre(trouves: Array[Dictionary], id: String, piece: Dictionary, c: Dictionary) -> void:
	if c.axe < 0:
		return
	if c.impossible:
		trouves.append(_constat(id, "trop_pres"))
	elif 2.0 * c.r_m > 1.001 * piece.course_m:
		trouves.append(_constat(id, "piston_sort", "", false))


## Le tiroir et le piston doivent être décalés sur leur axe commun.
static func _tiroir(trouves: Array[Dictionary], id: String, plan: Plan, m: Mecanisme) -> void:
	var ecart := calage_rad(plan, m, id)
	if is_finite(ecart) and (absf(ecart) < CALAGE_MIN_RAD or absf(ecart) > CALAGE_MAX_RAD):
		trouves.append(_constat(Pieces.voisin(plan, id, "tige")[0], "calage"))


## Avance du tiroir sur le piston. Positive : la machine tourne dans le sens des aiguilles d'une montre.
static func calage_rad(plan: Plan, m: Mecanisme, tiroir: String) -> float:
	var bout := Pieces.voisin(plan, tiroir, "cylindre")
	if bout.is_empty() or not m.cylindres.has(bout[0]):
		return NAN
	var t: Dictionary = m.tiroirs[tiroir]
	var c: Dictionary = m.cylindres[bout[0]]
	return wrapf(t.phase_rad - c.phase_rad, -PI, PI) if t.axe >= 0 and t.axe == c.axe else NAN


static func _bielle_coincee(m: Mecanisme, axe: int) -> bool:
	return (m.cylindres.values() + m.pompes.values()).any(func(c: Dictionary) -> bool: return c.axe == axe and c.impossible)


## Une machine à vapeur prête et arrêtée : il lui faut un élan. Renvoie {id, sens}, ou rien.
static func a_lancer(plan: Plan, m: Mecanisme) -> Dictionary:
	for id: String in m.tiroirs:
		var ecart := calage_rad(plan, m, id)
		if not is_finite(ecart) or absf(ecart) < CALAGE_MIN_RAD or absf(ecart) > CALAGE_MAX_RAD:
			continue
		var axe: int = m.tiroirs[id].axe
		if m.freins.values().any(func(f: Dictionary) -> bool: return f.axe == axe and f.couple_nm > 1.0):
			continue  # il faut d'abord desserrer le frein
		if m.axes.est_bloque(axe) or absf(m.axes.vitesse_rad_s[axe]) > ARRET_RAD_S or not _arrive_de_la_vapeur(plan, m, id):
			continue
		var roue := ""
		for autre: String in m.axe_de:
			if m.axe_de[autre] == axe and (roue == "" or Pieces.rayon_m(plan.pieces[autre]) > Pieces.rayon_m(plan.pieces[roue])):
				roue = autre
		return {"id": roue, "sens": -1.0 if ecart > 0.0 else 1.0}
	return {}


static func _arrive_de_la_vapeur(plan: Plan, m: Mecanisme, tiroir: String) -> bool:
	var vus := {tiroir: true}
	var port := "admission"
	var ici := tiroir
	while true:
		var bout := Pieces.voisin(plan, ici, port)
		if bout.is_empty() or vus.has(bout[0]):
			return false
		ici = bout[0]
		vus[ici] = true
		if m.chaudieres.has(ici):
			return m.chaudieres[ici].chambre.pression_pa() - m.air.pression_pa > PRESSION_UTILE_PA
		if not m.robinets.has(ici) or m.leviers[ici].tenue < 0.02:
			return false
		port = "sortie" if bout[1] == "entree" else "entree"
	return false
