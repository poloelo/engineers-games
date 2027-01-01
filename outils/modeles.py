"""Fabrique les formes provisoires de monde/modeles/ et les textures de vue/textures/.

Un fichier fait dans Meshy ou Blender sous le même nom les remplace : ce script ne sert alors plus à rien pour lui.
  pip install numpy scipy scikit-image trimesh fast-simplification pillow
  python3 outils/modeles.py [nom ...]      sans nom : ne refait que ce qui manque
Unités : mètres, Y vers le haut, origine au pied. Les roches sont claires : le jeu les teinte selon le milieu.
"""
import sys, zlib
from pathlib import Path
import numpy as np
import trimesh, fast_simplification
from scipy import ndimage
from skimage.measure import marching_cubes
from PIL import Image

RACINE = Path(__file__).resolve().parent.parent
MODELES = RACINE / "monde/modeles"
TEXTURES = RACINE / "vue/textures"


# --- Volumes : une fonction qui donne la distance à la surface, négative dedans ---

class Grille:
    """Des points réguliers dans une boîte. x, y, z : trois tableaux."""
    def __init__(self, mini, maxi, finesse, graine):
        self.mini, self.maxi = np.array(mini, float), np.array(maxi, float)
        self.pas = (self.maxi - self.mini).max() / finesse
        self.n = np.ceil((self.maxi - self.mini) / self.pas).astype(int) + 1
        axes = [m + self.pas * np.arange(k) for m, k in zip(self.mini, self.n)]
        self.x, self.y, self.z = (a.astype(np.float32) for a in np.meshgrid(*axes, indexing="ij"))
        self.h = np.random.default_rng(graine)

    def bruit(self, taille, etire=(1, 1, 1)):
        """Bruit doux de -1 à 1, avec des bosses d'environ `taille` mètres."""
        t = taille * np.array(etire)
        k = np.maximum(2, np.ceil((self.maxi - self.mini) / t).astype(int) + 3)
        table = self.h.uniform(-1, 1, k).astype(np.float32)
        ou = [(a - m) / q + 0.5 for a, m, q in zip((self.x, self.y, self.z), self.mini, t)]
        return ndimage.map_coordinates(table, ou, order=2, mode="nearest")

    def boule(self, c, r):
        r = np.broadcast_to(r, 3)
        return (np.sqrt(((self.x - c[0]) / r[0]) ** 2 + ((self.y - c[1]) / r[1]) ** 2 + ((self.z - c[2]) / r[2]) ** 2) - 1) * r.min()

    def tige(self, a, b, ra, rb):
        a, b = np.array(a, float), np.array(b, float)
        u = b - a
        t = np.clip(((self.x - a[0]) * u[0] + (self.y - a[1]) * u[1] + (self.z - a[2]) * u[2]) / (u @ u), 0, 1)
        return np.sqrt((self.x - a[0] - t * u[0]) ** 2 + (self.y - a[1] - t * u[1]) ** 2 + (self.z - a[2] - t * u[2]) ** 2) - (ra + (rb - ra) * t)

    def bloc(self, c, demi, coupes=9, penche=0.12, garde=0.78):
        """Un bloc de roche : une boîte penchée, puis des coins cassés par des plans au hasard."""
        h = self.h
        d = np.full(self.x.shape, -np.inf, np.float32)
        demi = np.array(demi, float)
        tourne = trimesh.transformations.euler_matrix(*h.uniform(-penche, penche, 3) + [0, h.uniform(0, np.pi), 0])[:3, :3]
        plans = [(s * e, demi[i] * h.uniform(0.88, 1.0)) for i, e in enumerate(np.eye(3)) for s in (1, -1)]
        for _ in range(coupes):
            n = h.normal(size=3) * [1, 0.7, 1]
            n /= np.linalg.norm(n)
            plans.append((n, (np.abs(n) * demi).sum() * h.uniform(garde - 0.1, garde + 0.06)))
        for n, r in plans:
            m = tourne @ n
            d = np.maximum(d, (self.x - c[0]) * m[0] + (self.y - c[1]) * m[1] + (self.z - c[2]) * m[2] - r)
        return d


def union(a, b, k=0.0):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def moins(a, b, k=0.0):
    return -union(-a, b, k)


def strates(g, pas, force):
    """Couches horizontales : des bancs durs qui dépassent, des bancs tendres creusés."""
    y = g.y / pas + 0.35 * g.bruit(8 * pas)
    i = np.floor(y)
    dur = np.sin(i * 12.9898) * 43758.5453
    return -force * (2 * (dur - np.floor(dur)) - 1) * np.clip(6 * np.minimum(y - i, 1 - y + i), 0, 1)


def maille(g, d, faces, couleur, coupe_sol=True):
    if coupe_sol:
        d = np.maximum(d, g.mini[1] + 1.5 * g.pas - g.y)
    d = np.pad(d, 1, constant_values=g.pas)
    s, f, _, _ = marching_cubes(d, 0.0, spacing=(g.pas,) * 3)
    s = s - g.pas + g.mini
    f = f[:, ::-1]
    if len(f) > faces:
        s, f = fast_simplification.simplify(s.astype(np.float32), f.astype(np.int32), target_count=faces, agg=4)
    m = trimesh.Trimesh(s, f, process=True)
    if m.volume < 0:
        m.invert()
    return peindre(m, couleur)


def peindre(m, couleur):
    """couleur : une teinte, ou une fonction (points, normales) -> teintes."""
    c = couleur(m.vertices, m.vertex_normals) if callable(couleur) else np.broadcast_to(couleur, (len(m.vertices), 3))
    m.visual = trimesh.visual.ColorVisuals(m, vertex_colors=np.hstack([np.clip(c, 0, 1) * 255, np.full((len(c), 1), 255)]).astype(np.uint8))
    return m


def aretes(m, angle=0.6):
    """Arêtes nettes au-delà de `angle` radians, douces en dessous."""
    c = m.visual.vertex_colors.copy()
    dur = m.face_adjacency[m.face_adjacency_angles < angle]
    import networkx as nx
    groupes = trimesh.graph.connected_component_labels(dur, node_count=len(m.faces))
    cle = np.stack([m.faces.ravel(), np.repeat(groupes, 3)], 1)
    uniq, inv = np.unique(cle, axis=0, return_inverse=True)
    n = trimesh.Trimesh(m.vertices[uniq[:, 0]], inv.reshape(-1, 3), process=False)
    n.visual = trimesh.visual.ColorVisuals(n, vertex_colors=c[uniq[:, 0]])
    return n


