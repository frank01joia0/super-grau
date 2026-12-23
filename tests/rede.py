#!/usr/bin/env python3
"""Jogos completos, em processos separados, na mesma sala. Uso: GODOT=godot python3 tests/rede.py
Com SERVIDOR=build/super-grau-servidor.x86_64, testa o servidor exportado.

1. Servidor dedicado, 4 jogadores, ping de 150 ms (±20) e 2% de perda em cada sentido; depois a rede some por 14 s.
2. Rede local: um hospeda, outro acha a sala pela busca.
"""
import bisect, json, os, random, select, socket, subprocess, sys, tempfile, threading, time, heapq

GODOT = os.environ.get("GODOT", "godot")
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IDA, VARIA, PERDA = 0.075, 0.010, 0.02
falhas = 0


def conferir(nome, passou, detalhe=""):
    global falhas
    falhas += not passou
    print("OK   " if passou else "FALHA", nome, "", detalhe, flush=True)


class RedeRuim(threading.Thread):
    """Repassa UDP entre os jogadores e o servidor com atraso e perda."""

    def __init__(self, porta, destino):
        super().__init__(daemon=True)
        self.frente = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.frente.bind(("127.0.0.1", porta))
        self.destino, self.muda, self.bytes = ("127.0.0.1", destino), False, 0

    def run(self):
        sorte, fila, n, lados, donos = random.Random(1), [], 0, {}, {}
        while True:
            espera = max(0.0, fila[0][0] - time.monotonic()) if fila else 0.05
            for s in select.select([self.frente, *donos], [], [], min(espera, 0.05))[0]:
                try:
                    dados, de = s.recvfrom(4096)
                except OSError:
                    continue
                if s is self.frente:
                    if de not in lados:
                        lados[de] = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                        donos[lados[de]] = de
                    saida, para = lados[de], self.destino
                else:
                    saida, para = self.frente, donos[s]
                self.bytes += len(dados)
                if self.muda or sorte.random() < PERDA:
                    continue
                n += 1
                heapq.heappush(fila, (time.monotonic() + IDA + sorte.uniform(-VARIA, VARIA), n, saida, dados, para))
            while fila and fila[0][0] <= time.monotonic():
                _, _, saida, dados, para = heapq.heappop(fila)
                saida.sendto(dados, para)


def godot(pasta, nome, cena, *args):
    log = open(f"{pasta}/{nome}.log", "w")
    env = dict(os.environ, XDG_DATA_HOME=f"{pasta}/dados_{nome}")
    return subprocess.Popen([GODOT, "--headless", "--audio-driver", "Dummy", "--path", RAIZ, cena, "--", *args],
                            stdout=log, stderr=subprocess.STDOUT, env=env)


def robo(pasta, nome, moto, papel, total, *mais):
    return godot(pasta, nome, "res://tests/robo_rede.tscn", f"nome={nome}", f"moto={moto}", f"papel={papel}",
                 f"total={total}", f"notas={pasta}/{nome}.txt", f"codigo={pasta}/codigo", *mais)


def ler(pasta, nome):
    log = open(f"{pasta}/{nome}.log").read()
    caminhos = {}
    if os.path.exists(f"{pasta}/{nome}.txt"):
        for linha in open(f"{pasta}/{nome}.txt"):
            quem, *n = linha.split()
            caminhos.setdefault(quem, []).append([float(x) for x in n])
    resumo = [json.loads(l[7:]) for l in log.splitlines() if l.startswith("RESUMO ")]
    return log, caminhos, resumo[0] if resumo else None


def erros_no_log(log):
    linhas = log.splitlines()
    return "\n".join("\n".join(linhas[i:i + 3]) for i, l in enumerate(linhas) if l.startswith(("SCRIPT ERROR", "ERROR"))
                     # O robô fecha com os sons tocando.
                     and "still in use at exit" not in l)[:1500]


def comparar(real, visto):
    """Atraso (ms) que melhor encaixa o que foi visto no que aconteceu, e o erro (m) que sobra."""
    tempos = [p[0] for p in real]

    def erros(atraso):
        lista = []
        for p in visto:
            t = p[0] - atraso
            i = bisect.bisect(tempos, t)
            if 0 < i < len(real):
                a, b = real[i - 1], real[i]
                k = (t - a[0]) / max(b[0] - a[0], 0.001)
                lista.append(sum((a[j] + (b[j] - a[j]) * k - p[j]) ** 2 for j in (1, 2, 3)) ** 0.5)
        return sorted(lista) or [9e9]
    atraso = min(range(0, 600, 10), key=lambda a: sum(erros(a)) / len(erros(a)))
    e = erros(atraso)
    return atraso, e[int(len(e) * 0.95)], e[-1]


