extends Control
## Le nom de ce qu'on regarde, et la touche qui s'en sert, sous le viseur. À la forge : le geste du moment.
## Demande de Paul (01/01/2027) : il ne savait pas à quoi servaient les objets du départ.
## Ça dit à quoi sert une chose, pas comment réussir. Les nombres restent dans F3.

const Jeu := preload("res://monde/jeu.gd")
const Recolte := preload("res://monde/recolte.gd")
const Forge := preload("res://monde/forge.gd")
const Arbres := preload("res://monde/arbres.gd")
const Bloc := preload("res://monde/bloc.gd")
const Blocs := preload("res://monde/blocs.gd")
const Mine := preload("res://monde/mine.gd")
const Machine := preload("res://monde/machine.gd")
const Habillage := preload("res://vue/habillage.gd")

const OBJETS := {"bois": "Bûche", "pierre": "Pierre", "cuivre": "Cuivre", "seau": "Seau"}
const RESERVES := {"bois": "Réserve de bois", "pierre": "Réserve de pierre", "cuivre": "Réserve de cuivre"}
const POSTES := {"feu": "Feu", "enclume": "Enclume", "forme": "Forme à rouler", "anneau": "Anneau : relever la pièce", "tas": "Prendre une plaque neuve"}
const RECOIT := {"tas": "Réserve", "machine": "Ta machine", "manette": "Ta machine", "prise": "Ta machine", "crochet": "Ta machine", "siege": "Ta machine", "bateau": "Bateau"}
const MANETTES := {"frein": ["Frein lâché", "Frein serré"], "embrayage": ["Embrayage desserré", "Embrayage serré"], "robinet": ["Vapeur fermée", "Vapeur ouverte"],
		"interrupteur": ["Courant coupé", "Courant mis"], "rateau": ["Râteau levé", "Râteau baissé"], "toupie": ["Toupie levée", "Toupie baissée"], "plateau": ["Rampe levée", "Rampe baissée"]}
const MANQUE_CUIVRE := "Casse un filon à la pioche et pose les morceaux devant l'atelier, ou garde-les dans ton sac"
const SOUS_TENSION_V := 1.0
const FROID_K := 700.0  # en dessous, le cuivre durcit sous les coups

@export var recolte: Recolte

var _vu := ["", "", ""]  # le nom, le geste, et le poste de la forge sous la souris


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _physics_process(_delta: float) -> void:
	var jeu := recolte.jeu
	var vu := ["", "", ""]
	if jeu.en_cours and not jeu.bleu.visible and not (jeu.forge and jeu.forge.cage.ouverte):  # la cage a son propre écran
		if jeu.forge and jeu.forge.ouverte:
			vu = _a_la_forge(jeu.forge)
		elif jeu.pose_en_cours:
			vu = ["Poser ta machine", "Clic : poser ici    B : annuler    Elle prend le bois, la pierre et le cuivre qui traînent autour", ""]
		else:
			vu = _ce_qu_on_regarde(jeu) + [""]
	if vu != _vu or vu[2]:
		_vu = vu
		queue_redraw()


# --- Dehors ---