def assembler(*ms):
    return trimesh.util.concatenate(ms)


def roche(p, n):
    """Presque blanc : le jeu donne la teinte. Plus sombre au pied et dans les bancs tendres."""
    haut = max(p[:, 1].max(), 0.1)
    v = 0.80 + 0.16 * np.clip(p[:, 1] / haut, 0, 1) + 0.05 * np.sin(p[:, 1] * 2.3 + np.sin(p[:, 0] * 0.4))
    return np.stack([v, v, v], 1)


# --- Roches ---

def rocher(taille, graine, demi=(0.5, 0.42, 0.45), nb=3, faces=1500):
    t = taille
    g = Grille((-0.85 * t, -0.2 * t, -0.85 * t), (0.85 * t, 1.05 * t, 0.85 * t), 64, graine)
    d = g.bloc((0, 0.34 * t, 0), np.array(demi) * t, 14)
    for _ in range(nb - 1):
        a = g.h.uniform(0, 2 * np.pi)
        r = g.h.uniform(0.22, 0.34)
        d = union(d, g.bloc((0.42 * t * np.cos(a), 0.12 * t, 0.42 * t * np.sin(a)), (r * t, 0.8 * r * t, r * t), 10), 0.05 * t)
    d += 0.014 * t * g.bruit(0.28 * t) + strates(g, 0.14 * t, 0.010 * t)
    return aretes(maille(g, d, faces, roche))


def dalles():
    g = Grille((-2.4, -0.4, -2.4), (2.4, 3.2, 2.4), 80, 31)
    d = np.full(g.x.shape, 9.0, np.float32)
    y = 0.0
    for i in range(5):
        e = g.h.uniform(0.25, 0.36)
        r = 1.75 - 0.24 * i
        d = union(d, g.bloc((g.h.uniform(-0.35, 0.35), y + e, g.h.uniform(-0.35, 0.35)), (r, e, 0.8 * r), 8, 0.06, 0.85), 0.04)
        y += 1.9 * e
    return aretes(maille(g, d + 0.02 * g.bruit(0.6), 1500, roche))


def bloc_desert(t, graine):
    g = Grille((-0.8 * t, -0.25 * t, -0.8 * t), (0.8 * t, 1.1 * t, 0.8 * t), 84, graine)
    d = g.bloc((0, 0.42 * t, 0), (0.46 * t, 0.5 * t, 0.38 * t), 9, 0.22, 0.84)
    for _ in range(4):
        a = g.h.uniform(0, 2 * np.pi)
        r = g.h.uniform(0.10, 0.2) * t
        d = union(d, g.bloc((0.5 * t * np.cos(a), 0.05 * t, 0.5 * t * np.sin(a)), (r, 0.8 * r, r), 8, 0.4))
    d += strates(g, 0.085 * t, 0.016 * t) + 0.012 * t * g.bruit(0.22 * t)
    return aretes(maille(g, d, 3000, roche))


def arche():
    g = Grille((-18, -3, -7), (18, 21, 7), 150, 5)
    x, y, z = g.x, g.y, g.z
    epais = 3.0 + 0.10 * np.abs(x) + 0.6 * g.bruit(7)
    # Une lame de grès percée d'un grand trou ovale, décalé.
    dessus = 19.0 - 0.018 * (x - 2.5) ** 2 * (1 + 0.5 * (x < 0)) + 1.0 * g.bruit(8)
    d = np.maximum(np.abs(z + 1.1 * g.bruit(12)) - epais, y - dessus) * 0.8
    d = np.maximum(d, np.abs(x) - 15.5 + 0.10 * y + 0.9 * g.bruit(6))
    trou = (np.sqrt(((x - 1.0) / 9.0) ** 2 + ((y - 1.0) / 11.0) ** 2) - 1) * 9.0
    d = moins(d, trou + 0.7 * g.bruit(5), 1.5)
    for s in (-1, 1):
        for _ in range(3):
            d = union(d, g.bloc((s * g.h.uniform(11, 15.5), -0.2, g.h.uniform(-4, 4)), g.h.uniform(1.0, 2.2, 3), 8, 0.4))
    return aretes(maille(g, d + strates(g, 1.5, 0.28), 7500, roche))


def champignon():
    g = Grille((-8, -2, -8), (8, 16.5, 8), 110, 8)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x + 0.05 * g.y, g.z) * (1 + 0.10 * np.sin(3 * a + 1) + 0.05 * np.sin(5 * a))
    prof = np.interp(g.y, [-2, 0, 2, 5, 7.5, 8.6, 10.5, 12.5, 14, 15.2], [6.5, 5.2, 3.6, 2.3, 2.1, 4.6, 6.4, 6.0, 4.4, 0])
    d = (r - prof) * 0.62
    return aretes(maille(g, d + strates(g, 1.0, 0.34) + 0.22 * g.bruit(2.5), 4000, roche))


def aiguille():
    g = Grille((-9, -3, -9), (9, 41, 9), 150, 12)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x - 1.2 * np.sin(g.y * 0.09), g.z) * (1 + 0.12 * np.sin(4 * a + 0.05 * g.y) + 0.05 * np.sin(9 * a))
    prof = np.interp(g.y, [-3, 0, 6, 12, 24, 33, 36, 39, 40.2], [8.5, 7.5, 4.6, 3.8, 3.0, 2.3, 2.9, 2.2, 0])
    d = union((r - prof) * 0.75, g.bloc((5.0, 5, 1), (2.0, 10, 2.2), 8, 0.05), 0.5)
    return aretes(maille(g, d + strates(g, 1.9, 0.30) + 0.3 * g.bruit(3, (1, 4, 1)), 7000, roche))


def prisme(c, r, haut, cotes=6, sens=(0, 1, 0), pointe=0.0, tourne=0.0):
    """Colonne à pans, de c vers c + haut x sens."""
    sens = np.array(sens, float) / np.linalg.norm(sens)
    u = np.cross(sens, [0.3, 0.1, 1.0])
    u /= np.linalg.norm(u)
    v = np.cross(sens, u)
    a = tourne + 2 * np.pi * np.arange(cotes) / cotes
    bord = r * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v)
    c = np.array(c, float)
    s, f = [], []
    for i in range(cotes):
        j = (i + 1) % cotes
        b = len(s)
        s += [c + bord[i], c + bord[j], c + bord[j] + sens * haut, c + bord[i] + sens * haut]
        f += [[b, b + 1, b + 2], [b, b + 2, b + 3]]
        b = len(s)
        s += [c + bord[i] + sens * haut, c + bord[j] + sens * haut, c + sens * (haut + pointe)]
        f += [[b, b + 1, b + 2]]
    m = trimesh.Trimesh(np.array(s), np.array(f), process=False)
    if ((m.triangles_center - (c + sens * haut / 2)) * m.face_normals).sum(1).mean() < 0:
        m.invert()
    return m


