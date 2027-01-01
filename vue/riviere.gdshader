shader_type spatial;
render_mode cull_disabled;
// Une rivière. UV : écart au milieu et chemin parcouru, en mètres. UV2 : vitesse en m/s, pente.
// Simplifié : les filets d'eau avancent à la vitesse moyenne, sans remous autour des pierres.

#include "res://vue/peinture.gdshaderinc"

void vertex() {
	v_plan = plan_de((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.0);
}

void fragment() {
	// Deux couches qui avancent et se relaient : le dessin ne s'étire pas quand la vitesse change.
	float file = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = fract(TIME / 4.0 + 0.5 * float(i));
		vec2 p = vec2(UV.x / 9.0, (UV.y - UV2.x * (t - 0.5) * 4.0) / 46.0) + 0.37 * float(i);
		file += texture(bruit, p).r * (1.0 - abs(2.0 * t - 1.0));
	}
	vec3 couleur = mix(ecran(0.30, 0.68, 0.76), ecran(0.58, 0.88, 0.86), smoothstep(0.38, 0.66, file));
	// L'eau blanchit quand elle dévale.
	float blanc = smoothstep(0.05, 0.45, UV2.y) * 0.9 + 0.12;
	couleur = mix(couleur, vec3(0.90, 0.96, 0.97), blanc * smoothstep(0.62 - 0.35 * blanc, 0.72 - 0.2 * blanc, file));
	ALBEDO = couleur;
	EMISSION = 0.12 * couleur;  // le ciel s'y reflète, même à l'ombre
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