def avaliar(pasta, nomes, atraso_max):
    tudo = {n: ler(pasta, n) for n in nomes}
    for n, (log, _, resumo) in tudo.items():
        conferir(f"{n} terminou a partida", resumo is not None and not erros_no_log(log), erros_no_log(log) or ("" if resumo else log[-900:]))
    if any(t[2] is None for t in tudo.values()):
        return tudo
    piores = []
    for n in nomes:
        for outro in nomes:
            if outro != n:
                piores.append((*comparar(tudo[outro][1]["eu"], tudo[n][1][outro]), f"{n} vê {outro}"))
    for i, (o_que, limite, unidade) in enumerate((("atraso visto", atraso_max, "ms"), ("erro em 95% do tempo", 0.35, "m"), ("pior erro", 1.5, "m"))):
        pior = max(piores, key=lambda p: p[i])
        conferir(f"{o_que} até {limite} {unidade}", pior[i] <= limite, f"{pior[i]:.2f} {unidade}, {pior[3]}")
    conferir("ninguém foi corrigido à toa", all(t[2]["corrigido"] == 0 for t in tudo.values()), str([t[2]["corrigido"] for t in tudo.values()]))
    placares = [t[2]["pontos"] for t in tudo.values()]
    conferir("todos veem o mesmo placar, com pontos de grau", all(p == placares[0] for p in placares) and max(placares[0].values()) > 50, str(placares[0]))
    for n in nomes:
        meus, dele = tudo[n][2]["meus"], placares[0][n]
        # O servidor vê 30 retratos por segundo: pode perder uma troca de marcha (50 pontos) no último instante do grau.
        conferir(f"pontos de {n} batem com os do servidor", abs(meus - dele) <= max(60, meus * 0.12), f"{meus} e {dele}")
    return tudo


def dedicado(pasta):
    porta = 24700
    if "SERVIDOR" in os.environ:
        servidor = subprocess.Popen([os.path.abspath(os.environ["SERVIDOR"]), "--headless", "--", f"--porta={porta}"], cwd=pasta,
                                    stdout=open(f"{pasta}/servidor.log", "w"), stderr=subprocess.STDOUT, env=dict(os.environ, XDG_DATA_HOME=pasta))
    else:
        servidor = godot(pasta, "servidor", "res://rede/servidor.tscn", f"--porta={porta}")
    ruim = RedeRuim(porta + 1, porta)
    ruim.start()
    onde = f"endereco=127.0.0.1:{porta + 1}"
    motos = dict(Ana="cg_150", Beto="sahara_300", Caio="xj6", Duda="s1000rr")
    robos = [robo(pasta, n, m, "cria" if n == "Ana" else "codigo", 4, onde, "espera=1") for n, m in motos.items()]
    inicio, pronto = time.monotonic(), 0
    try:
        while any(r.poll() is None for r in robos) and time.monotonic() - inicio < 100:
            time.sleep(0.2)
            if not pronto and all("vaga " in open(f"{pasta}/{n}.log").read() for n in motos):
                pronto, antes = time.monotonic(), ruim.bytes
            if pronto and not ruim.muda and pronto + 12.5 < time.monotonic() < pronto + 26.5:
                kb = (ruim.bytes - antes) / 12.5 / 1024
                ruim.muda = True
            elif ruim.muda and time.monotonic() > pronto + 26.5:
                ruim.muda = False
        uso = open(f"/proc/{servidor.pid}/stat").read().split()
        cpu = (int(uso[13]) + int(uso[14])) / os.sysconf("SC_CLK_TCK") / (time.monotonic() - inicio) * 100
    finally:
        for p in (*robos, servidor):
            p.kill()
            p.wait()
    print("== Servidor dedicado, 4 jogadores, ping de 150 ms e 2% de perda")
    tudo = avaliar(pasta, list(motos), 330)
    conferir("a rede caiu por 14 s e todos voltaram à mesma vaga", all("mesma vaga: true" in t[0] for t in tudo.values()))
    conferir("servidor abriu e registrou os 4", open(f"{pasta}/servidor.log").read().count("entrou ") >= 4)
    conferir("servidor sem erros", not erros_no_log(open(f"{pasta}/servidor.log").read()),
             erros_no_log(open(f"{pasta}/servidor.log").read()) or f"{cpu:.0f}% de um núcleo")
    if pronto:
        print(f"      tráfego de cada jogador, ida e volta: {kb / 4:.0f} kB/s; pings {tudo['Ana'][2] and tudo['Ana'][2]['pings']}")


def local(pasta):
    robos = [robo(pasta, "Edu", "cg_150", "anfitriao", 2), robo(pasta, "Fabi", "xj6", "busca", 2)]
    inicio = time.monotonic()
    try:
        while any(r.poll() is None for r in robos) and time.monotonic() - inicio < 60:
            time.sleep(0.2)
    finally:
        for p in robos:
            p.kill()
            p.wait()
    print("== Rede local, achando a sala pela busca")
    tudo = avaliar(pasta, ["Edu", "Fabi"], 160)
    conferir("a busca achou a sala", "achou Edu" in tudo["Fabi"][0])


with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
    partes = [threading.Thread(target=dedicado, args=(a,)), threading.Thread(target=local, args=(b,))]
    for p in partes:
        p.start()
    for p in partes:
        p.join()
print(f"FALHAS REDE REAL: {falhas}")
sys.exit(falhas > 0)
