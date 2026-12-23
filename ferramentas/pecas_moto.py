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
def desenho_pneu(tipo):
    """Altura da borracha, uma repetição. Linhas: de um flanco ao outro; colunas: ao longo do pneu."""
    u, v = np.meshgrid(np.linspace(0, 1, 256, endpoint=False), np.linspace(-1, 1, 256))
    h = np.ones_like(u)
    a = np.abs(v)
    # Distância à linha do sulco, com o começo e o fim dela na largura do pneu.
    def sulco(fase, inclina, de, ate, larg, lado=0):
        nonlocal h
        d = np.abs((u - fase - inclina * a + .5) % 1 - .5)
        dentro = (a > de) & (a < ate) & ((v * lado >= 0) if lado else True)
        h = np.where(dentro, np.minimum(h, np.clip((d - larg) / .02, 0, 1)), h)
    if tipo == "rua":
        h = np.minimum(h, np.clip((np.abs(a - .16) - .014) / .012, 0, 1))
        for lado, f in ((1, 0), (-1, .5)):
            sulco(f, .9, .2, .62, .05, lado)
            sulco(f + .5, .9, .34, .66, .03, lado)
    elif tipo == "esporte":
        for lado, f in ((1, 0), (-1, .5)):
            sulco(f, 1.5, .06, .50, .035, lado)
            sulco(f + .45, 1.1, .30, .56, .022, lado)
    else:
        h = np.minimum(h, np.clip((np.abs(a - .3) - .05) / .02, 0, 1))
        for lado, f in ((1, 0), (-1, .5)):
            sulco(f, .3, 0, .7, .09, lado)
    # Flanco: frisos finos.
    flanco = a > .72
    friso = np.minimum.reduce([np.clip(np.abs(a - k) / .012, 0, 1) for k in (.74, .8, .93)])
    return np.where(flanco, .55 + .45 * friso, h)


def _raio(m, centro, w, ra, a0, a1, forma, material):
    """Um raio de liga: nervura com rebaixo. forma: (fração do raio, meia largura, meia espessura em x)."""
    g = []
    for f, lt, lx in forma:
        r, ang = .028 + (ra - .036) * f, a0 + (a1 - a0) * f ** .85
        t, c, ex = np.array([0, -sen(ang), cos(ang)]), np.array([centro[0], centro[1] + r * cos(ang), centro[2] + r * sen(ang)]), np.array([1, 0, 0])
        g.append([c + ex * lx * u + t * lt * v for u, v in ((.62, 0), (.68, .42), (1, .58), (.9, 1), (0, 1.12), (-.9, 1), (-1, .58), (-.68, .42), (-.62, 0), (-.68, -.42), (-1, -.58), (-.9, -1), (0, -1.12), (.9, -1), (1, -.58), (.68, -.42))])
    m.malha(m._grade(catmull(g, 10), True), material, 34)


def roda(m, nome, centro, raio, larg, estilo, disco=None, lados=(1,), coroa=None, tambor=False, cravos=False, aro="PretoBrilho", altura=None, pai=None, friso=None):
    m.grupo(nome, centro, pai)
    h = altura or larg * .72
    ra, w = raio - h, larg / 2
    cy, cz = centro[1], centro[2]
    P = lambda r, a, x: (centro[0] + x, cy + r * cos(a), cz + r * sen(a))
    # Pneu: flanco com ressalto, ombro e banda redonda. A textura corre por comprimento de arco.
    perfil = [(ra - .003, -w * .66), (ra + h * .06, -w * .80), (ra + h * .22, -w * .90), (ra + h * .45, -w * .985), (ra + h * .64, -w), (ra + h * .78, -w * .93),
        (ra + h * .89, -w * .74), (ra + h * .965, -w * .42), (raio, 0)]
    perfil = catmull(np.array(perfil + [(r, -x) for r, x in perfil[-2::-1]]), 97)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(perfil, axis=0), axis=1))])
    q = np.linspace(0, s[-1], 31)
    m.torno(np.stack([np.interp(q, s, perfil[:, k]) for k in (0, 1)], 1), centro, "Pneu", 80, quina=70, uv=(round(2 * pi * raio / (.17 if cravos else .13)), 1))
    if cravos:
        for i in range(42):
            for x, a0, l, c in ((-.2, 0, .3, .026), (.2, .5, .3, .026), (-.66, .5, .26, .03), (.66, 0, .26, .03)):
                a = (i + a0) / 42 * 2 * pi
                r = raio - (.001 if abs(x) < .3 else h * .085)
                m.caixa((centro[0] + x * w, cy + r * cos(a), cz + r * sen(a)), (w * l * 1.7, c, .016), "Pneu", .003, (a - pi / 2, x * -.75, 0), seg=1, afina=.85)
    # Aro: abas viradas, parede e calha.
    aba = [(ra + .010, .70), (ra + .009, .755), (ra + .002, .765), (ra - .004, .735), (ra - .009, .69), (ra - .015, .60), (ra - .019, .44), (ra - .027, .30), (ra - .028, 0)]
    m.torno([(r, -w * x) for r, x in aba] + [(r, w * x) for r, x in aba[-2::-1]], centro, "Aluminio" if estilo == "raios" and aro == "Aluminio" else aro, 80, quina=48)
    if friso:
        for l in (-1, 1):
            m.torno([(ra - .0045, l * w * .742), (ra + .0015, l * w * .773)], centro, friso, 80, quina=70)
    a = 1.9
    m.tubo([P(ra - .022, a, w * .1), P(ra - .05, a, w * .22), P(ra - .062, a, w * .34)], .0036, "Borracha", 7, raios=[.0055, .0038, .0036])
    m.torno([(.0042, -.004), (.0042, .006), (0, .007)], P(ra - .064, a, w * .36), "PretoFosco", 8, (.5, -cos(a), -sen(a)))
    # Cubo com degraus, tampas e porcas.
    rc = .031
    m.torno([(.012, -w - .014), (.0165, -w - .014), (.018, -w * .92), (rc + .004, -w * .84), (rc + .006, -w * .66), (rc, -w * .58), (rc * .86, -w * .4), (rc * .86, w * .4), (rc, w * .58), (rc + .006, w * .66), (rc + .004, w * .84), (.018, w * .92), (.0165, w + .014), (.012, w + .014)],
        centro, "Aluminio" if estilo == "raios" else aro, 32)
    if estilo == "raios":
        cubo_r = .062 if tambor else .044
        for l in (-1, 1):
            m.torno([(rc * .7, l * w * .5), (cubo_r - .004, l * w * .54), (cubo_r, l * w * .58), (cubo_r, l * w * .68), (rc * .7, l * w * .74)], centro, "Aluminio", 36)
            for i in range(18):
                a = (i + (0 if l < 0 else .5)) / 18 * 2 * pi
                fim = a + (.36 if i % 2 else -.36)
                m.tubo([P(cubo_r - .005, a, l * w * (.66 if i % 2 else .60)), P(ra - .030, fim, l * w * .1)], .0018, "Cromado", 6, False)
                m.tubo([P(ra - .046, a + (fim - a) * .97, l * w * .12), P(ra - .026, fim, l * w * .1)], .0032, "Aco", 6, False)
    else:
        n, duplo, ponta = {"liga5": (5, False, 0), "liga5y": (5, True, .3), "liga10": (5, True, .16)}[estilo]
        for i in range(n):
            a = i / n * 2 * pi + .3
            if duplo:
                for l in (-1, 1):
                    _raio(m, centro, w, ra, a + l * .07, a + l * ponta * .62, ((0, .015, w * .60), (.3, .0115, w * .44), (.7, .009, w * .36), (.92, .011, w * .42), (1, .019, w * .56)), aro)
            else:
                _raio(m, centro, w, ra, a - .05, a + .03, ((0, .025, w * .66), (.3, .019, w * .5), (.7, .0145, w * .40), (.92, .018, w * .46), (1, .030, w * .6)), aro)
    if disco:
        for l in lados:
            xd = l * (w + .012)
            m.torno([(disco * .70, xd - .0023), (disco * .995, xd - .0023), (disco, xd - .0015), (disco, xd + .0015), (disco * .995, xd + .0023), (disco * .70, xd + .0023)], centro, "Disco", 72, fechado=True, quina=30)
            for i in range(24):
                for k in range(3):
                    a, r = (i + k / 3) / 24 * 2 * pi, disco * (.755 + .085 * k)
                    for f in (-1, 1):
                        m.torno([(.0041, .0026), (0, .0026)] if f > 0 else [(0, -.0026), (.0041, -.0026)], P(r, a, xd), "PretoFosco", 8)
            # Aranha: braços até os pinos que seguram a pista flutuante.
            m.torno([(.034, l * w * .80), (.046, l * w * .82), (.046, xd - l * .001), (.034, xd + l * .002)], centro, "PretoBrilho", 36)
            nb = 5 if disco < .13 else 6
            for i in range(nb):
                a = i / nb * 2 * pi
                for d in (-.2, .2):
                    m.tubo([P(.040, a + d * .5, xd - l * .002), P(disco * .69, a + d, xd)], .0055, "PretoBrilho", 6, False)
                    m.torno([(.0078, -.0045), (.0078, .0045), (.005, .0055), (0, .0055)], P(disco * .705, a + d, xd), "Aluminio", 12, (l, 0, 0))
                m.parafuso(P(.040, a, xd + l * .002), .0055, (l, 0, 0))
    if tambor:
        m.torno([(0, -w * .95), (.05, -w * .95), (.066, -w * .85), (.074, -w * .6), (.078, -w * .5), (.078, w * .5), (.06, w * .66), (.05, w * .72), (0, w * .72)], centro, "Fundido", 44)
        for i in range(8):
            a = i / 8 * 2 * pi
            m.tubo([P(.034, a, -w * .955), P(.066, a, -w * .84)], .003, "Fundido", 5, False)
        m.caixa((centro[0] + w * .95, cy + .02, cz + .062), (.012, .075, .014), "Aco", .003, (.5, 0, 0))
    if coroa:
        rco, xco = coroa
        lc = np.sign(xco)
        dentes = int(2 * pi * rco / .0127)
        t = np.arange(dentes * 4) / (dentes * 4) * 2 * pi
        rr = np.where(np.arange(dentes * 4) % 4 < 2, rco * .945, rco * 1.035)
        rr = np.where(np.arange(dentes * 4) % 4 == 1, rco * .945, rr)
        for f in (-1, 1):
            m.malha(m._grade(np.array([[P(r, a, xco + f * .003) for r, a in zip(rr, t)], [P(rco * .70, a, xco + f * .003) for a in t]]), True), "Aco", 30)
        m.malha(m._grade(np.array([[P(r, a, xco + f * .003) for r, a in zip(rr, t)] for f in (-1, 1)]), True), "Aco", 20)
        for i in range(5):
            a = i / 5 * 2 * pi
            m.tubo([P(.030, a, w * .62 * lc), P(rco * .52, a, xco - lc * .006), P(rco * .76, a, xco)], .009, "Aluminio", 8, raios=[.013, .010, .008])
            m.parafuso(P(rco * .76, a, xco + lc * .005), .006, (lc, 0, 0))
        m.torno([(.02, w * .6 * lc), (rco * .55, w * .72 * lc), (rco * .55, xco - lc * .012), (.03, xco)], centro, "Fundido", 32)


