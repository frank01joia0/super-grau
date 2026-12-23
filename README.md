# Super Grau

Jogo de moto brasileiro, 3D e multiplayer, para Android, Windows e Linux. Feito em Godot 4.8. Versão 3.0.

![Menu inicial](docs/telas/menu.png)

| | |
|---|---|
| ![Raspadão na avenida](docs/telas/grau.png) | ![Controles na tela](docs/telas/toque.png) |

| | |
|---|---|
| ![Entregas](docs/telas/entregas.png) | ![Rodovia em volta do mapa](docs/telas/rodovia.png) |
| ![Oficina com o rolo](docs/telas/oficina.png) | ![Primeira pessoa](docs/telas/painel.png) |

- Física própria de embreagem, grau e RL, com quatro motos e três níveis de ajuda. O peso de cada moto aparece ao deitar, ao empurrar e no tombo.
- Cidade brasileira com avenida, estrada de terra, área de manobras e uma rodovia em volta.
- Primeira pessoa com o painel de cada moto funcionando como o de verdade: velocidade, giro, marcha, setas, relógio,
  hodômetro e combustível. O piloto torce o acelerador, puxa as manetes e usa os pedais.
- Oficina com troca de motor, turbo, escapamento (até só o cano), remap, relação, suspensão, pneus, neon e um rolo que
  mede a potência na roda.
- Botões que fazem grau e RL sozinhos, raspadão com faísca e ré com os pés.
- Borrachão, zerinho e manobras com o corpo: sem a mão, pé no chão e perna cruzada.
- Entregas pela cidade, com prazo, dinheiro e gorjeta, e um minimapa.
- Passeio, treino, corrida, disputa de manobras, entregas e tutorial.
- Salas de 2 a 8 jogadores, no Wi-Fi ou por um servidor próprio, com celular e PC juntos.

## Instalar

