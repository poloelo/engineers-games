"""Donne un squelette au personnage provisoire : relit monde/modeles/personnage.glb et l'écrit de nouveau, os compris.

Les os portent les noms de ceux de Meshy : vue/allure.gd fait bouger l'un ou l'autre.
  pip install bpy ; python3 outils/personnage.py && python3 outils/squelette.py
Repère du jeu (Y en haut, regard vers -Z) pour les nombres, tourné pour Blender à la fin.
"""
import sys
from pathlib import Path
import bpy
import numpy as np

FICHIER = str(Path(__file__).resolve().parent.parent / "monde/modeles/personnage.glb")
E, C, P = (0.172, 1.372, 0.018), (0.250, 1.112, 0.030), (0.292, 0.880, -0.035)  # comme dans personnage.py
H, G, A = (0.088, 0.93, 0.008), (0.112, 0.505, -0.012), (0.125, 0.10, 0.022)
# nom: (parent, tête, bout, épaisseur autour de l'os)
OS = {
    "Hips": (None, (0, 0.95, 0.01), (0, 1.04, 0.01), 0.14),
    "Spine02": ("Hips", (0, 1.04, 0.01), (0, 1.17, 0.01), 0.14),
    "Spine01": ("Spine02", (0, 1.17, 0.01), (0, 1.29, 0.01), 0.14),
    "Spine": ("Spine01", (0, 1.29, 0.01), (0, 1.43, 0.02), 0.13),
    "neck": ("Spine", (0, 1.44, 0.02), (0, 1.56, 0.0), 0.05),
    "Head": ("neck", (0, 1.56, 0.0), (0, 1.78, 0.0), 0.10),
}
for cote, s in (("Left", -1), ("Right", 1)):
    m = lambda p: (p[0] * s, p[1], p[2])
    OS |= {
        cote + "Shoulder": ("Spine", m((0.04, 1.40, 0.02)), m((0.14, 1.385, 0.018)), 0.05),
        cote + "Arm": (cote + "Shoulder", m(E), m(C), 0.055),
        cote + "ForeArm": (cote + "Arm", m(C), m(P), 0.048),
        cote + "Hand": (cote + "ForeArm", m(P), m((0.296, 0.76, -0.048)), 0.04),
        cote + "UpLeg": ("Hips", m(H), m(G), 0.085),
        cote + "Leg": (cote + "UpLeg", m(G), m(A), 0.062),
        cote + "Foot": (cote + "Leg", m(A), m((0.14, 0.03, -0.10)), 0.05),
        cote + "ToeBase": (cote + "Foot", m((0.14, 0.03, -0.10)), m((0.142, 0.03, -0.18)), 0.05),
    }
TRONC = ["Hips", "Spine02", "Spine01", "Spine"]
BRAS = [c + o for c in ("Left", "Right") for o in ("Shoulder", "Arm", "ForeArm")]
JAMBES = [c + o for c in ("Left", "Right") for o in ("UpLeg", "Leg")]
PIEDS = [c + o for c in ("Left", "Right") for o in ("Foot", "ToeBase", "Leg")]


def os_de(nom):
    """Les os qui peuvent tirer ce morceau. Un seul : il suit sans se déformer."""
    famille = nom.split("_")[0]
    if nom == "peau_tete":
        return ["Head", "neck"]
    if famille in ("peau", "yeux", "cheveux", "barbe", "chapeau", "lunettes"):
        return ["Head"]
    return {"veste": TRONC + BRAS + ["LeftUpLeg", "RightUpLeg"], "chemise": ["Spine", "neck"], "pantalon": ["Hips"] + JAMBES,
            "sac": ["Spine01"], "metal": ["Spine01"]}.get(famille) or {"cuir_bottes": PIEDS, "cuir_gants": ["LeftHand", "RightHand"], "cuir_sangles": TRONC}[nom]


def loin(p, nom):
    """Distance à l'os, moins son épaisseur."""
    _, a, b, r = OS[nom]
    a, b = np.array(a), np.array(b)
    t = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) - r


def poids(nom, p):
    noms = os_de(nom)
    d = np.stack([loin(p, n) for n in noms], 1)
    flou = 0.012 if nom == "cuir_bottes" else 0.022
    w = np.exp(-(d - d.min(1, keepdims=True)) / flou)
    for i, n in enumerate(noms):
        # Rien ne tire l'autre côté du corps, sauf au milieu où les deux cuisses se partagent le tissu.
        s = -1 if n.startswith("Left") else 1 if n.startswith("Right") else 0
        if s:
            w[:, i] *= np.clip(0.5 + s * p[:, 0] / 0.05, 0, 1)
        if nom == "veste" and n.endswith("UpLeg"):
            w[:, i] *= np.clip((0.97 - p[:, 1]) / 0.12, 0, 1)
        if nom == "veste" and not s:
            w[:, i] *= np.clip((0.235 - np.abs(p[:, 0])) / 0.05, 0.0, 1) + 1e-6
    if nom == "veste":
        # Le pan de la veste passe contre la manche : sous la ceinture, chacun garde ses os.
        manche = np.where(p[:, 1] > 1.06, 1.0, np.where(p[:, 1] < 0.86, 0.0, np.abs(p[:, 0]) > 0.21 + 0.1 * (1.06 - p[:, 1])))
        for i, n in enumerate(noms):
            w[:, i] *= manche if n.endswith(("Arm", "Shoulder")) else np.where(p[:, 1] > 1.06, 1.0, 1.0 - manche) + 1e-9
    w[w < 0.02 * w.max(1, keepdims=True)] = 0
    garde = np.sort(w, 1)[:, -4:][:, :1]
    w = np.where(w >= garde, w, 0)
    return noms, w / w.sum(1, keepdims=True)


def blender(p):
    return (p[0], -p[2], p[1])


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=FICHIER)
for o in [o for o in bpy.data.objects if o.type != "MESH"]:
    bpy.data.objects.remove(o)
armature = bpy.data.armatures.new("Squelette")
squelette = bpy.data.objects.new("Squelette", armature)
bpy.context.collection.objects.link(squelette)
bpy.context.view_layer.objects.active = squelette
bpy.ops.object.mode_set(mode="EDIT")
for nom, (parent, a, b, _) in OS.items():
    e = armature.edit_bones.new(nom)
    e.head, e.tail = blender(a), blender(b)
    e.parent = armature.edit_bones[parent] if parent else None
bpy.ops.object.mode_set(mode="OBJECT")
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    o.parent = None
    o.data.transform(o.matrix_world)
    o.matrix_world.identity()
    p = np.empty(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", p)
    p = p.reshape(-1, 3)
    p = np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1)
    o.vertex_groups.clear()
    noms, w = poids(o.name, p)
    for i, n in enumerate(noms):
        g = o.vertex_groups.new(name=n)
        for v in np.nonzero(w[:, i])[0]:
            g.add([int(v)], float(w[v, i]), "REPLACE")
    o.parent = squelette
    o.modifiers.new("Squelette", "ARMATURE").object = squelette
bpy.ops.export_scene.gltf(filepath=FICHIER, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                          export_materials="PLACEHOLDER", export_animations=False, export_yup=True)