def pinca(m, centro, disco, x, ang, material="PretoFosco", radial=False):
    """Pinça sobre o disco, no ângulo dado: corpo em duas metades, pistões, pastilhas e sangrador."""
    r = disco * (.90 if radial else .88)
    c = np.array([centro[0] + x, centro[1] + r * cos(ang), centro[2] + r * sen(ang)])
    fora, longo = np.array([0, cos(ang), sen(ang)]), np.array([0, -sen(ang), cos(ang)])
    g = (ang - pi / 2, 0, 0)
    comp = .105 if radial else .082
    for l in (-1, 1):
        m.caixa(c + [l * .0155, 0, 0] + fora * .004, (.019, comp, .046), material, .007, g, seg=3)
        for k in ((-1, 1) if radial else (0,)):
            m.torno([(.0165, 0), (.0165, .005), (.0135, .009), (0, .010)], c + [l * .024, 0, 0] + longo * k * .023, material, 22, (l, 0, 0))
        m.caixa(c + [l * .0045, 0, 0] - fora * .004, (.004, comp * .72, .034), "Aco", .001, g, seg=1)
    m.caixa(c + fora * .027, (.046, comp * .8, .012), material, .005, g)
    for k in (-1, 1):
        m.parafuso(c + longo * k * comp * .43 + [.026, 0, 0], .0065, (1, 0, 0))
        m.tubo([c + longo * k * comp * .3 + [-.02, 0, 0] + fora * .012, c + longo * k * comp * .3 + [.02, 0, 0] + fora * .012], .0035, "Aco", 7, False)
    m.torno([(.0035, 0), (.0035, .010), (.002, .013), (0, .013)], c + longo * comp * .5 + fora * .012, "Aco", 8, tuple(longo))
    m.torno([(.007, -.004), (.007, .004), (0, .005)], c - longo * comp * .30 + fora * .034, "Aco", 12, tuple(fora))
    return c - longo * comp * .30 + fora * .037


def mangueira(m, pontos, r=.0042):
    m.tubo(pontos, r, "Borracha", 7)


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
    m.tubo([(-x - .02, f.meio, f.rf), (x + .02, f.meio, f.rf)], .009, "Aco", 12, False)
    for l in (-1, 1):
        m.torno([(.0, .012), (.009, .012), (.0125, .009), (.0125, 0)], (l * (x + .02), f.meio, f.rf), "Aco", 6 if l < 0 else 18, (l, 0, 0))
        # Pé da bengala: prende o eixo e a pinça.
        m.caixa((l * x, f.meio, f.rf + .004), (.034, .044, .058), bengala if not invertido else "PretoFosco", .009, (f.cas, 0, 0))
        m.parafuso((l * x, f.meio + .023, f.rf - .008), .0055, (0, 1, 0))
        # Ajuste no topo do tubo e parafusos das mesas.
        m.torno([(tubo * .78, .004), (tubo * .78, .012), (tubo * .4, .014), (0, .014)], f.eixo(f.garfo + sobra, l * x), "Mola" if invertido else "Aco", 6, d)
        for s in (f.garfo, f.garfo - .17):
            for k in (-.008, .008):
                m.parafuso(f.eixo(s + k, l * (x + tubo * .2), .028), .0045, (0, cos(f.cas), sen(f.cas)))
        # Refletor lateral.
        if not invertido:
            m.caixa(f.eixo(bota - .06, l * (x + tubo + .011)), (.004, .022, .045), "PiscaD" if l > 0 else "PiscaE", .002, (f.cas, 0, 0))
    return x


