# À JOUER

Passe 1 : une partie complète, brouillonne, du réveil à la lumière. Compter environ une heure.

## Lancer

Ouvrir le projet dans Godot 4.8 et appuyer sur F5, ou en ligne de commande : `godot --path .`

## Touches

| Touche | Effet |
|---|---|
| ZQSD, Maj | marcher, courir. Sur le bateau : Q et D tiennent la barre, Z et S poussent sur le fond avec une gaffe |
| Clic gauche, mains vides | ramasser, poser, donner à ce qu'on regarde |
| 1, 2, molette | hache, pioche, mains |
| Clic gauche, outil en main | tenir pour lever, lâcher pour frapper. Plus on lève, plus ça tape |
| E | prendre un outil, saisir ou lâcher un rondin ou un morceau de roche, vider le sac sur un plateau ; se servir de ce qu'on regarde : machine (allumer, puis lancer le volant), cale, bateau, tour, forge, cage à marteaux |
| Maj + E | éteindre la machine |
| Tab | monde bleu : régler sa machine |
| Monde bleu en 3D | Glisser dans le vide : tourner autour. Clic droit et glisser : déplacer la vue. Molette : zoom. Molette en tenant une pièce, ou Page haut et Page bas : la pousser au fond ou la ramener. V : feuille à plat |
| Banc d'essai | Bouton du monde bleu : la puissance de la machine selon sa vitesse. Un bouton par ciel. La courbe se refait quand on change une pièce |
| Câble | Dehors, E sur une prise : tirer un câble. E sur la prise d'une autre machine : le brancher, payé en cuivre. X : le débrancher, ou le lâcher. Essayer les modèles « Centrale » et « Lampadaire » |
| Treuil | Dehors, E sur le crochet du treuil, puis E sur un tronc abattu ou un rocher détaché. Serrer l'embrayage à sa manette : la machine le traîne. X sur ce qu'on traîne : décrocher. Essayer le modèle « Treuil à vapeur » |
| Chariot | Modèle « Chariot à vapeur », posé dehors avec B. Lui donner du bois et de l'eau, E : allumer, attendre la pression (T), E : lancer le volant. E sur le plancher derrière : monter. Z : partir, S : s'arrêter, Q et D : tourner, E en regardant ailleurs que la machine : descendre |
| Râteau | Modèle « Tracteur à râteau », lancé comme le chariot. En conduisant, R : baisser ou lever le râteau. Baissé, il pousse en tas les bûches et les pierres détachées |
| Plateau | Modèle « Chariot à plateau », lancé comme le chariot. À pied, E sur la manette de la rampe pour la baisser. E sur le crochet du treuil, puis E sur un tronc abattu derrière, et E sur la manette de l'embrayage du treuil : il monte tout seul. Le lâcher, X sur le tronc pour le décrocher, lever la rampe, et rouler |
| Dans le monde bleu | Clic sur un levier ou un interrupteur : le manœuvrer. Espace : pause. Maj et glisser : choisir plusieurs pièces. Ctrl+D : copier. Ctrl+Z, Ctrl+Y : annuler, refaire. R : remettre à zéro |
| B puis clic | poser sa machine dehors ou dans le bateau. Dehors, elle prend ce qui traîne à moins de 15 m, et le sac |
| X | démonter la machine regardée, tout est rendu, par terre ou au dépôt de la plage |
| T maintenu | le temps des machines, de la mine et du bateau passe plus vite |
| H | rentrer au départ si on est coincé |
| Échap | menu. La partie se garde seule |
| À la forge, souris | cliquer un poste y porte la plaque, clic droit : du feu à l'enclume et retour |
| À la cage à marteaux | Flèches ou ZQSD : un marteau chacune. Clic sur un marteau : pareil ; clic droit : avec celui d'en face. Espace maintenu : feu. F maintenu : eau. A, E ou molette : tourner. V : étaler en large ou en long. R : refondre. Entrée : terminer. Échap : partir |

## Ce qu'il y a au départ

Regarder une chose donne son nom et la touche qui s'en sert.

On se réveille devant l'atelier, les mains vides.

