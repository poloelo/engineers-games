# Tâche 06 : le monde bleu

## But

Un monde bleu à lignes blanches, façon plan d'ingénieur, où on fabrique ses moteurs au lieu de poser un moteur tout fait.

La planète s'arrête pour l'instant à son étape 1. Lire `DESIGN.md` d'abord. Une étape à la fois : à chaque STOP, Paul joue et décide.

## Règles

- Rien de scripté. Aucun texte d'aide, les nombres seulement avec F3.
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

- Une aire avec des trous choisis (charbon, eau, fumée, axe). Dedans, on place, relie et retire les pièces librement, en quantité illimitée.

STOP.

## Étape 3 : je ferme la boîte

- La machine testée devient une seule pièce simplifiée, posable dans le monde réel. Elle garde ses limites : elle cale, chauffe et casse.

STOP.
