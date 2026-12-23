# Arquitetura

Godot 4.8, GDScript tipado, um projeto para Android, Windows e Linux.

## Fluxo

```
Teclado / controle / toque ─► jogo.gd ─► Moto (RigidBody3D) ─► visual, som, painel
                                             ▲       │
                                    DadosMoto (.tres) └─► EstadoMoto, enviado pela rede
```

## Decisões

- **A moto só recebe comandos.** `Moto` não lê o teclado. Teclado, toque e testes
  escrevem nas mesmas variáveis (`acelerador`, `freio_dianteiro`...).
- **Arfagem livre, rolagem assistida.** Tração, freio e carga são forças aplicadas no
  ponto de contato de cada pneu. Por isso a transferência de peso, o grau e o RL
  surgem da física. Só o equilíbrio lateral tem um controlador, porque ninguém
  equilibra uma moto de duas rodas pelo teclado.
- **Contato roda-chão próprio.** Um raio por roda, com o contato calculado abaixo do
  cubo. A geometria continua certa com a moto empinada (o `VehicleBody3D` não serve).
- **Passo fixo de 120 Hz** com Jolt e interpolação visual.
- **Velocidade de jogo:** `DadosMoto.impulso` multiplica a tração no centro de massa, só acima de 30 km/h e com a
  frente no chão. Assim a moto anda mais que a real sem mudar o grau.
- **Manobra por botão** (`Moto.manobra`): pede uma velocidade de arfagem até o ângulo e aplica o torque que falta. É a
  única força artificial na arfagem com a ajuda desligada. O raspadão usa o mesmo ângulo em todas as motos
  (`Pontuacao.ANGULO_RASPAR`), para o servidor pontuar igual; a barra da rabeta foi feita para encostar nele.
- **Aderência** = pneu × `friction` do material físico do piso.
- **Moto = arquivo de dados** `DadosMoto`. As quatro motos usam o mesmo código.
- **`TremDeForca`** (motor, embreagem, câmbio, roda) não usa nós e é testado sozinho.
  Embreagem e pneu são atritos com limite: ou andam presos, ou patinam. O tranco
  da embreagem sai dessa conta, sem regra especial. A embreagem é automática; a manete só solta mais.
- **Peso:** a força do piloto é a mesma em toda moto, então a mais pesada demora mais para deitar, para
  levantar a frente pelo botão e para andar de ré. O giro das rodas endurece a direção com a velocidade.
  No tombo, o piloto sai da conta e a moto fica só com o próprio peso.
- **Contra-esterço:** o piloto corrige a guinada sozinho; sem isso, toda derrapada vira rodada.
- **Peso do piloto:** mover o corpo desloca o centro de massa. Na CG, isso decide se há RL e
  se o grau passa do ponto. Ponto de equilíbrio = peso acima do cubo da roda de apoio.
- **Ajudas** (`Moto.Ajuda`) somam amortecimento e aliviam comandos. Desligada, não há nenhuma
  força artificial na arfagem. Rolagem e guinada têm ajuda sempre.
- **`Pontuacao`** não usa nós: o servidor repete a mesma conta com o que recebe.
- **Zerinho** (`Moto._queimar`): segura a frente no lugar, corta a aderência do pneu traseiro para ele patinar e gira a
  moto em volta da frente. A câmera para de seguir o rumo enquanto isso.
- **Manobra com o corpo** (`Moto.Pose`): a física só conta o tempo e balança a moto; o desenho é do `Piloto`, por IK. O
  servidor recebe a pose no byte da marcha.
- **Entregas:** a regra fica em `Entrega`, sem nós; `Partida` conduz. As lojas saem dos letreiros que a `Cidade` sorteia,
  sempre os mesmos. `Cidade.caminhos()` dá as linhas do minimapa.
- **Queda:** passar do ponto + 22°, tombar de lado ou mudar 4 m/s em um passo (batida).
- **Rede:** ENet. Cada um simula a própria moto e manda `EstadoMoto` (53 bytes, 30 por segundo). `Salas` é o
  servidor inteiro sem o transporte: roda no aparelho que cria a sala ou no dedicado, e é testado sozinho.
  `Rede` é o transporte dos dois lados.
- **O servidor confere** velocidade, distância entre estados, reposicionamentos, altura e relógio, e refaz os
  pontos. Movimento impossível não é repassado e volta como correção. Ele não carrega a cidade: não vê quem
  atravessa parede nem quem mente que a roda está no ar. A conexão não é cifrada; só passam nome e movimento.
- **Motos remotas** são a mesma cena `moto.tscn` com `remota = true`, congelada. `FilaEstados` as mostra uns
  80 a 110 ms no passado, o que cobre um pacote perdido; sem notícia, seguem retas por 250 ms e param.
- **Batida entre motos:** cada um bate contra o que vê, no próprio aparelho. Com 150 ms, os dois podem
  discordar de um raspão. Uma moto só vira sólida depois de se afastar 3 m, para nunca nascer dentro de outra.
- **Modos:** `Modos` tem as regras sem nós (portões, largadas, classificação) e vale no aparelho e no servidor.
  `Partida` conduz o modo na cena. Em sala ela só mostra: portões, tempo, pontos e fim vêm de `Salas`.
