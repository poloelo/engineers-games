shader_type spatial;
// La mer en bandes, du bleu profond au turquoise, et son écume. UV : altitude du fond, part de marais.
// Décor : pas de houle simulée.

#include "res://vue/peinture.gdshaderinc"

uniform int liquide = 0; // 0 : eau, 1 : lave, 2 : acide

void vertex() {
	v_plan = plan_de((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, 0.0);
}

void fragment() {
	float ride = textureLod(bruit, v_plan / 37.0 + vec2(0.010, 0.006) * TIME, 0.0).r - 0.5;
	float fond_m = -UV.x * (1.0 + 0.5 * ride);
	vec3 couleur = mix(ecran(0.42, 0.85, 0.80), ecran(0.24, 0.64, 0.73), smoothstep(1.8, 4.5, fond_m));
	couleur = mix(couleur, ecran(0.15, 0.46, 0.63), smoothstep(8.0, 20.0, fond_m));
	couleur = mix(couleur, ecran(0.05, 0.34, 0.62), smoothstep(45.0, 110.0, fond_m));
	// Dans le marais, l'eau dort et la tourbe la teinte.
	couleur = mix(couleur, mix(ecran(0.33, 0.42, 0.27), ecran(0.15, 0.27, 0.24), smoothstep(0.2, 1.3, fond_m)), UV.y);
	float loin = length(VERTEX);
	// Des vagues larges et calmes, qui se perdent au loin.
	float vague = texture(bruit, v_plan / vec2(61.0, 23.0) + vec2(0.02, 0.012) * TIME).r;
	couleur *= 1.0 + 0.30 * (smoothstep(0.52, 0.60, vague) - 0.3) * exp(-loin / 900.0);
	// Une ligne d'écume au bord, et une deuxième qui avance et recule.
	float bord = -UV.x + 0.5 * ride + 0.18 * sin(0.7 * TIME + 5.0 * ride);
	float ecume = smoothstep(0.42, 0.28, bord) + 0.6 * smoothstep(0.13, 0.05, abs(bord - 1.15 - 0.25 * sin(0.5 * TIME)));
	couleur = mix(couleur, vec3(0.92, 0.97, 0.97), clamp(ecume, 0.0, 1.0) * (1.0 - UV.y) * smoothstep(2500.0, 800.0, loin));
	if (liquide == 1) {
		// La même croûte que les coulées : voir vue/planete.gdshader.
		vec2 p = v_plan / 46.0 + vec2(0.012, 0.007) * TIME;
		float croute = texture(bruit, p).r * 0.55 + texture(bruit, p * 2.7 - 0.01 * TIME).r * 0.3 + texture(bruit, p * 0.19).r * 0.15;
		float chaud = smoothstep(0.56, 0.38, croute);
		chaud = max(chaud, smoothstep(3.0, 0.5, -UV.x));
		couleur = ecran(0.15, 0.09, 0.09);
		EMISSION = mix(vec3(0.32, 0.022, 0.004), vec3(1.6, 0.42, 0.05), mix(chaud, 0.42, smoothstep(600.0, 6000.0, loin)));
	} else if (liquide == 2) {
		vec3 acide = mix(ecran(0.70, 0.78, 0.26), ecran(0.38, 0.52, 0.14), smoothstep(0.3, 6.0, fond_m));
		couleur = acide * (1.0 + 0.5 * (smoothstep(0.52, 0.60, vague) - 0.3) * exp(-loin / 900.0));
		couleur = mix(couleur, ecran(0.82, 0.86, 0.46), 0.7 * clamp(ecume, 0.0, 1.0) * smoothstep(1200.0, 300.0, loin));
		EMISSION = couleur * 0.05;
	}
	ALBEDO = couleur;
	ROUGHNESS = 0.45;
	SPECULAR = 0.25;
}
