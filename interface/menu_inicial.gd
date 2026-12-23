extends CanvasLayer
## Primeira tela: escolher o modo e a moto, que aparece ao lado.

signal escolheu(modo: Modos.Modo)
signal multiplayer_pedido
signal opcoes_pedidas
signal oficina_pedida

const DESCRICOES: Dictionary[Modos.Modo, String] = {
	Modos.Modo.LIVRE: "Ande por Serra Clara sem pressa.",
	Modos.Modo.TREINO: "Oito metas de grau e RL na área de manobras.",
	Modos.Modo.CORRIDA: "Avenida e estrada de terra, contra o relógio.",
	Modos.Modo.MANOBRAS: "Dois minutos para somar pontos de grau e RL.",
	Modos.Modo.ENTREGAS: "Leve pedidos pela cidade antes do prazo. Grau no caminho dá gorjeta.",
	Modos.Modo.TUTORIAL: "Embreagem, grau e RL, passo a passo.",
}

@onready var _botoes: Dictionary[Modos.Modo, Button] = {
	Modos.Modo.LIVRE: %Livre, Modos.Modo.TREINO: %Treino, Modos.Modo.CORRIDA: %Corrida,
	Modos.Modo.MANOBRAS: %Manobras, Modos.Modo.ENTREGAS: %Entregas, Modos.Modo.TUTORIAL: %Tutorial,
}
@onready var _descricao: Label = %Descricao
@onready var _cores: HBoxContainer = %Cores


func _ready() -> void:
	for modo: Modos.Modo in _botoes:
		var botao: Button = _botoes[modo]
		botao.text = Modos.NOMES[modo]
		botao.pressed.connect(func() -> void: escolheu.emit(modo))
		botao.focus_entered.connect(_descrever.bind(modo))
		botao.mouse_entered.connect(botao.grab_focus)
	(%Multiplayer as Button).pressed.connect(multiplayer_pedido.emit)
	(%Multiplayer as Button).mouse_entered.connect((%Multiplayer as Button).grab_focus)
	(%Multiplayer as Button).focus_entered.connect(func() -> void: _descricao.text = "De 2 a 8 jogadores, no mesmo Wi-Fi ou pela internet.")
	(%Opcoes as Button).pressed.connect(opcoes_pedidas.emit)
	(%Oficina as Button).pressed.connect(oficina_pedida.emit)
	(%Sair as Button).pressed.connect(get_tree().quit)
	(%Anterior as Button).pressed.connect(Controles.proxima_moto.bind(-1))
	(%Proxima as Button).pressed.connect(Controles.proxima_moto)
	_mostrar_cores()
	Controles.cor_alterada.connect(_mostrar_cores)
	(%NomeMoto as Label).text = Catalogo.nome(Controles.moto)
	Controles.pecas_alteradas.connect(_mostrar_ficha)
	_mostrar_ficha()


func _mostrar_ficha() -> void:
	for velha: Node in %Ficha.get_children():
		velha.queue_free()
	var dados: DadosMoto = Oficina.montar(Controles.moto, Controles.pecas.get(Controles.moto, {}))
	for item: Array in [[roundi(dados.potencia_cv()), "cv"], [roundi(dados.massa_moto), "kg"], [dados.relacoes.size(), "marchas"]]:
		_medida(str(item[0]), item[1])


## Número grande com a unidade embaixo.
func _medida(numero: String, unidade: String) -> void:
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", -5)
	for caso: Array in [[numero, &"Subtitulo"], [unidade, &"Discreto"]]:
		var rotulo: Label = Label.new()
		rotulo.text = caso[0]
		rotulo.theme_type_variation = caso[1]
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna.add_child(rotulo)
	%Ficha.add_child(coluna)


## Uma amostra por cor; a escolhida tem a borda clara.
func _mostrar_cores() -> void:
	for i: int in Catalogo.CORES.size():
		var botao: Button
		if i < _cores.get_child_count():
			botao = _cores.get_child(i) as Button
		else:
			botao = Button.new()
			botao.custom_minimum_size = Vector2(46, 46)
			botao.tooltip_text = "Cor %s" % Catalogo.NOMES_CORES[i]
			botao.pressed.connect(Controles.mudar_cor.bind(i))
			_cores.add_child(botao)
		botao.visible = i == 0 or not Catalogo.cor(Controles.moto, i).is_equal_approx(Catalogo.cor(Controles.moto, 0))
		var amostra: StyleBoxFlat = StyleBoxFlat.new()
		amostra.bg_color = Catalogo.cor(Controles.moto, i)
		amostra.set_corner_radius_all(23)
		amostra.set_border_width_all(4 if i == Controles.cor() else 1)
		amostra.border_color = Color(1, 1, 1, 1.0 if i == Controles.cor() else 0.35)
		var foco: StyleBoxFlat = amostra.duplicate()
		foco.set_border_width_all(4)
		foco.border_color = Color(1, 0.76, 0.1)
		botao.add_theme_stylebox_override("focus", foco)
		for estado: String in ["normal", "hover", "pressed"]:
			botao.add_theme_stylebox_override(estado, amostra)


func abrir() -> void:
	show()
	var coluna: Control = %Coluna
	coluna.modulate.a = 0.0
	create_tween().tween_property(coluna, "modulate:a", 1.0, 0.25)
	# Quem nunca fez o tutorial começa por ele.
	_botoes[Modos.Modo.LIVRE if Recordes.ler("tutorial", "feito") > 0.0 else Modos.Modo.TUTORIAL].grab_focus()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		get_tree().quit()


func _descrever(modo: Modos.Modo) -> void:
	_descricao.text = DESCRICOES[modo]
	var tempo: float = Recordes.ler("corrida", Controles.moto)
	var pontos: float = Recordes.ler("manobras", Controles.moto)
	if modo == Modos.Modo.CORRIDA and tempo > 0.0:
		_descricao.text += "\nSeu melhor com esta moto: %s" % Modos.relogio(tempo)
	elif modo == Modos.Modo.MANOBRAS and pontos > 0.0:
		_descricao.text += "\nSeu melhor com esta moto: %d pontos" % roundi(pontos)
	elif modo == Modos.Modo.ENTREGAS and Partida.dinheiro() > 0:
		_descricao.text += "\nVocê já ganhou R$ %d" % Partida.dinheiro()
	elif modo == Modos.Modo.TREINO:
		_descricao.text += "\nCumpridas: %d" % Partida.metas_cumpridas()
