extends RefCounted
## Feu : plus le récipient est chaud, moins la flamme lui donne de chaleur.
## Simplification : puissance proportionnelle à l'écart entre la flamme et le contenu.

const PUISSANCE_A_FROID_W := 3000.0
const T_FLAMME_K := 1473.15
const T_FROID_K := 293.15


static func puissance_w(temperature_k: float) -> float:
	return maxf(0.0, PUISSANCE_A_FROID_W * (T_FLAMME_K - temperature_k) / (T_FLAMME_K - T_FROID_K))
