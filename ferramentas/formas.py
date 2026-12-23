"""Peças básicas para modelar por código no Blender.

Eixos: x direita, y frente, z cima, em metros. O glTF converte para -Z = frente.
Cada peça vai para um grupo; cada grupo vira um nó do .glb, com o próprio pivô.
"""
import math
import os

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
    "Faixa": ((.8, .8, .82), .1, .3), "Ouro": ((.55, .38, .1), .9, .35), "Fundido": ((.36, .365, .375), .85, .5),
}
# Relevo fino, por material: nome da textura e tamanho dela (m).
GRAOS = {"Plastico": ("grao", .06), "PretoFosco": ("grao", .09), "Banco": ("couro", .07), "MotorEscuro": ("fundido", .08), "Fundido": ("fundido", .08), "Borracha": ("grao", .05)}
# Peças que o jogo só mostra se o jogador as puser na oficina.
DA_OFICINA = ("PonteiraEsportiva", "Cano", "Turbo")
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


def pesos(nos, ts, vincos=()):
    """Matriz que leva os pontos de controle à curva nos parâmetros ts. Nos vincos a curva quebra."""
    nos, ts, k = np.asarray(nos, float), np.asarray(ts, float), len(nos)
    I = np.eye(k)
    inclina = lambda j: (I[j + 1] - I[j]) / (nos[j + 1] - nos[j])
    solto = lambda j: j in (0, k - 1) or j in vincos
    def derivada(j, seg):
        if not solto(j):
            d0, d1 = nos[j] - nos[j - 1], nos[j + 1] - nos[j]
            return (inclina(j - 1) * d1 + inclina(j) * d0) / (d0 + d1)
        outro = seg if j == seg + 1 else seg + 1
        return inclina(seg) if solto(outro) else 1.5 * inclina(seg) - .5 * derivada(outro, seg)
    W = np.zeros((len(ts), k))
    for n, t in enumerate(ts):
        i = min(max(int(np.searchsorted(nos, t, "right")) - 1, 0), k - 2)
        d = nos[i + 1] - nos[i]
        u = (t - nos[i]) / d
        W[n] = I[i] * (1 + 2 * u) * (1 - u) ** 2 + I[i + 1] * u * u * (3 - 2 * u) \
            + derivada(i, i) * d * u * (1 - u) ** 2 - derivada(i + 1, i) * d * u * u * (1 - u)
    return W


class Pele:
    """Superfície por uma grade de pontos, com vincos. (u, v) contam pontos de controle."""
    def __init__(self, curvas, vu=(), vv=()):
        self.P, self.vu, self.vv = np.asarray(curvas, float), set(vu), set(vv)
        nos = lambda d: np.concatenate([[0], np.cumsum(np.maximum(d, 1e-4))])
        self.nu = nos(np.linalg.norm(np.diff(self.P, axis=1), axis=2).mean(0))
        self.nv = nos(np.linalg.norm(np.diff(self.P, axis=0), axis=2).mean(1))
        self.fora = 1
        self.fora = np.sign(self._sentido()) or 1

    def _w(self, u, v):
        u, v = np.asarray(u, float), np.asarray(v, float)
        return pesos(self.nu, np.interp(u, range(len(self.nu)), self.nu), self.vu), pesos(self.nv, np.interp(v, range(len(self.nv)), self.nv), self.vv)

    def grade(self, u, v):
        wu, wv = self._w(u, v)
        return np.einsum("va,ub,abk->vuk", wv, wu, self.P)

    def pontos(self, uv):
        """Pontos soltos e suas normais para fora. uv: (n, 2)"""
        uv = np.asarray(uv, float)
        def em(d):
            wu, wv = self._w(uv[:, 0] + d[0], uv[:, 1] + d[1])
            return np.einsum("na,nb,abk->nk", wv, wu, self.P)
        n = np.cross(em((.02, 0)) - em((-.02, 0)), em((0, .02)) - em((0, -.02)))
        return em((0, 0)), self.fora * n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]

    def _sentido(self):
        U, V = len(self.nu) - 1, len(self.nv) - 1
        p, n = self.pontos([(U * a, V * b) for a in (.2, .5, .8) for b in (.2, .5, .8)])
        # Para fora: longe do miolo da moto, que fica embaixo e no centro da peça.
        return float((n * (p - [0, p[:, 1].mean(), p[:, 2].mean() - .12])).sum())

    def passos(self, passo):
        f = lambda nos: np.concatenate([[i + j / q for j in range(q)] for i, q in enumerate(np.clip(np.ceil(np.diff(nos) / passo), 1, 12).astype(int))] + [[len(nos) - 1]])
        return f(self.nu), f(self.nv)