- L'atelier : la forge sous son abri, la cage à marteaux, la hache dans son billot et la pioche plantée à côté.
- La mine noyée, avec deux seaux au pied de sa rampe.
- Des arbres à couper et neuf blocs de roche à casser, dont trois tachés de vert, qui cachent du cuivre.

Rien d'autre : pas de réserve, pas de brouette, une feuille bleue vide et aucune pièce forgée dans une autre partie. Ce qu'on amène par terre, à moins de 15 m, paie la machine (B).

## Le menu

- « Nouvelle partie » part de zéro, comme pour un joueur : F1, F3 et F4 n'y font rien. D'abord le personnage (nom, allure, tenue), puis le monde. Chaque partie a son fichier, dans « Parties ». L'ancienne partie unique y est reprise, sans être effacée.
- « Partie en dev » : un clic, sans question. Le dernier personnage, un monde au hasard, la hache et la pioche en main, la réserve de la plage pleine et le panneau F1 ouvert. Ce bouton n'existe que quand le jeu est lancé depuis Godot.
- Chaque partie garde son mode. Dans la liste, celles de dev portent « dev ». Les parties d'avant gardent leurs outils de dev.
- Supprimer une partie la met à la corbeille du système.
- Le personnage se change aussi en cours de partie. On voit sa manche et son gant quand il porte quelque chose, et son ombre.
- Il vient de `outils/personnage.py`. Un autre modèle le remplace s'il garde les noms de ses morceaux.

## Le mode dev

Il existe quand on lance le jeu depuis Godot, jamais dans un jeu exporté (sauf avec `-- --dev`). Il n'est là que dans une « Partie en dev ».

| Touche | Effet |
|---|---|
| F1 | le panneau. Un clic dans le monde rend la souris au jeu, F1 la reprend, encore F1 ferme |
| F2 | capture, avec un fichier .txt qui dit où et dans quel monde |
| F3 | valeurs chiffrées de la simulation |
| F4 | voler. Maj : 5 fois plus vite. Page haut et Page bas : régler la vitesse |

- Aller : cliquer sur la carte, ou choisir un biome, une autre planète ou un lieu. Le même bouton encore : le suivant.
- Monde : changer de graine ou de curseurs en restant sur place, régler l'heure et la vitesse du temps. L'essai va dans une partie à part.
- Moi : voler, voir son personnage, se donner des objets, la hache et la pioche, poser un filon ou un arbre devant soi, remplir le dépôt de la plage. Une machine devant moi : chariot, râteau, plateau, treuil ou centrale, déjà chaude, avec ses troncs à ramasser. La suivante la remplace.
- Mesures : images par seconde, accrocs, temps de chargement. « Copier cet endroit » donne une ligne à coller dans le chat ou dans la case en dessous : elle ramène au même point du même monde.

## La cage à marteaux

C'est le nouveau prototype à essayer : le grand cadre de fer, juste à droite de la forge. E pour s'y installer. En dev, F1 puis « Forge » y mène.

1. L'anneau de cuivre est déjà chaud. Frapper par deux, haut et bas, puis gauche et droite. Laisser remonter les marteaux : relancés trop tôt, ils tapent moins fort.
2. Tourner la pièce entre les coups, pour l'amincir partout pareil. À droite, trois barres disent ce que chaque coup change.
3. Quand elle devient rouge sombre, tenir Espace pour la remettre au feu. Trop longtemps, elle fond.
4. « Modèle » dessine une forme à viser en pointillé. Ou frapper librement.
5. Pour finir, tenir F pour la refroidir et donner quelques coups à froid : elle tient plus de pression. Trop de coups et elle se fend.
6. Entrée, un nom, Entrée : elle arrive dans le monde bleu, sur un feu. Tab ramène à la cage, avec un anneau neuf s'il reste du cuivre (voir La forge).

## La forge

C'est le premier test des pièces faites à la main. L'abri de planches est à 8 m du départ. E pour s'y installer, E ou Échap pour en sortir.

