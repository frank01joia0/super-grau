extends CanvasLayer
## Pausa e configuração de teclas. Roda com o jogo pausado.

signal teclas_alteradas
signal multiplayer_pedido
signal recomeco_pedido
signal menu_pedido
signal fechou

@export var toque: Toque
## Com um destes aberto, a pausa não abre.
@export var outros: Array[CanvasLayer]

var _acao_em_espera: String = ""
var _esperando_tecla: bool = true
var _creditos: AcceptDialog

@onready var _grade: GridContainer = %Grade
@onready var _aviso: Label = %Aviso
@onready var _modo: Button = %Modo
@onready var _ajuda: Button = %Ajuda
@onready var _continuar: Button = %Continuar


func _ready() -> void:
	hide()
	_continuar.pressed.connect(_alternar)
	(%Multiplayer as Button).pressed.connect(func() -> void:
		_alternar()
		multiplayer_pedido.emit())
	(%Recomecar as Button).pressed.connect(func() -> void:
		_alternar()
		recomeco_pedido.emit())
	(%MenuInicial as Button).pressed.connect(func() -> void:
		_alternar()
		menu_pedido.emit())
	(%Vista as Button).pressed.connect(Controles.proxima_vista)
	Controles.vista_alterada.connect(_mostrar_vista)
	_mostrar_vista()
	(%Qualidade as Button).pressed.connect(Controles.proxima_qualidade)
	(%Quadros as Button).pressed.connect(Controles.proximo_limite)
	(%Compativel as Button).pressed.connect(func() -> void:
		Qualidade.pedir_compativel(not Qualidade.pediu_compativel())
		_mostrar_video())
	Controles.video_alterado.connect(_mostrar_video)
	_mostrar_video()
	_modo.pressed.connect(Controles.proximo_modo)
	Controles.modo_alterado.connect(_mostrar_modo)
	_ajuda.pressed.connect(Controles.proxima_ajuda)
	Controles.ajuda_alterada.connect(_mostrar_ajuda)
	_valor(%Moto, "Moto (trocar volta à largada)", Catalogo.nome(Controles.moto))
	(%Ajustar as Button).text = "Mover e redimensionar botões"
	(%Moto as Button).pressed.connect(Controles.proxima_moto)
	_mostrar_modo()
	_mostrar_ajuda()
	(%Direcao as Button).pressed.connect(func() -> void:
		Controles.direcao = ((Controles.direcao + 1) % Controles.Direcao.size()) as Controles.Direcao
		_mudou_toque())
	(%Freios as Button).pressed.connect(func() -> void:
		Controles.inverter_freios()
		_mudou_toque())
	(%Vibracao as Button).pressed.connect(func() -> void:
		Controles.vibracao = not Controles.vibracao
		_mudou_toque())
	(%Ajustar as Button).pressed.connect(func() -> void:
		hide()
		toque.comecar_ajuste())
	toque.ajuste_terminado.connect(show)
	_mostrar_toque()
	(%Restaurar as Button).pressed.connect(_restaurar)
	(%Creditos as Button).pressed.connect(_abrir_creditos)
	(%Sair as Button).pressed.connect(get_tree().quit)


## Botão voltar do Android e app em segundo plano.
func _notification(o_que: int) -> void:
	var pediu: bool = o_que == NOTIFICATION_WM_GO_BACK_REQUEST or (o_que == NOTIFICATION_APPLICATION_PAUSED and not visible)
	if pediu and _creditos and _creditos.visible:
		_creditos.hide()
		return
	if pediu and is_node_ready() and not toque.ajustando and not _outro_aberto():
		# Depois que todos os menus virem o aviso, senão o que abre agora também fecha.
		_alternar.call_deferred()


func _input(evento: InputEvent) -> void:
	if toque.ajustando or _outro_aberto():
		return
	if _acao_em_espera.is_empty():
		if evento.is_action_pressed("pausa"):
			get_viewport().set_input_as_handled()
			_alternar()
		return
	if evento is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	var tecla: InputEventKey = evento as InputEventKey
	# Esc cancela a espera, menos quando a própria pausa está sendo configurada.
	if tecla and tecla.pressed and tecla.physical_keycode == KEY_ESCAPE and _acao_em_espera != "pausa":
		_montar_grade()
	elif (tecla != null) == _esperando_tecla and (evento.is_pressed() or evento is InputEventJoypadMotion):
		if Controles.redefinir(_acao_em_espera, evento):
			_gravar()


func _alternar() -> void:
	visible = not visible
	get_tree().paused = visible and not Rede.na_sala()
	if not visible:
		fechou.emit()
		return
	(%Titulo as Label).text = "Opções" if Partida.no_menu else "Pausa"
	_continuar.text = "Voltar" if Partida.no_menu else "Continuar"
	(%Multiplayer as Button).text = "Sala" if Rede.na_sala() else "Multiplayer"
	# Em sala, quem recomeça é o dono, na tela da sala.
	(%Recomecar as Button).visible = not Partida.no_menu and not Rede.na_sala()
	for no: Control in [%Multiplayer, %MenuInicial, %Moto, %Sair] as Array[Control]:
		no.visible = not Partida.no_menu
	(%Moto as Button).disabled = Partida.modo == Modos.Modo.TUTORIAL
	_mostrar_toque()
	_montar_grade()
	_continuar.grab_focus()


func abrir_opcoes() -> void:
	_alternar()


## A licença do Godot e as das bibliotecas dele pedem que o texto acompanhe o jogo.
func _abrir_creditos() -> void:
	if not _creditos:
		var texto: Label = Label.new()
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texto.text = _texto_dos_creditos()
		var rolagem: ScrollContainer = ScrollContainer.new()
		rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		rolagem.add_child(texto)
		_creditos = AcceptDialog.new()
		_creditos.title = "Super Grau %s" % ProjectSettings.get_setting("application/config/version")
		_creditos.ok_button_text = "Voltar"
		_creditos.add_child(rolagem)
		add_child(_creditos)
	_creditos.popup_centered_ratio(0.85)


