extends RefCounted
## Les textes du monde bleu : le nom de chaque objet, à quoi il sert, ce que changent ses réglages.
## Ils décrivent ce que fait la simulation, et ce qui manque à une machine qui ne marche pas. Ils ne donnent pas de chiffre.
##
## court : sous la case de la bande. reglages et attaches : [nom, explication], avec les clés de sim/pieces.gd.

const PIECES := {
	"foyer": {
		"nom": "Foyer", "court": "Foyer",
		"quoi": "Brûle du charbon et chauffe la chaudière posée juste au-dessus.",
		"reglages": {
			"feu": ["Le feu", "Tirer les flammes vers le haut ou le bas. Un feu fort chauffe plus vite et mange plus de charbon."],
		},
		"attaches": {
			"charbon": ["Charbon", "Sans arrivée de charbon, il brûle sa réserve puis s'éteint."],
			"fumee": ["Fumée", "Sans sortie de fumée, le feu respire mal et chauffe peu."],
		},
	},
	"forgee": {
		"nom": "Pièce forgée", "court": "Pièce forgée",
		"quoi": "Un tube de cuivre fait à la forge.",  # sa vraie fiche est écrite par fiche.gd, d'après sa forme
		"reglages": {},
		"attaches": {
			"vapeur": ["Vapeur", "La sortie, en haut, vers un tiroir ou une soupape."],
			"eau": ["Eau", "L'entrée d'eau. Il faut une pompe pour pousser contre la pression."],
		},
	},
	"chaudiere": {
		"nom": "Chaudière", "court": "Chaudière",
		"quoi": "Une cuve d'eau fermée. L'eau chauffée devient vapeur et la pression monte. Sur le cadran, l'aiguille montre la pression, le trait orange ce que la paroi peut tenir.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord du haut ou du bas. Plus grosse, elle contient plus d'eau et chauffe moins vite, mais sa paroi tient moins de pression."],
		},
		"attaches": {
			"vapeur": ["Vapeur", "La sortie, en haut, vers un tiroir ou une soupape."],
			"eau": ["Eau", "L'entrée d'eau. Il faut une pompe pour pousser contre la pression."],
		},
	},
	"tiroir": {
		"nom": "Tiroir de distribution", "court": "Tiroir",
		"quoi": "L'aiguilleur de la vapeur. En glissant, il ouvre tantôt l'entrée, tantôt la sortie du cylindre. Il n'a pas de réglage : tout dépend de ce qui pousse sa tige.",
		"reglages": {},
		"attaches": {
			"admission": ["Entrée", "La vapeur qui vient de la chaudière."],
			"cylindre": ["Cylindre", "À poser contre le cylindre. La vapeur y passe dans les deux sens."],
			"echappement": ["Échappement", "La vapeur qui a fini de pousser. Sans tuyau, elle part à l'air."],
			"tige": ["Tige", "Ce qui le fait glisser, en général un excentrique."],
		},
	},
	"cylindre": {
		"nom": "Cylindre à vapeur", "court": "Cylindre",
		"quoi": "La vapeur y pousse un piston, toujours du même côté. C'est ici que la chaleur devient un mouvement.",
		"reglages": {
			"diametre_m": ["Le diamètre", "Tirer la paroi. Plus large, il pousse plus fort, mais il boit plus de vapeur et sa paroi tient moins de pression."],
			"course_m": ["La course", "Tirer le bout ouvert. C'est la longueur que le piston peut parcourir. S'il va plus loin, il sort et la vapeur s'échappe."],
		},
		"attaches": {
			"lumiere": ["Lumière", "Le trou par où la vapeur entre et ressort."],
			"tige": ["Tige", "Ce que le piston pousse, par une bielle."],
		},
	},
	"soupape": {
		"nom": "Soupape de sûreté", "court": "Soupape",
		"quoi": "Un clapet tenu par un ressort. Quand la pression devient plus forte que le ressort, il s'ouvre tout seul et laisse partir de la vapeur.",
		"reglages": {
			"pression_pa": ["Le ressort", "Tirer la barre du haut. Plus haut, elle s'ouvre à une pression plus forte."],
		},
		"attaches": {
			"entree": ["Entrée", "La vapeur à surveiller. Posée sur une chaudière, elle s'y relie toute seule."],
		},
	},
	"pompe": {
		"nom": "Pompe à eau", "court": "Pompe",
		"quoi": "Un piston qui aspire l'eau en sortant et la repousse en rentrant. Elle a besoin d'un axe qui la fait aller et venir.",
		"reglages": {
			"diametre_m": ["Le diamètre", "Tirer la paroi. Plus large, elle prend plus d'eau à chaque tour, et elle est plus dure à pousser."],
			"course_m": ["La course", "Tirer le bout ouvert. C'est la longueur que le piston peut parcourir."],
		},
		"attaches": {
			"tige": ["Tige", "Ce qui fait aller et venir le piston."],
			"aspiration": ["Aspiration", "D'où vient l'eau : un puits ou une arrivée d'eau."],
			"refoulement": ["Refoulement", "Où va l'eau : une chaudière, ou dehors si rien n'est relié."],
		},
	},
	"manivelle": {
		"nom": "Manivelle", "court": "Manivelle",
		"quoi": "Un bras calé sur un axe. Elle change le va-et-vient d'un piston en rotation, ou l'inverse.",
		"reglages": {
			"rayon_m": ["Le bras", "Tirer le bout. Plus long, le piston fait tourner l'axe avec plus de force, mais il doit aller deux fois plus loin."],
			"phase_rad": ["L'angle", "Faire tourner le bout autour de l'axe. Il décide à quel moment du tour le piston est au fond."],
		},
		"attaches": {
			"maneton": ["Maneton", "Le bout du bras, où s'accroche la bielle."],
		},
	},
	"excentrique": {
		"nom": "Excentrique", "court": "Excentrique",
		"quoi": "Une toute petite manivelle, pour les mouvements courts et précis. Il sert surtout à faire glisser un tiroir au rythme de l'axe.",
		"reglages": {
			"phase_rad": ["L'angle", "Faire tourner le rond autour de l'axe. Il décide quand la vapeur entre et quand elle sort : trop tôt, trop tard, ou à l'envers."],
		},
		"attaches": {
			"maneton": ["Maneton", "Le centre du rond, où s'accroche la tige."],
		},
	},
	"volant": {
		"nom": "Volant d'inertie", "court": "Volant",
		"quoi": "Une roue lourde qui garde l'élan. Elle emmène la machine pendant les moments où rien ne pousse. On peut la lancer à la main.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord. Plus grand, il est plus dur à lancer et à arrêter, et la machine tourne plus rond."],
		},
		"attaches": {},
	},
	"roue": {
		"nom": "Roue", "court": "Roue",
		"quoi": "Elle fait rouler la machine. Ici elle tourne sur un rouleau, aussi dur à lancer que toute la machine et son conducteur. Dehors, il y en a une de chaque côté. Il en faut au moins deux, écartées, avec le bas à la même hauteur et plus bas que tout le reste. Si l'axe force trop, elle patine.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord. Plus grande, elle va plus vite pour un tour d'axe, mais elle pousse moins fort."],
			"directrice": ["Directrice", "Un clic la met sur un pivot : dehors, le conducteur la fait tourner à gauche et à droite. Le chariot avance de ce côté-là."],
		},
		"attaches": {},
	},
	"plateau": {
		"nom": "Plateau", "court": "Plateau",
		"quoi": "De quoi transporter, pour une machine qui a des roues. Pose-le derrière elles, à la hauteur du fond. Au bout, une rampe : baissée, un treuil y hisse un tronc trop lourd pour les bras. Chargé, il lui faut ses propres roues.",
		"reglages": {
			"longueur_m": ["La longueur", "Tirer le bout du fond. Plus long, il porte plus, mais il pèse plus loin."],
			"baisse": ["La rampe", "Un clic la baisse jusqu'au sol, un autre la lève. Levée, elle retient la charge."],
		},
		"attaches": {
			"levier": ["Levier", "À relier à une manette, pour manier la rampe."],
		},
	},
	"rateau": {
		"nom": "Râteau", "court": "Râteau",
		"quoi": "Un grand peigne au bout de deux bras, pour une machine qui a des roues. Posé près des roues de devant il pousse, près de celles de derrière il tire. Dehors il fait 2,4 m de large et ramasse en tas ce qui traîne : troncs, bûches, pierres.",
		"reglages": {
			"bras_m": ["Les bras", "Tirer leur bout. Les dents doivent dépasser les roues. Plus longs, ils pèsent plus loin et font pencher le chariot."],
			"baisse": ["Les dents", "Un clic les baisse jusqu'au sol, un autre les lève. Baissées, elles griffent et la machine force plus."],
		},
		"attaches": {
			"levier": ["Levier", "À relier à une manette, pour le baisser et le lever en conduisant."],
		},
	},
	"toupie": {
		"nom": "Toupie à roche", "court": "Toupie",
		"quoi": "Un rouleau hérissé de dents, au bout d'un bras qui coulisse. L'axe le fait tourner, un ressort l'appuie sur la roche, et ses dents l'arrachent par cailloux. Ici elle mord une roche d'essai. Dehors, pose-la devant les roues d'un chariot.",
		"reglages": {
			"bras_m": ["Le bras", "Tirer son bout. Il doit dépasser les roues, même rentré de 40 cm. Plus long, il porte plus haut, mais fait pencher le chariot."],
			"tete_m": ["Le rouleau", "Tirer son bord. Plus gros, il avance plus droit et arrache plus à chaque tour, mais il est plus dur à tourner."],
			"appui_n": ["Le ressort", "Glisser la plaque rouge. Trop mou, les dents glissent sur la roche. Trop dur, le moteur cale. Entre les deux, plus il appuie, plus elle arrache."],
			"baisse": ["Le bras, en hauteur", "Un clic le baisse au ras du sol, un autre le lève. Il met quelques secondes : c'est en le levant qu'on creuse tout un front de roche."],
		},
		"attaches": {
			"levier": ["Levier", "À relier à une manette, pour lever et baisser le bras en conduisant."],
		},
	},
	"engrenage": {
		"nom": "Engrenage", "court": "Engrenage",
		"quoi": "Une roue dentée. Deux roues qui se touchent tournent en sens inverse. La plus grande tourne moins vite, avec plus de force.",
		"reglages": {
			"dents": ["Les dents", "Tirer le bord. C'est le rapport entre les deux roues qui compte : deux fois plus de dents, deux fois moins vite."],
		},
		"attaches": {},
	},
	"poulie": {
		"nom": "Poulie", "court": "Poulie",
		"quoi": "Une roue qui en entraîne une autre de loin, par une courroie. Les deux tournent dans le même sens.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord. La plus petite des deux tourne plus vite, avec moins de force."],
		},
		"attaches": {
			"gorge": ["Courroie", "À relier à une autre poulie."],
		},
	},
	"treuil": {
		"nom": "Treuil", "court": "Treuil",
		"quoi": "Un tambour qui enroule une corde et soulève un poids. De quoi mesurer la force d'une machine. Dehors, il n'a plus de poids : sa corde traîne ce que tu y accroches.",
		"reglages": {
			"poids_kg": ["Le poids", "Tirer le bord du bloc. Plus gros, il faut plus de force pour le décoller du sol."],
		},
		"attaches": {},
	},
	"puits": {
		"nom": "Puits", "court": "Puits",
		"quoi": "De l'eau au fond d'un trou. Pompé vite, son niveau baisse, puis l'eau revient doucement.",
		"reglages": {
			"profondeur_m": ["La profondeur", "Tirer le fond. Plus profond, l'eau est plus dure à remonter."],
		},
		"attaches": {
			"eau": ["Eau", "À relier à l'aspiration d'une pompe."],
		},
	},
	"trou_eau": {
		"nom": "Arrivée d'eau", "court": "Eau",
		"quoi": "De l'eau sans limite, au bord de la feuille. Elle n'a pas de pression : il faut une pompe pour la prendre.",
		"reglages": {},
		"attaches": {
			"eau": ["Eau", "À relier à l'aspiration d'une pompe."],
		},
	},
	"trou_charbon": {
		"nom": "Arrivée de charbon", "court": "Charbon",
		"quoi": "Du charbon sans limite, au bord de la feuille. Un foyer qui y est relié ne s'éteint pas.",
		"reglages": {},
		"attaches": {
			"charbon": ["Charbon", "À relier à un foyer."],
		},
	},
	"trou_fumee": {
		"nom": "Sortie de fumée", "court": "Fumée",
		"quoi": "La cheminée, au bord de la feuille. Elle aide le feu à respirer.",
		"reglages": {},
		"attaches": {
			"fumee": ["Fumée", "À relier à un foyer."],
		},
	},
	"trou_axe": {
		"nom": "Sortie d'axe", "court": "Axe",
		"quoi": "Un passage pour un axe, au bord de la feuille. Une roue posée au même centre tourne avec lui.",
		"reglages": {},
		"attaches": {},
	},
	"trou_levier": {
		"nom": "Manette", "court": "Manette",
		"quoi": "La commande de la machine, au bord de la feuille. Une tringle la relie à un frein, un embrayage, un robinet, un interrupteur, un râteau, une toupie ou un plateau. Une fois la machine posée dehors, c'est elle qu'on a sous la main. Un clic la bascule.",
		"reglages": {
			"position": ["Le levier", "Penché à droite, la vapeur ou le courant passe, l'embrayage ou le frein est serré. Penché à gauche, c'est l'inverse. Entre les deux, à moitié."],
		},
		"attaches": {
			"tringle": ["Tringle", "Vers un levier. Une manette peut en tirer plusieurs à la fois."],
		},
	},
	"trou_fil": {
		"nom": "Prise", "court": "Prise",
		"quoi": "Un trou pour le courant, au bord de la feuille. Une fois la machine posée dehors, on y branche un câble vers la prise d'une autre machine. Le courant y passe dans les deux sens.",
		"reglages": {
			"essai_v": ["Courant d'essai", "Monter la réglette : la feuille fait comme si un câble amenait du courant. En bas, rien n'arrive. Dehors, seul un vrai câble compte."],
		},
		"attaches": {
			"fil": ["Fil", "Vers une dynamo ou une pile qui donne, ou vers une ampoule ou un moteur qui reçoit."],
		},
	},
	"aiguille": {
		"nom": "Aiguille et cadran", "court": "Aiguille",
		"quoi": "À poser sur un axe. Elle montre où il en est, sur un cadran partagé en soixante. Sur la roue d'une horloge, elle donne les secondes.",
		"reglages": {
			"rayon_m": ["Le cadran", "Tirer le bord. Plus grand, il se lit de plus loin, c'est tout."],
		},
		"attaches": {},
	},
	"robinet": {
		"nom": "Robinet", "court": "Robinet",
		"quoi": "Ouvre ou ferme un tuyau de vapeur. Un clic dessus suffit.",
		"reglages": {
			"ouverture": ["Le levier", "Le tirer pour n'ouvrir qu'un peu. Dans le sens du tuyau, il est ouvert ; en travers, fermé."],
		},
		"attaches": {
			"entree": ["Un côté", "La vapeur peut venir d'ici."],
			"sortie": ["L'autre côté", "Ou d'ici. Sans tuyau, elle part à l'air."],
			"levier": ["Levier", "À relier à une manette, pour le manœuvrer du dehors, ou à un régulateur à boules, qui le fermera tout seul."],
		},
	},
	"sifflet": {
		"nom": "Sifflet à vapeur", "court": "Sifflet",
		"quoi": "Un tube qui chante quand la vapeur y passe. Plusieurs sifflets et des robinets font un orgue.",
		"reglages": {
			"longueur_m": ["La longueur", "Tirer le haut du tube. Plus long, le son est plus grave."],
		},
		"attaches": {
			"entree": ["Vapeur", "La vapeur qui le fait chanter. Il en mange un peu."],
		},
	},
	"roue_pales": {
		"nom": "Roue à pales", "court": "Roue à pales",
		"quoi": "Le moteur le plus simple : un jet d'eau ou de vapeur pousse ses pales, et elle tourne. Elle démarre toute seule.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord. Plus grande, elle tourne moins vite, avec plus de force."],
		},
		"attaches": {
			"jet": ["Jet de vapeur", "Relié à une chaudière. Le jet est très rapide mais léger : il aime les petites roues."],
			"eau": ["Jet d'eau", "Relié à une chute d'eau. Lent et lourd, il pousse fort."],
		},
	},
	"lampe": {
		"nom": "Lampe à dynamo", "court": "Lampe",
		"quoi": "À poser sur un axe. Quand il tourne, la bobine fait du courant et la lampe s'allume. Trop vite, elle grille. R la répare.",
		"reglages": {
			"tours": ["Le fil", "Tirer le bord de la bobine. Plus de fil, elle éclaire à plus petite vitesse, mais freine plus l'axe."],
		},
		"attaches": {},
	},
	"marteau": {
		"nom": "Marteau-pilon", "court": "Marteau",
		"quoi": "À poser sur un axe. À chaque demi-tour, une dent soulève la masse, puis la lâche. Si l'axe va trop vite, elle n'a pas le temps de retomber. Ici elle frappe une pierre d'essai. Dehors, elle fend la vraie roche, si elle est à portée du bout de sa course.",
		"reglages": {
			"masse_kg": ["La masse", "Tirer son côté. Plus lourde, elle frappe plus fort, et il faut plus de force pour la lever. Un petit marteau écrase la roche sans la fendre : il en faut un de 90 kg au moins."],
			"vise": ["Où il frappe", "Tirer sa queue, en haut ou de côté : sa tête va à l'opposé. Couché, un ressort le lance, aussi fort que son poids."],
		},
		"attaches": {},
	},
	"embrayage": {
		"nom": "Poulie à embrayage", "court": "Embrayage",
		"quoi": "Une poulie que l'on peut détacher de son axe. Le moteur tourne déjà, et la charge ne démarre que quand tu serres. Un clic sur le levier suffit.",
		"reglages": {
			"rayon_m": ["Le rayon", "Tirer le bord, comme une poulie."],
			"serrage": ["Le levier", "En haut, les disques sont serrés et tout passe. En bas, rien. Entre les deux, ils glissent et la charge démarre en douceur."],
		},
		"attaches": {
			"gorge": ["Courroie", "À relier à une poulie."],
			"levier": ["Levier", "À relier à une manette : sans elle, personne ne peut l'atteindre une fois la machine posée dehors."],
		},
	},
	"frein": {
		"nom": "Frein", "court": "Frein",
		"quoi": "À poser sur un axe. Deux mâchoires serrent un disque et changent son élan en chaleur. Un clic sur le levier serre ou lâche.",
		"reglages": {
			"serrage": ["Le levier", "Le tirer vers le haut pour serrer. À moitié serré, il ralentit sans arrêter."],
		},
		"attaches": {
			"levier": ["Levier", "À relier à une manette : sans elle, personne ne peut l'atteindre une fois la machine posée dehors."],
		},
	},
	"ressort": {
		"nom": "Ressort à spirale", "court": "Ressort",
		"quoi": "À poser sur un axe. Une lame d'acier enroulée garde l'effort qu'on lui donne, et le rend en se détendant. Il se remonte avec sa clé, ou en tournant l'axe à la main.",
		"reglages": {
			"raideur_nm_rad": ["La lame", "Tirer le bord de la spirale. Plus il y a d'acier, plus elle pousse fort, et plus elle est grosse."],
			"remonte_tours": ["La clé", "Glisser à droite ou à gauche pour le remonter dans un sens ou dans l'autre. Elle tourne l'autre bout de la lame, donc l'axe ne bouge pas. La barre jaune montre ce qu'il lui reste."],
		},
		"attaches": {},
	},
	"cliquet": {
		"nom": "Roue à cliquet", "court": "Cliquet",
		"quoi": "À poser sur un axe. Un doigt glisse sur les dents dans un sens et les bloque dans l'autre : l'axe ne peut plus revenir en arrière, sauf jusqu'à la dent d'avant.",
		"reglages": {
			"sens": ["Le doigt", "Un clic le retourne, et change le sens permis."],
		},
		"attaches": {},
	},
	"balancier": {
		"nom": "Balancier d'horloge", "court": "Balancier",
		"quoi": "Il pend à une ancre, au-dessus d'une roue dentée à poser sur un axe. À chaque passage, un bec de l'ancre lâche une dent, qui le pousse un peu, et l'autre bec arrête la suivante. Seul, le frottement l'arrête vite : il lui faut un ressort ou un poids qui pousse la roue. Un clic le lance.",
		"reglages": {
			"longueur_m": ["La longueur", "Tirer le disque du bas. Plus long, il bat plus lentement. Son poids n'y change rien."],
		},
		"attaches": {},
	},
	"regulateur": {
		"nom": "Régulateur à boules", "court": "Régulateur",
		"quoi": "À poser sur un axe. Quand il tourne trop vite, ses boules s'écartent et ferment un robinet. La machine garde sa vitesse, même quand la charge change.",
		"reglages": {
			"contrepoids_kg": ["Le contrepoids", "Tirer le côté du bloc. Plus lourd, les boules s'écartent plus tard et la machine tourne plus vite."],
		},
		"attaches": {
			"bras": ["Bras", "À relier au levier d'un robinet, sur le tuyau de vapeur, ou à celui d'un frein."],
		},
	},
	"sirene": {
		"nom": "Sirène", "court": "Sirène",
		"quoi": "Un disque percé qui hache un jet de vapeur. Chaque trou qui passe fait un souffle, et à grande vitesse les souffles font une note. Plus l'axe accélère, plus elle monte.",
		"reglages": {
			"trous": ["Les trous", "Tirer le bord du disque. Deux fois plus de trous, et la note monte d'une octave."],
		},
		"attaches": {
			"entree": ["Vapeur", "Le jet qui souffle sur les trous."],
		},
	},
	"pile": {
		"nom": "Pile", "court": "Pile",
		"quoi": "Des disques de cuivre et de zinc empilés, avec du carton mouillé d'eau salée entre eux. Elle pousse le courant dans un fil. Il revient par le bâti de la machine, donc un seul fil suffit. Le zinc s'use.",
		"reglages": {
			"etages": ["Les étages", "Tirer le haut. Plus d'étages, elle pousse le courant plus fort."],
		},
		"attaches": {
			"fil": ["Fil", "Vers une ampoule, un moteur ou un interrupteur. Plusieurs fils peuvent partir d'ici."],
		},
	},
	"dynamo": {
		"nom": "Moteur électrique", "court": "Moteur",
		"quoi": "Une bobine entre deux aimants, à poser sur un axe. Donne-lui du courant, il tourne. Fais-le tourner, il donne du courant : c'est alors une dynamo.",
		"reglages": {
			"tours": ["Le fil", "Tirer le bord de la bobine. Plus de fil, il tourne moins vite et plus fort. En dynamo, il pousse le courant plus fort."],
		},
		"attaches": {
			"fil": ["Fil", "Vers une pile, une ampoule ou un autre moteur."],
		},
	},
	"ampoule": {
		"nom": "Ampoule", "court": "Ampoule",
		"quoi": "Un filament si fin que le courant le chauffe à blanc. Avec trop de courant, il fond. R la répare.",
		"reglages": {},
		"attaches": {
			"fil": ["Fil", "Ce qui l'alimente : une pile ou une dynamo."],
		},
	},
	"interrupteur": {
		"nom": "Interrupteur", "court": "Interrupteur",
		"quoi": "Une lame de cuivre qui ferme ou coupe un fil. Un clic suffit.",
		"reglages": {
			"ferme": ["La lame", "Baissée, le courant passe. Levée, il ne passe plus."],
		},
		"attaches": {
			"gauche": ["Un côté", "Un fil."],
			"droite": ["L'autre côté", "L'autre fil."],
			"levier": ["Levier", "À relier à une manette, pour couper le courant depuis le bord."],
		},
	},
	"trou_chute": {
		"nom": "Chute d'eau", "court": "Chute d'eau",
		"quoi": "De l'eau qui tombe de haut, sans limite. De quoi faire tourner une roue à pales sans feu.",
		"reglages": {
			"hauteur_m": ["La hauteur", "Tirer le haut de la colonne. De plus haut, l'eau sort plus vite et il en vient plus."],
		},
		"attaches": {
			"eau": ["Eau", "À relier à une roue à pales."],
		},
	},
}

