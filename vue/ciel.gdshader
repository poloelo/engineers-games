shader_type sky;
// Ciel et nuages portés par le vent. Pur décor : rien ici n'est simulé.
// Le haut est celui du joueur. En montant, l'air se fait rare et le ciel devient noir.

uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec2 vent_direction = vec2(0.94, 0.33);
uniform vec3 haut = vec3(0.0, 1.0, 0.0);
uniform vec3 cote = vec3(1.0, 0.0, 0.0); // une direction horizontale
uniform float air : hint_range(0.0, 1.0) = 1.0;
uniform float vitesse_nuages = 0.004;
uniform float couverture : hint_range(0.0, 1.0) = 0.5;

uniform vec3 zenith : source_color = vec3(0.16, 0.38, 0.74);
uniform vec3 horizon : source_color = vec3(0.70, 0.84, 0.94);

float nuage(vec2 p) {
	vec2 glisse = vent_direction * TIME * vitesse_nuages;
	float n = texture(bruit, p * 0.16 - glisse).r * 0.60;
	n += texture(bruit, p * 0.43 - glisse * 1.6).r * 0.27;
	n += texture(bruit, p * 1.25 - glisse * 2.5).r * 0.13;
	return n;
}

void sky() {
	mat3 repere = mat3(cote, haut, cross(cote, haut));
	vec3 d = EYEDIR * repere;
	vec3 vers_soleil = LIGHT0_DIRECTION * repere;
	float h = max(d.y, 0.0);
	vec3 ciel = mix(horizon, zenith, pow(h, 0.45));

	float soleil = max(dot(d, vers_soleil), 0.0);
	vec3 lumiere = LIGHT0_COLOR * LIGHT0_ENERGY;
	ciel *= smoothstep(-0.2, 0.15, vers_soleil.y) * 0.97 + 0.03;
	ciel += lumiere * (0.10 * pow(soleil, 12.0) + 0.35 * pow(soleil, 300.0));

	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.12);
		float seuil = mix(0.72, 0.34, couverture);
		float dense = smoothstep(seuil, seuil + 0.20, nuage(p));
		// Côté soleil plus clair : on compare à un point un peu plus près de lui.
		float devant = smoothstep(seuil, seuil + 0.28, nuage(p + vers_soleil.xz * 0.35));
		vec3 blanc = mix(vec3(1.0), vec3(0.62, 0.70, 0.80), 0.75 * dense * devant);
		blanc *= smoothstep(-0.2, 0.15, vers_soleil.y) * 0.95 + 0.05; // la nuit, rien ne les éclaire
		blanc += lumiere * 0.25 * pow(soleil, 8.0) * (1.0 - dense);
		ciel = mix(ciel, blanc, dense * smoothstep(0.01, 0.16, d.y));
		// Le disque reste visible à travers les trous.
		ciel += lumiere * 6.0 * smoothstep(0.99985, 0.99995, soleil) * (1.0 - dense);
	}
	COLOR = mix(lumiere * 6.0 * smoothstep(0.99985, 0.99995, soleil), ciel, air);
}
