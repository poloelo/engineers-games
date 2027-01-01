// Commun au sol, à l'herbe, au décor et à la mer : couleurs des milieux, lumière peinte, ombre des nuages.
// Style : voir STYLE.md. Couleurs écrites comme à l'écran, converties ici.

global uniform vec3 monde_centre; // de la planète, dans le monde affiché
global uniform vec3 monde_depart; // l'atelier
global uniform vec3 monde_est;
global uniform vec3 monde_nord;
global uniform float monde_rayon_m;
global uniform vec3 monde_teinte; // la planète entière, en couleurs d'écran
global uniform vec3 monde_sable;
global uniform float monde_neige_m; // altitude des neiges

uniform sampler2DArray sols : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sols_moyens[10];
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable; // r : bruit doux qui se répète

const int HERBE = 0;
const int TERRE_FORET = 1;
const int SABLE = 2;
const int SABLE_ROUGE = 3;
const int CENDRE = 4;
const int NEIGE = 5;
const int ROCHE_CLAIRE = 6;
const int ROCHE_ROUGE = 7;
const int BASALTE = 8;
const int GLACE = 9;

varying vec2 v_plan; // est, nord : en mètres depuis l'atelier

vec3 ecran(float r, float g, float b) {
	return pow(vec3(r, g, b), vec3(2.2));
}

vec2 plan_de(vec3 monde, float altitude_m) {
	vec3 trajet = monde - monde_depart;
	// Ramené au niveau zéro : les verticales s'écartent quand on monte.
	return vec2(dot(trajet, monde_est), dot(trajet, monde_nord)) * monde_rayon_m / (monde_rayon_m + altitude_m);
}

// Ombre des nuages : de grandes taches qui glissent avec le vent. 1 : plein soleil.
float soleil_au_sol(vec2 plan) {
	vec2 p = plan / 2600.0 - vec2(0.94, 0.33) * TIME * 0.0016;
	float n = textureLod(bruit, p, 0.0).r * 0.65 + textureLod(bruit, p * 2.7 + 0.3, 0.0).r * 0.35;
	return mix(0.42, 1.0, smoothstep(0.40, 0.49, n));
}

// Ce que la texture ajoute à la couleur du milieu : son relief de pinceau, sans sa teinte moyenne.
vec3 touche(int couche, vec2 uv) {
	return texture(sols, vec3(uv, float(couche))).rgb / max(sols_moyens[couche], vec3(0.02));
}