def orgues():
    h = np.random.default_rng(3)
    ms = []
    for i in range(-7, 8):
        for j in range(-6, 7):
            x = 1.5 * i * 0.98
            z = 1.70 * (j + 0.5 * (i % 2))
            r = np.hypot(x / 9.5, (z + 1.5) / 8.0)
            haut = 18 * (1 - r ** 1.6) * (1.0 if z < 2 else 0.75) + h.uniform(-1.3, 1.3)
            if haut < 0.8:
                continue
            v = 0.72 + 0.25 * h.random()
            ms.append(peindre(prisme((x, -2, z), 0.99, haut + 2, pointe=0.05), (v, v, v)))
    return assembler(*ms)


def lames(nb, haut, graine, couleur=roche):
    """Des éclats penchés qui sortent du même pied."""
    g = Grille((-0.55 * haut, -0.12 * haut, -0.55 * haut), (0.55 * haut, 1.02 * haut, 0.55 * haut), 110, graine)
    d = np.full(g.x.shape, 99.0, np.float32)
    for i in range(nb):
        a = 2 * np.pi * (i + g.h.uniform(-0.3, 0.3)) / nb
        k = 1.0 if i == 0 else g.h.uniform(0.35, 0.75)
        pied = 0.0 if i == 0 else 0.17 * haut
        sens = np.array([0.35 * np.cos(a) * (i > 0) + 0.10, 1, 0.35 * np.sin(a) * (i > 0)])
        sens /= np.linalg.norm(sens)
        q = [g.x - pied * np.cos(a), g.y + 0.1 * haut, g.z - pied * np.sin(a)]
        t = q[0] * sens[0] + q[1] * sens[1] + q[2] * sens[2]
        u = [np.cos(a), np.sin(a)]
        e1 = np.abs((q[0] - t * sens[0]) * u[0] + (q[2] - t * sens[2]) * u[1])
        e2 = np.abs(-(q[0] - t * sens[0]) * u[1] + (q[2] - t * sens[2]) * u[0])
        large = 0.13 * haut * np.clip(1 - t / (1.1 * k * haut), 0, 1) ** 0.75
        d = union(d, np.maximum(e1 * 1.9 + 0.5 * e2, e2 * 1.0 + 0.25 * e1) - large)
    return aretes(maille(g, 0.6 * d + 0.006 * haut * g.bruit(0.12 * haut, (1, 3, 1)), 3800, couleur))


def serac():
    g = Grille((-7, -2, -7), (7, 16, 7), 110, 17)
    d = union(g.bloc((-2.2, 6.0, 0), (2.9, 8.5, 4.0), 7, 0.10, 0.86), g.bloc((2.8, 4.2, 0.6), (2.2, 6.4, 3.6), 7, 0.16, 0.86))
    for _ in range(4):
        d = union(d, g.bloc((g.h.uniform(-5, 5), 0.2, g.h.uniform(-5, 5)), g.h.uniform(0.9, 1.9, 3), 8, 0.4))

    def glace(p, n):
        t = np.clip(p[:, 1:2] / 15, 0, 1) * 0.5 + 0.5 * np.clip(n[:, 1:2], 0, 1)
        return np.array([0.42, 0.70, 0.86]) * (1 - t) + np.array([0.95, 0.98, 1.0]) * t
    return aretes(maille(g, d + strates(g, 1.7, 0.12) + 0.12 * g.bruit(1.6), 4000, glace))


def cristal():
    h = np.random.default_rng(6)
    ms = []
    for i in range(9):
        a = 2 * np.pi * i / 9 + h.uniform(-0.3, 0.3)
        k = 1.5 if i == 0 else h.uniform(0.4, 1.0)
        m = prisme((0.3 * np.cos(a) * (i > 0), -0.3, 0.3 * np.sin(a) * (i > 0)), 0.13 * k + 0.05, k + 0.3, 6,
                   (0.7 * np.cos(a) * (i > 0), 1, 0.7 * np.sin(a) * (i > 0)), 0.22 * k)
        ms.append(peindre(m, lambda p, n: np.array([0.45, 0.85, 0.95]) + 0.25 * np.clip(p[:, 1:2], 0, 1) * np.array([1, 0.4, 0.2])))
    return assembler(*ms)


def mine_entree():
    """Passage libre de 3 x 3 m le long de Z. L'origine est au milieu du seuil, l'extérieur vers +Z."""
    g = Grille((-4.6, -1.4, -3.4), (4.6, 6.4, 2.4), 110, 21)
    d = np.full(g.x.shape, 99.0, np.float32)
    for x, y, r in [(-2.9, 0.6, 1.5), (-3.1, 2.6, 1.3), (-2.3, 4.2, 1.3), (-0.4, 4.9, 1.4), (1.7, 4.5, 1.35), (3.0, 3.0, 1.35), (3.0, 0.8, 1.5), (0.8, 5.0, 1.1)]:
        d = union(d, g.bloc((x, y, g.h.uniform(-0.9, -0.3)), (r, r * 0.95, 1.9), 10, 0.3), 0.15)
    vide = np.maximum(np.abs(g.x) - 1.75, np.maximum(g.y - 3.25, -3 - g.y))
    d = moins(d + 0.06 * g.bruit(0.8), vide)
    m = aretes(maille(g, d, 3200, roche))
    bois = (0.47, 0.31, 0.18)
    pieces = [m]
    for z in (0.55, -1.2):
        for x in (-1.62, 1.62):
            pieces.append(peindre(trimesh.creation.box((0.3, 3.5, 0.3), trimesh.transformations.translation_matrix((x, 1.45, z))), bois))
        pieces.append(peindre(trimesh.creation.box((4.3, 0.34, 0.36), trimesh.transformations.translation_matrix((0, 3.25, z))), bois))
    for x in (-0.95, 0.95):
        t = trimesh.transformations.translation_matrix((x, 2.72, 0.55)) @ trimesh.transformations.rotation_matrix(-0.8 * np.sign(x), (0, 0, 1))
        pieces.append(peindre(trimesh.creation.box((1.5, 0.2, 0.2), t), bois))
    for p in pieces[1:]:
        p.unmerge_vertices()
    return assembler(*pieces)


