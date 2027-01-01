extends RefCounted
## Les textes du monde bleu : le nom de chaque objet, à quoi il sert, ce que changent ses réglages.
## Ils décrivent ce que fait la simulation. Ils ne disent pas comment réussir une machine, et ne donnent pas de chiffre.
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
		"quoi": "Un tambour qui enroule une corde et soulève un poids. De quoi mesurer la force d'une machine.",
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
	"exemple": {
		"nom": "Machine d'exemple", "court": "Exemple",
		"quoi": "Une machine à vapeur complète qui vide un puits. À poser, à regarder tourner et à démonter.",
		"reglages": {},
		"attaches": {},
	},
	"vide": {
		"nom": "Feuille blanche", "court": "Effacer",
		"quoi": "Retire toutes les pièces d'un coup. Ctrl+Z les fait revenir.",
		"reglages": {},
		"attaches": {},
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
	"charbon": {"nom": "Goulotte à charbon", "quoi": "Apporte le charbon au foyer.", "reglages": {}},
	"fumee": {"nom": "Conduit de fumée", "quoi": "Emmène la fumée du foyer.", "reglages": {}},
	"courroie": {
		"nom": "Courroie",
		"quoi": "Une bande tendue entre deux poulies. Si l'effort est trop grand, elle glisse et chauffe, et elle accroche encore moins. Elle devient alors orange.",
		"reglages": {},
	},
	"pousse": {
		"nom": "Bielle",
		"quoi": "Une barre entre une tige et une manivelle. Sa longueur suit la distance entre les deux pièces. Trop courte, elle bloque tout et devient orange.",
		"reglages": {},
	},
}

const COMMANDES := [
	["Clic maintenu", "poser, déplacer, régler, relier"], ["Clic droit", "retirer"], ["Molette", "zoom"],
	["Ctrl+Z", "annuler"], ["R", "remettre à zéro"], ["Tab", "sortir"],
]


## Le texte d'un lien. Une bielle se relie dans les deux sens.
static func lien(nature: String) -> Dictionary:
	return LIENS["pousse" if nature == "tourne" else nature]
