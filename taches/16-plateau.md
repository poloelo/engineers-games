# 16 : un plateau, pour ramasser et transporter

Suite du tracteur de Paul (02/01/2027 : « ratisser et ramasser des éléments sur le sol »).

Essayé d'abord : une pelle au ras du sol, poussée dans un tas de six bûches à 1 et 2 m/s. Les bûches roulent devant elle, et aucune ne monte avec elle quand on la lève. Abandonné.

## Ce qu'il y a

- [x] Une pièce « Plateau » : un fond, trois ridelles, et une rampe au bout qu'une manette baisse et lève. En conduisant, R aussi.
- [x] Avec un treuil sur le même chariot, la machine charge seule : crochet sur le tronc (E), embrayage du treuil serré, il monte la rampe.
- [x] Z et S ne touchent plus aux embrayages et aux freins qui ne servent qu'à un treuil (`levage()` dans `sim/mecanisme.gd`).
- [x] La charge est portée par Jolt : elle pèse sur les roues, glisse, tombe si la rampe est baissée. La rampe refuse de se fermer sur un tronc qui dépasse.
- [x] Un modèle « Chariot à plateau », et deux conseils : sans roues, trop bas.

## Calculs à la main

Bois de 2 cm à 600 kg/m³, soit 12 kg/m². Pour 1,6 m : fond 1,3 x 1,6 = 2,08 m², ridelles 0,35 x (3,2 + 1,3) = 1,575 m², rampe 1,3 x 1,3 = 1,69 m². En tout 5,345 m² et 64,14 kg.

Le fond à 45 cm du sol, la rampe enfoncée de 2 cm : asin(0,47 / 1,3) = 0,3699 rad, 21°.

Le treuil du modèle : 10 Nm à l'embrayage, fois 5 par l'engrenage, sur un tambour de 3 cm : 1667 N, environ 1400 une fois les pertes ôtées. Sur la rampe, un tronc qui frotte à 0,45 demande sin 21° + 0,45 cos 21° = 0,78 fois son poids : environ 180 kg au plus. Essayé avec 140.

Ses poulies font 12 cm de rayon. À 8 cm la courroie patine avant les disques : 88 N au plus sur un demi-tour, soit 7 Nm, et elle chauffe. À 12 cm elle en passe 10,6.

Le tambour est dans l'axe du plateau. De côté, il tire le tronc contre la ridelle.

Les freins : 40 Nm fois 7 sur une roue de 42 cm, 667 N. Un tronc de 140 kg qui bute au pied de la rampe tire à 1000 N et déroule le chariot. La même manette en serre donc un de plus sur les petites roues : 40 / 0,2 = 200 N.

## Simplifications

En tête de `sim/plateau.gd`. Les principales : la largeur est fixe, rien ne casse, le lever de la rampe est un travail de bras que la machine ne paie pas. Pour Jolt les planches font 5 cm, et le bord du fond est en biseau.

## Après

Décharger en basculant le plateau. Une remorque qui pivote sur un crochet. Pas commencé.