static func _texto_dos_creditos() -> String:
	# Tira a marcação do arquivo, que aqui apareceria crua.
	var nossos: String = FileAccess.get_file_as_string("res://CREDITS.md")
	for troca: Array in [["(?m)^\\|[-|]+\\|\\n", ""], ["(?m)^\\| | \\|$|^#+ |`", ""], [" \\| ", " · "], ["\\[([^\\]]+)\\]\\(([^)]+)\\)", "$1 ($2)"]]:
		nossos = RegEx.create_from_string(troca[0]).sub(nossos, troca[1], true)
	var partes: PackedStringArray = [nossos, "LICENÇA DO SUPER GRAU", FileAccess.get_file_as_string("res://LICENSE"),
		"FONTE BARLOW", FileAccess.get_file_as_string("res://interface/fontes/OFL.txt"), "GODOT ENGINE", Engine.get_license_text(), "BIBLIOTECAS DO GODOT"]
	for item: Dictionary in Engine.get_copyright_info():
		for parte: Dictionary in item["parts"]:
			partes.append("%s: © %s (%s)" % [item["name"], ", ".join(parte["copyright"]), parte["license"]])
	var licencas: Dictionary = Engine.get_license_info()
	for nome: String in licencas:
		partes.append("%s\n%s" % [nome, licencas[nome]])
	return "\n\n".join(partes)


func _outro_aberto() -> bool:
	return outros.any(func(menu: CanvasLayer) -> bool: return is_instance_valid(menu) and menu.visible)


## Nome da opção à esquerda, valor atual à direita.
static func _valor(botao: Button, nome: String, valor: String) -> void:
	botao.text = nome
	var rotulo: Label = botao.get_node_or_null("Valor") as Label
	if not rotulo:
		rotulo = Label.new()
		rotulo.name = "Valor"
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rotulo.add_theme_color_override("font_color", Color(1, 0.76, 0.1))
		botao.add_child(rotulo)
		rotulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rotulo.offset_right = -20.0
	rotulo.text = valor.left(1).to_upper() + valor.substr(1)


func _mostrar_vista() -> void:
	_valor(%Vista, "Câmera", Controles.NOMES_VISTA[Controles.vista])


func _mostrar_video() -> void:
	_valor(%Qualidade, "Qualidade", Qualidade.NOMES[Controles.qualidade])
	_valor(%Quadros, "Limite de quadros", "%d FPS" % Controles.quadros if Controles.quadros > 0 else "sem limite")
	var pediu: bool = Qualidade.pediu_compativel()
	_valor(%Compativel, "Vídeo para aparelho antigo", ("ligado" if pediu else "desligado")
		+ (" (vale ao reabrir)" if pediu != Qualidade.compativel() else ""))


func _mostrar_modo() -> void:
	_valor(_modo, "Câmbio", TremDeForca.NOMES_MODO[Controles.modo_cambio])


func _mostrar_ajuda() -> void:
	_valor(_ajuda, "Ajuda de equilíbrio", Moto.NOMES_AJUDA[Controles.ajuda])


func _mudou_toque() -> void:
	Controles.salvar_opcoes()
	_mostrar_toque()


## Na tela de toque, as opções de toque ficam no lugar das teclas.
func _mostrar_toque() -> void:
	_valor(%Direcao, "Direção", Controles.NOMES_DIRECAO[Controles.direcao])
	_valor(%Freios, "Inverter os freios", "dianteiro à " + ("direita" if Controles.toque["freio_dianteiro"].x > Controles.toque["freio_traseiro"].x else "esquerda"))
	_valor(%Vibracao, "Vibração", ("ligada" if Controles.vibracao else "desligada"))
	for no: Control in [%Direcao, %Freios, %Vibracao, %Ajustar] as Array[Control]:
		no.visible = Controles.usando_toque
	for no: Control in [%Aviso, %Rolagem, %Restaurar] as Array[Control]:
		no.visible = not Controles.usando_toque


func _restaurar() -> void:
	Controles.restaurar_padrao()
	_gravar()


func _gravar() -> void:
	var erro: Error = Controles.salvar()
	_montar_grade()
	if erro != OK:
		_aviso.text = "Não foi possível salvar as teclas (%s)." % error_string(erro)
	teclas_alteradas.emit()


func _montar_grade() -> void:
	_acao_em_espera = ""
	_aviso.text = "Clique em uma tecla ou botão para trocar."
	for filho: Node in _grade.get_children():
		filho.queue_free()
	for titulo: String in ["Ação", "Teclado", "Controle"]:
		_rotulo(titulo)
	for acao: String in Controles.NOMES:
		_rotulo(Controles.NOMES[acao])
		_botao(acao, Controles.nome_tecla(acao), true)
		_botao(acao, Controles.nome_controle(acao), false)


func _rotulo(texto: String) -> void:
	var rotulo: Label = Label.new()
	rotulo.text = texto
	_grade.add_child(rotulo)


func _botao(acao: String, texto: String, teclado: bool) -> void:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(200, 38)
	botao.pressed.connect(_esperar.bind(acao, teclado))
	_grade.add_child(botao)


func _esperar(acao: String, teclado: bool) -> void:
	_acao_em_espera = acao
	_esperando_tecla = teclado
	_aviso.text = "%s: aperte %s (Esc cancela)" % [
		Controles.NOMES[acao], "a nova tecla" if teclado else "o novo botão do controle"]
