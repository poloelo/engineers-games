// Partagé par l'herbe et le sol : relief, couleurs, rafales. Positions dans le repère du terrain.

uniform sampler2D hauteurs : filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float cote_m = 256.0;
uniform mat4 repere;
uniform mat4 repere_inverse;
uniform vec2 vent_direction = vec2(1.0, 0.0);
uniform float vent_m_s = 4.0;

uniform vec3 couleur_pied : source_color = vec3(0.20, 0.36, 0.13);
uniform vec3 couleur_pointe : source_color = vec3(0.47, 0.66, 0.27);
uniform vec3 couleur_seche : source_color = vec3(0.72, 0.72, 0.42);

float hauteur_sol(vec2 p) {
	return textureLod(hauteurs, (p + 0.5 * cote_m + 0.5) / (cote_m + 1.0), 0.0).r;
}

vec3 normale_sol(vec2 p) {
	float dx = hauteur_sol(p + vec2(0.5, 0.0)) - hauteur_sol(p - vec2(0.5, 0.0));
	float dz = hauteur_sol(p + vec2(0.0, 0.5)) - hauteur_sol(p - vec2(0.0, 0.5));
	return normalize(vec3(-dx, 1.0, -dz));
}

// Couleur du haut de l'herbe : grandes plaques vertes, un peu de jaune.
vec3 teinte(vec2 p) {
	float grand = textureLod(bruit, p / 61.0, 0.0).r;
	float petit = textureLod(bruit, p / 11.0 + 0.37, 0.0).r;
	vec3 vert = couleur_pointe * mix(0.78, 1.15, petit);
	return mix(vert, couleur_seche, 0.5 * smoothstep(0.5, 0.85, grand));
}

// Rafales : des vagues de bruit portées par le vent, étirées en travers. De 0 à 1.
float rafale(vec2 p) {
	vec2 travers = vec2(-vent_direction.y, vent_direction.x);
	vec2 q = vec2(dot(p, vent_direction) - TIME * vent_m_s, 0.45 * dot(p, travers));
	float large = textureLod(bruit, q / 38.0, 0.0).r;
	float fin = textureLod(bruit, q / 9.0, 0.0).r;
	return smoothstep(0.3, 0.72, 0.75 * large + 0.25 * fin);
}
