"""Peças de moto montadas com formas.py: rodas, garfo, motor, escape, painel."""
import math
import re
from pathlib import Path

import bmesh
import numpy as np

from formas import catmull

RAIZ = Path(__file__).resolve().parent.parent
sen, cos, pi = math.sin, math.cos, math.pi


class Ficha:
    def __init__(self, nome):
        texto = (RAIZ / "motos" / f"{nome}.tres").read_text()
        g = lambda k: float(re.search(rf"^{k} = ([-\d.]+)", texto, re.M)[1])
        self.meio, self.cas, self.garfo = g("entre_eixos") / 2, g("caster"), g("comprimento_garfo")
        self.rf, self.rr, self.banco = g("raio_dianteiro"), g("raio_traseiro"), g("altura_banco")

    def eixo(self, s, x=0, avanco=0):
        """Ponto do garfo a s metros do cubo dianteiro. avanco: para a frente, perpendicular."""
        return (x, self.meio - sen(self.cas) * s + cos(self.cas) * avanco, self.rf + cos(self.cas) * s + sen(self.cas) * avanco)


# ---------------------------------------------------------------- rodas
def roda(m, nome, centro, raio, larg, estilo, disco=None, lados=(1,), coroa=None, tambor=False, cravos=False, aro="PretoBrilho", altura=None, pai=None):
    m.grupo(nome, centro, pai)
    h = altura or larg * .72
    ra, w = raio - h, larg / 2
    # Pneu: banda redonda, ombro e flanco.
    perfil = [(ra - .004, -w * .62), (ra + h * .12, -w * .8), (ra + h * .45, -w * .98), (ra + h * .7, -w), (ra + h * .86, -w * .86),
        (ra + h * .96, -w * .5), (raio, 0), (ra + h * .96, w * .5), (ra + h * .86, w * .86), (ra + h * .7, w), (ra + h * .45, w * .98),
        (ra + h * .12, w * .8), (ra - .004, w * .62)]
    m.torno(perfil, centro, "Pneu", 72, quina=60, uv=(24, 1))
    if cravos:
        for i in range(46):
            for x, a0, l in ((0, 0, .34), (-.55, .5, .3), (.55, .5, .3)):
                a = (i + a0) / 46 * 2 * pi
                r = raio - (.004 if x == 0 else h * .055)
                m.caixa((centro[0] + x * w, centro[1] + r * cos(a), centro[2] + r * sen(a)), (w * l * 1.6, .022, .014), "Pneu", .002, (a - pi / 2, x * -.45, 0), seg=1)
    m.torno([(ra + .006, -w * .66), (ra - .004, -w * .6), (ra - .012, -w * .35), (ra - .02, 0), (ra - .012, w * .35), (ra - .004, w * .6), (ra + .006, w * .66)],
        centro, aro, 64, quina=50)
    m.torno([(ra + .008, -w * .69), (ra + .004, -w * .7), (ra - .006, -w * .6)], centro, aro, 64, espelho=False)
    m.torno([(ra + .008, w * .69), (ra + .004, w * .7), (ra - .006, w * .6)], centro, aro, 64)
    rc = .03
    m.torno([(0, -w - .015), (.014, -w - .015), (.016, -w * .9), (rc, -w * .8), (rc * .8, -w * .4), (rc * .8, w * .4), (rc, w * .8), (.016, w * .9), (.014, w + .015), (0, w + .015)], centro, "Aluminio" if estilo == "raios" else aro, 24)
    P = lambda r, a, x: (centro[0] + x, centro[1] + r * cos(a), centro[2] + r * sen(a))
    if estilo == "raios":
        cubo_r = .062 if tambor else .042
        for s in (-1, 1):
            m.torno([(rc * .7, s * w * .5), (cubo_r, s * w * .55), (cubo_r, s * w * .68), (rc * .7, s * w * .75)], centro, "Aluminio", 28)
            for i in range(18):
                a = (i + (0 if s < 0 else .5)) / 18 * 2 * pi
                m.tubo([P(cubo_r - .006, a, s * w * .62), P(ra - .01, a + (.38 if i % 2 else -.38), s * w * .12)], .0019, "Cromado", 5, False)
    else:
        n, duplo, ponta = {"liga5": (5, False, .5), "liga6": (6, False, .45), "liga5y": (5, True, .3), "liga3": (3, True, .55)}[estilo]
        for i in range(n):
            a = i / n * 2 * pi + .3
            partes = [(a - .06, a - ponta * .55), (a + .06, a + ponta * .55)] if duplo else [(a, a)]
            for a0, a1 in partes:
                g = []
                for f, lt, lx in ((0, .02, w * .62), (.35, .014, w * .42), (.75, .011, w * .34), (1, .017, w * .5)):
                    r, ang = .026 + (ra - .038) * f, a0 + (a1 - a0) * f ** .8
                    t = np.array([0, -sen(ang), cos(ang)])
                    c = np.array(P(r, ang, 0))
                    ex = np.array([1, 0, 0])
                    g.append([c + ex * lx * u + t * lt * v for u, v in ((1, .3), (.75, 1), (-.75, 1), (-1, .3), (-1, -.3), (-.75, -1), (.75, -1), (1, -.3))])
                m.malha(m._grade(catmull(g, 9), True), aro, 38)
    if disco:
        for s in lados:
            xd = s * (w + .012)
            n = 20
            m.torno([(disco * .66, xd - .0025), (disco, xd - .0025), (disco, xd + .0025), (disco * .66, xd + .0025)], centro, "Disco", 56, fechado=True, quina=30)
            for i in range(30):  # furos
                for k in range(2):
                    a, r = (i + k * .5) / 30 * 2 * pi, disco * (.76 + .13 * k)
                    m.torno([(0, .0029), (.0045, .0029)], P(r, a, xd), "PretoFosco", 7)
                    m.torno([(.0045, -.0029), (0, -.0029)], P(r, a, xd), "PretoFosco", 7)
            for i in range(6):
                a = i / 6 * 2 * pi
                m.tubo([P(.03, a, s * w * .85), P(disco * .7, a + .25, xd)], .007, "PretoBrilho", 6, False)
                m.torno([(.007, -.005), (.007, .005), (0, .005)], P(disco * .68, a + .25, xd), "Aluminio", 10)
    if tambor:
        m.torno([(0, -w * .9), (.06, -w * .9), (.075, -w * .6), (.075, w * .5), (.05, w * .7), (0, w * .7)], centro, "Aluminio", 36)
    if coroa:
        rco, xco = coroa
        m.torno([(rco * .62, xco - .003), (rco * .93, xco - .003), (rco * .93, xco + .003), (rco * .62, xco + .003)], centro, "Aco", 48, fechado=True)
        dentes = int(2 * pi * rco / .0127)
        for i in range(dentes):
            a = i / dentes * 2 * pi
            m.caixa(P(rco * .955, a, xco), (.005, .006, rco * .08), "Aco", 0, (a - pi / 2, 0, 0))
        for i in range(5):
            m.tubo([P(.025, i / 5 * 2 * pi, w * .5 * np.sign(xco)), P(rco * .68, i / 5 * 2 * pi, xco)], .008, "Aluminio", 6, False)


