shader_type spatial;
render_mode diffuse_burley;
// Sol de la planète, version provisoire : la couleur dit l'altitude et la pente.
// UV.x : altitude en mètres.

uniform vec3 depart; // l'atelier, dans le monde affiché
uniform vec3 est;
uniform vec3 nord;
uniform sampler2D chemin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 chemin_coin;
uniform float chemin_cote_m = 1.0;
uniform vec3 centre; // de la planète, dans le monde affiché

const float RAYON_M = 159155.0;

varying float v_pente; // 1 : à plat
varying vec2 v_plan; // est, nord : en mètres depuis l'atelier

void vertex() {
	vec3 haut = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - centre);
	vec3 trajet = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - depart;
	// Ramené au niveau zéro : les verticales s'écartent quand on monte.
	v_plan = vec2(dot(trajet, est), dot(trajet, nord)) * RAYON_M / (RAYON_M + UV.x);
	v_pente = dot(normalize(mat3(MODEL_MATRIX) * NORMAL), haut);
}

void fragment() {
	float altitude_m = UV.x;
	vec3 couleur = mix(vec3(0.62, 0.53, 0.33), vec3(0.22, 0.36, 0.12), smoothstep(3.0, 6.0, altitude_m));
	couleur = mix(couleur, vec3(0.30, 0.33, 0.16), smoothstep(200.0, 700.0, altitude_m));
	couleur = mix(couleur, vec3(0.80, 0.84, 0.88), smoothstep(1300.0, 1500.0, altitude_m));
	couleur = mix(vec3(0.27, 0.25, 0.24), couleur, smoothstep(0.72, 0.86, v_pente));
	vec2 uv = (v_plan - chemin_coin) / chemin_cote_m;
	if (altitude_m > 5.0 && all(equal(uv, clamp(uv, 0.0, 1.0)))) {
		couleur = mix(couleur, vec3(0.72, 0.60, 0.38), texture(chemin, uv).r);
	}
	ALBEDO = couleur;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