def _relevos():
    """Alturas repetíveis (0 a 1) das texturas de relevo."""
    r = np.random.default_rng(7)
    def ruido(n, corte, faixa=0.0):
        f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n))
        g = np.fft.ifft2(np.fft.fft2(r.standard_normal((n, n))) * np.exp(-(f / corte) ** 2) * (f >= faixa)).real
        return (g - g.min()) / (g.max() - g.min())
    couro = np.abs(ruido(256, 26, 6) - .5) * 2
    return {"grao": ruido(256, 60, 14), "couro": np.minimum(couro * 3.2, 1), "fundido": ruido(256, 60, 16)}


def _normal(h, forca):
    dx, dy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
    n = np.stack([-dx, -dy, np.ones_like(h)], 2)
    return n / np.linalg.norm(n, axis=2)[..., None] * .5 + .5


def _imagem(nome, rgb, cor=False):
    a, l = rgb.shape[:2]
    i = bpy.data.images.new(nome, l, a, alpha=False)
    i.colorspace_settings.name = "sRGB" if cor else "Non-Color"
    i.pixels.foreach_set(np.concatenate([rgb, np.ones((a, l, 1))], 2).astype(np.float32).ravel())
    i.pack()
    return i


def _ligar(material, imagem, entrada):
    t = material.node_tree
    no = t.nodes.new("ShaderNodeTexImage")
    no.image = imagem
    b = t.nodes["Principled BSDF"]
    if entrada == "Normal":
        n = t.nodes.new("ShaderNodeNormalMap")
        t.links.new(no.outputs["Color"], n.inputs["Color"])
        t.links.new(n.outputs["Normal"], b.inputs["Normal"])
    else:
        t.links.new(no.outputs["Color"], b.inputs[entrada])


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
        relevos = _relevos()
        imagens = {k: _imagem(k, _normal(h, {"grao": .5, "couro": .8, "fundido": .55}[k])) for k, h in relevos.items()}
        for nome, (grao, _) in GRAOS.items():
            _ligar(bpy.data.materials[nome], imagens[grao], "Normal")
        ## Pontos quentes do escape: (ponto, alcance em m).
        self.quente = []

    def sulcos(self, altura):
        """Desenho do pneu: altura (0 sulco, 1 borracha), v de um flanco ao outro, u ao longo da banda."""
        m = bpy.data.materials["Pneu"]
        _ligar(m, _imagem("pneu", _normal(altura, 3.0)), "Normal")
        tom = (.10 + .055 * altura)[..., None].repeat(3, 2)
        _ligar(m, _imagem("pneu_cor", tom, True), "Base Color")

    def grupo(self, nome, pivo=(0, 0, 0), pai=None):
        self.no = nome
        self.pivos.setdefault(nome, Vector(pivo))
        self.pais.setdefault(nome, pai)

    def marco(self, nome, onde, pai=None):
        self.marcos[nome] = (Vector(onde), pai)

    # --- junta uma malha ao grupo atual
    def malha(self, bm, material, quina=35, espelho=False):
        # Quem não tem UV ganha uma projetada, na medida do relevo do material.
        uv = bm.loops.layers.uv.active
        if uv is None:
            uv, tam = bm.loops.layers.uv.new("UVMap"), GRAOS.get(material, (0, 1))[1]
            bm.normal_update()
            for f in bm.faces:
                e = max(range(3), key=lambda k: abs(f.normal[k]))
                for l in f.loops:
                    l[uv].uv = (l.vert.co[(e + 1) % 3] / tam, l.vert.co[(e + 2) % 3] / tam)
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
        camada = bm.loops.layers.uv.new("UVMap") if uv else None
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

    def painel(self, curvas, material, esp=.004, vu=(), vv=(), passo=.02, espelho=True, sim=False, quina=24):
        """Chapa com vincos e borda arredondada. sim: as curvas vão do centro para a direita e ganham o outro lado."""
        c = np.asarray(curvas, float)
        if sim:
            n = c.shape[1] - 1
            c = np.concatenate([c[:, :0:-1] * [-1, 1, 1], c], 1)
            vu, espelho = [n + i for i in vu] + [n - i for i in vu], False
        p = Pele(c, vu, vv)
        u, v = p.passos(passo)
        G = p.grade(u, v)
        V, U = G.shape[:2]
        _, N = p.pontos([(a, b) for b in v for a in u])
        N = N.reshape(V, U, 3)
        # Normais de polos e bordas degeneradas: usa a média.
        N[np.linalg.norm(N, axis=2) < .5] = N.mean((0, 1))
        borda = [(0, i) for i in range(U)] + [(j, U - 1) for j in range(1, V)] + [(V - 1, i) for i in range(U - 2, -1, -1)] + [(j, 0) for j in range(V - 2, 0, -1)]
        bm = bmesh.new()
        frente = [[bm.verts.new(q) for q in l] for l in G]
        tras = [[bm.verts.new(q) for q in l] for l in G - N * esp]
        for j in range(V - 1):
            for i in range(U - 1):
                bm.faces.new((frente[j][i], frente[j][i + 1], frente[j + 1][i + 1], frente[j + 1][i]))
                bm.faces.new((tras[j][i], tras[j + 1][i], tras[j + 1][i + 1], tras[j][i + 1]))
        labio = []
        for j, i in borda:
            dentro = G[min(max(j, 1), V - 2), min(max(i, 1), U - 2)]
            d = G[j, i] - dentro
            d /= max(np.linalg.norm(d), 1e-9)
            labio.append(bm.verts.new(G[j, i] + d * esp * .45 - N[j, i] * esp * .5))
        for k in range(len(borda)):
            (a, b), l0, l1 = (borda[k], borda[(k + 1) % len(borda)]), labio[k], labio[(k + 1) % len(borda)]
            bm.faces.new((frente[a[0]][a[1]], frente[b[0]][b[1]], l1, l0))
            bm.faces.new((l0, l1, tras[b[0]][b[1]], tras[a[0]][a[1]]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
        self.malha(bm, material, quina, espelho)
        return p

    def corpo(self, secoes, material, vu=(), vv=(), passo=.02, quina=24):
        """Volume fechado e simétrico. secoes: (y, [(x, z)...]) da linha do topo à de baixo. Na Pele devolvida, o ponto i da direita é u = n - i."""
        meias = np.array([[(p[0], y, p[1]) if len(p) == 2 else p for p in h] for y, h in secoes], float)
        n = meias.shape[1] - 1
        c = np.concatenate([meias[:, ::-1], meias[:, 1:] * [-1, 1, 1]], 1)
        p = Pele(c, [n - i for i in vu] + [n + i for i in vu], vv)
        u, v = p.passos(passo)
        G = p.grade(u, v)
        self.malha(self._grade(G[:, :-1], True, True), material, quina)
        return p

    def faixa(self, pele, a, b, material, alto=.0009, passo=.02, espelho=True):
        """Adesivo entre duas linhas da pele. a, b: listas de (u, v)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        n = max(3, int(np.linalg.norm(np.diff(pele.pontos(a)[0], axis=0), axis=1).sum() / passo) + 1)
        w = max(2, int(np.linalg.norm(pele.pontos(a)[0] - pele.pontos(b)[0], axis=1).max() / passo) + 2)
        a, b = catmull(a, n), catmull(b, n)
        G = []
        for k in np.linspace(0, 1, w):
            p, q = pele.pontos(a * (1 - k) + b * k)
            G.append(p + q * alto)
        self.malha(self._grade(np.array(G)), material, 60, espelho)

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
        self._sombrear([o for o in nos.values() if o.type == "MESH"])
        tri = sum(len(p.vertices) - 2 for o in nos.values() if o.type == "MESH" for p in o.data.polygons)
        bpy.ops.export_scene.gltf(filepath=str(caminho), export_format="GLB", export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
        print(f"MODELO {caminho.name}: {tri} triângulos, {caminho.stat().st_size // 1024} kB")

    def _sombrear(self, objs):
        """Grava na cor dos vértices a sombra dos cantos, o metal queimado do escape e um pouco de poeira embaixo."""
        cena = bpy.context.scene
        for o in objs:
            o.data.color_attributes.active_color = o.data.color_attributes.new("Cor", "FLOAT_COLOR", "POINT")
            o.data.attributes.active_color = o.data.color_attributes["Cor"]
        if "RAPIDO" not in os.environ:
            cena.render.engine = "CYCLES"
            cena.cycles.device, cena.cycles.samples = "CPU", 48
            cena.world = cena.world or bpy.data.worlds.new("Mundo")
            cena.world.light_settings.distance = .22
            cena.render.bake.target = "VERTEX_COLORS"
            bpy.context.view_layer.update()
            bpy.ops.object.select_all(action="DESELECT")
            # As da oficina ficam no lugar de outras: fariam sombra onde não estão.
            for o in objs:
                o.hide_render = o.name in DA_OFICINA
                o.select_set(not o.hide_render)
            bpy.context.view_layer.objects.active = next(o for o in objs if not o.hide_render)
            bpy.ops.object.bake(type="AO")
        for o in objs:
            me, n = o.data, len(o.data.vertices)
            cor, co = np.ones(n * 4, np.float32), np.empty(n * 3, np.float32)
            if "RAPIDO" not in os.environ and o.name not in DA_OFICINA:
                me.color_attributes["Cor"].data.foreach_get("color", cor)
            me.vertices.foreach_get("co", co)
            cor, co = cor.reshape(-1, 4), co.reshape(-1, 3) + np.array(o.matrix_world.translation)
            luz = .22 + .78 * np.clip(cor[:, :1], 0, 1)
            tinta = np.ones((n, 3), np.float32)
            nomes = [m.name for m in me.materials]
            de = np.zeros(n, int)
            for p in me.polygons:
                de[list(p.vertices)] = p.material_index
            nome = np.array(nomes)[de]
            if self.quente:
                t = nome == "Titanio"
                frio = np.min([np.linalg.norm(co - np.array(c), axis=1) / r for c, r in self.quente], 0)
                for k in range(3):
                    tinta[t, k] = np.interp(frio[t], [0, .25, .5, .75, 1], [(.95, .75, .85, 1.35, 1), (.62, .62, 1.0, 1.15, 1), (.40, .95, 1.55, .72, 1)][k])
            opaco = np.isin(nome, ["MotorEscuro", "Fundido", "PretoFosco", "Plastico", "Pneu", "Aluminio", "Quadro"])
            po = (np.clip(1 - co[:, 2] / .5, 0, 1) * .3 * opaco)[:, None]
            tinta = tinta * (1 - po) + np.array([1.35, 1.12, .85]) * po
            cor[:, :3], cor[:, 3] = luz * tinta, 1
            me.color_attributes["Cor"].data.foreach_set("color", cor.ravel())
            me.update()
