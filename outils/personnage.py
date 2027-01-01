"""Fabrique le personnage provisoire : monde/modeles/personnage.glb et personnage_bras.glb.

Chaque morceau est un mesh nommé `matiere_forme` : vue/personnage.gd montre ceux qu'on a choisis et leur donne leur couleur.
  python3 outils/personnage.py
Un fichier fait ailleurs le remplace, s'il garde ces noms. Mètres, Y vers le haut, pieds à zéro, regard vers -Z.
"""
import sys
from pathlib import Path
import numpy as np
import trimesh
sys.path.insert(0, str(Path(__file__).resolve().parent))
from modeles import Grille, union, moins, maille, MODELES


def deux(f):
    """La même chose à gauche et à droite."""
    a, b = f(-1), f(1)
    return np.minimum(a, b)


def douce(*ds, k=0.03):
    d = ds[0]
    for e in ds[1:]:
        d = union(d, e, k)
    return d


def teinte(creux=0.25, sombre_en_bas=0.0):
    """Blanc, un peu plus sombre dans les dessous : la couleur vient du jeu."""
    def f(p, n):
        v = 1.0 - creux * np.clip(-n[:, 1], 0, 1) - sombre_en_bas * np.clip(1 - (p[:, 1] - p[:, 1].min()) / np.ptp(p[:, 1]), 0, 1)
        v += 0.035 * np.sin(p[:, 0] * 31 + np.sin(p[:, 1] * 23) * 2) * np.sin(p[:, 1] * 17 + p[:, 2] * 19)
        return np.stack([v, v, v], 1)
    return f


TETE = np.array([0.0, 1.635, -0.014])


def grille(bas, haut, finesse, graine=1):
    return Grille(bas, haut, finesse, graine)


def tete():
    g = grille((-0.13, 1.40, -0.16), (0.13, 1.79, 0.13), 180)
    x = np.abs(g.x)
    c = TETE
    crane = g.boule(c + [0, 0.045, 0.018], (0.076, 0.090, 0.095))
    face = g.boule(c + [0, -0.020, -0.028], (0.062, 0.088, 0.066))
    machoire = np.minimum(g.tige(c + [0.046, -0.055, 0.005], c + [0.014, -0.098, -0.062], 0.020, 0.017),
                          g.tige(c + [-0.046, -0.055, 0.005], c + [-0.014, -0.098, -0.062], 0.020, 0.017))
    menton = g.boule(c + [0, -0.098, -0.070], (0.019, 0.015, 0.014))
    d = douce(crane, face, k=0.05)
    d = douce(d, machoire, menton, k=0.035)
    # Pommettes, arcade, nez, lèvres.
    d = douce(d, deux(lambda s: g.boule(c + [0.040 * s, -0.020, -0.072], (0.020, 0.013, 0.014))), k=0.03)
    d = moins(d, deux(lambda s: g.boule(c + [0.029 * s, 0.010, -0.100], (0.019, 0.013, 0.016))), 0.018)
    d = douce(d, deux(lambda s: g.tige(c + [0.012 * s, 0.029, -0.090], c + [0.044 * s, 0.029, -0.074], 0.0062, 0.0055)), k=0.016)
    d = douce(d, g.tige(c + [0, 0.016, -0.092], c + [0, -0.024, -0.113], 0.0065, 0.0095), k=0.012)
    d = douce(d, deux(lambda s: g.boule(c + [0.010 * s, -0.029, -0.100], (0.0075, 0.0065, 0.009))), k=0.008)
    d = douce(d, g.boule(c + [0, -0.0545, -0.0905], (0.021, 0.0055, 0.009)), k=0.007)
    d = douce(d, g.boule(c + [0, -0.0670, -0.0900], (0.018, 0.0065, 0.009)), k=0.007)
    d = moins(d, g.tige(c + [-0.022, -0.0605, -0.096], c + [0.022, -0.0605, -0.096], 0.0016, 0.0016), 0.004)
    # Oreilles.
    oreille = deux(lambda s: g.boule(c + [0.077 * s, -0.004, 0.012], (0.009, 0.029, 0.017)))
    oreille = moins(oreille, deux(lambda s: g.boule(c + [0.086 * s, -0.001, 0.006], (0.007, 0.017, 0.009))), 0.006)
    d = douce(d, oreille, k=0.008)
    cou = g.tige((0, 1.42, 0.022), c + [0, -0.045, 0.014], 0.055, 0.049)
    d = douce(d, cou, k=0.02)

    def rose(p, n):
        v = teinte(0.2)(p, n)
        q = p - c
        levre = np.exp(-((q[:, 0] / 0.020) ** 2 + ((q[:, 1] + 0.0605) / 0.010) ** 2)) * (q[:, 2] < -0.07)
        joue = np.exp(-(((np.abs(q[:, 0]) - 0.042) / 0.02) ** 2 + ((q[:, 1] + 0.03) / 0.02) ** 2)) * (q[:, 2] < -0.03)
        orbite = np.exp(-(((np.abs(q[:, 0]) - 0.030) / 0.017) ** 2 + ((q[:, 1] - 0.012) / 0.011) ** 2)) * (q[:, 2] < -0.05)
        v = v * (1 - 0.42 * levre[:, None] * [0.35, 1.0, 0.9]) * (1 - 0.13 * joue[:, None] * [0, 1, 1]) * (1 - 0.24 * orbite[:, None])
        return v
    return maille(g, d, 7000, rose, False)