# --- Plantes ---

ECORCE = np.array([0.40, 0.29, 0.21])


def feuillage(g, boules, bosse):
    d = np.full(g.x.shape, 99.0, np.float32)
    for c, r in boules:
        d = union(d, g.boule(c, (r, 0.72 * r, r)), 0.25 * r)
    return d + bosse * g.bruit(3.4 * bosse) + 0.6 * bosse * g.bruit(1.6 * bosse)


def vert(sombre, clair, bas, haut):
    s, c = np.array(sombre), np.array(clair)

    def teinte(p, n):
        t = np.clip((p[:, 1:2] - bas) / (haut - bas), 0, 1) * 0.55 + 0.45 * np.clip(0.5 + 0.7 * n[:, 1:2], 0, 1)
        return s * (1 - t) + c * t
    return teinte


def tronc(g, branches, force=0.0):
    d = np.full(g.x.shape, 99.0, np.float32)
    for a, b, ra, rb in branches:
        d = union(d, g.tige(a, b, ra, rb), 0.5 * ra)
    if force:
        d += force * np.sin(7 * np.arctan2(g.z, g.x)) * np.clip(1.5 - g.y / (12 * force), 0, 1)
    return d


def arbre(haut, boules, branches, sombre, clair, graine, faces=(2600, 700), bosse=None):
    r = max(np.hypot(c[0], c[2]) + b for c, b in boules) * 1.12
    bas = min(c[1] - 0.9 * b for c, b in boules)
    g = Grille((-r, bas, -r), (r, haut * 1.08, r), 84, graine)
    f = maille(g, feuillage(g, boules, bosse or 0.035 * haut), faces[0], vert(sombre, clair, bas, haut), False)
    q = max(1.2, 0.3 * r)
    g = Grille((-q, -0.05 * haut, -q), (q, 0.8 * haut, q), 130, graine + 1)
    t = maille(g, tronc(g, branches, 0.0), faces[1], lambda p, n: ECORCE * (0.75 + 0.35 * np.clip(p[:, 1:2] / haut, 0, 1)))
    return assembler(f, t)


def boules_au_hasard(graine, nb, haut, bas, large, r):
    h = np.random.default_rng(graine)
    l = []
    for i in range(nb):
        t = (i + 0.5) / nb
        a = 2.4 * i
        e = large * np.sqrt(np.sin(np.pi * (0.12 + 0.8 * t))) * h.uniform(0.35, 1.0)
        l.append(((e * np.cos(a), bas + (haut - bas) * t, e * np.sin(a)), r * h.uniform(0.75, 1.15) * (1.15 - 0.45 * t)))
    return l


def prairie_a():
    return arbre(9, boules_au_hasard(1, 9, 8.0, 3.6, 2.5, 1.75), [((0, -0.5, 0), (0.2, 3.2, 0), 0.38, 0.24), ((0.2, 3, 0), (1.5, 5, 0.5), 0.2, 0.1), ((0.2, 3, 0), (-1.3, 5.2, -0.6), 0.2, 0.1)],
                 (0.13, 0.29, 0.20), (0.45, 0.60, 0.27), 41)


def prairie_b():
    return arbre(7, boules_au_hasard(5, 6, 6.2, 3.3, 1.5, 1.45), [((0, -0.5, 0), (-0.5, 3.6, 0.3), 0.27, 0.16), ((-0.3, 2.4, 0.2), (0.9, 4.4, -0.3), 0.14, 0.08)],
                 (0.30, 0.34, 0.12), (0.72, 0.64, 0.24), 43)


def foret_a():
    b = [((0.25 * np.cos(2 * i), 6.0 + 2.15 * i, 0.25 * np.sin(2 * i)), 3.3 - 0.36 * i) for i in range(7)]
    return arbre(20, b, [((0, -0.8, 0), (0, 15, 0), 0.62, 0.2)], (0.06, 0.17, 0.15), (0.27, 0.42, 0.23), 47, bosse=0.55)


def foret_b():
    return arbre(14, boules_au_hasard(9, 11, 13.0, 7.2, 3.6, 2.2), [((0, -0.8, 0), (0.3, 7.5, 0), 0.55, 0.32), ((0.2, 6, 0), (2.4, 9, 1), 0.26, 0.12), ((0.2, 6, 0), (-2.2, 9.4, -0.8), 0.26, 0.12)],
                 (0.08, 0.20, 0.17), (0.38, 0.52, 0.28), 53)


def geant():
    """60 m. Un tronc de 4,5 m de rayon ; la rampe qui monte autour est un modèle à part, geant_rampe."""
    boules = [((17 * np.cos(a) * k, 46 + 6 * np.sin(2.3 * a) + 5 * (1 - k), 17 * np.sin(a) * k), 8.5) for a, k in zip(np.arange(11) * 2.4, [1, 0.9, 1.05, 0.55, 1, 0.9, 0.5, 1, 0.3, 0.95, 0.6])]
    boules.append(((0, 54, 0), 9))
    g = Grille((-29, 36, -29), (29, 64, 29), 100, 61)
    f = maille(g, feuillage(g, boules, 1.5), 4800, vert((0.07, 0.19, 0.17), (0.36, 0.52, 0.28), 38, 62), False)
    g = Grille((-16, -4, -16), (16, 50, 16), 130, 62)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x, g.z)
    racines = np.clip(1 - (g.y + 4) / 13, 0, 1) ** 2
    d = r - 4.3 - 7.5 * racines * (0.5 + 0.5 * np.cos(6 * a + 0.8 * np.sin(2 * a))) ** 2 - 0.25 * np.cos(11 * a) - 0.02 * (35 - np.clip(g.y, 0, 35))
    for k in range(6):
        b = k * 1.05 + 0.3
        d = union(d, g.tige((0, 33 + k, 0), (14 * np.cos(b), 44 + k % 3, 14 * np.sin(b)), 1.9, 0.7), 1.5)
    t = maille(g, 0.8 * d, 3000, lambda p, n: ECORCE * (0.7 + 0.4 * np.clip(p[:, 1:2] / 50, 0, 1)))
    return assembler(f, t)