def pinca(m, centro, disco, x, ang, material="PretoFosco"):
    """Pinça de freio sobre o disco, no ângulo dado."""
    c = (centro[0] + x, centro[1] + disco * .86 * cos(ang), centro[2] + disco * .86 * sen(ang))
    m.caixa(c, (.052, .1, .05), material, .012, (ang + pi / 2, 0, 0))
    for s in (-1, 1):
        for k in (-1, 1):
            m.torno([(.014, 0), (.014, .004), (0, .005)], (c[0] + s * .026, c[1] - sen(ang) * k * .024, c[2] + cos(ang) * k * .024), "Aco", 14, (s, 0, 0))


# ---------------------------------------------------------------- frente
def frente(m, f, larg, tubo=.0165, invertido=False, cor_tubo="Cromado", bengala="Aluminio", sobra=.03, bota=.42):
    """Garfo, mesas e coluna. Devolve o afastamento dos tubos."""
    x = larg
    m.grupo("Direcao")
    for s, esp in ((f.garfo, .03), (f.garfo - .17, .036)):
        c = f.eixo(s, 0, -.012)
        m.caixa(c, (x * 2 + .07, .075, esp), "PretoBrilho" if invertido else "Aluminio", .012, (f.cas, 0, 0))
        for l in (-1, 1):
            m.torno([(tubo + .012, -esp / 2 - .001), (tubo + .012, esp / 2 + .001), (tubo * .6, esp / 2 + .003)], f.eixo(s, l * x), "PretoBrilho" if invertido else "Aluminio", 20, (0, -sen(f.cas), cos(f.cas)))
    m.torno([(0, .012), (.013, .012), (.015, 0)], f.eixo(f.garfo + .015, 0, -.02), "Aco", 6, (0, -sen(f.cas), cos(f.cas)))
    m.tubo([f.eixo(f.garfo - .17, 0, -.03), f.eixo(f.garfo, 0, -.03)], .026, "Quadro", 16, False)
    if invertido:
        m.tubo([f.eixo(.26, x), f.eixo(f.garfo + sobra, x)], tubo + .008, cor_tubo, 20, False, True)
    else:
        m.tubo([f.eixo(.2, x), f.eixo(f.garfo + sobra, x)], tubo, cor_tubo, 18, False, True)
    m.torno([(tubo * .9, .004), (0, .005)], f.eixo(f.garfo + sobra, x), "Aco", 16, (0, -sen(f.cas), cos(f.cas)), espelho=True)
    m.grupo("Garfo", pai="Direcao")
    d = (0, -sen(f.cas), cos(f.cas))
    if invertido:
        m.tubo([f.eixo(.05, x), f.eixo(.3, x)], tubo, "Cromado", 18, False, True)
        m.tubo([f.eixo(-.02, x), f.eixo(.085, x)], tubo + .008, bengala, 16, False, True)
    else:
        m.torno([(0, -.035), (tubo + .004, -.03), (tubo + .009, .03), (tubo + .0075, bota - .05), (tubo + .012, bota - .045), (tubo + .012, bota), (tubo, bota + .004)], (x, f.meio, f.rf), bengala, 22, d, espelho=True)
        m.torno([(tubo + .006, bota), (tubo + .011, bota + .004), (tubo + .003, bota + .018)], (x, f.meio, f.rf), "Borracha", 20, d, espelho=True)
    m.tubo([(-x - .02, f.meio, f.rf), (x + .02, f.meio, f.rf)], .009, "Aco", 10, False)
    return x


