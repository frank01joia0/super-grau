extends Node
## Transporte (ENet) dos dois lados. O anfitrião da rede local é servidor e jogador ao mesmo tempo.

## Sala, jogadores ou situação da conexão mudaram.
signal mudou
signal comecou
## O servidor não aceitou o movimento e manda voltar.
signal corrigido(posicao: Vector3, rumo: float)
signal estado_recebido(vaga: int, estado: EstadoMoto)
signal salas_achadas

enum Situacao { FORA, CONECTANDO, NA_SALA, VOLTANDO }

const PORTA: int = 24680
## Servidor de quem não escolheu outro na tela.
var servidor_do_jogo: String = Catalogo.particular("rede", "servidor", "")
const PORTA_BUSCA: int = 24681
const PERGUNTA: String = "SUPERGRAU?"
const ESPERA_CONECTAR: float = 6.0
const ESPERA_VOLTAR: float = 3.0
## Maior que os 3 s que o sistema leva para desistir de um endereço vazio.
const INTERVALO_BUSCA: float = 4.0
## Perguntas por canal. O sistema guarda as que vão para endereço vazio, e canal cheio trava o jogo.
const PERGUNTAS_POR_CANAL: int = 64
## Sala achada some da lista se parar de responder (ms).
const VALIDADE_ACHADA: int = 9000
## Tempo de silêncio, em ms, até dar a conexão por perdida.
const SILENCIO_MIN: int = 5000
const SILENCIO_MAX: int = 10000

var situacao: Situacao = Situacao.FORA
## Última mensagem para o jogador.
var aviso: String = ""
var codigo: String = ""
var vaga: int = 0
var dono: int = 0
var colisao: bool = false
var andando: bool = false
var modo: Modos.Modo = Modos.Modo.LIVRE
## Escolhido pelo dono para a próxima partida.
var proximo_modo: Modos.Modo = Modos.Modo.LIVRE
var acabou: bool = false
## Vaga -> { nome, moto, cor, conectado, pontos, portao, tempo, ping }
var jogadores: Dictionary[int, Dictionary] = {}
## Endereço -> { nome, jogadores, ms }
var achadas: Dictionary[String, Dictionary] = {}
var procurando: bool = false:
	set = _procurar

var _salas: Salas
var _ficha: String = ""
var _endereco: String = ""
var _porta: int = PORTA
var _criar: bool = false
var _codigo_pedido: String = ""
var _tempo: float = 0.0
var _voltar_ate: int = 0
var _verde_em: int = 0
## Canal em que o anfitrião responde à busca.
var _resposta: PacketPeerUDP
## Canais de quem procura.
var _perguntas: Array[PacketPeerUDP] = []
var _tempo_busca: float = 0.0
var _segundo: float = 0.0
## Segundos sem chegar nada do servidor.
var _silencio: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Um jogador nunca fala direto com outro: tudo passa pela validação.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.connected_to_server.connect(_ao_conectar)
	# Adiado: não se fecha a conexão no meio do aviso dela. Na volta, quem conta as tentativas é o tempo.
	multiplayer.connection_failed.connect(func() -> void:
		if situacao == Situacao.CONECTANDO:
			_ao_perder(), CONNECT_DEFERRED)
	multiplayer.server_disconnected.connect(_ao_perder, CONNECT_DEFERRED)
	multiplayer.peer_connected.connect(_ao_chegar)
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		if _salas:
			_salas.caiu(id))
	Controles.moto_alterada.connect(func() -> void:
		if situacao == Situacao.NA_SALA:
			_ao_servidor(&"mudar_moto", [Controles.moto, Controles.pintura()]))
	for aviso: Signal in [Controles.cor_alterada, Controles.pecas_alteradas]:
		aviso.connect(func() -> void:
			if na_sala():
				_ao_servidor(&"mudar_moto", [Controles.moto, Controles.pintura()]))


func na_sala() -> bool:
	return situacao in [Situacao.NA_SALA, Situacao.VOLTANDO]


func sou_dono() -> bool:
	return na_sala() and dono == vaga


func sou_anfitriao() -> bool:
	return _salas != null and na_sala()


