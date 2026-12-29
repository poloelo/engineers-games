# Tâche 03 : un monde qui donne envie

## But

En arrivant, on voit une montagne, on comprend le terrain d'un coup d'œil et on a envie d'aller voir plus loin. Le décor seulement : le climat simulé est la tâche 04.

Lire `DESIGN.md` d'abord : pitch et style ont changé.

## Point de départ

La branche `herbe` apporte `monde/terrain.gd` (relief par bruit, 256 m), `vue/herbe.gd` (herbe avec rafales de vent), `vue/ciel.gdshader` (ciel et nuages) et `vue/ambiance.gd` (vent). Garder ce qui marche, changer ce qui gêne.

## Étape A : le terrain

- Une zone de 4 km de côté, l'atelier au centre, sur une plaine.
- Une grande montagne de 1000 m, visible dès le départ, et des reliefs plus petits : crêtes, vallées, falaises, un plateau.
- Quatre biomes aux transitions douces : prairie, forêt humide, désert, haute montagne enneigée. Le biome vient de deux valeurs par endroit, température et humidité, dans un seul fichier que la tâche 04 réutilisera.
- Terrain chargé par morceaux, moins détaillé au loin. Collisions seulement près du joueur et des objets.
- Une touche de debug pour voler vite et tout visiter.

## Étape B : le style

- Comme peint à la main : grandes masses de couleur, ombres colorées, peu de détails fins. Couleurs franches mais jamais criardes.
- Lisible : les pentes trop raides pour marcher ont une autre couleur et une autre matière que les pentes praticables. Le lointain s'éclaircit et bleuit, plan par plan.
- Une palette courte par biome, et une lumière commune qui les relie.
- Herbe accordée au biome : verte en prairie, rase et sèche au bord du désert, absente sur la roche et la neige. Garder les vagues de vent, toutes dans le même sens.
- Nuages stylisés, aux bords nets, avec du volume.
- Légère étrangeté : on doit sentir que ce n'est pas la Terre, sans que ça saute aux yeux. Proposer une idée à Paul, ne pas en empiler dix.
- S'inspirer d'une ambiance ne veut pas dire copier : aucun décor, modèle ou texture repris d'un jeu existant.

## Modèles fournis par Paul

Dossier `vue/modeles/`, en `.glb`, 1 unité = 1 m, origine au pied, Y vers le haut.
Utiles en premier : 3 rochers, 1 falaise modulable, 2 arbres de prairie, 2 arbres de forêt humide, 1 plante de désert, 1 buisson.
En attendant, des formes simples faites en code. Remplacer un modèle ne doit demander que de déposer un fichier.

## Contraintes

- 60 images par seconde en 1080p sur une RTX 3060. Mesurer et donner le chiffre.
- La direction de la gravité reste un paramètre.
- `sim/` ne change pas. Tous les tests existants passent.

## Fini quand

- [ ] Depuis l'atelier, on voit la montagne et on devine un chemin pour y aller.
- [ ] On marche de la plaine au sommet sans traverser le sol ni rester coincé.
- [ ] Les quatre biomes se reconnaissent de loin, sans texte.
- [ ] Une casserole posée dehors, sur un sol plat, se comporte comme dans l'atelier.
- [ ] 60 images par seconde partout.

## Ne pas faire

Climat simulé, froid ou chaud sur le joueur, ennemis, récolte, eau du monde, planète ronde, histoire, menu.
