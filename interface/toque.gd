class_name Toque
extends Control
## Controles na tela: cada dedo segura uma peça e aciona as mesmas ações do teclado.
## No modo de ajuste, arrastar move a peça e dois dedos mudam o tamanho.

signal ajuste_terminado

enum Tipo { ALAVANCA, BOTAO }

## Tipo, tamanho em pontos, texto. O nome da peça é o da ação, menos `guidao`, que junta direção e corpo.
const PECAS: Dictionary[String, Array] = {
	"guidao": [Tipo.ALAVANCA, Vector2(210, 210), ""],
	"esquerda": [Tipo.BOTAO, Vector2(130, 130), ""],
	"direita": [Tipo.BOTAO, Vector2(130, 130), ""],
	"corpo_tras": [Tipo.BOTAO, Vector2(84, 84), "CORPO"],
	"corpo_frente": [Tipo.BOTAO, Vector2(84, 84), "CORPO"],
	"acelerador": [Tipo.BOTAO, Vector2(150, 150), "GÁS"],
	"freio_dianteiro": [Tipo.BOTAO, Vector2(120, 120), "FREIO D"],
	"freio_traseiro": [Tipo.BOTAO, Vector2(120, 120), "FREIO T"],
	"embreagem": [Tipo.BOTAO, Vector2(120, 120), "EMBR."],
	"grau": [Tipo.BOTAO, Vector2(112, 112), "GRAU"],
	"rl": [Tipo.BOTAO, Vector2(112, 112), "RL"],
	"re": [Tipo.BOTAO, Vector2(112, 112), "RÉ"],
	"zerinho": [Tipo.BOTAO, Vector2(112, 112), "ZERINHO"],
	"estilo": [Tipo.BOTAO, Vector2(112, 112), "ESTILO"],
	"subir_marcha": [Tipo.BOTAO, Vector2(92, 92), "+"],
	"descer_marcha": [Tipo.BOTAO, Vector2(92, 92), "−"],
	"partida": [Tipo.BOTAO, Vector2(150, 80), "PARTIDA"],
	"reiniciar": [Tipo.BOTAO, Vector2(110, 60), "VOLTAR"],
	"pausa": [Tipo.BOTAO, Vector2(70, 60), "II"],
	"camera": [Tipo.BOTAO, Vector2(110, 60), "CÂMERA"],
	"seta_esquerda": [Tipo.BOTAO, Vector2(80, 60), "<"],
	"seta_direita": [Tipo.BOTAO, Vector2(80, 60), ">"],
}
## Setas do modo sem alavanca, e para onde cada uma aponta (graus).
const SETAS: Dictionary[String, float] = {"esquerda": 180.0, "direita": 0.0, "corpo_tras": 90.0, "corpo_frente": -90.0}
const EIXOS_GUIDAO: Array[String] = ["esquerda", "direita", "corpo_tras", "corpo_frente"]
const FOLGA_DIRECAO: float = 0.08
## Maior que a da direção, para o polegar não mover o corpo sem querer.
const FOLGA_CORPO: float = 0.4
const INCLINACAO_TOTAL: float = deg_to_rad(28.0)
const FOLGA_INCLINACAO: float = 0.06
const ESCALA_MIN: float = 0.5
const ESCALA_MAX: float = 2.2
const FUNDO: Color = Color(0.05, 0.06, 0.08, 0.5)
const BORDA: Color = Color(1, 1, 1, 0.55)
const CHEIO: Color = Color(1.0, 0.76, 0.1, 0.85)
const FONTE: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
## Pedais com cor própria, para achar com o canto do olho.
const CORES: Dictionary[String, Color] = {
	"acelerador": Color(1.0, 0.76, 0.1, 0.9), "freio_dianteiro": Color(1.0, 0.36, 0.27, 0.9), "freio_traseiro": Color(1.0, 0.36, 0.27, 0.9),
}

