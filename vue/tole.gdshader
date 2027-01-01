shader_type spatial;
render_mode cull_disabled;
// La plaque de cuivre : sa couleur vient de la température de chaque case, son relief de son épaisseur
// et de la marque des coups. Lumière en aplats, comme le reste du jeu (STYLE.md).

uniform sampler2D etat : filter_linear, repeat_disable; // température K, épaisseur m, écrouissage, présence
uniform sampler2D marques : filter_linear, repeat_disable; // creux laissés par les coups, en mètres
uniform float releve = 1.0; // le scanner est passé à droite de ce point
uniform vec3 visee = vec3(0.0); // x, z, rayon : l'ombre de la masse
uniform float ombre = 0.0;

const float RELIEF = 4.0; // épaisseur et creux grossis : au vrai, un millimètre ne se verrait pas

varying vec3 v_ici;
varying vec3 v_ou;

vec3 ecran(float r, float g, float b) {
	return pow(vec3(r, g, b), vec3(2.2));
}

// Un métal commence à rougir vers 750 K. Chaque teinte est un palier, aux bords fondus.
vec3 rougeoiement(float t) {
	vec3 c = vec3(0.0);
	c = mix(c, vec3(0.10, 0.004, 0.002), smoothstep(720.0, 800.0, t));
	c = mix(c, vec3(0.34, 0.016, 0.004), smoothstep(840.0, 885.0, t));
	c = mix(c, vec3(0.80, 0.055, 0.008), smoothstep(940.0, 985.0, t));
	c = mix(c, vec3(1.10, 0.17, 0.016), smoothstep(1045.0, 1090.0, t));
	c = mix(c, vec3(1.35, 0.42, 0.05), smoothstep(1150.0, 1195.0, t));
	c = mix(c, vec3(1.60, 0.90, 0.24), smoothstep(1255.0, 1300.0, t));
	c = mix(c, vec3(1.90, 1.55, 0.80), smoothstep(1335.0, 1356.0, t));
	return c;
}

void vertex() {
	v_ici = VERTEX;
	v_ou = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 e = texture(etat, UV);
	if (e.a < 0.5) {
		discard;
	}
	float creux = texture(marques, UV).r;
	vec3 n = FRONT_FACING ? normalize(NORMAL) : -normalize(NORMAL);
	// Relief sans tangentes : la pente du creux, vue de l'écran.
	float h = (e.g - creux) * RELIEF;
	vec3 dx = dFdx(v_ou);
	vec3 dy = dFdy(v_ou);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 pente = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * n - pente);

	// Cuivre : sombre là où il est épais et brut, clair là où le marteau l'a poli.
	float poli = clamp(e.b * 1.4, 0.0, 1.0);
	vec3 cuivre = mix(ecran(0.56, 0.29, 0.19), ecran(0.90, 0.52, 0.34), poli);
	cuivre *= 1.0 - 0.35 * smoothstep(0.00002, 0.0003, creux);
	// Au bord d'un trou, la goutte retenue.
	cuivre = mix(ecran(0.25, 0.12, 0.09), cuivre, smoothstep(0.5, 0.8, e.a));
	float loin = length(v_ici.xz - visee.xy) / max(visee.z, 0.001);
	float cache = ombre * (1.0 - smoothstep(0.82, 0.90, loin));
	float cercle = ombre * smoothstep(0.86, 0.92, loin) * (1.0 - smoothstep(0.98, 1.04, loin));
	ALBEDO = cuivre * (1.0 - 0.45 * cache);
	// Vu de biais, le métal chaud paraît plus clair : on regarde plus de matière.
	float biais = 1.0 - abs(dot(NORMAL, VIEW));
	EMISSION = rougeoiement(e.r + 45.0 * biais - 40.0 * smoothstep(0.0, 0.0004, creux)) * (1.0 - 0.3 * cache) + cercle * vec3(0.10, 0.09, 0.07);
	ROUGHNESS = 0.38;
	SPECULAR = 0.5;
	METALLIC = 0.35;
	if (v_ici.x > releve) {
		// Relevée : elle appartient déjà au plan bleu.
		vec2 q = UV * vec2(20.0, 10.0);
		vec2 g = (0.5 - abs(fract(q) - 0.5)) / fwidth(q);
		float trait = 1.0 - smoothstep(0.4, 1.3, min(g.x, g.y));
		float fin = smoothstep(0.0022, 0.0006, e.g);
		ALBEDO = vec3(0.0);
		EMISSION = mix(ecran(0.055, 0.2, 0.42), ecran(0.45, 0.68, 0.95), fin * 0.8) * (0.75 + 0.5 * biais) + trait * 0.55;
	}
}

void light() {
	float face = dot(NORMAL, LIGHT);
	float force = smoothstep(0.02, 0.18, face) * (0.6 + 0.4 * smoothstep(0.35, 0.75, face));
	DIFFUSE_LIGHT += force * ATTENUATION * LIGHT_COLOR / PI;
	float eclat = max(0.0, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += smoothstep(0.90, 0.97, eclat) * 0.35 * ATTENUATION * LIGHT_COLOR;
}
