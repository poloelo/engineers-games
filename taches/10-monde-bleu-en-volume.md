# 10 : le monde bleu en volume

Demande de Paul (02/01/2027) : « En vrai essayons peut-être un monde bleu en 3D ? J'aime beaucoup le rendu que ça fait et ça permettrait d'économiser de la place pour des moteurs, etc. »

## Ce qu'il y a

- [x] Le monde bleu s'ouvre en volume : les pièces en relief, avec leurs ombres, dans une boîte de papier bleu. On tourne autour. V ou le bouton « En 3D » rend la feuille à plat.
- [x] Chaque pièce a un rang : sa place en profondeur, par pas de 5 cm, douze devant et douze derrière.
- [x] Une pièce qu'on pose sur un axe déjà occupé glisse à la première place libre. Un engrenage, une poulie ou un foyer se met tout seul en face de ce qu'il touche.
- [x] Le calque montre le modèle en volume, et la ligne du haut dit quand deux engrenages ou deux poulies ne sont pas en face.
- [x] Un modèle de plus, « Moteur serré » : la chaudière derrière le cylindre, la dynamo à côté du volant. Il tient sur la moitié de la largeur de la machine à vapeur.
- [x] La machine posée dehors a les mêmes pièces et la même profondeur que dans le bleu. Pile, dynamo, ampoule, lampe et interrupteur sortent aussi.

## Ce que la profondeur change dans les lois

Tous les axes restent perpendiculaires à la feuille. Deux pièces au même point de la feuille sont donc sur le même axe, quel que soit leur rang.

| Liaison | Il faut |
|---|---|
| Engrenages | le même rang |
| Courroie | le même rang aux deux bouts, sinon elle tombe |
| Foyer sous une chaudière | moins de 15 cm d'écart |
| Bielle, tringle, tuyau, fil | rien |

Un plan d'avant n'a pas de rang : tout y est au rang 0, et il marche comme avant.

## Simplifications

- Une bielle qui va d'un rang à un autre a une rotule à chaque bout. On calcule son mouvement sur la feuille ; l'effort de travers est oublié.
- Un axe ne fléchit pas et ne pèse rien, même long.
- Deux pièces peuvent encore se traverser. Le rang évite la plupart des cas, rien ne les interdit.
- Un tuyau plus long ne perd pas plus de chaleur ni de pression.
- Dans le bleu, cylindres et chaudières sont en verre, pour voir dedans. Dehors, ils sont en cuivre.

## Essai fait sans Paul

« Moteur serré » posé dehors, parti chaudière chaude : 29,5 rad/s et un filament à 2 470 K, stables pendant huit minutes de jeu.
Chaudière froide, il faut attendre la pression plusieurs minutes, comme la machine à vapeur.
