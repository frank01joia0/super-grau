extends CanvasLayer

const TEMPO_AVISO: float = 1.5
## A lista de teclas aparece só no começo; depois fica em Pausa → Controles (s).
const TEMPO_TECLAS: float = 15.0
const TEMPO_RESULTADO: float = 2.5
const NOMES_MANOBRA: Dictionary[Pontuacao.Tipo, String] = {
	Pontuacao.Tipo.GRAU: "Grau",
	Pontuacao.Tipo.RL: "RL",
	Pontuacao.Tipo.ZERINHO: "Borrachão",
}

@export var moto: Moto
@export var partida: Partida

## Com a pausa ou a sala aberta, o painel sai de trás do menu.
var tapado: bool = false:
	set(novo):
		tapado = novo
		visible = not Partida.no_menu and not tapado

static var _teclas_vistas: float = 0.0
var _recusada_ate: float = 0.0
var _resultado: String = ""
var _tempo_resultado: float = 0.0
var _tinha_placar: bool = false

@onready var _painel: PainelMoto = $Painel
@onready var _aviso: Label = $Aviso
@onready var _total: Label = $Total
@onready var _contagem: Label = $Contagem
@onready var _manobra: Control = $Manobra
@onready var _titulo: Label = $Manobra/Coluna/Titulo
@onready var _detalhe: Label = $Manobra/Coluna/Detalhe
@onready var _medidor: Control = $Manobra/Coluna/Medidor
@onready var _ajuda: Label = $Ajuda
@onready var _mapa: Minimapa = $Minimapa


func _ready() -> void:
	_painel.moto = moto
	moto.trem.marcha_recusada.connect(_ao_recusar)
	moto.pontuacao.terminou.connect(_ao_terminar_manobra)
	moto.pontuacao.perdeu.connect(func(tipo: Pontuacao.Tipo) -> void:
		_mostrar_resultado("%s perdido" % _nome(tipo)))
	partida.avisou.connect(_mostrar_resultado)
	partida.comecou.connect(func() -> void: _tempo_resultado = 0.0)
	atualizar_ajuda()


## No toque, o painel sobe para não ficar debaixo dos dedos e a lista de teclas some.
func _arrumar() -> void:
	var toque: bool = Controles.usando_toque
	# Em sala, o placar fica no lugar da lista de teclas, que continua na pausa.
	var em_sala: bool = Rede.na_sala() and Rede.andando
	_ajuda.visible = em_sala or (not toque and _teclas_vistas < TEMPO_TECLAS)
	# No toque, o mapa e o placar ficam abaixo dos botões do alto e ao lado da embreagem.
	var largura: float = get_viewport().get_visible_rect().size.x
	var lado: float = 140.0 if toque else 176.0
	_mapa.size = Vector2(lado, lado)
	_mapa.position = Vector2(largura * 0.15 + 14.0, 84.0) if toque else Vector2(largura - lado - 24.0, 20.0)
	_ajuda.offset_left = _mapa.position.x + lado + 14.0 if toque else 24.0
	_ajuda.offset_top = 84.0 if toque else 20.0
	if em_sala:
		_ajuda.text = _placar()
	elif _tinha_placar:
		atualizar_ajuda()
	_tinha_placar = em_sala
	var ancora: float = 0.0 if toque else 1.0
	_painel.anchor_top = ancora
	_painel.anchor_bottom = ancora
	_painel.offset_top = 14.0 if toque else -246.0
	_painel.offset_bottom = _painel.offset_top + 226.0
	# Embaixo, o cartão da manobra taparia o painel da moto.
	var nos_olhos: bool = Controles.vista == Controles.Vista.OLHOS and not moto.caido
	_manobra.anchor_top = 0.0 if nos_olhos else 1.0
	_manobra.anchor_bottom = _manobra.anchor_top
	_manobra.offset_top = 226.0 if nos_olhos else -24.0
	_manobra.offset_bottom = _manobra.offset_top + 4.0


func _process(delta: float) -> void:
	visible = not Partida.no_menu and not tapado
	if visible:
		_teclas_vistas += delta
	_arrumar()
	var trem: TremDeForca = moto.trem
	_recusada_ate = maxf(_recusada_ate - delta, 0.0)
	# Nos olhos do piloto, quem mostra tudo é o painel da moto.
	_painel.visible = Controles.vista != Controles.Vista.OLHOS or moto.caido
	_painel.queue_redraw()
	_tempo_resultado = maxf(_tempo_resultado - delta, 0.0)
	_mostrar_manobra()
	_aviso.text = _texto_aviso(trem)
	_aviso.visible = not _aviso.text.is_empty()


