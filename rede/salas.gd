class_name Salas
extends RefCounted
## O servidor do jogo, sem a parte de transporte: salas, vagas, validação e pontos.
## Roda no celular que criou a sala ou no servidor dedicado. Tudo que chega aqui é suspeito.

const VERSAO: int = 5
const VAGAS: int = 8
const SALAS_MAX: int = 200
## Sem letras e números que se confundem ao ditar.
const LETRAS: String = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const TAMANHO_CODIGO: int = 5
const NOME_MAX: int = 14
## Quanto tempo (ms) a vaga de quem caiu da rede fica guardada.
const ESPERA_VOLTA: int = 60000
const ESPERA_ENTRAR: int = 30000
const ERROS_CODIGO: int = 10
const ESTADOS_POR_SEGUNDO: float = 45.0
const PEDIDOS_POR_SEGUNDO: float = 5.0
## O tempo de corrida desconta o ping, até este limite (ms).
const PING_MAX: int = 300
## Quanto o relógio de um jogador pode correr na frente do nosso (ms) antes de ser trapaça.
const RELOGIO_MAX: float = 1000.0
const FOLGA_DISTANCIA: float = 1.5
const FOLGA_LEVANTAR: float = 4.0
const RAIO_LARGADA: float = 25.0
const ALTURA_MAX: float = 60.0
const QUEDA_MAX: float = -20.0


class Jogador:
	var peer: int
	var sala: Sala
	var vaga: int
	## Segredo que prova, na volta, que a vaga é dele.
	var ficha: String
	var nome: String
	var moto: String
	## Cor e peças: Controles.pintura.
	var cor: int = 0
	var maxima: float = 0.0
	var conectado: bool = true
	var caiu_em: int = 0
	var pontuacao: Pontuacao = Pontuacao.new()
	var ultimo: EstadoMoto
	var relogio: float = INF
	var credito: float = 0.0
	var credito_em: int = 0
	var corrigido_em: int = -10000
	var recusados: int = 0
	## Portões da corrida já cruzados e tempo de chegada (ms), zero até chegar.
	var portao: int = 0
	var tempo: int = 0


class Sala:
	var codigo: String
	var dono: int = 0
	var colisao: bool = false
	var andando: bool = false
	var modo: Modos.Modo = Modos.Modo.LIVRE
	## Escolhido pelo dono para a próxima partida.
	var proximo: Modos.Modo = Modos.Modo.LIVRE
	var verde_em: int = 0
	var primeiro_em: int = 0
	var acabou: bool = false
	var jogadores: Dictionary[int, Jogador] = {}


class Visita:
	var desde: int
	var erros: int = 0
	var credito: float = PEDIDOS_POR_SEGUNDO
	var credito_em: int


## (peer, método, argumentos)
var enviar: Callable
var desconectar: Callable
## (peer) -> ms
var ping: Callable = func(_peer: int) -> int: return 0
var relogio: Callable = Time.get_ticks_msec
## Na rede local só existe a sala do anfitrião, e se entra sem código.
var so_uma: bool = false
var salas: Dictionary[String, Sala] = {}

var _de: Dictionary[int, Jogador] = {}
var _visitas: Dictionary[int, Visita] = {}
var _sorteio: Crypto = Crypto.new()


func chegou(peer: int) -> void:
	var visita: Visita = Visita.new()
	visita.desde = relogio.call()
	visita.credito_em = visita.desde
	_visitas[peer] = visita