// Couleur du sol plat. m : parts de forêt, de désert rouge, de ciel, de feu. m2 : champignons, sel, sources, marais.
vec3 teinte_sol(vec4 m, vec4 m2, float corail, float glace, float altitude_m, vec2 plan) {
	float grand = textureLod(bruit, plan / 410.0, 0.0).r;
	float moyen = textureLod(bruit, plan / 97.0 + 0.37, 0.0).r;
	vec3 prairie = mix(ecran(0.45, 0.60, 0.30), ecran(0.62, 0.71, 0.38), smoothstep(0.34, 0.66, moyen));
	prairie = mix(prairie, ecran(0.78, 0.74, 0.47), 0.6 * smoothstep(0.52, 0.70, grand));
	vec3 foret = mix(ecran(0.18, 0.34, 0.22), ecran(0.33, 0.47, 0.24), smoothstep(0.42, 0.6, moyen));
	vec3 rouge = mix(ecran(0.86, 0.59, 0.41), ecran(0.77, 0.47, 0.35), smoothstep(0.36, 0.64, moyen));
	rouge = mix(rouge, ecran(0.93, 0.73, 0.50), 0.7 * smoothstep(0.54, 0.66, grand));
	vec3 ciel = mix(ecran(0.38, 0.62, 0.52), ecran(0.55, 0.73, 0.56), smoothstep(0.42, 0.56, moyen));
	ciel = mix(ciel, ecran(0.76, 0.54, 0.66), 0.8 * smoothstep(0.54, 0.62, grand));
	vec3 feu = mix(ecran(0.26, 0.24, 0.27), ecran(0.35, 0.31, 0.32), smoothstep(0.38, 0.64, moyen));
	feu = mix(feu, ecran(0.52, 0.45, 0.30), 0.5 * smoothstep(0.58, 0.72, grand));
	vec3 champi = mix(ecran(0.24, 0.37, 0.40), ecran(0.43, 0.34, 0.50), smoothstep(0.40, 0.60, moyen));
	champi = mix(champi, ecran(0.36, 0.58, 0.46), 0.7 * smoothstep(0.55, 0.66, grand));
	vec3 sel = mix(ecran(0.93, 0.88, 0.87), ecran(0.91, 0.76, 0.77), smoothstep(0.46, 0.68, grand));
	// Les dépôts suivent les niveaux de l'eau : des bandes, comme les lignes d'une carte.
	float niveau = 0.5 + 0.5 * sin(altitude_m * 2.4 + 5.0 * moyen);
	vec3 sources = mix(ecran(0.95, 0.89, 0.77), ecran(0.93, 0.73, 0.51), 0.75 * smoothstep(0.35, 0.95, niveau));
	sources = mix(sources, ecran(0.72, 0.72, 0.46), 0.5 * smoothstep(0.56, 0.70, grand));
	vec3 marais = mix(ecran(0.30, 0.39, 0.20), ecran(0.52, 0.53, 0.27), smoothstep(0.38, 0.64, moyen));
	marais = mix(ecran(0.30, 0.25, 0.20), marais, smoothstep(0.05, 0.55, altitude_m));
	vec3 recif = mix(ecran(0.94, 0.83, 0.71), ecran(0.89, 0.66, 0.60), smoothstep(0.40, 0.62, moyen));
	float reste = clamp(1.0 - m.r - m.g - m.b - m.a - glace - m2.r - m2.g - m2.b - m2.a - corail, 0.0, 1.0);
	vec3 c = prairie * reste + foret * m.r + rouge * m.g + ciel * m.b + feu * m.a + ecran(0.84, 0.90, 0.96) * glace
			+ champi * m2.r + sel * m2.g + sources * m2.b + marais * m2.a + recif * corail;
	float sable = smoothstep(7.5, 4.0, altitude_m + 3.0 * (moyen - 0.5)) * (1.0 - smoothstep(0.3, 0.6, m2.a));
	vec3 plage = mix(pow(monde_sable, vec3(2.2)), ecran(0.34, 0.31, 0.33), m.a);
	plage = mix(0.55 * plage, plage, smoothstep(0.35, 0.9, altitude_m));
	c = mix(c, plage, sable);
	return mix(c * pow(monde_teinte, vec3(2.2)), ecran(0.84, 0.90, 0.96), (1.0 - m.a) * smoothstep(-50.0, 50.0, altitude_m - monde_neige_m + 120.0 * (moyen - 0.5)));
}

// Le sol d'un seul milieu, par son numéro : voir monde/archipel.gd.
vec3 teinte_milieu(int k, float altitude_m, vec2 plan) {
	return teinte_sol(vec4(float(k == 0), float(k == 1), float(k == 2), float(k == 3)),
			vec4(float(k == 5), float(k == 6), float(k == 7), float(k == 8)), float(k == 9), float(k == 4), altitude_m, plan);
}

// Dans le désert, la terre renvoie sa couleur dans les ombres : elles tirent vers le pourpre.
const vec3 RENVOI_ROUGE = vec3(0.17, 0.055, 0.06);

// Lumière peinte : un passage net de la lumière à l'ombre, au bord cassé comme un coup de pinceau.
// L'ombre garde la lumière du ciel, bleue : elle est colorée, jamais grise.
float coup_de_pinceau(float face, vec2 plan) {
	float bord = 0.16 * (textureLod(bruit, plan / 23.0, 0.0).r - 0.5);
	return smoothstep(0.02, 0.15, face + bord) * (0.72 + 0.28 * smoothstep(0.35, 0.75, face + bord));
}