1. La plaque de cuivre attend dans le feu, à gauche. Elle rougit puis jaunit. Oubliée plus d'une minute, elle fond.
2. Clic droit : sur l'enclume. Une ligne en bas de l'écran rappelle toujours le geste du moment. Maintenir le clic lève la masse, lâcher frappe. Le cuivre s'étale et s'amincit sous le coup. Froid, il durcit et la masse rebondit : clic droit pour le remettre au feu.
3. Cliquer la forme, à droite. Tenir la plaque et pousser la souris vers le haut pour la rouler.
4. Une fois roulée, tenir le clic et suivre la couture au chalumeau : une perle dorée par morceau fermé.
5. Cliquer l'anneau bleu, donner un nom, Entrée. La pièce arrive dans le monde bleu, posée sur un feu.
6. La regarder monter en pression. Elle cède là où elle est la plus mince. Elle reste dans la bande, à côté des autres.

Le tas à gauche refond la plaque, sans rien coûter. La première est donnée. Ensuite, chaque pièce finie emporte son cuivre (2 kg à la forge, 3 kg à la cage) : casse un filon à la pioche, pose les morceaux devant l'atelier ou garde-les dans ton sac, et reviens. En dev, F1, « Moi », « Filon devant moi ». Les pièces toutes faites sont encore là : rien d'autre ne change dans la partie.

## Le monde

« Nouvelle partie » ouvre les réglages du monde : une graine (un nombre ou un mot) et cinq curseurs, relief, densité, taille des biomes, étrangeté, danger. En dessous, une section par planète : taille, gravité, relief, et la brume de la toxique. La même graine avec les mêmes curseurs redonne le même monde.

- La première planète est surtout faite de milieux classiques : prairie, forêt, désert rouge à canyons, montagnes et neige, côtes, un peu de marais. Sur l'île, la prairie couvre plus de la moitié des terres. Les milieux bizarres (jardins suspendus, champignons géants, sel, sources chaudes, corail sec) sont de petites poches, environ 1 % de l'île chacun, pas tous présents dans chaque monde. Le curseur étrangeté règle leur nombre et leur taille. Des chaînes de collines et de falaises enferment des plaines.
- Trois autres planètes, visibles au nord-ouest dans le ciel du départ : feu (1 800 km, mers de lave, volcans avec leur lac), toxique (3 000 km, brume, marais acides, champignons géants) et glace (1 000 km, petite, gravité six fois plus faible, montagnes de plusieurs kilomètres). On y va avec F4, en visant la planète et en gardant W ; Maj va cinq fois plus vite. Sans Maj, compter une minute environ. La vitesse baisse toute seule à l'approche, puis F4 pour se poser. La partie se sauvegarde aussi là-bas, et H ramène au départ.
- Trois étages : des grottes à filon de cuivre dans les parois, le sol, et des jardins portés par des plantes-ballons, reliés aux tours par des ponts.
- Les rivières suivent la pente jusqu'à la mer. Elles se passent à gué. Le seau s'y remplit, comme dans la mer et dans le creux de la mine.
- Espace : sauter. Le chapeau d'un champignon fait rebondir, un peu moins haut à chaque fois.
- Les tours rocheuses se montent par une rampe qui tourne autour. Les tests vérifient sur quatre mondes que sommets, tours, grottes et cœurs des milieux se rejoignent à pied.
- Les modèles de `monde/modeles/` et les textures de `vue/textures/` sont provisoires, faits par `outils/modeles.py`. Un fichier du même nom les remplace.
- Les parties d'avant ne se rouvrent pas : le monde a changé. Leur fichier `partie.json` n'est pas effacé.

## Casser la roche

1. À la pioche, sur un gros rocher : frapper plusieurs fois au même endroit, suivre la fente. C'est possible, et très long.
2. Tab, « Modèles », « Foreuse » : la toupie tourne contre une pierre d'essai. Tirer son ressort : trop peu, elle glisse, trop fort, elle cale. « Banc d'essai » dit combien de kilos par minute.
3. Dehors, B pour la poser, devant un gros rocher. E pour allumer, lancer et monter. R baisse la toupie, Z avance jusqu'à la roche. Les cailloux tombent en tas : E en prend une charge.
4. Le « Chariot à marteau » : avancer contre le rocher, puis S. Le marteau tape tout seul, et de gros morceaux finissent par tomber.

Pour essayer tout de suite : F1, « Moi », « Foreuse » ou « Chariot à marteau ».

