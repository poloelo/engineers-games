shader_type spatial;
render_mode cull_back;
// DECOUPE
// Arbres, roches, plantes et grottes. COLOR : couleur du modèle x teinte de l'instance, comme à l'écran.
// INSTANCE_CUSTOM : part de mousse sur le dessus, milieu, hasard.

#include "res://vue/peinture.gdshaderinc"

uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool a_image = false;
uniform bool feuilles = false; // COLOR.r : combien le vent pousse, pas une couleur
uniform float souplesse_m = 0.0;
uniform float hauteur_m = 1.0;
uniform float grain = 0.3;
uniform float lueur = 0.0;
uniform bool plante = false;
uniform bool cadre = false; // entrée de grotte : sa roche prend la teinte du lieu, pas son bois
uniform float translucide = 0.0;
instance uniform vec3 teinte = vec3(1.0); // pour un modèle posé seul
uniform bool rondin = false; // bois qu'on coupe : UV.x, profondeur sous l'écorce ; UV.y, distance au coeur
uniform bool abri = false; // dans une grotte : COLOR.a dit combien de ciel on voit

varying vec3 v_ou; // est, nord, altitude
varying vec3 v_normale;
varying flat float v_mousse;
varying flat float v_milieu;

void vertex() {
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 haut = normalize(monde - monde_centre);
	// Par rapport à l'atelier : la différence de deux grands nombres perdrait les centimètres.
	vec3 ecart = haut - normalize(monde_depart - monde_centre);
	float altitude = dot(monde - monde_depart, haut) - 0.5 * monde_rayon_m * dot(ecart, ecart);
	v_plan = plan_de(monde, 30.0 + altitude);
	v_ou = vec3(v_plan, altitude);
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 est = normalize(monde_est - haut * dot(monde_est, haut));
	v_normale = vec3(dot(n, est), dot(n, cross(haut, est)), dot(n, haut));
	v_mousse = INSTANCE_CUSTOM.x;
	v_milieu = INSTANCE_CUSTOM.y;
	if (souplesse_m > 0.0) {
		float souffle = textureLod(bruit, (v_plan - vec2(3.8, 1.3) * TIME) / 60.0, 0.0).r;
		float k = pow(clamp(VERTEX.y / hauteur_m, 0.0, 1.0), 1.7) * souplesse_m * length(MODEL_MATRIX[1].xyz);
		if (feuilles) {
			k += 0.12 * COLOR.r * sin(TIME * 2.3 + dot(VERTEX, vec3(1.7, 2.1, 1.3)));
		}
		vec3 pousse = (monde_est * 0.94 + monde_nord * 0.33) * k * (2.0 * souffle - 0.6 + 0.35 * sin(TIME * 1.3 + 6.28 * INSTANCE_CUSTOM.z));
		VERTEX += (inverse(MODEL_MATRIX) * vec4(pousse, 0.0)).xyz;
	}
}

void fragment() {
	vec3 couleur = a_image ? texture(image, UV).rgb * pow(COLOR.rgb, vec3(0.6)) : pow(COLOR.rgb * teinte, vec3(2.2));
	if (rondin) {
		if (a_image) {
			couleur = texture(image, UV2).rgb;
		}
		float cernes = 0.5 + 0.5 * sin(UV.y * 34.0 + 1.5 * sin(UV.y * 9.0));
		vec3 aubier = mix(ecran(0.80, 0.58, 0.37), ecran(0.95, 0.79, 0.55), smoothstep(0.15, 0.75, UV.y)) * (0.90 + 0.12 * cernes);
		couleur = mix(couleur, aubier, smoothstep(0.003, 0.006, UV.x));
	}
	vec3 n = normalize(v_normale);
#ifdef DECOUPE
	vec4 feuille = texture(image, UV);
	couleur = feuille.rgb;
	ALPHA = feuille.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
#endif
	if (grain > 0.0 && !a_image) {
		vec2 cote = abs(n.x) > abs(n.y) ? v_ou.yz : v_ou.xz;
		vec2 uv = n.z > 0.75 ? v_ou.xy : cote;
		int couche = plante ? HERBE : (abs(v_milieu - 1.0) < 0.1 ? ROCHE_ROUGE : ROCHE_CLAIRE);
		couleur *= mix(vec3(1.0), touche(couche, uv / (plante ? 2.2 : 5.0)), grain);
	}
	if (cadre && COLOR.r - COLOR.b < 0.05) {
		int milieu = int(v_milieu + 0.5);
		vec3 teintes[11] = {ecran(0.50, 0.56, 0.49), ecran(0.84, 0.47, 0.32), ecran(0.82, 0.77, 0.72), ecran(0.27, 0.25, 0.29), ecran(0.60, 0.70, 0.78),
				ecran(0.48, 0.44, 0.55), ecran(0.93, 0.82, 0.82), ecran(0.93, 0.78, 0.58), ecran(0.45, 0.42, 0.34), ecran(0.92, 0.72, 0.62), ecran(0.76, 0.71, 0.60)};
		couleur *= teintes[clamp(milieu, 0, 10)];
	}
	if (v_mousse > 0.0) {
		float h = v_ou.z + 30.0;
		vec3 dessus = teinte_milieu(int(v_milieu + 0.5), max(h, 12.0), v_plan);
		float pose = smoothstep(0.62, 0.74, n.z + 0.25 * (textureLod(bruit, v_plan / 5.0, 0.0).r - 0.5));
		couleur = mix(couleur, dessus, pose * v_mousse);
	}
	if (abri) {
		couleur = ecran(0.48, 0.44, 0.44) * mix(vec3(1.0), touche(ROCHE_CLAIRE, (n.z > 0.75 ? v_ou.xy : (abs(n.x) > abs(n.y) ? v_ou.yz : v_ou.xz)) / 4.0), 0.9);
		AO = COLOR.a;
	}
	couleur *= pow(monde_teinte, vec3(2.2));
	ALBEDO = couleur;
	EMISSION = couleur * (lueur + (abs(v_milieu - 1.0) < 0.1 ? RENVOI_ROUGE : vec3(0.0)));
	// Le dessous des feuilles reçoit la lumière qui traverse le feuillage.
	EMISSION += plante ? couleur * vec3(0.13, 0.16, 0.08) : vec3(0.0);
	BACKLIGHT = couleur * translucide;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float face = dot(NORMAL, LIGHT);
	float force = coup_de_pinceau(face, v_plan);
	// La peau des ballons laisse passer le soleil.
	force = max(force, BACKLIGHT.r > 0.0 ? 0.55 * smoothstep(-1.0, 0.4, face) : 0.0);
	DIFFUSE_LIGHT += force * ATTENUATION * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? soleil_au_sol(v_plan) : 1.0);
}