- **Troca de moto** recarrega a cena; a cidade pronta passa de uma para a outra (montá-la leva 0,4 s no PC).
- **Recordes** e metas ficam em `user://recordes.cfg`, só no aparelho.
- **Volta à sala:** uma ficha secreta, sorteada na entrada, guarda a vaga por 60 s. Fechar o app perde a ficha.

- **Som:** por moto, 5 giros × com e sem carga, cruzados pelo giro. Laços mudos ficam em pausa.
  Cada laço é uma gravação real esticada até o giro ficar constante. Acima de 6.500 rpm, as de quatro
  cilindros são a mesma gravação acelerada.
- **Interface:** `interface/tema.tres` define fonte, cores e estilos com nome (`BotaoMenu`, `Cartao`, `Placa`…); as cenas só
  escolhem o estilo. O conta-giros e o logotipo são desenhados em código.
- **Dados particulares** ficam em `local.cfg`, fora do git: servidor e nomes das motos (`Catalogo.particular`).
- **Piloto:** esqueleto do MakeHuman. Tronco por ângulos, braços e pernas por IK de dois ossos até os
  marcos `Punho*` e `Pedaleira*` do modelo da moto. Na queda, dez corpos físicos movem os ossos.
- **Cidade:** gerada ao abrir, sempre igual (semente fixa). `Construtor` junta tudo de um quarteirão em uma
  malha por material; detalhes finos somem a 75 m. As guias têm rampa, porque a roda usa um raio só.
- **Texturas novas** precisam de compressão VRAM e mipmaps no `.import`; sem isso o jogo cai a 13 FPS.
- **Toque** (`interface/toque.gd`): cada dedo segura uma peça e aciona a ação do InputMap; gás, freios e
  embreagem sobem em rampa, como no teclado; o jogo não sabe de onde veio o comando. Vale o último aparelho usado: tela, teclado ou controle.
- **Celular:** o 3D é desenhado a 75% da resolução; a interface, a 100%.
- **Níveis de detalhe:** o próprio Godot troca as malhas por distância (`visibility_range`), sem script por quadro.
  Motos e piloto têm três (até 16 m, 16 a 45 m, depois), a árvore três e o carro dois. `Qualidade.alcance` registra
  a faixa, e a qualidade escolhida a estica ou encolhe.
- **Cor e setas:** a cor vai com os dados do jogador; a seta, nos bits livres do byte da marcha em `EstadoMoto`.
- **Efeitos** (`motos/efeitos_moto.gd`): partículas de CPU, que funcionam nos dois renderizadores. Leem só o estado
  da moto, então aparecem também nas remotas.
- **Vídeo compatível** grava `user://motor.cfg`, que o Godot lê antes de abrir (`project_settings_override`).
- **Conexão perdida:** o cliente conta 10 s sem chegar nada. O prazo do ENet sozinho não basta: ele só confere ao
  reenviar, e com ping alto a queda passava de 15 s sem ser notada.
- **Oficina** (`motos/oficina.gd`): as peças são uma tabela, e `montar` devolve uma cópia de `DadosMoto` já mudada; a física
  não sabe que existe oficina. Tudo cabe em um número (`fechar` / `abrir`), que viaja junto com a cor. O servidor
  calcula a velocidade máxima da moto montada. As peças que aparecem já estão no modelo, escondidas; o motor trocado vem
  do modelo da outra moto. A partir de 16 m a moto aparece com as peças originais.
- **Rolo** (`motos/rolo.gd`): empurra um rolo pesado com o mesmo `TremDeForca` da pista e desconta o que só gira motor e roda.
- **Painel da moto:** `PainelReal` é uma tela 2D (`SubViewport`) colada no marco `Tela` do modelo; a carcaça vem de
  `visor`, em `ferramentas/pecas_moto.py`, com as mesmas medidas. É redesenhado a cada quadro só em primeira pessoa;
  fora dela, umas 7 vezes por segundo e só de perto. O tanque é encenação: sai do hodômetro e nunca para a moto.
- **Mãos e pés:** `VisualMoto` guarda o que o piloto está apertando e `Piloto` segue isso. No câmbio automático a manete
  da embreagem aparece apertada na troca e parado engatado, embora ninguém a aperte. Nada disso vai pela rede: as motos
  dos outros são animadas pelo estado que já chegava.
- **Exportação:** incluir `*.cfg` no filtro, senão `motos/nomes.cfg` fica de fora. `CREDITS.md` vai junto porque a tela
  de créditos o mostra com a licença do Godot, que precisa acompanhar o jogo.

## Pastas

| Pasta | Conteúdo |
|---|---|
| `motos/` | física, dados e visual das motos |
| `rede/` | salas, transporte, motos remotas e servidor dedicado |
| `partida/` | modos de jogo, metas, entregas, tutorial e recordes |
| `controles/` | ações, teclas configuráveis |
| `pista/` | cidade, pista de teste e cena principal |
| `modelos/` | motos, piloto, carro e plantas prontos |
| `camera/`, `interface/` | câmeras, HUD, minimapa, menus e tema |
| `sons/`, `ferramentas/` | sons prontos e os scripts que geram sons e modelos |
| `tests/` | testes automáticos |

