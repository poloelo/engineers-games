# DESIGN

## Le jeu en une phrase

On te lâche dans un monde avec presque rien et un objectif absurde, comme « parcours 1000 km » : à toi de comprendre comment construire la machine qui y arrive.

## Le pitch

Un ingénieur touche un truc quantique qu'il n'aurait pas dû toucher. Boum : téléporté très loin, hors de la Voie lactée. Il se réveille sur une planète inconnue qui ressemble à la Terre, et il doit tout redécouvrir. Les techs du début sont simples, celles de la fin sont dingues.

## Ce qu'on veut ressentir

- « Ah mais oui ! » quand on comprend pourquoi ça marche.
- L'envie de tout tester, même sans but.
- Un ingénieur fait bouillir de l'eau et en tire une machine en une heure. Un débutant s'amuse dix heures sans y arriver, et ça lui va.

## Le monde

- On arrive à mains nues dans une plaine d'herbe, sur une grande île dominée par une montagne.
- L'île est posée sur une planète entière et jouable. Du sommet, puis en bateau ou en avion, on découvre d'autres terres.
- Taille visée : 1000 km de tour (rayon d'environ 159 km), gravité normale. Parcourir 1000 km, c'est donc faire le tour du monde et revenir chez soi.
- Chaque terre a une raison d'y aller : une nouvelle matière ou un phénomène nouveau. Pas de terre vide.

## La boucle

1. On avance jusqu'à un obstacle : rivière, pente, froid, mer, distance.
2. On bricole avec ce qu'on a.
3. On passe, et on découvre une nouvelle matière.
4. Elle donne des idées, et les anciennes machines peuvent devenir meilleures.

## Ressources

- Une ressource est un nouveau comportement, pas un stock à remplir. Un gisement trouvé se prend librement ; la difficulté est de le transporter.
- Le jeu n'oblige jamais à refaire ce qui marche. Pas de tapis roulants, pas de débits à équilibrer. Une machine qui produit remplit le dépôt.
- Proposition, à confirmer par Paul : un carnet bleu à lignes blanches qui garde les matières et ce qu'on les a vues faire, le contenu du dépôt et les plans des machines.

## Principes

- **Le jeu n'explique rien.** On découvre en manipulant. Chaque échec doit se voir et se comprendre.
- **Pas d'arbre de technologies.** Rien n'est verrouillé : la progression, c'est ce que le joueur a compris.
- **La précision est une récompense, jamais un péage.** À l'œil, ça roule mal. Avec des mesures, ça roule très bien.
- **L'adversaire, c'est le monde** : chaud, froid, sécheresse, humidité, altitude, tempête. Pas de maladies. Pas d'ennemis pour l'instant.
- **L'adversaire, c'est la physique** : pente, froid, surchauffe, vent, usure, panne.
- **Lisible tout de suite.** Si un système demande un tutoriel, il est mal conçu.

## Style

- Décor stylisé, coloré, comme peint à la main. Léché et mature, jamais enfantin.
- Grandes formes simples, silhouettes fortes, peu de petits détails, pas de photoréalisme.
- **Le terrain se lit d'un coup d'œil** : on voit de loin où ça monte, où ça passe, où on peut poser une machine.
- De grandes montagnes, de vrais reliefs, des biomes proches de ceux de la Terre.
- Une vue plan : fond bleu, lignes blanches.
- Paul peut fournir des modèles 3D. L'intérêt principal reste la simulation.

## Milestones (à ajuster)

1. Déplace un caillou de 10 m.
2. Fais bouillir de l'eau.
3. Soulève 1 tonne.
4. Parcours 1000 km : le tour de la planète.
5. Atteins le centre de la Terre.
6. Pose-toi sur la Lune.

Chacune prépare discrètement la suivante : le couvercle qui saute (2) donne l'idée du piston (3), puis du moteur (4).

## Les âges

Vision de Paul, 02/01/2027, 14:24, rangée par Claude. L'échelle grandit, et chaque âge se sert du précédent : une machine maîtrisée devient une boîte fermée, puis une brique de l'âge suivant. **On ne code que l'âge 1** (`SESSION-10H.md`) tant qu'il n'est pas jouable d'un bout à l'autre.

L'image de Paul : Spore. On part d'un tout petit ingénieur, et on finit intergalactique. Mais rien n'est jeté en route : la première machine tourne encore quand on la survole en fusée.

1. **L'atelier**, 0 à 10 h : des machines à la taille du joueur.
2. **Le domaine**, 10 à 20 h : grues, grande base, chimie, robots que le joueur programme pour les tâches répétitives, usines.
3. **La ville** : loger des gobelins, leur fournir eau, chaleur et courant.
4. **L'espace** : fusées, radars, bases sur d'autres planètes. Une vraie gravitation et des planètes en orbite, à la Outer Wilds et Kerbal. Un gros ennemi par planète, comme un énorme alien volant, qui demande de se préparer.
5. **Les mondes** : donner une nouvelle atmosphère à une planète. Tout au bout, une guerre galactique, avec des usines et des robots pour construire les vaisseaux.

- **La chimie de ce monde** : pas forcément réaliste, mais on sait ce que chaque chose fait. On obtient une matière par une machine du monde bleu. Exemple de Claude : du courant dans de l'eau donne de l'hydrogène, qui brûle et porte.
- **Des planètes uniques.** Feu, glace et toxique ressemblent trop à No Man's Sky. Idée de Claude : une règle physique étrange par planète (air épais où l'on nage, marées qui recouvrent tout), plutôt qu'un thème.
- **Plusieurs buts à la fois** : bâtir, explorer, combattre, automatiser. Le joueur choisit.

## Les physiques, dans l'ordre

1. Gravité, frottements, chaleur, pression
2. Pistons, engrenages, ressorts, pendules
3. Électricité, aimants, commandes simples, puis portes logiques et puce programmable
4. Aérodynamisme simplifié
5. Lumière, espace

## Outils du joueur

Balance, longue-vue, compte-tours, lunettes thermiques, ralenti, radar. Ils se fabriquent, ils ne se débloquent pas.

## Grandes distances et performances

- Les machines continuent d'exister hors caméra : un radar doit pouvoir suivre un avion lointain.
- Les pièces fixes entre elles forment un seul corps physique.
- Loin du joueur, une machine **stable** est réduite à quelques valeurs. Une machine qui chauffe ou va casser reste simulée.
- Le bas n'est pas toujours -Y : sur une planète, il pointe vers le centre. `sim/` reçoit la direction de la gravité, il ne la suppose jamais.
- Pour les très grandes distances, `sim/` garde les positions en trois `float` séparés (64 bits), car `Vector3` est en 32 bits.

## Plus tard

- Défis publiés par les joueurs. Il faut avoir réussi son défi pour le publier.
- Classements multiples : vitesse, poids, nombre de pièces.

## Pas encore tranché

- Ce que la vue plan permet : dessiner avant de construire, ou seulement regarder ?
- Assemblage : pièces sur grille ou placement libre ?
- Solo seulement, ou construction à plusieurs ?
- Ennemis : plutôt non.