def yeux():
    """Blanc de l'œil, iris et paupière, peints sur une boule."""
    ms = []
    for s in (-1, 1):
        m = trimesh.creation.icosphere(subdivisions=4, radius=0.0128)
        p = m.vertices / 0.0128
        r = np.hypot(p[:, 0] + 0.02 * s, p[:, 1])
        v = np.tile([0.86, 0.85, 0.82], (len(p), 1))
        v[(p[:, 2] < 0) & (r < 0.52)] = [0.24, 0.20, 0.15]
        v[(p[:, 2] < 0) & (r < 0.24)] = [0.03, 0.03, 0.04]
        m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=(np.hstack([v, np.ones((len(v), 1))]) * 255).astype(np.uint8))
        m.apply_translation(TETE + [0.0295 * s, 0.0085, -0.0765])
        ms.append(m)
    return trimesh.util.concatenate(ms)


def paupieres():
    g = grille((-0.055, 1.620, -0.107), (0.055, 1.675, -0.057), 120)
    c = TETE
    o = lambda s: c + [0.0295 * s, 0.0085, -0.0765]
    def une(s):
        coque = np.maximum(g.boule(o(s), 0.0150), -g.boule(o(s), 0.0129))
        y = g.y - o(s)[1] + 0.12 * (g.z - o(s)[2])
        return np.maximum(coque, np.minimum(0.0052 - y, y + 0.0062) * 0.9)
    return maille(g, deux(une), 1200, teinte(0.1), False)


def sourcils():
    g = grille((-0.06, 1.645, -0.12), (0.06, 1.695, -0.05), 110)
    c = TETE
    d = deux(lambda s: np.minimum(g.tige(c + [0.014 * s, 0.0300, -0.0985], c + [0.033 * s, 0.0345, -0.0905], 0.0030, 0.0034),
                                  g.tige(c + [0.033 * s, 0.0345, -0.0905], c + [0.050 * s, 0.0265, -0.0715], 0.0034, 0.0014)))
    return maille(g, d, 500, teinte(0.1), False)


def _crane(g, plus):
    c = TETE
    return douce(g.boule(c + [0, 0.045, 0.018], np.array((0.076, 0.090, 0.095)) + plus), g.boule(c + [0, -0.012, 0.022], np.array((0.066, 0.075, 0.078)) + plus), k=0.03)


def _front(g, haut, recul=0.0):
    """Négatif là où il y a des cheveux : derrière l'oreille, au-dessus du front."""
    q = g.y - TETE[1]
    z = g.z - TETE[2]
    ligne = np.where(z < -0.02, haut, np.where(z < 0.03, haut - (z + 0.02) * 1.5, -0.02 - (z - 0.03) * 1.6))
    ligne = ligne + 0.10 * np.maximum(np.abs(g.x) - 0.030, 0) * (z < -0.02) * -1.0 + recul * np.exp(-((np.abs(g.x) - 0.035) / 0.014) ** 2) * (z < -0.03)
    return ligne - q


def _meches(g, d, pas, force, axe):
    """Des mèches : des creux dans le sens du peigne."""
    return d + force * np.abs(np.sin(axe / pas * np.pi + 2.5 * g.bruit(0.05)))


def cheveux_ras():
    g = grille((-0.11, 1.49, -0.13), (0.11, 1.79, 0.14), 150)
    d = np.maximum(_crane(g, 0.0055), _front(g, 0.066, 0.016))
    return maille(g, d + 0.0012 * g.bruit(0.012), 3000, teinte(0.3), False)


def cheveux_court():
    g = grille((-0.13, 1.49, -0.16), (0.13, 1.83, 0.15), 160, 3)
    dessus = np.maximum(_crane(g, 0.019), _front(g, 0.071, 0.006))
    meche = union(g.tige(TETE + [-0.035, 0.108, -0.060], TETE + [0.046, 0.085, -0.094], 0.024, 0.014), g.tige(TETE + [-0.045, 0.100, -0.045], TETE + [-0.058, 0.060, -0.066], 0.020, 0.010), 0.02)
    d = union(dessus, meche, 0.025)
    d = _meches(g, d, 0.016, 0.0050, g.x + 0.45 * g.z)
    return maille(g, d, 4500, teinte(0.35), False)


