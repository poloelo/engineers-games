shader_type spatial;
render_mode cull_disabled;
// Une touffe d'herbe : exactement la couleur du sol à son pied, un peu plus claire à la pointe.
// COLOR : parts de forêt, de désert rouge, de ciel, de feu. INSTANCE_CUSTOM : altitude, glace, hasard,
// puis un autre milieu : son numéro de 1 à 5, plus sa part.

#include "res://vue/peinture.gdshaderinc"

uniform sampler2D chemin : filter_linear_mipmap, repeat_disable;
uniform vec2 chemin_coin;
uniform float chemin_cote_m = 1.0;
uniform float vue_m = 85.0;
uniform vec3 forge = vec3(0.0, 0.0, -1.0); // est, nord, rayon de son sol de dalles
uniform vec2 vent = vec2(3.8, 1.3); // m/s, vers l'est et le nord

varying vec3 v_teinte;

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	v_plan = plan_de(pied, INSTANCE_CUSTOM.x);
	vec2 uv = (v_plan - chemin_coin) / chemin_cote_m;
	float trace = all(equal(uv, clamp(uv, 0.0, 1.0))) ? textureLod(chemin, uv, 0.0).r : 0.0;
	float loin = length(pied - CAMERA_POSITION_WORLD);
	float touffe = textureLod(bruit, v_plan / 13.0, 0.0).r;
	float taille = (1.0 - smoothstep(0.1, 0.45, trace)) * (1.0 - smoothstep(0.55 * vue_m, vue_m, loin));
	taille *= mix(0.45, 1.5, smoothstep(0.35, 0.65, touffe)) * smoothstep(0.05, 0.6, length(monde_depart - pied) - 3.0);
	if (all(equal(uv, clamp(uv, 0.0, 1.0)))) { taille *= 1.0 - smoothstep(0.55, 0.8, textureLod(chemin, uv, 0.0).g); }
	taille *= smoothstep(0.0, 0.5, length(v_plan - forge.xy) - forge.z);
	VERTEX *= taille;
	float autre = floor(INSTANCE_CUSTOM.w);
	float part = INSTANCE_CUSTOM.w - autre;
	vec4 m2 = part * vec4(float(autre == 1.0), float(autre == 2.0), float(autre == 3.0), float(autre == 4.0));
	vec3 base = teinte_sol(COLOR, m2, part * float(autre == 5.0), INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.x, v_plan);
	v_teinte = base * mix(0.86, 1.16, UV.y) * mix(0.9, 1.1, INSTANCE_CUSTOM.z);
	// Rafales : une vague de bruit portée par le vent, la même pour toute la prairie.
	float souffle = textureLod(bruit, (v_plan - vent * TIME) / 42.0, 0.0).r;
	float force = smoothstep(0.35, 0.7, souffle) * 0.20 + 0.03 * sin(TIME * 5.0 + 6.28 * INSTANCE_CUSTOM.z);
	vec3 pousse = normalize(monde_est * vent.x + monde_nord * vent.y) * force * UV.y * UV.y * taille;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(pousse, 0.0)).xyz;
	v_teinte *= 1.0 + 0.25 * UV.y * smoothstep(0.5, 0.7, souffle);
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = v_teinte;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += coup_de_pinceau(max(dot(NORMAL, LIGHT), 0.35), v_plan) * ATTENUATION * LIGHT_COLOR / PI
			* (LIGHT_IS_DIRECTIONAL ? soleil_au_sol(v_plan) : 1.0);
}