## Entra em uma sala, cria uma (`criar`) ou volta à vaga guardada (`ficha`).
func entrar(peer: int, versao: int, criar: bool, codigo: String, nome: String, moto: String, cor: int, ficha: String) -> void:
	if not _pode(peer) or peer in _de:
		return
	if versao != VERSAO:
		_recusar(peer, "As versões do jogo são diferentes. Atualize o Super Grau nos dois aparelhos.")
		return
	if moto not in Catalogo.ids():
		_recusar(peer, "Esta moto não existe no servidor.")
		return
	var sala: Sala
	codigo = codigo.strip_edges().to_upper()
	if criar:
		if salas.size() >= (1 if so_uma else SALAS_MAX):
			_recusar(peer, "O servidor está cheio. Tente mais tarde.")
			return
		sala = Sala.new()
		sala.codigo = _codigo_novo()
		salas[sala.codigo] = sala
	elif so_uma and not salas.is_empty():
		sala = salas.values()[0]
	else:
		sala = salas.get(codigo)
	if sala == null:
		_visitas[peer].erros += 1
		_recusar(peer, "Não existe sala com o código %s." % codigo.left(TAMANHO_CODIGO))
		if _visitas[peer].erros >= ERROS_CODIGO:
			desconectar.call(peer)
		return

	var jogador: Jogador = null
	for j: Jogador in sala.jogadores.values():
		if ficha.length() >= 16 and j.ficha == ficha:
			jogador = j
	if jogador:
		if jogador.conectado:
			_de.erase(jogador.peer)
			desconectar.call(jogador.peer)
	else:
		var vaga: int = 0
		while vaga in sala.jogadores:
			vaga += 1
		if vaga >= VAGAS:
			_recusar(peer, "A sala está cheia (%d jogadores)." % VAGAS)
			return
		jogador = Jogador.new()
		jogador.sala = sala
		jogador.vaga = vaga
		jogador.ficha = _sorteio.generate_random_bytes(16).hex_encode()
		sala.jogadores[vaga] = jogador
	jogador.peer = peer
	jogador.conectado = true
	jogador.nome = limpar_nome(nome)
	jogador.moto = moto
	jogador.cor = cor_valida(cor)
	jogador.maxima = velocidade_max(moto, jogador.cor)
	_de[peer] = jogador
	enviar.call(peer, &"cli_entrou", [sala.codigo, jogador.vaga, jogador.ficha])
	_publicar(sala)


## Saída por vontade própria: libera a vaga na hora.
func sair(peer: int) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador:
		_tirar(jogador)


## A conexão caiu: guarda a vaga por um tempo.
func caiu(peer: int) -> void:
	_visitas.erase(peer)
	var jogador: Jogador = _de.get(peer)
	if jogador == null:
		return
	_de.erase(peer)
	jogador.conectado = false
	jogador.caiu_em = relogio.call()
	jogador.pontuacao.cair()
	_escolher_dono(jogador.sala)
	_publicar(jogador.sala)


func mudar_moto(peer: int, moto: String, cor: int) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador and _pode(peer) and moto in Catalogo.ids():
		jogador.cor = cor_valida(cor)
		jogador.maxima = velocidade_max(moto, jogador.cor)
		if moto == jogador.moto:
			_publicar(jogador.sala)
			return
		jogador.moto = moto
		jogador.pontuacao.cair()
		# A marca de cada partida é de uma moto só.
		if not jogador.sala.acabou and jogador.tempo == 0:
			jogador.portao = 0
			if jogador.sala.modo == Modos.Modo.MANOBRAS:
				jogador.pontuacao.total = 0
		_publicar(jogador.sala)


func mudar_modo(peer: int, modo: int) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador and _pode(peer) and jogador.sala.dono == jogador.vaga and modo in Modos.EM_SALA:
		jogador.sala.proximo = modo as Modos.Modo
		_publicar(jogador.sala)


func mudar_colisao(peer: int, ligada: bool) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador and _pode(peer) and jogador.sala.dono == jogador.vaga:
		jogador.sala.colisao = ligada
		_publicar(jogador.sala)


## O dono manda todos para a largada. Zera os pontos.
func comecar(peer: int) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador == null or not _pode(peer) or jogador.sala.dono != jogador.vaga:
		return
	var sala: Sala = jogador.sala
	sala.andando = true
	sala.modo = sala.proximo
	sala.verde_em = int(relogio.call()) + (roundi(Modos.CONTAGEM * 1000.0) if Modos.tem_contagem(sala.modo) else 0)
	sala.primeiro_em = 0
	sala.acabou = false
	for j: Jogador in sala.jogadores.values():
		j.pontuacao = Pontuacao.new()
		j.ultimo = null
		j.portao = 0
		j.tempo = 0
	for j: Jogador in jogador.sala.jogadores.values():
		if j.conectado:
			enviar.call(j.peer, &"cli_comecou", [sala.modo, int(relogio.call()) - sala.verde_em])
	_publicar(jogador.sala)


