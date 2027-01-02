extends RefCounted
## Le plateau et son treuil, comparés à la main. Calculs dans taches/16-plateau.md.

const Plateau := preload("res://sim/plateau.gd")
const Roulage := preload("res://sim/roulage.gd")
const Plan := preload("res://sim/plan.gd")
const Pieces := preload("res://sim/pieces.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Diagnostic := preload("res://sim/diagnostic.gd")
const Exemples := preload("res://sim/exemples.gd")


func _proche(nom: String, vu: float, attendu: float, tolerance: float) -> bool:
	var ok := absf(vu - attendu) <= tolerance
	print("%s %s : %.5f, attendu %.5f" % ["ok    " if ok else "ECART ", nom, vu, attendu])
	return ok


func _dire(nom: String, ok: bool, valeur: Variant) -> bool:
	print("%s %s : %s" % ["ok    " if ok else "ECART ", nom, valeur])
	return ok


## 12 kg de bois au mètre carré. Fond 2,08 m², ridelles 1,575 m², rampe 1,69 m² : 64,14 kg.
func test_poids_et_pente() -> bool:
	var ok := _proche("Un plateau de 1,6 m (kg)", Plateau.masse_kg(1.6), 64.14, 1e-3)
	ok = _proche("Rampe baissée, à 45 cm du sol (rad)", Plateau.rampe_rad(0.45, 1.0), -0.369917, 1e-5) and ok
	return _proche("Rampe levée (rad)", Plateau.rampe_rad(0.45, 0.0), 1.45, 1e-9) and ok


func _type(plan: Plan, type: String) -> Array:
	return plan.pieces.keys().filter(func(id: String) -> bool: return plan.pieces[id].type == type)


## L'embrayage du tambour est à part : partir ne doit pas enrouler la corde.
func test_levage() -> bool:
	var plan := Exemples.chariot_a_plateau()
	var levage := Mecanisme.new(plan).levage()
	var embrayages := _type(plan, "embrayage")
	var ok := _dire("Un embrayage sur quatre est celui du treuil", embrayages.size() == 4 and levage.size() == 1 and plan.pieces[levage[0]].y > 0.4, levage)
	ok = _dire("Un treuil à vapeur sans roues a le sien aussi", Mecanisme.new(Exemples.treuil_a_vapeur()).levage().size() == 1, "") and ok
	# Un tambour sur l'axe des roues : tout avance ensemble.
	var direct := Exemples.chariot_a_vapeur()
	var roue: Dictionary = direct.pieces[_type(direct, "roue")[0]]
	direct.poser("treuil", roue.x, roue.y, {})
	return _dire("Un tambour sur l'axe des roues n'a rien à part", Mecanisme.new(direct).levage().is_empty(), "") and ok


func test_conseils() -> bool:
	var plan := Plan.new()
	var p := plan.poser("plateau", 0.4, 0.0)
	var codes := func() -> Array: return Diagnostic.lire(plan, Mecanisme.new(plan)).filter(func(c: Dictionary) -> bool: return c.id == p).map(func(c: Dictionary) -> String: return c.code)
	var ok := _dire("Sans roues", codes.call() == ["plateau_sans_roues"], codes.call())
	plan.poser("roue", -0.5, -0.1)
	plan.poser("roue", 0.5, -0.1)
	ok = _dire("Bien posé, rien à redire", codes.call().is_empty(), codes.call()) and ok
	plan.deplacer(p, 0.4, -0.35)
	ok = _dire("Trop bas", codes.call() == ["plateau_bas"], codes.call()) and ok
	var modele := Exemples.chariot_a_plateau()
	var graves := Diagnostic.lire(modele, Mecanisme.new(modele)).filter(func(c: Dictionary) -> bool: return c.grave and c.code != "embrayage_ouvert")
	return _dire("Le modèle n'a rien qui manque", graves.is_empty(), graves) and ok