func _mostrar_manobra() -> void:
	var p: Pontuacao = moto.pontuacao
	_total.text = partida.linha()
	_contagem.text = partida.contagem()
	# Pneu patina por um instante em toda arrancada forte.
	_manobra.visible = p.tipo != Pontuacao.Tipo.NENHUMA and (p.tipo != Pontuacao.Tipo.ZERINHO or p.tempo > 0.5)
	if not _manobra.visible:
		return
	_medidor.visible = p.tipo != Pontuacao.Tipo.ZERINHO
	if p.tipo == Pontuacao.Tipo.ZERINHO:
		_titulo.text = "%s  %d pontos" % [_nome(p.tipo), roundi(p.pontos)]
		_detalhe.text = "%.1f s   voltas: %.1f" % [p.tempo, p.voltas()] if _rodou() else "%.1f s   vire para rodar" % p.tempo
		return
	_titulo.text = "%s  %d°  %d pontos" % ["Raspadão" if moto.raspando() else _nome(p.tipo), roundi(rad_to_deg(absf(moto.arfagem()))), roundi(p.pontos)]
	_detalhe.text = "%.1f s   %d m" % [p.tempo, roundi(p.distancia)]
	if moto.pose != Moto.Pose.NENHUMA:
		_detalhe.text += "   %s: x%s" % [Moto.NOMES_POSE[moto.pose], str(Pontuacao.BONUS_POSE[moto.pose]).trim_suffix(".0").replace(".", ",")]
	elif p.trocas > 0:
		_detalhe.text += "   trocas de marcha: %d" % p.trocas
	_medidor.call("mostrar", absf(moto.arfagem()), moto.ponto_de_equilibrio(p.tipo == Pontuacao.Tipo.GRAU))


func _rodou() -> bool:
	return moto.pontuacao.voltas() > 0.4


func _nome(tipo: Pontuacao.Tipo) -> String:
	return "Zerinho" if tipo == Pontuacao.Tipo.ZERINHO and _rodou() else NOMES_MANOBRA[tipo]


func _ao_terminar_manobra(tipo: Pontuacao.Tipo, pontos: int, pouso_limpo: bool) -> void:
	var texto: String = "%s: +%d pontos" % ["Raspadão" if moto.pontuacao.raspou else _nome(tipo), pontos]
	if tipo == Pontuacao.Tipo.RL and pouso_limpo:
		texto += ", pouso limpo!"
	_mostrar_resultado(texto)


func _mostrar_resultado(texto: String) -> void:
	_resultado = texto
	_tempo_resultado = TEMPO_RESULTADO


func atualizar_ajuda() -> void:
	var linhas: PackedStringArray = []
	for acao: String in Controles.NOMES:
		linhas.append("%s: %s" % [Controles.NOMES[acao], Controles.nome_tecla(acao)])
	_ajuda.text = "\n".join(linhas)


func _ao_recusar() -> void:
	_recusada_ate = TEMPO_AVISO


func _placar() -> String:
	var lista: Array[Dictionary] = Rede.jogadores.values()
	lista = Modos.classificar(Partida.modo, lista)
	var linhas: PackedStringArray = []
	for j: Dictionary in lista:
		linhas.append("%s  %s%s" % [j["nome"], preload("res://interface/resultado.gd").marca(Partida.modo, j), "  %d ms" % j["ping"] if j["conectado"] else "  caiu"])
	return "\n".join(linhas)


func _texto_aviso(trem: TremDeForca) -> String:
	if Rede.situacao == Rede.Situacao.VOLTANDO:
		return Rede.aviso
	if moto.caido:
		return "Você caiu: %s para voltar" % Controles.nome_entrada("reiniciar")
	if moto.raspando():
		return "Raspando! Abaixe em %.1f s ou você cai" % maxf(Moto.RASPAR_MAX - moto.raspando_ha, 0.0)
	if moto.pose != Moto.Pose.NENHUMA and moto.posando_ha > Moto.POSE_MAX * 0.4:
		return "Volte à posição em %.1f s ou você cai" % maxf(Moto.POSE_MAX - moto.posando_ha, 0.0)
	if not trem.ligado:
		return "Motor desligado: segure a partida (%s)" % Controles.nome_entrada("partida")
	if moto.manobra < 0 and moto.velocidade() < Moto.VELOCIDADE_MIN_RL and moto.traseira.no_chao:
		return "RL precisa de embalo: acelere antes"
	if moto.zerinho and not moto.queimando and moto.manobra == 0 and moto.linear_velocity.length() > Moto.VELOCIDADE_QUEIMAR:
		return "Pare a moto para queimar o pneu"
	if _recusada_ate > 0.0:
		return "Troca recusada: giro alto demais"
	if trem.marcha == 0 and trem.modo != TremDeForca.Modo.AUTOMATICO:
		return "Ponto morto: %s engata a 1ª" % Controles.nome_entrada("descer_marcha")
	return _resultado if _tempo_resultado > 0.0 and Partida.modo != Modos.Modo.TUTORIAL else partida.instrucao()
