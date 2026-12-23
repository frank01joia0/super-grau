extends Node3D
## Regras do servidor e interpolação, sem rede de verdade. O relógio é do teste.

var _falhas: int = 0
var _agora: int = 1000
var _salas: Salas
## peer -> lista de [método, argumentos]
var _caixa: Dictionary[int, Array] = {}
var _expulsos: Array[int] = []


func _ready() -> void:
	_pacote()
	_entrar_e_sair()
	_volta()
	_validacao()
	_pontos()
	_modos()
	_abuso()
	_fila()
	await _moto_remota()
	await _busca()
	await _telas()
	print("FALHAS REDE: %d" % _falhas)
	for filho: Node in get_children():
		filho.free()
	get_tree().current_scene.free()
	# O som precisa de um instante para soltar os laços.
	await get_tree().process_frame
	OS.delay_msec(300)
	await get_tree().process_frame
	get_tree().quit(mini(_falhas, 1))


func _pacote() -> void:
	var e: EstadoMoto = _estado(1234567, Vector3(12.345, 0.5, -630.25), Vector3(0.5, -0.2, -84.0))
	e.saltos = 200
	e.caido = true
	e.tras_na_terra = true
	e.marcha = 5
	e.seta = -1
	e.rotacao = Quaternion.from_euler(Vector3(0.7, 2.0, -0.4))
	e.finos = [-0.5, 1.0, 0.25, 0.5, 0.75, 1.0, 0.1, 0.12, 6.0, 12.0]
	var bytes: PackedByteArray = e.para_bytes()
	var v: EstadoMoto = EstadoMoto.de_bytes(bytes)
	var finos_iguais: bool = true
	for i: int in 10:
		finos_iguais = finos_iguais and absf(v.finos[i] - e.finos[i]) < 0.07
	_conferir("estado vai e volta em %d bytes" % bytes.size(), v.ms == e.ms and v.saltos == 200 and v.caido and not v.ligado
		and v.tras_na_terra and v.marcha == 5 and v.seta == -1 and v.posicao.distance_to(e.posicao) < 0.001
		and v.velocidade.distance_to(e.velocidade) < 0.02 and v.rotacao.angle_to(e.rotacao) < 0.001 and finos_iguais, "")
	var ruim: PackedByteArray = bytes.duplicate()
	ruim.encode_float(7, NAN)
	var zerado: PackedByteArray = PackedByteArray()
	zerado.resize(EstadoMoto.TAMANHO)
	_conferir("bytes impossíveis são descartados", EstadoMoto.de_bytes(ruim) == null and EstadoMoto.de_bytes(zerado) == null
		and EstadoMoto.de_bytes(bytes.slice(1)) == null and EstadoMoto.de_bytes(PackedByteArray()) == null, "")
	_conferir("nome é limpo e cortado", Salas.limpar_nome("  Zé\n\u202e do Grau muito comprido ") == "Zé do Grau mui" and Salas.limpar_nome(" \t ") == "Piloto",
		Salas.limpar_nome("  Zé\n\u202e do Grau muito comprido "))


func _entrar_e_sair() -> void:
	_nova()
	var codigo: String = _criar(10)
	_entrar(11, codigo.to_lower())
	_entrar(12, "XXXXX")
	_conferir("código leva à sala; código errado é recusado", _ultima(11, &"cli_entrou")[1] == 1 and not _ultima(12, &"cli_recusou").is_empty(), codigo)
	var outra: String = _criar(20)
	_conferir("salas diferentes não se misturam", outra != codigo and (_ultima(20, &"cli_sala")[3] as Array).size() == 1, "")
	for peer: int in range(30, 36):
		_entrar(peer, codigo)
	_entrar(40, codigo)
	_conferir("nona pessoa não entra", (_ultima(10, &"cli_sala")[3] as Array).size() == 8 and not _ultima(40, &"cli_recusou").is_empty(), "")
	_salas.comecar(11)
	_conferir("só o dono começa", _ultima(10, &"cli_comecou").is_empty() and not _salas.salas[codigo].andando, "")
	_salas.sair(10)
	_conferir("dono saiu, outro assume", _ultima(11, &"cli_sala")[0] == 1, "")
	_salas.comecar(11)
	_conferir("novo dono começa", _salas.salas[codigo].andando and _tem(35, &"cli_comecou"), "")
	_salas.sair(20)
	_conferir("sala vazia some", outra not in _salas.salas, "")
	_salas.chegou(50)
	_salas.entrar(50, Salas.VERSAO + 1, true, "", "A", "cg_150", 0, "")
	_salas.chegou(51)
	_salas.entrar(51, Salas.VERSAO, true, "", "A", "../../segredo", 0, "")
	_conferir("versão diferente e moto inventada não entram", _tem(50, &"cli_recusou") and _tem(51, &"cli_recusou"), "")


