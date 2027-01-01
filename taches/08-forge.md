# Tâche 08 : la forge, premier test

## But

Savoir si ce moment est bon à jouer : faire une pièce de ses mains, lui donner un nom, la voir éclater là où on l'a trop amincie.

Une seule pièce, un seul atelier. Les pièces toutes faites restent en place. La plaque est donnée.

## Ce que fait le joueur

Chauffer, marteler, rouler, braser, scanner, nommer, mettre sous pression. Les gestes sont dans `A-JOUER.md`.

## Ce qui est calculé

`sim/cuivre.gd` : résistance du cuivre, 530 MPa x (0,01 + déformation)^0,44, multipliée par 1 - ((T - 293) / (1358 - 293))^1,09. Au-dessus de 650 K il redevient tendre.

`sim/tole.gd` : la plaque en 30 x 22 cases. Chaque case garde sa masse, son épaisseur est masse / (masse volumique x aire). Chaleur : feu, air, rayonnement, enclume, conduction, fusion. Un coup : l'énergie de la masse se partage entre le cuivre qui s'écrase et le ressort de l'enclume, qui rebondit.

`sim/piece_forgee.gd` : ce que retient le scanner. Rayon, longueur, et une carte de 40 x 20 épaisseurs et durcissements.

`sim/paroi.gd` : la paroi sous pression. Chaque point s'étire et s'amincit quand la contrainte pression x rayon / épaisseur passe la résistance. Le premier qui file ouvre une fente, et la fente court tant que la pression suffit à l'ouvrir.

## Simplifications

- Une seule température dans l'épaisseur. Le cuivre s'écoule autant dans toutes les directions.
- La plaque reste à plat, et rouler ne change pas son épaisseur.
- Les deux fonds du tube sont donnés et plus solides que lui.
- À l'écran, l'épaisseur et les marques sont grossies 4 fois à la forge, 9 fois sur la coupe bleue : un millimètre ne se verrait pas.
- Personne n'est à la forge : une plaque laissée au feu attend au bord, sans fondre.

## Calculs à la main des tests

- Résistance, recuit à froid : 530 x 0,01^0,44 = 69,9 MPa. À 1100 K : 69,9 x (1 - (806,85 / 1064,85)^1,09) = 18,2 MPa.
- Épaisseur de départ : 2 / (8960 x 0,36 x 0,28) = 2,2144 mm.
- Refroidissement à 1000 K sur l'enclume, par m² : air 12 x 707 = 8,5 kW, rayonnement 0,7 x 5,67e-8 x (1000^4 - 293^4) = 39,4 kW, enclume 60 x 670 = 40,2 kW. Total 88,1 kW, pour 8960 x 0,0022144 x 420 = 8333 J/K : 10,5 K/s.
- Tenue d'un anneau de rayon 10 cm et 0,6 mm : il file quand la déformation atteint 0,44 / 2 - 0,01 = 0,21. 530 MPa x 0,22^0,44 x (0,6 / 100) x exp(-2 x 0,21) = 1,073 MPa, soit 10,73 bar.
- Chaudière toute faite du même cuivre et des mêmes cotes : elle lâche à 9,6 bar, la pièce forgée à 9,5 bar.

## Décrire toutes les pièces du plan bleu

Demande de Paul : tout ce que le plan bleu propose devra pouvoir se faire à la main. Une pièce est une famille, plus le relevé qui lui suffit :

| Famille | Relevé | Pièces | Ateliers |
|---|---|---|---|
| tube (fait) | carte d'épaisseurs autour et le long | chaudière, conduits | forge |
| tourné | rayon dehors et dedans, le long de l'axe | piston, tige, soupape, poulie, volant, treuil, cylindre, corps de pompe | fonderie puis tour |
| découpé | contour fermé, trous et une épaisseur | engrenage, manivelle, excentrique, bielle, tiroir | fonderie ou forge, puis établi |
| creux moulé | le moule en volume | foyer | fonderie |

Puits et trous ne sont pas des pièces. Dans les trois cas, masse, inertie, jeu et tenue se calculent depuis le relevé : `sim/` n'a pas besoin de savoir quel atelier l'a fait.

## Fini quand

- [x] Tests : masse et énergie gardées, valeurs à la main, éclatement au point mince, même tenue que la chaudière toute faite.
- [x] La suite entière se joue à la souris, de la plaque à l'éclatement.
- [ ] Paul a joué et dit si c'est bon.

STOP : Paul joue avec avant la fonderie, le tour, l'établi et le tamponneur.
