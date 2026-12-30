shader_type spatial;
render_mode diffuse_burley;
// Sol de la planète, version provisoire : la couleur dit l'altitude et la pente.
// UV.x : altitude en mètres.

uniform vec3 centre; // de la planète, dans le monde affiché

varying float v_pente; // 1 : à plat

void vertex() {
	vec3 haut = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - centre);
	v_pente = dot(normalize(mat3(MODEL_MATRIX) * NORMAL), haut);
}

void fragment() {
	float altitude_m = UV.x;
	vec3 couleur = mix(vec3(0.62, 0.53, 0.33), vec3(0.22, 0.36, 0.12), smoothstep(3.0, 12.0, altitude_m));
	couleur = mix(couleur, vec3(0.30, 0.33, 0.16), smoothstep(200.0, 700.0, altitude_m));
	couleur = mix(couleur, vec3(0.80, 0.84, 0.88), smoothstep(1300.0, 1500.0, altitude_m));
	couleur = mix(vec3(0.27, 0.25, 0.24), couleur, smoothstep(0.72, 0.86, v_pente));
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