def guidao(m, f, punho, subida, recuo_mesa=.0, semi=False):
    """Barra, manoplas, manetes, espelhos. punho: ponto da mão direita."""
    m.grupo("Direcao")
    px, py, pz = punho
    d = np.array([.13, -.028, -.012])
    ini = np.array(punho) - d * .5
    if semi:
        for s in (1,):
            m.tubo([f.eixo(f.garfo - .03, .11), (ini - d * .15), np.array(punho) + d * .5], .011, "PretoFosco", 12, True, True)
            m.torno([(.02, -.018), (.031, -.018), (.031, .018), (.02, .018)], f.eixo(f.garfo - .03, .105), "PretoFosco", 20, (0, -sen(f.cas), cos(f.cas)), espelho=True)
    else:
        base = np.array(f.eixo(f.garfo + .045, 0, recuo_mesa))
        meio = [base + [.05, 0, 0], base + [.10, -.004, .02], ini - d * .55 + [0, 0, .004], ini, np.array(punho) + d * .52]
        m.tubo([p * [-1, 1, 1] for p in reversed(meio)] + meio, .011, "Quadro", 12)
        for s in (-.045, .045):
            m.caixa(base + [s, 0, -.012], (.03, .04, .05), "Aluminio", .006, (f.cas, 0, 0))
    a, b = np.array(punho) - d * .46, np.array(punho) + d * .46
    m.tubo([a, b], .0165, "Borracha", 14, False, True)
    for k in range(9):
        q = a + (b - a) * (k + .5) / 9
        m.torno([(.0165, -.003), (.018, 0), (.0165, .003)], q, "Borracha", 14, d, espelho=True)
    m.torno([(.02, -.004), (.02, .004), (.0165, .005)], a, "Borracha", 16, d, espelho=True)
    m.torno([(.0165, -.004), (.015, .018), (0, .02)], b, "Aluminio", 14, d, espelho=True)
    # Blocos de botões e suporte das manetes.
    c = a - d * .22
    m.caixa(c, (.036, .042, .045), "Plastico", .009, (0, .1, .2), True)
    m.caixa(c + [.01, .012, .024], (.014, .01, .008), "Mola", .002, espelho=False)
    m.caixa(c * [-1, 1, 1] + [0, -.022, .004], (.014, .008, .014), "Aluminio", .003)
    s0 = a - d * .5
    m.caixa(s0 + [0, .022, 0], (.03, .045, .024), "Aluminio", .007, (0, 0, .2), True)
    cil = s0 + [-.008, .035, .03]
    m.caixa(cil, (.052, .036, .034), "PretoFosco", .008, (.1, 0, .2))
    m.caixa(cil + [0, 0, .019], (.054, .038, .006), "Plastico", .003, (.1, 0, .2))
    for lado, nome in ((1, "ManeteFreio"), (-1, "ManeteEmbreagem")):
        e = np.array([lado, 1, 1])
        pivo = (s0 + [.004, .048, -.002]) * e
        m.grupo(nome, pivo, "Direcao")
        q = [s0 + [.004, .048, -.002], s0 + [.03, .062, -.004], np.array(punho) + [0, .064, -.008], np.array(punho) + [.05, .046, -.012], np.array(punho) + [.068, .044, -.012]]
        m.tubo([v * e for v in q], .006, "Aluminio", 8, raios=[.008, .0075, .0055, .005, .0065])
    m.grupo("Direcao")
    m.marco("PunhoD", punho, "Direcao")
    m.marco("PunhoE", (-px, py, pz), "Direcao")
    # Cabos.
    alvo = np.array(f.eixo(f.garfo - .16, .03, .03))
    m.tubo([s0 + [0, .05, 0], s0 + [-.05, .1, .02], alvo + [.06, .06, .1], alvo], .0035, "Borracha", 6)
    m.tubo([(s0 + [0, .05, 0]) * [-1, 1, 1], (s0 + [-.05, .1, .02]) * [-1, 1, 1], alvo + [-.1, .07, .08], alvo + [-.06, -.02, -.03]], .0035, "Borracha", 6)