func _volta() -> void:
	_nova()
	var codigo: String = _criar(10)
	_entrar(11, codigo)
	_salas.comecar(10)
	var ficha: String = _ultima(11, &"cli_entrou")[2]
	_salas.salas[codigo].jogadores[1].pontuacao.total = 700
	_salas.caiu(11)
	_conferir("quem caiu fica marcado", _ultima(10, &"cli_sala")[3][1]["conectado"] == false, "")
	_agora += 30000
	_salas.passar()
	_entrar(12, codigo, ficha)
	_conferir("volta à mesma vaga com os pontos", _ultima(12, &"cli_entrou")[1] == 1 and _ultima(12, &"cli_sala")[3][1]["pontos"] == 700, "")
	_entrar(13, codigo, ficha)
	_conferir("a ficha tira a conexão velha", 12 in _expulsos and _ultima(13, &"cli_entrou")[1] == 1, "")
	_salas.caiu(12)
	_conferir("fim da conexão velha não derruba a nova", _salas.salas[codigo].jogadores[1].conectado, "")
	_salas.caiu(13)
	_agora += Salas.ESPERA_VOLTA + 1000
	_salas.passar()
	_conferir("depois do prazo a vaga é liberada", _salas.salas[codigo].jogadores.size() == 1, "")


func _validacao() -> void:
	_nova()
	var codigo: String = _criar(10)
	_entrar(11, codigo)
	_mandar(10, Cidade.LARGADA, Vector3.ZERO)
	_conferir("antes de começar nada é repassado", not _tem(11, &"cli_estado"), "")
	_salas.comecar(10)
	var onde: Vector3 = Cidade.LARGADA
	for i: int in 60:
		onde.z -= 25.0 / 30.0
		_mandar(10, onde, Vector3(0, 0, -25))
	var jogador: Salas.Jogador = _salas.salas[codigo].jogadores[0]
	_conferir("andar normal passa", jogador.recusados == 0 and _quantos(11, &"cli_estado") == 60, "%d" % jogador.recusados)
	_mandar(10, onde + Vector3(0, 0, -40), Vector3(0, 0, -25))
	_conferir("teletransporte é recusado e corrigido", jogador.recusados == 1 and _quantos(11, &"cli_estado") == 60
		and (_ultima(10, &"cli_corrigir")[0] as Vector3).distance_to(onde) < 0.01, "")
	_mandar(10, onde + Vector3(1, 0, 1), Vector3.ZERO, 1)
	_mandar(10, Cidade.LARGADA, Vector3.ZERO, 2)
	_conferir("levantar e voltar à largada valem", jogador.recusados == 1, "%d" % jogador.recusados)
	_mandar(10, Vector3(0, 0, -300), Vector3.ZERO, 3)
	_mandar(10, Cidade.LARGADA, Vector3(0, 0, -90), 3)
	_mandar(10, Cidade.LARGADA + Vector3(0, 90, 0), Vector3.ZERO, 3)
	_conferir("pular para longe, correr demais e voar não valem", jogador.recusados == 4, "%d" % jogador.recusados)
	# Relógio dobrado: cada passo parece dentro do limite.
	_agora += 5000
	_mandar(10, Cidade.LARGADA, Vector3.ZERO, 4)
	var antes: int = jogador.recusados
	var ms: int = _agora
	for i: int in 90:
		_agora += 33
		ms += 66
		_salas.estado(10, _bytes(ms, Cidade.LARGADA, Vector3.ZERO, 4))
	_conferir("relógio acelerado é recusado", jogador.recusados > antes + 20, "%d" % (jogador.recusados - antes))
	for id: String in Catalogo.ids():
		var finais: Dictionary[String, float] = { "cg_150": 123.0, "sahara_300": 153.0, "xj6": 220.0, "s1000rr": 309.0 }
		var limite: float = Salas.velocidade_max(id) * 3.6
		_conferir("limite de velocidade da %s tem folga" % id, limite > finais[id] * 1.05 and limite < finais[id] * 1.6, "%.0f km/h" % limite)


