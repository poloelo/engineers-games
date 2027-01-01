shader_type spatial;
// Le personnage : la couleur choisie, la lumière peinte du reste du jeu, et un grain de pinceau.

uniform vec3 teinte : source_color = vec3(1.0);
uniform float grain = 0.10;
uniform float brille = 0.0;

varying vec3 v_place;

float hasard(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float doux(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hasard(i), hasard(i + vec3(1, 0, 0)), f.x), mix(hasard(i + vec3(0, 1, 0)), hasard(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hasard(i + vec3(0, 0, 1)), hasard(i + vec3(1, 0, 1)), f.x), mix(hasard(i + vec3(0, 1, 1)), hasard(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	v_place = VERTEX;
}

void fragment() {
	float touche = doux(v_place * vec3(46.0, 19.0, 46.0)) * 0.6 + doux(v_place * vec3(120.0, 50.0, 120.0)) * 0.4;
	ALBEDO = teinte * pow(COLOR.rgb, vec3(1.5)) * (1.0 + grain * (2.0 * touche - 1.0));
	// Le sol renvoie un peu de lumière chaude dans les ombres.
	EMISSION = ALBEDO * vec3(0.11, 0.07, 0.025);
	ROUGHNESS = mix(1.0, 0.25, brille);
	SPECULAR = 0.5 * brille;
}

void light() {
	float face = dot(NORMAL, LIGHT) + 0.10 * (doux(v_place * 34.0) - 0.5);
	float force = smoothstep(0.0, 0.22, face) * (0.68 + 0.32 * smoothstep(0.35, 0.8, face));
	DIFFUSE_LIGHT += force * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += brille * pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 60.0) * ATTENUATION * LIGHT_COLOR;
}