def espelhos(m, base, topo, formato=(.062, .04)):
    base, topo = np.array(base), np.array(topo)
    m.tubo([base, base + [.02, -.005, (topo - base)[2] * .5], topo], .0055, "PretoFosco", 8, espelho=True)
    a, b = formato
    t = np.linspace(0, 2 * pi, 24, endpoint=False)
    forma = lambda k, y: [topo + [.035 + a * k * np.sign(cos(u)) * abs(cos(u)) ** .7, y, .02 + b * k * np.sign(sen(u)) * abs(sen(u)) ** .7] for u in t]
    m.malha(m._grade(np.array([forma(.3, .034), forma(.8, .024), forma(1, 0), forma(1, -.008), forma(.95, -.009)]), True, True), "PretoFosco", 40, True)
    m.malha(m._grade(np.array([forma(.94, -.0095), forma(.02, -.0098)]), True), "Espelho", 40, True)


def pisca(m, onde, lado, comp=.055, pai=None):
    x, y, z = onde
    m.tubo([(x * lado, y, z), ((x + comp) * lado, y, z)], .007, "Borracha", 8, False)
    c = ((x + comp + .03) * lado, y, z)
    m.torno([(0, -.03), (.014, -.026), (.021, -.008), (.021, .002)], c, "PretoFosco", 18, (0, 1, 0))
    m.torno([(.021, .002), (.02, .014), (.012, .022), (0, .024)], c, "PiscaD" if lado > 0 else "PiscaE", 18, (0, 1, 0))
    m.torno([(.021, -.002), (.02, -.014), (.012, -.022), (0, -.024)], (c[0], c[1] - .004, c[2]), "PiscaD" if lado > 0 else "PiscaE", 18, (0, 1, 0))


def placa(m, y, z, giro=.25):
    m.caixa((0, y, z), (.19, .004, .15), "Placa", .003, (-giro, 0, 0))
    m.caixa((0, y + .004, z), (.2, .004, .16), "PretoFosco", .003, (-giro, 0, 0))
    m.marco("Placa", (0, y - .0035, z))


def pedais(m, pe, x, garupa=None, cambio=True, r=.012):
    """Pedaleiras do piloto e pedais. pe: (y, z)."""
    y, z = pe
    m.grupo("Quadro")
    m.tubo([(x, y, z), (x + .1, y, z)], r, "Borracha", 10, False, True)
    for k in range(6):
        m.torno([(r, -.004), (r + .003, 0), (r, .004)], (x + .02 + k * .014, y, z), "Borracha", 10, espelho=True)
    m.caixa((x - .012, y + .005, z), (.03, .04, .035), "Aluminio", .006, espelho=True)
    if garupa:
        gx, gy, gz = garupa
        m.tubo([(gx, gy, gz), (gx + .09, gy, gz)], .011, "Borracha", 10, False, True)
    m.marco("PedaleiraD", (x + .055, y, z))
    m.marco("PedaleiraE", (-x - .055, y, z))
    p = (-x + .02, y - .015, z - .02)
    m.grupo("PedalCambio", p)
    m.tubo([p, (-x - .01, y + .06, z - .012), (-x - .012, y + .145, z + .006)], .006, "Aluminio", 8)
    m.tubo([(-x - .012, y + .145, z + .006), (-x - .062, y + .145, z + .006)], .0085, "Borracha", 10, False)
    p = (x - .02, y - .015, z - .02)
    m.grupo("PedalFreio", p)
    m.tubo([p, (x + .004, y + .06, z - .02), (x + .012, y + .15, z - .004)], .0065, "Aluminio", 8)
    m.caixa((x + .03, y + .155, z - .002), (.05, .03, .009), "Aco", .003)
    m.grupo("Quadro")


def corrente(m, pinhao, rp, centro, rc, x):
    """Fita dupla em volta de pinhão e coroa; a textura corre no jogo."""
    p, c = np.array(pinhao), np.array(centro)
    m.grupo("Corrente", (0, *pinhao), None)
    d = c - p
    L = np.linalg.norm(d)
    a = math.atan2(d[1], d[0])
    b = math.acos((rp - rc) / L)
    pts = [p + rp * np.array([cos(a + t), sen(a + t)]) for t in np.linspace(b, 2 * pi - b, 14)]
    pts += [c + rc * np.array([cos(a + t), sen(a + t)]) for t in np.linspace(-b, b, 26)]
    pts = np.array(pts + pts[:1])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    voltas = round(s[-1] / .0254)
    cen = np.array([np.interp(s, s, pts[:, 0]), np.interp(s, s, pts[:, 1])]).T
    nor = np.gradient(cen, axis=0)
    nor = np.stack([-nor[:, 1], nor[:, 0]], 1)
    nor /= np.linalg.norm(nor, axis=1)[:, None]
    for lado in (-1, 1, 0, 2):
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new()
        for i in range(len(s) - 1):
            v = []
            for k, w in ((i, -1), (i + 1, -1), (i + 1, 1), (i, 1)):
                if lado in (-1, 1):
                    q = cen[k] + nor[k] * w * .0065
                    v.append((bm.verts.new((x + lado * .0075, *q)), (s[k] / s[-1] * voltas, .5 + w * .5)))
                else:
                    q = cen[k] + nor[k] * (.0055 if lado == 0 else -.0055)
                    v.append((bm.verts.new((x + w * .0075, *q)), (s[k] / s[-1] * voltas, .5 + w * .5)))
            f = bm.faces.new([t[0] for t in v])
            for l, t in zip(f.loops, v):
                l[uv].uv = t[1]
        m.malha(bm, "Corrente")


