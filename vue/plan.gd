extends Node2D
## Dessine la machine du monde bleu, en mètres. Tout ce qui bouge est lu dans la simulation.
## Le remplissage blanc d'une chambre montre sa pression.

const MondeBleu := preload("res://monde/monde_bleu.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Prise := MondeBleu.Prise

const FOND := Color(0.055, 0.2, 0.42)
const TRAIT := Color(0.93, 0.97, 1.0)
const FIN := Color(0.93, 0.97, 1.0, 0.55)
const QUADRILLAGE := Color(1.0, 1.0, 1.0, 0.05)
const PRESSION_PLEINE_PA := 1.0e6  # surpression dessinée en blanc presque plein
const JAUGE_MAX_PA := 1.2e6
const JAUGE_RAYON_M := 0.045

const BOUFFEE_KG := 0.0002  # la plus petite bouffée dessinée
const BOUFFEE_VIE_S := 1.1
const NB_BOUFFEES_MAX := 300

@export var monde: MondeBleu

var _px := 0.002  # un pixel, en mètres
var _bouffees: Array[Dictionary] = []
var _en_attente := {}  # masse sortie par chaque ouverture, pas encore dessinée


func _process(delta: float) -> void:
	if not monde.visible:
		_bouffees.clear()
		return
	_px = 1.0 / monde.transform.x.length()
	_souffler(delta)
	queue_redraw()


# --- Vapeur qui sort ---

func _souffler(delta: float) -> void:
	var m := monde.machine
	var boite := monde.boite_y_m()
	var sortie := Vector2(monde.lumiere_x_m() + MondeBleu.SORTIE_M, boite - MondeBleu.BOITE_DEMI_M - 0.05)
	var joint := Vector2(monde.lumiere_x_m() + MondeBleu.ENTREE_M, MondeBleu.CHAUDIERE_Y_M + 0.03)
	_sortir("echappement", m.debit_echappement_kg_s * delta, sortie, Vector2(-0.4, -1.0))
	_sortir("joint", m.debit_fuite_joint_kg_s * delta, joint, Vector2(1.0, 0.3))
	_sortir("piston", m.debit_fuite_piston_kg_s * delta, Vector2(monde.bout_x_m(), -0.5 * m.diametre_m), Vector2(1.0, -0.2))
	if m.chaudiere_eclatee:
		_sortir("chaudiere", m.debit_trou_kg_s * delta, _trou_chaudiere(), Vector2(0.0, 1.0))
	elif m.cylindre_eclate:
		_sortir("cylindre", m.debit_trou_kg_s * delta, Vector2(_trou_cylindre_x(), -0.5 * m.diametre_m), Vector2(0.0, -1.0))
	for b in _bouffees:
		b.age += delta
		b.position += b.vitesse * delta
		b.vitesse = b.vitesse * exp(-3.0 * delta) + Vector2(0.0, 0.25 * delta)
	_bouffees = _bouffees.filter(func(b: Dictionary) -> bool: return b.age < BOUFFEE_VIE_S)


func _sortir(nom: String, masse_kg: float, ou: Vector2, sens: Vector2) -> void:
	var masse: float = _en_attente.get(nom, 0.0) + maxf(0.0, masse_kg)
	if masse > BOUFFEE_KG and _bouffees.size() < NB_BOUFFEES_MAX:
		# Volume de cette masse de vapeur à l'air libre, à 0,6 kg/m³.
		var rayon := pow(masse / 0.6 * 3.0 / (4.0 * PI), 1.0 / 3.0)
		_bouffees.append({
			"position": ou, "age": 0.0, "rayon": minf(rayon, 0.2),
			"vitesse": sens.normalized().rotated(randf_range(-0.3, 0.3)) * randf_range(0.5, 0.9),
		})
		masse = 0.0
	_en_attente[nom] = masse


# --- Dessin ---

func _draw() -> void:
	_papier()
	_volant()
	_treuil()
	_foyer()
	_chaudiere()
	_tiroir()
	_cylindre()
	_embiellage()
	_cote()
	for b in _bouffees:
		var usure: float = b.age / BOUFFEE_VIE_S
		draw_circle(b.position, b.rayon * (0.4 + 0.8 * usure), Color(TRAIT, 0.3 * (1.0 - usure)))


func _papier() -> void:
	var coin := monde.transform.affine_inverse() * Vector2.ZERO
	var autre := monde.transform.affine_inverse() * get_viewport_rect().size
	var zone := Rect2(coin, autre - coin).abs()
	draw_rect(zone, FOND)
	for i in range(floori(zone.position.x * 20.0), ceili(zone.end.x * 20.0)):
		var x := i / 20.0
		draw_line(Vector2(x, zone.position.y), Vector2(x, zone.end.y), QUADRILLAGE, _px * (2.0 if i % 10 == 0 else 1.0))
	for i in range(floori(zone.position.y * 20.0), ceili(zone.end.y * 20.0)):
		var y := i / 20.0
		draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), QUADRILLAGE, _px * (2.0 if i % 10 == 0 else 1.0))
	_ligne(Vector2(0.45, MondeBleu.SOL_Y_M), Vector2(1.14, MondeBleu.SOL_Y_M))
	for i in 23:
		var x := 0.46 + 0.03 * i
		_ligne(Vector2(x, MondeBleu.SOL_Y_M), Vector2(x - 0.015, MondeBleu.SOL_Y_M - 0.02), 1.0, FIN)


