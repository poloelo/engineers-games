extends "res://vue/haut_parleur.gd"
## Son de la casserole et de son couvercle.

const Casserole := preload("res://monde/casserole.gd")

const RESONANCE_LIBRE_S := 0.25
const RESONANCE_POSE_S := 0.08  # le bord de la casserole étouffe
const MASSE_COUVERCLE_KG := 0.5

@export var casserole: Casserole


func _ready() -> void:
	super()
	casserole.couvercle.choc.connect(synthese.frapper)


func lire() -> void:
	global_position = casserole.global_position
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
