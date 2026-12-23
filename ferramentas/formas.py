"""Peças básicas para modelar por código no Blender.

Eixos: x direita, y frente, z cima, em metros. O glTF converte para -Z = frente.
Cada peça vai para um grupo; cada grupo vira um nó do .glb, com o próprio pivô.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

MATERIAIS = {  # cor, metálico, aspereza
    "Pintura": ((.6, .02, .02), .25, .28), "Pintura2": ((.03, .03, .035), .2, .3),
    "PretoFosco": ((.018, .018, .02), 0, .62), "PretoBrilho": ((.01, .01, .012), .1, .2),
    "Plastico": ((.03, .03, .033), 0, .5), "Aluminio": ((.6, .61, .63), 1, .38),
    "MotorEscuro": ((.06, .062, .068), .75, .48), "Cromado": ((.82, .83, .85), 1, .09),
    "Aco": ((.42, .42, .44), 1, .3), "Disco": ((.5, .5, .52), 1, .24), "Dourado": ((.72, .47, .13), 1, .3),
    "Titanio": ((.42, .37, .33), 1, .28), "Borracha": ((.013, .013, .014), 0, .88), "Pneu": ((.016, .016, .017), 0, .92),
    "Banco": ((.022, .021, .021), 0, .78), "Mola": ((.75, .04, .03), .1, .35), "Quadro": ((.02, .02, .022), .3, .35),
    "Espelho": ((.75, .8, .85), 1, .03), "Refletor": ((.85, .86, .88), 1, .12),
    "Lente": ((.8, .86, .9), 0, .04), "Farol": ((1, .97, .9), 0, .2), "Lanterna": ((.55, .01, .01), 0, .15),
    "PiscaE": ((.95, .35, .02), 0, .2), "PiscaD": ((.95, .35, .02), 0, .2), "Bolha": ((.05, .06, .07), 0, .05),
    "Tela": ((.01, .012, .016), 0, .1), "Placa": ((.78, .78, .76), 0, .5), "Corrente": ((.2, .19, .17), .9, .45),
}
TRANSPARENTES = {"Lente": .22, "Bolha": .45}


def catmull(p, n, fechado=False):
    """Curva suave por todos os pontos. p: (k, ...) -> (n, ...)"""
    p = np.asarray(p, float)
    k = len(p)
    if fechado:
        q = np.concatenate([p[-1:], p, p[:2]])
        t = np.linspace(0, k, n, endpoint=False)
    else:
        q = np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
        t = np.linspace(0, k - 1, n)
    i = np.minimum(t.astype(int), (k if fechado else k - 1) - 1)
    u = (t - i).reshape((-1,) + (1,) * (p.ndim - 1))
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


class Moto:
    def __init__(self):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.grupos, self.pivos, self.pais, self.marcos = {}, {}, {}, {}
        self.no = "Quadro"
        for nome, (cor, metal, asp) in MATERIAIS.items():
            m = bpy.data.materials.new(nome)
            m.use_fake_user = True
            m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (*cor, 1)
            b.inputs["Metallic"].default_value = metal
            b.inputs["Roughness"].default_value = asp
            if nome.startswith("Pintura"):
                b.inputs["Coat Weight"].default_value = 1
            if nome in TRANSPARENTES:
                b.inputs["Alpha"].default_value = TRANSPARENTES[nome]
                m.surface_render_method = "BLENDED"

    def grupo(self, nome, pivo=(0, 0, 0), pai=None):
        self.no = nome
        self.pivos.setdefault(nome, Vector(pivo))
        self.pais.setdefault(nome, pai)

    def marco(self, nome, onde, pai=None):
        self.marcos[nome] = (Vector(onde), pai)

    # --- junta uma malha ao grupo atual
    def malha(self, bm, material, quina=35, espelho=False, uv=None):
        for f in bm.faces:
            f.smooth = True
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for e in bm.edges:
            if len(e.link_faces) != 2 or e.calc_face_angle(0) > math.radians(quina):
                e.smooth = False
        me = bpy.data.meshes.new(material)
        bm.to_mesh(me)
        bm.free()
        lados = [Matrix()] + ([Matrix.Scale(-1, 4, (1, 0, 0))] if espelho else [])
        for m in lados:
            c = me.copy()
            c.transform(m)
            if m.determinant() < 0:
                c.flip_normals()
            c.materials.append(bpy.data.materials[material])
            o = bpy.data.objects.new(material, c)
            bpy.context.scene.collection.objects.link(o)
            self.grupos.setdefault(self.no, []).append(o)

    def _grade(self, pontos, fecha_u=False, tampas=False, uv=False):
        """Malha a partir de uma grade (v, u, 3)."""
        bm = bmesh.new()
        V, U = pontos.shape[:2]
        vs = [[bm.verts.new(p) for p in linha] for linha in pontos]
        camada = bm.loops.layers.uv.new() if uv else None
        for j in range(V - 1):
            for i in range(U if fecha_u else U - 1):
                k = (i + 1) % U
                try:
                    f = bm.faces.new((vs[j][i], vs[j][k], vs[j + 1][k], vs[j + 1][i]))
                except ValueError:
                    continue
                if uv:
                    for l, c in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                        l[camada].uv = (c[0] / (U if fecha_u else U - 1) * uv[0], c[1] / (V - 1) * uv[1])
        if tampas:
            for linha in (vs[0], vs[-1]):
                centro = bm.verts.new(sum((v.co for v in linha), Vector()) / U)
                for i in range(U):
                    bm.faces.new((linha[i], linha[(i + 1) % U], centro))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        return bm

    # --- formas
    def casco(self, secoes, material, n=28, v=26, espelho=False, quina=40, tampas=True):
        """Corpo fechado. secoes: (y, [(x, z) de cima até embaixo, x >= 0]). Pode dar (x, y, z)."""
        cubo = []
        for y, meia in secoes:
            m = [(p[0], y, p[1]) if len(p) == 2 else p for p in meia]
            volta = [(-x, yy, z) for x, yy, z in reversed(m) if x > 1e-6]
            cubo.append(catmull(m + volta, n, True))
        self.malha(self._grade(catmull(cubo, v), True, tampas), material, quina, espelho)

    def pele(self, curvas, material, esp=.004, nu=22, nv=12, espelho=True, quina=40):
        """Superfície suave que passa por curvas 3D com o mesmo número de pontos."""
        g = catmull([catmull(c, nu) for c in curvas], nv)
        bm = self._grade(g)
        if esp:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=esp)
        self.malha(bm, material, quina, espelho)

    def tubo(self, pontos, raio, material, lados=10, suave=True, espelho=False, por=7, raios=None, uv=None):
        p = np.asarray(pontos, float)
        if suave and len(p) > 2:
            n = (len(p) - 1) * por + 1
            r = catmull(np.asarray(raios, float)[:, None], n)[:, 0] if raios else np.full(n, raio)
            p = catmull(p, n)
        else:
            r = np.asarray(raios, float) if raios else np.full(len(p), raio)
        d = np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1)[:, None]
        a = np.cross(d[0], (0, 0, 1) if abs(d[0][2]) < .9 else (1, 0, 0))
        g = []
        for i in range(len(p)):
            a = a - d[i] * np.dot(a, d[i])
            a /= np.linalg.norm(a)
            b = np.cross(d[i], a)
            t = np.arange(lados) / lados * 2 * np.pi
            g.append(p[i] + r[i] * (np.cos(t)[:, None] * a + np.sin(t)[:, None] * b))
        self.malha(self._grade(np.array(g), True, True), material, 50, espelho)

    def torno(self, perfil, centro, material, lados=40, eixo=(1, 0, 0), fechado=False, espelho=False, quina=35, uv=None):
        """Gira o perfil [(raio, posição no eixo)] em torno do eixo."""
        e = Vector(eixo).normalized()
        a = np.array(e.orthogonal().normalized())
        b = np.array(e.cross(Vector(a)))
        e = np.array(e)
        pf = list(perfil) + ([perfil[0]] if fechado else [])
        t = np.arange(lados) / lados * 2 * np.pi
        g = np.array([np.array(centro) + e * x + r * (np.cos(t)[:, None] * a + np.sin(t)[:, None] * b) for r, x in pf])
        self.malha(self._grade(g, True, False, uv), material, quina, espelho)

    def caixa(self, centro, tam, material, chanfro=.006, giro=(0, 0, 0), espelho=False, afina=1, seg=2):
        """Caixa chanfrada. afina: escala do topo em x e y."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            f = afina if v.co.z > 0 else 1
            v.co = Vector((v.co.x * tam[0] * f, v.co.y * tam[1] * f, v.co.z * tam[2]))
        if chanfro:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(chanfro, min(tam) * .45), segments=seg, affect="EDGES", profile=.5)
        g = Matrix.Rotation(giro[2], 4, "Z") @ Matrix.Rotation(giro[1], 4, "Y") @ Matrix.Rotation(giro[0], 4, "X")
        bm.transform(Matrix.Translation(centro) @ g)
        self.malha(bm, material, 40, espelho)

    def chapa(self, contorno, x, esp, material, espelho=False, chanfro=.002, furos=()):
        """Placa vertical recortada no plano (y, z), com furos redondos (y, z, raio)."""
        bm = bmesh.new()
        def anel(pts):
            vs = [bm.verts.new((x, y, z)) for y, z in pts]
            return [bm.edges.new((vs[i], vs[(i + 1) % len(vs)])) for i in range(len(vs))]
        arestas = anel(contorno)
        for y, z, r in furos:
            arestas += anel([(y + r * math.cos(t), z + r * math.sin(t)) for t in np.linspace(0, 2 * np.pi, 14, endpoint=False)])
        bmesh.ops.triangle_fill(bm, edges=arestas, use_beauty=True, use_dissolve=False)
        r = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
        bmesh.ops.translate(bm, verts=[v for v in r["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(esp, 0, 0))
        self.malha(bm, material, 30, espelho)

    def parafuso(self, onde, r=.006, eixo=(1, 0, 0), material="Aco", espelho=False):
        self.torno([(0, .004), (r * .55, .004), (r * .55, .006), (r, .005), (r, -.004)], onde, material, 6, eixo, espelho=espelho)

    # --- grava
    def exportar(self, caminho):
        nos = {}
        for nome, objs in self.grupos.items():
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1:
                bpy.ops.object.join()
            o = bpy.context.view_layer.objects.active
            o.name = o.data.name = nome
            o.data.transform(Matrix.Translation(-self.pivos[nome]))
            nos[nome] = o
        for nome, (onde, pai) in self.marcos.items():
            o = bpy.data.objects.new(nome, None)
            bpy.context.scene.collection.objects.link(o)
            nos[nome], self.pivos[nome], self.pais[nome] = o, onde, pai
        for nome, o in nos.items():
            pai = self.pais[nome]
            o.location = self.pivos[nome] - (self.pivos[pai] if pai else Vector())
            if pai:
                o.parent = nos[pai]
        tri = sum(len(p.vertices) - 2 for o in nos.values() if o.type == "MESH" for p in o.data.polygons)
        bpy.ops.export_scene.gltf(filepath=str(caminho), export_format="GLB", export_yup=True, export_apply=False)
        print(f"MODELO {caminho.name}: {tri} triângulos, {caminho.stat().st_size // 1024} kB")