def amortecedor(m, nome, topo, base, r=.022, material="Mola"):
    """Mola com pivô no topo, apontando para a base. O jogo estica e gira."""
    t, b = np.array(topo), np.array(base)
    m.grupo(nome, topo)
    m.marco(nome + "Base", base, "Balanca")
    d = b - t
    m.tubo([t, b], r * .32, "Cromado", 10, False)
    m.tubo([t, t + d * .4], r * .62, "PretoFosco", 12, False)
    L = np.linalg.norm(d)
    d /= L
    a = np.cross(d, [1, 0, 0]); a /= np.linalg.norm(a)
    c = np.cross(d, a)
    voltas = 8
    u = np.linspace(0, 1, voltas * 10)
    m.tubo([t + d * L * (.13 + .74 * k) + r * (cos(k * voltas * 2 * pi) * a + sen(k * voltas * 2 * pi) * c) for k in u], r * .2, material, 6, False)
    for k in (.11, .89):
        m.torno([(0, -.004), (r * 1.2, -.004), (r * 1.2, .004), (0, .004)], t + d * L * k, "Aluminio", 18, d)
    for p in (t, b):
        m.torno([(.006, -.014), (.015, -.014), (.015, .014), (.006, .014)], p, "PretoFosco", 14)


# ---------------------------------------------------------------- motores
def motor_mono(m, y, z, inclina, escala=1, liquido=False, cor="MotorEscuro"):
    """Monocilíndrico. (y, z): eixo do virabrequim. Devolve a saída do escape e a admissão."""
    e = escala
    m.grupo("Quadro")
    # Carcaça: três volumes que se cruzam, como câmara do vira, câmbio e cárter.
    m.torno([(0, -.095 * e), (.075 * e, -.095 * e), (.09 * e, -.07 * e), (.092 * e, .07 * e), (.075 * e, .1 * e), (0, .1 * e)], (0, y, z), cor, 36)
    m.torno([(0, -.08 * e), (.07 * e, -.08 * e), (.082 * e, -.05 * e), (.082 * e, .06 * e), (.07 * e, .085 * e), (0, .085 * e)], (0, y - .125 * e, z + .012), cor, 32)
    m.caixa((0, y - .06 * e, z - .045 * e), (.15 * e, .26 * e, .1 * e), cor, .02)
    m.caixa((0, y - .05 * e, z + .05 * e), (.13 * e, .2 * e, .08 * e), cor, .02)
    # Tampa da embreagem (direita) e do magneto (esquerda).
    for s, r, yy, mat in ((1, .078, y - .05 * e, cor), (-1, .068, y, cor)):
        m.torno([(r * e * 1.12, .085 * e), (r * e * 1.12, .1 * e), (r * e, .112 * e), (r * e * .55, .12 * e), (r * e * .5, .116 * e), (0, .117 * e)], (0, yy, z), mat, 36, (s, 0, 0))
        for i in range(8):
            a = i / 8 * 2 * pi
            m.parafuso((s * .1 * e, yy + r * e * 1.05 * cos(a), z + r * e * 1.05 * sen(a)), .005, (s, 0, 0))
    m.torno([(.02, .115 * e), (.02, .126 * e), (.012, .13 * e), (0, .13 * e)], (0, y - .05 * e, z + .06 * e), "PretoFosco", 12, (1, 0, 0))
    m.torno([(0, .1), (.022, .1), (.024, .112), (.012, .115), (0, .115)], (0, y - .13 * e, z + .01), "Aco", 16, (-1, 0, 0))
    # Cilindro com aletas e cabeçote.
    u = np.array([0, sen(inclina), cos(inclina)])
    v = np.array([0, cos(inclina), -sen(inclina)])
    o = np.array([0, y, z]) + u * .08 * e
    g = (-inclina, 0, 0)
    n = 6 if liquido else 10
    m.caixa(o + u * .055 * e, (.092 * e, .092 * e, .13 * e), cor, .012, g)
    if not liquido:
        for i in range(n):
            t = .012 + .098 * i / (n - 1)
            m.caixa(o + u * t * e, (.142 * e, .142 * e, .0034), cor, .0012, g, seg=1)
    else:
        m.caixa(o + u * .06 * e, (.112 * e, .118 * e, .09 * e), cor, .014, g)
    cab = o + u * .145 * e
    m.caixa(cab, (.13 * e, .135 * e, .055 * e), cor, .012, g)
    if not liquido:
        for i in range(4):
            m.caixa(o + u * (.122 + .014 * i) * e, (.15 * e, .15 * e, .0034), cor, .0012, g, seg=1)
    m.caixa(cab + u * .044 * e, (.112 * e, .118 * e, .045 * e), "Aluminio" if not liquido else cor, .014, g, afina=.86)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.parafuso(cab + u * .066 * e + v * sy * .04 * e + [sx * .038 * e, 0, 0], .0055, u)
    m.torno([(.034 * e, 0), (.034 * e, .01), (.026 * e, .014), (0, .014)], cab + [-.062 * e, 0, 0] + u * .02, "Aluminio", 20, (-1, 0, 0))
    vela = cab + [.066 * e, 0, 0]
    m.tubo([vela, vela + [.035, 0, .01], vela + [.05, -.02, .06], vela + [.02, -.08, .12]], .005, "Borracha", 7, raios=[.009, .008, .004, .004])
    saida = cab + v * .066 * e - u * .004
    adm = cab - v * .066 * e
    m.torno([(.024, 0), (.024, .008), (.018, .01)], saida, "Aco", 14, v)
    # Injeção/carburador e caixa de ar.
    m.tubo([adm, adm - v * .05 + u * .006, adm - v * .13 + u * .012], .021, "Borracha", 14, raios=[.021, .02, .024])
    c = adm - v * .075 + u * .01
    m.caixa(c, (.055, .05, .085), "Aluminio", .008, g)
    m.torno([(0, -.03), (.024, -.03), (.024, .02), (0, .022)], c + u * .05, "PretoFosco", 18, u)
    return saida, adm


