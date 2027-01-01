shader_type spatial;
// Sol de la planète. UV : altitude en mètres, part de glace. COLOR : parts de forêt, de désert rouge,
// de ciel et de feu. CUSTOM0 : champignons, sel, sources, marais. UV2 : lave ou eau de source, corail.

#include "res://vue/peinture.gdshaderinc"

uniform sampler2D chemin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 chemin_coin;
uniform float chemin_cote_m = 1.0;

varying vec3 v_normale; // est, nord, haut
varying vec4 v_m2;
varying vec3 v_haut;

// Le sel sèche en dalles à cinq ou six côtés. Renvoie la distance au bord de la dalle, de 0 à 0,5 environ.
float dalles(vec2 p) {
	vec2 n = floor(p);
	vec2 f = p - n;
	float a = 8.0;
	float b = 8.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 g = vec2(float(i), float(j));
			vec2 q = mod(n + g, 97.0);
			vec2 o = 0.5 + 0.38 * sin(vec2(dot(q, vec2(12.7, 31.1)), dot(q, vec2(26.9, 18.3))) * 7.3);
			float d = length(g + o - f);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return b - a;
}

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 haut = normalize(monde - monde_centre);
	v_plan = plan_de(monde, UV.x);
	v_m2 = CUSTOM0;
	v_haut = haut;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 est = normalize(monde_est - haut * dot(monde_est, haut));
	v_normale = vec3(dot(n, est), dot(n, cross(haut, est)), dot(n, haut));
}

void fragment() {
	float altitude_m = UV.x;
	float glace = UV.y;
	vec4 m = COLOR;
	vec4 m2 = v_m2;
	float corail = UV2.y;
	float loin = length(VERTEX);
	vec3 n = normalize(v_normale);
	vec3 plat = teinte_sol(m, m2, corail, glace, altitude_m, v_plan);

	// La matière du dessus : celle du milieu qui domine.
	int dessus = HERBE;
	float part = 1.0 - m.r - m.g - m.b - m.a - glace - m2.r - m2.g - m2.b - m2.a - corail;
	if (m.r > part) { dessus = TERRE_FORET; part = m.r; }
	if (m.g > part) { dessus = SABLE_ROUGE; part = m.g; }
	if (m.b > part) { dessus = HERBE; part = m.b; }
	if (m.a > part) { dessus = CENDRE; part = m.a; }
	if (m2.r > part) { dessus = TERRE_FORET; part = m2.r; }
	if (m2.g > part) { dessus = NEIGE; part = m2.g; }
	if (m2.b > part) { dessus = SABLE; part = m2.b; }
	if (m2.a > part) { dessus = TERRE_FORET; part = m2.a; }
	if (corail > part) { dessus = SABLE; part = corail; }
	if (glace > part || altitude_m > monde_neige_m) { dessus = NEIGE; }
	if (altitude_m < 5.0 && m2.a < 0.5) { dessus = SABLE; }
	vec3 pinceau = mix(touche(dessus, v_plan / 4.0), touche(dessus, v_plan / 31.0), smoothstep(12.0, 90.0, loin));
	plat *= mix(vec3(1.0), pinceau, 0.75);
	if (m2.g > 0.3 && loin < 500.0) {
		float bord = dalles(v_plan / 3.4) ;
		plat *= 1.0 - 0.34 * smoothstep(0.10, 0.03, bord) * smoothstep(0.3, 0.7, m2.g) * smoothstep(500.0, 60.0, loin);
		plat += 0.10 * smoothstep(0.08, 0.14, bord) * smoothstep(0.24, 0.14, bord) * smoothstep(0.3, 0.7, m2.g) * smoothstep(200.0, 30.0, loin);
	}

	// La paroi : roche du milieu, vue de côté.
	vec2 cote = abs(n.x) > abs(n.y) ? vec2(v_plan.y, altitude_m) : vec2(v_plan.x, altitude_m);
	int roche = ROCHE_CLAIRE;
	vec3 teinte = mix(ecran(0.74, 0.69, 0.58), ecran(0.45, 0.52, 0.45), m.r);
	teinte = mix(teinte, ecran(0.77, 0.73, 0.60), m.b);
	teinte = mix(teinte, ecran(0.44, 0.40, 0.52), m2.r);
	teinte = mix(teinte, ecran(0.93, 0.80, 0.80), m2.g);
	// Le tuf des sources : des draperies blanches et ocre.
	float coulure = textureLod(bruit, vec2((abs(n.x) > abs(n.y) ? v_plan.y : v_plan.x) / 90.0, altitude_m / 420.0), 0.0).r;
	teinte = mix(teinte, mix(ecran(0.96, 0.90, 0.78), ecran(0.90, 0.66, 0.44), smoothstep(0.40, 0.70, coulure)), m2.b);
	teinte = mix(teinte, ecran(0.40, 0.34, 0.26), m2.a);
	teinte = mix(teinte, mix(ecran(0.90, 0.64, 0.55), ecran(0.97, 0.86, 0.74), smoothstep(0.35, 0.65, coulure)), corail);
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

	// De près, la vraie pente du triangle : la normale lissée étirerait l'herbe en pointes sur la paroi.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float pente = abs(dot(face, normalize((VIEW_MATRIX * vec4(v_haut, 0.0)).xyz)));
	pente = mix(mix(n.z, pente, 0.85), n.z, smoothstep(150.0, 500.0, loin));
	float raide = smoothstep(0.80, 0.70, pente + 0.12 * (textureLod(bruit, v_plan / 13.0, 0.0).r - 0.5));
	vec3 couleur = mix(plat, teinte, raide);

	vec2 uv = (v_plan - chemin_coin) / chemin_cote_m;
	if (altitude_m > 2.5 && all(equal(uv, clamp(uv, 0.0, 1.0)))) {
		float mouille = smoothstep(0.35, 0.8, texture(chemin, uv).g);
		couleur = mix(couleur, couleur * 0.55, mouille);
		couleur = mix(couleur, ecran(0.27, 0.62, 0.72), mouille * smoothstep(250.0, 900.0, loin));
		float trace = (1.0 - mouille) * texture(chemin, uv).r + 0.5 * (textureLod(bruit, v_plan / 9.0, 0.0).r - 0.5);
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
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (UV2.x < -0.01) {
		// Un bassin : l'eau chaude est bleue au milieu, verte puis ocre au bord, selon ce qui y vit.
		float eau = clamp(-UV2.x, 0.0, 1.0) * smoothstep(0.90, 0.97, pente);  // l'eau ne tient pas sur une pente
		float ride = texture(bruit, v_plan / 7.0 + vec2(0.01, 0.02) * TIME).r - 0.5;
		vec3 bain = mix(ecran(0.93, 0.60, 0.26), ecran(0.50, 0.78, 0.58), smoothstep(0.15, 0.5, eau));
		bain = mix(bain, ecran(0.20, 0.66, 0.78), smoothstep(0.45, 0.95, eau));
		couleur = mix(couleur, bain * (1.0 + 0.4 * ride), smoothstep(0.05, 0.3, eau));
		ROUGHNESS = mix(1.0, 0.25, smoothstep(0.2, 0.5, eau));
		SPECULAR = 0.4 * smoothstep(0.2, 0.5, eau);
	}
	EMISSION += couleur * RENVOI_ROUGE * m.g;
	ALBEDO = couleur;
}

void light() {
	DIFFUSE_LIGHT += coup_de_pinceau(dot(NORMAL, LIGHT), v_plan) * ATTENUATION * LIGHT_COLOR / PI
			* (LIGHT_IS_DIRECTIONAL ? soleil_au_sol(v_plan) : 1.0);
}