## Abre o servidor. `local`: também entra como jogador e aparece na busca da rede.
func hospedar(local: bool, porta: int = PORTA) -> Error:
	sair()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var erro: Error = peer.create_server(porta, Salas.VAGAS + 4 if local else 1024)
	if erro != OK:
		aviso = "Não foi possível abrir a sala (porta %d ocupada?)." % porta
		mudou.emit()
		return erro
	multiplayer.multiplayer_peer = peer
	_salas = Salas.new()
	_salas.so_uma = local
	_salas.enviar = _ao_cliente
	_salas.desconectar = func(id: int) -> void:
		# Depois das mensagens que ainda estão na fila.
		if id in multiplayer.get_peers():
			_enet(id).peer_disconnect_later()
	_salas.ping = func(id: int) -> int:
		return roundi(_enet(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if id in multiplayer.get_peers() else 0
	if local:
		_salas.chegou(1)
		_salas.entrar(1, Salas.VERSAO, true, "", Controles.nome, Controles.moto, Controles.pintura(), "")
		_resposta = PacketPeerUDP.new()
		if _resposta.bind(PORTA_BUSCA) != OK:
			_resposta = null
			aviso = "A sala não vai aparecer na busca. Os amigos podem entrar pelo endereço."
			mudou.emit()
	return OK


## Conecta e entra. Com `criar`, abre uma sala nova no servidor dedicado.
func conectar(endereco: String, codigo_sala: String, criar: bool) -> void:
	sair()
	endereco = endereco.strip_edges()
	_porta = PORTA
	# Nome ou IPv4 com porta: servidor.com:1234
	if endereco.count(":") == 1:
		_porta = clampi(endereco.get_slice(":", 1).to_int(), 1, 65535)
		endereco = endereco.get_slice(":", 0)
	if endereco.is_empty():
		aviso = "Digite o endereço do servidor."
		mudou.emit()
		return
	_endereco = endereco
	_codigo_pedido = codigo_sala
	_criar = criar
	situacao = Situacao.CONECTANDO
	aviso = "Conectando…"
	_ligar()
	mudou.emit()


func sair() -> void:
	procurando = false
	if _conectado():
		if _salas:
			for id: int in multiplayer.get_peers():
				_ao_cliente(id, &"cli_recusou", ["O dono fechou a sala."])
		elif na_sala():
			_ao_servidor(&"sair", [])
		# Envia o que está na fila antes de fechar.
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.flush()
	_encerrar("")


func comecar() -> void:
	_ao_servidor(&"comecar", [])


func mudar_modo(novo: Modos.Modo) -> void:
	_ao_servidor(&"mudar_modo", [novo])


## Segundos desde o sinal verde da partida; negativo na contagem.
func tempo() -> float:
	return (Time.get_ticks_msec() - _verde_em) / 1000.0


func mudar_colisao(ligada: bool) -> void:
	_ao_servidor(&"mudar_colisao", [ligada])


func enviar_estado(estado: EstadoMoto) -> void:
	if situacao == Situacao.NA_SALA and andando:
		_ao_servidor(&"estado", [estado.para_bytes()])


func quantas_salas() -> int:
	return _salas.salas.size() if _salas else 0


## Endereços deste aparelho em redes domésticas.
static func enderecos_locais() -> Array[String]:
	var lista: Array[String] = []
	for placa: Dictionary in IP.get_local_interfaces():
		# Redes de máquinas virtuais, sem amigos do outro lado.
		if ["virbr", "docker", "br-", "veth"].any(func(p: String) -> bool: return str(placa["name"]).begins_with(p)):
			continue
		for ip: String in placa["addresses"]:
			var p: PackedStringArray = ip.split(".")
			if p.size() == 4 and (p[0] == "10" or (p[0] == "192" and p[1] == "168") or (p[0] == "172" and p[1].to_int() in range(16, 32))):
				lista.append(ip)
	return lista


func _process(delta: float) -> void:
	if _salas:
		_responder_busca()
		_segundo += delta
		if _segundo >= 1.0:
			_segundo = 0.0
			_salas.passar()
	elif procurando:
		_tempo_busca -= delta
		if _tempo_busca <= 0.0:
			_tempo_busca = INTERVALO_BUSCA
			_perguntar()
		_ouvir_respostas()
	if situacao == Situacao.NA_SALA and not _salas and _conectado():
		# O ENet só confere o prazo ao reenviar, e com ping alto isso passa de 15 s.
		# O delta tem teto porque o app em segundo plano volta com um quadro enorme.
		_silencio += minf(delta, 0.25)
		if (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS) > 0:
			_silencio = 0.0
		if _silencio * 1000.0 > SILENCIO_MAX:
			_ao_perder()
	if situacao == Situacao.CONECTANDO or situacao == Situacao.VOLTANDO:
		_tempo += delta
		if _tempo > (ESPERA_CONECTAR if situacao == Situacao.CONECTANDO else ESPERA_VOLTAR):
			_ao_perder()


func _conectado() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _enet(id: int) -> ENetPacketPeer:
	return (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)


func _ligar() -> void:
	_tempo = 0.0
	_silencio = 0.0
	_fechar()
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	if peer.create_client(_endereco, _porta) == OK:
		multiplayer.multiplayer_peer = peer


func _fechar() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _encerrar(motivo: String) -> void:
	_fechar()
	_salas = null
	if _resposta:
		_resposta.close()
		_resposta = null
	situacao = Situacao.FORA
	aviso = motivo
	_ficha = ""
	codigo = ""
	andando = false
	acabou = false
	modo = Modos.Modo.LIVRE
	proximo_modo = Modos.Modo.LIVRE
	jogadores.clear()
	mudou.emit()


func _ao_conectar() -> void:
	_enet(1).set_timeout(32, SILENCIO_MIN, SILENCIO_MAX)
	var voltando: bool = situacao == Situacao.VOLTANDO
	_ao_servidor(&"entrar", [Salas.VERSAO, _criar and not voltando, codigo if voltando else _codigo_pedido,
		Controles.nome, Controles.moto, Controles.pintura(), _ficha])


func _ao_chegar(id: int) -> void:
	if _salas:
		_enet(id).set_timeout(32, SILENCIO_MIN, SILENCIO_MAX)
		_salas.chegou(id)


## Quem já estava em uma sala fica tentando voltar; quem estava entrando desiste.
func _ao_perder() -> void:
	match situacao:
		Situacao.CONECTANDO:
			_encerrar("O servidor respondeu, mas não abriu a sala. Ele pode ser de outra versão do jogo." if _conectado()
				else "Não foi possível conectar a %s." % _endereco)
		Situacao.NA_SALA:
			situacao = Situacao.VOLTANDO
			_voltar_ate = Time.get_ticks_msec() + Salas.ESPERA_VOLTA
			aviso = "Conexão perdida. Tentando voltar…"
			_ligar()
			mudou.emit()
		Situacao.VOLTANDO:
			if Time.get_ticks_msec() > _voltar_ate:
				_encerrar("A conexão com a sala foi perdida.")
			else:
				_ligar()


func _ao_servidor(metodo: StringName, argumentos: Array) -> void:
	if _salas:
		_salas.callv(metodo, [1] + argumentos)
	elif _conectado():
		Callable(self, &"rpc_id").callv([1, StringName("srv_" + metodo)] + argumentos)


func _ao_cliente(id: int, metodo: StringName, argumentos: Array) -> void:
	if id == 1:
		callv(metodo, argumentos)
	elif id in multiplayer.get_peers() and _enet(id).get_state() == ENetPacketPeer.STATE_CONNECTED:
		Callable(self, &"rpc_id").callv([id, metodo] + argumentos)


func _quem() -> int:
	return multiplayer.get_remote_sender_id()


@rpc("any_peer", "call_remote", "reliable")
func srv_entrar(versao: int, criar: bool, codigo_sala: String, nome: String, moto: String, cor: int, ficha: String) -> void:
	if _salas:
		_salas.entrar(_quem(), versao, criar and not _salas.so_uma, codigo_sala, nome, moto, cor, ficha)


@rpc("any_peer", "call_remote", "reliable")
func srv_sair() -> void:
	if _salas:
		_salas.sair(_quem())


@rpc("any_peer", "call_remote", "reliable")
func srv_mudar_moto(moto: String, cor: int) -> void:
	if _salas:
		_salas.mudar_moto(_quem(), moto, cor)


@rpc("any_peer", "call_remote", "reliable")
func srv_mudar_colisao(ligada: bool) -> void:
	if _salas:
		_salas.mudar_colisao(_quem(), ligada)


@rpc("any_peer", "call_remote", "reliable")
func srv_mudar_modo(novo: int) -> void:
	if _salas:
		_salas.mudar_modo(_quem(), novo)


@rpc("any_peer", "call_remote", "reliable")
func srv_comecar() -> void:
	if _salas:
		_salas.comecar(_quem())


@rpc("any_peer", "call_remote", "unreliable", 1)
func srv_estado(bytes: PackedByteArray) -> void:
	if _salas:
		_salas.estado(_quem(), bytes)


@rpc("authority", "call_remote", "reliable")
func cli_entrou(codigo_sala: String, minha_vaga: int, ficha: String) -> void:
	codigo = codigo_sala
	vaga = minha_vaga
	_ficha = ficha
	situacao = Situacao.NA_SALA
	aviso = ""


@rpc("authority", "call_remote", "reliable")
func cli_recusou(motivo: String) -> void:
	_encerrar.call_deferred(motivo)


@rpc("authority", "call_remote", "reliable")
func cli_sala(novo_dono: int, nova_colisao: bool, esta_andando: bool, lista: Array,
		modo_atual: int, proximo: int, ja_acabou: bool, ms: int) -> void:
	if situacao != Situacao.NA_SALA or modo_atual not in Modos.EM_SALA or proximo not in Modos.EM_SALA:
		return
	var ja_andava: bool = andando
	dono = novo_dono
	colisao = nova_colisao
	andando = esta_andando
	modo = modo_atual as Modos.Modo
	proximo_modo = proximo as Modos.Modo
	acabou = ja_acabou
	if andando and not ja_andava:
		_verde_em = Time.get_ticks_msec() - ms
	jogadores.clear()
	for item: Variant in lista:
		if not item is Dictionary:
			continue
		var j: Dictionary = item
		# A moto vira caminho de arquivo: só valem as conhecidas.
		if j.get("vaga") is int and j.get("nome") is String and j.get("moto") in Catalogo.ids() and j.get("cor") is int and Salas.cor_valida(j["cor"]) == j["cor"] \
				and j.get("conectado") is bool and j.get("pontos") is int and j.get("tempo") is int \
				and j.get("portao") is int and int(j["portao"]) in range(Modos.PORTOES.size() + 1) and j.get("ping") is int:
			j["nome"] = Salas.limpar_nome(j["nome"])
			jogadores[j["vaga"]] = j
	mudou.emit()
	# Quem entra com a partida em andamento vai direto para a pista.
	if andando and not ja_andava:
		comecou.emit()


@rpc("authority", "call_remote", "reliable")
func cli_comecou(novo_modo: int, ms: int) -> void:
	if novo_modo not in Modos.EM_SALA:
		return
	andando = true
	acabou = false
	modo = novo_modo as Modos.Modo
	_verde_em = Time.get_ticks_msec() - ms
	comecou.emit()


@rpc("authority", "call_remote", "unreliable", 1)
func cli_estado(de: int, bytes: PackedByteArray) -> void:
	var estado: EstadoMoto = EstadoMoto.de_bytes(bytes)
	if estado and de != vaga:
		estado_recebido.emit(de, estado)


@rpc("authority", "call_remote", "reliable")
func cli_corrigir(posicao: Vector3, rumo: float) -> void:
	if posicao.is_finite() and is_finite(rumo):
		corrigido.emit(posicao, rumo)


func _procurar(ligada: bool) -> void:
	if procurando == ligada:
		return
	procurando = ligada
	achadas.clear()
	_tempo_busca = 0.0
	_perguntas.clear()


## Pergunta a cada endereço da rede. Aviso geral (broadcast) seria um pacote só, mas o Android o
## descarta sem uma permissão extra.
## shortcut: supõe rede /24, a das casas; em rede maior, entrar pelo endereço.
func _perguntar() -> void:
	var enderecos: PackedStringArray = []
	for meu: String in enderecos_locais():
		for i: int in range(1, 255):
			enderecos.append("%s.%d" % [meu.get_basename(), i])
	for i: int in enderecos.size():
		@warning_ignore("integer_division")
		var canal: int = i / PERGUNTAS_POR_CANAL
		if canal == _perguntas.size():
			_perguntas.append(PacketPeerUDP.new())
			_perguntas[canal].bind(0)
		_perguntas[canal].set_dest_address(enderecos[i], PORTA_BUSCA)
		_perguntas[canal].put_packet(PERGUNTA.to_ascii_buffer())


func _responder_busca() -> void:
	while _resposta and _resposta.get_available_packet_count() > 0:
		var pacote: PackedByteArray = _resposta.get_packet()
		if pacote != PERGUNTA.to_ascii_buffer() or _salas.salas.is_empty():
			continue
		_resposta.set_dest_address(_resposta.get_packet_ip(), _resposta.get_packet_port())
		_resposta.put_packet(var_to_bytes([Salas.VERSAO, Controles.nome, jogadores.size()]))


func _ouvir_respostas() -> void:
	var agora: int = Time.get_ticks_msec()
	for canal: PacketPeerUDP in _perguntas:
		while canal.get_available_packet_count() > 0:
			var pacote: PackedByteArray = canal.get_packet()
			var ip: String = canal.get_packet_ip()
			var lido: Variant = bytes_to_var(pacote) if pacote.size() < 256 else null
			if not (lido is Array and (lido as Array).size() == 3 and lido[1] is String and lido[2] is int):
				continue
			achadas[ip] = { "nome": Salas.limpar_nome(lido[1]), "jogadores": clampi(lido[2], 0, Salas.VAGAS), "ms": agora }
	for ip: String in achadas.keys():
		if agora - int(achadas[ip]["ms"]) > VALIDADE_ACHADA:
			achadas.erase(ip)
	salas_achadas.emit()
