extends AudioStreamPlayer
## Le son du monde bleu : souffle de l'échappement et des fuites, eau qui bout ou qui coule, sifflets,
## poids qui touche le sol, marteau sur l'enclume.

const Synthese := preload("res://vue/synthese.gd")
const MondeBleu := preload("res://monde/monde_bleu.gd")
const Chambre := preload("res://sim/chambre.gd")
const Sons := preload("res://vue/sons_forge.gd")
const Machine := preload("res://sim/machine_vapeur.gd")
const Mecanisme := preload("res://sim/mecanisme.gd")
const Plan := preload("res://sim/plan.gd")
const Recepteurs := preload("res://sim/recepteurs.gd")
const Mouvement := preload("res://sim/mouvement.gd")

const A_TRAVERS_LA_TOLE := 0.1  # part des bulles qu'on entend, la chaudière étant fermée

# À 1 bar, un jet fait des dizaines de décibels de plus que la fuite d'une casserole : sans
# cette baisse, réglée à l'oreille, tout sature et on n'entend plus les coups d'échappement.
const NIVEAU_JET := 7.0e-9
const NIVEAU_TIC := 0.02
const GRAVE_HZ := 20.0  # plus bas, on entend des souffles, pas une note
const NIVEAU_ENCLUME := 0.5  # réglé à l'oreille, comme les niveaux de synthese.gd
const GRINCE_PAR_S := 0.002  # une paroi qui s'étire plus lentement ne s'entend pas

@export var monde: MondeBleu

var synthese := Synthese.new()
var _sortie: AudioStreamGeneratorPlayback
var _hauteurs_m := {}  # de chaque poids, à l'image d'avant
var _coups := {}  # de chaque marteau, pareil
var _tics := {}  # de chaque balancier et de chaque cliquet, pareil
var _entieres := {}
var _rupture := AudioStreamPlayer.new()
var _grince := AudioStreamPlayer.new()


func _ready() -> void:
	var generateur := AudioStreamGenerator.new()
	generateur.mix_rate = Synthese.FREQUENCE_HZ
	generateur.buffer_length = 0.08
	synthese.niveau_jet = NIVEAU_JET
	stream = generateur
	add_child(_rupture)
	add_child(_grince)


func _process(delta: float) -> void:
	if playing != monde.visible:
		playing = monde.visible
		_sortie = get_stream_playback() if playing else null
	if not playing:
		return
	var m := monde.mecanisme
	var souffle := m.gaz.souffle()
	synthese.debit_kg_s = souffle[0] * Engine.physics_ticks_per_second
	synthese.surpression_pa = souffle[1]
	synthese.puissance_bulles_w = 0.0
	synthese.sous_ebullition_k = 0.0
	for c: Dictionary in m.chaudieres.values():
		synthese.puissance_bulles_w += c.chambre.puissance_bulles_w * A_TRAVERS_LA_TOLE
		synthese.sous_ebullition_k = maxf(synthese.sous_ebullition_k, Chambre.temperature_ebullition_k(c.chambre.pression_pa()) - c.chambre.temperature_k)
	_ecouter_parois(m, delta)
	synthese.eau_qui_tombe_kg_s = 0.0
	for p: Dictionary in m.pompes.values():
		synthese.eau_qui_tombe_kg_s += p.debit_kg * Engine.physics_ticks_per_second
	for roue: Dictionary in m.roues.values():
		synthese.eau_qui_tombe_kg_s += roue.eau_kg_s
	synthese.sifflets = {} if monde.rythme == 0.0 else lire_sifflets(monde.plan, m)
	for id: String in m.marteaux:
		if m.marteaux[id].coups > _coups.get(id, m.marteaux[id].coups):
			synthese.frapper(NIVEAU_ENCLUME * m.marteaux[id].choc_m_s)
		_coups[id] = m.marteaux[id].coups
	for id: String in m.balanciers:
		if m.balanciers[id].tics > _tics.get(id, m.balanciers[id].tics):
			synthese.frapper(NIVEAU_TIC)
		_tics[id] = m.balanciers[id].tics
	for id: String in m.cliquets:
		if m.cliquets[id].clics > _tics.get(id, m.cliquets[id].clics):
			synthese.frapper(NIVEAU_TIC)
		_tics[id] = m.cliquets[id].clics
	for id: String in m.treuils:
		var hauteur := m.hauteur_poids_m(id)
		if hauteur == 0.0 and _hauteurs_m.get(id, 0.0) > 0.0:
			synthese.frapper(absf(m.axes.vitesse_rad_s[m.treuils[id].axe]) * Machine.TAMBOUR_M)
		_hauteurs_m[id] = hauteur
	_sortie.push_buffer(synthese.generer(_sortie.get_frames_available()))


static func lire_sifflets(plan: Plan, m: Mecanisme) -> Dictionary:
	var chants := {}
	for id: String in m.sifflets:
		if plan.pieces.has(id):
			chants[id] = [Recepteurs.sifflet_hz(plan.pieces[id].longueur_m),
					maxf(0.0, m.gaz.debit_kg[m.sifflets[id].passage]) * Engine.physics_ticks_per_second]
	for id: String in m.sirenes:
		if plan.pieces.has(id):
			var hz := Mouvement.sirene_hz(m.sirenes[id].trous, m.axes.vitesse_rad_s[m.sirenes[id].axe])
			if hz > GRAVE_HZ:
				chants[id] = [hz, maxf(0.0, m.gaz.debit_kg[m.sirenes[id].passage]) * Engine.physics_ticks_per_second]
	return chants


## Une paroi forgée grince quand elle s'étire, et claque quand elle s'ouvre : plus il y a d'énergie, plus c'est fort.
func _ecouter_parois(m: MondeBleu.Mecanisme, delta: float) -> void:
	for id: String in m.chaudieres:
		var paroi: MondeBleu.Mecanisme.Paroi = m.chaudieres[id].get("paroi")
		if paroi == null:
			continue
		if not paroi.eclatee:
			_entieres[id] = true
			# De temps en temps d'abord, puis sans arrêt quand elle va céder.
			if paroi.etirement_par_s > GRINCE_PAR_S and not _grince.playing and randf() < 40.0 * paroi.etirement_par_s * delta:
				_grince.stream = Sons.prendre("grince")
				_grince.volume_db = clampf(-26.0 + 9.0 * log(paroi.etirement_par_s / GRINCE_PAR_S), -26.0, -6.0)
				_grince.pitch_scale = randf_range(0.8, 1.15)
				_grince.play()
		elif _entieres.erase(id):
			_rupture.stream = Sons.prendre("boum")
			_rupture.volume_db = clampf(-8.0 + 4.3 * log(paroi.plus_haute_pa * paroi.volume_m3 / 5000.0), -24.0, 0.0)
			_rupture.play()