func _volant() -> void:
	var m := monde.machine
	var r := m.rayon_volant_m
	_cercle(Vector2.ZERO, r, _gras(Prise.JANTE))
	_cercle(Vector2.ZERO, r - 0.025, _gras(Prise.VOLANT))
	for i in 6:
		var angle := m.angle_rad + i * TAU / 6.0
		var travers := MondeBleu.sur_roue(angle + PI / 2.0, 0.006)
		var debut := MondeBleu.sur_roue(angle, 0.03)
		var fin := MondeBleu.sur_roue(angle, r - 0.025)
		_ligne(debut + travers, fin + travers, 1.0, FIN)
		_ligne(debut - travers, fin - travers, 1.0, FIN)
	# Un repère sur la jante : on voit le sens de rotation.
	draw_circle(MondeBleu.sur_roue(m.angle_rad, r - 0.0125), 0.008, TRAIT)


func _treuil() -> void:
	var m := monde.machine
	var axe := MondeBleu.TREUIL
	var pignon := 0.0155
	var roue := pignon * Machine.REDUCTION
	# La courroie : les deux tangentes communes au pignon et à la roue.
	var ligne := axe.normalized()
	var ouverture := acos((pignon - roue) / axe.length())
	for cote: float in [-1.0, 1.0]:
		var n := ligne.rotated(cote * ouverture)
		_ligne(n * pignon, axe + n * roue, 1.0, FIN)
	_cercle(axe, roue, 1.5)
	_cercle(axe, Machine.TAMBOUR_M, 2.0)
	var angle := m.angle_rad / Machine.REDUCTION
	for i in 4:
		var bras := MondeBleu.sur_roue(angle + i * TAU / 4.0, 1.0)
		_ligne(axe + bras * Machine.TAMBOUR_M, axe + bras * roue, 1.0, FIN)
	var p := monde.poids()
	var attache := Vector2(p.get_center().x, p.end.y)
	_ligne(Vector2(attache.x, axe.y), attache, 1.5)
	_boite(p, _gras(Prise.POIDS), 0.12)
	_hachures(p)


func _foyer() -> void:
	var m := monde.machine
	var f := monde.foyer()
	_boite(f, _gras(Prise.FEU))
	var grille := f.position.y + 0.03
	_ligne(Vector2(f.position.x, grille), Vector2(f.end.x, grille), 1.0, FIN)
	# La hauteur des flammes suit la puissance reçue par le fond de la chaudière.
	var part := m.chaudiere.puissance_w / (3000.0 * Machine.FEU_MAX)
	for i in 7:
		var x := f.position.x + (i + 0.5) * f.size.x / 7.0
		draw_arc(Vector2(x, grille), 0.012, 0.0, PI, 8, FIN, _px)
		var haut := (f.size.y - 0.035) * clampf(sqrt(maxf(0.0, part)) * randf_range(0.8, 1.0), 0.0, 1.0)
		if haut > 0.004:
			_trait(PackedVector2Array([Vector2(x - 0.014, grille), Vector2(x - 0.008, grille + 0.5 * haut),
					Vector2(x, grille + haut), Vector2(x + 0.008, grille + 0.5 * haut), Vector2(x + 0.014, grille)]), 1.5)


