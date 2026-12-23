"""Prepara os objetos de rua em modelos/cenario/.

Uso: blender -b --factory-startup -P ferramentas/modelar_cenario.py -- <pasta com os .gltf da Poly Haven>
"""
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
from pecas_moto import *
from formas import Moto
from mathutils import Vector

DESTINO = RAIZ / "modelos" / "cenario"
PASTA = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
# nome de origem: (nome no jogo, triângulos, lado máximo da textura)
OBJETOS = {"island_tree_02": ("arvore", 4200, 512), "shrub_02": ("arbusto", 700, 512)}


def converter(origem, nome, alvo, lado):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(PASTA / origem / f"{origem}.gltf"))
    malhas = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in malhas:
        o.select_set(True)
    bpy.context.view_layer.objects.active = malhas[0]
    if len(malhas) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for outro in [x for x in bpy.data.objects if x != o]:
        bpy.data.objects.remove(outro)
    antes = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if nome in ("arvore", "arbusto"):
        # São centenas de milhares de folhas modeladas uma a uma.
        reduzir_folhas(o, alvo)
    tri = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if tri > alvo:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = alvo / tri
        bpy.ops.object.modifier_apply(modifier="d")
    for im in bpy.data.images:
        if max(im.size) > lado:
            im.scale(lado, lado)
    o.name = o.data.name = nome
    bpy.ops.export_scene.gltf(filepath=str(DESTINO / f"{nome}.glb"), export_format="GLB", export_yup=True)
    print("CENARIO", nome, antes, "->", sum(len(p.vertices) - 2 for p in o.data.polygons), [m.name for m in o.data.materials], [round(x, 2) for x in o.dimensions], (DESTINO / f"{nome}.glb").stat().st_size // 1024, "kB")


def textura_folhas():
    """Ramo com folhas sobre fundo transparente, desenhado aqui."""
    n = 512
    rng = np.random.default_rng(7)
    y, x = np.mgrid[0:n, 0:n] / n
    im = np.zeros((n, n, 4))
    im[..., :3] = (.16, .26, .07)
    for k in range(150):
        a, r = rng.uniform(0, 2 * pi), .43 * rng.random() ** .6
        cx, cy = .5 + r * cos(a), .5 + r * sen(a)
        t = a + rng.normal() * .8
        comp, larg = rng.uniform(.045, .075), rng.uniform(.016, .026)
        u = (x - cx) * cos(t) + (y - cy) * sen(t)
        v = -(x - cx) * sen(t) + (y - cy) * cos(t)
        dentro = np.abs(v) < larg * np.clip(1 - (u / comp) ** 2, 0, 1) ** .8
        dentro &= np.abs(u) < comp
        claro = rng.uniform(.5, 1.0) * (.55 + .45 * k / 150)
        cor = np.array([.42 + rng.uniform(-.08, .14), .60, .17]) * claro
        nervura = 1 + .25 * (np.abs(v) < .0022) - .18 * (v > 0)
        im[dentro, :3] = (cor[None] * nervura[dentro][:, None]).clip(0, 1)
        im[dentro, 3] = 1
    img = bpy.data.images.new("folhas", n, n, alpha=True)
    img.pixels = im[::-1].ravel()
    img.pack()
    return img


def reduzir_folhas(o, alvo):
    """Troca as folhas modeladas por cartões nos mesmos lugares."""
    folhas = [i for i, m in enumerate(o.data.materials) if any(p in m.name.lower() for p in ("leaf", "leaves", "twig", "foliage", "shrub"))]
    me = o.data
    centros = np.array([p.center for p in me.polygons if p.material_index in folhas])
    rng = np.random.default_rng(1)
    quantos = int(alvo * .55 / 2)
    lugares = centros[rng.choice(len(centros), quantos)]
    meio = centros.mean(0)
    vao = np.ptp(centros, axis=0).max()
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in folhas or "branches" in me.materials[f.material_index].name], context="FACES")
    bm.to_mesh(me)
    resto = len(bm.faces)
    bm.free()
    if resto > alvo * .45:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = alvo * .45 / resto
        bpy.ops.object.modifier_apply(modifier="d")
    mat = bpy.data.materials.new("Folhas")
    mat.use_nodes = True
    no = mat.node_tree.nodes.new("ShaderNodeTexImage")
    no.image = textura_folhas()
    b = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(no.outputs[0], b.inputs["Base Color"])
    mat.node_tree.links.new(no.outputs[1], b.inputs["Alpha"])
    b.inputs["Roughness"].default_value = .75
    vs, fs, uvs, ns = [], [], [], []
    for c in lugares:
        t = vao * rng.uniform(.085, .15)
        d = c - meio
        d = d / (np.linalg.norm(d) + 1e-6)
        n = d + rng.normal(size=3) * .75
        n /= np.linalg.norm(n)
        a = np.cross(n, rng.normal(size=3))
        a /= np.linalg.norm(a)
        e = np.cross(n, a)
        k = len(vs)
        vs += [c + t * (-a - e), c + t * (a - e), c + t * (a + e), c + t * (-a + e)]
        fs.append((k, k + 1, k + 2, k + 3))
        uvs += [(0, 0), (1, 0), (1, 1), (0, 1)]
        ns += [tuple(d * .8 + np.array([0, 0, .35]))] * 4  # luz de copa redonda, não de cartão
    fm = bpy.data.meshes.new("folhas")
    fm.from_pydata([tuple(v) for v in vs], [], fs)
    fm.uv_layers.new(name=me.uv_layers[0].name if me.uv_layers else "UVMap")
    for l in fm.loops:
        fm.uv_layers[0].data[l.index].uv = uvs[l.vertex_index]
    fm.polygons.foreach_set("use_smooth", [True] * len(fs))
    fm.normals_split_custom_set_from_vertices([Vector(n).normalized() for n in ns])
    fm.materials.append(mat)
    fo = bpy.data.objects.new("folhas", fm)
    bpy.context.scene.collection.objects.link(fo)
    fo.select_set(True)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()


