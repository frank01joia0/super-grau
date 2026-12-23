extends "res://tests/testes_manobras.gd"
## Regras dos modos, corrida dirigida do começo ao fim, metas, tutorial e menus, na cena principal.

var _jogo: Node
var _partida: Partida


## Vale para a cena principal: ela escolhe a moto salva aqui, antes de qualquer _ready.
func _enter_tree() -> void:
	_conferir("opções salvas já lidas quando a cena entra", InputMap.has_action(&"acelerador"), "")


func _ready() -> void:
	Recordes.caminho = "user://recordes_teste.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Recordes.caminho))
	_regras()
	Controles.moto = "cg_150"
	Controles.vista = Controles.Vista.ATRAS
	Controles.ajuda = Moto.Ajuda.INICIANTE
	Controles.modo_cambio = TremDeForca.Modo.AUTOMATICO
	Partida.no_menu = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://pista/jogo.tscn")
	await _cena()
	await _menus()
	await _aparencia()
	await _efeitos()
	await _corrida()
	await _treino()
	await _disputa()
	await _entregas()
	await _tutorial()
	print("FALHAS MODOS: %d" % _falhas)
	_moto = null
	_jogo.free()
	await _encerrar()


func _regras() -> void:
	var j: Array[Dictionary] = [
		{ "n": "a", "portao": 3, "tempo": 0, "pontos": 9 }, { "n": "b", "portao": 15, "tempo": 9000, "pontos": 1 },
		{ "n": "c", "portao": 7, "tempo": 0, "pontos": 5 }, { "n": "d", "portao": 15, "tempo": 8000, "pontos": 0 }]
	var ordem: Callable = func(modo: Modos.Modo) -> String:
		return "".join(Modos.classificar(modo, j).map(func(x: Dictionary) -> String: return x["n"]))
	_conferir("ordem da corrida e da disputa", ordem.call(Modos.Modo.CORRIDA) == "dbca" and ordem.call(Modos.Modo.MANOBRAS) == "acbd", "")
	var p: Vector3 = Modos.PORTOES[0]
	_conferir("portão vale mesmo passando rápido e não vale de longe", Modos.cruzou(0, p + Vector3(2, 0, 40), p + Vector3(2, 0, -40))
		and not Modos.cruzou(0, p + Vector3(12, 0, 40), p + Vector3(12, 0, -40)) and not Modos.cruzou(Modos.PORTOES.size(), p, p), "")
	_conferir("relógio", Modos.relogio(83.46) == "1:23,4" and Modos.relogio(-2.0) == "0:00,0", Modos.relogio(83.46))
	var ok: bool = Recordes.melhorar("corrida", "x", 90.0, true) and not Recordes.melhorar("corrida", "x", 95.0, true) \
		and Recordes.melhorar("corrida", "x", 80.0, true) and not Recordes.melhorar("corrida", "x", 0.0, true)
	Recordes._arquivo = null
	_conferir("recorde só melhora e fica salvo", ok and Recordes.ler("corrida", "x") == 80.0, "")


func _menus() -> void:
	var inicial: CanvasLayer = _jogo.get_node("MenuInicial")
	var pausa: CanvasLayer = _jogo.get_node("MenuPausa")
	var rede: CanvasLayer = _jogo.get_node("MenuRede")
	_conferir("abre no menu, com a moto parada", inicial.visible and Partida.no_menu and not get_tree().paused, "")
	for caso: Array in [["Opcoes", pausa], ["Multiplayer", rede]]:
		(inicial.get_node("%" + caso[0]) as Button).pressed.emit()
		var abriu: bool = caso[1].visible and not inicial.visible
		get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _quadros(2)
		_conferir("%s abre, e voltar do Android traz ao menu" % caso[0], abriu and inicial.visible and not caso[1].visible and not get_tree().paused, "")
	(inicial.get_node("%Opcoes") as Button).pressed.emit()
	(pausa.get_node("%Creditos") as Button).pressed.emit()
	var creditos: AcceptDialog = pausa._creditos
	var texto: String = pausa._texto_dos_creditos()
	var abriram: bool = creditos.visible and "Freesound" in texto and "Permission is hereby granted" in texto
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _quadros(2)
	_conferir("créditos abrem, e voltar fecha só eles", abriram and not creditos.visible and pausa.visible, "")
	pausa._alternar()
	(inicial.get_node("%Anterior") as Button).pressed.emit()
	await _cena()
	_conferir("seta troca a moto sem sair do menu", _moto.dados.id() == "s1000rr" and _jogo.get_node("MenuInicial").visible, _moto.dados.id())
	(_jogo.get_node("MenuInicial/%Proxima") as Button).pressed.emit()
	await _cena()
	await _passos(60)
	_conferir("a cidade é aproveitada e segura a moto", _moto.global_position.y > -0.1 and _jogo.has_node("Pista"), "%.2f" % _moto.global_position.y)


