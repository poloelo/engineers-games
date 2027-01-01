# Tâche 06 : le monde bleu

## But

Un monde bleu à lignes blanches, façon plan d'ingénieur, où on fabrique ses moteurs au lieu de poser un moteur tout fait.

La planète s'arrête pour l'instant à son étape 1. Lire `DESIGN.md` d'abord. Une étape à la fois : à chaque STOP, Paul joue et décide.

## Règles

- Rien de scripté. Un nom et une description par objet (`vue/textes_bleu.gd`), les nombres seulement avec F3.
- Fichiers ajoutés dans `sim/` : oui. Fichiers existants de `sim/` : demander à Paul avant de les modifier.
- 60 images par seconde. Commit et push à chaque étape.
- Pas de défis en ligne, d'inventaire, de moteur électrique ni de décor pour l'instant.

## Étape 1 : ça tourne

- Une touche (Tab) fait passer du monde réel au monde bleu et retour. Le monde réel se met en pause.
- Une machine à vapeur vue en coupe, à plat : foyer, chaudière, tuyau, tiroir d'admission et d'échappement, cylindre, piston, bielle, manivelle, volant, treuil qui lève un poids.
- On règle en tirant sur les pièces, sans menu : diamètre et course du cylindre, calage du tiroir, taille du volant, poids, feu.
- On lance le volant à la main. La machine peut caler, fuir, tourner à l'envers, ou éclater si la pression dépasse ce que tient la paroi.
- Remise à zéro immédiate (R). Rater ne coûte rien : les réglages restent.
- La rotation vient de la pression sur le piston.
- `sim/recipient.gd` sert pour la chaudière et le cylindre.

Fini quand :

- [x] Test : travail du piston égal à p x dV.
- [x] Test : énergie conservée.
- [x] Test : masse d'eau conservée.
- [x] Test : travail fourni toujours inférieur à la chaleur reçue.
- [x] Test : calage si le poids est trop lourd.
- [x] Test : débit de vapeur juste au-delà de 2 atmosphères.
- [x] La machine tourne, cale, fuit, part à l'envers et éclate, à la souris.
- [x] 60 images par seconde.

STOP : Paul joue avec.

## Étape 2 : je construis

Une aire vide avec des trous sur les bords (charbon, eau, fumée, axe), et des pièces en quantité illimitée.

- [x] B1. Choisir comment simuler un mécanisme quelconque.
- [x] B2. Les axes : volants, manivelles, engrenages, courroies.
- [x] B3. La vapeur : foyer, chaudière, tuyau, tiroir, cylindre, soupape, reliés librement.
- [x] B4. Refaire la machine de l'étape 1 avec ces pièces, à 2 % près sur 60 s.
- [x] B5. Une pompe et un puits : la machine a toujours du travail.
- [x] B6. Le plan est une donnée : poser, relier, régler, retirer, annuler, refaire, sauvegarder, recharger.
- [x] B7. Construire à la souris. Voir `07-monde-bleu-facile.md`.
- [x] B8. Essayer de tout casser : 500 montages au hasard.

### La méthode

**Le plan décrit, le mécanisme calcule.** Le plan (`sim/plan.gd`) est une liste de pièces et de liens. Le mécanisme (`sim/mecanisme.gd`) est reconstruit à chaque changement du plan ; il reprend l'état des pièces qui restent (vapeur, vitesse, eau).

**Les axes** (`sim/axes.gd`)
- Les pièces tournantes centrées au même endroit partagent un axe : un angle, une vitesse, une inertie.
- Deux roues dentées qui se touchent s'engrènent. Les axes engrenés forment un groupe rigide : une seule vitesse, et un rapport fixe par axe. Pas de jeu, pas de dérive.
- Si une boucle de roues demande deux rapports différents, le groupe est bloqué : vitesse nulle.
- Une courroie transmet au plus la force que son frottement permet (Eytelwein : T1/T2 = e^(mu x angle)). Au-delà elle glisse. La chaleur est force x vitesse de glissement. Chaude, elle accroche moins.
- Courroies et frottements sont résolus ensemble, par passages répétés.