def guidao(m, f, punho, subida, recuo_mesa=.0, semi=False):
    """Barra, manoplas, punhos de comando, manetes e cabos. punho: ponto da mão direita."""
    m.grupo("Direcao")
    px, py, pz = punho
    P = np.array(punho, float)
    d = np.array([.13, -.028, -.012])
    ini = P - d * .5
    if semi:
        m.tubo([f.eixo(f.garfo - .03, .11), (ini - d * .15), P + d * .5], .011, "PretoFosco", 14, True, True)
        m.torno([(.02, -.018), (.031, -.018), (.031, .018), (.02, .018)], f.eixo(f.garfo - .03, .105), "PretoFosco", 24, (0, -sen(f.cas), cos(f.cas)), espelho=True)
        m.parafuso(f.eixo(f.garfo - .03, .105, .034), .0045, (0, cos(f.cas), sen(f.cas)), espelho=True)
    else:
        base = np.array(f.eixo(f.garfo + .045, 0, recuo_mesa))
        meio = [base + [.05, 0, 0], base + [.10, -.004, .02], ini - d * .55 + [0, 0, .004], ini, P + d * .52]
        m.tubo([p * [-1, 1, 1] for p in reversed(meio)] + meio, .011, "Quadro", 14)
        for l in (-.045, .045):
            m.caixa(base + [l, 0, -.018], (.028, .036, .042), "Aluminio", .006, (f.cas, 0, 0))
            m.caixa(base + [l, 0, .006], (.030, .038, .018), "PretoFosco", .006, (f.cas, 0, 0))
            for k in (-.013, .013):
                m.parafuso(base + [l, k, .016 + k * .45], .0042, (0, -sen(f.cas), cos(f.cas)))
    a, b = P - d * .46, P + d * .46
    # Manopla: gomos de borracha entre dois anéis.
    e = d / np.linalg.norm(d)
    L = np.linalg.norm(b - a)
    perfil = [(.0165, 0), (.0205, .001), (.0205, .005), (.0165, .0065)]
    for k in range(11):
        z = .010 + (L - .022) * k / 11
        w = (L - .022) / 11
        perfil += [(.0162, z), (.0178, z + w * .18), (.0178, z + w * .72), (.0162, z + w * .9)]
    perfil += [(.0165, L - .008), (.0188, L - .006), (.0188, L), (.011, L)]
    # A manopla direita é o acelerador: gira em torno da barra.
    for lado in (-1, 1):
        k = np.array([lado, 1, 1])
        m.grupo("Direcao") if lado < 0 else m.grupo("Acelerador", a, "Direcao")
        m.torno(perfil, a * k, "Borracha", 18, tuple(e * k), quina=50)
        m.torno([(.0165, .001), (.0165, .013), (.0135, .024), (.006, .026), (.006, .023), (0, .023)], b * k, "Aluminio", 20, tuple(e * k))
    m.grupo("Direcao")
    # Punhos de comando: caixa em duas metades, com botões e chaves.
    c = a - d * .20
    m.torno([(.0165, -.020), (.0235, -.018), (.0245, -.002), (.0238, 0), (.0245, .002), (.0235, .018), (.0165, .020)], c, "Plastico", 22, tuple(e), espelho=True)
    m.caixa(c + [0, -.004, .002], (.036, .046, .034), "Plastico", .009, (.25, .1, .2), True, seg=3)
    for l in (1, -1):
        k = np.array([l, 1, 1])
        atras = c * k + np.array([0, -.027, .004])
        m.caixa(atras + [0, 0, .011], (.014, .007, .009), "Mola" if l > 0 else "Aluminio", .002, (.3, 0, 0))
        m.caixa(atras + [0, -.001, -.006], (.018, .006, .008), "PretoBrilho", .002, (.3, 0, 0))
        m.torno([(.006, 0), (.006, .006), (0, .007)], atras + [-l * .012, .004, -.016], "PiscaD" if l < 0 else "PretoBrilho", 12, (0, -1, .2))
    s0 = a - d * .55
    # Braçadeira, cilindro mestre com reservatório e sensor (direita); suporte do cabo (esquerda).
    m.torno([(.0125, -.010), (.0185, -.010), (.0185, .010), (.0125, .010)], s0, "PretoFosco", 18, tuple(e), espelho=True)
    m.caixa(s0 + [0, .024, .002], (.028, .034, .022), "PretoFosco", .006, (0, 0, .2), True)
    cil = s0 + [-.010, .030, .026]
    m.tubo([s0 + [.018, .030, .004], s0 + [-.036, .038, .008]], .0095, "PretoFosco", 14, False)
    m.caixa(cil, (.048, .034, .030), "Plastico", .008, (.1, 0, .2), seg=3)
    m.caixa(cil + [0, 0, .018], (.052, .038, .008), "PretoFosco", .003, (.1, 0, .2))
    for k in (-1, 1):
        m.parafuso(cil + [k * .019, k * .003, .022], .0032, (0, 0, 1))
    m.torno([(0, .001), (.0065, .001), (.0065, 0)], cil + [0, -.0175, .002], "Refletor", 14, (.2, -1, 0))
    for lado, nome in ((1, "ManeteFreio"), (-1, "ManeteEmbreagem")):
        k = np.array([lado, 1, 1])
        m.grupo(nome, (s0 + [.004, .048, -.002]) * k, "Direcao")
        q = np.array([s0 + [.000, .046, -.002], s0 + [.026, .060, -.004], P + [-.02, .067, -.006], P + [.02, .060, -.010], P + [.052, .047, -.012], P + [.066, .045, -.012]])
        # Entre estes pontos os dedos do piloto puxam a manete.
        m.marco(nome + "Dentro", q[2] * k, nome)
        m.marco(nome + "Fora", q[4] * k, nome)
        m.tubo([v * k for v in q], .006, "Aluminio", 10, raios=[.0085, .0082, .0062, .0055, .0052, .0056])
        m.torno([(0, -.0085), (.006, -.006), (.0085, 0), (.006, .006), (0, .0085)], (P + [.071, .044, -.012]) * k, "Aluminio", 14, espelho=False)
        m.torno([(.0, .010), (.0065, .009), (.0075, .006), (.0075, -.006), (.0065, -.009), (0, -.010)], (s0 + [.004, .048, -.002]) * k, "Aco", 14, (0, .1, 1))
        if lado > 0:
            m.torno([(.0085, -.004), (.0095, 0), (.0085, .004), (0, .005)], s0 + [.020, .070, -.004], "Mola" if semi else "PretoFosco", 14, (0, 1, 0))
    m.grupo("Direcao")
    m.marco("PunhoD", punho, "Direcao")
    m.marco("PunhoE", (-px, py, pz), "Direcao")
    # Cabos e chicote.
    alvo = np.array(f.eixo(f.garfo - .16, .03, .03))
    esq = np.array([-1, 1, 1])
    mangueira(m, [s0 + [-.036, .038, .008], s0 + [-.062, .055, .012], alvo + [.075, .06, .1], alvo + [.02, .02, .02], alvo + [0, .01, -.03]], .0042)
    for off, r in ((0, .0036), (.012, .003)):
        mangueira(m, [(s0 + [-.01, .045, .002 + off]) * esq, (s0 + [-.05, .085 + off, .02]) * esq, alvo + [-.1, .07 + off, .08], alvo + [-.06, -.02 + off, -.03]], r)
        mangueira(m, [c + [-.01, .0, -.02], c + [-.06, .03 + off, -.02], alvo + [.05, .03 + off, .06], alvo + [.02, -.03, -.03 - off]], r)
    return s0