def cheveux_long():
    g = grille((-0.15, 1.31, -0.16), (0.15, 1.83, 0.18), 190, 5)
    c = TETE
    d = np.maximum(_crane(g, 0.020), _front(g, 0.068, 0.0))
    d = union(d, deux(lambda s: g.tige(c + [0.010 * s, 0.128, -0.040], c + [0.070 * s, 0.052, -0.062], 0.018, 0.015)), 0.02)
    d = union(d, deux(lambda s: union(g.tige(c + [0.070 * s, 0.052, -0.058], c + [0.084 * s, -0.060, -0.030], 0.016, 0.018), g.tige(c + [0.084 * s, -0.060, -0.030], c + [0.088 * s, -0.175, -0.012], 0.018, 0.009), 0.02)), 0.02)
    nuque = douce(g.boule(c + [0, -0.03, 0.060], (0.086, 0.10, 0.052)), g.boule(c + [0, -0.145, 0.070], (0.092, 0.115, 0.036)), k=0.05)
    d = union(d, nuque, 0.03)
    d = _meches(g, d, 0.017, 0.0055, np.arctan2(g.x, 0.10 + np.abs(g.z)) * 0.14 + 0.02 * g.y)
    return maille(g, d, 6500, teinte(0.35), False)


def cheveux_attache():
    g = grille((-0.13, 1.47, -0.16), (0.13, 1.83, 0.22), 180, 7)
    c = TETE
    d = np.maximum(_crane(g, 0.0125), _front(g, 0.068, 0.006))
    d = _meches(g, d, 0.014, 0.0032, g.x * 0.9)
    noeud = g.boule(c + [0, 0.085, 0.142], (0.040, 0.038, 0.036))
    d = union(d, noeud + 0.004 * np.abs(np.sin(28 * np.arctan2(g.y - c[1] - 0.085, g.x) * 0.16 + 60 * (g.z - c[2]))), 0.008)
    return maille(g, d, 5000, teinte(0.35), False)


def cheveux_boucles():
    g = grille((-0.17, 1.47, -0.18), (0.17, 1.87, 0.19), 190, 9)
    d = np.maximum(_crane(g, 0.030), _front(g, 0.070))
    h = np.random.default_rng(9)
    for i in range(190):
        v = h.normal(size=3)
        v /= np.linalg.norm(v)
        p = TETE + [0, 0.042, 0.022] + v * np.array((0.106, 0.116, 0.118))
        q = p - TETE
        if q[2] < -0.03 and q[1] < 0.075 or q[1] < -0.02 - 0.6 * max(0, q[2]) or (q[2] < 0.035 and q[1] < 0.02):
            continue
        d = union(d, g.boule(p, h.uniform(0.014, 0.023)), 0.007)
    return maille(g, d, 9000, teinte(0.4), False)


def barbe(longue):
    g = grille((-0.10, 1.45, -0.15), (0.10, 1.67, 0.06), 160, 11)
    c = TETE
    k = 0.016 if longue else 0.005
    d = douce(g.boule(c + [0, -0.020, -0.028], np.array((0.062, 0.088, 0.066)) + k),
              np.minimum(g.tige(c + [0.046, -0.055, 0.005], c + [0.014, -0.098, -0.062], 0.020 + k, 0.017 + k), g.tige(c + [-0.046, -0.055, 0.005], c + [-0.014, -0.098, -0.062], 0.020 + k, 0.017 + k)),
              g.boule(c + [0, -0.100, -0.068], np.array((0.019, 0.015, 0.014)) + k), k=0.035)
    if longue:
        d = douce(d, g.boule(c + [0, -0.125, -0.066], (0.036, 0.044, 0.026)), k=0.03)
    y, z = g.y - c[1], g.z - c[2]
    ligne = np.where(np.abs(g.x) < 0.026, -0.072, -0.040) + 0.0 * y
    ligne = -0.074 + 0.050 * np.clip((np.abs(g.x) - 0.020) / 0.030, 0, 1) + 0.04 * np.clip((z + 0.01) / 0.03, 0, 1)
    d = np.maximum(d, (y - ligne) * 0.8)
    d = np.maximum(d, z - 0.014)
    moustache = deux(lambda s: g.tige(c + [0.004 * s, -0.0435, -0.0985], c + [0.030 * s, -0.060, -0.083], 0.0052 + 0.3 * k, 0.0048))
    d = union(d, moustache, 0.01)
    d = _meches(g, d, 0.011, 0.0028 if longue else 0.001, g.x + 0.2 * g.y)
    return maille(g, d, 3500, teinte(0.3), False)