func _ce_qu_on_regarde(jeu: Jeu) -> Array:
	if jeu.conduit:
		var vise := jeu.viser()
		var sur_la_machine: bool = vise and vise.collider == jeu.conduit.machine
		return ["Chariot", "Z : partir    S : s'arrêter    Q et D : tourner    " + _outil(jeu.conduit) + ("E : allumer le feu, lancer le volant" if sur_la_machine else "E : descendre")]
	if jeu.a_bord:
		return ["", ""]
	var v := jeu.viser()
	var corps: Node = v.collider if v else null
	var porte: String = jeu.porte.get("quoi", "")
	if recolte.tenu:
		# Un gros rondin cache ce qu'il y a derrière : on regarde à travers, comme le fait le clic.
		var la: String = RECOIT.get(recolte.derriere_tenu().get_meta("role", "") if recolte.derriere_tenu() else "", "")
		return [la, "Clic : mettre dedans" if la else "E : lâcher"]
	if jeu.cables.en_main:
		return _cable(jeu, corps)
	if jeu.cordes.en_main:
		if jeu.cordes.peut_tenir(corps):
			return ["Tronc" if corps.get_meta("role") == "bois" else "Rocher", "E : l'accrocher"]
		return ["Crochet en main", "E sur un tronc abattu ou un rocher détaché : l'accrocher    E ailleurs : le lâcher"]
	if corps and jeu.cordes.tient(corps):
		return ["Accroché à la corde", "X : décrocher"]
	match corps.get_meta("role", "") if corps else "":
		"forge":
			return ["Forge : faire une pièce de tes mains", "E : s'installer"]
		"cage":
			return ["Cage à marteaux : faire un contenant", "E : s'installer"]
		"outil":
			return ["Hache" if corps.get_meta("outil") == "hache" else "Pioche", "E : prendre"]
		"objet":
			if porte:
				return ["", "Clic : poser"]
			for p in jeu.poses:
				if p.noeud == corps:
					return [OBJETS[p.quoi], "Clic : prendre"]
		"tas":
			var nom: String = RESERVES[corps.get_meta("quoi")] + " : elle paie le bateau"
			if porte and porte != "seau":
				return [nom, "Clic : déposer"]
			return [nom, "E : vider ton sac" if recolte.sac_kg() > 0.0 else "Clic : en reprendre"]
		"machine":
			return _machine(corps as Machine, porte)
		"siege":
			if porte:
				return _machine((corps.get_parent() as Jeu.Chariot).machine, porte)
			return ["Chariot", "E : monter    X : démonter"]
		"manette":
			if porte:
				return _machine(corps.get_parent() as Machine, porte)
			return [_manette((corps.get_parent() as Machine).posee, corps.get_meta("manette")), "E : la basculer"]
		"crochet":
			if porte:
				return _machine(corps.get_parent() as Machine, porte)
			return ["Corde du treuil", "E : prendre le crochet"]
		"prise":
			if porte:
				return _machine(corps.get_parent() as Machine, porte)
			return _prise(jeu, corps.get_parent() as Machine, corps.get_meta("prise"))
		"mine":
			if porte == "seau":
				return ["Mine noyée", "Clic dans l'eau : remplir le seau"]
			return ["Mine noyée, pleine de cuivre", "La roue de la pompe attend une machine posée tout près (B)"]
		"cale":
			return ["Cale : construire un bateau", "E : construire, avec le bois et le cuivre de la réserve d'ici"]
		"bateau":
			return ["Bateau", "Clic : charger" if porte else "E : monter    B : y poser ta machine"]
		"phare":
			return ["La tour", "E : allumer" if not jeu.lumiere_allumee else ""]
		"bois":
			return ["Tronc" if corps.ancre else "Rondin", _frapper("hache", "pour l'abattre") if corps.ancre else "E : porter ou traîner" + _couper()]
		"bloc":
			return [_rocher(corps, v.position), _frapper("pioche", "dans ses fentes") if corps.ancre or recolte.en_main == "pioche" else "E : ramasser"]
		"arbre":
			return ["Arbre", _frapper("hache", "pour l'abattre")]
		"decor":
			var trouve := recolte.decor.piece_touchee(corps, v.shape)
			var nom: String = trouve[0].pieces[trouve[1]][0] if trouve else ""
			if nom in Arbres.COUPABLES:
				return ["Arbre", _frapper("hache", "pour l'abattre")]
			if nom.begins_with("bloc_"):
				return ["Gros rocher" if Blocs.est_gros(int(nom.trim_prefix("bloc_"))) else "Rocher", _frapper("pioche", "dans ses fentes")]
	return ["", ""]


## Pioche en main, ce qui est sous la pointe : une fente cède bien plus vite que la roche pleine.
func _rocher(b: Bloc, ou: Vector3) -> String:
	if recolte.en_main == "pioche" and b.sim.fente_en(b.to_local(ou - recolte.jeu.joueur.oeil().basis.z * Recolte.POINTE_M)):
		return "Fente"
	if b.matiere_en(ou) == Recolte.Roche.CUIVRE:
		return "Cuivre"
	return "Gros rocher" if Blocs.est_gros(b.rang) and b.sim.presents.size() > 1 else "Rocher"


func _frapper(outil: String, pourquoi: String) -> String:
	if recolte.en_main == outil:
		return "Clic : tenir pour lever, lâcher pour frapper"
	if outil in recolte.possedes:
		return "%d : sortir la %s %s" % [1 if outil == "hache" else 2, outil, pourquoi]
	return "Il faut la %s, au départ" % outil


func _couper() -> String:
	return "    Clic : couper" if recolte.en_main == "hache" else ""


func _prise(jeu: Jeu, m: Machine, id: String) -> Array:
	if not jeu.tient_en_place(m):
		return ["Prise", "Aucun câble ne peut suivre un bateau ou un chariot"]
	var p := m.posee.mecanisme
	var vive: bool = absf(p.fils[p.fil_de[id + "/fil"]].tension_v) > SOUS_TENSION_V
	return ["Prise, sous tension" if vive else "Prise, sans courant",
			"E : tirer un câble" + ("    X : débrancher" if jeu.cables.est_branchee(m, id) else "")]


## Un câble dans la main.
func _cable(jeu: Jeu, corps: Node) -> Array:
	if corps == null or corps.get_meta("role", "") != "prise":
		return ["Câble en main", "E sur la prise d'une autre machine : le brancher    E ailleurs : le lâcher"]
	match jeu.cables.empeche(corps.get_parent() as Machine, corps.get_meta("prise")):
		"deja":
			return ["Prise", "Celle-ci ne va pas : il en faut une autre"]
		"cuivre":
			return ["Prise", "Pas assez de cuivre dans ton sac ou autour de toi pour un câble si long"]
	return ["Prise", "E : brancher le câble, payé en cuivre"]