func _aparencia() -> void:
	var cores: Node = _jogo.get_node("MenuInicial/%Cores")
	(cores.get_child(2) as Button).pressed.emit()
	var visual: VisualMoto = _moto.get_node("Visual") as VisualMoto
	_conferir("cor escolhida pinta a moto na hora e fica salva", visual._materiais["Pintura"].albedo_color == Catalogo.CORES[2] and Controles.cores["cg_150"] == 2, "")
	Controles.mudar_cor(0)
	_conferir("cor original volta", visual._materiais["Pintura"].albedo_color == _moto.dados.cor, "")
	# Em cada distância, cada peça tem exatamente um nível à mostra, em todas as motos e qualidades.
	for id: String in Catalogo.ids():
		var moto: Moto = MotosRemotas.CENA_MOTO.instantiate() as Moto
		moto.dados = Catalogo.dados(id)
		moto.remota = true
		_jogo.add_child(moto)
		for nivel: Qualidade.Nivel in Qualidade.NOMES:
			Controles.qualidade = nivel
			Controles.video_alterado.emit()
			var fator: float = Qualidade.ALCANCE[nivel]
			var contas: Array[int] = []
			for metros: float in [5.0, 25.0, 80.0]:
				contas.append(moto.find_children("*", "MeshInstance3D", true, false).filter(func(no: Node) -> bool:
					var malha: MeshInstance3D = no as MeshInstance3D
					var d: float = metros * fator
					return d >= malha.visibility_range_begin and (malha.visibility_range_end == 0.0 or d < malha.visibility_range_end)).size())
			_conferir("%s, qualidade %s: três níveis" % [id, Qualidade.NOMES[nivel]], contas[0] >= 18 and contas[1] == 5 and contas[2] == 2, str(contas))
		moto.free()
	Controles.quadros = 30
	Controles.video_alterado.emit()
	_conferir("limite de 30 FPS vale", Engine.max_fps == 30, "")
	Controles.salvar_opcoes()
	Controles.quadros = 0
	Controles.carregar(Controles.ARQUIVO)
	_conferir("opções de vídeo ficam salvas", Controles.quadros == 30, "")
	Controles.quadros = 0
	Controles.video_alterado.emit()
	Qualidade.pedir_compativel(true)
	var pediu: bool = Qualidade.pediu_compativel()
	Qualidade.pedir_compativel(false)
	_conferir("vídeo compatível liga e desliga", pediu and not Qualidade.pediu_compativel(), "")
	await _passos(2)