func _chaudiere() -> void:
	var m := monde.machine
	var r := Machine.CHAUDIERE_RAYON_M
	var f := monde.foyer()
	var corps := Rect2(f.position.x, f.end.y, f.size.x, 2.0 * r)
	# Le niveau d'eau d'un cylindre couché : on cherche la hauteur qui donne le bon volume.
	var part := clampf(m.chaudiere.eau_kg / 1000.0 / Machine.CHAUDIERE_VOLUME_M3, 0.0, 1.0)
	var bas := 0.0
	var haut := 2.0 * r
	for i in 20:
		var h := 0.5 * (bas + haut)
		var demi := acos(1.0 - h / r)
		if (demi - sin(demi) * cos(demi)) / PI < part:
			bas = h
		else:
			haut = h
	draw_rect(corps, _gaz(m.surpression_chaudiere_pa()))
	draw_rect(Rect2(corps.position, Vector2(corps.size.x, bas)), Color(0.35, 0.65, 1.0, 0.35))
	_ligne(corps.position + Vector2(0.0, bas), corps.position + Vector2(corps.size.x, bas), 1.0)
	var trou := _trou_chaudiere()
	var contour := PackedVector2Array([Vector2(trou.x + 0.05, corps.end.y), corps.end, Vector2(corps.end.x, corps.position.y),
			corps.position, Vector2(corps.position.x, corps.end.y), Vector2(trou.x - 0.05, corps.end.y)])
	if m.chaudiere_eclatee:
		contour.insert(0, Vector2(trou.x + 0.03, corps.end.y + 0.05))
		contour.append(Vector2(trou.x - 0.035, corps.end.y + 0.04))
	else:
		contour.append(contour[0])
	_trait(contour, 3.0)

	# Le tuyau, du haut de la chaudière à la boîte du tiroir.
	var x := monde.lumiere_x_m() + MondeBleu.ENTREE_M
	var tuyau := 0.0075
	var y_haut := MondeBleu.CHAUDIERE_Y_M + 0.6 * r
	var arrivee := monde.boite_y_m() + MondeBleu.BOITE_DEMI_M
	_trait(PackedVector2Array([Vector2(corps.end.x, y_haut + tuyau), Vector2(x + tuyau, y_haut + tuyau), Vector2(x + tuyau, arrivee)]), 1.5)
	_trait(PackedVector2Array([Vector2(corps.end.x, y_haut - tuyau), Vector2(x - tuyau, y_haut - tuyau), Vector2(x - tuyau, arrivee)]), 1.5)
	# Le joint s'entrouvre avec la pression.
	var jeu := minf(0.01, 0.003 + m.fuite_joint_m2() * 400.0)
	for cote: float in [-1.0, 1.0]:
		var y := MondeBleu.CHAUDIERE_Y_M + 0.03 + cote * jeu
		_ligne(Vector2(x - 0.018, y), Vector2(x + 0.018, y), 2.5)

	# Manomètre : l'aiguille est la pression, le trait épais ce que tient la paroi.
	var centre := Vector2(corps.position.x + 0.06, corps.end.y + 0.025 + JAUGE_RAYON_M)
	_ligne(Vector2(centre.x, corps.end.y), centre - Vector2(0.0, JAUGE_RAYON_M), 2.0)
	_cercle(centre, JAUGE_RAYON_M, 2.0)
	for i in 7:
		var bras := _jauge(i * JAUGE_MAX_PA / 6.0)
		_ligne(centre + bras * 0.85, centre + bras, 1.0, FIN)
	var limite := _jauge(m.tenue_chaudiere_pa())
	_ligne(centre + limite * 0.65, centre + limite, 4.0)
	_ligne(centre, centre + _jauge(m.surpression_chaudiere_pa()) * 0.8, 2.0)


func _jauge(pression_pa: float) -> Vector2:
	var part := clampf(pression_pa / JAUGE_MAX_PA, 0.0, 1.0)
	return Vector2.from_angle(lerpf(1.25 * PI, -0.25 * PI, part)) * JAUGE_RAYON_M


