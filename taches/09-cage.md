# Tâche 09 : la cage à marteaux-pistons

## But

Demandes de Paul, le 01/01/2027 : forger dans une vue en 2D comme le monde bleu, le métal dans une cage de marteaux-pistons, en cliquant sur leurs boutons. Un mini-jeu de rythme et de chaleur, simple, où on personnalise sa pièce au maximum. Et qu'on comprenne à quoi sert chaque étape, ce qui manquait à la première forge.

Premier prototype : la cage seule, en cuivre, pour un contenant. La première forge (fiche 08) reste à côté.

## Ce que fait le joueur

Chauffer, frapper, durcir à froid, nommer. Les touches sont dans `A-JOUER.md`. Les trois étapes sont écrites en haut de l'écran avec ce qu'elles font au cuivre, et trois barres montrent ce que chaque coup change : tient la pression, chauffe vite, contient. L'écran suit la règle du monde bleu pour les textes, sans valeur chiffrée.

## D'où vient le jeu

- Rythme : la vapeur pousse un marteau avec une force constante. Son énergie ne dépend que du chemin qu'il a pour prendre de l'élan. Il remonte en 0,4 s environ : relancé à mi-course, il tape deux fois moins fort. Son cylindre s'éclaire quand il est en haut.
- À deux ou seul : frappée d'un côté, la pièce recule sur ses ressorts et emporte 30 % du coup. Prise entre deux marteaux, elle ne bouge pas.
- Chaleur : la résistance du cuivre chute avec la température (`sim/cuivre.gd`). Jaune, il s'écrase beaucoup ; rouge sombre, presque plus.
- Régularité : les bosses prennent d'abord. Il faut tourner la pièce, sinon les coins entre les marteaux restent épais et le reste devient trop mince. C'est le point le plus mince qui lâche.
- Forme : des faces nervurées dans un sens ou dans l'autre envoient 70 % du cuivre en largeur, ou en longueur.
- Durcir : à froid, le cuivre s'écrouit et tient plus. Au-delà d'une déformation de 0,35 il se fend, un peu plus à chaque coup.

## Simplifications

- L'anneau est découpé en 80 parts. Une température et une épaisseur par part. Il reste rond, le noyau en coins s'écarte avec lui.
- Chaque part s'allonge pour elle-même. Ce qui dépasse de la plus courte est coupé au scanner.
- D'une nervure à l'autre, le cuivre ondule : il se déforme deux fois plus qu'il ne s'amincit, donc il durcit plus vite. Le facteur 2 est un choix.
- La limite de 0,35 est un choix aussi : c'est celle d'un cuivre coulé et un peu oxydé. Un cuivre pur et laminé va bien plus loin.
- L'anneau brut sort tout fait, et chaud, d'un four qu'on ne voit pas. Personne dans la cage : la pièce attend sans refroidir.
- Les deux fonds sont donnés, comme à la forge.
- À l'écran, l'épaisseur est grossie 7 fois et la course des marteaux raccourcie.
- « Chauffe vite » compare le flanc offert au feu à ce qu'il y a à chauffer, cuivre et eau : c'est le calcul du monde bleu. Une pièce étroite y gagne plus qu'une pièce mince.

## Calculs à la main des tests

- Épaisseur de départ : 3 kg / (8960 x 2 pi x 0,065 x 0,17) = 4,8225 mm.
- Élan sur 9 cm à 240 m/s² : v² = 43,2. Avec 13 kg : 280,8 J. À mi-course : 140,4 J.
- Seul contre 30 kg : masse réduite 13 x 30 / 43 = 9,07 kg, donc 195,9 J.
- Quantité de mouvement d'un marteau à 6 m/s : 78 N.s, gardée. Énergie : 234 J, partagée entre les vitesses et le cuivre.
- Refroidissement à 1000 K dans la cage, par m² : air 12 x 706,9 = 8,5 kW, rayonnement 39,4 kW, noyau 75 x 670 = 50,3 kW. Total 98,1 kW pour 8960 x 0,0048225 x 420 = 18 148 J/K : 5,41 K/s.

## Fini quand

- [x] Tests : masse, énergie et quantité de mouvement gardées, valeurs à la main.
- [x] Toute la suite se joue au clavier et à la souris, de l'anneau au monde bleu.
- [ ] Paul a joué et dit si c'est bon.

STOP : Paul joue avec avant les rouleaux, la presse, le tour et la fonderie.