## Peças com desenho de moto, e quanto ela está empinada (graus).
const DESENHOS: Dictionary[String, float] = {"grau": 38.0, "rl": -32.0, "re": 0.0, "estilo": 38.0, "zerinho": 0.0}

@export var moto: Moto
## Com um destes aberto, a tela é do menu. Em sala o jogo não pausa, então é preciso soltar tudo.
@export var menus: Array[CanvasLayer]

var ajustando: bool = false
## Dedo → peça que ele segura.
var _dedos: Dictionary[int, String] = {}
var _posicoes: Dictionary[int, Vector2] = {}
var _valores: Dictionary[String, float] = {}
var _alavanca: Vector2 = Vector2.ZERO
var _escolhida: String = ""
var _lateral: float = 0.0
var _cortava: bool = false
var _barra_ajuste: PanelContainer
var _nome_ajuste: Label
var _tamanho: HSlider
var _todos: CheckButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for menu: CanvasLayer in menus:
		menu.visibility_changed.connect(_soltar_tudo)
	moto.bateu.connect(func(forca: float) -> void: _vibrar(roundi(clampf(forca * 25.0, 30.0, 250.0)), clampf(forca / 8.0, 0.2, 1.0)))
	_montar_ajuste()


func _montar_ajuste() -> void:
	_barra_ajuste = PanelContainer.new()
	_barra_ajuste.theme_type_variation = &"Cartao"
	_barra_ajuste.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_barra_ajuste.offset_top = 120.0
	_barra_ajuste.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_barra_ajuste)
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	_barra_ajuste.add_child(coluna)
	var dica: Label = Label.new()
	dica.text = "Arraste um botão para mudar o lugar. Toque nele e use a barra para mudar o tamanho."
	dica.theme_type_variation = &"Discreto"
	coluna.add_child(dica)
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	coluna.add_child(linha)
	_nome_ajuste = Label.new()
	_nome_ajuste.custom_minimum_size.x = 250.0
	linha.add_child(_nome_ajuste)
	_tamanho = HSlider.new()
	_tamanho.min_value = ESCALA_MIN * 100.0
	_tamanho.max_value = ESCALA_MAX * 100.0
	_tamanho.step = 5.0
	_tamanho.custom_minimum_size = Vector2(260, 56)
	_tamanho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tamanho.focus_mode = Control.FOCUS_NONE
	_tamanho.value_changed.connect(func(valor: float) -> void: _mudar_tamanho(valor / 100.0))
	linha.add_child(_tamanho)
	_todos = CheckButton.new()
	_todos.text = "Todos"
	_todos.focus_mode = Control.FOCUS_NONE
	_todos.toggled.connect(func(_ligado: bool) -> void: _mostrar_ajuste())
	linha.add_child(_todos)
	var botoes: HBoxContainer = HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 14)
	coluna.add_child(botoes)
	for item: Array in [["Restaurar este", _restaurar_escolhida], ["Restaurar todos", _restaurar], ["Pronto", _terminar_ajuste]]:
		var botao: Button = Button.new()
		botao.text = item[0]
		botao.custom_minimum_size = Vector2(0, 56)
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botao.focus_mode = Control.FOCUS_NONE
		botao.pressed.connect(item[1])
		botoes.add_child(botao)
	_barra_ajuste.hide()


func _notification(o_que: int) -> void:
	if o_que in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_soltar_tudo()


func _process(_delta: float) -> void:
	visible = Controles.usando_toque and (not Partida.no_menu or ajustando)
	if visible:
		queue_redraw()


func _physics_process(delta: float) -> void:
	if ajustando or not visible:
		return
	if Controles.direcao == Controles.Direcao.INCLINACAO:
		var alvo: float = direcao_da_inclinacao(Input.get_accelerometer())
		_lateral = lerpf(_lateral, alvo, 1.0 - exp(-14.0 * delta))
		_eixo("esquerda", "direita", _lateral)
	var cortando: bool = moto.trem.cortando
	if cortando and not _cortava:
		_vibrar(25, 0.35)
	_cortava = cortando


