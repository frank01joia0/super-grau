extends CanvasLayer
## Entrar em uma sala e esperar os outros. O jogo continua rodando atrás.

signal fechou

@onready var _entrada: Control = %Entrada
@onready var _sala: Control = %Sala
@onready var _nome: LineEdit = %Nome
@onready var _endereco: LineEdit = %Endereco
@onready var _servidor: LineEdit = %Servidor
@onready var _codigo: LineEdit = %Codigo
@onready var _achadas: VBoxContainer = %Achadas
@onready var _procurando: Label = %Procurando
@onready var _aviso: Label = %Aviso
@onready var _titulo_sala: Label = %TituloSala
@onready var _jogadores: Label = %Jogadores
@onready var _modo: Button = %Modo
@onready var _moto: Button = %Moto
@onready var _colisao: Button = %Colisao
@onready var _comecar: Button = %Comecar


func _ready() -> void:
	hide()
	_nome.max_length = Salas.NOME_MAX
	_codigo.max_length = Salas.TAMANHO_CODIGO
	_nome.text = Controles.nome
	_mostrar_servidor()
	(%Voltar as Button).pressed.connect(fechar)
	(%CriarLocal as Button).pressed.connect(func() -> void:
		_guardar()
		Rede.hospedar(true))
	(%EntrarEndereco as Button).pressed.connect(func() -> void: _entrar(_endereco.text, "", false))
	(%CriarOnline as Button).pressed.connect(_entrar_online.bind("", true))
	(%EntrarCodigo as Button).pressed.connect(_entrar_com_codigo)
	_codigo.text_submitted.connect(func(_texto: String) -> void: _entrar_com_codigo())
	_moto.pressed.connect(Controles.proxima_moto)
	(%Cor as Button).pressed.connect(func() -> void: Controles.mudar_cor((Controles.cor() + 1) % Catalogo.CORES.size()))
	Controles.cor_alterada.connect(_atualizar)
	_modo.pressed.connect(func() -> void:
		Rede.mudar_modo(Modos.EM_SALA[(Modos.EM_SALA.find(Rede.proximo_modo) + 1) % Modos.EM_SALA.size()]))
	_colisao.pressed.connect(func() -> void: Rede.mudar_colisao(not Rede.colisao))
	_comecar.pressed.connect(func() -> void: Rede.comecar())
	(%SairSala as Button).pressed.connect(func() -> void:
		Rede.sair()
		abrir())
	Rede.mudou.connect(_atualizar)
	Rede.salas_achadas.connect(_listar_achadas)
	Rede.comecou.connect(fechar)
	# Trocar de moto recarrega a cena; quem estava na sala de espera continua nela.
	if Rede.na_sala() and not Rede.andando:
		abrir()


func abrir() -> void:
	show()
	Rede.procurando = not Rede.na_sala()
	_atualizar()
	(_comecar if _sala.visible else %CriarLocal as Button).grab_focus()


func fechar() -> void:
	hide()
	Rede.procurando = false
	fechou.emit()


func _input(evento: InputEvent) -> void:
	if visible and evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		fechar()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		# Depois que todos os menus virem o aviso, senão o que abre agora também fecha.
		fechar.call_deferred()


func _guardar() -> void:
	Controles.nome = Salas.limpar_nome(_nome.text)
	var servidor: String = _servidor.text.strip_edges()
	# O do jogo não é salvo, para uma versão nova poder trocá-lo.
	Controles.servidor = "" if servidor == Rede.servidor_do_jogo else servidor
	_mostrar_servidor()
	_nome.text = Controles.nome
	Controles.salvar_opcoes()


func _mostrar_servidor() -> void:
	(%Dica as Label).text = "Um cria a sala e passa o código; os outros digitam o código. " + (
		"Digite abaixo o endereço de um servidor do jogo." if Rede.servidor_do_jogo.is_empty() else "O endereço abaixo já vem pronto.")
	_servidor.text = Rede.servidor_do_jogo if Controles.servidor.is_empty() else Controles.servidor


func _entrar_online(codigo: String, criar: bool) -> void:
	_guardar()
	Rede.conectar(_servidor.text, codigo, criar)


func _entrar(endereco: String, codigo: String, criar: bool) -> void:
	_guardar()
	Rede.conectar(endereco, codigo, criar)


func _entrar_com_codigo() -> void:
	if _codigo.text.strip_edges().length() != Salas.TAMANHO_CODIGO:
		_aviso.text = "O código da sala tem %d letras." % Salas.TAMANHO_CODIGO
		return
	_entrar_online(_codigo.text, false)


func _atualizar() -> void:
	var dentro: bool = Rede.na_sala()
	_entrada.visible = not dentro
	_sala.visible = dentro
	_aviso.text = Rede.aviso
	# Entrar em uma sala desliga a busca; de volta a esta tela, ela recomeça.
	if visible and Rede.situacao == Rede.Situacao.FORA:
		Rede.procurando = true
	if not dentro:
		return
	if Rede.sou_anfitriao():
		_titulo_sala.text = "Sua sala   ·   endereço: %s" % " ou ".join(Rede.enderecos_locais())
	else:
		_titulo_sala.text = "Sala %s" % Rede.codigo
	var linhas: PackedStringArray = []
	for vaga: int in Rede.jogadores:
		var j: Dictionary = Rede.jogadores[vaga]
		var linha: String = "%s   —   %s" % [j["nome"], Catalogo.nome(j["moto"])]
		if vaga == Rede.dono:
			linha += "   (dono da sala)"
		if not j["conectado"]:
			linha += "   (caiu, pode voltar)"
		linhas.append(linha)
	_jogadores.text = "\n".join(linhas)
	_moto.text = "Moto: %s" % Catalogo.nome(Controles.moto)
	(%Cor as Button).text = "Cor: %s" % Catalogo.NOMES_CORES[Controles.cor()]
	_colisao.text = "Batida: %s" % ("ligada" if Rede.colisao else "desligada")
	_modo.text = "Modo: %s" % Modos.NOMES[Rede.proximo_modo]
	_modo.disabled = not Rede.sou_dono()
	_colisao.disabled = not Rede.sou_dono()
	_comecar.disabled = not Rede.sou_dono()
	if Rede.sou_dono():
		_comecar.text = "Recomeçar na largada" if Rede.andando else "Começar"
	else:
		_comecar.text = "Só o dono recomeça" if Rede.andando else "Esperando o dono começar"


func _listar_achadas() -> void:
	_procurando.text = "Procurando salas…" if Rede.achadas.is_empty() else "Toque em uma sala para entrar:"
	# Só mexe nos botões quando a lista muda, para o toque não cair em um botão que sumiu.
	var textos: Array[String] = []
	for ip: String in Rede.achadas:
		textos.append("%s   (%d de %d)" % [Rede.achadas[ip]["nome"], Rede.achadas[ip]["jogadores"], Salas.VAGAS])
	var atuais: Array[String] = []
	for botao: Node in _achadas.get_children():
		atuais.append((botao as Button).text)
	if textos == atuais:
		return
	for botao: Node in _achadas.get_children():
		_achadas.remove_child(botao)
		botao.queue_free()
	for i: int in textos.size():
		var botao: Button = Button.new()
		botao.text = textos[i]
		botao.custom_minimum_size = Vector2(0, 46)
		botao.pressed.connect(_entrar.bind(Rede.achadas.keys()[i], "", false))
		_achadas.add_child(botao)
