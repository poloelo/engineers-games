# 08 : des mécanismes et de l'électricité dans le monde bleu

Demande de Paul (01/01/2027) : « que tu me crées plus de mécanismes à tester dans le monde bleu, du coup pour faire d'autres machines ».

## Ce qu'il y a

- [x] Régler un mouvement : embrayage, frein, cliquet, ressort, balancier, régulateur à boules.
- [x] Électricité : pile, moteur qui fait aussi dynamo, ampoule, interrupteur, fils.
- [x] Sirène.
- [x] Un clic manœuvre ce qui a un levier (robinet, embrayage, frein, cliquet, interrupteur) et pousse un balancier.
- [x] Six machines de plus à calquer : horloge, marteau à ressort, grue électrique, courant au loin, sirène, machine réglée.

## Retouche du 02/01/2027 : plus vrai, et des commandes qui sortent

Demande de Paul : « Le levier pour le frein est lié à une vraie sortie, il faut que tout soit cohérent. […] on a un pendule infini. Même, je sais si le mécanisme de l'horloge est réaliste ? »

- [x] Le balancier a un frottement sec au pivot : seul, il s'arrête pour de bon.
- [x] L'horloge a un vrai échappement à ancre (celui de Graham, 1715) : le balancier pend au-dessus de la roue, pas sur son axe. Deux becs arrêtent les dents tour à tour, et la pente de leur bout pousse le balancier.
- [x] Aiguille et cadran : les secondes sur la roue d'échappement, les minutes soixante fois plus lentes.
- [x] La main ne « lève » plus l'ancre : le ressort se remonte par sa clé, qui tourne l'autre bout de la lame.
- [x] Le cliquet a 24 dents. Le ressort pèse l'acier qu'il lui faut, et sa taille suit sa force.
- [x] Manette : une commande au bord de la feuille, reliée par une tringle à un frein, un embrayage, un robinet ou un interrupteur. Sur la machine posée, E la bascule.
- [x] Le frein du marteau à ressort est sur l'axe rapide : sur l'axe du ressort (63 N.m), ses 40 N.m glissaient.

## À l'atelier

Règle de Paul : toute pièce du plan doit pouvoir être fabriquée par le joueur.

| Pièce | À l'atelier |
|---|---|
| Embrayage | poulie tournée, deux disques, garniture de cuir |
| Frein | disque tourné, mâchoires forgées, garniture de cuir |
| Cliquet | roue taillée à la lime, doigt forgé |
| Ressort | bande d'acier laminée, trempée, enroulée à chaud |
| Balancier | tige étirée, disque coulé, ancre et roue taillées |
| Aiguille | cadran de tôle gravé, aiguille découpée |
| Manette | barre forgée, boule tournée, tringle étirée |
| Régulateur | deux boules coulées, bras forgés, manchon tourné |
| Sirène | disque de tôle percé |
| Pile | disques de cuivre et de zinc poinçonnés, carton, eau salée |
| Moteur | fil de cuivre étiré et bobiné, aimants |
| Ampoule | filament, bulbe de verre soufflé |
| Interrupteur | lame de cuivre, socle en bois |

Il manque au joueur : l'acier, le zinc, les aimants et le verre.

## Les lois (`sim/mouvement.gd`, `sim/electricite.gd`), calculées à la main

- **Ressort** : énergie = k x angle² / 2. Trois tours à 0,6 N.m/rad : 0,5 x 0,6 x 18,85² = 106,6 J. L'acier garde 146 J/kg (sigma² / 6 E rho, à 1200 MPa) : six tours à 0,6 font 426 J, donc 2,92 kg et 7,7 cm de rayon. Au-delà de 6 tours les spires se touchent et il devient 20 fois plus raide.
- **Frein** : 40 N.m à fond. Un volant de 30 cm (I = 3,97 kg.m²) à 10 rad/s, serré à moitié, s'arrête en I x 10 / 20,4 = 1,95 s.
- **Embrayage** : 10 N.m à fond. Sur 8 cm de rayon et à moitié serré : 5 / 0,08 = 62,5 N passent dans la courroie, qui tiendrait 88 N.
- **Balancier** : 2 pi racine(L / g). 25 cm : 1,003 s. 99,4 cm : 2 s, et avec 30 dents la roue fait un tour par minute. L'air et la suspension prennent 2 pi / 50 de son énergie par aller-retour, et le pivot 0,0088 N.m (3 kg, rayon 2 mm, frottement 0,15). Seul, posé à 0,15 rad, celui d'un mètre s'arrête en 69 s, celui de 25 cm en 18 s.
- **Échappement** : 30 dents de 6 cm de rayon, becs à un quart de tour l'un de l'autre, donc pivot à 6 x racine(2) = 8,5 cm du centre. Un cran = 6°. La dent tombe sur 1,2°, puis glisse de 4,8° pendant que le balancier passe 2° : elle pousse 2,4 fois son couple, à 77 % près. Posée, elle frotte (0,1). L'horloge bat à 3 ou 4° d'écart, comme une vraie. Son ressort part à 2 tours, et elle s'arrête vers 0,7 : un quart d'heure.
- **Régulateur de Porter** : cos = g (1 + M / m) / (w² L). Boules de 0,5 kg, bras de 10 cm, contrepoids de 4 kg : 0,981 à 30 rad/s et 0,862 à 32. Il commence à fermer à 0,95 et ferme tout à 0,75.
- **Machine réglée** : chargée par un frein de 4 N.m, elle ralentit de 4 % avec le régulateur, de 15 % sans.
- **Sirène** : trous x tours par seconde. 24 trous à 35 rad/s : 134 Hz.
- **Pile** : 1 V et 0,1 ohm par étage. 20 étages sur une ampoule de 6 ohms : 20 / 8 = 2,5 A, 15 V, 37,5 W, filament à 3011 K.
- **Moteur** : tension = k w et couple = k I, avec k = 0,003 x tours. 100 tours sous 20 V et 2,5 ohms : 0,3 x (20 - 0,3 w) / 2,5 = 0,03 + 0,002 w, donc 62,4 rad/s à vide. La même loi, dans l'autre sens, en fait une dynamo.

L'énergie se retrouve toute au bilan, à 1e-6 près.

## Simplifications

- Le courant revient par le bâti : un seul fil par pièce. Les fils et les interrupteurs n'ont pas de résistance. On ne peut donc brancher qu'en parallèle.
- La pile ne se recharge pas : ce qu'on lui renvoie chauffe.
- Une dent de cliquet ou d'échappement ne casse jamais.
- Toute la masse du balancier est au bout. Un vrai perd bien moins dans l'air et battrait plus longtemps seul.
- Les dents de l'échappement sont pointues des deux côtés : il marche dans les deux sens.
- La clé du ressort se tourne sans compter l'effort de la main.
- Un engrenage est assez léger pour des pivots fins. Un volant, un treuil ou une poulie gardent de gros paliers.
- Les boules du régulateur suivent la vitesse avec 0,15 s de retard. L'énergie qui les écarte, environ 1 J, est négligée.
- Le disque de la sirène ne freine pas et n'est pas poussé par le jet.
- Ressorts, balanciers, aiguilles et tout l'électrique restent dans le monde bleu quand on pose la machine dehors. Frein, embrayage, cliquet, régulateur, sirène et manettes sortent. Sans manette, un levier reste où il a été laissé : le capot est fermé.
- Une tringle ne pèse rien et ne demande pas de force.

## À écouter par Paul

La sirène et le tic-tac du balancier sont calculés, leur volume n'a été réglé qu'au jugé.