def geant_rampe():
    """Des champignons plats collés au tronc, qui forment une rampe continue de 20 degrés jusqu'à 38 m."""
    ms = []
    nb, r0, r1, pas_rad = 300, 3.9, 8.0, 0.0625
    s, f = [], []
    for i in range(nb + 1):
        a = i * pas_rad
        y = 38.0 * i / nb - 0.4
        bord = r1 + 0.35 * np.sin(5 * a) - (0.5 if i in (0, nb) else 0)
        for r, h in ((r0, 0.0), (bord - 0.4, 0.0), (bord, -0.3), (r0, -1.5)):
            s.append((r * np.cos(a), y + h, r * np.sin(a)))
        if i:
            b = 4 * (i - 1)
            for k in range(4):
                j = (k + 1) % 4
                f += [[b + k, b + j, b + 4 + j], [b + k, b + 4 + j, b + 4 + k]]
    m = trimesh.Trimesh(np.array(s), np.array(f), process=False)
    if m.face_normals[0][1] < 0:
        m.invert()
    # Une plate-forme au bout, dans les premières branches.
    g = Grille((-14, 35.5, -14), (14, 39.5, 14), 100, 63)
    d = np.maximum(np.hypot(g.x, g.z) - 11.5 - 0.9 * g.bruit(4), np.abs(g.y - 37.2) - 0.5 - 0.1 * g.bruit(3))
    a = np.arctan2(g.z, g.x)
    fin = (nb * pas_rad) % (2 * np.pi)
    ecart = (np.mod(a - fin + np.pi, 2 * np.pi) - np.pi)
    d = np.maximum(d, -np.maximum(np.maximum(-ecart - 1.9, ecart - 0.02), np.maximum(np.hypot(g.x, g.z) - 8.6, 3 - np.hypot(g.x, g.z))))
    creme = lambda p, n: np.array([0.80, 0.66, 0.45]) * (0.8 + 0.2 * np.clip(n[:, 1:2], 0, 1))
    return assembler(peindre(m, creme), maille(g, d, 1500, creme, False))


def rubans(nb, long, large, monte, tombe, sombre, clair, graine, pied=(0, 0, 0), vers=3):
    """Des feuilles en ruban pliées dans la longueur : fougère, palme, herbe raide."""
    h = np.random.default_rng(graine)
    s, f, c = [], [], []
    for i in range(nb):
        a = 2 * np.pi * (i + h.uniform(-0.3, 0.3)) / nb
        k = h.uniform(0.75, 1.1)
        u = np.array([np.cos(a), 0, np.sin(a)])
        v = np.array([-np.sin(a), 0, np.cos(a)])
        b = len(s)
        for j in range(vers * 2 + 1):
            t = j / (vers * 2)
            p = np.array(pied) + u * long * k * t + np.array([0, k * (monte * t - tombe * t * t), 0])
            e = large * np.sin(np.pi * (0.12 + 0.88 * t)) ** 0.7 * (0.0 if j == vers * 2 else 1.0)
            s += [p - v * e - np.array([0, 0.35 * e, 0]), p, p + v * e - np.array([0, 0.35 * e, 0])]
            c += [np.array(sombre) * (1 - t) + np.array(clair) * t] * 3
            if j:
                q = b + 3 * j
                for m in (0, 1):
                    f += [[q - 3 + m, q + m, q - 2 + m], [q - 2 + m, q + m, q + 1 + m]]
    m = trimesh.Trimesh(np.array(s), np.array(f), process=False)
    if m.face_normals[:, 1].mean() < 0:
        m.invert()
    return peindre(m, np.array(c))


def palmier():
    g = Grille((-1, -0.6, -1.6), (2.4, 8.4, 1.6), 120, 71)
    pts = [(1.5 * (t ** 2), 7.9 * t - 0.3, 0) for t in np.linspace(0, 1, 6)]
    d = tronc(g, [(pts[i], pts[i + 1], 0.27 - 0.025 * i, 0.245 - 0.025 * i) for i in range(5)])
    t = maille(g, d + 0.03 * np.sin(g.y * 14), 900, np.array([0.56, 0.45, 0.32]))
    return assembler(t, rubans(11, 3.3, 0.42, 1.5, 3.2, (0.16, 0.33, 0.18), (0.55, 0.66, 0.30), 72, (1.5, 7.6, 0)),
                     rubans(6, 2.2, 0.3, 2.6, 1.9, (0.20, 0.38, 0.20), (0.60, 0.70, 0.33), 73, (1.5, 7.6, 0)))


def plante_desert():
    """Une touffe de colonnes charnues, trouée au bout : plus éponge que cactus."""
    g = Grille((-1.5, -0.3, -1.5), (1.5, 3.2, 1.5), 90, 81)
    d = np.full(g.x.shape, 9.0, np.float32)
    for x, z, h, r in [(0, 0, 2.9, 0.30), (0.62, 0.2, 2.0, 0.24), (-0.5, 0.42, 1.55, 0.25), (-0.3, -0.6, 2.3, 0.22), (0.45, -0.55, 1.1, 0.22)]:
        d = union(d, g.tige((0.5 * x, -0.2, 0.5 * z), (1.25 * x, h - r, 1.25 * z), 0.8 * r, 1.25 * r), 0.12)
        d = moins(d, g.boule((1.25 * x, h + 0.12, 1.25 * z), 0.85 * r), 0.06)
    a = np.arctan2(g.z, g.x)
    d = d + 0.02 * np.sin(14 * a + 3 * g.y)
    return maille(g, d, 1500, lambda p, n: np.array([0.36, 0.47, 0.38]) * (1 - np.clip(p[:, 1:2] / 3, 0, 1)) + np.array([0.83, 0.56, 0.47]) * np.clip(p[:, 1:2] / 3, 0, 1))


def arbre_mort():
    g = Grille((-3, -0.5, -3), (3, 6.4, 3), 120, 91)
    b = [((0, -0.4, 0), (0.3, 2.6, 0), 0.34, 0.22), ((0.3, 2.5, 0), (-0.5, 4.5, 0.4), 0.2, 0.11), ((-0.5, 4.4, 0.4), (0.1, 6.1, 0.1), 0.11, 0.05),
         ((0.2, 2.2, 0), (1.9, 3.9, -0.5), 0.16, 0.08), ((1.9, 3.8, -0.5), (2.2, 5.2, -1.2), 0.08, 0.045), ((-0.1, 3.4, 0.2), (-1.9, 4.3, 1.1), 0.12, 0.055), ((0.1, 1.6, 0), (-0.9, 2.6, -1.4), 0.11, 0.05)]
    return maille(g, tronc(g, b), 1400, np.array([0.34, 0.29, 0.29]))


