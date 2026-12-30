shader_type spatial;
render_mode skip_vertex_transform, diffuse_burley;
// Sous l'herbe : sombre de près, là où on voit entre les brins, puis de la couleur
// de la prairie au loin, là où il n'y a plus de brins.

#include "res://vue/prairie.gdshaderinc"

varying vec2 v_position;

void vertex() {
	v_position = VERTEX.xz;
	vec3 position = vec3(VERTEX.x, hauteur_sol(VERTEX.xz), VERTEX.z);
	VERTEX = (VIEW_MATRIX * repere * vec4(position, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * repere * vec4(normale_sol(v_position), 0.0)).xyz;
}

void fragment() {
	float loin = smoothstep(3.0, 60.0, length(VERTEX));
	vec3 haut = teinte(v_position) * (1.0 + 0.7 * rafale(v_position) * clamp(vent_m_s / 12.0, 0.0, 1.0));
	ALBEDO = mix(mix(couleur_pied, haut, 0.3), haut * 0.85, loin);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
