# Créditos

## Próprios

| Recurso | Como é feito |
|---|---|
| Versões de longe de motos, piloto, carro e árvore (`modelos/longe/`) | `ferramentas/gerar_lods.gd`, a partir dos modelos desta lista |
| Motos e carro (`modelos/`) | `ferramentas/modelar_motos.py` e `modelar_cenario.py`, no Blender |
| Capacete, luvas e folhagem | `ferramentas/modelar_piloto.py` e `modelar_cenario.py` |
| Casas, ruas e o resto da cidade | código em `pista/` |
| Sons `vento`, `partida`, `troca` e `estouro` | sintetizados por `ferramentas/gerar_sons.py` |

O código e os recursos próprios são livres, sob a GNU GPL versão 3 (arquivo `LICENSE`).

## Fonte

Barlow Condensed, de The Barlow Project Authors, sob a SIL Open Font License 1.1 (`interface/fontes/OFL.txt`).

## De terceiros, todos CC0 (domínio público)

| Recurso | Origem |
|---|---|
| Corpo, pele, olhos, roupa e tênis do piloto | [MakeHuman, system assets](http://www.makehumancommunity.org), montados com MPFB |
| Texturas asphalt_02, cobblestone_floor_08, clay_roof_tiles_02, painted_plaster_wall, concrete_pavement, brown_mud_dry, leafy_grass, corrugated_iron_02 e brick_wall_003 | [Poly Haven](https://polyhaven.com) |
| Troncos de island_tree_02 e shrub_02 | [Poly Haven](https://polyhaven.com) |

Gravações do [Freesound](https://freesound.org), originais em `ferramentas/gravacoes/`:

| Número | Autor | Gravação | Usada em |
|---|---|---|---|
| 361407 | richwise | motor de um cilindro | Brio 150 |
| 510231 | Singular_Estudio | Yamaha Ténéré 250 | Savana 300 |
| 181161 | martian | Honda Hornet 600 | motos de quatro cilindros |
| 211668 | Sclolex | Kawasaki ZX-6R, marcha lenta | Raio 1000 |
| 211667 | Sclolex | Suzuki Bandit, marcha lenta | Naja 600 |
| 71738 | audible-edge | pneu cantando | `pneu` |
| 218301 | SpliceSound | pneu na terra | `terra` |
| 426021 | HoBoTrails | batida | `batida` |

`raspa`, `vento`, `partida`, `troca` e `estouro` são sintetizados em `ferramentas/gerar_sons.py`.
As gravações são de motos parecidas, não dos quatro modelos do jogo.

## Programas

Godot Engine 4.8 (MIT). Blender 5.3 e MPFB 2 (GPL) foram usados só para gerar os arquivos.

Os nomes das motos no jogo são fictícios. Marcas citadas na documentação são de seus donos, que não têm relação com o jogo.