def espelhos(m, base, topo, formato=(.062, .04), quadrado=2.8, haste="PretoFosco"):
    m.grupo("Retrovisor", pai="Direcao")
    base, topo = np.array(base), np.array(topo)
    m.torno([(.010, -.008), (.010, .008), (.0065, .014), (.0065, .018)], base, haste, 6, (0, 0, 1), espelho=True)
    m.tubo([base, base + [.012, -.002, (topo - base)[2] * .45], topo + [-.004, .010, -.012], topo + [.012, .014, .008]], .005, haste, 10, espelho=True)
    a, b = formato
    t = np.linspace(0, 2 * pi, 32, endpoint=False)
    def forma(k, y, dz=0):
        X, Z = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / quadrado), np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / quadrado)
        # Mais alto do lado de fora, como um espelho de verdade.
        return np.stack([topo[0] + .035 + a * k * X, np.full(32, topo[1] + y), topo[2] + .02 + b * k * Z * (1 + .16 * X) + dz], 1)
    m.malha(m._grade(np.array([forma(.05, .040), forma(.35, .038), forma(.72, .029), forma(.93, .014), forma(1, .001), forma(1.0, -.007), forma(.96, -.0095), forma(.93, -.008)]), True), "PretoFosco", 40, True)
    m.malha(m._grade(np.array([forma(.93, -.0085), forma(.5, -.0088), forma(.02, -.009)]), True), "Espelho", 40, True)
    m.grupo("Direcao")


def pisca(m, onde, lado, comp=.055, pai=None):
    """Seta afilada na haste de borracha: lente na frente e atrás."""
    x, y, z = onde
    m.tubo([(x * lado, y, z), ((x + comp * .5) * lado, y - .001, z), ((x + comp) * lado, y, z)], .007, "Borracha", 10, raios=[.0095, .0065, .0085])
    ini, fim = (x + comp - .004) * lado, (x + comp + .062) * lado
    t = np.linspace(0, 2 * pi, 20, endpoint=False)
    def anel(k, ry, rz, dy=0):
        return np.stack([np.full(20, ini + (fim - ini) * k), y + dy + ry * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** .8, z + rz * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** .8], 1)
    m.malha(m._grade(np.array([anel(0, .009, .009), anel(.12, .017, .015), anel(.55, .019, .0165), anel(.85, .015, .0125), anel(1, .005, .005)]), True, True), "PretoFosco", 45)
    for s in (1, -1):
        g = np.array([[(ini + (fim - ini) * u, y + s * (.0205 - .010 * (2 * u - 1) ** 4 - .006 * abs(v) ** 3), z + v * .0135 * (1 - .28 * u)) for u in np.linspace(.14, .93, 9)] for v in np.linspace(-1, 1, 7)])
        m.malha(m._grade(g), "PiscaD" if lado > 0 else "PiscaE", 60)


def placa(m, y, z, giro=.25):
    m.caixa((0, y, z), (.19, .004, .15), "Placa", .003, (-giro, 0, 0))
    m.caixa((0, y + .004, z), (.2, .004, .16), "PretoFosco", .003, (-giro, 0, 0))
    m.caixa((0, y - .004 + .066 * sen(giro), z + .066), (.186, .003, .020), "Pintura2", .001, (-giro, 0, 0), seg=1)
    # Luz da placa e parafusos.
    m.caixa((0, y - .012 + .09 * sen(giro), z + .092), (.05, .03, .016), "PretoFosco", .005, (-giro, 0, 0))
    m.caixa((0, y - .014 + .085 * sen(giro), z + .083), (.034, .018, .004), "Lente", .001, (-giro, 0, 0))
    for l in (-1, 1):
        m.torno([(.004, 0), (.003, .002), (0, .002)], (l * .07, y - .002, z), "Aco", 10, (0, -1, 0))
    m.marco("Placa", (0, y - .0035, z))