func _tiroir() -> void:
	var m := monde.machine
	var x := monde.lumiere_x_m()
	var y := monde.boite_y_m()
	var b := MondeBleu.BOITE_DEMI_M
	var demi := 0.5 * MondeBleu.LUMIERE_M
	var plein := demi + Machine.RECOUVREMENT_M
	var tiroir := x - m.tiroir_m()
	# À droite du plein, la vapeur de la chaudière. À gauche, l'échappement.
	draw_rect(Rect2(tiroir, y - b, x + 0.075 - tiroir, 2.0 * b), _gaz(m.surpression_chaudiere_pa()))
	var sortie := x + MondeBleu.SORTIE_M
	_trait(PackedVector2Array([Vector2(x + demi, y - b), Vector2(x + 0.075, y - b), Vector2(x + 0.075, y + b), Vector2(x - 0.18, y + b),
			Vector2(x - 0.18, y - b), Vector2(sortie - 0.01, y - b), Vector2(sortie - 0.01, y - b - 0.04)]), 2.0)
	_trait(PackedVector2Array([Vector2(x - demi, y - b), Vector2(sortie + 0.01, y - b), Vector2(sortie + 0.01, y - b - 0.04)]), 2.0)
	# Le passage vers le cylindre débouche dans le volume mort.
	var fond := monde.fond_x_m()
	var ouvert := minf(MondeBleu.LUMIERE_M, Machine.VOLUME_MORT * m.course_m)
	var haut_cylindre := 0.5 * m.diametre_m
	draw_colored_polygon(PackedVector2Array([Vector2(x - demi, y - b), Vector2(x + demi, y - b), Vector2(fond + ouvert, haut_cylindre),
			Vector2(fond, haut_cylindre)]), _gaz(m.surpression_cylindre_pa()))
	_ligne(Vector2(x - demi, y - b), Vector2(fond, haut_cylindre), 2.0)
	_ligne(Vector2(x + demi, y - b), Vector2(fond + ouvert, haut_cylindre), 2.0)
	for centre: float in [tiroir, tiroir - 0.13]:
		var bloc := Rect2(centre - plein, y - b, 2.0 * plein, 2.0 * b)
		draw_rect(bloc, FOND)
		_boite(bloc, 1.5, 0.2)
		_hachures(bloc)
	# La simulation suppose une bielle de tiroir très longue : ici sa longueur varie d'un rien.
	var guide := Vector2(tiroir + 0.3, y)
	_ligne(Vector2(tiroir - 0.13 + plein, y), Vector2(tiroir - plein, y), 2.0)
	_ligne(Vector2(tiroir + plein, y), guide, 2.0)
	_ligne(guide, MondeBleu.sur_roue(m.angle_rad - m.calage_rad, Machine.EXCENTRIQUE_M), 2.0)
	_cercle(guide, 0.006, 1.5)


func _trou_chaudiere() -> Vector2:
	return Vector2(monde.foyer().get_center().x + 0.04, MondeBleu.CHAUDIERE_Y_M + Machine.CHAUDIERE_RAYON_M)


func _trou_cylindre_x() -> float:
	return monde.fond_x_m() + 0.35 * monde.machine.course_m


func _cylindre() -> void:
	var m := monde.machine
	var fond := monde.fond_x_m()
	var bout := monde.bout_x_m()
	var demi := 0.5 * m.diametre_m
	var e := MondeBleu.PAROI_M
	var piston := monde.piston_x_m()
	draw_rect(Rect2(fond, -demi, piston - fond, 2.0 * demi), _gaz(m.surpression_cylindre_pa()))
	var ouvert := minf(MondeBleu.LUMIERE_M, Machine.VOLUME_MORT * m.course_m)
	var gras := _gras(Prise.DIAMETRE)
	_paroi(Rect2(fond + ouvert, demi, bout - fond - ouvert, e), gras)
	if m.cylindre_eclate:
		var trou := _trou_cylindre_x()
		var large := 0.15 * m.course_m
		_paroi(Rect2(fond, -demi - e, trou - large - fond, e), gras)
		_paroi(Rect2(trou + large, -demi - e, bout - trou - large, e), gras)
		_ligne(Vector2(trou - large, -demi - e), Vector2(trou - 0.6 * large, -demi - 0.035), 2.5)
		_ligne(Vector2(trou + large, -demi - e), Vector2(trou + 0.5 * large, -demi - 0.03), 2.5)
	else:
		_paroi(Rect2(fond, -demi - e, bout - fond, e), gras)
	_paroi(Rect2(fond - e, -demi - e, e, 2.0 * (demi + e)), _gras(Prise.FOND))
	for y: float in [demi, -demi - e]:
		_paroi(Rect2(bout, y - 0.004, 0.006, e + 0.008), _gras(Prise.BOUT))
	var bloc := Rect2(piston, -demi, MondeBleu.PISTON_M, 2.0 * demi)
	draw_rect(bloc, FOND)
	_boite(bloc, 2.0, 0.2)
	_hachures(bloc)


