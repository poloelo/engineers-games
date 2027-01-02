# CLAUDE.md

Jeu bac à sable d'ingénierie en 3D, sous Godot 4 (dernière version stable), GDScript, moteur physique Jolt.
La vision du jeu est dans `DESIGN.md`. Le travail à faire est dans `taches/`, une tâche à la fois.
Avant de toucher à Godot ou à Jolt, lire `GODOT.md`.
Avant de toucher au décor, lire `STYLE.md` et regarder ses planches dans `docs/style/`.

## Règles non négociables

1. **Rien n'est scripté.** Un effet visible vient toujours d'une valeur simulée. Interdit : « si l'eau bout, jouer l'animation du couvercle ». Correct : la pression crée une force, la force soulève le couvercle.
2. **La simulation ne connaît pas l'affichage.** Le code de `sim/` ne dépend d'aucun Node, d'aucune caméra, d'aucun son. Il doit tourner sans fenêtre.
3. **Unités SI partout** dans la simulation : mètre, kilogramme, seconde, kelvin, pascal, joule. Le nom de la variable porte l'unité : `pression_pa`, `masse_kg`.
4. **Une simplification est permise, un mensonge non.** On peut réduire un récipient à quelques valeurs. On ne peut pas créer d'énergie ou de matière. Toute simplification est notée en commentaire.
5. **Une pièce mal réglée marche moins bien**, elle ne bloque pas tout.
6. **Aucun texte d'aide pour le joueur**, sauf dans le monde bleu : un nom et une description par objet, et dehors : le nom de ce qu'on regarde et sa touche (`vue/reperes.gd`) (demandes de Paul, 01/01/2027). Ils disent à quoi sert la pièce. Depuis la fiche 07, le monde bleu dit aussi ce qui manque ou bloque, et guide pas à pas quand on calque un modèle. Les valeurs chiffrées ne s'affichent que dans la vue de debug (F3) et au banc d'essai du monde bleu (fiche 11).

## Organisation

```
sim/      lois physiques et état des machines, sans Node (RefCounted)
monde/    scènes et nodes : lisent sim/, appliquent les forces à Jolt
vue/      fumée, sons, matériaux, vue debug : lisent, ne modifient jamais
tests/    tests de sim/, lancés sans fenêtre
taches/   une fiche par tâche
```

Sens des dépendances : `vue` -> `monde` -> `sim`. Jamais l'inverse.

## Tests

- Chaque loi de `sim/` a un test qui la compare à une valeur calculée à la main, avec une tolérance écrite.
- Commande : `godot --headless --path . --script res://tests/lancer_tests.gd`. Elle renvoie un code d'erreur si un test échoue.
- Si un test échoue, corriger la simulation. Ne jamais élargir la tolérance ou changer la valeur attendue sans demander à Paul.

## Façon de travailler

- Le cap est `SESSION-10H.md` : des passages de jeu complets, pensés pour le monde bleu et le monde réel à la fois (demande de Paul, 02/01/2027).
- Lire la fiche en cours, et ne faire que ce qu'elle demande.
- S'arrêter dès que ses conditions de fin sont remplies.
- Pas de système « pour plus tard », pas de plugin, pas d'asset externe sans accord.
- Une idée hors sujet va dans `taches/idees.md`, pas dans le code.
- En fin de tâche, dire en quelques lignes : ce qui marche, ce qui ne marche pas, ce que Paul doit essayer lui-même.
