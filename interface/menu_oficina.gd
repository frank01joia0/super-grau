extends CanvasLayer
## Oficina: troca as peças da moto escolhida e mede o resultado no rolo.

signal fechou

const AMARELO: Color = Color(1, 0.76, 0.1)

@export var moto: Moto

var _aba: Oficina.Aba = Oficina.Aba.MOTOR
var _rolo: Rolo
var _galpao: Galpao
var _camera: Camera3D
var _linhas: VBoxContainer
var _abas: HBoxContainer
var _titulo: Label
var _numeros: Label
var _medido: Label
var _grafico: GraficoRolo
var _puxar: Button


func _ready() -> void:
	hide()
	_criar_tela()
	Rede.comecou.connect(func() -> void:
		if visible:
			fechar())


func abrir() -> void:
	_rolo = Rolo.new()
	_grafico.rolo = _rolo
	_camera = get_viewport().get_camera_3d()
	(moto.get_node("VisualPiloto") as Node3D).hide()
	_galpao = Galpao.new(moto.dados)
	get_parent().add_child(_galpao)
	moto.reposicionar(Transform3D(Basis.IDENTITY, Galpao.ONDE + Vector3.UP * 0.05))
	_titulo.text = Catalogo.nome(moto.dados.id())
	_medido.text = "O rolo mede a potência na roda."
	show()
	_mostrar_aba(_aba)
	_atualizar()


func fechar() -> void:
	_parar()
	hide()
	if Rede.na_sala():
		# O servidor descarta pedidos rápidos demais; este leva a montagem final.
		Controles.pecas_alteradas.emit()
	_galpao.queue_free()
	_camera.make_current()
	(moto.get_node("VisualPiloto") as Node3D).show()
	if Partida.no_menu:
		moto.reposicionar(Modos.largada(Modos.Modo.LIVRE))
	fechou.emit()


func _input(evento: InputEvent) -> void:
	if visible and evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		fechar()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		fechar()


func _physics_process(delta: float) -> void:
	if not visible or _rolo.fase == Rolo.Fase.PARADO:
		return
	var puxava: bool = _rolo.fase == Rolo.Fase.PUXANDO
	var segue: bool = _rolo.avancar(delta)
	moto.traseira.giro = fmod(moto.traseira.giro + moto.trem.roda * delta, TAU)
	if puxava:
		_grafico.queue_redraw()
		if not _rolo.curva.is_empty():
			_medido.text = "%d rpm    %d cv na roda" % [roundi(moto.trem.rpm()), roundi(_rolo.curva[-1].y)]
		if _rolo.fase == Rolo.Fase.FREANDO:
			_medido.text = _resultado()
	if not segue:
		_parar()


func _ligar_rolo() -> void:
	if _rolo.fase != Rolo.Fase.PARADO:
		return
	_puxar.disabled = true
	_puxar.text = "Puxando..."
	moto.freeze = true
	_grafico.giro_max = moto.dados.corte_giro + 500.0
	_rolo.puxar(moto.trem, moto.dados)


func _parar() -> void:
	if _rolo.fase != Rolo.Fase.PARADO:
		moto.trem.manete = 0.0
		moto.trem.reiniciar()
	_rolo.fase = Rolo.Fase.PARADO
	moto.freeze = false
	moto.trem.mudar_modo(Controles.modo_cambio)
	_puxar.disabled = false
	_puxar.text = "Ligar o rolo"


func _resultado() -> String:
	var agora: Vector2 = Rolo.pico(_rolo.curva)
	var texto: String = "%d cv a %d rpm    %s kgf.m" % [roundi(agora.y), roundi(agora.x / 100.0) * 100, ("%.1f" % Rolo.pico_torque(_rolo.curva)).replace(".", ",")]
	if not _rolo.anterior.is_empty():
		texto += "\n%s cv contra a puxada anterior" % ("%+.1f" % (agora.y - Rolo.pico(_rolo.anterior).y)).replace(".", ",")
	return texto


func _mudar(id: String, passo: int) -> void:
	var opcoes: int = (Oficina.peca(id)["opcoes"] as Array).size()
	var pecas: Dictionary = moto.pecas.duplicate()
	var nova: int = posmod(Oficina.opcao(pecas, id) + passo, opcoes)
	# O motor da própria moto é o original: pula o nome repetido.
	if id == "motor" and nova == Catalogo.ids().find(moto.dados.id()) + 1:
		nova = posmod(nova + passo, opcoes)
	pecas[id] = nova
	_trocar(pecas)


func _trocar(pecas: Dictionary) -> void:
	_parar()
	Controles.mudar_pecas(pecas)
	_atualizar()


func _atualizar() -> void:
	for linha: Node in _linhas.get_children():
		var id: String = linha.get_meta("peca")
		var qual: int = Oficina.opcao(moto.pecas, id)
		var valor: Label = linha.get_meta("valor")
		valor.text = Oficina.nome_opcao(id, qual)
		valor.modulate = Color.WHITE if qual == Oficina.peca(id)["padrao"] else AMARELO
	var antes: DadosMoto = Catalogo.dados(moto.dados.id())
	var agora: DadosMoto = moto.dados
	_numeros.text = "Motor: %s cv    Peso: %s kg    Final: %s km/h" % [
		_comparar(roundi(antes.potencia_cv()), roundi(agora.potencia_cv())), _comparar(roundi(antes.massa_moto), roundi(agora.massa_moto)),
		_comparar(Oficina.final_kmh(antes), Oficina.final_kmh(agora))]