def ponteira(m, pontos, r, corpo="PretoFosco", bocal="Cromado", protetor=None):
    """Silencioso ao longo de dois pontos, com bocal."""
    a, b = np.array(pontos[0], float), np.array(pontos[1], float)
    d = b - a
    L = np.linalg.norm(d)
    m.torno([(.02, -.05), (r * .72, .0), (r, .04), (r, L - .03), (r * .86, L), (r * .42, L + .003), (r * .42, L - .03)], a, corpo, 30, d)
    m.torno([(r * .4, L - .01), (r * .4, L + .022), (r * .32, L + .024), (r * .32, L - .05), (0, L - .05)], a, bocal, 20, d)
    for k in (.06, L - .05):
        m.torno([(r + .0005, k - .008), (r + .003, k - .006), (r + .003, k + .006), (r + .0005, k + .008)], a, bocal, 30, d)
    if protetor:
        d /= L
        fora = np.array([1, 0, .25]) / np.linalg.norm([1, 0, .25])
        lado = np.cross(d, fora)
        curvas = [[a + d * L * k + (fora * cos(t) + lado * sen(t)) * (r + .009) for k in (.14, .4, .7, .86)] for t in np.linspace(-.8, .8, 5)]
        m.pele(curvas, protetor, .002, 12, 8, False)


def quatro_em_linha(m, y, z, inclina, larg=.40, tampa="MotorEscuro", cor="MotorEscuro", altura=1.0):
    """Quatro cilindros. Devolve as quatro saídas de escape."""
    m.grupo("Quadro")
    l2 = larg / 2
    m.casco([(y - .27, [(0, z + .05), (.10, z + .05), (.13, z - .02), (.11, z - .09), (0, z - .09)]),
        (y - .17, [(0, z + .1), (.14, z + .1), (.17, z), (.14, z - .12), (0, z - .12)]),
        (y, [(0, z + .1), (l2 * .8, z + .1), (l2 * .92, z), (l2 * .7, z - .13), (0, z - .15)]),
        (y + .1, [(0, z + .07), (l2 * .74, z + .07), (l2 * .8, z), (l2 * .6, z - .1), (0, z - .13)]),
        (y + .13, [(0, z + .03), (l2 * .6, z + .03), (l2 * .64, z), (l2 * .5, z - .06), (0, z - .08)])], cor, 40, 22)
    for s, r, yy, zz, k in ((1, .085, y - .1, z + .005, .86), (-1, .062, y + .01, z, .9), (1, .045, y + .045, z - .005, .86)):
        x0 = l2 * k + .008
        m.torno([(r * 1.1, x0 - .03), (r * 1.1, x0 + .008), (r, x0 + .022), (r * .6, x0 + .03), (r * .56, x0 + .026), (0, x0 + .027)], (0, yy, zz), tampa, 34, (s, 0, 0))
        for i in range(8):
            a = i / 8 * 2 * pi + .2
            m.parafuso((s * (x0 + .01), yy + r * 1.04 * cos(a), zz + r * 1.04 * sen(a)), .005, (s, 0, 0))
    u = np.array([0, sen(inclina), cos(inclina)])
    v = np.array([0, cos(inclina), -sen(inclina)])
    o = np.array([0, y + .02, z + .06])
    g = (-inclina, 0, 0)
    m.caixa(o + u * .07 * altura, (larg * .86, .13, .13 * altura), cor, .014, g)
    for i in range(6):
        m.caixa(o + u * (.02 + .017 * i) * altura, (larg * .885, .148, .004), cor, .0015, g, seg=1)
    m.caixa(o + u * .165 * altura, (larg * .9, .165, .085), cor, .016, g)
    m.caixa(o + u * .22 * altura, (larg * .88, .15, .05), tampa, .018, g, afina=.88)
    m.torno([(.05, 0), (.05, .012), (.036, .018), (0, .018)], o + u * .18 * altura + [larg * .43, .0, 0], tampa, 24, (1, 0, 0))
    m.torno([(0, 0), (.034, 0), (.036, .07), (.03, .08), (0, .08)], (0.03, y + .1, z - .06), "PretoFosco", 20, (0, 1, -.15))
    saidas = []
    for i in range(4):
        x = (i - 1.5) * larg * .215
        p = o + u * .15 * altura + v * .085 + [x, 0, 0]
        m.torno([(.026, -.004), (.026, .006), (.02, .008)], p, "Aco", 14, v)
        c = o + u * .24 * altura + [x, 0, 0]
        m.torno([(.013, 0), (.013, .016), (0, .018)], c, "Borracha", 10, u)
        saidas.append(p)
        q = o + u * .17 * altura - v * .085 + [x, 0, 0]
        m.tubo([q, q - v * .05 + u * .02, q - v * .08 + u * .06], .02, "PretoFosco", 12)
    return saidas


