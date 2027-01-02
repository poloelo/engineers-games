# 15 : un râteau, pour ratisser avec son tracteur

Demande de Paul (02/01/2027) : « un tracteur […] il a besoin d'un moteur et des options pour ratisser et ramasser des éléments sur le sol ».

## Ce qu'il y a

- [x] Une pièce « Râteau » : deux bras, une poutre et 24 dents. Posée près des roues de devant elle pousse, près de celles de derrière elle tire.
- [x] Une manette la baisse et la lève. Dehors, la touche R le fait aussi quand on conduit.
- [x] Baissée, elle emporte ce qui traîne sur 2,4 m de large : bûches, troncs, pierres détachées. Jolt les pousse, et la machine sent leur poids.
- [x] Ses dents suivent les bosses par groupes de trois, et griffent le sol. Un arbre debout ou un rocher ancré l'arrête.
- [x] Un modèle « Tracteur à râteau », et trois conseils : sans roues, trop haut, trop court.
- [x] Trouvé en route : les bouts coupés des rondins étaient invisibles de dehors. Corrigé dans `monde/arbres.gd`.

## Calculs à la main

Bois à 600 kg/m³. Poutre : 2,4 x 0,08² x 600 = 9,216 kg. Dents : 24 x 0,32 x 0,02² x 600 = 1,843 kg. Deux bras d'un mètre : 2 x 0,05 x 0,06 x 600 = 3,6 kg. En tout 14,659 kg.

Baissé, le sol porte le bout et la moitié des bras : 11,059 + 1,8 = 12,859 kg, 126,1 N. Les dents griffent à 0,8 : 100,9 N. La machine du modèle pousse 500 N et le roulement en prend 112 : il reste de quoi pousser environ 280 N.

L'axe des bras à 38 cm du sol, bras d'un mètre, dents de 32 cm. Baissé : asin(0,32 - 0,38) = -0,060 rad. Levé de 50 cm : asin(0,82 - 0,38) = 0,456 rad.

## Simplifications

En tête de `sim/rateau.gd` et de `monde/chariot.gd`. Les principales : la largeur est fixe, les bras ne cognent rien, le lever est un travail de bras que la machine ne paie pas, et le sol ne garde pas de trace.

## Après

Ramasser pour de bon : une benne ou un plateau où le tas monte, et un lever que la machine fait elle-même. Pas commencé.