func _input(evento: InputEvent) -> void:
	if menus.any(func(menu: CanvasLayer) -> bool: return menu.visible):
		return
	if evento is InputEventScreenTouch:
		var toque: InputEventScreenTouch = evento
		if toque.pressed and not toque.canceled:
			_apertar(toque.index, toque.position)
		else:
			_soltar(toque.index)
	elif evento is InputEventScreenDrag:
		var arrasto: InputEventScreenDrag = evento
		_arrastar(arrasto.index, arrasto.position)


func comecar_ajuste() -> void:
	_soltar_tudo()
	ajustando = true
	_escolhida = "acelerador"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mostrar_ajuste()
	_barra_ajuste.show()


## Direção de -1 a 1 pela gravidade medida no aparelho deitado. Lado direito para baixo vira à direita.
static func direcao_da_inclinacao(gravidade: Vector3) -> float:
	if gravidade.length() < 1.0:
		return 0.0
	var angulo: float = asin(clampf(gravidade.x / gravidade.length(), -1.0, 1.0))
	return _com_folga(angulo / INCLINACAO_TOTAL, FOLGA_INCLINACAO)


## Retângulo da peça na tela, dentro da área sem recortes.
func area(peca: String) -> Rect2:
	var livre: Rect2 = _area_livre()
	var ajuste: Vector3 = Controles.toque[peca]
	var tamanho: Vector2 = (PECAS[peca][1] as Vector2) * ajuste.z
	var centro: Vector2 = livre.position + Vector2(ajuste.x, ajuste.y) * livre.size
	var canto: Vector2 = (centro - tamanho / 2.0).clamp(livre.position, (livre.end - tamanho).max(livre.position))
	return Rect2(canto, tamanho)


func aparece(peca: String) -> bool:
	if peca == "guidao" or peca in SETAS:
		return (peca == "guidao") != (Controles.direcao == Controles.Direcao.SETAS)
	if ajustando:
		return true
	match peca:
		"subir_marcha", "descer_marcha":
			return moto.trem.modo != TremDeForca.Modo.AUTOMATICO
		"re":
			return not moto.caido and moto.velocidade() < 2.0
		"zerinho":
			return not moto.caido and moto.manobra == 0 and (moto.queimando or moto.linear_velocity.length() < Moto.VELOCIDADE_QUEIMAR)
		"estilo":
			return moto.pontuacao.tipo == Pontuacao.Tipo.GRAU
		"partida":
			return not moto.trem.ligado and not moto.caido
	return true


static func _com_folga(valor: float, folga: float) -> float:
	return signf(valor) * clampf((absf(valor) - folga) / (1.0 - folga), 0.0, 1.0)


func _area_livre() -> Rect2:
	var tela: Rect2 = Rect2(Vector2.ZERO, size)
	var janela: Vector2 = Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") and janela.x > 0.0 and janela.y > 0.0:
		var segura: Rect2i = DisplayServer.get_display_safe_area()
		var escala: Vector2 = size / janela
		var recorte: Rect2 = tela.intersection(Rect2(Vector2(segura.position) * escala, Vector2(segura.size) * escala))
		if recorte.has_area():
			tela = recorte
	return tela.grow(-12.0)


func _apertar(dedo: int, onde: Vector2) -> void:
	var peca: String = _peca_em(onde)
	_posicoes[dedo] = onde
	if ajustando:
		if peca.is_empty() or _barra_ajuste.get_global_rect().has_point(onde):
			return
		_escolhida = peca
		_mostrar_ajuste()
	if peca.is_empty() or _dedos.values().has(peca):
		return
	_dedos[dedo] = peca
	if ajustando:
		return
	if PECAS[peca][0] == Tipo.BOTAO:
		_vibrar(15, 0.3)
		_botao(peca, true)
	else:
		_mover(peca, onde)