func _embiellage() -> void:
	var m := monde.machine
	var crosse := Vector2(monde.crosse_x_m(), 0.0)
	var maneton := monde.maneton()
	var tige := monde.piston_x_m() + MondeBleu.PISTON_M
	for y: float in [-0.005, 0.005]:
		_ligne(Vector2(tige, y), Vector2(crosse.x, y), 1.5)
	# Le guide de la crosse
	for y: float in [-0.022, 0.022]:
		_ligne(Vector2(-Machine.BIELLE_M - 0.5 * m.course_m - 0.015, y), Vector2(-Machine.BIELLE_M + 0.5 * m.course_m + 0.015, y), 1.0, FIN)
	_boite(Rect2(crosse.x - 0.015, -0.018, 0.03, 0.036), 2.0, 0.2)

	# Le disque de calage : il porte l'excentrique et son repère.
	_cercle(Vector2.ZERO, MondeBleu.DISQUE_CALAGE_M, _gras(Prise.CALAGE))
	var angle := m.angle_rad - m.calage_rad
	_ligne(Vector2.ZERO, MondeBleu.sur_roue(angle, MondeBleu.DISQUE_CALAGE_M), 2.0)
	draw_circle(MondeBleu.sur_roue(angle, MondeBleu.DISQUE_CALAGE_M), 0.008, TRAIT)
	_cercle(MondeBleu.sur_roue(angle, Machine.EXCENTRIQUE_M), 0.007, 1.5)

	_barre(Vector2.ZERO, maneton, 0.012)
	_barre(crosse, maneton, 0.009)
	_cercle(Vector2.ZERO, 0.0155, 2.5)
	_cercle(maneton, 0.009, 2.5)
	_cercle(crosse, 0.007, 2.0)


## Ligne de cote, comme sur un plan, quand on survole ou tire une pièce. Sans chiffre.
func _cote() -> void:
	var m := monde.machine
	match monde.survol:
		Prise.DIAMETRE:
			var x := monde.bout_x_m() + 0.03
			_fleches(Vector2(x, -0.5 * m.diametre_m), Vector2(x, 0.5 * m.diametre_m))
		Prise.FOND, Prise.BOUT:
			var y := -0.5 * m.diametre_m - 0.05
			var debut := monde.fond_x_m() + Machine.VOLUME_MORT * m.course_m
			_fleches(Vector2(debut, y), Vector2(debut + m.course_m, y))
		Prise.JANTE:
			_fleches(Vector2.ZERO, Vector2(0.0, -m.rayon_volant_m))
		Prise.POIDS:
			var p := monde.poids()
			_fleches(Vector2(p.position.x, p.end.y + 0.03), Vector2(p.end.x, p.end.y + 0.03))


# --- Outils de dessin ---

func _gras(piece: Prise) -> float:
	return 4.5 if monde.survol == piece else 2.0


func _gaz(surpression_pa: float) -> Color:
	return Color(TRAIT, 0.75 * sqrt(clampf(surpression_pa / PRESSION_PLEINE_PA, 0.0, 1.0)))


func _ligne(a: Vector2, b: Vector2, largeur := 2.0, couleur := TRAIT) -> void:
	draw_line(a, b, couleur, largeur * _px)


func _trait(points: PackedVector2Array, largeur := 2.0) -> void:
	draw_polyline(points, TRAIT, largeur * _px)


func _cercle(centre: Vector2, rayon: float, largeur := 2.0) -> void:
	draw_arc(centre, rayon, 0.0, TAU, 24 + int(rayon * 200.0), TRAIT, largeur * _px)


func _boite(r: Rect2, largeur := 2.0, plein := 0.0) -> void:
	if plein > 0.0:
		draw_rect(r, Color(TRAIT, plein))
	draw_rect(r, TRAIT, false, largeur * _px)


func _paroi(r: Rect2, largeur: float) -> void:
	_boite(r, largeur, 0.35)


func _barre(a: Vector2, b: Vector2, demi: float) -> void:
	var n := (b - a).normalized().orthogonal() * demi
	var coins := PackedVector2Array([a + n, b + n, b - n, a - n, a + n])
	draw_colored_polygon(coins.slice(0, 4), Color(FOND, 0.8))
	_trait(coins, 2.0)


## Hachures à 45 degrés : la matière coupée.
func _hachures(r: Rect2) -> void:
	var pas := 0.012
	var d := pas
	while d < r.size.x + r.size.y:
		var a := Vector2(maxf(0.0, d - r.size.y), minf(d, r.size.y))
		var b := Vector2(minf(d, r.size.x), maxf(0.0, d - r.size.x))
		_ligne(r.position + a, r.position + b, 1.0, Color(TRAIT, 0.35))
		d += pas


func _fleches(a: Vector2, b: Vector2) -> void:
	_ligne(a, b, 1.0)
	var u := (b - a).normalized() * 0.014
	for cote: float in [-0.4, 0.4]:
		_ligne(a, a + u.rotated(cote), 1.0)
		_ligne(b, b - u.rotated(cote), 1.0)
