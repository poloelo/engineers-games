# À JOUER

Passe 1 : une partie complète, brouillonne, du réveil à la lumière. Compter environ une heure.

## Lancer

Ouvrir le projet dans Godot 4.8 et appuyer sur F5, ou en ligne de commande : `godot --path .`

## Touches

| Touche | Effet |
|---|---|
| ZQSD, Maj | marcher, courir. Sur le bateau : Q et D tiennent la barre, Z et S poussent sur le fond avec une gaffe |
| Clic gauche | ramasser, poser, donner à ce qu'on regarde, frapper un arbre (4 coups) |
| E | se servir de ce qu'on regarde : fourneau, machine (allumer, puis lancer le volant), brouette, cale, bateau, tour, forge |
| Maj + E | éteindre la machine |
| Tab | monde bleu : régler sa machine |
| Dans le monde bleu | Clic sur un levier ou un interrupteur : le manœuvrer. Espace : pause. Maj et glisser : choisir plusieurs pièces. Ctrl+D : copier. Ctrl+Z, Ctrl+Y : annuler, refaire. R : remettre à zéro |
| B puis clic | poser sa machine dehors ou dans le bateau |
| X | démonter la machine regardée, tout est rendu |
| T maintenu | le temps des machines, de la mine et du bateau passe plus vite |
| H | rentrer à l'atelier si on est coincé |
| Échap | menu. La partie se garde seule |
| À la forge, souris | cliquer un poste y porte la plaque, clic droit : du feu à l'enclume et retour |
| F3 | valeurs chiffrées |
| F4 | voler, pour visiter vite (outil de test) |

## La forge

C'est le premier test des pièces faites à la main. L'abri de planches est à 8 m du départ. E pour s'y installer, E ou Échap pour en sortir.

1. La plaque de cuivre attend dans le feu, à gauche. Elle rougit puis jaunit. Oubliée plus d'une minute, elle fond.
2. Clic droit : sur l'enclume. Maintenir le clic lève la masse, lâcher frappe. Le cuivre s'étale et s'amincit sous le coup. Froid, il durcit et la masse rebondit : clic droit pour le remettre au feu.
3. Cliquer la forme, à droite. Tenir la plaque et pousser la souris vers le haut pour la rouler.
4. Une fois roulée, tenir le clic et suivre la couture au chalumeau : une perle dorée par morceau fermé.
5. Cliquer l'anneau bleu, donner un nom, Entrée. La pièce arrive dans le monde bleu, posée sur un feu.
6. La regarder monter en pression. Elle cède là où elle est la plus mince. Elle reste dans la bande, à côté des autres.

Le tas à gauche donne une plaque neuve. Les pièces toutes faites sont encore là : rien d'autre ne change dans la partie.

## Le monde

« Nouvelle partie » ouvre les réglages du monde : une graine (un nombre ou un mot) et cinq curseurs, relief, densité, taille des biomes, étrangeté, danger. La même graine avec les mêmes curseurs redonne le même monde.

- Six milieux : prairie, forêt géante, désert rouge à canyons, jardins suspendus, champs de lave, glaciers. Un échantillon est sur l'île de départ, les grandes étendues sont sur les terres voisines et le reste de la planète.
- Trois étages : des grottes à filon de cuivre dans les parois, le sol, et des jardins portés par des plantes-ballons, reliés aux tours par des ponts.
- Les tours rocheuses se montent par une rampe qui tourne autour. Les tests vérifient sur quatre mondes que sommets, tours, grottes et cœurs des milieux se rejoignent à pied.
- Les modèles de `monde/modeles/` et les textures de `vue/textures/` sont provisoires, faits par `outils/modeles.py`. Un fichier du même nom les remplace.
- Les parties d'avant ne se rouvrent pas : le monde a changé. Leur fichier `partie.json` n'est pas effacé.

## Finir la partie