func _arrastar(dedo: int, onde: Vector2) -> void:
	var antes: Vector2 = _posicoes.get(dedo, onde)
	if ajustando:
		if _posicoes.size() == 2 and dedo in _posicoes:
			# Pinça: a peça escolhida acompanha a distância entre os dedos.
			var outro: Vector2 = _posicoes[_posicoes.keys().filter(func(d: int) -> bool: return d != dedo)[0]]
			_redimensionar(onde.distance_to(outro) / maxf(antes.distance_to(outro), 1.0))
		elif dedo in _dedos:
			var livre: Rect2 = _area_livre()
			var centro: Vector2 = (area(_dedos[dedo]).get_center() + onde - antes - livre.position) / livre.size
			centro = centro.clamp(Vector2.ZERO, Vector2.ONE)
			Controles.toque[_dedos[dedo]] = Vector3(centro.x, centro.y, Controles.toque[_dedos[dedo]].z)
	elif dedo in _dedos and PECAS[_dedos[dedo]][0] != Tipo.BOTAO:
		_mover(_dedos[dedo], onde)
	elif _dedos.get(dedo, "") in SETAS:
		# O polegar escorrega de uma seta para a outra sem levantar.
		var nova: String = _peca_em(onde)
		if nova in SETAS and nova != _dedos[dedo]:
			_soltar(dedo)
			_apertar(dedo, onde)
	_posicoes[dedo] = onde


func _soltar(dedo: int) -> void:
	_posicoes.erase(dedo)
	if dedo not in _dedos:
		return
	var peca: String = _dedos[dedo]
	_dedos.erase(dedo)
	if ajustando:
		return
	match PECAS[peca][0]:
		Tipo.BOTAO:
			_botao(peca, false)
		Tipo.ALAVANCA:
			_alavanca = Vector2.ZERO
			for acao: String in EIXOS_GUIDAO:
				_valor(acao, 0.0)


func _soltar_tudo() -> void:
	for dedo: int in _dedos.keys():
		_soltar(dedo)
	_posicoes.clear()
	_lateral = 0.0
	for acao: String in EIXOS_GUIDAO:
		_valor(acao, 0.0)


func _peca_em(onde: Vector2) -> String:
	var melhor: String = ""
	var menor: float = INF
	for peca: String in PECAS:
		var r: Rect2 = area(peca)
		# Folga em volta: o dedo cobre a peça e erra um pouco.
		if aparece(peca) and r.grow(14.0).has_point(onde) and r.get_center().distance_to(onde) < menor:
			menor = r.get_center().distance_to(onde)
			melhor = peca
	return melhor


func _mover(peca: String, onde: Vector2) -> void:
	var r: Rect2 = area(peca)
	_alavanca = ((onde - r.get_center()) / (r.size.x * 0.5)).limit_length(1.0)
	if Controles.direcao != Controles.Direcao.INCLINACAO:
		_eixo("esquerda", "direita", _com_folga(_alavanca.x, FOLGA_DIRECAO))
	_eixo("corpo_frente", "corpo_tras", _com_folga(_alavanca.y, FOLGA_CORPO))


func _eixo(negativa: String, positiva: String, valor: float) -> void:
	_valor(negativa, maxf(-valor, 0.0))
	_valor(positiva, maxf(valor, 0.0))


func _valor(acao: String, valor: float) -> void:
	if is_equal_approx(_valores.get(acao, 0.0), valor):
		return
	_valores[acao] = valor
	if valor > 0.0:
		Input.action_press(acao, valor)
	else:
		Input.action_release(acao)


## Como evento, para a pausa (que só ouve eventos) também receber.
func _botao(acao: String, apertado: bool) -> void:
	_valores[acao] = 1.0 if apertado else 0.0
	var evento: InputEventAction = InputEventAction.new()
	evento.action = acao
	evento.pressed = apertado
	Input.parse_input_event(evento)


func _vibrar(milissegundos: int, forca: float) -> void:
	if Controles.vibracao and Controles.usando_toque:
		Input.vibrate_handheld(milissegundos, forca)


