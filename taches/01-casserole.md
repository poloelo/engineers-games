# Tâche 01 : la casserole

## But

Un feu, une casserole d'eau, un couvercle, des pierres. Le couvercle doit trembloter tout seul quand l'eau bout, sans aucune animation. On veut savoir si c'est déjà amusant.

## Ce que le joueur peut faire

- Marcher en vue à la première personne.
- Attraper, porter et poser : casserole, couvercle, trois pierres (1, 2 et 5 kg).
- Allumer ou éteindre le feu avec E.

## Simulation (`sim/recipient.gd`, `sim/feu.gd`, `sim/couvercle.gd`)

État : masse d'eau liquide, masse de vapeur, quantité d'air, température (une seule pour tout le contenu), volume, énergie reçue.

- Le feu chauffe la casserole posée dessus : 3000 W x (T_flamme - T) / (T_flamme - 20 °C), T_flamme = 1200 °C, jamais négatif.
- Départ : 0,3 kg d'eau à 20 °C dans 3 L.
- Le métal de la casserole (1 kg d'acier, 500 J/K) a sa propre température. Il chauffe l'eau par convection, et par des bulles dès qu'il dépasse la température d'ébullition. Feu éteint, il fait encore bouillir l'eau quelques secondes.
- Par l'ouverture, l'air ambiant remplace le gaz humide : l'eau chaude fume même sans bouillir.
- L'eau s'évapore jusqu'à la pression de vapeur saturante, qui dépend de la température.
- Pression = air + vapeur, en gaz parfaits.
- Force sur le couvercle = (pression intérieure - pression atmosphérique) x surface.
- Couvercle soulevé : le gaz s'échappe selon l'ouverture et la pression. Couvercle retiré : pression atmosphérique. Coefficient de débit : 0,6.
- Couvercle posé : il reste une fuite de 20 mm², qui laisse sortir le gaz et rentrer l'air.
- Pertes de chaleur vers l'air : un seul coefficient (1,5 W/K), désactivable pour les tests.

Couvercle : 0,5 kg, 20 cm de diamètre.

- Posé, il est simulé par `sim/couvercle.gd` : hauteur et vitesse verticales, selon la pression, le poids total (pierres comprises) et un petit rebond. Il avance dans les mêmes sous-pas que le gaz, car il ne bouge que d'environ 1 mm, trop peu pour les contacts Jolt.
- En montant, il agrandit le volume du gaz : le travail qu'il reçoit est pris sur l'énergie du gaz.
- Attrapé, ou soulevé de plus de 5 mm, il redevient un corps Jolt avec sa vitesse actuelle.

## Affichage

- Formes simples, sans texture.
- Vapeur et son dépendent du débit de gaz qui s'échappe.
- Chaque choc du couvercle fait un petit bruit, plus fort si le choc est plus rapide.
- Son calculé d'après la physique : résonance du couvercle, souffle du gaz selon sa vitesse, bulles selon leur taille.
- Bulles visibles selon la chaleur qui passe par des bulles.
- F3 : température, pression, masses, force sur le couvercle.

## Tests attendus

Sans pertes de chaleur sauf mention contraire.

| Cas | Résultat attendu | Tolérance |
|---|---|---|
| 1 kg d'eau, 2000 W, de 20 à 100 °C, sans évaporation | 167 s | 2 % |
| Eau à 100 °C à l'air libre, 2000 W | 0,89 g évaporé par seconde | 3 % |
| Pression de vapeur saturante à 120 °C | 199 kPa | 3 % |
| Surpression qui soulève le couvercle seul | 156 Pa | 2 % |
| Surpression avec la pierre de 5 kg dessus | 1717 Pa | 2 % |
| Eau + vapeur + vapeur échappée, sur 5 min | constant | 0,1 % |

Avec le couvercle, 0,3 kg d'eau, 3000 W au départ et les pertes de chaleur :

| Cas | Résultat attendu |
|---|---|
| Premier soulèvement | entre 80 et 97 °C |
| À ébullition, soulèvements (rebonds non comptés) | au moins 5 par seconde |
| À ébullition, hauteur max | entre 0,3 et 5 mm |
| Avec 5 kg dessus | premier soulèvement plus tard, surpression max au-dessus de 1700 Pa |
| Feu éteint | le couvercle s'arrête, la pression revient vers la pression atmosphérique |

## Fini quand

- [x] Tous les tests passent sans fenêtre.
- [x] Le couvercle posé sur l'eau bouillante se soulève et retombe tout seul.
- [x] Avec une pierre dessus, la pression visible dans F3 monte plus haut avant qu'il se soulève.
- [x] Feu éteint, tout se calme.
- [x] Rien ne part à l'infini après 10 minutes.

Ensuite, s'arrêter. Paul teste.

## Ne pas faire

Piston, explosion, inventaire, menu, sauvegarde, vue plan, électricité, terrain, multijoueur, C++.