def pedais(m, pe, x, garupa=None, cambio=True, r=.012):
    """Pedaleiras do piloto e pedais. pe: (y, z)."""
    y, z = pe
    m.grupo("Quadro")
    m.tubo([(x + .008, y, z), (x + .1, y, z)], r * .8, "Aluminio", 12, False, True)
    for k in range(9):
        m.caixa((x + .024 + k * .0088, y, z), (.0045, r * 2.5, r * 2.0), "Borracha", .002, espelho=True, seg=1)
    m.torno([(r * 1.25, -.002), (r * 1.25, .004), (r * .6, .008), (0, .008)], (x + .1, y, z), "Aluminio", 16, espelho=True)
    m.caixa((x - .004, y + .003, z), (.026, .034, .028), "Aluminio", .006, espelho=True)
    m.chapa([(y + .055, z + .075), (y + .030, z + .085), (y - .030, z + .020), (y - .030, z - .022), (y + .012, z - .030), (y + .055, z + .02)], x - .022, .007, "Aluminio", True, furos=[(y + .030, z + .055, .009), (y + .012, z + .020, .010)])
    # Protetor de calcanhar.
    m.chapa([(y - .035, z + .010), (y - .035, z + .070), (y - .085, z + .105), (y - .110, z + .085), (y - .095, z + .035)], x - .014, .003, "Aluminio", True, furos=[(y - .070, z + .062, .010), (y - .088, z + .082, .007)])
    m.parafuso((x - .014, y + .040, z + .066), .006, espelho=True)
    if garupa:
        gx, gy, gz = garupa
        m.tubo([(gx, gy, gz), (gx + .09, gy, gz)], .0095, "Aluminio", 12, False, True)
        for k in range(8):
            m.torno([(.0095, -.003), (.013, -.002), (.013, .002), (.0095, .003)], (gx + .022 + k * .0088, gy, gz), "Borracha", 12, espelho=True)
        m.caixa((gx - .002, gy, gz), (.022, .030, .026), "Aluminio", .006, espelho=True)
        m.tubo([(gx - .010, gy, gz), (gx - .014, gy + .06, gz + .11)], .008, "Quadro", 8, False, True)
        m.tubo([(gx - .010, gy, gz), (gx - .014, gy - .06, gz + .12)], .008, "Quadro", 8, False, True)
    m.marco("PedaleiraD", (x + .055, y, z))
    m.marco("PedaleiraE", (-x - .055, y, z))
    p = (-x + .02, y - .015, z - .02)
    m.grupo("PedalCambio", p)
    m.tubo([p, (-x - .008, y + .05, z - .016), (-x - .012, y + .11, z - .006), (-x - .012, y + .145, z + .006)], .006, "Aluminio", 10, raios=[.009, .0065, .0055, .006])
    m.torno([(.0055, 0), (.0095, .002)] + [(.0095 if k % 2 else .008, .006 + .0045 * k) for k in range(9)] + [(.0095, .046), (0, .048)], (-x - .012, y + .145, z + .006), "Borracha", 14, (-1, 0, 0))
    m.torno([(0, -.012), (.011, -.012), (.011, .012), (0, .012)], p, "Aluminio", 16)
    p = (x - .02, y - .015, z - .02)
    m.grupo("PedalFreio", p)
    m.tubo([p, (x + .004, y + .05, z - .022), (x + .010, y + .11, z - .016), (x + .014, y + .148, z - .006)], .0065, "Aluminio", 10, raios=[.009, .0065, .006, .0065])
    m.caixa((x + .03, y + .155, z - .002), (.046, .030, .007), "Aluminio", .003)
    for k in range(4):
        m.caixa((x + .014 + k * .0105, y + .155, z + .0025), (.003, .026, .004), "Aco", .001, seg=1)
    m.torno([(0, -.012), (.011, -.012), (.011, .012), (0, .012)], p, "Aluminio", 16)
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
def motor_mono(m, y, z, inclina, escala=1, liquido=False, cor="MotorEscuro", tampas="Fundido", pedal=False):
    """Monocilíndrico. (y, z): eixo do virabrequim. Devolve a saída do escape e a admissão."""
    e = escala
    m.grupo("Motor")
    # Carcaça: três volumes que se cruzam, como câmara do vira, câmbio e cárter.
    m.torno([(0, -.095 * e), (.075 * e, -.095 * e), (.09 * e, -.07 * e), (.092 * e, .07 * e), (.075 * e, .1 * e), (0, .1 * e)], (0, y, z), cor, 36)
    m.torno([(0, -.08 * e), (.07 * e, -.08 * e), (.082 * e, -.05 * e), (.082 * e, .06 * e), (.07 * e, .085 * e), (0, .085 * e)], (0, y - .125 * e, z + .012), cor, 32)
    m.caixa((0, y - .06 * e, z - .045 * e), (.15 * e, .26 * e, .1 * e), cor, .02)
    m.caixa((0, y - .05 * e, z + .05 * e), (.13 * e, .2 * e, .08 * e), cor, .02)
    # Tampa da embreagem (direita) e do magneto (esquerda).
    for s, r, yy, mat in ((1, .078, y - .05 * e, tampas), (-1, .068, y, tampas)):
        m.torno([(r * e * 1.12, .085 * e), (r * e * 1.12, .1 * e), (r * e, .112 * e), (r * e * .55, .12 * e), (r * e * .5, .116 * e), (0, .117 * e)], (0, yy, z), mat, 36, (s, 0, 0))
        for i in range(8):
            a = i / 8 * 2 * pi
            m.parafuso((s * .1 * e, yy + r * e * 1.05 * cos(a), z + r * e * 1.05 * sen(a)), .005, (s, 0, 0))
    m.torno([(.02, .115 * e), (.02, .126 * e), (.012, .13 * e), (0, .13 * e)], (0, y - .05 * e, z + .06 * e), "PretoFosco", 12, (1, 0, 0))
    m.torno([(0, .1), (.022, .1), (.024, .112), (.012, .115), (0, .115)], (0, y - .13 * e, z + .01), "Aco", 16, (-1, 0, 0))
    # Nervuras das tampas, junta das carcaças e reforços do cárter.
    for i in range(6):
        a = i / 6 * 2 * pi + .3
        m.tubo([(.1205 * e, y - .05 * e + r0 * e * cos(a), z + r0 * e * sen(a)) for r0 in (.012, .036)], .0028, tampas, 5, False)
    m.caixa((0, y - .062 * e, z - .02 * e), (.0045, .335 * e, .165 * e), "PretoFosco", .02)
    for i in range(7):
        m.caixa((0, y - .15 * e + i * .034 * e, z - .098 * e), (.12 * e, .005, .012), cor, .001, seg=1)
    # Tampa do pinhão, eixo do câmbio, motor de partida, bujão e visor.
    m.torno([(.052 * e, .080 * e), (.054 * e, .098 * e), (.046 * e, .108 * e), (0, .110 * e)], (0, y - .155 * e, z + .012), "PretoFosco", 28, (-1, 0, 0))
    for i in range(3):
        a = i / 3 * 2 * pi + .5
        m.parafuso((-.100 * e, y - .155 * e + .046 * e * cos(a), z + .012 + .046 * e * sen(a)), .005, (-1, 0, 0))
    m.tubo([(-.08 * e, y - .10 * e, z - .06 * e), (-.118 * e, y - .10 * e, z - .06 * e)], .007, "Aco", 12, False)
    m.torno([(0, -.052), (.020, -.050), (.024, -.044), (.024, .03), (.017, .038), (.012, .055), (0, .056)], (-.02, y + .085 * e, z + .075 * e), "PretoFosco", 22, (1, 0, 0))
    m.torno([(.0, .010), (.011, .010), (.012, 0)], (0, y - .05 * e, z - .100 * e), "Aco", 6, (0, 0, -1))
    m.torno([(.013, .104 * e), (.013, .114 * e), (.010, .116 * e), (.010, .112 * e), (0, .112 * e)], (0, y - .015 * e, z - .055 * e), "PretoFosco", 18, (1, 0, 0))
    if pedal:
        k = np.array([.118 * e, y - .115 * e, z + .005])
        m.torno([(0, -.004), (.014, -.004), (.014, .014), (0, .016)], k, "Aco", 16)
        m.tubo([k + [.006, 0, 0], k + [.016, -.05, .06], k + [.022, -.085, .155], k + [.020, -.075, .178]], .0085, "Cromado", 12, raios=[.012, .010, .008, .0085])
        m.tubo([k + [.020, -.075, .178], k + [.090, -.075, .178]], .0095, "Borracha", 12, False)
    # Cilindro com aletas e cabeçote.
    u = np.array([0, sen(inclina), cos(inclina)])
    v = np.array([0, cos(inclina), -sen(inclina)])
    o = np.array([0, y, z]) + u * .08 * e
    g = (-inclina, 0, 0)
    n = 6 if liquido else 12
    m.caixa(o + u * .055 * e, (.092 * e, .092 * e, .13 * e), cor, .012, g)
    if not liquido:
        for i in range(n):
            t = .010 + .102 * i / (n - 1)
            larg = (.150 if i % 2 else .144) * e
            m.caixa(o + u * t * e, (larg, larg, .0030), cor, .0011, g, seg=1)
            # O fio usinado da aleta brilha.
            for l in (-1, 1):
                m.caixa(o + u * t * e + [l * larg / 2, 0, 0], (.0008, larg * .94, .0024), "Aluminio", 0, g)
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
    # Prisioneiros e bocal do escape, tensionador da corrente do comando e tampas das válvulas.
    for k in (-1, 1):
        q = saida + np.array([k * .027, 0, 0])
        m.tubo([q - v * .004, q + v * .016], .003, "Aco", 7, False)
        m.torno([(0, .010), (.0058, .010), (.0058, .004)], q, "Aco", 6, v)
    m.caixa(cab - v * .075 * e - u * .07 + [-.035, 0, 0], (.024, .026, .03), "Aco", .005, g)
    for k in (-1, 1):
        m.torno([(.021 * e, 0), (.021 * e, .006), (.016 * e, .010), (0, .010)], cab + v * k * .055 * e + u * .046 * e, "Aluminio", 6, v * k * .8 + u * .6)
    # Injeção/carburador e caixa de ar.
    m.tubo([adm, adm - v * .05 + u * .006, adm - v * .13 + u * .012], .021, "Borracha", 14, raios=[.021, .02, .024])
    c = adm - v * .075 + u * .01
    m.caixa(c, (.055, .05, .085), "Aluminio", .008, g)
    m.torno([(0, -.03), (.026, -.03), (.026, .012), (.022, .020), (0, .022)], c + u * .05, "PretoFosco", 22, u)
    m.torno([(0, .0), (.022, .0), (.020, -.026), (.012, -.034), (0, -.034)], c - u * .040, "Aluminio", 20, u)
    m.torno([(.004, 0), (.004, .012), (.0065, .013), (.0065, .018), (0, .019)], c - u * .02 + [.027, 0, 0], "Ouro", 10, (1, 0, 0))
    for k in (.028, .108):
        q = adm - v * k + u * .004
        m.torno([(.0225, -.004), (.0245, -.003), (.0245, .003), (.0225, .004)], q, "Aco", 18, v)
    mangueira(m, [c + [-.02, 0, .03], c + [-.05, .02, .07], c + [-.04, .03, .12]], .0035)
    m.quente.append((saida, .34))
    m.grupo("Quadro")
    return saida, adm