# --- La tenue ---

EPAULE, COUDE, POIGNET = np.array((0.172, 1.372, 0.018)), np.array((0.250, 1.112, 0.030)), np.array((0.292, 0.880, -0.035))
HANCHE, GENOU, CHEVILLE = np.array((0.088, 0.93, 0.008)), np.array((0.112, 0.505, -0.012)), np.array((0.125, 0.10, 0.022))


def S(p, s):
    return np.array(p) * [s, 1, 1]


def plis(g, d, ou, axe, pas, force, portee):
    """Des plis de tissu serrés autour d'un point."""
    r = np.sqrt((g.x - ou[0]) ** 2 + (g.y - ou[1]) ** 2 + (g.z - ou[2]) ** 2)
    return d + force * np.exp(-(r / portee) ** 2) * np.sin(axe / pas * 2 * np.pi + 2 * g.bruit(0.08))


def corps_veste(g):
    buste = douce(g.boule((0, 1.28, 0.012), (0.178, 0.175, 0.118)), g.boule((0, 1.07, 0.006), (0.150, 0.20, 0.108)), k=0.10)
    epaules = g.tige((-0.145, 1.385, 0.018), (0.145, 1.385, 0.018), 0.056, 0.056)
    trapeze = g.tige((0, 1.36, 0.02), (0, 1.455, 0.022), 0.10, 0.060)
    d = douce(buste, epaules, trapeze, k=0.07)
    # Le bas s'évase, ouvert devant.
    y = g.y
    evase = 0.150 + 0.075 * np.clip((1.02 - y) / 0.24, 0, 1)
    pan = np.sqrt((g.x / 1.08) ** 2 + (g.z * 1.32) ** 2) - evase
    pan = np.maximum(np.maximum(pan, y - 1.06), 0.79 - y + 0.02 * np.sin(g.x * 19))
    d = douce(d, pan, k=0.05)
    ouverture = np.maximum(np.abs(g.x - 0.012) - 0.004 - 0.16 * np.clip(0.985 - y, 0, 1), g.z + 0.02)
    d = np.maximum(d, -np.maximum(ouverture, y - 0.985))
    # Serrée à la taille par la ceinture.
    d = d + 0.007 * np.exp(-((y - 1.015) / 0.022) ** 2)
    return d, np.maximum(np.sqrt((g.x / 1.08) ** 2 + (g.z * 1.32) ** 2) - evase + 0.016, y - 0.94)


def veste():
    g = grille((-0.38, 0.72, -0.24), (0.38, 1.54, 0.24), 230, 21)
    d, creux = corps_veste(g)
    y = g.y
    d = np.maximum(d, -creux)
    # Les manches.
    def manche(s):
        m = douce(g.tige(S(EPAULE, s), S(COUDE, s), 0.061, 0.050), g.tige(S(COUDE, s), S(POIGNET, s) + [0, 0.035, 0], 0.052, 0.043), k=0.03)
        m = plis(g, m, S(COUDE, s), g.y + 0.3 * g.z, 0.035, 0.0050, 0.075)
        return plis(g, m, S(EPAULE, s) + [0.02 * s, -0.07, 0], g.y + 0.5 * g.x * s, 0.045, 0.0032, 0.08)
    d = union(d, deux(manche), 0.022)
    d = plis(g, d, (0, 1.02, -0.10), g.y + 0.25 * np.abs(g.x), 0.05, 0.0028, 0.12)
    d += 0.0035 * g.bruit(0.06)
    # Fermeture croisée : un pan passe sur l'autre.
    rabat = np.maximum(np.abs(d + 0.0) - 0.007, np.maximum(np.maximum(g.z, 0.985 - y), np.maximum(-0.02 - g.x + 0.0 * y, g.x - 0.055 - 0.05 * np.clip(y - 1.15, 0, 1))))
    d = union(d, np.maximum(rabat, y - 1.42), 0.004)
    # Poches de poitrine et de hanche.
    poche = deux(lambda s: np.maximum(np.maximum(np.abs(g.x - 0.088 * s) - 0.036, np.abs(y - 1.245) - 0.040), np.maximum(g.z, d - 0.009)))
    fente = deux(lambda s: np.maximum(np.maximum(np.abs(g.x - 0.088 * s) - 0.039, np.abs(y - 1.268) - 0.016), np.maximum(g.z, d - 0.014)))
    basse = deux(lambda s: np.maximum(np.maximum(np.abs(g.x - 0.125 * s) - 0.046, np.abs(y - 0.895) - 0.052), np.maximum(g.z, d - 0.013)))
    d = np.minimum(np.minimum(d, poche), np.minimum(fente, basse))
    # Col montant ouvert.
    r = np.sqrt((g.x / 1.02) ** 2 + (g.z - 0.016) ** 2)
    pente = 1.480 + 0.25 * np.clip(g.z, -0.1, 0.06)
    col = np.maximum(np.abs(r - 0.072 - 0.14 * np.clip(y - 1.43, 0, 0.1)) - 0.008, np.maximum(1.405 - y, y - pente))
    col = np.maximum(col, 0.030 - np.sqrt((g.x - 0.0) ** 2 + np.minimum(0, g.z + 0.07) ** 2 * 0 + np.maximum(0, g.z + 0.03) ** 2) - 0.25 * np.clip(1.44 - y, 0, 1))
    d = union(d, col, 0.006)
    return maille(g, d, 16000, teinte(0.35, 0.10), False)


