# STYLE

Tiré de 23 images choisies par Paul. Elles sont dans `refs/`, sur son PC seulement : ce sont des œuvres d'autres artistes, jamais dans le dépôt. On en reprend les principes, jamais un décor, un bâtiment ou une composition.

## À regarder avant de toucher au décor

Planches faites pour le projet, dans `docs/style/` (ignorées par Godot) :

- `principes.png` : lointain par plans, ombres colorées, bandes de la mer, sens du « haut » sur la planète.
- `palettes.png` : couleurs par lieu, de la lumière à l'ombre.
- `formes.png` : silhouettes de roche. Ébauches seulement : les modèles finis arrivent en `.glb` dans `monde/modeles/`.

Puis les images de `refs/` utiles à la scène en cours, pas toutes : voir le tableau « Références ». Si `refs/` manque, le dire à Paul et travailler avec les planches.

## En une phrase

Une peinture dans laquelle on marche : de grands aplats, des ombres colorées, une forme géante à l'horizon.

## Les règles

1. **Trois valeurs par objet** : lumière, ombre, accent. Le passage de la lumière à l'ombre est net, pas un long dégradé.
2. **Les ombres sont des couleurs.** Bleu-vert dans l'herbe, bleu-violet sur la roche et le sable. Jamais gris ni noir.
3. **Une grande forme domine** : montagne, falaise ou monolithe, reconnaissable à sa seule silhouette.
4. **Le lointain par plans** : chaque plan est plus clair, plus bleu et moins contrasté que le précédent. Quatre plans au moins.
5. **Grandes taches de soleil** qui glissent sur les collines : l'ombre des nuages dessine le relief.
6. **L'herbe est une masse**, pas des brins. Elle a la couleur du sol. Les brins visibles se groupent en touffes, au premier plan et sur les bords.
7. **Les arbres sont des blocs sombres** groupés en bosquets, qui ponctuent le vert clair. Pas de feuilles détaillées.
8. **Le détail est rare et bien placé** : quelques fleurs, des cailloux au bord d'un passage. 80 % de calme, 20 % de détail.
9. **Coup de pinceau** : bords légèrement irréguliers, larges touches dans le sens de la pente. Verticales sur les falaises.
10. **Ciel profond en haut, clair à l'horizon.** Nuages en grandes formes découpées, avec un côté lumière et un côté ombre bleue.

## Lisibilité

- Praticable : clair, vert ou sable. Trop raide : roche, touches verticales, autre teinte.
- Passages naturels plus pâles que ce qui les entoure : lit de ruisseau à sec, crête usée, éboulis.
- En noir et blanc, une capture doit rester lisible.

## Palettes de départ (relevées dans les images)

| | Lumière | Moyen | Ombre | Accent |
|---|---|---|---|---|
| Prairie | `#a1ba62` | `#708e44` | `#315742` | `#dcc48e` |
| Collines sèches | `#959436` | `#838622` | `#4c5b1d` | `#a49124` |
| Forêt humide | `#85ab53` | `#405835` | `#203830` | `#bad27d` |
| Roche | `#b4b782` | `#576d5c` | `#376283` | `#a88d77` |
| Désert doré | `#e7c485` | `#ca9157` | `#817777` | `#b9782d` |
| Désert rouge | `#e8a268` | `#be7161` | `#753742` | `#e0b9c4` |
| Neige | `#eaf3f3` | `#b5d6f6` | `#7198a7` | |
| Ciel | haut `#0061af` à `#7db5fa` | horizon `#b5d6f6` | nuage `#e8f2f2` | ombre `#9bc0cc` |
| Lointains | `#99c4d8` | `#729bbd` | `#295c5f` | |

Couleurs à l'écran, après éclairage. Les matériaux seront à ajuster pour tomber dessus.

## Mer et côte

- Quatre bandes selon la profondeur : bleu profond `#095dab`, `#26719a`, `#399fb8`, turquoise `#50c9c7` au bord.
- Puis une ligne d'écume claire, une bande de sable mouillé plus foncée, et le sable sec.
- Écume en anneau simple autour des rochers. Peu de reflets.
- Roche de plage chaude au soleil, ombre violacée.

## Roche

- Grands plans calmes, cassures irrégulières. Les fissures fines se groupent près des arêtes : c'est ce qui donne l'échelle.
- Pas de blocs tous de la même taille, pas de liseré clair sur les arêtes, pas de contour en boîte.
- L'herbe et la neige se posent sur les faces tournées vers le haut local, à l'opposé du centre de la planète, jamais vers +Y.
- Les formes rares (spirale, porte, champignon, cirque, orgues) sont des repères : une ou deux fois chacune. Rochers, dalles et éboulis se répètent.
- Les éboulis cachent le raccord entre falaise et sol.

## Références

| Pour | Images de `refs/` | À en retenir |
|---|---|---|
| Vue d'ensemble | `monolithe`, `piliers`, `village` | Une forme géante domine des collines calmes |
| Île de départ | `ile-falaise`, `pic-vert`, `falaise-chateau` | Falaises claires, dessus vert, profil reconnaissable de loin |
| Plaine et chemins | `chemin-cote`, `falaise-chateau`, `chalet` | Chemin pâle qui guide l'œil, herbe en masse |
| Plage et lagon | `plage`, `lagon`, `ile-ronde` | Bandes de couleur, écume, rochers chauds |
| Pitons en mer | `pitons-mer`, `pic-vert`, `ile-nuit` | Plans bleutés, silhouettes simples |
| Désert rouge | `lames-desert`, `canyon-rouge`, `canyon-etroit`, `mesas`, `mesas-horizon` | Lames penchées, ombres pourpres, lointain rose |
| Désert doré | `dunes`, `desert` | Grandes surfaces de sable, traces visibles |
| Arbre repère | `arbre-geant`, `chemin-cote` | Un seul arbre isolé suffit |
| Nuit et météo | `ile-nuit`, `chalet` | Peu de contrastes, une seule lueur chaude |
| À ne pas suivre | `foret-ecartee`, `facettes-ecartee` | Trop classique ; facettes low poly |

`lagon` et `ile-ronde` servent pour les couleurs, pas pour les formes. `mesas` est trop graphique pour être suivi tel quel. Le monument de `desert` ne se copie pas.

## À éviter

- Facettes low poly, contours noirs, reflets brillants partout.
- Vert fluo uniforme, herbe qui scintille au loin.
- Tout détailler au même niveau.
- Proportions de dessin animé, objets mignons : mature, pas enfantin.

## Pistes techniques

- Éclairage : fonction `light()` commune, dans un fichier inclus. Rampe à deux tons, bord cassé par un bruit de pinceau, couleur d'ombre par biome.
- Terrain : couleur selon biome et pente, plus une texture de touches en projection triplanaire.
- Herbe : prendre la couleur exacte du terrain au pied, réduire l'écart entre pied et pointe.
- Brume selon la distance et l'altitude, colorée par le ciel.
- Ombres de nuages : le même bruit que les nuages du ciel, projeté au sol, dans le sens du vent.