func _outil(c: Jeu.Chariot) -> String:
	if c.outils().is_empty():
		return ""
	return "R : %s %s    " % ["lever" if c.outil_baisse() else "baisser", "la toupie" if c.machine.casseur and c.machine.casseur.toupies else "le râteau" if c.rateaux else "la rampe"]


## Ce qu'elle commande, et où elle en est.
func _manette(p: Machine.MachinePosee, id: String) -> String:
	var ouverte: bool = p.voulues[id] > 0.5
	for l: Dictionary in p.mecanisme.leviers.values():
		if id in l.manettes:
			return MANETTES[l.type][1 if ouverte else 0]
	return "Manette : elle n'est reliée à rien"


func _machine(m: Machine, porte: String) -> Array:
	if porte == "seau":
		return ["Ta machine", "Clic : verser l'eau"]
	if porte == "bois":
		return ["Ta machine", "Clic : donner la bûche"]
	var p := m.posee
	if p.mecanisme.foyers.is_empty():
		return ["Ta machine", "X : démonter"]
	var manque: Array[String] = []
	if p.bois_kg <= 0.0:
		manque.append("du bois")
	if p.eau_kg <= 0.0 and p.niveau() < 0.3:
		manque.append("de l'eau")
	if manque and not p.allumee:
		return ["Ta machine", "Il lui faut " + " et ".join(manque) + "    X : démonter"]
	if not p.allumee:
		return ["Ta machine", "E : allumer    X : démonter"]
	if absf(p.vitesse_rad_s()) > 1.0:
		return ["Ta machine tourne", "Maj + E : éteindre"]
	return ["Ta machine chauffe", "E : lancer le volant, quand la pression est là    T maintenu : accélérer le temps"]


# --- À la forge ---

func _a_la_forge(f: Forge) -> Array:
	if f.en_attente:
		return ["", "", ""]
	if f.vide:
		return ["Il n'y a plus de cuivre", MANQUE_CUIVRE + "    E : sortir", "Prendre une plaque neuve" if f.survol == "tas" else ""]
	var t := f.tole
	var nom := "Forge"
	var geste := ""
	match t.lieu:
		Forge.Tole.Lieu.FEU:
			nom = "La plaque chauffe"
			geste = "Clic droit : la porter sur l'enclume"
		Forge.Tole.Lieu.ENCLUME:
			if t.plus_chaud_k() < FROID_K:
				nom = "Le cuivre est froid, il durcit"
				geste = "Clic droit : la remettre au feu"
			else:
				nom = "Étaler la plaque"
				geste = "Tenir le clic pour lever la masse, lâcher pour frapper    Assez grande : cliquer la forme, à droite"
		Forge.Tole.Lieu.FORME:
			if t.roule < 1.0:
				nom = "Rouler la plaque en tube"
				geste = "Tenir le clic et pousser la souris vers le haut"
			elif not t.est_fermee():
				nom = "Fermer la couture"
				geste = "Tenir le clic et suivre la fente au chalumeau"
			else:
				nom = "Le tube est fermé"
				geste = "Cliquer l'anneau bleu : il part dans le monde bleu"
	return [nom, geste + "    E : sortir", POSTES.get(f.survol, "") if f.trajet >= 1.0 and f.scan < 0.0 else ""]


# --- Dessin ---

func _draw() -> void:
	var k := size.y / Habillage.HAUTEUR_PX
	var forge := recolte.jeu.forge if recolte.jeu.en_cours else null
	var dedans: bool = forge != null and forge.ouverte
	var y := size.y * (0.9 if dedans else 0.56)
	_ecrire(_vu[0], Vector2(0.0, y), size.x, roundi(25.0 * k), Habillage.TRAIT)
	_ecrire(_vu[1], Vector2(0.0, y + 28.0 * k), size.x, roundi(19.0 * k), Habillage.PALE)
	if dedans and _vu[2]:
		_ecrire(_vu[2], forge.souris_px + Vector2(-200.0, -18.0) * k, 400.0 * k, roundi(20.0 * k), Habillage.CHAUD)


func _ecrire(texte: String, ou: Vector2, large: float, corps: int, couleur: Color) -> void:
	if texte.is_empty() or corps < 1:
		return
	var police := ThemeDB.fallback_font
	draw_string_outline(police, ou, texte, HORIZONTAL_ALIGNMENT_CENTER, large, corps, maxi(2, corps / 3), Color(0.02, 0.05, 0.1, 0.8))
	draw_string(police, ou, texte, HORIZONTAL_ALIGNMENT_CENTER, large, corps, couleur)
