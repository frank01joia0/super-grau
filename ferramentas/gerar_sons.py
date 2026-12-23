#!/usr/bin/env python3
"""Monta os sons do jogo em sons/ a partir de gravações reais (CC0, ver CREDITS.md).

Uso: python3 ferramentas/gerar_sons.py   (precisa de numpy e ffmpeg)

Motor: segue o giro da gravação, escolhe um trecho perto de cada giro pedido (giro
subindo = com carga, descendo = sem carga), estica o tempo até o giro ficar constante
e emenda o laço em um número inteiro de ciclos.
"""
import struct
import subprocess
from pathlib import Path

import numpy as np

SR = 32000
AQUI = Path(__file__).resolve().parent
SAIDA = AQUI.parent / "sons"

# gravação: (faixa do giro em Hz, explosões por ciclo de 2 voltas, trecho útil em s)
GRAVACOES = {
    "361407": ((11, 60), 1, (3.8, 56.5)),    # moto de um cilindro
    "510231": ((11, 60), 1, (0.5, 60.5)),    # Yamaha Ténéré 250
    "181161": ((92, 300), 4, (42.0, 128.0)),  # Honda Hornet 600, gravada em cima da moto
    "211668": ((30, 70), 4, (3.0, 11.0)),    # Kawasaki ZX-6R, marcha lenta
    "211667": ((30, 60), 4, (3.0, 17.0)),    # Suzuki Bandit, marcha lenta
}
# giros: precisa ser igual a camadas_som em motos/<id>.tres. eq: (Hz, dB) por faixa.
MOTORES = {
    "cg_150": dict(lenta="361407", fonte="361407", giros=[1400, 2500, 3900, 5800, 8600],
        eq=[(60, -4), (150, 0), (900, 3), (2500, 2), (7000, -4)]),
    "sahara_300": dict(lenta="510231", fonte="510231", giros=[1400, 2500, 3900, 5600, 8400],
        eq=[(60, 5), (150, 3), (500, 0), (2500, -2), (7000, -6)]),
    "xj6": dict(lenta="211667", fonte="181161", giros=[1300, 3400, 5200, 7600, 11000],
        eq=[(70, -8), (150, 0), (600, 3), (2500, 4), (7000, 0)]),
    "s1000rr": dict(lenta="211668", fonte="181161", giros=[1250, 4000, 6500, 9800, 14000],
        eq=[(70, -10), (150, -1), (700, 4), (2500, 8), (6000, 7)]),
}


