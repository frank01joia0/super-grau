extends Node3D
## Cena principal: passa os comandos do jogador para a moto.

## Montar a cidade demora; na troca de moto, a mesma passa para a cena nova.
static var _cidade: Cidade

@onready var _moto: Moto = $Moto
@onready var _partida: Partida = $Partida


## Roda antes do _ready da moto, que monta física, visual e som a partir dos dados.
func _enter_tree() -> void:
	var id: String = _moto_do_modo()
	# O tutorial ensina na moto original.
	if id == Controles.moto and (Partida.no_menu or Partida.modo != Modos.Modo.TUTORIAL):
		($Moto as Moto).pecas = Controles.pecas.get(id, {})
	($Moto as Moto).dados = Oficina.montar(id, ($Moto as Moto).pecas)
	_pintar()
	if not is_instance_valid(_cidade) or _cidade.is_inside_tree():
		_cidade = Cidade.new()
		_cidade.name = "Pista"
	add_child(_cidade)


func _ready() -> void:
	Controles.cor_alterada.connect(_pintar)
	Controles.pecas_alteradas.connect(func() -> void: _moto.equipar(Controles.pecas.get(Controles.moto, {})))
	Controles.video_alterado.connect(_aplicar_video)
	_aplicar_video()
	$MenuPausa.teclas_alteradas.connect($Hud.atualizar_ajuda)
	Controles.modo_alterado.connect(func() -> void: _moto.trem.mudar_modo(Controles.modo_cambio))
	Controles.moto_alterada.connect(_recarregar)
	Controles.ajuda_alterada.connect(func() -> void: _moto.ajuda = Controles.ajuda)
	for menu: CanvasLayer in [$MenuPausa, $MenuRede]:
		menu.visibility_changed.connect(_esconder_painel)
	$MenuPausa.multiplayer_pedido.connect($MenuRede.abrir)
	$MenuPausa.recomeco_pedido.connect(_partida.preparar)
	$MenuPausa.menu_pedido.connect(_ir_ao_menu)
	$MenuPausa.fechou.connect(_mostrar_menu)
	$MenuInicial.escolheu.connect(_partida.iniciar)
	$MenuInicial.multiplayer_pedido.connect(func() -> void:
		$MenuInicial.hide()
		$MenuRede.abrir())
	$MenuRede.fechou.connect(_mostrar_menu)
	$MenuInicial.oficina_pedida.connect(func() -> void:
		$MenuInicial.hide()
		$MenuOficina.abrir())
	$MenuOficina.fechou.connect(_mostrar_menu)
	$MenuInicial.opcoes_pedidas.connect(func() -> void:
		$MenuInicial.hide()
		$MenuPausa.abrir_opcoes())
	$Resultado.menu_pedido.connect(_ir_ao_menu)
	$Resultado.sala_pedida.connect($MenuRede.abrir)
	$Resultado.de_novo.connect(func() -> void:
		if Rede.na_sala():
			Rede.comecar()
		else:
			_partida.iniciar(Modos.Modo.TREINO if Partida.modo == Modos.Modo.TUTORIAL else Partida.modo))
	_partida.comecou.connect(func() -> void:
		$MenuInicial.hide()
		# O tutorial é em uma moto fixa.
		if _moto.dados.id() != _moto_do_modo() or (Partida.modo == Modos.Modo.TUTORIAL and not _moto.pecas.is_empty()):
			_recarregar())
	Rede.corrigido.connect(func(onde: Vector3, rumo: float) -> void:
		_moto.reposicionar(Transform3D(Basis(Vector3.UP, rumo), onde + Vector3.UP * 0.05)))
	if Partida.no_menu:
		_moto.reposicionar(Modos.largada(Modos.Modo.LIVRE))
		_mostrar_menu()
	else:
		_partida.preparar()


func _esconder_painel() -> void:
	$Hud.tapado = $MenuPausa.visible or $MenuRede.visible
	$CamadaToque.visible = not $Hud.tapado