func estado(peer: int, bytes: PackedByteArray) -> void:
	var jogador: Jogador = _de.get(peer)
	if jogador == null or not jogador.sala.andando:
		return
	var agora: int = relogio.call()
	jogador.credito = minf(jogador.credito + (agora - jogador.credito_em) / 1000.0 * ESTADOS_POR_SEGUNDO, ESTADOS_POR_SEGUNDO)
	jogador.credito_em = agora
	if jogador.credito < 1.0:
		return
	jogador.credito -= 1.0
	var e: EstadoMoto = EstadoMoto.de_bytes(bytes)
	if e == null:
		return
	if jogador.ultimo and e.ms <= jogador.ultimo.ms:
		return
	if not _possivel(jogador, e, agora):
		jogador.recusados += 1
		if jogador.ultimo and agora - jogador.corrigido_em > 1000:
			jogador.corrigido_em = agora
			enviar.call(peer, &"cli_corrigir", [jogador.ultimo.posicao, Basis(jogador.ultimo.rotacao).get_euler().y])
		return
	if not (jogador.sala.acabou and jogador.sala.modo == Modos.Modo.MANOBRAS):
		_pontuar(jogador, e)
	_correr(jogador, e, agora)
	jogador.ultimo = e
	for j: Jogador in jogador.sala.jogadores.values():
		if j != jogador and j.conectado:
			enviar.call(j.peer, &"cli_estado", [jogador.vaga, bytes])


## Chamar uma vez por segundo: placar, pings e vagas vencidas.
func passar() -> void:
	var agora: int = relogio.call()
	for peer: int in _visitas.keys():
		if peer not in _de and agora - _visitas[peer].desde > ESPERA_ENTRAR:
			_visitas.erase(peer)
			desconectar.call(peer)
	for sala: Sala in salas.values():
		for j: Jogador in sala.jogadores.values():
			if not j.conectado and agora - j.caiu_em > ESPERA_VOLTA:
				_tirar(j)
		_ver_fim(sala)
		_publicar(sala)


## Maior velocidade (m/s) que a moto alcança: a do corte de giro na última marcha, com folga para descida.
static func velocidade_max(moto: String, pintura: int = 0) -> float:
	var d: DadosMoto = Oficina.montar(moto, Oficina.abrir(moto, pintura / Controles.CORES_NA_REDE))
	var reducao: float = d.relacoes[d.relacoes.size() - 1] * d.reducao_primaria * d.reducao_final
	return d.corte_giro * TremDeForca.RPM / reducao * d.raio_traseiro * 1.15 + 3.0


static func limpar_nome(nome: String) -> String:
	var limpo: String = ""
	for letra: String in nome:
		# Fora os de controle e os que invertem ou escondem texto.
		var c: int = letra.unicode_at(0)
		if c >= 32 and c != 127 and not (c >= 0x80 and c < 0xA0) and not (c >= 0x200B and c <= 0x206F) and c != 0xFEFF:
			limpo += letra
	limpo = limpo.strip_edges().left(NOME_MAX).strip_edges()
	return limpo if limpo != "" else "Piloto"


static func cor_valida(cor: int) -> int:
	return cor if cor >= 0 and cor % Controles.CORES_NA_REDE < Catalogo.CORES.size() else 0


func _possivel(jogador: Jogador, e: EstadoMoto, agora: int) -> bool:
	# Relógio acelerado é o jeito de andar mais rápido sem mudar a velocidade.
	jogador.relogio = minf(jogador.relogio, float(e.ms - agora))
	if e.ms - agora - jogador.relogio > RELOGIO_MAX:
		return false
	var maxima: float = jogador.maxima
	if e.velocidade.length() > maxima or e.posicao.y > ALTURA_MAX or e.posicao.y < QUEDA_MAX:
		return false
	# Ninguém sai da largada antes do sinal verde.
	var largada: Vector3 = Modos.largada(jogador.sala.modo, jogador.vaga).origin
	if agora < jogador.sala.verde_em and e.posicao.distance_to(largada) > RAIO_LARGADA:
		return false
	if jogador.ultimo == null:
		return true
	var andou: float = e.posicao.distance_to(jogador.ultimo.posicao)
	if e.saltos != jogador.ultimo.saltos:
		if andou < FOLGA_LEVANTAR or e.posicao.distance_to(largada) < RAIO_LARGADA \
				or e.posicao.distance_to(Modos.volta(jogador.sala.modo, jogador.vaga, jogador.portao).origin) < FOLGA_LEVANTAR:
			return true
	return andou < maxima * (e.ms - jogador.ultimo.ms) / 1000.0 + FOLGA_DISTANCIA