## Les liens, par nature de l'attache.
const LIENS := {
	"gaz": {
		"nom": "Tuyau de vapeur",
		"quoi": "La vapeur y va du côté où la pression est forte vers celui où elle est faible. Contre une chaudière, son joint fuit quand la pression est trop forte.",
		"reglages": {
			"aire_m2": ["L'ouverture", "Tirer le rond vers le haut ou le bas. Plus étroit, il freine la vapeur."],
		},
	},
	"eau": {"nom": "Tuyau d'eau", "quoi": "Mène l'eau à une pompe, ou d'une pompe à une chaudière.", "reglages": {}},
	"chute": {"nom": "Conduite forcée", "quoi": "Mène l'eau d'une chute aux pales d'une roue.", "reglages": {}},
	"charbon": {"nom": "Goulotte à charbon", "quoi": "Apporte le charbon au foyer.", "reglages": {}},
	"fumee": {"nom": "Conduit de fumée", "quoi": "Emmène la fumée du foyer.", "reglages": {}},
	"courroie": {
		"nom": "Courroie",
		"quoi": "Une bande tendue entre deux poulies. Si l'effort est trop grand, elle glisse et chauffe, et elle accroche encore moins. Elle devient alors orange.",
		"reglages": {},
	},
	"fil": {
		"nom": "Fil électrique",
		"quoi": "Mène le courant. Tout ce que des fils relient reçoit la même tension. Les points verts montrent où va le courant.",
		"reglages": {},
	},
	"bras": {"nom": "Tringle", "quoi": "Une barre qui tire un levier de loin, depuis une manette ou des boules.", "reglages": {}},
	"pousse": {
		"nom": "Bielle",
		"quoi": "Une barre entre une tige et une manivelle. Sa longueur suit la distance entre les deux pièces. Trop courte, elle bloque tout et devient orange.",
		"reglages": {},
	},
}

