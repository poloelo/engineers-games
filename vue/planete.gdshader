shader_type spatial;
// Sol de la planète. UV : altitude en mètres, part de glace. COLOR : parts de forêt, de désert rouge,
// de ciel et de feu. UV2.x : lave.

#include "res://vue/peinture.gdshaderinc"

uniform sampler2D chemin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 chemin_coin;
uniform float chemin_cote_m = 1.0;

varying vec3 v_normale; // est, nord, haut

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 haut = normalize(monde - monde_centre);
	v_plan = plan_de(monde, UV.x);
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 est = normalize(monde_est - haut * dot(monde_est, haut));
	v_normale = vec3(dot(n, est), dot(n, cross(haut, est)), dot(n, haut));
}

void fragment() {
	float altitude_m = UV.x;
	float glace = UV.y;
	vec4 m = COLOR;
	float loin = length(VERTEX);
	vec3 n = normalize(v_normale);
	vec3 plat = teinte_sol(m, glace, altitude_m, v_plan);

	// La matière du dessus : celle du milieu qui domine.
	int dessus = HERBE;
	float part = 1.0 - m.r - m.g - m.b - m.a - glace;
	if (m.r > part) { dessus = TERRE_FORET; part = m.r; }
	if (m.g > part) { dessus = SABLE_ROUGE; part = m.g; }
	if (m.b > part) { dessus = HERBE; part = m.b; }
	if (m.a > part) { dessus = CENDRE; part = m.a; }
	if (glace > part || altitude_m > 740.0) { dessus = NEIGE; }
	if (altitude_m < 5.0) { dessus = SABLE; }
	vec3 pinceau = mix(touche(dessus, v_plan / 4.0), touche(dessus, v_plan / 31.0), smoothstep(12.0, 90.0, loin));
	plat *= mix(vec3(1.0), pinceau, 0.75);

	// La paroi : roche du milieu, vue de côté.
	vec2 cote = abs(n.x) > abs(n.y) ? vec2(v_plan.y, altitude_m) : vec2(v_plan.x, altitude_m);
	int roche = ROCHE_CLAIRE;
	vec3 teinte = mix(ecran(0.74, 0.69, 0.58), ecran(0.45, 0.52, 0.45), m.r);
	teinte = mix(teinte, ecran(0.86, 0.81, 0.77), m.b);
	if (m.g > 0.5) {
		roche = ROCHE_ROUGE;
	}
	// Les bancs du grès : des couches de couleur, à peine ondulées.
	float couche = altitude_m / 8.0 + 1.6 * textureLod(bruit, v_plan / 300.0, 0.0).r;
	float banc = textureLod(bruit, vec2(0.13, couche / 41.0), 0.0).r + 0.35 * sin(couche * 2.4);
	vec3 gres = mix(ecran(0.70, 0.36, 0.26), ecran(0.86, 0.53, 0.37), smoothstep(0.25, 0.7, banc));
	gres = mix(gres, ecran(0.91, 0.69, 0.53), 0.7 * smoothstep(0.76, 0.84, banc));
	gres = mix(gres, ecran(0.80, 0.47, 0.34), smoothstep(300.0, 1800.0, loin));
	teinte = mix(teinte, gres, m.g);
	if (m.a > 0.5) {
		roche = BASALTE;
	}
	teinte = mix(teinte, ecran(0.21, 0.20, 0.24), m.a);
	if (glace > 0.5) {
		roche = GLACE;
	}
	teinte = mix(teinte, mix(ecran(0.30, 0.62, 0.80), ecran(0.66, 0.86, 0.95), smoothstep(-0.2, 0.8, n.z)), glace);
	teinte *= mix(vec3(1.0), mix(touche(roche, cote / 6.0), touche(roche, cote / 47.0), smoothstep(25.0, 200.0, loin)), 0.9);

	float raide = smoothstep(0.80, 0.70, n.z + 0.12 * (textureLod(bruit, v_plan / 13.0, 0.0).r - 0.5));
	vec3 couleur = mix(plat, teinte, raide);

	vec2 uv = (v_plan - chemin_coin) / chemin_cote_m;
	if (altitude_m > 2.5 && all(equal(uv, clamp(uv, 0.0, 1.0)))) {
		float trace = texture(chemin, uv).r + 0.5 * (textureLod(bruit, v_plan / 9.0, 0.0).r - 0.5);
		vec3 terre = mix(ecran(0.86, 0.76, 0.56), ecran(0.95, 0.72, 0.52), m.g);
		terre = mix(terre, ecran(0.55, 0.49, 0.47), m.a);
		couleur = mix(couleur, terre * mix(vec3(1.0), pinceau, 0.4), 0.9 * smoothstep(0.35, 0.6, trace));
	}

	EMISSION = vec3(0.0);
	if (UV2.x > 0.01) {
		// Une croûte noire qui dérive, et la roche fondue dessous. La couleur d'un corps à environ 1300 K.
		vec2 p = v_plan / 19.0 + vec2(0.04, 0.02) * TIME;
		float croute = texture(bruit, p).r * 0.6 + texture(bruit, p * 3.1 - 0.03 * TIME).r * 0.4;
		float chaud = smoothstep(0.58, 0.40, croute) * smoothstep(0.2, 0.7, UV2.x);
		couleur = mix(couleur, ecran(0.13, 0.08, 0.09), smoothstep(0.0, 0.3, UV2.x));
		EMISSION = mix(vec3(0.55, 0.035, 0.004), vec3(1.6, 0.42, 0.05), chaud) * smoothstep(0.25, 0.6, UV2.x) * (0.25 + chaud);
	}
	EMISSION += couleur * RENVOI_ROUGE * m.g;
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += coup_de_pinceau(dot(NORMAL, LIGHT), v_plan) * ATTENUATION * LIGHT_COLOR / PI
			* (LIGHT_IS_DIRECTIONAL ? soleil_au_sol(v_plan) : 1.0);
}
