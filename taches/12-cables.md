# 12 : un câble entre deux machines

Demande de Paul (02/01/2027) : les choses du monde bleu, « les ampoules etc. », devraient servir dans le vrai monde, avec des entrées et des sorties. Ceci en fait la première : le courant.

## Ce qu'il y a

- [x] Une pièce « Prise » au bord du plan, reliée par un fil à une dynamo, une pile, une ampoule ou un moteur.
- [x] Dehors, E sur une prise tire un câble, E sur une autre prise le branche. X le débranche. Il se paie en cuivre, à la longueur, et le cuivre revient.
- [x] Le courant passe dans les deux sens, et se partage entre toutes les machines reliées. Un câble long perd de la tension.
- [x] Dans le bleu, la réglette de la prise donne un courant d'essai, pour régler un lampadaire sans centrale.
- [x] Deux modèles : « Lampadaire » et « Centrale ». La centrale a des boules qui tiennent sa vitesse : sans elles, la tension montait trop au démarrage et grillait les lampes.
- [x] Jusqu'à 12 machines sans axe (lampadaires, relais), en plus des 4 qui tournent.

## Calculs à la main

Câble de cuivre de 2,5 mm² : 1,68e-8 / 2,5e-6 = 6,72 mΩ et 8960 x 2,5e-6 = 22,4 g par mètre. Donc 0,672 Ω et 2,24 kg pour 100 m.

Pile de 20 étages (20 V, 2 Ω), 100 m de câble, une ampoule (6 Ω) : 20 / 8,672 = 2,306 A. L'ampoule reçoit 13,84 V et 31,9 W, son filament est à 2892 K. Le câble perd 3,57 W.

Chaque machine se montre au câble comme une tension derrière une résistance. Une dynamo de constante k sur un axe d'inertie J ralentit dès qu'elle débite : sur un pas dt, c'est comme une résistance de plus, k² dt / J. Sans ce terme, un petit moteur au bout d'un câble s'affolerait.

## Simplifications

- Un seul fil : le courant revient par la terre, sans perte.
- Le courant est trouvé une fois par pas de jeu. Ce que les machines donnent sans que d'autres le reçoivent chauffe le câble : rien ne se crée.
- Le câble ne s'échauffe pas et ne fond pas, même en court-circuit entre deux grosses sources.
- Il pend et se couche sur le sol, mais ne s'accroche à rien et n'arrête personne.
- Il ne sort pas de la planète de départ. Le bateau n'en a pas. 300 m au plus.

## Pas fait

Prise d'axe (courroie entre deux machines), prise de tuyau (vapeur, eau).
