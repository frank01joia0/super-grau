"""Monta modelos/piloto.glb: humano do MakeHuman (MPFB) com roupa, luvas e capacete.

Uso: BLENDER_USER_RESOURCES=<perfil com MPFB> blender -b -P ferramentas/modelar_piloto.py -- <pasta com os recursos CC0 do MakeHuman>
"""
import importlib
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
RAIZ = Path(__file__).resolve().parent.parent
PASTA = Path(sys.argv[sys.argv.index("--") + 1]).resolve()

from formas import Moto as Oficina, catmull

of = Oficina()  # cena limpa e materiais das peças rígidas
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
humano = importlib.import_module("bl_ext.user_default.mpfb.services.humanservice").HumanService

corpo = humano.create_human(mask_helpers=True, detailed_helpers=True, extra_vertex_groups=True, feet_on_ground=True, scale=.1,
    macro_detail_dict={"gender": 1.0, "age": .5, "muscle": .62, "weight": .5, "proportions": .6, "height": .52, "cupsize": .5, "firmness": .5,
        "race": {"asian": .15, "caucasian": .5, "african": .35}})
esqueleto = humano.add_builtin_rig(corpo, "game_engine")
humano.set_character_skin(str(next(PASTA.glob("skins/*/*male2.mhmat"))), corpo, skin_type="GAMEENGINE")
for arquivo, tipo in (("clothes/male_casualsuit05/male_casualsuit05.mhclo", "Clothes"), ("clothes/shoes05/shoes05.mhclo", "Clothes"),
        ("eyes/low-poly/low-poly.mhclo", "Eyes"), ("eyebrows/eyebrow001/eyebrow001.mhclo", "Eyebrows")):
    if (PASTA / arquivo).exists():
        humano.add_mhclo_asset(str(PASTA / arquivo), corpo, asset_type=tipo, subdiv_levels=0, material_type="GAMEENGINE")
    else:
        print("FALTA", arquivo)

malhas = [o for o in bpy.data.objects if o.type == "MESH"]
for o in malhas:
    bpy.context.view_layer.objects.active = o
    if o.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for m in list(o.modifiers):
        if m.type == "ARMATURE":
            continue
        if m.type == "SUBSURF":
            o.modifiers.remove(m)
        else:
            bpy.ops.object.modifier_apply(modifier=m.name)

# Luvas: as mãos do próprio corpo, um pouco mais grossas.
luva = bpy.data.materials["PretoFosco"].copy()
luva.name = "Luva"
corpo.data.materials.append(luva)
mao = {g.index for g in corpo.vertex_groups if g.name.startswith(("hand_", "index_", "middle_", "ring_", "pinky_", "thumb_"))}
eh_mao = [sum(g.weight for g in v.groups if g.group in mao) > .45 for v in corpo.data.vertices]
normais = [v.normal.copy() for v in corpo.data.vertices]
for p in corpo.data.polygons:
    if all(eh_mao[i] for i in p.vertices):
        p.material_index = len(corpo.data.materials) - 1
for v, n, sim in zip(corpo.data.vertices, normais, eh_mao):
    if sim:
        v.co += n * .0025
for o in malhas:
    for p in o.data.polygons:
        p.use_smooth = True

# Capacete integral com a viseira aberta, medido pela cabeça.
cab = {g.index for g in corpo.vertex_groups if g.name == "head"}
pts = np.array([corpo.matrix_world @ v.co for v in corpo.data.vertices if sum(g.weight for g in v.groups if g.group in cab) > .8])
topo, frente, tras = pts[:, 2].max(), pts[:, 1].min(), pts[:, 1].max()
cy, cz = (frente + tras) / 2 + .006, topo - .118
A, B, C = .134, (tras - frente) / 2 + .034, .148
print("cabeça", topo, frente, tras)
n_lat, n_lon = 40, 72
bm = bmesh.new()
def ponto(lat, lon, f=1.0):
    # lon 0 = frente (-Y do Blender, frente do MakeHuman)
    z = math.sin(lat)
    r = math.copysign(abs(math.cos(lat)) ** .82, math.cos(lat))
    queixo = max(0, -z) * max(0, math.cos(lon)) ** 2 * .10
    return Vector((A * f * r * math.sin(lon), cy - (B * f * r * math.cos(lon)) * (1 + queixo), cz + C * f * z * (1.0 if z > 0 else 1.06)))