def chemise():
    g = grille((-0.11, 1.34, -0.13), (0.11, 1.50, 0.12), 110, 23)
    r = np.sqrt((g.x / 1.05) ** 2 + (g.z - 0.018) ** 2)
    d = np.maximum(np.abs(r - 0.062 - 0.06 * np.clip(1.46 - g.y, 0, 1)) - 0.010, np.maximum(1.36 - g.y, g.y - 1.468 - 0.25 * np.clip(g.z, -0.1, 0.05)))
    d += 0.004 * np.sin(g.y * 260 + 30 * g.x)
    return maille(g, d, 2500, teinte(0.3), False)


def pantalon():
    g = grille((-0.24, 0.10, -0.17), (0.24, 1.04, 0.19), 230, 25)
    bassin = douce(g.boule((0, 0.955, 0.008), (0.140, 0.10, 0.092)), g.boule((0, 0.905, 0.030), (0.130, 0.080, 0.078)), k=0.06)
    def jambe(s):
        m = douce(g.tige(S(HANCHE, s), S(GENOU, s), 0.088, 0.064), g.tige(S(GENOU, s), S(CHEVILLE, s) + [0, 0.16, 0], 0.064, 0.060), k=0.04)
        m = douce(m, g.boule(S(GENOU, s) + [0, -0.13, 0.030], (0.060, 0.11, 0.060)), k=0.05)
        m = plis(g, m, S(GENOU, s) + [0, 0, 0.04], g.y + 0.3 * g.z, 0.042, 0.0055, 0.09)
        m = plis(g, m, S(GENOU, s) + [0, -0.17, 0], g.y - 0.2 * g.x * s, 0.050, 0.0055, 0.09)
        return plis(g, m, S(HANCHE, s) + [0, -0.06, -0.06], g.y + 0.9 * g.x * s, 0.045, 0.0040, 0.08)
    gauche, droite = jambe(-1), jambe(1)
    d = douce(bassin, union(gauche, droite, 0.008), k=0.035)
    d += 0.003 * g.bruit(0.07)
    # Genouillères cousues.
    piece = deux(lambda s: np.maximum(np.maximum(np.abs(g.x - 0.112 * s) - 0.050, np.abs(g.y - 0.515) - 0.072), np.maximum(g.z, d - 0.007)))
    return maille(g, np.minimum(d, piece), 11000, teinte(0.3, 0.12), False)


def bottes():
    def une(s):
        g = grille((0.03, -0.02, -0.22), (0.23, 0.40, 0.14), 170, 27)
        c = S(CHEVILLE, 1)
        tige = g.tige(c, (0.117, 0.335, 0.010), 0.053, 0.070)
        tige = np.maximum(tige, g.y - 0.335 + 0.15 * (g.z - 0.01))
        pied = douce(g.tige((0.125, 0.055, 0.045), (0.140, 0.046, -0.105), 0.050, 0.046), g.boule((0.142, 0.044, -0.125), (0.049, 0.042, 0.062)), k=0.03)
        d = douce(tige, pied, k=0.04)
        d = plis(g, d, (0.13, 0.12, -0.03), g.y - 0.5 * g.z, 0.030, 0.0040, 0.05)
        d = np.maximum(d, 0.018 - g.y)
        # Semelle, talon, revers, sangle.
        semelle = np.maximum(pied - 0.007, np.maximum(g.y - 0.026, 0.003 - g.y))
        semelle = np.where((g.z > -0.045) & (g.z < -0.005), np.maximum(semelle, 0.012 - g.y), semelle)
        revers = np.maximum(tige - 0.009, np.abs(g.y + 0.15 * (g.z - 0.01) - 0.313) - 0.022)
        sangle = np.maximum(tige - 0.007, np.abs(g.y - 0.215) - 0.011)
        d = np.minimum(np.minimum(d, semelle), np.minimum(revers, sangle))
        m = maille(g, d, 3200, teinte(0.3, 0.25), False)
        if s < 0:
            m.apply_transform(np.diag([-1, 1, 1, 1]))
        return m
    return trimesh.util.concatenate([une(1), une(-1)])