Baixe em [Releases](https://github.com/frank01joia0/super-grau/releases/latest).

| Sistema | Arquivo | Como |
|---|---|---|
| Android 7 ou mais novo, 64 bits | `super-grau.apk` | copie para o celular, abra e autorize a instalação |
| Windows 10 ou 11, 64 bits | `super-grau-windows.zip` | extraia e abra `super-grau.exe` |
| Linux de 64 bits | `super-grau-linux.tar.gz` | extraia e abra `super-grau.x86_64` |

- **Android:** quem tinha uma versão até a 0.9 precisa desinstalá-la antes, porque a assinatura mudou. Isso apaga
  recordes e opções. Da 1.0 em diante, atualizar é só instalar por cima.
- **Windows:** o programa não tem assinatura paga, então o Windows pode avisar "O Windows protegeu o computador":
  *Mais informações* → *Executar assim mesmo*. Para criar sala no Wi-Fi, libere o acesso quando o firewall perguntar.

Com o celular no USB e a depuração ligada, também serve:

```bash
adb install -r super-grau.apk
```

### No celular

Na tela: alavanca à esquerda (lados viram, cima e baixo movem o corpo), gás e freio dianteiro à
direita, freio traseiro e embreagem à esquerda. Gás, freios e embreagem são
botões: segurar aumenta a força aos poucos, soltar alivia. Os botões + e − de marcha só aparecem no
semiautomático. **GRAU** e **RL** fazem a manobra sozinhos; **RÉ** e **ZERINHO** aparecem com a moto quase
parada, e **ESTILO** durante o grau.
Na pausa, em *Controles*, dá para virar por duas setas ou inclinando o aparelho, inverter o lado dos freios, desligar a vibração. Em *Botões na tela*, arraste cada botão para onde quiser e mude o tamanho dele (50% a 220%).

## Controles padrão

| Ação | Teclado | Controle |
|---|---|---|
| Acelerador | W | RT / R2 |
| Freio dianteiro | S | LT / L2 |
| Freio traseiro | Espaço | A / ✕ |
| Virar | A e D | Analógico esquerdo |
| Corpo à frente / atrás | Setas ↑ / ↓ | Analógico esquerdo ↑ / ↓ |
| Embreagem | Shift | Analógico direito para baixo |
| Fazer grau (segurar) | G | Analógico direito ← |
| Fazer RL (segurar) | V | Analógico direito → |
| Ré com os pés (segurar) | B | Apertar o analógico esquerdo |
| Borrachão e zerinho (segurar) | N | Apertar o analógico direito |
| Manobra com o corpo no grau (segurar) | J | Analógico direito para cima |
| Subir / descer marcha | E / Q | RB / LB |
| Partida (segurar) | F | Y / △ |
| Modo do câmbio | M | Direcional ↑ |
| Ajuda de equilíbrio | H | Direcional ↓ |
| Trocar de moto | T | Direcional → |
| Câmera (atrás, primeira pessoa, de lado) | C | Direcional ← |
| Seta esquerda / direita (apaga sozinha depois da curva) | Z / X | X / B (□ / ○) |
| Voltar (em pé: ao início ou ao último portão; caído: ali mesmo) | R | Select |
| Pausa e troca de teclas | Esc | Start |

## Modos de jogo

O jogo abre no menu, com a moto escolhida ao lado.

| Modo | Como é |
|---|---|
| Passeio livre | a cidade toda, sem tempo |
| Treino de grau e RL | oito metas na área de manobras; as cumpridas ficam salvas |
| Corrida | 18 portões: avenida, estrada de terra e chegada na cidade; guarda o melhor tempo de cada moto |
| Disputa de manobras | 2 minutos para somar pontos de grau e RL; guarda o melhor de cada moto |
| Entregas | pegar o pedido na loja e levar ao cliente antes do prazo; o dinheiro fica salvo |
| Tutorial | sete passos de embreagem, grau e RL, na Savana 300 com ajuda de iniciante |

Passeio, corrida e disputa também existem em sala: o dono escolhe o modo antes de começar. Na corrida,
depois do primeiro a chegar, os outros têm 45 segundos.

### Entregas

Siga o ponto amarelo do minimapa e pare na coluna de luz, primeiro na loja e depois no cliente. O valor e o prazo
crescem com a distância. Cada queda com o pedido tira 25% do valor, e as manobras no caminho viram gorjeta, até dobrar o
valor. Por enquanto o dinheiro só acumula. Este modo é para jogar sozinho.

O minimapa aparece em todos os modos, com a frente da moto para cima: ruas claras, estrada de terra marrom, os
outros jogadores em azul e o próximo destino ou portão em amarelo.

## Vídeo

Na pausa ou em *Opções*:

- **Qualidade** baixa, média ou alta: resolução do 3D, sombras, distância do detalhe e partículas. Começa em
  média no celular e em alta no PC.
- **FPS:** 30, 60 ou sem limite. A física é a mesma em qualquer um.
- **Vídeo compatível:** usa OpenGL, para aparelho antigo em que a imagem falha. Vale ao reabrir o jogo.
  Sem Vulkan, o jogo já faz essa troca sozinho.

## Modos de câmbio

- **Automático** (padrão): só acelerar e frear. Não troca de marcha com a frente no ar.
- **Semiautomático:** você troca as marchas; a embreagem é automática.
  A ordem é 1-N-2-3-4-5; andando, o neutro é pulado.

Nos dois, segurar a embreagem com gás e soltar dá o tranco que levanta a frente.

## Motos

| Moto | 0 a 80 km/h | Final | Como empina |
|---|---|---|---|
| Brio 150 | 8,9 s | 120 km/h | só com embreagem |
| Savana 300 | 5,5 s | 146 km/h | no gás com o corpo atrás; melhor na terra |
| Naja 600 | 3,2 s | 204 km/h | só com embreagem; estável |
| Raio 1000 | 2,8 s | 269 km/h | só no gás; troca rápida e embreagem deslizante |

Medidas do teste automático, com câmbio automático. A velocidade de cada uma se
acerta em `impulso`, no arquivo `.tres` dela em `motos/`. A cor é escolhida no menu inicial, por moto, e os
outros a veem na sala. Os nomes são fictícios e ficam em [motos/nomes.cfg](motos/nomes.cfg).

## Oficina

No menu inicial, em *Oficina*. As peças são de graça, ficam salvas por moto e os outros as veem na sala.

- **Motor:** troca pelo de outra moto, com câmbio e escape; kit de cilindrada, comando, turbo, filtro e escapamento
  (ponteira esportiva, completo de titânio ou só o cano).
- **Remap:** mistura em baixa, média e alta, corte de giro e pipoco. Cada motor tem um ponto certo, que sobe com filtro,
  comando e escape mais abertos. Passando dele, a moto perde força.
- **Ciclística:** relação, quickshifter, embreagem deslizante, freios, suspensão, pneus e alívio de peso.
- **Visual:** retrovisores, cor das rodas, farol e neon.
- **Rolo:** puxa a moto até o corte e desenha potência e torque, com a puxada anterior apagada atrás.

O tutorial usa sempre a moto original. Os recordes valem para a moto como ela estiver.

## Multiplayer

De 2 a 8 jogadores, celular e PC na mesma sala. Fica no menu inicial e na pausa.

- **Mesma rede Wi-Fi:** um toca em *Criar sala*; os outros veem a sala na lista e tocam nela. Se não
  aparecer, digite o endereço mostrado na tela de quem criou. A sala acaba se quem criou sair ou
  minimizar o jogo por muito tempo.
- **Pela internet:** precisa do servidor abaixo ligado. Um toca em *Criar sala no servidor* e passa o
  código de 5 letras; os outros digitam só o código. O endereço do servidor
  é digitado na mesma tela e fica salvo. Este projeto não oferece um servidor público.
- O dono escolhe o modo, liga ou desliga a batida entre motos e começa a partida. Dá para entrar no meio.
- Quem perde a conexão volta sozinho à mesma vaga, com os pontos, em até 1 minuto.
- Com um menu aberto em sala, o jogo continua e a moto fica sem comando.

### Servidor

```bash
./build/super-grau-servidor.x86_64 --headless -- --porta=24680
```

Um só arquivo, para Linux de 64 bits, sem placa de vídeo. Libere a porta **24680/UDP** no firewall e, se
ele estiver em casa, redirecione-a no roteador. A sala do Wi-Fi usa também a 24681/UDP, para a busca.
Em outra porta, o jogador digita `endereço:porta`.

Para deixá-lo sempre ligado em um Debian 12 ou mais novo, copie `build/super-grau-servidor.tar.gz` para lá e instale:

```bash
mkdir -p super-grau && tar -xzf super-grau-servidor.tar.gz -C super-grau && sudo bash super-grau/instalar.sh
```

O registro fica em `journalctl -u super-grau`. Para atualizar, repita com o pacote novo: jogo e servidor
precisam ter a mesma `VERSAO` de `rede/salas.gd`. Para remover:
`sudo systemctl disable --now super-grau`, depois apague `/opt/super-grau` e `/etc/systemd/system/super-grau.service`.

## Cidade

A largada é na avenida de Serra Clara. Seguindo em frente:

- **Centro:** paralelepípedo, comércio, praça com igreja (à esquerda), posto, campinho e quebra-molas.
- **Portal:** saída da cidade, com mais 850 m de avenida até a rodovia.
- **Estrada de terra:** entrada à esquerda logo depois do portal; tem costelas e saltos.
- **Área de manobras:** portão amarelo à direita, uns 130 m depois do portal; tem corredor de grau
  marcado a cada 10 m, círculos, cones e rampas.
- **Rodovia:** 4,5 km em volta de todo o mapa, com três faixas e acostamento para cada lado. Entra-se pelas duas pontas da
  avenida ou pela última rua da cidade, que passa por uma vila de cada lado. Há um posto na esquina sul.

## Grau e RL

O jeito fácil é segurar um botão:

- **Fazer grau:** funciona até com a moto parada, e segura o ângulo enquanto você acelera e faz curva. Soltar pousa macio.
- **Fazer RL:** precisa de embalo, acima de 15 km/h.
- **Raspadão:** no botão de grau, puxe o corpo para trás. A barra da rabeta encosta no asfalto, solta faísca e vale o
  triplo dos pontos. Depois de 3 segundos raspando, você cai: solte o corpo antes.
- No RL, jogar o corpo para a frente capota.
- **Borrachão e zerinho:** com a moto parada, segure o botão para queimar o pneu; vire o guidão e ela roda. Cada volta
  vale 60 pontos, mais 10 por segundo.
- **Manobra com o corpo:** no meio do grau, segure o botão. Cada aperto faz a próxima: sem a mão (x1,5), pé no chão
  (x1,75) e perna cruzada (x2). A moto balança cada vez mais e em 4 segundos você cai: solte antes.

Do jeito manual:

- **Grau:** aperte a embreagem, acelere e puxe o corpo para trás. Com o giro alto, solte a
  embreagem. Suba até a zona verde e equilibre no acelerador; o freio traseiro baixa a frente.
  Funciona nos dois modos de câmbio.
- **RL:** a uns 50 km/h, leve o corpo à frente e aperte o freio dianteiro. Alivie para baixar.
- **Ajuda:** *iniciante* só deixa empinar se você puxar o corpo; alivia o gás ou o freio antes do ponto de equilíbrio e segura a moto;
  *normal* só deixa o movimento mais lento; *desligada* é física pura.
- **Pontos:** ângulo, tempo e velocidade. Curva no grau vale 50% a mais, troca de marcha vale 50
  pontos e pouso limpo no RL vale 50% a mais. Cair perde a manobra.

## Desenvolver

Com o Godot 4.8 instalado, na pasta do projeto (o primeiro comando só na primeira vez):

```bash
godot --path . --import
```

```bash
godot --path .
```

### Cópia particular

Um arquivo `local.cfg` na raiz, que o git ignora, preenche o servidor e troca os nomes das motos nas versões que você
gerar. Quem recebe o jogo consegue ler o endereço, então só passe essa versão a quem pode usar o servidor.

```ini
[rede]
servidor="meu.servidor:24680"

[cg_150]
nome="Outro nome"
logo="LOGO"
```

### Gerar as versões finais

```bash
GODOT=godot CHAVE=../chaves ferramentas/exportar.sh
```

Gera Android, Windows, Linux e o servidor em `build/`. Precisa de `zip`, dos modelos de exportação do Godot 4.8 e, para
o APK, de Java 17 e do Android SDK (build-tools 36.1.0 e platform 36), com os caminhos nas configurações do editor.
A cada versão nova, aumente `config/version` em `project.godot` e `version/code` em `export_presets.cfg`.

**Guarde uma cópia da pasta da chave** (`super-grau.keystore` e `senha.txt`) fora deste computador. Ela não vai para o
git. Sem ela não dá para atualizar o jogo em quem já instalou: só desinstalando. Para criar outra:

```bash
mkdir -p ../chaves && openssl rand -hex 24 > ../chaves/senha.txt && keytool -genkeypair -keystore ../chaves/super-grau.keystore -storetype PKCS12 -alias super-grau -keyalg RSA -keysize 3072 -validity 10950 -dname "CN=Super Grau" -storepass:file ../chaves/senha.txt
```

### Testes

```bash
GODOT=godot tests/rodar.sh
GODOT=godot python3 tests/rede.py   # 4 jogos de verdade, 150 ms e 2% de perda
```

Veja também [a arquitetura](docs/ARQUITETURA.md) e [os créditos](CREDITS.md).

## Licença

Copyright (C) 2026 frank01joia0

O Super Grau é software livre: você pode redistribuí-lo e modificá-lo sob os termos da
[GNU General Public License versão 3](LICENSE), publicada pela Free Software Foundation. Ele é distribuído na esperança
de ser útil, mas **sem nenhuma garantia**.

Modelos, texturas, sons e fonte de terceiros mantêm a licença de origem, listada em [CREDITS.md](CREDITS.md). O jogo não
tem relação com fabricantes de motos.
