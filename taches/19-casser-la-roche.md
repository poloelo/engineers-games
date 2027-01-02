# 19 : casser la roche, de la pioche à la foreuse

Paul, 02/01/2027 : casser la pierre est lent, et c'est bien, car on a envie d'une machine. Les fissures ne sont pas logiques. Il veut de gros rochers, du minerai le long des murs des mines, et des machines qui cassent plus vite : des marteaux, et une toupie.

- [x] La pioche : la fente suit l'endroit frappé et repart de là où elle est déjà ouverte.
- [x] Trois gros rochers d'environ 50 tonnes, avec une veine de cuivre qui court dedans.
- [x] Du minerai le long des parois des grottes, et un bouchon de roche à percer devant la salle.
- [x] Monde bleu : la toupie et le marteau, debout ou couché, chacun avec sa pierre d'essai. Le banc d'essai dit les kilos par minute et la force des coups.
- [x] Deux modèles : la foreuse et le chariot à marteau.
- [x] Dehors : la toupie creuse la vraie roche, qui tombe en tas de cailloux. Le marteau la fend en gros morceaux.
- [x] Une machine posée sans roues garde aussi ses toupies et ses marteaux.

- [x] L'ancienne mine du départ est retirée, avec sa pompe et sa courroie (Paul, 02/01/2027 : « un asset littéralement rectangulaire où tu dois passer dans l'eau, mais j'y arrive pas »). Une mare à trente mètres du départ donne l'eau. La loi de la galerie noyée reste dans l'historique, au commit 3610712, si une grotte se remplit d'eau un jour.

## Calculs à la main

**Ce que coûte un caillou.** Un caillou de 12 cm a 6 x 0,12² m² de faces, chacune partagée avec son voisin : 3 / 0,12 = 25 m² par m³. À 1600 J/m², cela fait 40 000 J par m³, soit 16 J par kilo.

**La toupie.** Appuyée à 500 N, rayon 0,2 m : 0,5 x 500 x 0,2 = 50 N.m. Part utile : 2/3 x (500 - 120) / 500 = 0,507.
À 8 rad/s : 400 W, dont 203 W arrachent. 203 / 16 = 12,7 kg par seconde, soit 760 kg par minute, roues débrayées. Dehors, contre le rocher et roues embrayées, le moteur ralentit de moitié : 397 mesurés.

**La pioche.** 165 J, dont 100 s'écrasent sur un gros rocher : 65 J restent. 450 coups dans les fentes les plus mûres de trois gros rochers : 0,9 kg par coup, soit 36 kg par minute à 40 coups.
La foreuse va donc onze fois plus vite. Sur un bloc d'un mètre, sans ces 100 J perdus, la pioche fait 46 kg par coup : elle y reste le bon outil.

**Le marteau.** 240 kg lancés sur 12 cm : 240 x 9,81 x 0,12 = 283 J, dont 183 restent. Près de trois pioches par coup, et 97 coups par minute. Dehors, le premier gros morceau tombe après 165 coups, en 1 min 40, toujours au même endroit. Ensuite tout vient plus vite, car la fente est ouverte.

## Ce qui change ailleurs

- `sim/axes.gd` : la chaleur d'un pneu ou d'un disque ne peut plus devenir négative. Un essai de montage en perdait un millionième de joule.
- `monde/chariot.gd` : le nez bas, un chariot freiné glissait de 5 mm par seconde. La part du sol qui pousse le long du châssis est maintenant comptée.
- Une machine qui travaille de l'avant porte son bois et son eau derrière le conducteur.

## Simplifications

- La toupie aplatit le morceau qu'elle touche, même à côté d'elle. La masse et le travail sont justes, la forme du trou est à peu près.
- Ressort rentré à fond, un patin du bras prend le reste de la poussée : les dents ne reçoivent jamais plus que le ressort.
- Sur la terre ou la montagne, elle frotte sans creuser.
- Les dents ne s'usent pas encore. Elles sont en cuivre : ce sera une raison de vouloir du fer.
- Le recul d'un marteau couché n'est pas senti.
- Un tas va jusqu'à 180 kg, puis un autre commence à côté.

## Ce qui reste faible

- Moteur embrayé contre le rocher, le marteau ne donne qu'un coup sur deux, ou cale s'il est plus lourd. S'arrêter (S) lui rend tout le moteur.
- Le marteau ne frappe qu'à un endroit : pour le déplacer, il faut bouger le chariot.
- Ramasser cent kilos de cailloux prend sept allers-retours. C'est le chantier du transport.