def ponteira(m, pontos, r, corpo="PretoFosco", bocal="Cromado", protetor=None, oval=1.0):
    """Silencioso ao longo de dois pontos, com cintas, tampa rebitada, bocal e protetor vazado."""
    m.grupo("Ponteira")
    a, b = np.array(pontos[0], float), np.array(pontos[1], float)
    d = b - a
    L = np.linalg.norm(d)
    d /= L
    m.torno([(.02, -.055), (.024, -.045), (r * .74, .0), (r * .97, .03), (r, .045), (r, L - .035), (r * .96, L - .018)], a, corpo, 40, d)
    m.torno([(r * .965, L - .020), (r * 1.02, L - .018), (r * 1.02, L - .006), (r * .92, L + .002), (r * .50, L + .006), (r * .46, L + .003), (r * .46, L - .03)], a, bocal, 40, d)
    m.torno([(r * .44, L - .02), (r * .46, L + .020), (r * .43, L + .023), (r * .38, L + .020), (r * .36, L - .05), (0, L - .05)], a, bocal, 28, d)
    lado = np.cross(d, [1, 0, 0]); lado /= np.linalg.norm(lado)
    fora = np.cross(lado, d); fora *= np.sign(fora[0])
    for k in (.055, L - .045):
        m.torno([(r + .0002, k - .010), (r + .0028, k - .009), (r + .0028, k + .009), (r + .0002, k + .010)], a, bocal, 40, d)
    for i in range(10):
        t = i / 10 * 2 * pi
        n = fora * cos(t) + lado * sen(t)
        m.torno([(.0032, 0), (.0024, .0018), (0, .002)], a + d * (L - .012) + n * r * 1.018, "Aco", 8, tuple(n))
    m.caixa(a + d * L * .5 + lado * np.sign(lado[2]) * (r + .012), (.012, .04, .03), "PretoFosco", .004)
    if protetor:
        ks, ts = np.linspace(.13, .84, 5), np.linspace(-.85, .85, 5)
        m.painel([[a + d * L * k + (fora * cos(t) + lado * sen(t)) * (r + .010) for k in ks] for t in ts], protetor, .0025, espelho=False)
        for i in range(5):
            for t in (-.3, .3):
                k, n = .24 + i * .12, fora * cos(t) + lado * sen(t)
                m.caixa(a + d * L * k + n * (r + .0104), (.0016, .030, .007), "PretoFosco", .0006, (math.atan2(d[2], d[1]), 0, 0), seg=1)
        for k in (.17, .80):
            m.parafuso(a + d * L * k + fora * (r + .012), .0055, tuple(fora))
    ponteiras_da_oficina(m, a, d, L, r)


def ponteiras_da_oficina(m, a, d, L, r):
    """As duas trocas da oficina, no mesmo encaixe: esportiva curta de carbono e só o cano. Nascem escondidas no jogo."""
    C, r = max(L * .66, .24), max(r * .95, .042)
    m.grupo("PonteiraEsportiva")
    m.torno([(.022, -.055), (.026, -.045), (r * .70, .0), (r * .98, .035), (r, .045), (r, .05)], a, "Titanio", 40, d)
    m.torno([(r, .048), (r, C - .05)], a, "PretoBrilho", 40, d)
    m.torno([(r, C - .052), (r * 1.03, C - .048), (r * .97, C - .010), (r * .72, C), (r * .66, C - .002), (r * .60, C - .06), (0, C - .06)], a, "Titanio", 40, d)
    m.torno([(r + .0002, .058), (r + .003, .060), (r + .003, .074), (r + .0002, .076)], a, "Aluminio", 40, d)
    m.grupo("Cano")
    p = [a - d * .055, a + d * .06, a + d * .17 + np.array([.004, 0, .004]), a + d * .27 + np.array([.012, 0, .020])]
    m.tubo(p, .0215, "Aco", 24)
    fim = np.array(p[-1]) - np.array(p[-2]); fim /= np.linalg.norm(fim)
    m.torno([(.0215, -.012), (.0245, -.010), (.0245, .010), (.0225, .012), (.0185, .010), (.0180, -.06), (0, -.06)], p[-1], "Cromado", 28, fim)
    m.torno([(.0215, .0), (.027, .002), (.027, .016), (.0215, .018)], a, "Aluminio", 24, d)
    m.grupo("Quadro")


def turbina(m, onde, lado=1):
    """Turbo pendurado no coletor: caracol quente, caracol frio e a boca de admissão. Nasce escondido no jogo."""
    m.grupo("Turbo")
    o = np.array(onde, float)
    for x, R, material in ((0, .040, "Fundido"), (.062 * lado, .046, "Aluminio")):
        t = np.linspace(-.5, 2 * pi * .95, 26)
        m.tubo([o + [x, R * cos(w), R * sen(w)] for w in t], .02, material, 16, False, raios=list(np.linspace(.010, .023, 26)))
        fim = o + [x, R * cos(t[-1]), R * sen(t[-1])]
        m.tubo([fim, fim + [0, .012, .035], fim + [0, .010, .075]], .022, material, 16)
        m.torno([(0, -.014), (R, -.014), (R, .014), (0, .014)], o + [x, 0, 0], material, 28)
    m.torno([(.022, .0), (.022, .062)], o, "Aco", 24, (lado, 0, 0))
    m.torno([(.030, .075), (.032, .095), (.037, .105), (.034, .106), (.026, .085), (0, .080)], o, "Aluminio", 28, (lado, 0, 0))
    m.torno([(0, .080), (.008, .082), (.005, .098), (0, .100)], o, "Aco", 16, (lado, 0, 0))
    m.grupo("Quadro")


def quatro_em_linha(m, y, z, inclina, larg=.40, tampa="Fundido", cor="MotorEscuro", altura=1.0):
    """Quatro cilindros. Devolve as quatro saídas de escape."""
    m.grupo("Motor")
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
    # Junta das carcaças, bomba d'água, tampa do pinhão, cárter com aletas e nervuras.
    m.caixa((0, y - .06, z - .012), (larg * .80, .30, .006), "PretoFosco", .002)
    for i in range(9):
        m.caixa(((i / 8 - .5) * larg * .5, y - .045, z - .125), (.005, .16, .035), cor, .002, seg=1)
    x0 = l2 * .72
    m.torno([(.060, x0 - .02), (.062, x0 + .012), (.052, x0 + .024), (0, x0 + .026)], (0, y - .165, z + .012), "PretoFosco", 30, (-1, 0, 0))
    for i in range(4):
        a = i / 4 * 2 * pi + .4
        m.parafuso((-x0 - .014, y - .165 + .054 * cos(a), z + .012 + .054 * sen(a)), .005, (-1, 0, 0))
    m.torno([(.034, x0 - .02), (.034, x0 + .02), (.026, x0 + .032), (0, x0 + .034)], (0, y - .075, z - .062), "Fundido", 24, (-1, 0, 0))
    m.torno([(.014, x0 + .01), (.014, x0 + .052), (.0165, x0 + .054), (.0165, x0 + .060)], (0, y - .075, z - .062), "PretoFosco", 18, (-1, 0, 0))
    m.torno([(.014, 0), (.014, .010), (.010, .012), (0, .012)], (l2 * .86 + .02, y - .10, z + .095), "PretoFosco", 14, (1, 0, .4))
    m.torno([(.017, 0), (.017, .010), (.0135, .011), (.0135, .006), (0, .006)], (l2 * .74, y - .12, z - .075), "Aluminio", 20, (1, 0, 0))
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
    for i in range(5):
        for k in (-1, 1):
            m.parafuso(o + u * .243 * altura + v * k * .062 + [(i - 2) * larg * .19, 0, 0], .0048, u)
    m.caixa(o + u * .19 * altura + [-larg * .455, 0, 0], (.016, .10, .07), tampa, .008, g)
    for a in range(4):
        m.parafuso(o + u * (.19 + (.024 if a < 2 else -.024)) * altura + v * (.036 if a % 2 else -.036) + [-larg * .455 - .009, 0, 0], .0045, (-1, 0, 0))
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
        m.tubo([q, q - v * .05 + u * .02, q - v * .08 + u * .06], .02, "PretoFosco", 14)
        m.torno([(.021, -.004), (.0235, -.003), (.0235, .003), (.021, .004)], q - v * .012, "Aco", 18, v)
        for k in (-1, 1):
            m.tubo([p + [k * .027, 0, 0], p + v * .016 + [k * .027, 0, 0]], .003, "Aco", 7, False)
            m.torno([(0, .012), (.0058, .012), (.0058, .005)], p + [k * .027, 0, 0], "Aco", 6, v)
        mangueira(m, [c + u * .015, c + u * .03 - v * .02, c + u * .02 - v * .09], .0036)
        m.quente.append((p, .42))
    m.grupo("Quadro")
    return saidas