const COMMANDES := [
	["Clic maintenu", "poser, déplacer, régler, relier"], ["Clic droit", "retirer"], ["Maj", "choisir plusieurs pièces"],
	["Molette", "zoom"], ["Espace", "pause"], ["Tab", "sortir"],
]

const COMMANDES_VOLUME := [
	["Clic maintenu", "poser, déplacer, relier"], ["Dans le vide", "tourner"], ["Clic droit", "retirer, glisser la vue"],
	["Molette", "zoom, profondeur si tu tiens une pièce"], ["V", "à plat"], ["Tab", "sortir"],
]

## Les modèles à calquer : [nom, à quoi ça ressemble].
const MODELES := {
	"roue_a_eau": ["Roue à eau", "De l'eau tombe sur une roue, et une lampe s'allume. Pour commencer."],
	"marmite_qui_siffle": ["Marmite qui siffle", "Du feu, de l'eau, un robinet. Le premier pas avec la vapeur."],
	"roue_a_vapeur": ["Roue à vapeur", "Un jet de vapeur sur une roue. Un vrai moteur, sans piston."],
	"moteur": ["Machine à vapeur", "Piston, bielle, tiroir et volant. Plus forte, avec moins de charbon."],
	"moteur_serre": ["Machine à vapeur serrée", "La même, rangée en profondeur : la chaudière passe derrière, et une dynamo allume une ampoule."],
	"avec_marteau": ["Marteau-pilon", "La machine à vapeur soulève un marteau et le lâche."],
	"avec_pompe": ["Vider un puits", "La machine à vapeur fait marcher une pompe."],
	"horloge": ["Horloge", "Un ressort, une ancre, un balancier d'un mètre et deux aiguilles. Elle s'arrête quand le ressort est à bout."],
	"marteau_a_ressort": ["Marteau à ressort", "Un ressort remonté, tenu par un frein. Lâche la manette, au bord."],
	"pile_et_moteur": ["Grue électrique", "Une pile, un interrupteur et un moteur qui soulève un poids."],
	"courant_au_loin": ["Courant au loin", "L'eau fait tourner une dynamo, et le courant lève un marteau plus loin."],
	"sirene": ["Sirène", "La vapeur lance un disque percé. La note monte avec la vitesse."],
	"machine_reglee": ["Machine réglée", "La machine à vapeur, avec des boules qui l'empêchent de s'emballer et une manette qui coupe la vapeur."],
	"treuil_a_vapeur": ["Treuil à vapeur", "La machine réglée, un embrayage et un tambour. Dehors, sa corde traîne les troncs."],
	"chariot_a_vapeur": ["Chariot à vapeur", "La machine réglée, des embrayages, un frein et des roues. Dehors, on monte dessus et on roule."],
	"tracteur_a_rateau": ["Tracteur à râteau", "Le chariot, avec un grand peigne devant qu'on baisse pour ratisser."],
	"chariot_a_plateau": ["Chariot à plateau", "Un plateau derrière, une rampe, et un treuil. Il charge lui-même les troncs trop lourds pour toi."],
	"foreuse": ["Foreuse", "Le chariot, avec une toupie devant qui arrache la roche. Approche, freine, et lève le bras doucement."],
	"chariot_a_marteau": ["Chariot à marteau", "Le chariot, avec un gros marteau couché devant qui fend les rochers."],
	"lampadaire": ["Lampadaire", "Une ampoule en haut, une manette en bas, une prise. Dehors, il lui faut un câble."],
	"centrale": ["Centrale", "La machine réglée et une dynamo, avec une prise. Dehors, elle éclaire au bout d'un câble."],
}