grade = [[bm.verts.new(ponto(-1.02 + (math.pi / 2 + 1.02) * i / n_lat, 2 * math.pi * j / n_lon)) for j in range(n_lon)] for i in range(n_lat + 1)]
for i in range(n_lat):
    for j in range(n_lon):
        lat = -1.02 + (math.pi / 2 + 1.02) * (i + .5) / n_lat
        lon = (2 * math.pi * (j + .5) / n_lon + math.pi) % (2 * math.pi) - math.pi
        # Abertura do rosto.
        if (abs(lon) / 1.12) ** 4 + (abs(lat + .02) / .40) ** 4 < 1:
            continue
        k = (j + 1) % n_lon
        try:
            bm.faces.new((grade[i][j], grade[i][k], grade[i + 1][k], grade[i + 1][j]))
        except ValueError:
            pass
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.014)
of.no = "Capacete"
of.malha(bm, "Pintura", 50)
borda = [ponto(.40 * np.sign(math.sin(t)) * abs(math.sin(t)) ** .5 - .02, 1.12 * np.sign(math.cos(t)) * abs(math.cos(t)) ** .5, 1.004) for t in np.linspace(0, 2 * math.pi, 48)]
of.tubo(borda, .006, "Borracha", 8, False)
barra = [ponto(-1.0, t, .985) for t in np.linspace(0, 2 * math.pi, 40)]
of.tubo(barra, .009, "Borracha", 8, False)
# Viseira levantada, faixa e entradas de ar.
vis = [[ponto(la, lo, 1.035) for lo in np.linspace(-1.25, 1.25, 12)] for la in np.linspace(.48, 1.02, 6)]
of.pele(vis, "Bolha", .003, 30, 12, False)
for s in (-1, 1):
    of.torno([(0, .012), (.022, .01), (.026, 0)], ponto(.12, s * 1.42, 1.01), "PretoFosco", 20, (s, 0, 0))
    of.caixa(ponto(-.66, s * .28, 1.03), (.035, .012, .014), "PretoFosco", .004)
of.pele([[Vector((x, *ponto(la, 0, 1.012)[1:])) for la in np.linspace(1.1, 2.9, 14)] for x in (-.022, 0, .022)], "Pintura2", .003, 30, 5, False)
partes = of.grupos["Capacete"]
bpy.ops.object.select_all(action="DESELECT")
for o in partes:
    o.select_set(True)
bpy.context.view_layer.objects.active = partes[0]
bpy.ops.object.join()
capacete = bpy.context.view_layer.objects.active
capacete.name = capacete.data.name = "Capacete"
g = capacete.vertex_groups.new(name="head")
g.add(range(len(capacete.data.vertices)), 1.0, "REPLACE")
capacete.parent = esqueleto
capacete.modifiers.new("Armature", "ARMATURE").object = esqueleto

# Só a sobrancelha é recortada; o resto translúcido embaralharia as faces.
for m in bpy.data.materials:
    if m.use_nodes and m.name.startswith("Human"):
        for no in m.node_tree.nodes:
            if no.type == "BSDF_PRINCIPLED" and "eyebrow" not in m.name:
                for l in list(no.inputs["Alpha"].links):
                    m.node_tree.links.remove(l)
                no.inputs["Alpha"].default_value = 1

# Texturas menores para o celular.
for im in bpy.data.images:
    if im.size[0] > 1024:
        im.scale(1024, 1024)
esqueleto.name = "Esqueleto"
for o in bpy.data.objects:
    if o.type == "MESH":
        o.name = o.name.replace("Human.", "").replace("Human", "Corpo")
bpy.ops.export_scene.gltf(filepath=str(RAIZ / "modelos" / "piloto.glb"), export_format="GLB", export_yup=True, export_image_format="AUTO",
    export_skins=True, export_morph=False, export_animations=False)
print("MODELO", [(o.name, len(o.data.polygons), [m.name for m in o.data.materials]) for o in bpy.data.objects if o.type == "MESH"], (RAIZ / "modelos/piloto.glb").stat().st_size // 1024, "kB")
for b in esqueleto.data.bones:
    if b.name in ("pelvis", "spine_01", "head", "upperarm_l", "hand_l", "calf_l", "foot_l"):
        print("OSSO", b.name, [round(x, 3) for x in esqueleto.matrix_world @ b.head_local])