func _redimensionar(fator: float) -> void:
	_mudar_tamanho(Controles.toque[_escolhida].z * fator)
	_mostrar_ajuste()


func _mudar_tamanho(escala: float) -> void:
	for peca: String in PECAS:
		if peca == _escolhida or _todos.button_pressed:
			Controles.toque[peca].z = clampf(escala, ESCALA_MIN, ESCALA_MAX)
	_mostrar_ajuste()


func _mostrar_ajuste() -> void:
	var nome: String = "Todos" if _todos.button_pressed else ("Alavanca" if _escolhida == "guidao" else Controles.NOMES[_escolhida])
	_nome_ajuste.text = "%s: %d%%" % [nome, roundi(Controles.toque[_escolhida].z * 100.0)]
	# Sem sinal: a barra anda de 5 em 5 e mudaria o tamanho feito com a pinça.
	_tamanho.set_value_no_signal(Controles.toque[_escolhida].z * 100.0)


func _restaurar_escolhida() -> void:
	Controles.toque[_escolhida] = Controles.TOQUE_PADRAO[_escolhida]
	_mostrar_ajuste()


func _restaurar() -> void:
	Controles.toque = Controles.TOQUE_PADRAO.duplicate()
	_mostrar_ajuste()


func _terminar_ajuste() -> void:
	_dedos.clear()
	_posicoes.clear()
	ajustando = false
	process_mode = Node.PROCESS_MODE_INHERIT
	_barra_ajuste.hide()
	Controles.salvar_opcoes()
	ajuste_terminado.emit()