func _pontos() -> void:
	_nova()
	var codigo: String = _criar(10)
	_salas.comecar(10)
	var onde: Vector3 = Cidade.LARGADA
	var local: Pontuacao = Pontuacao.new()
	for i: int in 180:
		onde.z -= 10.0 / 30.0
		var grau: bool = i > 10 and i < 150
		# 2% de perda não pode mudar a conta.
		_agora += 33
		if i % 50 == 49:
			continue
		var e: EstadoMoto = _estado(_agora, onde, Vector3(0, 0, -10))
		e.frente_no_chao = not grau
		e.tras_no_chao = true
		e.marcha = 1
		e.rotacao = Quaternion(Vector3.RIGHT, deg_to_rad(40.0) if grau else 0.0)
		_salas.estado(10, e.para_bytes())
	for i: int in 6 * 120:
		var grau: bool = i > 44 and i < 600
		local.avancar(1.0 / 120.0, not grau, true, deg_to_rad(40.0) if grau else 0.0, 0.0, 10.0, 0.0, 1)
	var total: int = _salas.salas[codigo].jogadores[0].pontuacao.total
	_conferir("servidor refaz os pontos do grau", total > 200 and absf(float(total) / local.total - 1.0) < 0.08, "%d contra %d" % [total, local.total])


func _modos() -> void:
	_nova()
	var codigo: String = _criar(10)
	_entrar(11, codigo)
	_salas.mudar_modo(11, Modos.Modo.CORRIDA)
	_salas.mudar_modo(10, Modos.Modo.TUTORIAL)
	_conferir("só o dono escolhe o modo, e só os de sala", _salas.salas[codigo].proximo == Modos.Modo.LIVRE, "")
	_salas.mudar_modo(10, Modos.Modo.CORRIDA)
	_salas.comecar(10)
	var sala: Salas.Sala = _salas.salas[codigo]
	_mandar(10, Modos.PORTOES[0] + Vector3(0, 0, 10), Vector3.ZERO)
	_conferir("não sai antes do sinal verde", sala.jogadores[0].recusados == 1 and _ultima(10, &"cli_comecou")[1] == -3500, "")
	_mandar(10, Cidade.LARGADA, Vector3.ZERO)
	_mandar(11, Cidade.LARGADA, Vector3.ZERO)
	_agora = sala.verde_em
	_percorrer(10, 2)
	_conferir("servidor conta os portões", sala.jogadores[0].portao == 2 and sala.jogadores[1].portao == 0, "%d" % sala.jogadores[0].portao)
	_salas.mudar_moto(10, "xj6", 0)
	_conferir("trocar de moto recomeça a corrida", sala.jogadores[0].portao == 0, "")
	_mandar(10, Cidade.LARGADA, Vector3.ZERO, 1)
	_percorrer(10, Modos.PORTOES.size(), 1)
	_conferir("chegada tem tempo e espera os outros", sala.jogadores[0].tempo > 60000 and not sala.acabou, Modos.relogio(sala.jogadores[0].tempo / 1000.0))
	_agora += int(Modos.ESPERA_CHEGADA * 1000.0) + 100
	_salas.passar()
	_conferir("quem não chega não prende a sala", sala.acabou and _ultima(11, &"cli_sala")[6] == true, "")
	_salas.mudar_modo(10, Modos.Modo.MANOBRAS)
	_conferir("escolher o próximo modo não mexe no resultado", sala.modo == Modos.Modo.CORRIDA and sala.acabou, "")
	_salas.comecar(10)
	_agora = sala.verde_em + int(Modos.DURACAO_MANOBRAS * 1000.0) - 100
	_salas.passar()
	var antes: bool = sala.acabou
	_agora += 200
	_salas.passar()
	_conferir("disputa acaba no tempo do servidor", not antes and sala.acabou, "")


## Anda pelos portões a 20 m/s até cruzar `quantos`.
func _percorrer(peer: int, quantos: int, saltos: int = 0) -> void:
	var onde: Vector3 = Cidade.LARGADA
	for i: int in quantos:
		while onde.distance_to(Modos.PORTOES[i]) > 0.5:
			onde = onde.move_toward(Modos.PORTOES[i], 0.6)
			_mandar(peer, onde, Vector3(0, 0, -20), saltos)