func _efeitos() -> void:
	_partida.iniciar(Modos.Modo.LIVRE)
	await _passos(5)
	Input.action_press("seta_direita")
	await _passos(2)
	Input.action_release("seta_direita")
	_conferir("seta liga", _moto.seta == 1, "")
	_moto.sinalizar(-1)
	_moto.reposicionar(Transform3D(Basis.IDENTITY, Vector3(80, 0.05, 120)), 6.0)
	_conferir("voltar apaga a seta", _moto.seta == 0, "")
	# Curva fechada para a esquerda, na área de manobras.
	_moto.reposicionar(Transform3D(Basis.IDENTITY, Vector3(80, 0.05, -80)), 6.0)
	_moto.sinalizar(-1)
	_comandar("esquerda", 0.8)
	_comandar("acelerador", 0.3)
	await _passos(60)
	var ligada: bool = _moto.seta == -1
	await _passos(180)
	_comandar("esquerda", 0.0)
	await _passos(90)
	_conferir("seta apaga sozinha depois da curva", ligada and _moto.seta == 0, "")
	var efeitos: Node = _moto.get_node("Efeitos")
	_moto.reposicionar(Transform3D(Basis.IDENTITY, Vector3(80, 0.05, -80)), 15.0)
	_comandar("acelerador", 0.0)
	_comandar("freio_traseiro", 1.0)
	var fumou: bool = false
	for i: int in 60:
		await _passos(1)
		fumou = fumou or efeitos._fumaca.emitting
	_conferir("pneu travado faz fumaça no asfalto", fumou and not efeitos._poeira.emitting, "")
	_soltar_tudo()
	_moto.reposicionar(Transform3D(Basis.IDENTITY, Vector3(-30, 0.05, -160)), 10.0)
	await _passos(40)
	_conferir("rodar na terra levanta poeira", efeitos._poeira.emitting and not efeitos._fumaca.emitting, "")
	_partida.iniciar(Modos.Modo.LIVRE)
	await _passos(5)
	_conferir("parada não solta nada", not efeitos._poeira.emitting and not efeitos._fumaca.emitting and not efeitos._faisca.emitting, "")
	_jogo._ir_ao_menu()
	await _cena()


func _corrida() -> void:
	(_jogo.get_node("MenuInicial/%Corrida") as Button).pressed.emit()
	await _passos(2)
	var presos: Array[int] = []
	for i: int in Modos.PORTOES.size():
		var busca: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		busca.shape = BoxShape3D.new()
		(busca.shape as BoxShape3D).size = Vector3(5, 1.2, 2.2)
		busca.transform = Modos.volta(Modos.Modo.CORRIDA, -1, i + 1).translated(Vector3.UP)
		busca.collision_mask = Cidade.CAMADA_PAREDE
		if not _moto.get_world_3d().direct_space_state.intersect_shape(busca, 1).is_empty():
			presos.append(i + 1)
	_conferir("portões livres", presos.is_empty(), str(presos))
	Input.action_press("acelerador")
	await _passos(int(Modos.CONTAGEM * 120.0) - 20)
	_conferir("na contagem a moto não sai", _partida.contagem() == "1" and _moto.global_position.distance_to(Cidade.LARGADA) < 0.3, _partida.contagem())
	var estrada: Curve3D = (_jogo.get_node("Pista") as Cidade).estrada
	var voltou: bool = false
	var passos: int = 0
	while not _partida.fim and passos < 120 * 200:
		if _partida.portao == 8 and not voltou:
			voltou = true
			Input.action_press("reiniciar")
			await _passos(2)
			Input.action_release("reiniciar")
			_conferir("voltar leva ao último portão", _moto.global_position.distance_to(Modos.PORTOES[7]) < 1.0 and _partida.portao == 8, "")
		if _moto.caido:
			break
		var aqui: Vector3 = _moto.global_position
		var alvo: Vector3 = Modos.PORTOES[_partida.portao]
		# Na terra, segue a curva da estrada; na avenida, a faixa da direita.
		if _partida.portao >= 6 and _partida.portao < Modos.PORTOES.size() - 3:
			alvo = estrada.sample_baked(estrada.get_closest_offset(aqui) + (8.0 if _sentido(estrada) else -8.0))
		var rumo: float = (-_moto.global_basis.z).signed_angle_to((alvo - aqui).slide(Vector3.UP), Vector3.DOWN)
		var limite: float = 7.0 if absf(rumo) > 0.35 or _partida.portao in [5, 6, 12, 13] else 15.0
		_comandar("direita", clampf(rumo * 2.0, 0.0, 1.0))
		_comandar("esquerda", clampf(-rumo * 2.0, 0.0, 1.0))
		_comandar("acelerador", 0.7 if _moto.velocidade() < limite else 0.0)
		_comandar("freio_traseiro", 0.6 if _moto.velocidade() > limite + 2.0 else 0.0)
		await _passos(1)
		passos += 1
	_soltar_tudo()
	_conferir("dá para dirigir a corrida inteira", _partida.fim and not _moto.caido,
		"portão %d, %s, em %s" % [_partida.portao, Modos.relogio(_partida.tempo), _moto.global_position])
	_conferir("chegada mostra o tempo e guarda o recorde", _jogo.get_node("Resultado").visible and _partida.recorde_novo
		and Recordes.ler("corrida", "cg_150") == _partida.tempo, "")
	(_jogo.get_node("Resultado/%Repetir") as Button).pressed.emit()
	await _passos(2)
	_conferir("de novo volta à contagem", _partida.contagem() == "3" and _partida.portao == 0 and not _jogo.get_node("Resultado").visible, "")