func _draw() -> void:
	for peca: String in PECAS:
		if not aparece(peca):
			continue
		var r: Rect2 = area(peca)
		var valor: float = _valores.get(peca, 0.0)
		var borda: Color = CHEIO if ajustando and peca == _escolhida else BORDA
		if PECAS[peca][0] == Tipo.ALAVANCA:
			var raio: float = r.size.x / 2.0
			var centro: Vector2 = r.get_center()
			draw_circle(centro, raio, FUNDO)
			draw_arc(centro, raio, 0.0, TAU, 48, borda, 3.0, true)
			for i: int in 4:
				var d: Vector2 = Vector2.RIGHT.rotated(i * PI / 2.0)
				var p: Vector2 = centro + d * raio * 0.82
				var lado: Vector2 = d.orthogonal() * raio * 0.08
				draw_colored_polygon(PackedVector2Array([p + d * raio * 0.1, p + lado, p - lado]), BORDA)
			draw_circle(centro + _alavanca * raio * 0.6, raio * 0.36, CHEIO if _alavanca != Vector2.ZERO else BORDA)
			continue
		var caixa: StyleBoxFlat = StyleBoxFlat.new()
		var cor: Color = CORES.get(peca, BORDA)
		caixa.bg_color = CORES.get(peca, CHEIO) if valor > 0.0 else FUNDO
		caixa.border_color = borda if ajustando else cor
		caixa.set_border_width_all(4 if peca in CORES else 2)
		# Os de pilotar são redondos; os do alto, placas inclinadas.
		if r.size.x == r.size.y:
			caixa.set_corner_radius_all(roundi(r.size.x / 2.0))
		else:
			caixa.set_corner_radius_all(8)
			caixa.skew = Vector2(0.15, 0.0)
		caixa.anti_aliasing_size = 1.5
		if valor > 0.0:
			r = r.grow(-r.size.x * 0.03)
		draw_style_box(caixa, r)
		var tinta: Color = Color(0.06, 0.07, 0.09) if valor > 0.0 else Color(1, 1, 1, 0.95)
		if peca in SETAS:
			var meio: Vector2 = r.get_center() - Vector2(0, 0 if PECAS[peca][2] == "" else r.size.y * 0.12)
			var ponta: Vector2 = Vector2.from_angle(deg_to_rad(SETAS[peca])) * r.size.x * 0.24
			draw_colored_polygon(PackedVector2Array([meio + ponta, meio - ponta * 0.7 + ponta.orthogonal(), meio - ponta * 0.7 - ponta.orthogonal()]), tinta)
			var letra: int = roundi(17.0 * Controles.toque[peca].z)
			draw_string(FONTE, Vector2(r.position.x, r.end.y - r.size.y * 0.17), PECAS[peca][2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, letra, tinta)
			continue
		if peca in DESENHOS:
			_desenhar_moto(peca, r, tinta)
			continue
		var texto: String = PECAS[peca][2]
		var corpo: int = roundi((50.0 if texto.length() == 1 else (34.0 if peca == "acelerador" else 25.0)) * Controles.toque[peca].z)
		draw_string(FONTE, Vector2(r.position.x, r.get_center().y + corpo * 0.35), texto, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, corpo, tinta)


## Moto de perfil, virada para a direita, apoiada na roda que fica no chão.
func _desenhar_moto(peca: String, r: Rect2, cor: Color) -> void:
	var u: float = r.size.x / 112.0
	if peca == "zerinho":
		_desenhar_zerinho(r, u, cor)
		return
	var graus: float = DESENHOS[peca]
	var traseira: Vector2 = Vector2(-20, 0)
	var dianteira: Vector2 = Vector2(20, 0)
	var apoio: Vector2 = dianteira if graus < 0.0 else traseira
	var chao: Vector2 = r.get_center() + Vector2(0, 10) * u
	# A roda de apoio fica um pouco para o lado, para a moto caber no meio.
	var pivo: Vector2 = chao + Vector2(signf(-graus) * 13.0 if graus != 0.0 else apoio.x, 0) * u
	draw_set_transform_matrix(Transform2D(deg_to_rad(-graus), Vector2(u, u), 0.0, pivo) * Transform2D(0.0, -apoio))
	for roda: Vector2 in [traseira, dianteira]:
		draw_arc(roda, 9.0, 0.0, TAU, 24, cor, 3.5, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-27, -17), Vector2(-6, -15), Vector2(9, -20), Vector2(14, -14), Vector2(6, -3), Vector2(-8, -2)]), cor)
	draw_line(dianteira, Vector2(11, -23), cor, 3.0, true)
	draw_line(traseira, Vector2(-4, -6), cor, 3.0, true)
	# Piloto: tronco, braço e capacete.
	draw_line(Vector2(-10, -16), Vector2(-3, -31), cor, 6.0, true)
	draw_line(Vector2(-3, -30), Vector2(-24, -42) if peca == "estilo" else Vector2(11, -23), cor, 3.0, true)
	draw_circle(Vector2(1, -38), 6.0, cor)
	draw_set_transform(r.get_center(), 0.0, Vector2(u, u))
	draw_line(Vector2(-34, 21), Vector2(34, 21), cor, 2.0, true)
	if peca == "re":
		draw_line(Vector2(-22, -30), Vector2(-38, -30), cor, 4.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-46, -30), Vector2(-36, -37), Vector2(-36, -23)]), cor)
	draw_string(FONTE, Vector2(-56, 40), PECAS[peca][2], HORIZONTAL_ALIGNMENT_CENTER, 112.0, 19, cor)
	draw_set_transform(Vector2.ZERO)


## Marca de pneu em roda, com a seta do giro.
func _desenhar_zerinho(r: Rect2, u: float, cor: Color) -> void:
	draw_set_transform(r.get_center() - Vector2(0, 8) * u, 0.0, Vector2(u, u))
	for raio: float in [24.0, 15.0]:
		draw_arc(Vector2.ZERO, raio, -1.0, 4.4, 32, cor, 4.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(3, -31), Vector2(3, -9), Vector2(16, -21)]), cor)
	draw_set_transform(r.get_center(), 0.0, Vector2(u, u))
	draw_string(FONTE, Vector2(-56, 40), PECAS["zerinho"][2], HORIZONTAL_ALIGNMENT_CENTER, 112.0, 19, cor)
	draw_set_transform(Vector2.ZERO)
