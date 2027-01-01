# 07 : un monde bleu facile à prendre en main

Demande de Paul (01/01/2027) : « rendre le monde bleu plus interactif dans son ui, plus compréhensible, plus malléable, parce que j'ai pas réussi à refaire le modèle de la machine à vapeur, ajoute des pièces aussi qui peuvent être fun ». Il garde l'idée, les pièces et le gameplay.

## Ce qui bloquait

Trouvé en refaisant la machine à la souris, depuis une feuille vide :

- **Même bien montée, elle ne tournait pas.** L'excentrique se posait au même angle que la manivelle : la vapeur entrait au pire moment. Il lui faut environ 0,15 à 2,5 rad d'avance. Il se pose maintenant avec 1,15 rad.
- Rien ne disait de lancer la roue à la main, ni ce qui manquait.
- Les attaches étaient petites. Tirer le bout de l'excentrique le tournait au lieu de le relier.
- Les entrées de charbon et de fumée se collaient hors de l'écran.

## Ce qui a changé

- [x] Une barre : annuler, refaire, pause, ralenti, remettre à zéro, copier, tout effacer, modèles, sortir.
- [x] Une ligne sous la barre : ce qui manque ou bloque (`sim/diagnostic.gd`), et un rond orange à l'endroit en cause.
- [x] Six modèles, à poser tout faits ou à **calquer** pas à pas sur un dessin en transparence.
- [x] Relier : points colorés selon ce qui passe, attaches compatibles allumées, lâcher n'importe où sur la pièce suffit, refus expliqué.
- [x] Une flèche montre la roue à lancer et dans quel sens.
- [x] Maj et un cadre : choisir plusieurs pièces, les déplacer, les copier (Ctrl+D).
- [x] La fiche montre la pièce en marche (reprise de la branche `arbres-meshy`).
- [x] `tests/test_bleu_souris.gd` refait tout cela à la souris : la machine calquée et la machine montée à main levée doivent tourner.

## Les nouvelles pièces, et comment on les ferait à l'atelier

Règle de Paul : toute pièce du plan doit pouvoir être fabriquée par le joueur.

| Pièce | À l'atelier |
|---|---|
| Roue à pales | disque de tôle, 12 pales pliées et rivetées |
| Robinet | corps en bronze coulé, boisseau tourné et percé |
| Sifflet | tube de cuivre roulé, bouché en haut, une fente en bas |
| Marteau | masse et enclume coulées, tige et came forgées |
| Lampe | fil de cuivre étiré et bobiné, aimant, filament, bulbe de verre soufflé |
| Chute d'eau | pas une pièce : une prise d'eau, comme le charbon |

La lampe est la plus dure : elle demande du verre et un aimant.

## Les lois (`sim/recepteurs.gd`), calculées à la main

- **Jet d'eau** : v = racine(2gh). Pour 5 m : racine(2 x 9,81 x 5) = 9,90 m/s. Buse de 3 cm² : 2,97 kg/s, donc 2,97 x 9,90 = 29,4 N roue arrêtée, et au mieux 29,43 / 2 x 9,90 / 2 = 72,9 W à mi-vitesse.
- **Jet de vapeur** : détente sans perte vers l'air libre. À 2 atmosphères (393,6 K), v = racine(2 x gamma / (gamma - 1) x R x T x (1 - 0,5^((gamma - 1) / gamma))) = 482 m/s. Si un robinet l'étrangle, le débit décide : 0,54 g/s dans 0,3 cm² à 0,6 kg/m³, avec 0,6 de coefficient de débit, font 50 m/s.
- **Pales plates** : force = débit x (jet - pale). Rien si la pale va plus vite que le jet.
- **Lampe** : 0,003 V par tour de fil et par rad/s. 100 tours : 0,3² / (6 + 0,5) = 0,01385 N.m.s. Le filament rayonne 0,35 x 5,67e-8 x 2,3e-5 x T⁴ : 24 W à 2693 K. Il fond à 3400 K.
- **Roue, chute de 5 m et lampe de 100 tours** : 5,886 - 0,11885 w = 0,03 + 0,002 w + 0,01385 w, donc w = 43,5 rad/s.
- **Marteau** : 20 kg levés de 1,6 rad x 7,5 cm = 12 cm : 23,5 J par coup, choc à racine(2 x 9,81 x 0,12) = 1,53 m/s. Deux coups par tour.
- **Sifflet** : quart d'onde, f = c / 4L. Dans la vapeur à 373 K, c = 473 m/s : 12 cm donnent 985 Hz.

L'énergie et l'eau se retrouvent toutes au bilan, à 1e-6 près.

## Simplifications

- La vapeur d'un jet part à la température où l'eau bout sous sa pression.
- Le marteau quitte la dent sans élan. Une dent qui arrive pendant qu'il tombe le rate. Il retient la came mais ne la repousse jamais.
- Le marteau ne forge encore rien, et la lampe n'éclaire que le plan.
- Lampe, marteau et chute d'eau restent dans le monde bleu quand on pose la machine dehors. Roue à pales, robinet et sifflet sortent.

## À écouter par Paul

Les sons du sifflet et de l'enclume sont calculés, leur volume n'a été réglé qu'au jugé.
