extends Node
## Vários dedos ao mesmo tempo, pausa, ajuste das peças e inclinação. Usa a cena real do jogo.

var _falhas: int = 0
var _jogo: Node3D
var _moto: Moto
var _toque: Toque


func _ready() -> void:
	Partida.no_menu = false
	Controles.toque = Controles.TOQUE_PADRAO.duplicate()
	Controles.direcao = Controles.Direcao.ALAVANCA
	Controles.moto = "cg_150"
	Controles.modo_cambio = TremDeForca.Modo.SEMIAUTOMATICO
	_jogo = (load("res://pista/jogo.tscn") as PackedScene).instantiate() as Node3D
	add_child(_jogo)
	_moto = _jogo.get_node("Moto") as Moto
	_toque = _jogo.get_node("CamadaToque/Toque") as Toque
	await _passos(30)
	await _dedos()
	await _setas_e_freios()
	await _pausa()
	await _ajuste()
	_opcoes()
	_inclinacao()
	print("FALHAS TOQUE: %d" % _falhas)
	_jogo.free()
	# O som precisa de um instante para soltar os laços.
	await _quadros(1)
	OS.delay_msec(300)
	await _quadros(1)
	get_tree().quit(1 if _falhas > 0 else 0)


func _dedos() -> void:
	_tocar(0, _centro("acelerador"))
	await _passos(4)
	_conferir("gás sobe em rampa", _moto.acelerador > 0.02 and _moto.acelerador < 0.5, "%.2f" % _moto.acelerador)
	_tocar(1, _centro("freio_dianteiro"))
	_tocar(3, _centro("embreagem"))
	_tocar(2, _toque.area("guidao").get_center() + Vector2(60, 0))
	_arrastar(2, _toque.area("guidao").get_center() + Vector2(200, 0))
	await _passos(60)
	_conferir("quatro dedos juntos", _moto.acelerador == 1.0 and _moto.freio_dianteiro == 1.0 and _moto.trem.manete == 1.0 and _moto.direcao > 0.95,
		"%.2f %.2f %.2f %.2f" % [_moto.acelerador, _moto.freio_dianteiro, _moto.trem.manete, _moto.direcao])
	_soltar(1)
	_soltar(3)
	await _passos(90)
	_conferir("soltar larga só aquele botão", _moto.acelerador == 1.0 and _moto.freio_dianteiro == 0.0 and _moto.trem.manete == 0.0, "")
	_arrastar(2, _toque.area("guidao").get_center() + Vector2(0, 200))
	await _passos(4)
	_conferir("alavanca para baixo leva o corpo atrás", _moto.corpo < -0.95 and _moto.direcao == 0.0, "%.2f" % _moto.corpo)
	_soltar(2)
	_soltar(0)
	await _passos(60)
	_conferir("soltar zera tudo", _moto.acelerador == 0.0 and _moto.corpo == 0.0, "")
	_conferir("zerinho aparece parada, e estilo só no grau", _toque.aparece("zerinho") and not _toque.aparece("estilo"), "")
	_conferir("ré aparece com a moto parada", _toque.aparece("re"), "")
	for caso: Array in [["grau", 1], ["rl", -1]]:
		_tocar(0, _centro(caso[0]))
		await _passos(3)
		_conferir("botão %s pede a manobra" % caso[0], _moto.manobra == caso[1], "")
		_soltar(0)
		await _passos(3)
	_conferir("soltar larga a manobra", _moto.manobra == 0, "")
	await _passos(240)
	var marcha: int = _moto.trem.marcha
	_tocar(0, _toque.area("subir_marcha").get_center())
	await _passos(3)
	_soltar(0)
	await _passos(3)
	_conferir("botão sobe a marcha uma vez", _moto.trem.marcha != marcha, "%d para %d" % [marcha, _moto.trem.marcha])


func _setas_e_freios() -> void:
	Controles.direcao = Controles.Direcao.SETAS
	_conferir("setas ficam no lugar da alavanca", _toque.aparece("esquerda") and _toque.aparece("corpo_tras") and not _toque.aparece("guidao"), "")
	_tocar(0, _centro("esquerda"))
	await _passos(3)
	_conferir("seta vira à esquerda", _moto.direcao == -1.0, "%.1f" % _moto.direcao)
	_arrastar(0, _centro("direita"))
	await _passos(3)
	_conferir("escorregar o dedo troca de seta", _moto.direcao == 1.0, "%.1f" % _moto.direcao)
	_tocar(1, _centro("corpo_tras"))
	await _passos(3)
	_conferir("corpo atrás pelo botão", _moto.corpo == -1.0, "")
	_soltar(0)
	_soltar(1)
	await _passos(3)
	_conferir("soltar as setas zera", _moto.direcao == 0.0 and _moto.corpo == 0.0, "")
	Controles.direcao = Controles.Direcao.ALAVANCA
	var onde: Vector2 = _centro("freio_dianteiro")
	Controles.inverter_freios()
	_tocar(0, onde)
	await _passos(30)
	_conferir("freios invertidos: o da direita é o traseiro", _moto.freio_traseiro == 1.0 and _moto.freio_dianteiro == 0.0, "")
	_soltar(0)
	Controles.inverter_freios()
	await _passos(30)