**Pistons, bielles, tiroirs.** Le calcul de `machine_vapeur.gd`, avec une direction quelconque. Le cylindre se tourne vers son axe et la bielle est coupée à la bonne longueur. Course de manivelle trop grande : le piston sort du cylindre et la vapeur s'échappe. Bielle trop courte : l'axe est bloqué.

**Le gaz** (`sim/reseau_gaz.gd`). Des chambres et l'air libre, reliés par des chemins. Un chemin traverse des passages à la suite (tuyau, lumière du tiroir, soupape), et 1/aire² = somme des 1/aire². Le débit est celui de `chambre.gd`.

**L'eau.** Une pompe à piston prend dans un puits ou au trou d'eau, et refoule dehors ou dans une chaudière.

### Simplifications

- Un tuyau ne contient rien. Des chemins qui partagent un tuyau ne se gênent pas entre eux.
- Un tuyau de moins de 3 cm est une bride : il ne gêne pas le passage.
- Dents sans jeu ni pertes. Axes et dents ne cassent pas. Les pièces ne se cognent pas.
- Le tiroir suit un cosinus exact.
- Un foyer sans conduit de fumée respire mal : 30 % de sa puissance. Sans trou à charbon, il brûle ses 2 kg puis s'éteint.
- Eau de pompe : des clapets parfaits. L'eau ne redescend jamais.

### Limites

- **Pas de tringlerie libre** : pas de barres articulées, de ressorts ni de leviers.
- Pas de cylindre qui pousse des deux côtés.
- Taille visée : 40 pièces, dont 6 cylindres, à 60 images par seconde. Au-delà, le monde bleu ralentit, il ne saute pas.

### Calculs à la main

Axes (B2)
- Engrenage 12 et 144 dents, inerties 0,01 et 1,44 kg.m², 1 N.m sur le pignon pendant 1 s. Inertie vue du pignon : 0,01 + 1,44 / 12² = 0,02. Vitesses : 50 rad/s et -50 / 12 = -4,1667 rad/s.
- Couple : 1 N.m sur le pignon est tenu par 12 N.m sur la roue. Rien ne bouge.
- Courroie : deux volants de 1 kg.m², poulies de 0,1 m, tension 100 N, mu 0,3, demi-tour embrassé. e^(0,3 pi) = 2,566, donc force max = 2 x 100 x 1,566 / 3,566 = 87,8 N et couple 8,78 N.m. Lancés à 10 et 0 rad/s : ils finissent à 5 et 5 en 10 / (2 x 8,78) = 0,569 s. Énergie 50 J, puis 25 J : 25 J de chaleur.
- Trois roues en triangle : la troisième devrait tourner dans les deux sens. Vitesse 0 avec 1000 N.m.

Vapeur (B3)
- Tuyau ouvert de 1,8e-4 m² sur une chaudière à 120 °C : 198,7 kPa et 1,095 kg/m³, débit bloqué. 0,6 x 1,8e-4 x racine(1,095 x 198 700) x 0,6673 = 0,0336 kg/s.
- Chaudière fermée, 5 kg d'eau à 120 °C, feu 10. Éclatement à 9,6 bar de surpression, soit 181,6 °C. Eau 5 x 4186 x 61,6 = 1,289 MJ ; métal 0,092 MJ ; vapeur 0,040 MJ. Feu 26,5 kW moins 0,4 kW de pertes : 1,42 / 0,0261 = 54,5 s.
- Soupape à 4 bar, grande ouverte à 4,3 bar avec 1e-4 m² : elle laisse alors passer 0,6 x 1e-4 x racine(2,8 x 5,3e5) x 0,667 = 49 g/s. Le feu n'en fait que 26 100 / 2,1e6 = 12 g/s. La pression reste donc entre 4,0 et 4,3 bar.
- Masse et énergie : ce qui reste = ce qui était là + entré - sorti.

## Étape 3 : je ferme la boîte

- La machine testée devient une seule pièce simplifiée, posable dans le monde réel. Elle garde ses limites : elle cale, chauffe et casse.

STOP.