static func _comparar(antes: int, agora: int) -> String:
	return str(agora) if antes == agora else "%d → %d" % [antes, agora]


func _mostrar_aba(aba: Oficina.Aba) -> void:
	_aba = aba
	for botao: Button in _abas.get_children():
		botao.button_pressed = botao.get_index() == aba
	for linha: Node in _linhas.get_children():
		_linhas.remove_child(linha)
		linha.queue_free()
	for p: Dictionary in Oficina.PECAS:
		if p["aba"] == aba:
			_linhas.add_child(_criar_linha(p))
	_atualizar()
	(_linhas.get_child(0).get_meta("proxima") as Button).grab_focus()


func _criar_linha(p: Dictionary) -> VBoxContainer:
	var linha: VBoxContainer = VBoxContainer.new()
	linha.add_theme_constant_override("separation", 0)
	var cima: HBoxContainer = HBoxContainer.new()
	linha.add_child(cima)
	var nome: Label = Label.new()
	nome.text = p["nome"]
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cima.add_child(nome)
	var valor: Label = Label.new()
	valor.custom_minimum_size.x = 196
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for passo: int in [-1, 1]:
		var botao: Button = Button.new()
		botao.text = "‹" if passo < 0 else "›"
		botao.tooltip_text = "%s: %s" % [p["nome"], "anterior" if passo < 0 else "próxima"]
		botao.custom_minimum_size = Vector2(54, 48)
		botao.pressed.connect(_mudar.bind(p["id"], passo))
		cima.add_child(botao)
		if passo < 0:
			cima.add_child(valor)
		else:
			linha.set_meta("proxima", botao)
	if p["texto"] != "":
		var texto: Label = Label.new()
		texto.text = p["texto"]
		texto.theme_type_variation = &"Discreto"
		texto.add_theme_font_size_override("font_size", 16)
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		linha.add_child(texto)
	linha.set_meta("peca", p["id"])
	linha.set_meta("valor", valor)
	return linha


func _criar_tela() -> void:
	var fundo: TextureRect = TextureRect.new()
	var degrade: GradientTexture2D = GradientTexture2D.new()
	degrade.gradient = Gradient.new()
	degrade.gradient.colors = [Color(0.05, 0.06, 0.08, 0.96), Color(0.05, 0.06, 0.08, 0)]
	degrade.gradient.offsets = [0.72, 1.0]
	fundo.texture = degrade
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.anchor_bottom = 1.0
	fundo.offset_right = 680.0
	add_child(fundo)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.anchor_bottom = 1.0
	coluna.offset_left = 40.0
	coluna.offset_top = 14.0
	coluna.offset_right = 530.0
	coluna.offset_bottom = -18.0
	coluna.add_theme_constant_override("separation", 8)
	add_child(coluna)
	_titulo = Label.new()
	_titulo.theme_type_variation = &"Titulo"
	coluna.add_child(_titulo)
	_abas = HBoxContainer.new()
	coluna.add_child(_abas)
	for aba: Oficina.Aba in Oficina.ABAS:
		var botao: Button = Button.new()
		botao.text = Oficina.ABAS[aba]
		botao.toggle_mode = true
		botao.custom_minimum_size.y = 48
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botao.pressed.connect(_mostrar_aba.bind(aba))
		_abas.add_child(botao)
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.follow_focus = true
	coluna.add_child(rolagem)
	_linhas = VBoxContainer.new()
	_linhas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_linhas.add_theme_constant_override("separation", 10)
	rolagem.add_child(_linhas)
	var rodape: HBoxContainer = HBoxContainer.new()
	coluna.add_child(rodape)
	for caso: Array in [["Voltar", fechar], ["Tudo original", func() -> void: _trocar({})]]:
		var botao: Button = Button.new()
		botao.text = caso[0]
		botao.custom_minimum_size.y = 48
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botao.pressed.connect(caso[1])
		rodape.add_child(botao)

	var cartao: PanelContainer = PanelContainer.new()
	cartao.theme_type_variation = &"Cartao"
	cartao.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cartao.offset_left = -600.0
	cartao.offset_right = -28.0
	cartao.offset_top = -30.0
	cartao.offset_bottom = -24.0
	cartao.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(cartao)
	var lado: VBoxContainer = VBoxContainer.new()
	cartao.add_child(lado)
	_numeros = Label.new()
	_numeros.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lado.add_child(_numeros)
	_grafico = GraficoRolo.new()
	_grafico.custom_minimum_size = Vector2(0, 170)
	_grafico.rolo = Rolo.new()
	lado.add_child(_grafico)
	var baixo: HBoxContainer = HBoxContainer.new()
	lado.add_child(baixo)
	_medido = Label.new()
	_medido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_medido.custom_minimum_size.y = 56
	_medido.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	baixo.add_child(_medido)
	_puxar = Button.new()
	_puxar.theme_type_variation = &"BotaoPrincipal"
	_puxar.text = "Ligar o rolo"
	_puxar.custom_minimum_size = Vector2(190, 56)
	_puxar.pressed.connect(_ligar_rolo)
	baixo.add_child(_puxar)
