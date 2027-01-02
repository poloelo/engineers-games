# 14 : des roues, et on conduit sa machine

Début du tracteur de Paul (02/01/2027 : « un joueur veut construire un tracteur, il a besoin d'un moteur et d'options pour ratisser »). Pas de roue motorisée toute faite : le moteur est toujours la machine du monde bleu, et c'est elle qui sent le poids du véhicule.

## Ce qu'il y a

- [x] Une pièce « Roue », à enfiler sur un axe. Un clic la met sur un pivot : le conducteur la dirige.
- [x] Dans le monde bleu, elle tourne sur un rouleau aussi lourd à lancer que la machine et son conducteur. Le banc d'essai dit à combien elle roule.
- [x] Posée dehors, une machine qui a des roues est un chariot, porté par Jolt. E sur son plancher : monter. Z et S manœuvrent ses manettes d'embrayage et de frein, Q et D sa direction.
- [x] Trop lourde, elle cale ou patine. Mal équilibrée, elle bascule. Trop basse, elle frotte. Sans frein, elle descend la pente.
- [x] Le treuil d'un chariot tire aussi sur lui.
- [x] Un modèle « Chariot à vapeur », et cinq conseils quand les roues sont mal placées.

## Calculs à la main

Une roue de 0,5 m et 2 kg.m², poussée par 20 Nm, sur un véhicule de 100 kg : 40 N pour 100 + 2 / 0,25 = 108 kg, donc 0,370 m/s².

Sur un sol qui ne tient que 100 N, à 200 Nm : le véhicule prend 1 m/s², la roue (200 - 50) / 2 = 75 rad/s². En 1 s, le glissement chauffe de 100 x (18,75 - 0,5) = 1825 J.

Sur son élan à 3 m/s, 125,7 kg et deux roues de 20,4 kg : 49,3 N de sol et 2 N de paliers, 12,81 m. Avec l'air et l'huile, 11,868 m.

Le modèle : trois embrayages de 10 Nm, divisés par 7, sur une roue de 42 cm : 500 N. Il pèse 160 kg vide, 285 kg avec 50 kg de bois et d'eau et son conducteur : 112 N de roulement, et (500 - 112) / 2796 = 14 % de pente au plus. Son axe à 41 rad/s donne 2,5 m/s, 9 km/h.

Une paire de roues de 30 cm : 2 x 600 x pi x 0,3² x 0,06 = 20,4 kg de bois.

## Simplifications

Écrites en tête de `sim/roulage.gd` et de `monde/chariot.gd`. Les principales :

- Une roue du plan en est deux dehors. Dans un virage elles tournent à la même vitesse sans que ça coûte.
- Chaque roue touche en un point, droit sous elle. Le sol est partout la même herbe ferme.
- La direction et les lames de suspension ne sont pas sur le plan : leur axe n'est pas perpendiculaire à la feuille.
- La force des roues est la même pendant un pas de jeu. La machine paie exactement ce qu'elle donne ; Jolt, lui, ne rend pas le compte au joule près.
- Pas de câble à un chariot. T n'accélère rien tant qu'il roule.

## Après

Ce qui s'attelle derrière : un crochet fixe, une remorque, une herse. Pas commencé.