func _sentido(estrada: Curve3D) -> bool:
	return estrada.sample_baked(0.0).distance_to(Modos.PORTOES[5]) < estrada.sample_baked(estrada.get_baked_length()).distance_to(Modos.PORTOES[5])


func _treino() -> void:
	_partida.iniciar(Modos.Modo.TREINO)
	await _passos(30)
	_conferir("treino começa no pátio, na primeira meta", _moto.global_position.distance_to(Modos.PATIO) < 0.5 and _partida.instrucao() == Partida.METAS[0][0], "")
	await _dar_grau(1.6)
	_conferir("grau de 1 s cumpre só a primeira meta", Partida.metas_cumpridas() == 1 and _partida.instrucao() == Partida.METAS[1][0],
		"%d metas" % Partida.metas_cumpridas())
	_conferir("melhor manobra fica salva", Recordes.ler("manobra", "melhor") > 0.0, "")


func _disputa() -> void:
	_partida.iniciar(Modos.Modo.MANOBRAS)
	await _passos(int(Modos.CONTAGEM * 120.0) + 10)
	await _dar_grau(1.5)
	var pontos: int = _moto.pontuacao.total
	_partida.tempo = Modos.DURACAO_MANOBRAS - 0.1
	await _passos(30)
	_conferir("disputa acaba no tempo e guarda os pontos", _partida.fim and pontos > 0 and Recordes.ler("manobras", "cg_150") == pontos, "%d" % pontos)
	(_jogo.get_node("Resultado/%Menu") as Button).pressed.emit()
	await _cena()
	_conferir("do resultado volta ao menu", Partida.no_menu and _jogo.get_node("MenuInicial").visible, "")


## Pega e entrega um pedido inteiro, e deixa outro vencer.
func _entregas() -> void:
	(_jogo.get_node("MenuInicial/%Entregas") as Button).pressed.emit()
	await _passos(5)
	var e: Entrega = _partida.entrega
	_conferir("entregas começam com um pedido e a marca na loja", e != null and _partida._marca.visible and _partida._marca.global_position.distance_to(e.de) < 0.1
		and "Pegue" in _partida.instrucao(), _partida.instrucao())
	_moto.reposicionar(Transform3D(Basis.IDENTITY, e.de))
	await _passos(5)
	_conferir("pegou: a marca vai para o cliente", e.levando and _partida.alvo() == e.ate and _partida._marca.global_position.distance_to(e.ate) < 0.1, "")
	_moto.reposicionar(Transform3D(Basis.IDENTITY, e.ate))
	await _passos(5)
	_conferir("entregou: ganha, guarda e vem outro", _partida.entrega != e and Partida.dinheiro() == e.valor and Recordes.ler("entregas", "feitas") == 1.0,
		"R$ %d" % Partida.dinheiro())
	e = _partida.entrega
	_moto.reposicionar(Transform3D(Basis.IDENTITY, e.de))
	await _passos(5)
	_moto.reposicionar(Transform3D(Basis.IDENTITY, Cidade.LARGADA))
	e.faltam = 0.05
	await _passos(30)
	_conferir("venceu: não ganha e vem outro", _partida.entrega != e and Partida.dinheiro() < e.valor + 100 and Recordes.ler("entregas", "feitas") == 1.0, "")
	_partida.iniciar(Modos.Modo.LIVRE)
	await _passos(3)
	_conferir("em outro modo não sobra pedido", _partida.entrega == null and not _partida._marca.visible and not _partida.alvo().is_finite(), "")
	_jogo._ir_ao_menu()
	await _cena()