def ballon():
    """Une poche de gaz de 11 m à côtes, et ses racines qui pendent. L'attache est à l'origine, 18 m sous le sommet."""
    g = Grille((-6.2, 4, -6.2), (6.2, 18.6, 6.2), 100, 95)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x, g.z)
    prof = np.interp(g.y, [4, 5, 6.2, 8, 10.5, 13, 15.5, 17.3, 18.2], [0.3, 0.55, 1.5, 3.7, 5.3, 5.6, 4.5, 2.3, 0])
    d = (r - prof * (1 + 0.055 * np.cos(9 * a))) * 0.7

    def peau(p, n):
        t = np.clip((p[:, 1:2] - 5) / 13, 0, 1)
        cote = 0.5 + 0.5 * np.cos(9 * np.arctan2(p[:, 2:3], p[:, 0:1]))
        c = np.array([0.78, 0.36, 0.46]) * (1 - t) + np.array([0.98, 0.80, 0.62]) * t
        return c * (0.80 + 0.22 * cote)
    poche = maille(g, d, 2600, peau, False)
    g = Grille((-2.4, -0.3, -2.4), (2.4, 6.2, 2.4), 110, 96)
    b = [((0, -0.2, 0), (0, 5.5, 0), 0.20, 0.42)]
    for i in range(6):
        k = i * 1.05
        b.append(((0, 5.2, 0), (1.5 * np.cos(k), 2.2 + 0.5 * (i % 3), 1.5 * np.sin(k)), 0.15, 0.05))
    return assembler(poche, maille(g, tronc(g, b), 900, np.array([0.45, 0.33, 0.27])))


def jardin():
    """Une motte de 24 m tenue par ses racines. Le dessus plat est à l'origine, tout pend dessous."""
    g = Grille((-13.5, -13, -13.5), (13.5, 2.2, 13.5), 130, 98)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x, g.z) * (1 + 0.09 * np.sin(3 * a) + 0.05 * np.sin(7 * a + 1))
    fond = -11.5 * np.clip(1 - (r / 12.0) ** 1.5, 0, 1) - 1.1
    d = np.maximum(np.maximum(g.y - 0.25 * np.cos(r * 0.3), (fond - g.y) * 0.6), (r - 12.0) * 0.9) + 0.55 * g.bruit(2.6, (1, 2, 1)) * np.clip(-g.y, 0, 1)
    for i in range(14):
        b = i * 2.4
        q = 9.5 * np.sqrt((i + 0.5) / 14)
        d = union(d, g.tige((q * np.cos(b), -1.5, q * np.sin(b)), (0.8 * q * np.cos(b + 0.3), -5.0 - 7.0 * (1 - q / 12), 0.8 * q * np.sin(b + 0.3)), 0.75, 0.16), 0.6)

    def terre(p, n):
        dessus = np.clip(3 * n[:, 1:2] - 1.4, 0, 1) * (p[:, 1:2] > -1.5)
        return np.array([0.43, 0.32, 0.26]) * (1 - dessus) + np.array([0.52, 0.66, 0.32]) * dessus
    return maille(g, d, 5000, terre, False)


def buisson():
    b = boules_au_hasard(14, 6, 1.1, 0.35, 0.6, 0.55)
    g = Grille((-1.5, -0.2, -1.5), (1.5, 1.8, 1.5), 64, 15)
    return maille(g, feuillage(g, b, 0.08), 900, vert((0.15, 0.30, 0.19), (0.50, 0.62, 0.29), 0, 1.5))


# --- L'atelier de forge ---

FER, BOIS_F = np.array([0.33, 0.35, 0.39]), np.array([0.50, 0.34, 0.20])


def pave(g, c, demi, rond=0.02):
    """Une boîte aux arêtes usées."""
    q = [np.abs(a - m) - d + rond for a, m, d in zip((g.x, g.y, g.z), c, demi)]
    dehors = np.sqrt(sum(np.maximum(a, 0) ** 2 for a in q))
    return dehors + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - rond


