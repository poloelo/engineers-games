# Idées

Hors de la tâche en cours. À trier avec Paul.

- Lancer un objet, au lieu de seulement le poser.
- Lave qui brûle et qui chauffe une chaudière, froid qui fige l'eau : la sim sait déjà chauffer un récipient.
- Escalade, comme autre façon de monter que les rampes.
- Couper les arbres des autres milieux : troncs plus gros, bois plus dur ou creux.
- Fendre un rondin dans la longueur, avec des coins.
- Assembler son outil : une tête et un manche, qui s'usent et se réparent.
- Levier, coins et corde, pour bouger ce que deux bras ne soulèvent pas.
- Un arbre qui tombe sur le joueur lui fait mal.
- Une roue à eau dans une rivière, et un courant qui pousse les bateaux.
- Des geysers dans les sources chaudes, poussés par une vraie pression.
- Forge : pinces visibles, soufflet à actionner, tremper dans l'eau pour garder l'écrouissage.
- Forge : plaque qui se voile, plis, plusieurs plaques brasées ensemble, tôle épaisse de départ à choisir.
- Jeter ou renommer une pièce forgée, et la refaire à partir de sa fiche (v2, v3).
- Monde bleu : vis sans fin (gros rapport, ne se laisse pas entraîner à l'envers), soufflet pour attiser un foyer, ventilateur.
- Monde bleu : électroaimant qui attire une masse, donc relais, sonnette et télégraphe. Branchement en série.
- Ressorts, balanciers et aiguilles dehors.
- Idée de Paul : une machine du monde bleu devient une boîte fermée. On sait ce qu'elle mange (bois, eau) et ce qu'elle donne sur son axe, selon la charge. Dehors, le jeu lit ces mesures au lieu de tout calculer. Elle entraînerait un marteau-pilon, un laminoir, une pompe.
- Une fusée fabriquée par le joueur pour aller sur les autres planètes, à la place du vol de test.
- Air toxique, acide et froid qui agissent vraiment, et un équipement à fabriquer pour les supporter.
- Des planètes qui tournent autour d'une autre, avec des jours de durées différentes.
- Cage : rouleaux pour étirer, presse pour former un fond, tour pour finir, fonderie pour choisir la masse de l'anneau.
- Cage : faces de marteaux à changer (étroite, plate, pour resserrer un col), frappe enregistrée et rejouée par une came.
- Monde bleu : accélérer le temps en attendant la pression.
- Monde bleu en volume : renvoi d'angle, pour des axes dans les autres directions. Pièces qui se cognent au lieu de se traverser.
- Dehors, lire la carte du banc d'essai (`sim/carte_moteur.gd`) au lieu de calculer la machine pas à pas. L'eau, le bois, la chaudière et l'élan resteraient calculés, pour que l'énergie reste juste.
- Banc d'essai pour les roues à eau et les moteurs à pile.
- La boîte : des prises d'axe et de tuyau au bord du plan, et des courroies ou des tuyaux entre deux machines posées. La prise de fil est faite (fiche 12).
- Arracher un arbre entier avec le treuil, ou aider la hache en tirant pendant la coupe. Poulies de renvoi accrochées à un arbre. Hisser une charge.
- Un câble qui chauffe et fond quand trop de courant y passe, et des sections à choisir. Des poteaux pour le tenir en l'air.
- Chariot : marche arrière et boîte de vitesses montées par le joueur (pignon intermédiaire, deux embrayages), crochet d'attelage fixe, remorque, plateau qui bascule pour décharger, lever du râteau fait par la machine, herse qui creuse, sol mou où l'on s'enfonce.

## Situations où une machine sert, sans voiture ni récolte (Paul, 02/01/2027)

Principe : un lieu pose un problème, le jeu ne dit jamais quelle machine construire, et on peut toujours faire sans.

- Ascenseur de falaise : treuil, contrepoids, frein.
- Canyon : pont levant, ou nacelle tirée par un câble.
- Grotte noyée : une pompe tourne pendant qu'on explore.
- Phare qui s'allume seul chaque soir (Paul aime l'idée) : horloge posée dehors et remontée à la main, came sur un axe lent qui actionne un interrupteur, pile. Il faut le jour et la nuit, essayés puis rangés.
- Porte ancienne qui s'ouvre à une vitesse précise, ou à un rythme.
- Défis : lancer un rocher, sonner une cloche de loin, jouer une mélodie aux sifflets.
- Planète de glace : abri chauffé. Planète toxique : abri ventilé. En pause avec les planètes.