def radiador(m, y, z, larg, alt, giro=-.2):
    """Colmeia com tubos e aletas, caixas laterais, tampa e ventoinha."""
    m.grupo("Quadro")
    c, s = cos(giro), sen(giro)
    em = lambda x, dy, t: (x, y + dy * c - t * s, z + t * c + dy * s)
    g = (giro, 0, 0)
    m.caixa(em(0, 0, 0), (larg, .024, alt), "PretoFosco", .003, g, seg=1)
    n = int(alt / .0095)
    for i in range(n):
        t = -alt / 2 + .010 + (alt - .020) * i / (n - 1)
        m.caixa(em(0, .013, t), (larg * .94, .004, .0022), "Fundido", 0, g)
    q = int(larg / .011)
    for i in range(q):
        m.caixa(em((i / (q - 1) - .5) * larg * .92, .0122, 0), (.0012, .003, alt * .94), "Aluminio", 0, g)
    m.caixa(em(larg / 2 + .012, 0, 0), (.030, .034, alt * .98), "Fundido", .010, g, True, seg=3)
    for t in (-1, 1):
        m.caixa(em(0, 0, t * (alt / 2 + .004)), (larg * .98, .032, .010), "PretoFosco", .003, g)
    m.torno([(.018, 0), (.018, .008), (.013, .012), (0, .012)], em(larg / 2 + .012, 0, alt / 2), "Aluminio", 18, (0, -s, c))
    m.torno([(alt * .38, 0), (alt * .40, -.004), (alt * .40, -.026), (alt * .36, -.028)], em(0, -.012, 0), "PretoFosco", 30, (0, c, s))
    m.torno([(0, -.03), (.022, -.03), (.022, -.045), (0, -.045)], em(0, -.012, 0), "PretoFosco", 18, (0, c, s))


def banco(m, secoes, material="Banco", vivo=None, gomos=()):
    """secoes: (y, z do topo, meia largura, espessura). gomos: trechos (de, até) em y com costura em relevo."""
    corpo = m.corpo([(y, [(0, z), (l * .60, z - .002), (l * .90, z - e * .16), (l, z - e * .42), (l * .95, z - e * .95), (l * .7, z - e), (0, z - e)]) for y, z, l, e in secoes], material, (4,), (), .018, 40)
    n = 6
    ys = [s[0] for s in secoes]
    v = lambda y: float(np.interp(-y, [-k for k in ys], range(len(ys))))
    p = lambda u, k: corpo.pontos([(n - u, k)])[0][0] + corpo.pontos([(n - u, k)])[1][0] * .0008
    # Costura dupla no ombro do banco.
    for u in (2.0, 2.16):
        m.tubo([p(u, k) for k in np.linspace(.35, len(ys) - 1.35, 40)], .0012, vivo or "Borracha", 5, False, True)
    for a, b in gomos:
        for y in np.arange(a, b, -.032):
            m.tubo([p(u, v(y)) * [l, 1, 1] for l, us in ((-1, (1.9, 1.4, .8, .3)), (1, (.02, .3, .8, 1.4, 1.9))) for u in us], .0016, "Borracha", 5, True, por=2)
    return corpo


def lanterna(m, y, z, larg, alt, giro=0):
    """Lanterna curva com moldura e gomos."""
    a, b = larg / 2, alt / 2
    def linha(k, v, dy):
        return [(a * k * u, y - .026 + dy + .022 * abs(u) ** 2.4, z + b * k * v * (1 - .22 * abs(u) ** 3) + (y - dy) * 0) for u in np.linspace(-1, 1, 15)]
    m.malha(m._grade(np.array([linha(1, v, .006 * v * v) for v in np.linspace(-1, 1, 7)])), "Lanterna", 50)
    for v in (-.5, 0, .5):
        m.tubo([(p[0], p[1] - .0004, p[2]) for p in linha(.94, v, .006 * v * v)], .0011, "Refletor", 4, False)
    m.tubo(linha(1.03, 1.06, .006) + linha(1.03, -1.06, .006)[::-1] + linha(1.03, 1.06, .006)[:1], .0035, "PretoFosco", 6, False)
    m.caixa((0, y + .012, z), (larg * .95, .05, alt * .92), "PretoFosco", .01)


def farol(m, y, z, a, b, prof=.12, quadrado=2.6, giro=0, x=0, cai=0, cunha=0):
    """Farol: moldura, refletor facetado, lâmpada, guia de luz e lente. a, b: meia largura e meia altura.
    x: distância do centro (faz o par). cai: quanto a borda de fora sobe e recua. cunha: estreita embaixo."""
    par = x > 0
    N = 48
    t = np.linspace(0, 2 * pi, N, endpoint=False)
    def anel(k, yy, onda=0.0):
        q = []
        for i, u in enumerate(t):
            kk = k * (1 + onda * (1 if i % 4 < 2 else -1))
            X = a * kk * np.sign(cos(u)) * abs(cos(u)) ** (2 / quadrado)
            Z = b * kk * np.sign(sen(u)) * abs(sen(u)) ** (2 / quadrado)
            X *= 1 + cunha * Z / b
            q.append((X + x, y + yy * cos(giro) - Z * sen(giro) - abs(cai) * X * .9, z + Z * cos(giro) + yy * sen(giro) + cai * X))
        return q
    m.malha(m._grade(np.array([anel(.965, .001), anel(.985, .006), anel(1.05, .006), anel(1.075, .001), anel(1.07, -.012), anel(1.0, -prof * .45), anel(.6, -prof * .95), anel(.05, -prof)]), True), "PretoBrilho", 40, par)
    m.malha(m._grade(np.array([anel(.965, .001), anel(.93, -.016), anel(.78, -prof * .42, .012), anel(.5, -prof * .68, .02), anel(.2, -prof * .8), anel(.02, -prof * .82)]), True), "Refletor", 16, par)
    m.malha(m._grade(np.array([anel(.93, -.004), anel(.885, -.002), anel(.86, -.006)]), True), "Farol", 60, par)
    m.torno([(0, .034), (.010, .030), (.0135, .018), (.0135, 0), (.018, -.002)], (x, y - prof * .7, z), "Farol", 18, (0, 1, 0), espelho=par)
    if b > .035:
        m.torno([(.020, .0), (.021, .010), (.012, .016), (0, .018)], (x, y - prof * .38, z), "Aco", 20, (0, 1, 0), espelho=par)
    m.malha(m._grade(np.array([anel(.985, .003), anel(.9, .012), anel(.6, .020), anel(.3, .024), anel(.01, .025)]), True), "Lente", 60, par)
    m.marco("LuzFarol", (0, y + .04, z), "Direcao")