def carro():
    """Hatch popular dos anos 90, frente para +y. Comprimento 3,8 m."""
    m = Moto()
    m.grupo("Carroceria")
    L = [  # y, meia largura embaixo, meia largura no ombro, z de baixo, z do ombro, z do capô/teto baixo
        (1.88, .60, .62, .34, .56, .60), (1.80, .74, .75, .26, .62, .68), (1.45, .79, .79, .22, .74, .80), (.95, .80, .80, .20, .82, .88),
        (.55, .80, .80, .20, .86, .91), (-.3, .80, .80, .20, .88, .92), (-1.1, .80, .79, .20, .88, .92), (-1.65, .78, .76, .24, .86, .90), (-1.83, .72, .70, .30, .80, .84), (-1.90, .62, .60, .38, .70, .74)]
    m.casco([(y, [(0, zt), (b * .75, zt - .012), (b * .985, zo), (a * 1.0, (zi + zo) / 2), (a * .97, zi + .06), (a * .8, zi), (0, zi)]) for y, a, b, zi, zo, zt in L], "Pintura", 60, 60, quina=30)
    # Cabine: vidro por baixo, teto e colunas por cima.
    C = [(.62, .66, .90, .905), (.18, .60, .90, 1.27), (-.10, .585, .90, 1.36), (-.9, .575, .90, 1.37), (-1.45, .57, .89, 1.31), (-1.78, .60, .88, .93)]
    m.casco([(y, [(0, zt), (a * .7, zt - .012), (a * .93, zt - .05), ((a + .72) / 2, (zb + zt) / 2), (.73, zb), (0, zb)]) for y, a, zb, zt in C], "PretoBrilho", 44, 40, quina=30)
    topo = lambda y, a, zt: [(-a * .94, y, zt - .042), (-a * .7, y, zt), (0, y, zt + .014), (a * .7, y, zt), (a * .94, y, zt - .042)]
    m.pele([topo(.12, .60, 1.29), topo(-.10, .588, 1.366), topo(-.9, .578, 1.376), topo(-1.42, .572, 1.322)], "Pintura", .012, 24, 24, False)
    for pontos, r in ((((.655, .62, .915), (.61, .40, 1.05), (.56, .16, 1.255)), .026), (((.728, -.42, .90), (.655, -.44, 1.12), (.55, -.45, 1.325)), .028),
            (((.655, -1.72, .90), (.605, -1.62, 1.09), (.535, -1.43, 1.285)), .05)):
        m.tubo(pontos, r, "Pintura", 8, espelho=True)
    # Portas, frisos, maçanetas, retrovisores, para-choques.
    for y in (.52, -.42, -1.12):
        m.caixa((.803, y, .56), (.006, .008, .58), "PretoFosco", 0, espelho=True)
    m.caixa((.805, -.2, .52), (.018, 2.3, .05), "PretoFosco", .006, espelho=True)
    for y in (-.28, -1.0):
        m.caixa((.808, y, .78), (.02, .13, .025), "PretoFosco", .006, espelho=True)
    m.caixa((.86, .42, .97), (.13, .07, .10), "PretoFosco", .02, espelho=True)
    for y, s in ((1.86, 1), (-1.88, -1)):
        m.casco([(y - .10 * s, [(0, .50), (.76, .50), (.80, .42), (.76, .30), (0, .30)]), (y + .02 * s, [(0, .52), (.70, .52), (.74, .42), (.70, .29), (0, .29)]), (y + .08 * s, [(0, .49), (.60, .49), (.64, .42), (.60, .32), (0, .32)])], "PretoFosco", 30, 10)
    m.caixa((0, 1.90, .60), (.70, .03, .09), "PretoFosco", .008)
    for i in range(4):
        m.caixa((0, 1.917, .57 + i * .02), (.66, .006, .006), "Aluminio", 0)
    m.caixa((.52, 1.845, .625), (.28, .10, .12), "Refletor", .02, (0, 0, -.22), espelho=True)
    m.caixa((.52, 1.853, .625), (.27, .10, .11), "Lente", .02, (0, 0, -.22), espelho=True)
    m.caixa((.70, 1.76, .625), (.06, .10, .11), "PiscaD", .015, (0, 0, -.5), espelho=True)
    m.caixa((.62, -1.86, .70), (.17, .07, .22), "Lanterna", .015, (0, 0, .25), espelho=True)
    m.caixa((0, 1.955, .42), (.40, .01, .13), "Placa", .003); m.caixa((0, -1.93, .60), (.40, .01, .13), "Placa", .003)
    m.tubo([(-.35, -1.90, .27), (-.35, -2.0, .27)], .022, "Aco", 10, False)
    # Limpadores e vidro traseiro.
    for x in (-.3, .25):
        m.tubo([(x, .66, .915), (x + .38, .50, .985)], .007, "PretoFosco", 5, False)
    # Rodas com caixa escura.
    for y in (1.18, -1.22):
        for s in (-1, 1):
            c = (s * .71, y, .285)
            m.torno([(.322, -.11), (.322, .0925), (0, .0925)], c, "PretoFosco", 32, (s, 0, 0))
            m.torno([(.17, -.08), (.27, -.08), (.285, -.05), (.285, .07), (.27, .10), (.19, .105), (.18, .09)], c, "Pneu", 36, (s, 0, 0))
            m.torno([(.185, .10), (.17, .085), (.11, .095), (.05, .11), (0, .112)], c, "Aluminio", 28, (s, 0, 0))
            for i in range(8):
                a = i / 8 * 2 * pi
                m.torno([(.014, .1), (0, .101)], (c[0], c[1] + .13 * cos(a), c[2] + .13 * sen(a)), "PretoFosco", 8, (s, 0, 0))
    m.exportar(DESTINO / "carro.glb")


DESTINO.mkdir(parents=True, exist_ok=True)
for origem, (nome, alvo, lado) in OBJETOS.items():
    converter(origem, nome, alvo, lado)
carro()
