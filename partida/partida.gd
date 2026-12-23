class_name Partida
extends Node
## Conduz o modo escolhido: contagem, portões, metas, tutorial e fim. Em sala, quem decide é o servidor.

signal comecou
signal acabou
## Texto curto para o meio da tela.
signal avisou(texto: String)

const MOTO_TUTORIAL: String = "sahara_300"
## Texto, manobra, campo da Pontuacao e o mínimo dele.
const METAS: Array[Array] = [
	["Faça um grau de 1 segundo", Pontuacao.Tipo.GRAU, "tempo", 1.0],
	["Segure o grau por 3 segundos", Pontuacao.Tipo.GRAU, "tempo", 3.0],
	["Ande 40 metros no grau", Pontuacao.Tipo.GRAU, "distancia", 40.0],
	["Levante a traseira: RL de meio segundo", Pontuacao.Tipo.RL, "tempo", 0.5],
	["Faça um RL e desça a traseira devagar", Pontuacao.Tipo.RL, "pouso", 1.0],
	["Segure o grau por 6 segundos", Pontuacao.Tipo.GRAU, "tempo", 6.0],
	["Troque de marcha no grau (câmbio semiautomático)", Pontuacao.Tipo.GRAU, "trocas", 1.0],
	["Ande 100 metros no grau", Pontuacao.Tipo.GRAU, "distancia", 100.0],
]
const PASSOS_TUTORIAL: Array[String] = [
	"Segure {gas} e chegue a 20 km/h",
	"Agora pare: aperte {freio_d} e {freio_t}",
	"Embreagem: segure {embreagem} e {gas}\nO motor grita e a moto não anda",
	"Grau: segure {embreagem} e {gas},\npuxe {tras}\ne solte {embreagem} de uma vez",
	"Segure o grau por 2 segundos\nMuito alto? Solte {gas} ou use {freio_t}",
	"Isso! Agora baixe a frente e chegue a 50 km/h",
	"RL: segure {frente} e aperte {freio_d}\nAntes de parar, solte o freio para descer",
]
const COR_PORTAO: Color = Color(1.0, 0.72, 0.15, 0.5)

## Da classe, para sobreviver à troca de moto, que recarrega a cena.
static var modo: Modos.Modo = Modos.Modo.LIVRE
static var no_menu: bool = true

@export var moto: Moto

## Segundos desde o sinal verde; negativo na contagem.
var tempo: float = 0.0
## Próximo portão da corrida.
var portao: int = 0
var fim: bool = false
## Bateu o próprio recorde nesta partida.
var recorde_novo: bool = false
var passo: int = 0
## Pedido em andamento, no modo de entregas.
var entrega: Entrega

var _marca: Node3D
var _antes: Vector3
var _era_sala: bool = false
var _chegou: bool = false
var _segurou: float = 0.0
var _portoes: Array[Node3D] = []


func _ready() -> void:
	for i: int in 2:
		_portoes.append(_criar_portao(1.0 if i == 0 else 0.35))
	_marca = _criar_marca()
	moto.caiu.connect(func() -> void:
		if entrega and entrega.levando:
			entrega.quedas += 1)
	moto.pontuacao.recorde = roundi(Recordes.ler("manobra", "melhor"))
	moto.pontuacao.terminou.connect(_ao_terminar)
	Rede.comecou.connect(_da_sala)
	Rede.mudou.connect(func() -> void:
		# A sala acabou no meio da partida: segue passeando sozinho.
		if not no_menu and not Rede.na_sala() and _era_sala:
			iniciar(Modos.Modo.LIVRE))


func em_sala() -> bool:
	return Rede.na_sala() and Rede.andando


func iniciar(novo: Modos.Modo) -> void:
	if Rede.na_sala():
		_era_sala = false
		Rede.sair()
	modo = novo
	no_menu = false
	preparar()


func _da_sala() -> void:
	modo = Rede.modo
	no_menu = false
	preparar()