def carcaca(m, aneis, material, espelho=False, quina=26, N=56, esp=.003):
    """Concha em anéis (y, z, meia largura, altura de cima, altura de baixo, quadrado, recuo em cima, recuo embaixo)."""
    t = np.linspace(0, 2 * pi, N, endpoint=False)
    G = []
    for y, z, a, c, b, q, rc, rb in aneis:
        X = a * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / q)
        s = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / q)
        Z = np.where(s > 0, s * c, s * b)
        G.append(np.stack([X, y + np.where(s > 0, s * rc, -s * rb), z + Z], 1))
    G = np.array(G)
    bm = m._grade(catmull(G, (len(G) - 1) * 4 + 1), True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=esp)
    m.malha(bm, material, quina, espelho)


def para_lama(m, c, raio, larg, a0, a1, material, queda=.02, pai=None):
    """Arco sobre a roda, de a0 (frente) a a1 (trás), em rad: dorso, vinco e saia."""
    ang = np.linspace(a0, a1, 11)
    t = np.linspace(-1, 1, 11)
    aperto = 1 - .30 * np.abs(t) ** 3
    curvas = [[(k * larg * w, c[1] + (raio - queda * d) * cos(a), c[2] + (raio - queda * d) * sen(a)) for a, w in zip(ang, aperto)] for k, d in ((0, 0), (.36, .06), (.70, .30), (.94, .95), (1, 1.7))]
    m.painel([l * np.array([-1, 1, 1]) for l in np.array(curvas)[:0:-1]] + curvas, material, .003, vv=(2, 6), espelho=False)


def tampa(m, onde, r):
    e = (0, -.12, 1)
    m.torno([(r * 1.28, -.002), (r * 1.28, .003), (r * 1.2, .005), (r * 1.04, .005), (r * 1.02, .002), (r, .002), (r, .008), (r * .9, .011), (r * .35, .012), (r * .3, .010), (0, .010)], onde, "Aluminio", 40, e)
    for i in range(6):
        a = i / 6 * 2 * pi
        m.torno([(.0036, 0), (.0036, .0025), (.002, .003), (0, .0015)], (onde[0] + r * 1.13 * cos(a), onde[1] + r * 1.13 * sen(a), onde[2] + .005 + r * 1.13 * sen(a) * .12), "PretoFosco", 10, e)
    m.caixa((onde[0], onde[1], onde[2] + .0125), (r * .34, r * .8, .004), "Aco", .0015, (.12, 0, .3))
    m.caixa((onde[0], onde[1], onde[2] + .0148), (.0016, .009, .001), "PretoFosco", 0, (.12, 0, .3))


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


def corrente_capa(m, x, y0, y1, z0, z1, material="Plastico"):
    """Protetor de cima da corrente, preso na balança."""
    m.grupo("Balanca")
    ys = np.linspace(y0, y1, 5)
    zs = z0 + (z1 - z0) * np.linspace(0, 1, 5) + .012 * np.sin(np.linspace(0, pi, 5))
    m.painel([[(x + a, yy, zz + b) for yy, zz in zip(ys, zs)] for a, b in ((.016, -.004), (.014, .008), (-.014, .008), (-.018, -.034))], material, .003, vv=(1, 2), espelho=False)
    for k in (1, 3):
        m.parafuso((x - .019, ys[k], zs[k] - .015), .005, (-1, 0, 0))


def cavalete(m, a, b):
    m.grupo("Quadro")
    a, b = np.array(a), np.array(b)
    # Recolhido: deitado para trás.
    c = a + [-.01, -np.linalg.norm(b - a) * .95, -.02]
    m.tubo([a, (a + c) / 2 + [-.012, 0, -.006], c], .009, "PretoFosco", 8)
    m.caixa(c, (.03, .045, .008), "PretoFosco", .003)


def visor(m, mesa, sobe, avanco, formas, borda=.007, fundo=.032, giro=.75):
    """Carcaça do painel com o contorno da união das formas: círculo (x, y, raio) ou polígono convexo [(x, y)...].
    O mostrador é desenhado pelo jogo (motos/painel_real.gd) no marco Tela, com as mesmas medidas."""
    m.grupo("Direcao")
    n, cima = np.array([0, -sen(giro), cos(giro)]), np.array([0, cos(giro), sen(giro)])
    c = np.array(mesa) + [0, avanco, sobe]
    ang = np.linspace(0, 2 * pi, 144, endpoint=False)
    longe = np.zeros(144)
    for fo in formas:
        if len(fo) == 3 and np.isscalar(fo[0]):
            t = np.linspace(0, 2 * pi, 90, endpoint=False)
            fo = np.stack([fo[0] + fo[2] * np.cos(t), fo[1] + fo[2] * np.sin(t)], 1)
        fo = np.array(fo, float)
        for a, b in zip(fo, np.roll(fo, -1, 0)):
            e = b - a
            for k, w in enumerate(ang):
                d = np.array([cos(w), sen(w)])
                det = e[0] * d[1] - d[0] * e[1]
                if abs(det) < 1e-12:
                    continue
                r, u = (e[0] * a[1] - a[0] * e[1]) / det, (d[0] * a[1] - a[0] * d[1]) / det
                if r > 0 and -1e-6 <= u <= 1 + 1e-6:
                    longe[k] = max(longe[k], r)
    xy = np.stack([longe * np.cos(ang), longe * np.sin(ang)], 1)
    tg = np.roll(xy, -1, 0) - np.roll(xy, 1, 0)
    fora = np.stack([tg[:, 1], -tg[:, 0]], 1) / np.linalg.norm(tg, axis=1)[:, None]
    def anel(off, h, escala=1):
        q = (xy + fora * off) * escala
        return c + q[:, :1] * [1, 0, 0] + q[:, 1:] * cima + n * h
    m.malha(m._grade(np.array([anel(-.0005, .0), anel(-.0002, .0050), anel(.0025, .0068), anel(borda - .001, .0058), anel(borda, .0035), anel(borda, -.006), anel(borda - .005, -fundo * .7), anel(0, -fundo, .85), anel(0, -fundo, .02)]), True), "PretoFosco", 32)
    m.malha(m._grade(np.array([anel(0, .0006), anel(0, .0006, .02)]), True), "Tela", 32)
    for l in (-1, 1):
        m.tubo([c + [l * .03, 0, 0] - n * fundo * .9, np.array(mesa) + [l * .03, .012, .0]], .007, "PretoFosco", 8, False)
    m.marco("Tela", c + n * .0014, "Direcao")


def chanfrado(l, a, topo, baixo):
    """Retângulo de cantos cortados para o visor."""
    l, a = l / 2, a / 2
    return [(-l, -a + baixo), (-l, a - topo), (-l + topo, a), (l - topo, a), (l, a - topo), (l, -a + baixo), (l - baixo, -a), (-l + baixo, -a)]