func _abuso() -> void:
	_nova()
	var codigo: String = _criar(10)
	_entrar(11, codigo)
	_salas.comecar(10)
	for i: int in 500:
		_salas.estado(10, _bytes(_agora + i, Cidade.LARGADA, Vector3.ZERO, 0))
	_conferir("enxurrada de estados é cortada", _quantos(11, &"cli_estado") <= 45, "%d de 500" % _quantos(11, &"cli_estado"))
	_salas.chegou(60)
	for i: int in 40:
		_agora += 1000
		_salas.entrar(60, Salas.VERSAO, false, "AAAA%d" % (i % 10), "A", "cg_150", 0, "")
	_conferir("adivinhar códigos derruba a conexão", 60 in _expulsos, "")
	_salas.chegou(61)
	_agora += Salas.ESPERA_ENTRAR + 1000
	_salas.passar()
	_conferir("conexão parada é derrubada", 61 in _expulsos and 10 not in _expulsos, "")
	# Mensagens de quem não está em sala nenhuma.
	_salas.comecar(99)
	_salas.sair(99)
	_salas.caiu(99)
	_salas.estado(99, PackedByteArray())
	_salas.mudar_moto(99, "cg_150", 0)
	_salas.mudar_colisao(99, true)
	_conferir("desconhecido não mexe em nada", _salas.salas.size() == 1, "")


## Uma moto em curva a 25 m/s, com 75 ms de ida e volta variando e pacotes perdidos.
func _fila() -> void:
	var sorte: RandomNumberGenerator = RandomNumberGenerator.new()
	sorte.seed = 7
	var fila: FilaEstados = FilaEstados.new()
	var no_ar: Array[Array] = []
	var caminho: Callable = func(ms: float) -> Vector3:
		var a: float = ms / 1000.0 * 0.5
		return Vector3(cos(a), 0, sin(a)) * 50.0
	var pior_pulo: float = 0.0
	var pior_erro: float = 0.0
	var antes: Vector3 = Vector3.INF
	var agora: float = 0.0
	for i: int in 120 * 20:
		agora += 1000.0 / 120.0
		if i % 4 == 0 and sorte.randf() > 0.02:
			var a: float = agora / 1000.0 * 0.5
			# O relógio de quem envia começa em outro ponto.
			var e: EstadoMoto = _estado(roundi(agora) + 90000, caminho.call(agora), Vector3(-sin(a), 0, cos(a)) * 25.0)
			no_ar.append([agora + 150.0 + sorte.randf_range(-15, 15), e])
		for pacote: Array in no_ar.duplicate():
			if pacote[0] <= agora:
				fila.receber(pacote[1], roundi(agora))
				no_ar.erase(pacote)
		var visto: EstadoMoto = fila.avancar(1.0 / 120.0, roundi(agora))
		if visto == null or i < 240:
			continue
		if antes != Vector3.INF:
			pior_pulo = maxf(pior_pulo, absf(visto.posicao.distance_to(antes) - 25.0 / 120.0))
		antes = visto.posicao
		pior_erro = maxf(pior_erro, absf(visto.posicao.length() - 50.0))
	_conferir("rede ruim: a moto remota não dá pulos", pior_pulo < 0.1, "%.3f m por passo" % pior_pulo)
	_conferir("rede ruim: a moto remota fica no caminho", pior_erro < 0.15, "%.3f m" % pior_erro)
	for i: int in 240:
		agora += 1000.0 / 120.0
		fila.avancar(1.0 / 120.0, roundi(agora))
	var parada: Vector3 = fila.avancar(1.0 / 120.0, roundi(agora)).posicao
	agora += 8.0
	_conferir("sem notícias a moto para", fila.avancar(1.0 / 120.0, roundi(agora)).posicao.distance_to(parada) < 0.02, "")
	var salto: EstadoMoto = _estado(roundi(agora) + 90000, Vector3(500, 0, 0), Vector3.ZERO)
	salto.saltos = 9
	fila.receber(salto, roundi(agora) + 150)
	var no_meio: bool = false
	for i: int in 60:
		agora += 1000.0 / 120.0
		var x: float = fila.avancar(1.0 / 120.0, roundi(agora) + 150).posicao.x
		no_meio = no_meio or (x > 60.0 and x < 499.0)
	_conferir("reposicionar não desliza pelo caminho", not no_meio, "")


