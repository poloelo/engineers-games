# 11 : le banc d'essai, et l'air qui change tout

Idée de Paul (02/01/2027) : « dans le rendu 3D on calcule des métriques précises […] tu peux faire des moteurs optis dont les performances seront impactées par l'environnement », par exemple la présence d'oxygène.

## Ce qu'il y a

- [x] Bouton « Banc d'essai » du monde bleu : la puissance de la machine selon sa vitesse, sa meilleure vitesse, le bois qu'elle brûle, la part de chaleur devenue mouvement.
- [x] Cinq ciels à comparer : plaine, sommet, planètes de feu, toxique et de glace.
- [x] On change une pièce, la courbe se refait seule. Celle d'avant reste en pointillé.
- [x] Dehors, la machine posée respire l'air de l'endroit : pression, température, oxygène, selon la planète, l'altitude et le milieu.

## Comment ça mesure

Le banc prend la machine telle qu'elle sortirait du bleu, et la calcule avec les mêmes lois, pas à pas, dans un autre fil.
Il tient la vitesse de l'axe et la pression de la chaudière, et compte ce qui passe. Une grille de vitesses et de pressions fait la carte (`sim/carte_moteur.gd`).
La courbe vient de la carte : à chaque vitesse, la pression s'installe là où le feu donne juste la chaleur demandée.

Contrôle : pour la « Machine à vapeur serrée » à vide, la carte annonce la vitesse et la pression où la vraie machine se stabilise, à quelques pour cent près. Un test le refait.

## Ce que l'air change

| | Effet |
|---|---|
| Moins d'oxygène par m³ | feu plus faible, en proportion. Sous 13 % d'oxygène, il s'éteint |
| Pression plus basse | le piston pousse contre moins, l'eau bout plus tôt |
| Froid | la chaudière et les cylindres perdent plus |

| Air | Pression | Température | Oxygène | Un feu y donne |
|---|---|---|---|---|
| Départ | 1013 hPa | 293 K | 21 % | 100 % |
| Feu | 700 hPa | 340 K | 17 % | 48 % |
| Toxique | 1150 hPa | 303 K | 13,5 % | 71 % |
| Glace | 400 hPa | 230 K | 21 % | 50 % |

Ces valeurs sont un choix de Claude. Elles sont dans `monde/astres.gd` (`AIRS`, et `ECARTS_K` pour les milieux).

## Simplifications

- Le frein du banc est parfait, et sa chaudière est tenue à pression sans feu : son métal est à la température de l'eau.
- Entre deux points mesurés, la carte va en ligne droite.
- Le tirage avale toujours le même volume d'air. L'eau ne gèle pas.
- Les filaments, les courroies et la forge restent à l'air de la plaine.
- Le banc n'essaie que les machines à feu. Une roue à eau ou un moteur à pile n'ont pas de courbe.

## Pas fait : alléger le calcul dehors

La carte donne tout ce qu'il faut pour remplacer, dehors, le calcul pas à pas par une lecture : couple et chaleur selon la pression et la vitesse. Voir `taches/idees.md`.
