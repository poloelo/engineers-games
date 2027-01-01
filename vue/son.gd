extends "res://vue/haut_parleur.gd"
## Son de la casserole et de son couvercle.

const Casserole := preload("res://monde/casserole.gd")

const RESONANCE_LIBRE_S := 0.25
const RESONANCE_POSE_S := 0.08  # le bord de la casserole étouffe
const MASSE_COUVERCLE_KG := 0.5

# À ébullition le couvercle cogne 18 fois par seconde. Simplification de l'écoute, pas de la physique :
# un choc en masque d'autres, sauf plus forts, et de moins en moins avec le temps.
const MASQUE := 3.0  # juste après un choc, il en faut un tant de fois plus rapide pour l'entendre
const OUBLI_S := 0.35

@export var casserole: Casserole

var _masque_m_s := 0.0


func _ready() -> void:
	super()
	casserole.couvercle.choc.connect(_entendre)


func _entendre(vitesse_m_s: float) -> void:
	if vitesse_m_s > _masque_m_s:
		_masque_m_s = MASQUE * vitesse_m_s
		synthese.frapper(vitesse_m_s)


func lire() -> void:
	global_position = casserole.global_position
	_masque_m_s *= exp(-get_process_delta_time() / OUBLI_S)
	var r := casserole.recipient
	synthese.debit_kg_s = casserole.debit_gaz_kg_s
	synthese.surpression_pa = r.pression_pa() - r.PRESSION_ATM_PA
	synthese.puissance_bulles_w = r.puissance_bulles_w
	synthese.sous_ebullition_k = maxf(0.0, r.temperature_ebullition_k(r.pression_pa()) - r.temperature_k)
	synthese.eau_qui_tombe_kg_s = casserole.jet.debit_kg_s
	synthese.amortissement_s = RESONANCE_LIBRE_S
	if casserole.couvercle_pose:
		# Une pierre posée dessus étouffe encore plus.
		synthese.amortissement_s = RESONANCE_POSE_S * sqrt(MASSE_COUVERCLE_KG / casserole.sim_couvercle.masse_kg)