def ler(numero):
    cru = subprocess.run(["ffmpeg", "-v", "quiet", "-i", AQUI / "gravacoes" / f"{numero}.mp3",
        "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(cru, "<f4").astype(float)


def seguir_giro(x, minimo, maximo):
    """Frequência das explosões ao longo do tempo: melhor pente de harmônicos, sem saltos."""
    janela, passo, total = SR // 4, SR // 25, 65536
    freq = np.geomspace(minimo, maximo, 220)
    escala = np.arange(total // 2 + 1) * SR / total
    pontos = []
    for i in range(0, len(x) - janela, passo):
        espectro = np.log(np.abs(np.fft.rfft(x[i:i + janela] * np.hanning(janela), total)) + 1e-3)
        pontos.append(sum((np.interp(freq * h, escala, espectro) - np.interp(freq * (h - .5), escala, espectro)) * h ** -.3
            for h in range(1, 11)))
    log = np.log(freq)
    salto = 250 * (log[:, None] - log[None]) ** 2
    soma, volta = pontos[0], []
    for p in pontos[1:]:
        q = soma[None] - salto
        volta.append(q.argmax(1))
        soma = p + q.max(1)
    caminho = [soma.argmax()]
    for v in reversed(volta):
        caminho.append(v[caminho[-1]])
    f = freq[np.array(caminho[::-1])]
    f = np.convolve(np.pad(f, 3, "edge"), np.hanning(9)[1:-1] / np.hanning(9).sum(), "valid")
    return (np.arange(len(f)) * passo + janela / 2) / SR, f


def melhor_trecho(t, f, alvo, sentido, dur):
    """Centro do trecho mais perto do alvo. sentido: 1 giro subindo, -1 descendo, 0 firme."""
    lado = max(int(dur / 2 / (t[1] - t[0])), 2)
    melhor, nota = None, 1e9
    for i in range(lado, len(t) - lado):
        pedaco = np.log(f[i - lado:i + lado + 1])
        rampa = (pedaco[-1] - pedaco[0]) / dur
        n = 3 * abs(np.log(f[i] / alvo)) + .4 * abs(rampa)
        if sentido and rampa * sentido < .04:
            n += .8
        n += 25 * np.abs(np.diff(pedaco, 2)).max()  # salto do rastreador
        if n < nota:
            melhor, nota = i, n
    return melhor


def esticar(x, t, f, centro, ciclos, explosoes, giro):
    """Reamostra para giro constante. Devolve ciclos + 2 de sobra para a emenda."""
    fino = np.arange(t[0], t[-1], 1 / SR)
    fase = np.cumsum(np.interp(fino, t, f)) / SR / explosoes
    meio = np.interp(t[centro], fino, fase)
    inicio = np.clip(meio - ciclos / 2 - 1, fase[0], fase[-1] - ciclos - 2)
    por_ciclo = 120 / giro * SR
    onde = np.interp(inicio + np.arange(int((ciclos + 2) * por_ciclo)) / por_ciclo, fase, fino) * SR
    return np.interp(onde, np.arange(len(x)), x), por_ciclo


def equalizar(x, eq):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    ganho = np.interp(np.log(f + 1), np.log([a for a, _ in eq]), [b for _, b in eq])
    corte = (f / 45) ** 4 / (1 + (f / 45) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (ganho / 20) * corte, len(x))


def fechar_laco(x, n, folga):
    """Emenda o fim no começo, procurando o encaixe de fase mais parecido."""
    mistura = folga
    ref = x[:mistura]
    desvio = max(range(-folga // 2, folga // 2, 2),
        key=lambda d: np.dot(ref, x[n + d:n + d + mistura]) / (np.linalg.norm(x[n + d:n + d + mistura]) + 1e-9))
    n += desvio
    s = np.sin(np.linspace(0, np.pi / 2, mistura))
    y = x[:n].copy()
    y[:mistura] = ref * s + x[n:n + mistura] * np.sqrt(1 - s ** 2)
    return y


def nivelar(x, rms):
    j = SR // 6
    env = np.sqrt(np.convolve(np.pad(x ** 2, j, "reflect"), np.ones(2 * j + 1) / (2 * j + 1), "valid"))
    x = x / (env + 1e-6)
    x = np.tanh(x / np.sqrt(np.mean(x ** 2)) * .6)
    return x / np.sqrt(np.mean(x ** 2)) * rms


def gravar(nome, x, laco):
    pico = np.abs(x).max()
    if pico > .97:
        x = x * .97 / pico
    dados = (x * 32767).astype("<i2").tobytes()
    corpo = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16)
    if laco:  # bloco smpl: o Godot lê daqui que o som se repete
        corpo += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 0, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
    corpo += b"data" + struct.pack("<I", len(dados)) + dados
    (SAIDA / f"{nome}.wav").write_bytes(b"RIFF" + struct.pack("<I", 4 + len(corpo)) + b"WAVE" + corpo)


def motores():
    pistas = {}
    for numero, ((baixo, alto), explosoes, (de, ate)) in GRAVACOES.items():
        x = ler(numero)[int(de * SR):int(ate * SR)]
        pistas[numero] = (x, *seguir_giro(x, baixo, alto), explosoes)
    for nome, m in MOTORES.items():
        for i, giro in enumerate(m["giros"]):
            x, t, f, explosoes = pistas[m["lenta"] if i == 0 else m["fonte"]]
            alvo = giro / 120 * explosoes
            for tipo, sentido in (("carga", 1), ("solto", -1)):
                centro = melhor_trecho(t, f, alvo, 0 if i == 0 else sentido, .7)
                ciclos = max(int(round(f[centro] / explosoes * (1.6 if i == 0 else 1.0))), 6)
                y, por_ciclo = esticar(x, t, f, centro, ciclos, explosoes, giro)
                eq = m["eq"] if tipo == "carga" else [(a, b - (6 if a > 2000 else 0)) for a, b in m["eq"]]
                y = nivelar(equalizar(y, eq), .2 if tipo == "carga" else .12)
                y = fechar_laco(y, int(ciclos * por_ciclo), int(por_ciclo))
                gravar(f"{nome}_{tipo}_{giro}", y, True)
                print(f"{nome:11s} {tipo} {giro:6d} rpm <- {t[centro]:5.1f}s a {f[centro] / explosoes * 120:5.0f} rpm, {len(y) / SR:.2f}s")


def faixa(n, rng, baixo, alto):
    """Ruído periódico entre duas frequências."""
    f = np.fft.rfftfreq(n, 1 / SR)
    e = (rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))) / np.sqrt(1 + (f / alto) ** 6)
    e *= (f / baixo) ** 2 / (1 + (f / baixo) ** 2)
    x = np.fft.irfft(e, n)
    return x / np.sqrt(np.mean(x ** 2))


def raspa(rng):
    """Aço arrastando no asfalto: chiado com ressonâncias da barra, falhando em pulos rápidos."""
    n = SR * 2
    x = faixa(n, rng, 1500, 9000)
    f = np.fft.rfftfreq(n, 1 / SR)
    tons = np.fft.rfft(x) * sum(g / (1 + ((f - c) / 60) ** 2) for c, g in [(1850, 3), (3100, 4), (4700, 3), (6900, 2)])
    y = np.fft.irfft(tons, n)
    x = x * .5 + y / np.sqrt(np.mean(y ** 2)) * .6 + faixa(n, rng, 120, 500) * .4
    x *= np.clip(1 + .45 * faixa(n, rng, 8, 30), .25, 2)
    gravar("raspa", x / np.sqrt(np.mean(x ** 2)) * .14, True)


def comuns():
    rng = np.random.default_rng(99)
    rms = lambda x, v: x / np.sqrt(np.mean(x ** 2)) * v
    x = ler("71738")
    gravar("pneu", fechar_laco(nivelar(x[int(6.1 * SR):int(9.0 * SR)], .16), int(2.4 * SR), SR // 4), True)
    x = ler("218301")
    gravar("terra", fechar_laco(nivelar(x[int(12 * SR):int(17.5 * SR)], .16), int(5 * SR), SR // 4), True)
    x = ler("426021")
    forte = max(range(int(1.2 * SR), len(x) - SR // 2, 400), key=lambda i: np.abs(x[i:i + 800]).sum() - 2 * np.abs(x[i - 1600:i]).sum())
    y = x[forte:forte + int(1.1 * SR)].copy()
    y *= np.minimum(np.arange(len(y)) / 60, 1) * np.linspace(1, 0, len(y)) ** 1.2
    gravar("batida", y / np.abs(y).max() * .9, False)
    raspa(rng)
    # Sem gravação livre adequada, estes quatro e `raspa` são sintetizados.
    n = SR * 2
    gravar("vento", rms(faixa(n, rng, 60, 550) * (1 + .25 * faixa(n, rng, .7, 3)), .16), True)
    t = np.arange(SR) / SR
    zunido = sum(np.sin(2 * np.pi * 190 * k * t) / k for k in range(1, 7))
    gravar("partida", rms(zunido * (.55 + .45 * np.sin(2 * np.pi * 9 * t)) + faixa(SR, rng, 400, 3000) * .3, .12), True)

    def golpe(dur, partes, ruido, queda, corte):
        k = np.arange(int(dur * SR)) / SR
        y = sum(a * np.sin(2 * np.pi * f * k) * np.exp(-k / q) for f, a, q in partes)
        y = y + faixa(len(k), rng, 80, corte) * ruido * np.exp(-k / queda)
        y *= np.minimum(k / .001, 1) * np.minimum((k[-1] - k) / .02, 1)
        return y / np.abs(y).max()
    gravar("troca", golpe(.14, [(210, .8, .02), (940, .5, .010), (2300, .3, .006)], .35, .008, 4000) * .5, False)
    gravar("estouro", golpe(.16, [(95, .9, .03), (240, .6, .018)], .8, .016, 2500) * .7, False)


if __name__ == "__main__":
    SAIDA.mkdir(exist_ok=True)
    motores()
    comuns()