## A moto guiada pela rede mostra velocidade, cai, e bate só quando a colisão está ligada.
func _moto_remota() -> void:
	add_child(PistaTeste.new())
	var cena: PackedScene = load("res://motos/moto.tscn")
	var remota: Moto = cena.instantiate() as Moto
	remota.dados = Catalogo.dados("xj6")
	remota.remota = true
	add_child(remota)
	var e: EstadoMoto = _estado(0, Vector3(0, 0.02, 50), Vector3(0, 0, -20))
	for i: int in 30:
		await get_tree().physics_frame
		e.posicao.z -= 20.0 / 120.0
		e.aplicar(remota, 1.0 / 120.0)
	_conferir("moto remota sabe a própria velocidade", absf(remota.velocidade() - 20.0) < 1.0, "%.1f m/s" % remota.velocidade())
	e.velocidade = Vector3.ZERO
	var local: Moto = cena.instantiate() as Moto
	local.dados = Catalogo.dados("cg_150")
	add_child(local)
	for ligada: bool in [false, true]:
		remota.collision_layer = MotosRemotas.CAMADA_REMOTA if ligada else 0
		local.reposicionar(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, e.posicao.z + 12)), 12.0)
		for i: int in 180:
			await get_tree().physics_frame
			e.aplicar(remota, 1.0 / 120.0)
		_conferir("batida entre motos %s" % ("ligada derruba" if ligada else "desligada atravessa"), local.caido == ligada, "")
	e.caido = true
	e.aplicar(remota, 1.0 / 120.0)
	for i: int in 20:
		await get_tree().physics_frame
	var piloto: Piloto = remota.get_node("VisualPiloto") as Piloto
	_conferir("queda remota solta o piloto", remota.caido and piloto._corpos.size() == 10, "")
	e.caido = false
	e.aplicar(remota, 1.0 / 120.0)
	for i: int in 5:
		await get_tree().physics_frame
	_conferir("e ele volta para a moto", piloto._corpos.is_empty(), "")


## Procurar salas não pode travar o jogo, nem na segunda rodada, com as perguntas da primeira pendentes.
func _busca() -> void:
	var pior: int = 0
	Rede.procurando = true
	for rodada: int in 2:
		var antes: int = Time.get_ticks_msec()
		Rede._perguntar()
		pior = maxi(pior, Time.get_ticks_msec() - antes)
		await get_tree().process_frame
	Rede.procurando = false
	_conferir("procurar salas não trava", pior < 60, "%d ms, %d canais" % [pior, Rede.enderecos_locais().size() * 4])