## Põe tudo no começo do modo atual.
func preparar() -> void:
	_era_sala = em_sala()
	# Trocar de moto recarrega a cena: o resultado que já saiu não se repete.
	fim = _era_sala and Rede.acabou and modo != Modos.Modo.LIVRE
	_chegou = _era_sala and _eu().get("tempo", 0) > 0
	recorde_novo = false
	portao = 0
	passo = 0
	_segurou = 0.0
	tempo = Rede.tempo() if _era_sala else (-Modos.CONTAGEM if Modos.tem_contagem(modo) else 0.0)
	moto.reposicionar(Modos.largada(modo, _vaga()))
	moto.pontuacao.total = 0
	moto.ajuda = Moto.Ajuda.INICIANTE if modo == Modos.Modo.TUTORIAL else Controles.ajuda
	moto.trem.mudar_modo(TremDeForca.Modo.AUTOMATICO if modo == Modos.Modo.TUTORIAL else Controles.modo_cambio)
	_antes = moto.global_position
	_mostrar_portoes()
	entrega = null
	if modo == Modos.Modo.ENTREGAS:
		_novo_pedido()
	_marca.visible = entrega != null
	comecou.emit()


## Botão de voltar.
func voltar() -> void:
	moto.reposicionar(Modos.volta(modo, _vaga(), 0 if fim else portao))
	_antes = moto.global_position


## Antes do sinal verde a moto fica freada.
func segurando() -> bool:
	return not no_menu and not fim and tempo < 0.0


func _eu() -> Dictionary:
	return Rede.jogadores.get(Rede.vaga, {})


func _vaga() -> int:
	return Rede.vaga if em_sala() else -1


func _physics_process(delta: float) -> void:
	if no_menu:
		return
	if em_sala():
		tempo = Rede.tempo()
		var eu: Dictionary = _eu()
		if not eu.is_empty() and portao != eu["portao"]:
			portao = eu["portao"]
			_mostrar_portoes()
		if modo == Modos.Modo.CORRIDA and not _chegou and eu.get("tempo", 0) > 0:
			_chegou = true
			recorde_novo = Recordes.melhorar("corrida", moto.dados.id(), eu["tempo"] / 1000.0, true)
		if Rede.acabou and not fim and modo != Modos.Modo.LIVRE:
			_terminar(eu.get("tempo", 0) / 1000.0, eu.get("pontos", 0))
		return
	if fim:
		return
	tempo += delta
	match modo:
		Modos.Modo.CORRIDA:
			if tempo > 0.0 and Modos.cruzou(portao, _antes, moto.global_position):
				portao += 1
				_mostrar_portoes()
				if portao == Modos.PORTOES.size():
					_terminar(tempo, 0)
		Modos.Modo.MANOBRAS:
			if tempo >= Modos.DURACAO_MANOBRAS:
				_terminar(0.0, moto.pontuacao.total)
		Modos.Modo.TUTORIAL:
			_ensinar(delta)
		Modos.Modo.ENTREGAS:
			_entregar(delta)
	_antes = moto.global_position


func _terminar(segundos: float, pontos: int) -> void:
	fim = true
	if modo == Modos.Modo.CORRIDA:
		tempo = segundos
		if not em_sala():
			recorde_novo = Recordes.melhorar("corrida", moto.dados.id(), segundos, true)
	elif modo == Modos.Modo.MANOBRAS:
		recorde_novo = Recordes.melhorar("manobras", moto.dados.id(), pontos)
	_mostrar_portoes()
	acabou.emit()


func _ao_terminar(tipo: Pontuacao.Tipo, pontos: int, pouso_limpo: bool) -> void:
	Recordes.melhorar("manobra", "melhor", pontos)
	if entrega and entrega.levando:
		entrega.pontos += pontos
	if modo == Modos.Modo.TREINO:
		for i: int in METAS.size():
			var meta: Array = METAS[i]
			if meta[1] == tipo and (pouso_limpo if meta[2] == "pouso" else moto.pontuacao.get(meta[2]) >= meta[3]) and not cumprida(i):
				Recordes.gravar("treino", str(i), 1.0)
	elif modo == Modos.Modo.TUTORIAL and passo == 6 and tipo == Pontuacao.Tipo.RL and not fim:
		Recordes.gravar("tutorial", "feito", 1.0)
		passo += 1
		_terminar(0.0, 0)


func _novo_pedido() -> void:
	entrega = Entrega.sortear((get_node("../Pista") as Cidade).lojas, entrega.cliente if entrega else "")
	_por_marca()


func _por_marca() -> void:
	_marca.global_position = entrega.alvo()
	_marca.reset_physics_interpolation()
	(_marca.get_node("Texto") as Label3D).text = entrega.cliente if entrega.levando else entrega.loja