func _pausa() -> void:
	_tocar(0, _centro("acelerador"))
	await _passos(4)
	_tocar(1, _toque.area("pausa").get_center())
	await _quadros(3)
	_conferir("botão de pausa para o jogo e solta o gás", get_tree().paused and Input.get_action_strength("acelerador") == 0.0, "")
	_soltar(1)
	_soltar(0)
	_jogo.get_node("MenuPausa").notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _quadros(3)
	_conferir("voltar do Android fecha a pausa", not get_tree().paused, "")
	await _passos(3)


func _ajuste() -> void:
	_toque.comecar_ajuste()
	var antes: Vector2 = _toque.area("embreagem").get_center()
	_tocar(0, antes)
	_arrastar(0, antes + Vector2(150, 40))
	await _quadros(2)
	_conferir("arrastar move a peça", _toque.area("embreagem").get_center().distance_to(antes + Vector2(150, 40)) < 1.0, "")
	_tocar(1, antes + Vector2(150, 140))
	_arrastar(1, antes + Vector2(150, 190))
	await _quadros(2)
	_conferir("dois dedos aumentam a peça", absf(Controles.toque["embreagem"].z - 1.5) < 0.01, "%.2f" % Controles.toque["embreagem"].z)
	var barra: HSlider = _toque.find_children("*", "HSlider", true, false)[0] as HSlider
	barra.value = 80.0
	_conferir("a barra muda só a peça escolhida", is_equal_approx(Controles.toque["embreagem"].z, 0.8) and Controles.toque["grau"].z == 1.0, "")
	var todos: CheckButton = _toque.find_children("*", "CheckButton", true, false)[0] as CheckButton
	todos.button_pressed = true
	barra.value = 150.0
	_conferir("com Todos, muda todas", Toque.PECAS.keys().all(func(p: String) -> bool: return is_equal_approx(Controles.toque[p].z, 1.5)), "")
	_conferir("mudar o tamanho não muda o lugar", Controles.toque["grau"].x == Controles.TOQUE_PADRAO["grau"].x, "")
	todos.button_pressed = false
	_conferir("ajuste não aciona a moto", _moto.trem.manete == 0.0, "")
	_soltar(0)
	_soltar(1)


func _opcoes() -> void:
	var caminho: String = "user://teste_toque.cfg"
	Controles.direcao = Controles.Direcao.SETAS
	Controles.salvar(caminho)
	Controles.toque = Controles.TOQUE_PADRAO.duplicate()
	Controles.direcao = Controles.Direcao.ALAVANCA
	Controles.carregar(caminho)
	_conferir("ajuste e opções são salvos", absf(Controles.toque["embreagem"].z - 1.5) < 0.01 and Controles.direcao == Controles.Direcao.SETAS, "")
	var ruim: ConfigFile = ConfigFile.new()
	ruim.set_value("toque", "pausa", Vector3(9, -4, 99))
	ruim.set_value("toque", "acelerador", "x")
	ruim.save(caminho)
	Controles.toque = Controles.TOQUE_PADRAO.duplicate()
	Controles.carregar(caminho)
	_conferir("arquivo estragado não some com os botões", Controles.toque["pausa"] == Vector3(1, 0, Toque.ESCALA_MAX)
		and Controles.toque["acelerador"] == Controles.TOQUE_PADRAO["acelerador"], "%s" % Controles.toque["pausa"])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))


func _inclinacao() -> void:
	var g: float = 9.8
	_conferir("aparelho reto não vira", Toque.direcao_da_inclinacao(Vector3(0.2, -g, 0)) == 0.0, "")
	_conferir("lado direito para baixo vira à direita, até o limite",
		Toque.direcao_da_inclinacao(Vector3(g * 0.25, -g * 0.97, 0)) > 0.3 and Toque.direcao_da_inclinacao(Vector3(g, 0, 0)) == 1.0, "")
	_conferir("sem sensor não vira", Toque.direcao_da_inclinacao(Vector3.ZERO) == 0.0, "")


func _centro(peca: String) -> Vector2:
	return _toque.area(peca).get_center()


func _tocar(dedo: int, onde: Vector2, apertado: bool = true) -> void:
	var evento: InputEventScreenTouch = InputEventScreenTouch.new()
	evento.index = dedo
	evento.position = onde
	evento.pressed = apertado
	get_viewport().push_input(evento, true)


func _soltar(dedo: int) -> void:
	_tocar(dedo, Vector2.ZERO, false)


func _arrastar(dedo: int, onde: Vector2) -> void:
	var evento: InputEventScreenDrag = InputEventScreenDrag.new()
	evento.index = dedo
	evento.position = onde
	get_viewport().push_input(evento, true)


func _passos(quantos: int) -> void:
	for i: int in quantos:
		await get_tree().physics_frame


func _quadros(quantos: int) -> void:
	for i: int in quantos:
		await get_tree().process_frame


func _conferir(nome: String, certo: bool, detalhe: String) -> void:
	print("%s %s  %s" % ["OK   " if certo else "FALHA", nome, detalhe])
	if not certo:
		_falhas += 1