## Refaz a conta dos pontos com o que chegou, sem acreditar em total enviado.
func _pontuar(jogador: Jogador, e: EstadoMoto) -> void:
	var base: Basis = Basis(e.rotacao)
	if e.caido or jogador.ultimo == null or e.saltos != jogador.ultimo.saltos:
		jogador.pontuacao.cair()
		return
	var passo: float = minf((e.ms - jogador.ultimo.ms) / 1000.0, 0.2)
	jogador.pontuacao.avancar(passo, e.frente_no_chao, e.tras_no_chao, Moto.arfagem_de(base), e.giro.dot(base.x),
		e.velocidade.dot(-base.z), Moto.inclinacao_de(base), e.marcha,
		e.finos[9], e.giro.y, e.pose)


func _correr(jogador: Jogador, e: EstadoMoto, agora: int) -> void:
	var sala: Sala = jogador.sala
	if sala.modo != Modos.Modo.CORRIDA or sala.acabou or agora < sala.verde_em \
			or jogador.ultimo == null or e.saltos != jogador.ultimo.saltos \
			or not Modos.cruzou(jogador.portao, jogador.ultimo.posicao, e.posicao):
		return
	jogador.portao += 1
	if jogador.portao == Modos.PORTOES.size():
		jogador.tempo = maxi(agora - sala.verde_em - mini(ping.call(jogador.peer), PING_MAX), 1)
		if sala.primeiro_em == 0:
			sala.primeiro_em = agora
		_ver_fim(sala)
	_publicar(sala)


func _ver_fim(sala: Sala) -> void:
	if not sala.andando or sala.acabou:
		return
	var andou: float = (int(relogio.call()) - sala.verde_em) / 1000.0
	if sala.modo == Modos.Modo.MANOBRAS:
		sala.acabou = andou >= Modos.DURACAO_MANOBRAS
	elif sala.modo == Modos.Modo.CORRIDA:
		var correndo: bool = sala.jogadores.values().any(func(j: Jogador) -> bool: return j.conectado and j.tempo == 0)
		sala.acabou = andou > Modos.DURACAO_MAX \
			or sala.primeiro_em > 0 and (not correndo or int(relogio.call()) - sala.primeiro_em > Modos.ESPERA_CHEGADA * 1000.0)


func _publicar(sala: Sala) -> void:
	var lista: Array[Dictionary] = []
	for vaga: int in sala.jogadores:
		var j: Jogador = sala.jogadores[vaga]
		lista.append({
			"vaga": vaga, "nome": j.nome, "moto": j.moto, "cor": j.cor, "conectado": j.conectado,
			"pontos": j.pontuacao.total, "portao": j.portao, "tempo": j.tempo, "ping": ping.call(j.peer) if j.conectado else 0,
		})
	for j: Jogador in sala.jogadores.values():
		if j.conectado:
			enviar.call(j.peer, &"cli_sala", [sala.dono, sala.colisao, sala.andando, lista,
				sala.modo, sala.proximo, sala.acabou, int(relogio.call()) - sala.verde_em])


func _tirar(jogador: Jogador) -> void:
	var sala: Sala = jogador.sala
	_de.erase(jogador.peer)
	if jogador.peer in _visitas:
		_visitas[jogador.peer].desde = relogio.call()
	sala.jogadores.erase(jogador.vaga)
	if sala.jogadores.is_empty():
		salas.erase(sala.codigo)
		return
	_escolher_dono(sala)
	_publicar(sala)


## Se o dono não está, o próximo conectado assume.
func _escolher_dono(sala: Sala) -> void:
	if sala.dono in sala.jogadores and sala.jogadores[sala.dono].conectado:
		return
	for vaga: int in sala.jogadores:
		if sala.jogadores[vaga].conectado:
			sala.dono = vaga
			return


func _recusar(peer: int, motivo: String) -> void:
	enviar.call(peer, &"cli_recusou", [motivo])


## Freio para quem manda pedidos sem parar.
func _pode(peer: int) -> bool:
	var visita: Visita = _visitas.get(peer)
	if visita == null:
		return false
	var agora: int = relogio.call()
	visita.credito = minf(visita.credito + (agora - visita.credito_em) / 1000.0 * PEDIDOS_POR_SEGUNDO, PEDIDOS_POR_SEGUNDO * 2.0)
	visita.credito_em = agora
	if visita.credito < 1.0:
		return false
	visita.credito -= 1.0
	return true


func _codigo_novo() -> String:
	var codigo: String = ""
	while codigo == "" or codigo in salas:
		codigo = ""
		for b: int in _sorteio.generate_random_bytes(TAMANHO_CODIGO):
			codigo += LETRAS[b % LETRAS.length()]
	return codigo
