extends Node3D
## Le corps du personnage, selon son aspect. Le modèle contient toutes les formes : on montre celles qu'on a choisies.

const Aspect := preload("res://monde/aspect.gd")
const CORPS := preload("res://monde/modeles/personnage.glb")
const BRAS := preload("res://monde/modeles/personnage_bras.glb")
const MATIERE := preload("res://vue/personnage.gdshader")

## Couleur de ce qu'on ne choisit pas, selon le début du nom du mesh.
const FIXES := {"yeux": Color.WHITE, "chemise": Color("d3c6ab"), "cuir": Color("50362a"), "sac": Color("6d6248"), "metal": Color("b7a471"),
		"lunettes_cuir": Color("42302a"), "lunettes_verre": Color("3f6f74"), "chapeau_casquette": Color("5a5148"), "chapeau_large": Color("7d5f3f"), "chapeau_bonnet": Color("7f4436")}
const BRILLE := {"yeux": 0.7, "metal": 0.6, "lunettes_verre": 1.0, "cuir": 0.08}
## Sous un couvre-chef, ces coiffures traverseraient le tissu : on ne garde que ce qui dépasse.
const SOUS_CHAPEAU := {"cheveux_court": "cheveux_ras", "cheveux_boucles": "cheveux_ras", "cheveux_attache": "cheveux_ras", "cheveux_long": "cheveux_long"}

var _modele: Node3D


func _init() -> void:
	_modele = CORPS.instantiate()
	add_child(_modele)


func habiller(aspect: Dictionary) -> void:
	var tete: String = Aspect.FORMES.tete[aspect.tete]
	var coiffure: String = Aspect.FORMES.cheveux[aspect.cheveux]
	if tete.begins_with("chapeau"):
		coiffure = SOUS_CHAPEAU.get(coiffure, coiffure)
	var choisis := [tete, coiffure, Aspect.FORMES.barbe[aspect.barbe], "lunettes_verre" if tete == "lunettes_cuir" else ""]
	for n: MeshInstance3D in _modele.find_children("*", "MeshInstance3D", true, false):
		var nom := String(n.name)
		var au_choix := nom in ["lunettes_verre"]
		for liste: Array in Aspect.FORMES.values():
			au_choix = au_choix or nom in liste
		n.visible = not au_choix or nom in choisis
		_peindre(n, aspect)
	_modele.scale = Vector3(lerpf(0.93, 1.12, aspect.carrure), 1.0, lerpf(0.94, 1.10, aspect.carrure))


## Ses os, pour vue/allure.gd.
func squelette() -> Skeleton3D:
	return _modele.find_children("*", "Skeleton3D", true, false)[0]


## Seulement l'ombre : à la première personne, on ne voit pas son propre corps.
func ombre_seule(oui: bool) -> void:
	for n: MeshInstance3D in _modele.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## L'avant-bras droit, la main à l'origine, pour ce qu'on tient devant soi.
static func bras(aspect: Dictionary) -> Node3D:
	var n: Node3D = BRAS.instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		_peindre(m, aspect)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func _peindre(n: MeshInstance3D, aspect: Dictionary) -> void:
	var nom := String(n.name)
	var famille := nom.get_slice("_", 0)
	var mat := ShaderMaterial.new()
	mat.shader = MATIERE
	var c: Color = FIXES.get(nom, FIXES.get(famille, Color.WHITE))
	match famille:
		"peau": c = Aspect.couleur(aspect, "peau")
		"cheveux", "barbe": c = Aspect.couleur(aspect, "poil")
		"veste": c = Aspect.couleur(aspect, "veste")
		"pantalon": c = Aspect.couleur(aspect, "pantalon")
	mat.set_shader_parameter("teinte", c)
	mat.set_shader_parameter("grain", 0.0 if famille == "yeux" else (0.05 if famille == "peau" else 0.12))
	mat.set_shader_parameter("brille", BRILLE.get(nom, BRILLE.get(famille, 0.0)))
	n.material_override = mat