## Tout réagit avec tout (Paul, 02/01/2027, 14:17)

Idées de Paul :

- Des gobelins, différents selon le milieu. Certains portent une flasque d'essence : on la récupère intacte pour son réservoir, ou on la fait éclater d'une flèche.
- Un arc, un fusil, une grenade, des véhicules armés, mais inventés par le joueur à partir de matières et de pièces, jamais donnés tout faits.
- Une coque trop frappée à la forge fait plus d'éclats : la fabrication change l'effet.
- De la poudre et d'autres métaux dans le monde bleu.
- De l'hélium, des gaz inflammables, de la radiation. Bien plus tard, des choses qui n'existent pas chez nous, comme des trous noirs.

Idées de Claude dans le même esprit, pas validées :

- Une coque cède là où elle est mince, durcie ou fendue (`sim/ebauche.gd` garde déjà tout cela) : le nombre d'éclats en découle. Ouverte d'un côté et solide, c'est un canon.
- Arc : une lame de bois qui plie, sa force vient de son épaisseur et de son essence.
- Gobelins qui volent des pièces et vont vers le bruit.
- Gaz des marais : ballon, carburant, coup de grisou dans une grotte si l'on entre avec une flamme. Hélium : porte un peu moins, ne brûle pas.
- Orage : la foudre frappe ce qui est haut et en métal. Le vent porte un cerf-volant ou fait tourner une éolienne, la pluie éteint un feu et remplit une cuve.
- Roche radioactive : luit la nuit, chauffe sans feu ni air, blesse qui reste à côté.
- Animaux : tirer une charrette, laine contre le froid, peur d'un sifflet à vapeur.

## Cultiver et élever, avec des machines (Paul, 02/01/2027, 15:07)

Une autre partie du monde, pour plus tard, mêlée à l'ingénierie :

- **Irriguer** : des tuyaux, une pression à tenir jusqu'au bout du champ, et une eau qui ne doit plus être chaude en arrivant.
- **Les bons engrais** au bon endroit : cela rejoint la chimie.
- **Apprendre les bases de la permaculture** en jouant, assez poussé : ce qui pousse bien ensemble, ce qui nourrit le sol.
- **Élever** des abeilles, des poules, du bétail. Les renards attaquent les poules la nuit.

Idées de Claude, pas validées :

- Une pompe, un tuyau et un robinet existent déjà dans le bleu : il manque une sortie d'eau qui arrose dehors, et un sol qui garde l'eau.
- Un poulailler qui se ferme seul le soir, avec l'horloge ou une cellule : la première machine qui protège quelque chose.
- L'eau de la chaudière passe d'abord dans un serpentin, chauffe une serre, et arrive tiède aux plantes.

## Une grotte noyée à pomper (Claude, pas validé)

L'ancienne mine le faisait, sans qu'on comprenne quoi faire. À reprendre seulement si l'on voit le minerai sous l'eau claire depuis l'entrée, et l'eau qui baisse dès que la pompe tourne.

## Génération du monde, à reprendre après le passage de la roche (Paul, 02/01/2027, 14:28)

- Elle n'est pas parfaite, il a deux ou trois remarques à donner.
- Peut-être un monde de départ plus petit, une planète plus petite, avec des options de création à revoir.
- La première grotte est à 580 m du départ dans certains mondes, à 2 080 m dans d'autres, et la rivière la plus proche à 350 m au moins. À rapprocher et à garantir.
