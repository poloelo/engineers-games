shader_type spatial;
render_mode diffuse_burley;
// Mer provisoire : quatre bandes selon la profondeur, pour lire les fonds. UV.x : altitude du fond.

void fragment() {
	float fond_m = -UV.x;
	vec3 couleur = mix(vec3(0.08, 0.58, 0.57), vec3(0.04, 0.35, 0.48), smoothstep(3.5, 9.0, fond_m));
	couleur = mix(couleur, vec3(0.02, 0.16, 0.32), smoothstep(18.0, 35.0, fond_m));
	couleur = mix(couleur, vec3(0.003, 0.11, 0.41), smoothstep(80.0, 130.0, fond_m));
	ALBEDO = couleur;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
}