## Um aluno que só faz o que a tela pede.
func _tutorial() -> void:
	(_jogo.get_node("MenuInicial/%Tutorial") as Button).pressed.emit()
	await _cena()
	_conferir("tutorial é na Sahara", _moto.dados.id() == Partida.MOTO_TUTORIAL and Controles.moto == "cg_150", "")
	var vistos: Array[int] = []
	var passos: int = 0
	while not _partida.fim and passos < 120 * 90 and not _moto.caido:
		if _partida.passo not in vistos:
			vistos.append(_partida.passo)
			_soltar_tudo()
			await _passos(20)
		match _partida.passo:
			0:
				_comandar("acelerador", 1.0)
			1:
				_comandar("freio_dianteiro", 0.5)
				_comandar("freio_traseiro", 0.5)
			2:
				_comandar("embreagem", 1.0)
				_comandar("acelerador", 1.0)
			3:
				_comandar("acelerador", 1.0)
				_comandar("corpo_tras", 1.0)
				_comandar("embreagem", 1.0)
				await _passos(90)
				_comandar("embreagem", 0.0)
				await _passos(180)
			4:
				_comandar("acelerador", 1.0)
				_comandar("corpo_tras", 1.0)
			5:
				_comandar("acelerador", 0.6 if _moto.dianteira.no_chao else 0.0)
			6:
				_comandar("corpo_frente", 1.0)
				await _passos(40)
				_comandar("freio_dianteiro", 1.0)
				await _passos(110)
				_comandar("freio_dianteiro", 0.0)
				_comandar("corpo_frente", 0.0)
				await _passos(120)
		await _passos(1)
		passos += 1
	_soltar_tudo()
	_conferir("tutorial vai do começo ao fim", _partida.fim and vistos.size() == Partida.PASSOS_TUTORIAL.size() and Recordes.ler("tutorial", "feito") == 1.0,
		"passo %d, caiu %s, em %s" % [_partida.passo, _moto.caido, _moto.global_position])
	for texto: String in Partida.PASSOS_TUTORIAL:
		if texto.format(_partida._nomes()).contains("{"):
			_conferir("texto do tutorial sem nome trocado", false, texto)
	(_jogo.get_node("Resultado/%Repetir") as Button).pressed.emit()
	await _cena()
	_conferir("do tutorial vai ao treino, com a moto escolhida", Partida.modo == Modos.Modo.TREINO and _moto.dados.id() == "cg_150", _moto.dados.id())


func _dar_grau(segundos: float) -> void:
	_comandar("embreagem", 1.0)
	_comandar("acelerador", 1.0)
	_comandar("corpo_tras", 1.0)
	await _passos(100)
	_comandar("embreagem", 0.0)
	await _passos(int(segundos * 120.0) + 30)
	_soltar_tudo()
	await _passos(240)


func _comandar(acao: String, forca: float) -> void:
	if forca > 0.0:
		Input.action_press(acao, forca)
	else:
		Input.action_release(acao)


func _soltar_tudo() -> void:
	for acao: String in Controles.NOMES:
		Input.action_release(acao)


## Espera a cena, que pode estar sendo recarregada.
func _cena() -> void:
	await _quadros(4)
	_jogo = get_tree().current_scene
	_moto = _jogo.get_node("Moto") as Moto
	_partida = _jogo.get_node("Partida") as Partida


func _quadros(quantos: int) -> void:
	for i: int in quantos:
		await get_tree().physics_frame
		await get_tree().process_frame