## Finir la partie

1. Prendre la hache et la pioche. Abattre un arbre, le débiter, casser un bloc de roche et un bloc taché de vert, et amener les morceaux près de la mine (la butte grise avec une rampe, à l'ouest).
2. Tab : régler la machine. Tab encore, puis B au milieu des morceaux. Les jauges disent ce qui manque. Il faut environ 100 kg de pierre, 15 kg de bois et 5 kg de cuivre.
3. Donner à la machine un rondin et deux seaux d'eau. Les seaux sont au pied de la rampe, l'eau est dans la mine. E pour allumer, attendre la pression, E pour lancer.
4. À moins de 9 m de la roue de la pompe, une courroie se met seule. Quand l'eau a baissé, traverser le couloir et prendre le cuivre.
5. Suivre la lumière rose, jusqu'à la plage (environ 2,6 km). Construire le bateau sur la cale avec E : 20 bûches et 20 kg de cuivre.
6. Poser une machine dans le bateau (B en le regardant), la charger, la lancer, monter avec E.
7. Aller s'échouer sur le rocher, descendre avec E, puis E au pied de la tour.

## À essayer

- Prendre la hache et la pioche posées devant soi au réveil. Entailler un arbre d'un côté : il tombe de ce côté-là.
- Abattre un arbre en haut d'une pente, puis le débiter là où il s'arrête.
- Saisir un tronc trop lourd par un bout : il se traîne. Coupé plus court, il se porte.
- Frapper un bloc dans ses fentes sombres, puis n'importe où : les fentes demandent bien moins de coups.
- Les blocs tachés de vert cachent du cuivre. Les petits morceaux vont dans le sac (25 kg), les gros se portent.
- Une machine trop petite devant la mine : l'eau remonte.
- Un feu plus fort ou un plus gros cylindre dans le bateau : la traversée passe de 5,6 à 4 minutes.
- Partir sans bois, puis tenir T : on dérive jusqu'à la plage.
- Charger trop de pierres : le bateau coule, et tout revient sur la plage.
- Dans le monde bleu : changer la machine à la souris. Il n'y a pas de tringlerie libre : une bielle relie un piston à un axe, c'est tout.

## Choix faits à ta place

- La machine qu'on pose est le plan du monde bleu, sans son puits, sa pompe, le poids de son treuil ni sa chute d'eau. Les ressorts, les balanciers et les aiguilles restent aussi dans le bleu. Pile, dynamo, ampoule, lampe et interrupteur sortent. Un frein, un embrayage ou un robinet se manœuvre dehors avec E, s'il est relié à une manette. Elle entraîne la charge par le trou d'axe s'il y en a un, sinon par le volant.
- Ce qui tourne lourd se paie en pierre, ce qui tient la pression en cuivre, le reste en bois.
- Dehors, le bois et l'eau descendent seuls dans la machine. Sans eau, le foyer se ferme : elle n'éclate pas à sec.
- Un arbre donne son propre poids de bois, moins les copeaux. Une charge ralentit.
- La hache et la pioche sont données toutes faites. Les assembler, tête et manche, viendra après.
- Deux bras soulèvent 49 kg. Au-delà, on traîne ou on fait rouler.
- Le sol ne se creuse pas : on casse des blocs posés dessus. Neuf blocs sont placés près du départ, d'autres remplacent des rochers de la prairie.
- Un tronc en mouvement traverse le joueur sans lui faire mal. Immobile et lourd, il redevient solide : on peut monter dessus.
- Le départ est vidé de ses vieux objets : table, fourneau, casserole, pierres, fontaine, plateaux, bassin, brouette, et les pierres et le cuivre semés par terre. Il reste la forge, la mine, les outils, les arbres et les blocs.
- Plus de dépôt au départ : une machine se bâtit avec ce qui traîne autour d'elle, au kilo près. Compte ce que deux bras soulèvent, ou qui ne se casse plus. Ce qui reste d'un morceau entamé est posé à côté.
- Le seul dépôt est celui de la plage, pour le bateau. Mine, cale, bateau et tour n'ont pas été touchés, sauf le bassin de la plage : on puise dans la mer.
- Une partie commencée avant ce nettoyage perd ce qu'il y avait sur les plateaux du départ et dans la brouette. Mieux vaut en commencer une neuve.
- La mine est une butte posée sur le terrain, pour ne pas creuser l'île.
- Un filon de surface donne environ 60 kg de cuivre : avec la pioche, la mine et les grottes ne sont plus obligatoires pour le bateau.
- Le bateau jette l'ancre quand on descend. Rien ne se perd en mer : tout revient sur la plage.
- « Nouvelle partie » garde le plan du monde bleu.
- Une machine éteinte, froide et arrêtée n'est plus calculée. Elle reprend dès qu'on y touche.

## Défauts connus

- La nuit du mode dev est approximative : les feuillages y restent trop clairs, car le jeu n'a pas encore de nuit.
- Le personnage ne bouge pas les jambes. On ne le voit qu'au menu, par son ombre, et en mode dev.
- Forge : la plaque en cours n'est pas gardée si on quitte le jeu, seules les pièces nommées le sont. On ne peut pas encore jeter une pièce de la bande.
- Forge : le métal reste à plat sous le marteau, il ne se voile pas, et il n'y a qu'une forme, le tube fermé par deux fonds.
- Cage à marteaux : une pièce solide met jusqu'à deux minutes à éclater dans le monde bleu, une pièce mince bien moins. Une seule forme, le tube. La pièce en cours n'est pas gardée si on quitte le jeu.
- Forge et cage : les sons sont fabriqués par calcul et n'ont pas été écoutés.
- La lave ne brûle pas et le froid ne fait rien : les milieux dangereux ne le sont encore qu'à l'œil et par leur relief.
- Seuls les trois arbres de la prairie se coupent, et seuls ses rochers se cassent. Les autres milieux attendent.
- Une seule main tient le manche, et le feuillage disparaît d'un coup quand les branches cassent.
- Un rondin ne se fend pas dans la longueur, et on ne taille rien.
- Les planètes ne bougent pas et n'attirent qu'une à la fois. Leur air, leur acide et leur froid sont sans danger. On n'y va qu'avec le vol de test, pas encore avec une machine.
- Les rivières n'entraînent ni le joueur ni les objets : leur courant ne se voit qu'à la surface. Créer un monde prend environ cinq secondes.
- Dans de rares mondes, la rampe d'une tour est trop étroite pour monter (une tour sur douze mondes essayés).
- La fluidité sur une vraie carte graphique n'a pas été mesurée (1 à 2,5 millions de triangles, 600 à 1000 appels de dessin par image).
- Allumée, la machine d'exemple met 3 min 20 à monter en pression (50 s avec T), et rien ne dit d'attendre.
- La casserole était la première leçon sur la vapeur. Plus rien ne la remplace dehors.
- Sans brouette, tout se porte par 49 kg au plus. La première machine demande plusieurs allers-retours.
- La marche jusqu'à la plage est longue et vide, environ 7 minutes en courant.
- Ce qu'on pose ne roule pas et ne s'empile pas. La mer n'a pas de vagues.
- Après un rechargement, une machine repart avec son eau, sa chaleur et sa vitesse, mais la vapeur en route dans les cylindres est perdue.
- Les sons des gestes sont pauvres, et aucun son n'a été écouté, seulement calculé.
- La partie automatique (trois parties à la fois) est plus longue qu'avant : le robot casse la roche à la pioche. 8 min 30 mesurées sur une machine de 4 cœurs, pour 3 minutes visées.
- Le robot de test saute les longues marches : la durée d'une heure est une estimation.

## Questions

0. Abattre et casser : est-ce amusant en soi ? Trop de coups, pas assez ? Le bruit est-il juste ?
1. La marche vers la plage : garder, ou rapprocher la mine et le départ ?
2. Devine-t-on seul qu'il faut une machine devant la mine ?
3. Les attentes (chauffer, pomper, traverser) sont-elles agréables avec T, ou trop longues ?
4. Le bateau est-il plaisant à barrer ?
5. Qu'est-ce qui manque le plus avant la passe 2 ?

## Partie automatique

`godot --headless --path . --script res://tests/partie_auto.gd` joue trois parties, avec trois machines différentes, et dit où ça bloque.
