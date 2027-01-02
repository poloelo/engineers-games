> Remplacé par `SESSION-10H.md` le 02/01/2027. Gardé pour l'histoire.

# ROADMAP : un jeu complet, brouillon

Un gros jeu grossier, plein de choses, qu'on peut finir et qui ne plante pas. Moche, ce n'est pas grave.
Claude Code le construit seul. Paul joue à la fin, à tout d'un coup.

## Le jeu

Le joueur se réveille sur l'île, les mains vides. Au large, une lumière étrange sur un rocher. **But : l'atteindre avec une machine qu'il a fabriquée.** Compter environ une heure pour y arriver.

1. Il ramasse du bois, des pierres et un peu de cuivre.
2. Il allume le feu, fait bouillir la casserole : le couvercle saute, il comprend la vapeur.
3. Il règle sa machine dans le monde bleu, où tout est gratuit, puis la pose dehors, où elle coûte du bois et du métal.
4. Le bon gisement de cuivre est dans une mine noyée. Sa machine pompe l'eau et ouvre la mine.
5. Avec ce cuivre, il fabrique une plus grosse machine et la met dans un bateau.
6. Il charge assez de bois et d'eau douce, et il traverse. Trop peu, il tombe en panne en mer.
7. Il allume la lumière. Fin. Puis une autre s'allume sur la deuxième île, et il continue librement.

Les ressources servent à un projet précis. Pas de tapis roulants, pas de « produis 500 plaques ».

## Comment avancer

1. Prendre la première tâche `[ ]` de la passe en cours et la faire de la façon la plus simple qui marche.
2. Lancer les tests et la partie automatique (tâche 2).
3. Commit, push, mettre `[x]`, passer à la suivante sans attendre Paul.

- **Un choix de gameplay ?** Le faire soi-même et l'écrire en une ligne dans `A-JOUER.md`.
- **Une tâche résiste ?** Faire une version plus simple. Après 3 essais, ranger le travail sur une branche `bloque-<tâche>`, mettre `[!]` avec la raison dans `A-JOUER.md`, et continuer. Ne rien effacer.
- **Une idée de la passe 2 casse la partie ?** La couper. Chacune a un interrupteur dans `monde/idees.gd`.
- **À la fin d'une passe, s'arrêter.** Ne pas commencer la suivante, ne pas inventer de tâches.

**`A-JOUER.md`**, court : comment lancer, les touches, comment finir la partie, le reste à essayer, les choix faits, les défauts connus, et cinq questions au plus sur le jeu entier.

## Limites

- Tout sur la branche `boucle`. Ne jamais toucher à `main`, pas de force push.
- La physique reste vraie : rien de scripté, aucune énergie créée. Simplifier est permis. Un test par nouvelle loi de `sim/`, pas plus.
- Ne pas changer un test existant pour le faire passer.
- Ne pas modifier les fichiers actuels de `sim/`. Les étendre dans de nouveaux fichiers.
- Garder la planète et l'île telles quelles, sans les développer. Ajouter seulement ce que le jeu demande.
- Des formes simples pour tout : Paul fait les modèles 3D. Rien d'externe, rien de `refs/`.
- Pas de texte d'aide dans le jeu, sauf le menu, les scores, les fiches du monde bleu et le nom de ce qu'on regarde avec sa touche.
- 60 images par seconde.
- Pendant la boucle, ce fichier remplace les « STOP » et les « ne pas faire » des fiches de `taches/`, et ce que `DESIGN.md` dit des ennemis.

---

## Passe 1 : une partie du début à la fin

**[x] 1. Réunir les branches.** Garder d'abord dans un commit tout travail en cours. La branche `boucle` existe déjà sur GitHub, créée depuis `tache-06-monde-bleu` avec ce fichier : la récupérer, y fusionner le travail local pas encore poussé s'il y en a, puis `origin/main`. Seul conflit connu : `tests/lancer_tests.gd`, garder les deux suites. Ajouter `A-JOUER.md`. Les 68 tests passent.

**[x] 2. La partie automatique.** Un robot de test joue la partie sans fenêtre, avec les mêmes actions que le joueur. Il peut sauter les longues marches. Il grandit à chaque tâche, et dit où il est resté bloqué. Viser moins de 3 minutes.

**[x] 3. Ramasser et transporter.** Arbres à couper, pierres, un peu de cuivre en surface. On porte à la main, ou dans une brouette pour le lourd. Ce qu'on pose près de l'atelier est disponible pour construire.

**[x] 4. Poser sa machine dehors.** La machine à vapeur du monde bleu, avec ses réglages, se construit près de l'atelier si on a les matières. Plus elle est grosse, plus elle coûte. On l'alimente en bois et en eau, on peut la démonter et tout récupérer. Son axe peut entraîner autre chose que le treuil.