## Medidas de desempenho

No PC de desenvolvimento (placa integrada AMD Renoir, 1560x720, sem limite), com 7 motos a 8 m:

| | Tempo por quadro | Triângulos |
|---|---|---|
| Antes dos níveis de detalhe | 14,6 ms | 1.029 mil |
| Alta | 11,9 ms | 826 mil |
| Média | 11,5 ms | 743 mil |
| Baixa | 5,9 ms | 500 mil |

A tabela é da versão 2.1. Na 2.2, com os modelos novos e 8 motos na qualidade média (1280x720), a placa de
vídeo levou 8,4 ms por quadro, contra 8,7 ms da 2.1 na mesma cena.

No celular ainda não foi medido.

## Refazer modelos e sons

```bash
python3 ferramentas/gerar_sons.py
blender -b --factory-startup -P ferramentas/modelar_motos.py -- cg_150
```

As formas básicas (chapa com vinco, volume fechado, faixa, relevo) ficam em `formas.py`, as peças comuns em
`pecas_moto.py` e o desenho de cada moto em `modelar_motos.py`. Com `RAPIDO=1` a sombra dos cantos não é
calculada, bom para testar formas.

Depois de mudar um modelo, refaça as versões de longe (abre uma janela por alguns segundos) e importe:

```bash
godot --path . ferramentas/gerar_lods.tscn && godot --headless --path . --import
```

O primeiro precisa de numpy e ffmpeg. `modelar_cenario.py` e `modelar_piloto.py` pedem a pasta dos
recursos baixados; o uso está no começo de cada um.

## Origem dos dados da CG 150

| Dado | Valor | Fonte |
|---|---|---|
| Potência, torque | 14,2 cv a 8.000 rpm; 1,35 kgf.m a 6.500 rpm | [Motos Blog](https://fichatecnica.motosblog.com.br/FichaTecnica/Honda/CG_150_Titan_ES_2004) |
| Peso seco | 112 a 121 kg conforme a fonte; usado 121 | fichas de 2004 a 2009 |
| Entre-eixos | 1.263 a 1.323 mm conforme a fonte; usado 1.323 | idem |
| Pneus | 80/100-18 e 90/90-18 | [Club CG](https://www.hondacgclub.com.ar/index.php?topic=99.0) |
| Marchas | 2,785 / 1,789 / 1,350 / 1,090 / 0,937 | [Manual Honda 2004](https://www.honda.com.br/pos-venda/sites/customer_service_motos/files/manuais/CG%20150%20Titan,%20Sport%20e%20Job%202004.pdf) |
| Redução primária e final | 3,350 e 2,687 (43/16) | idem |
| Marcha lenta | 1.400 ± 100 rpm | [Manual Honda 2013](https://www.honda.com.br/pos-venda/motos/sites/customer_service_motos/files/manuais/CG%20150%20Titan%202013.pdf) |
| Forma da curva de torque, corte (9.000 rpm), inércias, freio-motor, embreagem | **estimados**; a curva passa pelos picos de torque e potência da ficha | cálculo próprio |
| Centro de massa, molas, freios, aderência, alcance do corpo | **estimados** | cálculo próprio |

## Origem dos dados das outras motos

| Moto | Conferido | Fonte | Estimado |
|---|---|---|---|
| Sahara 300 | 25,2 cv a 7.500 rpm; 26,9 N.m a 5.750 rpm; entre-eixos 1.425 mm; 147 a 149 kg a seco; curso 245/225 mm; pneus 90/90-21 e 120/80-18; final 40/14 | [Motordomundo](https://motordomundo.com.br/honda-sahara-300-veja-ficha-tecnica-completa-da-moto/), [Motonline](https://motonline.com.br/noticia/honda-sahara-300-2024-ficha-tecnica-completa/) | **relações das 6 marchas e redução primária** (não encontradas) |
| XJ6 | 57 kW a 10.000 rpm; 59,7 N.m a 8.500 rpm; 6 marchas; primária 1,955; final 2,875; 1.440 mm; 205 kg; curso 130/130 mm; pneus | [Motorcyclespecs](https://www.motorcyclespecs.co.za/model/yamaha/yamaha_xj6_naked%2011.htm), [manual Yamaha](https://www.manualslib.com/manual/611337/Yamaha-Xj6n.html?page=96) | corte de giro, marcha lenta |
| S1000RR | 154 kW a 13.700 rpm; 113 N.m a 11.000 rpm; 6 marchas; primária 1,652; final 46/17; 1.457 mm; 198 kg; curso 120/118 mm; pneus; 14.600 rpm | [moto-data](https://www.moto-data.net/bmw/s-1000rr-2025), [BMW](https://www.press.bmwgroup.com/usa/article/detail/T0404178EN_US/the-new-bmw-s-1000-rr?language=en_US) | marcha lenta |

Em todas são estimados: forma da curva de torque, inércias, centro de massa, molas, freios,
aderência, embreagem e freio-motor.
