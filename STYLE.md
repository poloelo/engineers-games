# STYLE

Tiré des 10 images de référence choisies par Paul. Elles sont dans `refs/`, sur son PC seulement : ce sont des œuvres d'autres artistes, jamais dans le dépôt. On en reprend les principes, jamais un décor, un bâtiment ou une composition.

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
| Désert | `#e7c485` | `#ca9157` | `#817777` | `#b9782d` |
| Neige | `#eaf3f3` | `#b5d6f6` | `#7198a7` | |
| Ciel | haut `#0061af` à `#7db5fa` | horizon `#b5d6f6` | nuage `#e8f2f2` | ombre `#9bc0cc` |
| Lointains | `#99c4d8` | `#729bbd` | `#295c5f` | |

Couleurs à l'écran, après éclairage. Les matériaux seront à ajuster pour tomber dessus.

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