def radiador(m, y, z, larg, alt, giro=-.2):
    m.grupo("Quadro")
    m.caixa((0, y, z), (larg, .03, alt), "PretoFosco", .004, (giro, 0, 0))
    c, s = cos(giro), sen(giro)
    n = int(alt / .0085)
    for i in range(n):
        t = -alt / 2 + .008 + (alt - .016) * i / (n - 1)
        m.caixa((0, y + .0165 * c - t * s, z + t * c + .0165 * s), (larg * .92, .003, .0032), "Aluminio" if i % 3 == 0 else "MotorEscuro", 0, (giro, 0, 0))
    m.caixa((larg / 2 + .012, y, z), (.032, .036, alt * .96), "PretoFosco", .008, (giro, 0, 0), True)


def banco(m, secoes, material="Banco"):
    """secoes: (y, z do topo, meia largura, espessura)."""
    m.casco([(y, [(0, z), (l * .62, z - .003), (l * .97, z - .024), (l, z - e * .7), (l * .8, z - e), (0, z - e)]) for y, z, l, e in secoes], material, 36, 34)


def lanterna(m, y, z, larg, alt, giro=0):
    m.caixa((0, y, z), (larg, .05, alt), "PretoFosco", .012, (giro, 0, 0))
    m.caixa((0, y - .02, z), (larg * .94, .035, alt * .84), "Lanterna", .012, (giro, 0, 0))


def farol(m, y, z, a, b, prof=.12, quadrado=2.6, giro=0, x=0, cai=0):
    """Farol: carcaça, refletor, lâmpada e lente. a, b: meia largura e meia altura.
    x: distância do centro (faz o par). cai: quanto a borda de fora sobe e recua."""
    par = x > 0
    t = np.linspace(0, 2 * pi, 36, endpoint=False)
    def anel(k, yy, c=1.0):
        q = []
        for u in t:
            X = a * k * np.sign(cos(u)) * abs(cos(u)) ** (2 / quadrado)
            Z = b * k * np.sign(sen(u)) * abs(sen(u)) ** (2 / quadrado)
            q.append((X + x, y + yy * cos(giro) - Z * sen(giro) - abs(cai) * X * .9, z + Z * cos(giro) + yy * sen(giro) + cai * X))
        return q
    m.malha(m._grade(np.array([anel(1.04, .004), anel(1.05, -.01), anel(1.0, -prof * .45), anel(.6, -prof * .95), anel(.05, -prof)]), True), "PretoBrilho", 50, par)
    m.malha(m._grade(np.array([anel(1.04, .004), anel(.97, .002), anel(.94, -.02), anel(.7, -prof * .5), anel(.2, -prof * .8), anel(.02, -prof * .82)]), True), "Refletor", 50, par)
    m.torno([(0, .03), (.012, .026), (.016, 0)], (x, y - prof * .7, z), "Farol", 14, (0, 1, 0), espelho=par)
    m.malha(m._grade(np.array([anel(.4, -prof * .45), anel(.01, -prof * .44)]), True), "Farol", 60, par)
    m.malha(m._grade(np.array([anel(1.0, .003), anel(.8, .013), anel(.4, .02), anel(.01, .022)]), True), "Lente", 60, par)
    m.marco("LuzFarol", (0, y + .04, z), "Direcao")


def para_lama(m, c, raio, larg, a0, a1, material, queda=.02, pai=None):
    """Arco sobre a roda, de a0 (frente) a a1 (trás), em rad."""
    ang = np.linspace(a0, a1, 9)
    p = lambda r, x, a: (x, c[1] + r * cos(a), c[2] + r * sen(a))
    curvas = [[p(raio - queda * (abs(k) ** 2.2), k * larg, a) for a in ang] for k in (-1, -.8, -.4, 0, .4, .8, 1)]
    m.pele(curvas, material, .003, 34, 15, False)