## Ce que dit sim/diagnostic.gd : ce qui manque, ou ce qui bloque.
const CONSTATS := {
	"cylindre_lumiere": "rien ne lui amène la vapeur. Il lui faut un tiroir, posé contre sa lumière.",
	"cylindre_tige": "sa tige ne pousse rien. Relie-la au bout d'une manivelle.",
	"tiroir_cylindre": "il n'est pas contre un cylindre.",
	"tiroir_admission": "la vapeur ne lui arrive pas. Relie son entrée à la chaudière.",
	"tiroir_tige": "rien ne le fait glisser. Relie sa tige à un excentrique, sur le même axe que la manivelle.",
	"pompe_tige": "rien ne bouge son piston. Relie sa tige au bout d'une manivelle.",
	"pompe_aspiration": "elle n'a pas d'eau à prendre. Relie-la à un puits ou à une arrivée d'eau.",
	"soupape_entree": "elle ne surveille rien. Pose-la sur une chaudière.",
	"sifflet_entree": "il n'a pas de vapeur.",
	"robinet_entree": "un de ses côtés n'est relié à rien.",
	"robinet_sortie": "un de ses côtés n'est relié à rien.",
	"robinet_ferme": "il est fermé. Un clic l'ouvre.",
	"poulie_gorge": "il lui manque une courroie vers une autre poulie.",
	"embrayage_gorge": "il lui manque une courroie vers une poulie.",
	"embrayage_ouvert": "il est desserré, rien ne passe. Un clic sur son levier, ou sur sa manette, le serre.",
	"trou_levier_tringle": "elle ne manœuvre rien. Relie-la au levier d'un frein, d'un embrayage, d'un robinet, d'un interrupteur, d'un râteau, d'une toupie ou d'un plateau.",
	"trou_fil_fil": "aucun fil n'y mène. Relie-la à ce qui donne du courant, ou à ce qui en reçoit.",
	"roue_seule": "une seule ne tient pas debout. Il en faut une autre, plus loin.",
	"roue_haute": "elle ne touchera pas le sol : une autre roue descend plus bas.",
	"roue_frotte": "le bas de la machine descend plus bas qu'elle, et frottera par terre.",
	"roue_tout_droit": "aucune roue n'est directrice : le chariot n'ira que tout droit. Un clic en change une.",
	"roue_patine": "elle patine : elle force trop pour le poids qu'elle porte.",
	"plateau_sans_roues": "il lui faut une machine qui roule. Ajoute des roues.",
	"plateau_bas": "il est trop près du sol, il frottera. Pose-le plus haut.",
	"rateau_sans_roues": "il lui faut une machine qui roule. Ajoute des roues.",
	"rateau_haut": "ses dents ne descendent pas jusqu'au sol. Pose-le plus bas, ou allonge ses bras.",
	"rateau_court": "ses dents tombent sur une roue. Allonge ses bras, ou avance-le.",
	"toupie_cale": "elle cale : son ressort appuie trop fort, ou l'axe n'a pas assez de force. Démultiplie avec un engrenage, ou desserre le ressort.",
	"toupie_effleure": "ses dents glissent sur la roche sans mordre. Serre son ressort.",
	"toupie_courte": "son rouleau touchera une roue quand le bras rentrera. Allonge le bras, ou avance-la.",
	"frein_serre": "il est serré. Un clic sur son levier, ou sur sa manette, le lâche.",
	"ressort_detendu": "il est détendu. Glisse sa clé, ou tourne l'axe à la main.",
	"balancier_arrete": "il ne bat plus. Un clic le lance, mais il faut quelque chose qui pousse sa roue, comme un ressort remonté.",
	"regulateur_bras": "il ne ferme rien. Relie son bras au levier d'un robinet.",
	"sirene_entree": "elle n'a pas de vapeur.",
	"sirene_arretee": "son axe ne tourne pas, elle ne fait que souffler.",
	"pile_fil": "aucun fil n'en part.",
	"pile_vide": "son zinc est usé. R la refait à neuf.",
	"dynamo_fil": "aucun fil n'y arrive. Relie-le à une pile, ou à une ampoule s'il sert de dynamo.",
	"ampoule_fil": "aucun courant ne lui arrive. Relie-la à une pile ou à une dynamo.",
	"interrupteur_gauche": "un de ses côtés n'a pas de fil.",
	"interrupteur_droite": "un de ses côtés n'a pas de fil.",
	"interrupteur_ouvert": "il est ouvert. Un clic le ferme.",
	"manivelle_maneton": "rien n'est accroché à son bout.",
	"excentrique_maneton": "il ne pousse aucun tiroir.",
	"roue_sans_jet": "rien ne la pousse. Relie-la à une chute d'eau ou à une chaudière.",
	"foyer_seul": "il ne chauffe rien. Une chaudière doit être posée juste au-dessus.",
	"foyer_charbon": "sans arrivée de charbon, il s'éteindra quand son tas sera fini.",
	"foyer_eteint": "il n'a plus de charbon.",
	"foyer_fumee": "sans sortie de fumée, son feu étouffe.",
	"chaudiere_vide": "elle n'a plus d'eau. R la remplit, une pompe aussi.",
	"chaudiere_sans_feu": "rien ne la chauffe. Glisse un foyer dessous.",
	"eclate": "la pression l'a fait éclater. R la répare.",
	"trop_pres": "trop près de l'axe : la bielle est trop courte pour faire le tour. Éloigne-le.",
	"piston_sort": "sa course est trop courte pour cette manivelle : le piston sort.",
	"calage": "il va en même temps que la manivelle, la vapeur entre au mauvais moment. Fais tourner son rond autour de l'axe.",
	"lampe_grillee": "trop de courant, le filament a fondu. R la répare.",
	"engrenages_coinces": "ces roues se bloquent entre elles.",
	"courroie_travers": "sa courroie part de travers. Mets les deux poulies à la même profondeur.",
	"engrenage_decale": "sa voisine n'est pas à la même profondeur, les dents ne se touchent pas.",
	"courroie_glisse": "l'effort est trop grand, elle glisse.",
}