func _entregar(delta: float) -> void:
	if moto.caido:
		return
	match entrega.avancar(delta, moto.global_position, moto.linear_velocity.length()):
		Entrega.Evento.PEGOU:
			avisou.emit("Pedido na mochila! Vale R$ %d" % entrega.valor)
			_por_marca()
		Entrega.Evento.ENTREGOU:
			var ganhou: int = entrega.total()
			Recordes.gravar("entregas", "dinheiro", dinheiro() + ganhou)
			Recordes.gravar("entregas", "feitas", Recordes.ler("entregas", "feitas") + 1.0)
			avisou.emit("Entregue! + R$ %d" % ganhou + (", com R$ %d de gorjeta" % entrega.gorjeta() if entrega.gorjeta() > 0 else ""))
			_novo_pedido()
		Entrega.Evento.ATRASOU:
			avisou.emit("Demorou demais: o cliente cancelou")
			_novo_pedido()


static func dinheiro() -> int:
	return roundi(Recordes.ler("entregas", "dinheiro"))


## Para onde ir agora, ou INF se tanto faz.
func alvo() -> Vector3:
	if entrega:
		return entrega.alvo()
	if modo == Modos.Modo.CORRIDA and not fim and portao < Modos.PORTOES.size():
		return Modos.PORTOES[portao]
	return Vector3.INF


static func cumprida(meta: int) -> bool:
	return Recordes.ler("treino", str(meta)) > 0.0


static func metas_cumpridas() -> int:
	return range(METAS.size()).filter(func(i: int) -> bool: return cumprida(i)).size()


func _ensinar(delta: float) -> void:
	var v: float = moto.velocidade() * 3.6
	var p: Pontuacao = moto.pontuacao
	var feito: bool = false
	match passo:
		0:
			feito = v > 20.0
		1:
			feito = absf(v) < 2.0
		2:
			_segurou = _segurou + delta if moto.trem.manete > 0.9 and moto.trem.rpm() > moto.dados.corte_giro * 0.5 else 0.0
			feito = _segurou > 0.6
		3:
			feito = p.tipo == Pontuacao.Tipo.GRAU and p.tempo > 0.4
		4:
			feito = p.tipo == Pontuacao.Tipo.GRAU and p.tempo > 2.0
			# Baixou ou caiu antes da hora: volta para a saída.
			if p.tipo == Pontuacao.Tipo.NENHUMA:
				passo = 3
		5:
			feito = v > 50.0 and moto.dianteira.no_chao and moto.traseira.no_chao
		6:
			if v < 5.0 and p.tipo == Pontuacao.Tipo.NENHUMA:
				passo = 5
	if feito:
		passo += 1
		_segurou = 0.0


## Linha do alto da tela.
func linha() -> String:
	var pontos: int = _eu().get("pontos", 0) if em_sala() else moto.pontuacao.total
	match modo:
		Modos.Modo.TREINO:
			return "Metas: %d de %d    Melhor manobra: %d" % [metas_cumpridas(), METAS.size(), moto.pontuacao.recorde]
		Modos.Modo.CORRIDA:
			var meu: float = _eu().get("tempo", 0) / 1000.0 if em_sala() else 0.0
			return "%s    Portão %d de %d" % [Modos.relogio(meu if meu > 0.0 else tempo), portao, Modos.PORTOES.size()]
		Modos.Modo.MANOBRAS:
			return "Faltam %s    %d pontos" % [Modos.relogio(0.0 if fim else Modos.DURACAO_MANOBRAS - maxf(tempo, 0.0)), pontos]
		Modos.Modo.TUTORIAL:
			return "Tutorial: %d de %d" % [mini(passo + 1, PASSOS_TUTORIAL.size()), PASSOS_TUTORIAL.size()]
		Modos.Modo.ENTREGAS:
			var relogio: String = "    Faltam %s" % Modos.relogio(entrega.faltam) if entrega.levando else ""
			return "R$ %d    Entregas: %d%s" % [dinheiro(), roundi(Recordes.ler("entregas", "feitas")), relogio]
	return "Total: %d    Recorde: %d" % [pontos, moto.pontuacao.recorde]


func contagem() -> String:
	if no_menu or fim or not Modos.tem_contagem(modo) or tempo > 1.0:
		return ""
	return "VAI!" if tempo >= 0.0 else str(mini(ceili(-tempo), 3))