## Cria a sala, troca de moto, começa e pausa pelos botões, na cena principal de verdade.
func _telas() -> void:
	Partida.no_menu = false
	Controles.moto = "cg_150"
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://pista/jogo.tscn")
	await _quadros(5)
	var jogo: Node = get_tree().current_scene
	jogo.get_node("MenuPausa")._alternar()
	(jogo.get_node("%Multiplayer") as Button).pressed.emit()
	var menu: CanvasLayer = jogo.get_node("MenuRede")
	_conferir("pausa leva ao multiplayer", menu.visible and not jogo.get_node("MenuPausa").visible and not get_tree().paused, "")
	# Vazio, como em quem instalou antes, é o servidor do jogo; outro escolhido fica salvo.
	var servidor: LineEdit = menu.get_node("%Servidor") as LineEdit
	for caso: Array in [["", Rede.servidor_do_jogo, ""], ["meu.servidor:99", "meu.servidor:99", "meu.servidor:99"], [Rede.servidor_do_jogo, Rede.servidor_do_jogo, ""]]:
		servidor.text = caso[0]
		menu._guardar()
		_conferir("servidor escolhido: '%s'" % caso[0], servidor.text == caso[1] and Controles.servidor == caso[2], servidor.text)
	(menu.get_node("%CriarLocal") as Button).pressed.emit()
	await _quadros(3)
	_conferir("criar sala abre a sala de espera", Rede.sou_anfitriao() and (menu.get_node("%Sala") as Control).visible
		and (menu.get_node("%Jogadores") as Label).text.contains("dono da sala"), (menu.get_node("%TituloSala") as Label).text)
	(menu.get_node("%Moto") as Button).pressed.emit()
	await _quadros(5)
	jogo = get_tree().current_scene
	menu = jogo.get_node("MenuRede")
	_conferir("trocar de moto não sai da sala", Rede.na_sala() and menu.visible and Rede.jogadores[0]["moto"] == "sahara_300"
		and (jogo.get_node("Moto") as Moto).dados.id() == "sahara_300", "")
	(menu.get_node("%Comecar") as Button).pressed.emit()
	await _quadros(3)
	var moto: Moto = jogo.get_node("Moto") as Moto
	_conferir("começar põe todos na largada", not menu.visible and Rede.andando
		and moto.global_position.distance_to(Cidade.LARGADA + Vector3(-1.2, 0, 0)) < 0.3, str(moto.global_position))
	jogo.get_node("MenuPausa")._alternar()
	_conferir("em sala o menu não para o jogo", jogo.get_node("MenuPausa").visible and not get_tree().paused, "")
	jogo.get_node("MenuPausa")._alternar()
	Rede.sair()
	await _quadros(2)
	_conferir("sair da sala volta ao jogo sozinho", not Rede.na_sala() and Rede.jogadores.is_empty() and is_instance_valid(moto), "")
	# Cada vaga da largada precisa estar livre.
	var livres: int = 0
	for vaga: int in Salas.VAGAS * 2:
		var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		consulta.shape = BoxShape3D.new()
		(consulta.shape as BoxShape3D).size = Vector3(0.9, 1.4, 2.2)
		consulta.transform.origin = Modos.largada(Modos.Modo.LIVRE if vaga < Salas.VAGAS else Modos.Modo.MANOBRAS, vaga % Salas.VAGAS).origin + Vector3(0, 0.9, 0)
		consulta.collision_mask = 3
		consulta.exclude = [moto.get_rid()]
		livres += int(moto.get_world_3d().direct_space_state.intersect_shape(consulta).is_empty())
	_conferir("as oito vagas das duas largadas estão livres", livres == Salas.VAGAS * 2, "%d" % livres)


func _quadros(quantos: int) -> void:
	for i: int in quantos:
		await get_tree().physics_frame
		await get_tree().process_frame


func _nova() -> void:
	_salas = Salas.new()
	_caixa.clear()
	_expulsos.clear()
	_salas.relogio = func() -> int: return _agora
	_salas.enviar = func(peer: int, metodo: StringName, argumentos: Array) -> void:
		if peer not in _caixa:
			_caixa[peer] = []
		_caixa[peer].append([metodo, argumentos.duplicate(true)])
	_salas.desconectar = func(peer: int) -> void: _expulsos.append(peer)


func _criar(peer: int) -> String:
	_salas.chegou(peer)
	_salas.entrar(peer, Salas.VERSAO, true, "", "J%d" % peer, "cg_150", 0, "")
	return _ultima(peer, &"cli_entrou")[0]


func _entrar(peer: int, codigo: String, ficha: String = "") -> void:
	_salas.chegou(peer)
	_salas.entrar(peer, Salas.VERSAO, false, codigo, "J%d" % peer, "cg_150", 0, ficha)


func _mandar(peer: int, onde: Vector3, velocidade: Vector3, saltos: int = 0) -> void:
	_agora += 33
	_salas.estado(peer, _bytes(_agora, onde, velocidade, saltos))


func _bytes(ms: int, onde: Vector3, velocidade: Vector3, saltos: int) -> PackedByteArray:
	var e: EstadoMoto = _estado(ms, onde, velocidade)
	e.saltos = saltos
	return e.para_bytes()


func _estado(ms: int, onde: Vector3, velocidade: Vector3) -> EstadoMoto:
	var e: EstadoMoto = EstadoMoto.new()
	e.ms = ms
	e.posicao = onde
	e.velocidade = velocidade
	return e


func _ultima(peer: int, metodo: StringName) -> Array:
	var achada: Array = []
	for m: Array in _caixa.get(peer, []):
		if m[0] == metodo:
			achada = m[1]
	return achada


func _tem(peer: int, metodo: StringName) -> bool:
	return _quantos(peer, metodo) > 0


func _quantos(peer: int, metodo: StringName) -> int:
	return _caixa.get(peer, []).filter(func(m: Array) -> bool: return m[0] == metodo).size()


func _conferir(nome: String, passou: bool, detalhe: String) -> void:
	print("%s %s  %s" % ["OK   " if passou else "FALHA", nome, detalhe])
	if not passou:
		_falhas += 1
