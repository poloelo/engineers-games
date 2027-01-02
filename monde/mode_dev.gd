extends RefCounted
## Le mode dev : le panneau F1, les valeurs F3, le vol F4. Il n'existe que quand on lance le jeu
## depuis Godot, ou avec « -- --dev ». Dans un jeu exporté, rien n'en est visible.
## Il suit la partie : une « Nouvelle partie » n'en a pas, une « Partie en dev » l'a. Voir jeu.dev.

static var permis := OS.has_feature("editor") or "--dev" in OS.get_cmdline_user_args()
static var actif := permis