1. Autour de l'atelier, porter du bois, des pierres et du cuivre sur les trois plateaux.
2. Tab : régler la machine. Tab encore, puis B près de la mine (la butte grise avec une rampe, à l'ouest). Les jauges disent ce qui manque.
3. Donner à la machine une bûche et deux seaux d'eau du bassin. E pour allumer, attendre la pression, E pour lancer.
4. À moins de 9 m de la roue de la pompe, une courroie se met seule. Quand l'eau a baissé, traverser le couloir et prendre le cuivre.
5. Suivre la lumière rose, jusqu'à la plage (environ 2,6 km). Construire le bateau sur la cale avec E : 20 bûches et 20 kg de cuivre.
6. Poser une machine dans le bateau (B en le regardant), la charger, la lancer, monter avec E.
7. Aller s'échouer sur le rocher, descendre avec E, puis E au pied de la tour.

## À essayer

- Une machine trop petite devant la mine : l'eau remonte.
- Un feu plus fort ou un plus gros cylindre dans le bateau : la traversée passe de 5,6 à 4 minutes.
- Partir sans bois, puis tenir T : on dérive jusqu'à la plage.
- Charger trop de pierres : le bateau coule, et tout revient sur la plage.
- Dans le monde bleu : changer la machine à la souris. Il n'y a pas de tringlerie libre : une bielle relie un piston à un axe, c'est tout.

## Choix faits à ta place

- La machine qu'on pose est le plan du monde bleu, sans son puits, sa pompe, son treuil, sa lampe, son marteau ni sa chute d'eau. Les freins, les ressorts, les balanciers et l'électricité restent aussi dans le bleu. Elle entraîne la charge par le trou d'axe s'il y en a un, sinon par le volant.
- Ce qui tourne lourd se paie en pierre, ce qui tient la pression en cuivre, le reste en bois.
- Dehors, le bois et l'eau descendent seuls dans la machine. Sans eau, le foyer se ferme : elle n'éclate pas à sec.
- Un arbre donne 4 bûches de 10 kg. Une charge ralentit, la brouette porte 150 kg.
- Il y a deux dépôts, un à l'atelier et un sur la plage. Ils ne partagent rien.
- La mine est une butte posée sur le terrain, pour ne pas creuser l'île.
- Il faut du cuivre de la mine ou d'une grotte pour le bateau : la surface n'en donne que 16 kg.
- Le bateau jette l'ancre quand on descend. Rien ne se perd en mer : tout revient sur la plage.
- « Nouvelle partie » garde le plan du monde bleu.
- Une machine éteinte, froide et arrêtée n'est plus calculée. Elle reprend dès qu'on y touche.

## Défauts connus

- Forge : la plaque en cours n'est pas gardée si on quitte le jeu, seules les pièces nommées le sont. On ne peut pas encore jeter une pièce de la bande.
- Forge : le métal reste à plat sous le marteau, il ne se voile pas, et il n'y a qu'une forme, le tube fermé par deux fonds.
- Forge : les sons sont fabriqués par calcul et n'ont pas été écoutés.

- La lave ne brûle pas et le froid ne fait rien : les milieux dangereux ne le sont encore qu'à l'œil et par leur relief.
- Pas de rivières : l'eau n'existe qu'au niveau de la mer, et dans le lac de la forêt.
- Les arbres du décor ne se coupent pas, seulement ceux près de l'atelier et de la plage.
- La fluidité sur une vraie carte graphique n'a pas été mesurée (1 à 2,5 millions de triangles, 600 à 1000 appels de dessin par image).
- Allumée, la machine d'exemple met 3 min 20 à monter en pression (50 s avec T), et rien ne dit d'attendre.
- La marche jusqu'à la plage est longue et vide, environ 7 minutes en courant.
- Rien n'explique la cale ou B : c'est peut-être trop caché.
- Ce qu'on pose ne roule pas et ne s'empile pas. La mer n'a pas de vagues.
- Après un rechargement, une machine repart avec son eau, sa chaleur et sa vitesse, mais la vapeur en route dans les cylindres est perdue.
- Les sons des gestes sont pauvres, et aucun son n'a été écouté, seulement calculé.
- La partie automatique (trois parties à la fois) prend 3 min 10, un peu plus que les 3 minutes visées.
- Le robot de test saute les longues marches : la durée d'une heure est une estimation.

## Questions

1. La marche vers la plage : garder, ou rapprocher la mine et l'atelier ?
2. Devine-t-on seul qu'il faut une machine devant la mine ?
3. Les attentes (chauffer, pomper, traverser) sont-elles agréables avec T, ou trop longues ?
4. Le bateau est-il plaisant à barrer ?
5. Qu'est-ce qui manque le plus avant la passe 2 ?

## Partie automatique

`godot --headless --path . --script res://tests/partie_auto.gd` joue trois parties, avec trois machines différentes, et dit où ça bloque.
