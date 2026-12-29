# Tâche 02 : l'eau

## But

L'eau peut se verser, se perdre et se reprendre. On veut savoir si on s'amuse à renverser, à éteindre et à recommencer, sans jamais relancer la scène.

## Ce que le joueur peut faire

- Pencher la casserole qu'il porte : clic droit maintenu. Elle penche sur la gauche, pour qu'on voie l'eau couler. Relâché, elle se redresse.
- Verser, ou renverser par accident.
- Éteindre le feu en versant assez d'eau dessus. Le rallumer avec E.
- Remplir la casserole en la tenant sous un filet d'eau.

## Simulation (`sim/`)

La direction de la gravité est toujours un paramètre. Jamais -Y.

**Verser (`sim/recipient.gd`)**
- La casserole penchée ne peut garder qu'un certain volume, selon l'angle entre son axe et la gravité.
- L'eau en trop passe par-dessus le bord, pas d'un seul coup : le débit dépend de la hauteur d'eau au-dessus du bord.
- L'eau versée emporte sa chaleur. Elle est comptée dans `eau_versee_kg`.
- Couvercle posé : rien ne coule tant qu'il tient. Il tombe déjà au-delà d'environ 25°.

**Remplir (`sim/recipient.gd`)**
- Ajouter de l'eau à une température donnée : l'énergie des deux eaux se mélange.
- Pleine (3 L), le surplus déborde.

**Éteindre (`sim/feu.gd`)**
- Le foyer a une température et une capacité thermique : 500 J/K, 600 °C allumé, éteint en dessous de 300 °C.
- L'eau reçue chauffe puis s'évapore, avec la chaleur du foyer. Trop peu d'eau : il siffle et repart.
- E rallume seulement quand l'eau restée dessus est évaporée ou égouttée, en 20 s environ.

**Poids**
- La masse Jolt de la casserole suit l'eau qu'elle contient : 1 kg + eau.

## Monde

- Un point d'eau près du fourneau : un filet qui coule en continu, 0,1 kg/s à 15 °C, dans le sens de la gravité.
- Le jet versé part du point le plus bas du bord et tombe selon la gravité. S'il touche le foyer, le foyer reçoit l'eau. Sinon elle est perdue.
- Couvercle posé, le filet glisse dessus et ne remplit rien.

## Affichage

- La surface de l'eau reste perpendiculaire à la gravité quand la casserole penche.
- Jet, éclaboussures et vapeur selon les débits simulés. Le son aussi.
- F3 : eau versée, température du foyer, masse de la casserole.

## Tests attendus

Casserole : rayon intérieur 9,6 cm, hauteur intérieure 10,4 cm. Sans pertes ni métal, sauf mention contraire.

| Cas | Calcul | Résultat attendu | Tolérance |
|---|---|---|---|
| Volume gardé, penchée de 20° | π r² (H - r tan 20°) | 2,00 L | 2 % |
| Volume gardé, couchée à 90° | rien ne tient | 0 L | 1 mL |
| 20° dans quatre directions, gravité non verticale | même valeur | 2,00 L | 2 % |
| 0,3 kg à 100 °C + 0,3 kg à 15 °C | moyenne | 57,5 °C | 1 % |
| Même mélange, métal de 500 J/K à 100 °C | bilan de chaleur, à l'équilibre | 64,6 °C | 1 % |
| Filet pendant 10 s | 0,1 kg/s x 10 s | 1 kg | 1 % |
| Eau à 20 °C qui éteint le foyer, versée d'un coup | 500 x 300 / (4186 x 80 + 2,257e6) | 58 g | 5 % |
| Eau + vapeur + échappée + versée, en remplissant et versant 5 min | égale au départ + l'eau ajoutée | constant | 0,1 % |

Et 10 minutes de remplissages, versements et chauffes au hasard : aucune valeur infinie, NaN ou masse négative.

## Fini quand

- [x] Tous les tests passent sans fenêtre, ceux de la tâche 01 compris.
- [x] Une casserole renversée se vide, et l'eau visible est celle de la simulation.
- [x] Un fond d'eau fait siffler le feu sans l'éteindre. Une casserole pleine l'éteint.
- [x] À sec, on peut remplir et refaire bouillir sans relancer la scène.
- [x] De l'eau froide dans l'eau bouillante arrête l'ébullition, puis elle reprend.
- [x] La scène entière, tournée avec une gravité oblique, donne les mêmes résultats.

Ensuite, s'arrêter. Paul teste.

## Validé par Paul

Valeurs que la physique n'impose pas :
- clic droit pour pencher ;
- filet de 0,1 kg/s à 15 °C, soit 30 s pour remplir ;
- foyer : 500 J/K, 600 °C allumé, éteint sous 300 °C.

## Ne pas faire

Eau qui coule librement au sol, flaques, rivière, mer, tuyaux, pompe, nage, île, planète, autre récipient, piston.