def tampa(m, onde, r):
    m.torno([(r, -.004), (r, .006), (r * .9, .010), (r * .35, .011), (r * .3, .014), (0, .014)], onde, "Aluminio", 28, (0, -.12, 1))
    for i in range(5):
        a = i / 5 * 2 * pi
        m.parafuso((onde[0] + r * .72 * cos(a), onde[1] + r * .72 * sen(a), onde[2] + .010), .004, (0, 0, 1))


def balanca(m, pivo, R, x, r, material, tubular=False, alt=.06, reforco=False):
    m.grupo("Balanca", (0, *pivo))
    y, z = pivo
    m.tubo([(-x - .012, y, z), (x + .012, y, z)], .02, material, 14, False)
    if tubular:
        m.tubo([(x, y, z), (x + .008, (y + R[1]) / 2, (z + R[2]) / 2), (x + .012, R[1], R[2])], r, material, 12, espelho=True)
    else:
        e = r
        secs = []
        for k, h, xx in ((0, alt * .9, x), (.25, alt, x + .004), (.6, alt * .85, x + .012), (.95, alt * .6, x + .016), (1.06, alt * .5, x + .016)):
            cy, cz = y + (R[1] - y) * k, z + (R[2] - z) * k
            secs.append([(xx - e, cy, cz + h / 2), (xx + e, cy, cz + h / 2), (xx + e, cy, cz - h / 2), (xx - e, cy, cz - h / 2)])
        g = np.array(secs, float)
        g = catmull(g, 16)
        m.malha(m._grade(g, True, True), material, 30, True)
        m.caixa((0, y - .1, z + (R[2] - z) * .2 + .005), (x * 2, .05, alt * .75), material, .012)
        if reforco:
            m.tubo([(x, y - .06, z + .035), (x + .006, y - .2, z + .105), (x + .014, R[1] + .1, R[2] + .02)], r * .9, material, 12, espelho=True)
    m.caixa((x + .012, R[1] - .012, R[2]), (.018, .07, .05), "Aluminio", .006, espelho=True)
    m.tubo([(-x - .035, R[1], R[2]), (x + .035, R[1], R[2])], .009, "Aco", 12, False)
    m.torno([(.0, .008), (.015, .008), (.016, -.004)], (x + .03, R[1], R[2]), "Aco", 6, (1, 0, 0), espelho=True)


def cavalete(m, a, b):
    m.grupo("Quadro")
    a, b = np.array(a), np.array(b)
    # Recolhido: deitado para trás.
    c = a + [-.01, -np.linalg.norm(b - a) * .95, -.02]
    m.tubo([a, (a + c) / 2 + [-.012, 0, -.006], c], .009, "PretoFosco", 8)
    m.caixa(c, (.03, .045, .008), "PretoFosco", .003)


def painel_analogico(m, mesa, sobe, cas):
    """Dois relógios redondos. Devolve ponteiros como nós próprios."""
    m.grupo("Direcao")
    n = np.array([0, -sen(.75), cos(.75)])
    c = np.array(mesa) + [0, .055, .085]
    m.caixa(c - n * .02, (.19, .06, .03), "PretoFosco", .012, (.75, 0, 0))
    for s, nome in ((-1, "PonteiroVelocidade"), (1, "PonteiroGiro")):
        o = c + [s * .047, 0, 0]
        m.torno([(.02, -.05), (.036, -.035), (.043, -.005), (.043, .006), (.039, .008), (.038, .002)], o, "PretoBrilho", 32, n)
        m.torno([(.0385, .002), (0, .002)], o, "Tela", 32, n)
        for k in range(11):
            a = math.radians(225 - 27 * k)
            e, b2 = np.array([1, 0, 0]), np.cross(n, [1, 0, 0])
            d = e * cos(a) + b2 * sen(a)
            m.tubo([o + n * .0026 + d * .029, o + n * .0026 + d * .0355], .0011, "Placa", 4, False)
        m.grupo(nome, o + n * .0045, "Direcao")
        m.tubo([o + n * .0045, o + n * .0045 + np.cross(n, [1, 0, 0]) * .029], .0012, "Lanterna", 5, False)
        m.torno([(.005, -.002), (.005, .002), (0, .003)], o + n * .0045, "PretoFosco", 12, n)
        m.grupo("Direcao")
    m.marco("Tela", c + n * .012, "Direcao")


def painel_digital(m, mesa, larg, alt, sobe=.07, avanco=.06, giro=.75):
    m.grupo("Direcao")
    n = np.array([0, -sen(giro), cos(giro)])
    c = np.array(mesa) + [0, avanco, sobe]
    m.caixa(c - n * .012, (larg + .024, alt + .022, .026), "PretoFosco", .01, (giro, 0, 0))
    m.caixa(c + n * .002, (larg, alt, .003), "Tela", .001, (giro, 0, 0))
    m.tubo([c - n * .02, np.array(mesa) + [0, .02, .0]], .012, "PretoFosco", 8, False)
    m.marco("Tela", c + n * .0045, "Direcao")