func _pintar() -> void:
	($Moto as Moto).cor = Controles.cores.get(_moto_do_modo(), 0)


func _aplicar_video() -> void:
	Qualidade.aplicar(get_viewport(), $Sol)


static func _moto_do_modo() -> String:
	return Partida.MOTO_TUTORIAL if Partida.modo == Modos.Modo.TUTORIAL and not Partida.no_menu else Controles.moto


## Um menu por vez: o inicial some enquanto as opções ou o multiplayer estão abertos.
func _mostrar_menu() -> void:
	if Partida.no_menu and not $MenuRede.visible:
		$MenuInicial.abrir()


func _ir_ao_menu() -> void:
	Partida.no_menu = true
	if Rede.na_sala():
		Rede.sair()
	_recarregar()


func _physics_process(delta: float) -> void:
	# Em sala o jogo não para: com um menu aberto, a moto só fica sem comando.
	if Partida.no_menu or $MenuPausa.visible or $MenuRede.visible or $Resultado.visible or _partida.segurando():
		_soltar_comandos()
		if _partida.segurando() or $Resultado.visible:
			_moto.freio_dianteiro = 0.3
			_moto.freio_traseiro = 0.3
		return
	# As rampas (por segundo) só valem para teclas; gatilhos passam direto.
	_moto.acelerador = Controles.ler("acelerador", _moto.acelerador, 3.0, 8.0, delta)
	_moto.freio_dianteiro = Controles.ler("freio_dianteiro", _moto.freio_dianteiro, 4.0, 10.0, delta)
	_moto.freio_traseiro = Controles.ler("freio_traseiro", _moto.freio_traseiro, 5.0, 10.0, delta)
	_moto.direcao = Input.get_axis("esquerda", "direita")
	_moto.corpo = Input.get_axis("corpo_tras", "corpo_frente")
	_moto.manobra = int(Input.is_action_pressed("grau")) - int(Input.is_action_pressed("rl"))
	_moto.re = Input.is_action_pressed("re")
	_moto.zerinho = Input.is_action_pressed("zerinho")
	_moto.estilo = Input.is_action_pressed("estilo")

	var trem: TremDeForca = _moto.trem
	trem.manete = Controles.ler("embreagem", trem.manete, 10.0, 1.6, delta)
	trem.partida = Input.is_action_pressed("partida")
	if Input.is_action_just_pressed("subir_marcha"):
		trem.subir()
	if Input.is_action_just_pressed("descer_marcha"):
		trem.descer()
	if Input.is_action_just_pressed("modo_cambio"):
		Controles.proximo_modo()
	if Input.is_action_just_pressed("trocar_moto") and Partida.modo != Modos.Modo.TUTORIAL:
		Controles.proxima_moto()
		return
	if Input.is_action_just_pressed("camera"):
		Controles.proxima_vista()
	for lado: int in [-1, 1]:
		if Input.is_action_just_pressed("seta_esquerda" if lado < 0 else "seta_direita"):
			_moto.sinalizar(lado)
	if Input.is_action_just_pressed("nivel_ajuda"):
		Controles.proxima_ajuda()
	if _moto.global_position.y < -5.0:
		_partida.voltar()
	elif Input.is_action_just_pressed("reiniciar"):
		if _moto.caido:
			_moto.levantar()
		else:
			_partida.voltar()


func _recarregar() -> void:
	get_tree().paused = false
	if get_tree().current_scene == self:
		remove_child(_cidade)
	get_tree().reload_current_scene()


func _soltar_comandos() -> void:
	_moto.acelerador = 0.0
	_moto.freio_dianteiro = 0.0
	_moto.freio_traseiro = 0.0
	_moto.direcao = 0.0
	_moto.corpo = 0.0
	_moto.trem.manete = 0.0
	_moto.manobra = 0
	_moto.re = false
	_moto.zerinho = false
	_moto.estilo = false
	_moto.trem.partida = false