def _main(g, p, s, sens=(0.02, -1.0, -0.10)):
    """Un gant aux doigts un peu repliés. p : le poignet. s : 1 à droite."""
    bas = np.array(sens) / np.linalg.norm(sens)
    avant = np.array((0.0, 0.0, -1.0)) - bas * -bas[2]
    avant /= np.linalg.norm(avant)
    vers = np.cross(bas, avant) * s  # du dos de la main vers la paume
    vers = vers if vers[0] * s < 0 else -vers
    P = lambda b, a, v: np.array(p) + bas * b + avant * a + vers * v
    d = douce(g.tige(P(0.0, 0, 0), P(0.035, 0, 0), 0.029, 0.031), g.tige(P(0.045, 0.018, 0), P(0.085, 0.022, 0.002), 0.021, 0.018),
              g.tige(P(0.045, -0.016, 0), P(0.085, -0.020, 0.002), 0.021, 0.017), k=0.02)
    for a, l in ((0.031, 0.90), (0.011, 1.0), (-0.010, 0.95), (-0.029, 0.78)):
        i, j, k = P(0.086, a, 0.002), P(0.086 + 0.036 * l, a * 1.05, 0.010), P(0.086 + 0.060 * l, a * 1.02, 0.030)
        d = douce(d, np.minimum(g.tige(i, j, 0.0115, 0.0105), g.tige(j, k, 0.0105, 0.0095)), k=0.007)
    pouce = np.minimum(g.tige(P(0.030, 0.020, 0.006), P(0.064, 0.047, 0.018), 0.0150, 0.0125), g.tige(P(0.064, 0.047, 0.018), P(0.094, 0.050, 0.028), 0.0125, 0.0105))
    d = douce(d, pouce, k=0.012)
    manchette = np.maximum(g.tige(P(-0.055, 0, 0), P(0.004, 0, 0), 0.046, 0.034), -g.tige(P(-0.10, 0, 0), P(-0.02, 0, 0), 0.040, 0.030))
    return np.minimum(d, manchette)


def gants():
    def un(s):
        g = grille((0.20, 0.66, -0.17), (0.38, 0.96, 0.06), 140, 29)
        m = maille(g, _main(g, POIGNET, 1), 3500, teinte(0.3), False)
        if s < 0:
            m.apply_transform(np.diag([-1, 1, 1, 1]))
        return m
    return trimesh.util.concatenate([un(1), un(-1)])


def sac():
    g = grille((-0.24, 0.84, -0.20), (0.24, 1.52, 0.33), 200, 31)
    boite = lambda c, e, r: np.sqrt(sum(np.maximum(np.abs(a - q) - (f - r), 0) ** 2 for a, q, f in zip((g.x, g.y, g.z), c, e))) - r
    d = boite((0, 1.20, 0.195), (0.142, 0.180, 0.078), 0.045)
    d += 0.004 * g.bruit(0.08)
    rabat = np.maximum(boite((0, 1.20, 0.198), (0.150, 0.188, 0.086), 0.048), 1.285 - g.y)
    poche = boite((0, 1.10, 0.282), (0.085, 0.066, 0.026), 0.018)
    rouleau = g.tige((-0.165, 1.415, 0.190), (0.165, 1.415, 0.190), 0.050, 0.050)
    rouleau = np.maximum(rouleau, np.abs(g.x) - 0.168) + 0.0035 * np.sin(np.arctan2(g.y - 1.415, g.z - 0.19) * 1 + np.sqrt((g.y - 1.415) ** 2 + (g.z - 0.19) ** 2) * 420) * (np.abs(g.x) > 0.160)
    d = np.minimum(np.minimum(d, rabat), np.minimum(poche, rouleau))
    liens = deux(lambda s: np.maximum(g.tige((0.092 * s, 1.415, 0.190), (0.118 * s, 1.415, 0.190), 0.055, 0.055), np.abs(g.x - 0.105 * s) - 0.011))
    return maille(g, np.minimum(d, liens), 6500, teinte(0.3, 0.1), False)