**[x] 5. La mine noyée.** Une galerie pleine d'eau, pas loin de l'atelier. Une pompe entraînée par la machine la vide. Avec une machine trop faible, l'eau revient plus vite qu'elle ne part. Dedans : beaucoup de cuivre.

**[x] 6. Le bateau.** Une coque en bois qui flotte selon son poids, une roue à aubes entraînée par la machine, une barre. On charge du bois et de l'eau. Trop chargé, il coule ; en panne, il dérive jusqu'à la plage, sans rien perdre. À pied, on ne marche plus au fond de la mer : on nage, et le courant ramène au bord.

**[x] 7. La lumière et la fin.** Un nouveau rocher à environ 700 m de la plage, avec la lumière, visible dès le départ. Les pitons actuels sont à 1,7 km de la côte : trop long pour une première traversée. Repère mesuré : la machine actuelle donne 100 W aux réglages de départ et environ 350 W bien réglée. Viser 5 à 10 minutes de traversée, sans truquer la poussée. On allume, on voit la fin, on continue.

**[x] 8. Menu et sauvegarde.** Nouvelle partie, continuer, quitter. Tout est gardé : objets, machines, mine, bateau, position. Une touche ramène à l'atelier si on est coincé.

**[x] 9. Finir la partie.** Le robot va du réveil à la fin, trois fois de suite, avec trois réglages de machine différents, et en rechargeant au milieu. Jouer aussi avec la fenêtre et regarder des captures de chaque étape. Corriger tout ce qui bloque, plante ou rame. Écrire `A-JOUER.md`.

**FIN DE LA PASSE 1 : s'arrêter.** Le jeu peut se finir.

## Passe 2 : plein de trucs

Une idée à la fois, en version brouillon, de la plus importante à la plus risquée. Après chacune, la partie de la passe 1 se finit toujours.

**[ ] 10. Construire ses machines, le calcul.** Dans `sim/` : axes, volants, engrenages, courroies, chaudière, tuyaux, tiroirs, cylindres, soupape, pompe, reliés comme on veut. Un axe a une vitesse ; les pièces fixées dessus la partagent ; le gaz passe d'une chambre à l'autre. Tests : énergie et eau conservées, même résultat que la machine actuelle à 5 % près, trois cylindres démarrent sans pousser le volant.

**[ ] 11. Construire ses machines, à la souris.** Dans le monde bleu, pièces illimitées à poser, relier, régler, retirer. Annuler, refaire, garder plusieurs plans. Un mauvais montage marche mal, et on voit où. La machine finie devient une boîte qu'on pose dehors ou dans le bateau. C'est le cœur du jeu : y passer plus de temps que sur les autres.

**[ ] 12. Le planeur.** Réglable en tirant dessus : ailes, angle, poids, queue. Vraie portance, vrai décrochage. On saute du sommet, une touche y ramène, un trait montre le dernier vol. La machine peut aussi le lancer au treuil depuis la plaine.

**[ ] 13. Embrayage et moteur électrique.** Deux disques qui glissent et chauffent. Aimants, bobine, pile et fils : le joueur fabrique son moteur, et le même fait du courant si on le fait tourner.

**[ ] 14. Un véhicule.** Un châssis à roues entraîné par la machine du joueur, avec une remorque pour transporter lourd. Pas de moteur tout fait.

**[ ] 15. Les défis.** Six défis dans le monde bleu, avec trois scores : combustible, nombre de pièces, temps. Par exemple : vider le puits, soulever une tonne, atteindre 10 km/h avec 3 kg de bois. Les meilleurs plans sont gardés.

**[ ] 16. Petits robots.** On fait un trajet une fois en portant quelque chose, le robot le refait. Il est bête : si le chemin change, il se trompe. Il faut le recharger.

**[ ] 17. Champ et faim.** Un champ à arroser, avec la pompe si on veut. Trop d'eau ou pas assez, il meurt. La faim est douce : bien mangé, on porte plus et on court plus longtemps. Elle ne tue pas.

**[ ] 18. La lave.** Une petite coulée dans la montagne : une chaleur gratuite pour une chaudière, mais elle brûle ce qui la touche.

**[ ] 19. Les vagues d'extraterrestres.** Seulement après la fin, et seulement si le joueur les appelle. Ils attaquent ses machines. Il se défend avec ce qu'il fabrique, dont de petits avions explosifs qui utilisent le vol de la tâche 12.

**[ ] 20. Tout ensemble.** Le robot finit la partie avec toutes les idées allumées, puis toutes éteintes. Une heure simulée sans plantage. Sauvegarde vérifiée avec tout dedans. Couper ce qui casse encore. Mettre `A-JOUER.md` à jour.

**FIN DE LA PASSE 2 : s'arrêter.** Paul joue.

---

## Plus tard

Défis en ligne, quitter la planète, autres planètes, nouveaux biomes, tour du monde, beau décor, modèles de Paul, fusion dans `main`.