def poutre(a, b, large, haut, teinte=BOIS_F, graine=0):
    """Un madrier de a à b, équarri à la main : ses coins ne sont pas tout à fait droits."""
    a, b = np.array(a, float), np.array(b, float)
    u = (b - a) / np.linalg.norm(b - a)
    v = np.cross(u, (0, 1, 0) if abs(u[1]) < 0.9 else (0, 0, 1))
    v /= np.linalg.norm(v)
    w = np.cross(v, u)
    h = np.random.default_rng(graine)
    s = [p + v * x * large * h.uniform(0.43, 0.53) + w * y * haut * h.uniform(0.43, 0.53) for p in (a, b) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    m = trimesh.convex.convex_hull(np.array(s))
    m.unmerge_vertices()
    return peindre(m, teinte * h.uniform(0.82, 1.12))


def forge_enclume():
    """Un bloc de fer posé sur une souche cerclée. Dessus à 0,82 m."""
    g = Grille((-0.5, -0.06, -0.42), (0.5, 0.9, 0.42), 120, 301)
    a = np.arctan2(g.z, g.x)
    r = np.hypot(g.x / 1.12, g.z)
    souche = np.maximum(r - (0.34 + 0.05 * np.clip(0.3 - g.y, 0, 1) + 0.008 * np.sin(11 * a + 2 * np.sin(3 * a))), g.y - 0.64)
    m = [maille(g, souche, 1100, lambda p, n: BOIS_F * (0.62 + 0.35 * np.clip(n[:, 1:2], 0, 1) + 0.25 * p[:, 1:2]))]
    bloc = pave(g, (0, 0.72, 0), (0.44, 0.10, 0.35), 0.022) + 0.004 * g.bruit(0.16)
    bloc = np.minimum(np.maximum(bloc, g.y - 0.82), 99)
    m.append(aretes(maille(g, bloc, 1500, lambda p, n: FER * (0.72 + 0.5 * np.clip(n[:, 1:2], 0, 1)), False), 0.5))
    cercle = np.maximum(np.abs(r - 0.365) - 0.02, np.abs(g.y - 0.5) - 0.035)
    m.append(maille(g, cercle, 700, FER * 0.8, False))
    return assembler(*m)


def forge_foyer():
    """Une cuve de pierres maçonnées, pleine de charbon. Bord à 0,80 m, braises à part."""
    ms = []
    h = np.random.default_rng(302)
    for rang in range(3):
        nb = 9
        for i in range(nb):
            k = (i + 0.5 * (rang % 2)) * 2 * np.pi / nb
            g = Grille((-0.26, -0.22, -0.26), (0.26, 0.22, 0.26), 30, 310 + 20 * rang + i)
            d = g.bloc((0, 0, 0), (0.205, 0.155, 0.15), 5, 0.05, 0.86)
            m = maille(g, d, 130, np.array([0.55, 0.55, 0.56]) * h.uniform(0.78, 1.06), False)
            t = trimesh.transformations.translation_matrix((0.50 * np.cos(k), 0.13 + 0.265 * rang, 0.50 * np.sin(k))) @ trimesh.transformations.rotation_matrix(np.pi / 2 - k, (0, 1, 0))
            m.apply_transform(t)
            ms.append(aretes(m, 0.35))
    g = Grille((-0.45, 0.3, -0.45), (0.45, 0.8, 0.45), 60, 303)
    lit = np.maximum(np.hypot(g.x, g.z) - 0.43, g.y - 0.58 - 0.05 * g.bruit(0.1))
    ms.append(maille(g, lit, 900, np.array([0.13, 0.12, 0.13]), False))
    return assembler(*ms)


def forge_braises():
    """Les morceaux de charbon du dessus : c'est le jeu qui les fait rougir."""
    h = np.random.default_rng(304)
    ms = []
    for i in range(70):
        r, k = 0.38 * np.sqrt(h.uniform()), h.uniform(0, 2 * np.pi)
        t = h.uniform(0.035, 0.065)
        pts = h.normal(size=(9, 3))
        pts = pts / np.linalg.norm(pts, axis=1)[:, None] * t * h.uniform(0.75, 1.1, (9, 1))
        m = trimesh.convex.convex_hull(pts + (r * np.cos(k), 0.63 + h.uniform(-0.015, 0.03) + 0.04 * (1 - r / 0.38), r * np.sin(k)))
        m.unmerge_vertices()
        ms.append(peindre(m, np.ones(3) * h.uniform(0.25, 1.0)))
    return assembler(*ms)


def forge_chevalet():
    """Deux tréteaux et un axe de fer à 1,02 m : on y roule la plaque."""
    ms = []
    for i, x in enumerate((-0.43, 0.43)):
        for j, z in enumerate((-0.30, 0.30)):
            ms.append(poutre((x, -0.03, z), (x * 0.99, 1.02, 0.03 * np.sign(z)), 0.075, 0.075, graine=320 + 2 * i + j))
        ms.append(poutre((x, 0.42, -0.21), (x, 0.42, 0.21), 0.06, 0.07, graine=330 + i))
    ms.append(poutre((-0.43, 0.2, 0.0), (0.43, 0.2, 0.0), 0.06, 0.08, graine=335))
    axe = trimesh.creation.cylinder(0.018, 1.04, 14, transform=trimesh.transformations.translation_matrix((0, 1.02, 0)) @ trimesh.transformations.rotation_matrix(np.pi / 2, (0, 1, 0)))
    ms.append(aretes(peindre(axe, FER), 0.6))
    return assembler(*ms)


def forge_marteau():
    """La masse. L'origine est au milieu de la face qui frappe, le manche part vers +Z."""
    g = Grille((-0.1, -0.02, -0.1), (0.1, 0.24, 0.1), 72, 305)
    r = np.hypot(g.x, g.z)
    a = np.maximum(np.abs(g.x), np.abs(g.z)) * 0.55 + 0.45 * r  # un carré aux coins ronds
    corps = a - np.interp(g.y, [0, 0.02, 0.05, 0.09, 0.14, 0.19, 0.215], [0.050, 0.062, 0.062, 0.050, 0.050, 0.058, 0.050])
    d = np.maximum(corps, np.maximum(0.0 + 2.2 * r * r - g.y, g.y - 0.215))
    tete = aretes(maille(g, d, 900, lambda p, n: FER * (0.85 + 0.45 * np.clip(-n[:, 1:2], 0, 1)), False), 0.5)
    g = Grille((-0.05, 0.05, -0.08), (0.05, 0.18, 0.86), 150, 306)
    manche = np.hypot(g.x / 0.75, g.y - 0.115) - np.interp(g.z, [-0.07, 0.1, 0.45, 0.78, 0.84], [0.022, 0.021, 0.017, 0.022, 0.026])
    manche = np.maximum(manche, np.maximum(-0.065 - g.z, g.z - 0.85))
    return assembler(tete, maille(g, manche, 500, lambda p, n: BOIS_F * (1.25 - 0.25 * np.clip(p[:, 2:3], 0, 1)), False))


def forge_abri():
    """Quatre poteaux, un toit qui descend vers l'arrière, trois murs de planches, et un sol de dalles."""
    ms = []
    for i, (x, z, y) in enumerate([(-2.05, 1.25, 2.75), (2.05, 1.25, 2.75), (-2.05, -1.25, 2.2), (2.05, -1.25, 2.2)]):
        ms.append(poutre((x, -0.3, z), (x, y, z), 0.17, 0.17, graine=340 + i))
        ms.append(poutre((x, y - 0.55, z), (x - 0.5 * np.sign(x), y - 0.04, z), 0.09, 0.09, graine=350 + i))
    for i, (z, y) in enumerate([(1.25, 2.82), (-1.25, 2.27)]):
        ms.append(poutre((-2.4, y, z), (2.4, y, z), 0.15, 0.17, graine=360 + i))
    for i in range(17):
        x = -2.4 + 0.3 * i
        h = np.random.default_rng(370 + i)
        ms.append(poutre((x, 2.99 + h.uniform(0, 0.02), 1.72 + h.uniform(-0.06, 0.06)), (x, 2.25 + h.uniform(0, 0.02), -1.72 + h.uniform(-0.1, 0.1)), 0.31, 0.045, BOIS_F * 0.92, 380 + i))
    # Le fond et les côtés sont fermés : il y fait sombre, on voit le métal rougir.
    for i in range(15):
        x = -2.1 + 0.3 * i
        h = np.random.default_rng(440 + i)
        ms.append(poutre((x, -0.3, -1.36), (x + h.uniform(-0.01, 0.01), 2.36, -1.36), 0.315, 0.05, BOIS_F * h.uniform(0.62, 0.78), 440 + i))
    for cote in (-1, 1):
        for i in range(7):
            z = -1.2 + 0.3 * i
            ms.append(poutre((2.14 * cote, -0.3, z), (2.14 * cote, 2.24 + 0.21 * (z + 1.35), z), 0.05, 0.315, BOIS_F * 0.7, 460 + i + 10 * cote))
    for i in range(6):
        ms.append(poutre((-1.95 + 0.13 * i, 0.0, -1.05), (-1.95 + 0.13 * i, 0.5 + 0.1 * (i % 3), -1.12), 0.1, 0.1, BOIS_F * 0.8, 400 + i))
    h = np.random.default_rng(410)
    for i in range(7):
        for j in range(5):
            g = Grille((-0.42, -0.1, -0.42), (0.42, 0.1, 0.42), 30, 420 + 7 * j + i)
            m = maille(g, g.bloc((0, 0, 0), (0.33, 0.06, 0.31), 7, 0.06, 0.8), 90, np.array([0.60, 0.59, 0.56]) * h.uniform(0.82, 1.05), False)
            m.apply_translation((-1.95 + 0.65 * i + h.uniform(-0.03, 0.03), -0.045, -1.25 + 0.63 * j + h.uniform(-0.03, 0.03)))
            ms.append(aretes(m, 0.35))
    return assembler(*ms)


NOMS = {
    "rocher_a": lambda: rocher(4.0, 11), "rocher_b": lambda: rocher(2.0, 14, (0.52, 0.36, 0.42), 2, 900), "rocher_c": dalles,
    "desert_arche": arche, "desert_bloc_a": lambda: bloc_desert(9, 2), "desert_bloc_b": lambda: bloc_desert(13, 7), "desert_bloc_c": lambda: bloc_desert(5, 9),
    "desert_champignon": champignon, "desert_aiguille": aiguille, "desert_plante": plante_desert,
    "prairie_arbre_a": prairie_a, "prairie_arbre_b": prairie_b, "prairie_buisson": buisson,
    "foret_arbre_a": foret_a, "foret_arbre_b": foret_b, "foret_arbre_geant": geant, "geant_rampe": geant_rampe,
    "foret_fougere": lambda: rubans(11, 1.3, 0.20, 1.9, 1.7, (0.20, 0.38, 0.22), (0.55, 0.70, 0.34), 4),
    "ciel_ballon": ballon, "ciel_jardin": jardin,
    "feu_orgues": orgues, "feu_aiguille": lambda: lames(7, 12, 19), "feu_arbre_mort": arbre_mort,
    "glace_serac": serac, "grotte_cristal": cristal, "mine_entree": mine_entree, "plage_palmier": palmier,
    "forge_enclume": forge_enclume, "forge_foyer": forge_foyer, "forge_braises": forge_braises, "forge_chevalet": forge_chevalet,
    "forge_marteau": forge_marteau, "forge_abri": forge_abri,
}


# --- Textures ---

def texture(nom, graine, teinte, traits, force, angle=0.0, points=0.0):
    """De larges coups de pinceau qui se répètent sans raccord. traits : (longueur, largeur) en pixels."""
    n = 1024
    h = np.random.default_rng(graine)
    f = np.fft.fft2(h.normal(size=(n, n)))
    u, v = np.meshgrid(np.fft.fftfreq(n), np.fft.fftfreq(n))
    c, s = np.cos(angle), np.sin(angle)
    v1, u1 = -s * u + c * v, c * u + s * v
    total = 0
    for k, p in ((1.0, 1.0), (0.4, 0.55), (3.0, 0.5)):
        t = np.fft.ifft2(f * np.exp(-2 * (np.pi * k) ** 2 * ((traits[0] * u1) ** 2 + (traits[1] * v1) ** 2))).real
        t = t / t.std()
        # Des aplats aux bords nets plutôt qu'un dégradé.
        total = total + p * (0.35 * t + 0.65 * (np.tanh(5 * (t - 0.5)) + np.tanh(5 * (t + 0.6))) * 0.7)
        f = np.fft.fft2(h.normal(size=(n, n)))
    total = total / total.std()
    if points:
        t = ndimage.gaussian_filter(h.normal(size=(n, n)), 3, mode="wrap")
        total += points * (t / t.std() > 2.6)
    image = np.clip(np.array(teinte) * (1 + force * np.clip(total, -2.5, 2.5))[..., None], 0, 1)
    Image.fromarray((image * 255).astype(np.uint8)).save(TEXTURES / f"{nom}.png", optimize=True)


SOLS = {
    "herbe": (1, (0.50, 0.62, 0.32), (16, 5), 0.10, 1.3), "terre_foret": (2, (0.28, 0.34, 0.21), (13, 8), 0.15, 0.4, 1.5),
    "sable": (3, (0.91, 0.82, 0.62), (40, 6), 0.035, 0.1), "sable_rouge": (4, (0.80, 0.49, 0.33), (36, 7), 0.06, 0.2, 1.2),
    "roche_claire": (5, (0.70, 0.69, 0.62), (11, 30), 0.10, 0.1), "roche_rouge": (6, (0.72, 0.40, 0.29), (70, 7), 0.13, 0.03),
    "basalte": (7, (0.26, 0.25, 0.28), (9, 36), 0.18, 0.0), "neige": (8, (0.93, 0.96, 0.99), (34, 12), 0.025, 0.3),
    "glace": (9, (0.62, 0.82, 0.92), (50, 5), 0.08, 0.7), "cendre": (10, (0.30, 0.28, 0.29), (14, 12), 0.16, 0.9, -1.5),
}

if __name__ == "__main__":
    voulus = sys.argv[1:]
    MODELES.mkdir(parents=True, exist_ok=True)
    TEXTURES.mkdir(parents=True, exist_ok=True)
    for nom, faire in NOMS.items():
        fichier = MODELES / f"{nom}.glb"
        if nom in voulus or (not voulus and not fichier.exists()):
            m = faire()
            # trimesh n'écrit les normales que si elles ont été calculées.
            m.vertex_normals
            fichier.write_bytes(m.export(file_type="glb", include_normals=True))
            print(f"{nom:20s} {len(m.faces):6d} faces  {np.round(m.extents, 1)}  pied {m.bounds[0][1]:.1f}", flush=True)
    for nom, r in SOLS.items():
        if nom in voulus or (not voulus and not (TEXTURES / f"{nom}.png").exists()):
            texture(nom, *r)