def sangles():
    """Ceinture, bretelles du sac, sacoche. Prises juste au-dessus de la veste."""
    g = grille((-0.25, 0.84, -0.22), (0.25, 1.50, 0.16), 220, 33)
    corps, _ = corps_veste(g)
    ceinture = np.maximum(np.maximum(corps - 0.004, -corps - 0.012), np.abs(g.y - 1.015) - 0.018)
    def bretelle(s):
        x = np.array((0.078, 0.084, 0.088, 0.092, 0.104, 0.150))
        ici = np.interp(g.y, (1.06, 1.16, 1.25, 1.34, 1.42, 1.50), x[::-1])
        d = np.maximum(np.abs(g.x * s - ici) - 0.0165, np.maximum(corps - 0.009, -corps - 0.006))
        return np.maximum(d, np.maximum(1.075 - g.y, np.where(g.z > 0.03, 1.30 - g.y, -1.0)))
    d = np.minimum(ceinture, np.minimum(bretelle(1), bretelle(-1)))
    boite = lambda c, e, r: np.sqrt(sum(np.maximum(np.abs(a - q) - (f - r), 0) ** 2 for a, q, f in zip((g.x, g.y, g.z), c, e))) - r
    d = np.minimum(d, boite((-0.172, 0.985, -0.015), (0.024, 0.055, 0.052), 0.012))
    d = np.minimum(d, boite((-0.178, 1.018, -0.015), (0.024, 0.024, 0.056), 0.012))
    return maille(g, d, 7000, teinte(0.25), False)


def metal():
    ms = []
    def bloc(c, e):
        m = trimesh.creation.box(extents=e)
        m.apply_translation(c)
        ms.append(m)
    bloc((0.012, 1.015, -0.126), (0.050, 0.042, 0.010))
    for s in (-1, 1):
        bloc((0.100 * s, 1.315, -0.123), (0.036, 0.022, 0.010))
        bloc((0.090 * s, 1.095, 0.305), (0.016, 0.022, 0.010)) if False else None
    m = trimesh.util.concatenate(ms)
    m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.full((len(m.vertices), 4), 255, np.uint8))
    return m


# --- Sur la tête ---

def chapeau_casquette():
    g = grille((-0.15, 1.60, -0.25), (0.15, 1.84, 0.17), 180, 41)
    c = TETE
    dome = lambda e: douce(g.boule(c + [0, 0.078, 0.010], np.array((0.110, 0.068, 0.126)) + e), g.boule(c + [0, 0.062, 0.016], np.array((0.099, 0.070, 0.117)) + e), k=0.03)
    d = np.maximum(dome(0.0), c[1] + 0.056 - g.y + 0.10 * (g.z - 0.01))
    d = np.maximum(d, -np.maximum(g.boule(c + [0, 0.045, 0.018], (0.080, 0.094, 0.099)), g.y - c[1] - 0.10))
    bande = np.maximum(g.boule(c + [0, 0.062, 0.016], (0.1045, 0.100, 0.1225)), np.abs(g.y - c[1] - 0.068 - 0.10 * (g.z - 0.01)) - 0.013)
    bande = np.maximum(bande, -g.boule(c + [0, 0.045, 0.018], (0.080, 0.094, 0.099)))
    z = g.z - c[2] + 0.085
    visiere = np.sqrt((g.x / 0.086) ** 2 + (z / 0.100) ** 2) * 0.08 - 0.08
    plan = np.abs(g.y - c[1] - 0.060 + 0.35 * np.minimum(z, 0) * -1.0 * 0.6 + 2.6 * g.x ** 2) - 0.0038
    visiere = np.maximum(np.maximum(visiere, plan), z - 0.03)
    return maille(g, np.minimum(np.minimum(d, bande), visiere), 4500, teinte(0.3), False)


def chapeau_large():
    g = grille((-0.25, 1.61, -0.27), (0.25, 1.87, 0.25), 210, 43)
    c = TETE
    r = np.sqrt(g.x ** 2 + ((g.z - c[2] - 0.016) / 1.10) ** 2)
    calotte = np.maximum(r - 0.106 + 0.10 * np.clip(g.y - c[1] - 0.07, 0, 1), np.maximum(g.y - c[1] - 0.178 + 0.030 * np.exp(-(g.x / 0.022) ** 2) - 0.10 * (g.z - c[2]) * 0.4, c[1] + 0.066 - g.y))
    calotte = np.maximum(calotte, -np.maximum(r - 0.097, g.y - c[1] - 0.13))
    bord = np.maximum(np.abs(g.y - c[1] - 0.074 - 0.9 * np.maximum(np.abs(g.x) - 0.11, 0) ** 1.6 + 0.10 * np.maximum(-(g.z - c[2]) - 0.10, 0)) - 0.0045, np.maximum(r - 0.205, 0.099 - r))
    d = union(calotte, bord, 0.012)
    return maille(g, d + 0.0025 * g.bruit(0.06), 6000, teinte(0.35), False)


