# Tâche 01 : la casserole

## But

Un feu, une casserole d'eau, un couvercle, des pierres. Le couvercle doit trembloter tout seul quand l'eau bout, sans aucune animation. On veut savoir si c'est déjà amusant.

## Ce que le joueur peut faire

- Marcher en vue à la première personne.
- Attraper, porter et poser : casserole, couvercle, trois pierres (1, 2 et 5 kg).
- Allumer ou éteindre le feu avec E.

## Simulation (`sim/recipient.gd`)

État : masse d'eau liquide, masse de vapeur, quantité d'air, température (une seule pour tout le contenu), volume, énergie reçue.

- Le feu fournit 3000 W à la casserole posée dessus. Départ : 0,3 kg d'eau à 20 °C.
- L'eau s'évapore jusqu'à la pression de vapeur saturante, qui dépend de la température.
- Pression = air + vapeur, en gaz parfaits.
- Force sur le couvercle = (pression intérieure - pression atmosphérique) x surface.
- Couvercle soulevé : le gaz s'échappe selon l'ouverture et la pression. Couvercle retiré : pression atmosphérique.
- Pertes de chaleur vers l'air : un seul coefficient, désactivable pour les tests.

Le couvercle est un vrai corps Jolt (0,5 kg, 20 cm de diamètre) qui reçoit cette force. Le gaz réagit très vite : prévoir plusieurs sous-pas par pas physique, et appliquer à Jolt la force moyenne.

## Affichage

- Formes simples, sans texture.
- Vapeur et son dépendent du débit de gaz qui s'échappe.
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

## Fini quand

- [ ] Tous les tests passent sans fenêtre.
- [ ] Le couvercle posé sur l'eau bouillante se soulève et retombe tout seul.
- [ ] Avec une pierre dessus, la pression visible dans F3 monte plus haut avant qu'il se soulève.
- [ ] Feu éteint, tout se calme.
- [ ] Rien ne part à l'infini après 10 minutes.

Ensuite, s'arrêter. Paul teste.

## Ne pas faire

Piston, explosion, inventaire, menu, sauvegarde, vue plan, électricité, terrain, multijoueur, C++.
