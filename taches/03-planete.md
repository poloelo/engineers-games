# Tâche 03 : la planète ronde

## But

Construire directement la vraie planète, puis l'île de départ, puis son style. Une étape à la fois : à chaque STOP, Paul regarde et décide.

Remplace l'étape A de `03-decor.md` et lève ses interdictions « planète ronde » et « eau du monde ». Le reste de `03-decor.md` vaut toujours. Lire aussi `DESIGN.md`, `STYLE.md` et `GODOT.md`.

## Règles

- 60 images par seconde en 1080p sur une RTX 3060. Mesurer et donner le chiffre.
- `sim/` ne change pas sans demander à Paul.
- S'inspirer des images de `refs/`, ne recopier aucune composition ni aucun bâtiment.
- Pas de climat, d'ennemis, de récolte ni de biomes en plus.
- Commit et push à chaque étape.

## Étape 1 : la planète, moche mais solide

- Sphère de 1000 km de tour (rayon 159 155 m), océan au niveau zéro.
- Cube projeté en sphère, découpé en morceaux de plus en plus fins près du joueur. Calcul hors du fil principal, aucun trou visible entre deux niveaux.
- Une seule fonction donne l'altitude selon la direction depuis le centre. Même graine, même planète. L'affichage et les collisions l'utilisent tous les deux.
- Positions globales en trois flottants 64 bits. Sommets relatifs au centre de leur morceau. Monde recentré sur le joueur avant 4 km.
- Le bruit de Godot reçoit des coordonnées 32 bits : vérifier qu'il n'y a pas de marches dans le petit relief.
- Gravité vers le centre partout. Collisions près du joueur et des objets seulement.
- Vol de debug rapide, du sol jusqu'à voir la planète entière.

Fini quand :

- [x] Test : altitude identique à chaque appel.
- [x] Test : continuité entre les faces du cube.
- [x] Test : recentrage sans saut d'objet.
- [x] Test : pas de marches dans le petit relief.
- [x] Aucun trou visible, au sol comme en vol.
- [x] L'atelier marche comme avant : casserole, couvercle, eau, feu.
- [x] 60 images par seconde, au sol et en vol.

Choix faits en codant :

- `sim/` n'a pas bougé : les positions 64 bits et le relief sont dans `monde/`, sans Node, donc testables.
- Le bruit de Godot n'est utilisé nulle part dans le relief. Même réservé aux continents, il faisait des marches de 15 mm.
- Au-delà de 2 km du joueur, les objets sont en pause, chaleur comprise. Ils reprennent où ils en étaient.
- L'herbe et le son du vent sont débranchés jusqu'à l'étape 3 : ils étaient faits pour un carré plat. Leurs fichiers restent, avec `monde/terrain.gd`.
- On ne nage pas encore : on marche au fond de la mer.

STOP : donner les images par seconde et comment faire le tour.

## Étape 2 : les formes de l'île, sans décor

- Île de départ d'environ 6 km : plaine d'herbe au centre, montagne de 1000 m, falaises côté mer, une plage, un lagon peu profond, un chemin lisible jusqu'au sommet.
- Le grand relief est dessiné par des formes choisies. Le bruit n'ajoute que l'irrégularité.
- Une deuxième île de 300 m de haut, à 22 km : invisible de la plage, visible du sommet.
- Quelques pitons en mer entre les deux.
- Images pour les formes : `ile-falaise`, `plage`, `pitons-mer`, `piliers`.

Choix faits en codant :

- Les formes sont dans `monde/archipel.gd`, le bruit dans `monde/relief.gd`.
- La deuxième île est au sud-sud-est, derrière la file de pitons : ils mènent l'œil vers elle.
- Le chemin part de l'atelier et monte en lacets sur la face sud, celle qu'on voit de la plaine : 3,9 km, moins de 22 degrés.
- La mer est déjà en bandes de couleur, sans autre effet, pour pouvoir juger le lagon.

STOP : captures de la plage, de la plaine, du sommet, d'avion et de l'espace.

## Étape 3 : le style

- Les 3 versions de l'étape B de `03-decor.md`, vues de la plaine vers la montagne.
- Images pour les couleurs et la lumière : `village` et `piliers` d'abord, `plage` et `lagon` pour l'eau, `desert` pour un futur biome.
- Eau : turquoise clair près du bord, bleu profond au large, écume simple sur les rochers.
- Le lointain devient bleu et clair par plans.

STOP : Paul choisit une version.

## Étape 4 : les modèles de Paul

- Utiliser les `.glb` de `monde/modeles/`. Vérifier taille, origine et nombre de faces, et signaler ceux à corriger.
- Un shader commun peint l'herbe sur les faces tournées vers le haut local (opposé au centre de la planète), jamais vers +Y. Même couleur que le terrain autour.
- Les falaises du terrain donnent la masse, les modèles l'habillent et cachent les raccords. Les enfoncer dans le sol, varier rotation et taille.
- Les formes uniques servent une ou deux fois, comme repères. Les rochers simples se répètent, en instances.

STOP.
