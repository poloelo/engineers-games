# 08 : des mécanismes et de l'électricité dans le monde bleu

Demande de Paul (01/01/2027) : « que tu me crées plus de mécanismes à tester dans le monde bleu, du coup pour faire d'autres machines ».

## Ce qu'il y a

- [x] Régler un mouvement : embrayage, frein, cliquet, ressort, balancier, régulateur à boules.
- [x] Électricité : pile, moteur qui fait aussi dynamo, ampoule, interrupteur, fils.
- [x] Sirène.
- [x] Un clic manœuvre ce qui a un levier (robinet, embrayage, frein, cliquet, interrupteur) et pousse un balancier.
- [x] Six machines de plus à calquer : horloge, marteau à ressort, grue électrique, courant au loin, sirène, machine réglée.

## À l'atelier

Règle de Paul : toute pièce du plan doit pouvoir être fabriquée par le joueur.

| Pièce | À l'atelier |
|---|---|
| Embrayage | poulie tournée, deux disques, garniture de cuir |
| Frein | disque tourné, mâchoires forgées, garniture de cuir |
| Cliquet | roue taillée à la lime, doigt forgé |
| Ressort | bande d'acier laminée, trempée, enroulée à chaud |
| Balancier | tige étirée, disque coulé, ancre et roue taillées |
| Régulateur | deux boules coulées, bras forgés, manchon tourné |
| Sirène | disque de tôle percé |
| Pile | disques de cuivre et de zinc poinçonnés, carton, eau salée |
| Moteur | fil de cuivre étiré et bobiné, aimants |
| Ampoule | filament, bulbe de verre soufflé |
| Interrupteur | lame de cuivre, socle en bois |

Il manque au joueur : l'acier, le zinc, les aimants et le verre.

## Les lois (`sim/mouvement.gd`, `sim/electricite.gd`), calculées à la main

- **Ressort** : énergie = k x angle² / 2. Trois tours à 0,6 N.m/rad : 0,5 x 0,6 x 18,85² = 106,6 J. Au-delà de 6 tours les spires se touchent et il devient 20 fois plus raide.
- **Frein** : 40 N.m à fond. Un volant de 30 cm (I = 3,97 kg.m²) à 10 rad/s, serré à moitié, s'arrête en I x 10 / 20,4 = 1,95 s.
- **Embrayage** : 10 N.m à fond. Sur 8 cm de rayon et à moitié serré : 5 / 0,08 = 62,5 N passent dans la courroie, qui tiendrait 88 N.
- **Balancier** : 2 pi racine(L / g). 25 cm : 1,003 s. 99,4 cm : 2 s, et avec 30 dents la roue fait un tour par minute. Il perd 2 pi / 50 de son énergie par aller-retour, et la dent lui en rend en poussant l'ancre.
- **Régulateur de Porter** : cos = g (1 + M / m) / (w² L). Boules de 0,5 kg, bras de 10 cm, contrepoids de 4 kg : 0,981 à 30 rad/s et 0,862 à 32. Il commence à fermer à 0,95 et ferme tout à 0,75.
- **Machine réglée** : chargée par un frein de 4 N.m, elle ralentit de 4 % avec le régulateur, de 15 % sans.
- **Sirène** : trous x tours par seconde. 24 trous à 35 rad/s : 134 Hz.
- **Pile** : 1 V et 0,1 ohm par étage. 20 étages sur une ampoule de 6 ohms : 20 / 8 = 2,5 A, 15 V, 37,5 W, filament à 3011 K.
- **Moteur** : tension = k w et couple = k I, avec k = 0,003 x tours. 100 tours sous 20 V et 2,5 ohms : 0,3 x (20 - 0,3 w) / 2,5 = 0,03 + 0,002 w, donc 62,4 rad/s à vide. La même loi, dans l'autre sens, en fait une dynamo.

L'énergie se retrouve toute au bilan, à 1e-6 près.

## Simplifications

- Le courant revient par le bâti : un seul fil par pièce. Les fils et les interrupteurs n'ont pas de résistance. On ne peut donc brancher qu'en parallèle.
- La pile ne se recharge pas : ce qu'on lui renvoie chauffe.
- Le cliquet retient sans jeu. Une dent ne casse jamais.
- Toute la masse du balancier est au bout. La dent le pousse toujours dans le sens où il va. La main qui remonte l'horloge lève l'ancre.
- Les boules du régulateur suivent la vitesse avec 0,15 s de retard. L'énergie qui les écarte, environ 1 J, est négligée.
- Le disque de la sirène ne freine pas et n'est pas poussé par le jet.
- Freins, ressorts, balanciers et tout l'électrique restent dans le monde bleu quand on pose la machine dehors. Embrayage, cliquet, régulateur et sirène sortent.

## À écouter par Paul

La sirène et le tic-tac du balancier sont calculés, leur volume n'a été réglé qu'au jugé.
