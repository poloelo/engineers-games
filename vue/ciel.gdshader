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
uniform vec3 teinte_nuages : source_color = vec3(1.0);
uniform float brume : hint_range(0.0, 1.0) = 0.13; // 1 : on ne voit presque plus le ciel

// Les planètes : direction, sinus de la demi-largeur. Puis la couleur et la force de leur air.
uniform vec4 astres[4];
uniform vec4 airs[4];
uniform sampler2DArray cartes : source_color, filter_linear_mipmap, repeat_enable;

float nuage(vec2 p) {
	vec2 glisse = vent_direction * TIME * vitesse_nuages;
	float n = texture(bruit, p * 0.16 - glisse).r * 0.60;
	n += texture(bruit, p * 0.43 - glisse * 1.6).r * 0.27;
	n += texture(bruit, p * 1.25 - glisse * 2.5).r * 0.13;
	return n;
}

// Un point par maille d'une grille posée sur les six faces d'un cube. Elles ne bougent pas quand on tourne.
vec3 etoiles(vec3 vers) {
	vec3 a = abs(vers);
	float face = a.x > a.y && a.x > a.z ? sign(vers.x) : (a.y > a.z ? 2.0 * sign(vers.y) : 3.0 * sign(vers.z));
	vec2 p = (abs(face) == 1.0 ? vers.yz / a.x : (abs(face) == 2.0 ? vers.xz / a.y : vers.xy / a.z)) * 75.0;
	vec2 maille = floor(p);
	vec3 h = fract(sin(vec3(dot(maille, vec2(127.1, 311.7)), dot(maille, vec2(269.5, 183.3)), dot(maille, vec2(419.2, 371.9))) + face * 17.3) * 43758.5453);
	float e = length(p - maille - 0.2 - 0.6 * h.xy) / 75.0;
	float eclat = pow(h.z, 9.0);
	return mix(vec3(1.0, 0.82, 0.62), vec3(0.72, 0.84, 1.0), h.x) * eclat * smoothstep(0.0016, 0.0004, e);
}

// La couleur d'une planète dans cette direction, et la place qu'elle cache (a). Éclairée par le même soleil.
vec4 planete(int i, vec3 vers) {
	float s = astres[i].w;
	float c = dot(vers, astres[i].xyz);
	if (s <= 0.0 || c < 0.0) {
		return vec4(0.0);
	}
	// Assez de chiffres même pour un petit disque : l'écart au centre, pas 1 - cosinus.
	float e = length(vers - astres[i].xyz * c);
	float flou = 0.0011;
	float bord = smoothstep(s + flou, s - flou, e);
	vec3 halo = airs[i].rgb * airs[i].a;
	float autour = exp(-max(e - s, 0.0) / (0.035 * s + 0.0006)) * 0.5;
	float creve = sqrt(max(0.0, 1.0 - (e / s) * (e / s)));
	vec3 n = normalize((vers - astres[i].xyz * c) / s - astres[i].xyz * creve);
	float jour = smoothstep(-0.12, 0.35, dot(n, LIGHT0_DIRECTION));
	vec2 uv = vec2(atan(n.z, n.x) / TAU, acos(clamp(n.y, -1.0, 1.0)) / PI);
	vec3 sol = textureLod(cartes, vec3(uv, float(i)), s < 0.02 ? 1.0 : 0.0).rgb;
	// Plus d'air devant le sol près du bord.
	sol = mix(sol, airs[i].rgb, airs[i].a * mix(0.35, 1.0, pow(1.0 - creve, 1.6)));
	if (i == 1) { // ses mers de lave brillent aussi la nuit
		sol += textureLod(cartes, vec3(uv, 1.0), 0.0).rgb * vec3(1.0, 0.25, 0.0) * smoothstep(0.35, 0.8, textureLod(cartes, vec3(uv, 1.0), 0.0).r) * (1.0 - jour) * 0.6;
		jour = max(jour, 0.25);
	}
	vec3 dehors = halo * autour * smoothstep(-0.2, 0.5, dot(normalize(vers - astres[i].xyz * c - astres[i].xyz * 0.2 * s), LIGHT0_DIRECTION));
	return vec4(mix(dehors, sol * (jour * 1.15 + 0.015), bord), bord);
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

	vec3 noir = lumiere * 6.0 * smoothstep(0.99985, 0.99995, soleil);
	if (!AT_CUBEMAP_PASS) { noir += etoiles(EYEDIR); }
	float cache = 0.0;
	if (!AT_CUBEMAP_PASS) {
		for (int i = 0; i < 4; i++) {
			vec4 p = planete(i, EYEDIR);
			noir = noir * (1.0 - p.a) + p.rgb;
			// De jour, l'air s'ajoute devant : leur nuit prend la couleur du ciel, comme la Lune.
			ciel = ciel * mix(1.0, 0.45, p.a * smoothstep(0.0, 0.5, max(p.r, max(p.g, p.b)))) + p.rgb * 0.72 * (1.0 - 0.9 * brume) * smoothstep(-0.02, 0.10, d.y);
			cache = max(cache, p.a);
		}
	}

	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.12);
		float seuil = mix(0.72, 0.34, couverture);
		float dense = smoothstep(seuil, seuil + 0.20, nuage(p));
		// Côté soleil plus clair : on compare à un point un peu plus près de lui.
		float devant = smoothstep(seuil, seuil + 0.28, nuage(p + vers_soleil.xz * 0.35));
		vec3 blanc = mix(vec3(1.0), vec3(0.62, 0.70, 0.80), 0.75 * dense * devant) * teinte_nuages;
		blanc *= smoothstep(-0.2, 0.15, vers_soleil.y) * 0.95 + 0.05; // la nuit, rien ne les éclaire
		blanc += lumiere * 0.25 * pow(soleil, 8.0) * (1.0 - dense);
		ciel = mix(ciel, blanc, dense * smoothstep(0.01, 0.16, d.y));
		// Le disque reste visible à travers les trous.
		ciel += lumiere * 6.0 * smoothstep(0.99985, 0.99995, soleil) * (1.0 - dense) * (1.0 - cache) * (1.0 - brume);
	}
	ciel = mix(ciel, horizon * (smoothstep(-0.2, 0.15, vers_soleil.y) * 0.97 + 0.03), 0.75 * brume * (1.0 - 0.6 * h));
	COLOR = mix(noir, ciel, air);
}