def chapeau_bonnet():
    g = grille((-0.14, 1.59, -0.17), (0.14, 1.87, 0.18), 170, 45)
    c = TETE
    d = np.maximum(_crane(g, 0.027), c[1] + 0.050 - g.y - 0.28 * (g.z - c[2]) * 1.0)
    d = union(d, g.boule(c + [0, 0.115, 0.045], (0.062, 0.055, 0.070)), 0.04)
    cote = 0.0022 * np.cos(np.arctan2(g.x, g.z - c[2] - 0.018) * 34)
    bande = np.maximum(_crane(g, 0.0335), np.abs(g.y + 0.28 * (g.z - c[2]) - c[1] - 0.068) - 0.021)
    d = np.minimum(d + cote * 0.7, bande + cote)
    d = np.maximum(d, -_crane(g, 0.014))
    return maille(g, d, 5500, teinte(0.3), False)


def lunettes(verres):
    """Des lunettes d'atelier, remontées sur le front."""
    g = grille((-0.13, 1.63, -0.18), (0.13, 1.78, 0.14), 190, 47)
    c = TETE
    def verre(s, r, e):
        a = c + [0.034 * s, 0.083, -0.092]
        n = np.array((0.22 * s, 0.52, -0.84))
        n /= np.linalg.norm(n)
        return g.tige(a - n * e, a + n * e, r, r), ((g.x - a[0]) * n[0] + (g.y - a[1]) * n[1] + (g.z - a[2]) * n[2]), e
    def cerclage(s):
        t, h, _ = verre(s, 0.0285, 0.02)
        t2, _, _ = verre(s, 0.0225, 0.03)
        return np.maximum(np.maximum(t, np.abs(h) - 0.0115), -np.maximum(t2, 0.0045 - h))
    def glace(s):
        t, h, _ = verre(s, 0.0230, 0.02)
        return np.maximum(t, np.abs(h - 0.004) - 0.0022)
    if verres:
        return maille(g, deux(glace), 900, lambda p, n: np.ones((len(p), 3)), False)
    r = _crane(g, 0.0245)
    sangle = np.maximum(np.abs(r) - 0.0035, np.maximum(np.abs(g.y - c[1] - 0.070 - 0.10 * (g.z - c[2])) - 0.0115, 0.052 - np.abs(g.x) - 3.0 * np.maximum(0, g.z - c[2] + 0.02)))
    pont = g.tige(c + [-0.012, 0.085, -0.104], c + [0.012, 0.085, -0.104], 0.0055, 0.0055)
    return maille(g, np.minimum(np.minimum(deux(cerclage), sangle), pont), 5000, teinte(0.25), False)


# --- À la première personne : l'avant-bras droit, la main à l'origine, paume vers le haut ---

def bras():
    dos = np.array((0.10, -0.26, 0.36))
    dos /= np.linalg.norm(dos)
    p = dos * 0.085
    g = grille((-0.10, -0.38, -0.16), (0.26, 0.10, 0.50), 250, 51)
    manche = g.tige(p + dos * 0.055, p + dos * 0.42, 0.047, 0.066)
    manche = plis(g, manche, p + dos * 0.16, g.z - 0.5 * g.y, 0.045, 0.0045, 0.12)
    manche = np.maximum(manche, -((g.x - p[0]) * dos[0] + (g.y - p[1]) * dos[1] + (g.z - p[2]) * dos[2] - 0.045))
    main = _main(g, p, 1, -dos)
    return {"veste_manche": maille(g, manche, 2500, teinte(0.3), False), "cuir_gant": maille(g, main, 4500, teinte(0.3), False)}


def ecrire(nom, morceaux):
    s = trimesh.Scene()
    for cle, m in morceaux.items():
        m.vertex_normals
        s.add_geometry(m, node_name=cle, geom_name=cle)
        print(f"{nom} {cle:20s} {len(m.faces):6d} faces {np.round(m.bounds.ravel(), 2)}", flush=True)
    (MODELES / f"{nom}.glb").write_bytes(s.export(file_type="glb", include_normals=True))


if __name__ == "__main__":
    ecrire("personnage", {
        "peau_tete": tete(), "peau_paupieres": paupieres(), "yeux": yeux(), "cheveux_sourcils": sourcils(),
        "cheveux_ras": cheveux_ras(), "cheveux_court": cheveux_court(), "cheveux_long": cheveux_long(),
        "cheveux_attache": cheveux_attache(), "cheveux_boucles": cheveux_boucles(),
        "barbe_courte": barbe(False), "barbe_longue": barbe(True),
        "veste": veste(), "chemise": chemise(), "pantalon": pantalon(), "cuir_bottes": bottes(), "cuir_gants": gants(),
        "cuir_sangles": sangles(), "sac": sac(), "metal_boucles": metal(),
        "chapeau_casquette": chapeau_casquette(), "chapeau_large": chapeau_large(), "chapeau_bonnet": chapeau_bonnet(),
        "lunettes_cuir": lunettes(False), "lunettes_verre": lunettes(True),
    })
    ecrire("personnage_bras", bras())