## Le banc d'essai. Les chiffres viennent des mesures.
const BANC := "Le banc retient l'axe de la machine et mesure ce qu'elle donne à chaque vitesse."
const CIELS := {"plaine": "Plaine", "sommet": "Sommet", "feu": "Planète de feu", "toxique": "Planète toxique", "glace": "Planète de glace"}
const BANC_PUISSANCE := "Puissance (W)"
const BANC_VITESSE := "Vitesse (tours/min)"
const BANC_MESURE := "Mesure en cours."
const BANC_BILAN := "Au mieux %s à %s, sous %s.\nElle brûle alors %s de bois par heure, et %s de la chaleur devient du mouvement.\nSi rien ne la retient, elle monte à %s."
const BANC_ROULE := "\nSur ses rouleaux, elle roule en ce moment à [b]%s km/h[/b]."
const BANC_TOUPIE := "\nSa toupie arrache en ce moment [b]%d kg[/b] de roche par minute. À la pioche, sur un gros rocher : 36."
const BANC_MARTEAU := "\nSon dernier coup de marteau : [b]%d J[/b]. Un coup de pioche : 165."
const BANC_DEFAUTS := {
	"sans_moteur": "Rien à mesurer : le banc essaie les machines à feu, et il faut un foyer sous une chaudière.",
	"sans_axe": "Rien à mesurer : aucun axe ne peut tourner.",
	"sans_force": "Ici, elle ne donne rien : elle demande plus de chaleur que son feu n'en fournit, ou ne pousse pas.",
}

const VIDE := "Feuille vide. Prends une pièce à gauche, ou ouvre « Modèles »."
const ELAN := "Tout est prêt : lance la grande roue à la main, dans le sens de la flèche."
const EN_PAUSE := "En pause. On peut construire, Espace pour reprendre."
const CALQUE_FINI := "Le modèle est complet."
const PROFONDEUR := "Molette : plus loin ou plus près. Sur un axe, la pièce glisse à la place libre."
const RELIER := "Lâche sur un point allumé, ou n'importe où sur la pièce à relier."


## Le texte d'un lien. Une bielle ou une tringle se relie dans les deux sens.
static func lien(nature: String) -> Dictionary:
	return LIENS[{"tourne": "pousse", "levier": "bras"}.get(nature, nature)]


static func attache(type: String, port: String) -> String:
	return PIECES[type].attaches[port][0].to_lower()


static func refus(type_de: String, port_de: String, type_vers: String) -> String:
	if type_vers == "":
		return "« %s » doit finir sur une autre pièce." % PIECES[type_de].attaches[port_de][0]
	return "%s : aucune attache ne va avec « %s » de la pièce « %s »." % [PIECES[type_vers].nom, attache(type_de, port_de), PIECES[type_de].court]