## O que fazer agora, no meio da tela.
func instrucao() -> String:
	if fim:
		return ""
	if modo == Modos.Modo.TUTORIAL:
		return PASSOS_TUTORIAL[passo].format(_nomes())
	if modo == Modos.Modo.TREINO:
		for i: int in METAS.size():
			if not cumprida(i):
				return METAS[i][0]
		return "Todas as metas cumpridas!"
	if entrega:
		var perto: bool = moto.global_position.distance_to(entrega.alvo()) < Entrega.RAIO
		return "Pare aqui" if perto else "%s: %s (%d m)" % ["Leve para" if entrega.levando else "Pegue o pedido",
			entrega.cliente if entrega.levando else entrega.loja, roundi(moto.global_position.distance_to(entrega.alvo()))]
	if modo == Modos.Modo.CORRIDA and em_sala() and portao == Modos.PORTOES.size():
		return "Chegou! Esperando os outros"
	return ""


func _nomes() -> Dictionary[String, String]:
	var toque: bool = Controles.usando_toque
	var como: String = "o botão CORPO" if Controles.direcao == Controles.Direcao.SETAS else "a alavanca"
	return {
		"gas": Controles.nome_entrada("acelerador"),
		"freio_d": Controles.nome_entrada("freio_dianteiro"),
		"freio_t": Controles.nome_entrada("freio_traseiro"),
		"embreagem": Controles.nome_entrada("embreagem"),
		"tras": como + " para baixo" if toque else Controles.nome_entrada("corpo_tras"),
		"frente": como + " para cima" if toque else Controles.nome_entrada("corpo_frente"),
	}


func _mostrar_portoes() -> void:
	for i: int in _portoes.size():
		var qual: int = portao + i
		var no: Node3D = _portoes[i]
		no.visible = modo == Modos.Modo.CORRIDA and not fim and not no_menu and qual < Modos.PORTOES.size()
		if no.visible:
			no.global_transform = Modos.volta(Modos.Modo.CORRIDA, -1, qual + 1)
			no.reset_physics_interpolation()
			(no.get_node("Texto") as Label3D).text = "CHEGADA" if qual == Modos.PORTOES.size() - 1 else str(qual + 1)


## Dois feixes de luz e o número entre eles.
func _criar_portao(forca: float) -> Node3D:
	var no: Node3D = Node3D.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(COR_PORTAO, COR_PORTAO.a * forca)
	var feixe: CylinderMesh = CylinderMesh.new()
	feixe.top_radius = 0.3
	feixe.bottom_radius = 0.3
	feixe.height = 7.0
	feixe.radial_segments = 12
	feixe.rings = 1
	feixe.material = material
	for x: float in [-4.5, 4.5]:
		var malha: MeshInstance3D = MeshInstance3D.new()
		malha.mesh = feixe
		malha.position = Vector3(x, 3.5, 0)
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.add_child(malha)
	var texto: Label3D = Label3D.new()
	texto.name = "Texto"
	texto.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texto.font_size = 96
	texto.pixel_size = 0.018
	texto.outline_size = 24
	texto.position.y = 5.5
	texto.modulate = Color(COR_PORTAO, forca)
	no.add_child(texto)
	no.visible = false
	add_child(no)
	return no


## Coluna de luz onde parar, vista de longe.
func _criar_marca() -> Node3D:
	var no: Node3D = Node3D.new()
	var luz: StandardMaterial3D = StandardMaterial3D.new()
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	luz.cull_mode = BaseMaterial3D.CULL_DISABLED
	luz.albedo_color = Color(COR_PORTAO, 0.28)
	var coluna: CylinderMesh = CylinderMesh.new()
	coluna.top_radius = 2.5
	coluna.bottom_radius = 2.5
	coluna.height = 14.0
	coluna.cap_top = false
	coluna.radial_segments = 24
	coluna.rings = 1
	coluna.material = luz
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.mesh = coluna
	malha.position.y = 7.0
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.add_child(malha)
	var texto: Label3D = Label3D.new()
	texto.name = "Texto"
	texto.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texto.font_size = 72
	texto.pixel_size = 0.012
	texto.outline_size = 20
	texto.position.y = 5.0
	no.add_child(texto)
	no.visible = false
	add_child(no)
	return no
