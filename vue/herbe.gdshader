shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, diffuse_burley;
// Brins placés par le shader sur une grille qui suit la caméra. Un brin ne bouge jamais :
// quand il sort d'un côté du carré, il reparaît de l'autre, caché par le fondu.

#include "res://vue/prairie.gdshaderinc"

uniform float rayon_vide_m = 0.0;
uniform float rayon_m = 8.0;
uniform int brins_par_cote = 300;
uniform float hauteur_brin_m = 0.2;
uniform float largeur_brin_m = 0.007;
uniform int graine = 0;

varying vec3 v_teinte;
varying float v_reflet;

uint melange(uint x) {
	x = (x ^ 61u) ^ (x >> 16u);
	x *= 9u;
	x ^= x >> 4u;
	x *= 0x27d4eb2du;
	return x ^ (x >> 15u);
}

float hasard(inout uint etat) {
	etat = melange(etat + 0x9e3779b9u);
	return float(etat & 0xffffffu) / 16777216.0;
}

void vertex() {
	uint etat = melange(uint(INSTANCE_ID) + uint(graine) * 7919131u);
	vec2 cellule = vec2(float(INSTANCE_ID % brins_par_cote), float(INSTANCE_ID / brins_par_cote));
	float cote = 2.0 * rayon_m;
	vec2 grille = (cellule + vec2(hasard(etat), hasard(etat))) * cote / float(brins_par_cote);
	vec3 camera = (repere_inverse * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec2 pied = camera.xz + mod(grille - camera.xz, cote) - rayon_m;

	// Touffes : l'herbe est plus haute par endroits.
	float touffe = textureLod(bruit, pied / 5.3, 0.0).r;
	float t = UV.y;
	float hauteur = hauteur_brin_m * mix(0.45, 1.35, touffe) * mix(0.7, 1.25, hasard(etat));
	float distance_m = length(pied - camera.xz);
	hauteur *= 1.0 - smoothstep(0.7 * rayon_m, rayon_m, distance_m);
	hauteur *= smoothstep(rayon_vide_m - 0.01, 1.6 * rayon_vide_m, distance_m);
	hauteur *= step(max(abs(pied.x), abs(pied.y)), 0.5 * cote_m - 1.0);

	// Courbure : une part propre à chaque brin, une part commune donnée par le vent.
	float angle = 6.2832 * hasard(etat);
	vec2 cote_brin = vec2(cos(angle), sin(angle));
	vec2 face = vec2(-cote_brin.y, cote_brin.x);
	float souplesse = mix(0.75, 1.25, hasard(etat));
	float souffle = rafale(pied);
	float force = clamp(vent_m_s / 12.0, 0.0, 1.0);
	float frisson = sin(TIME * mix(5.0, 9.0, hasard(etat)) + 6.2832 * hasard(etat));
	float pousse = force * souplesse * (0.35 + 1.5 * souffle + 0.12 * frisson * (0.3 + souffle));
	vec2 penche = face * mix(0.15, 0.6, hasard(etat)) + vent_direction * 1.5 * pousse;
	float flexion = min(length(penche), 1.35);
	vec2 sens = penche / max(length(penche), 1e-4);

	// Arc de cercle : le brin plie sans s'allonger.
	float arc = max(flexion, 1e-3);
	float avance = hauteur * (1.0 - cos(arc * t)) / arc;
	float montee = hauteur * sin(arc * t) / arc;
	float largeur = largeur_brin_m * mix(0.8, 1.2, hasard(etat)) * (1.0 - t * t);
	largeur *= step(1e-4, hauteur);
	vec2 xz = pied + sens * avance + cote_brin * VERTEX.x * largeur;
	vec3 position = vec3(xz.x, hauteur_sol(pied) + montee - 0.01, xz.y);

	// Normale proche de celle du sol, bombée d'un bord à l'autre : aspect doux, sans scintillement.
	vec3 normale = normale_sol(pied);
	normale = normalize(normale + 0.35 * vec3(sens.x, 0.0, sens.y) * sin(arc * t)
			+ 0.5 * vec3(cote_brin.x, 0.0, cote_brin.y) * (UV.x - 0.5));

	// De loin on ne voit plus que les pointes : le pied s'éclaircit pour ne pas moucheter.
	vec3 pointe = teinte(pied);
	vec3 base = mix(couleur_pied, pointe * 0.85, smoothstep(8.0, 40.0, distance_m));
	v_teinte = mix(base, pointe * mix(0.85, 1.15, hasard(etat)), smoothstep(0.0, 0.85, t));
	v_reflet = t * t * souffle * force;

	VERTEX = (VIEW_MATRIX * repere * vec4(position, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * repere * vec4(normale, 0.0)).xyz);
}

void fragment() {
	// Même lumière des deux côtés du brin.
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	ALBEDO = v_teinte * (1.0 + 1.1 * v_reflet);
	BACKLIGHT = v_teinte * 0.35;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	AO = mix(mix(0.6, 1.0, UV.y), 1.0, smoothstep(8.0, 40.0, length(VERTEX)));
}
