class_name Moto
extends RigidBody3D
## Física da moto. Quem controla (jogador, rede, teste) escreve nos comandos.

signal caiu
## Pancada forte, com ou sem queda. `forca` em m/s.
signal bateu(forca: float)

## Ajuda de equilíbrio em grau e RL.
enum Ajuda { INICIANTE, NORMAL, DESLIGADA }

## O que o piloto faz com o corpo durante o grau.
enum Pose { NENHUMA, SEM_MAO, PE_NO_CHAO, PERNA_CRUZADA }

const NOMES_POSE: Dictionary[Pose, String] = {
	Pose.SEM_MAO: "sem a mão", Pose.PE_NO_CHAO: "pé no chão", Pose.PERNA_CRUZADA: "perna cruzada",
}
const NOMES_AJUDA: Dictionary[Ajuda, String] = {
	Ajuda.INICIANTE: "Iniciante",
	Ajuda.NORMAL: "Normal",
	Ajuda.DESLIGADA: "Desligada",
}
## Amortecimento da arfagem em uma roda só (1/s).
const AMORTECIMENTO_AJUDA: Dictionary[Ajuda, float] = {
	Ajuda.INICIANTE: 5.0,
	Ajuda.NORMAL: 2.0,
	Ajuda.DESLIGADA: 0.0,
}
const GRAVIDADE: float = 9.8
const DENSIDADE_AR: float = 1.2
const ATRITO_ROLAMENTO: float = 0.015
const RIGIDEZ_BATENTE: float = 120000.0
## Abaixo disto (m/s) a deriva vira atrito viscoso e a moto para sem tremer.
const VELOCIDADE_MIN_DERIVA: float = 5.0
const EQUILIBRIO_P: float = 400.0
const EQUILIBRIO_D: float = 40.0
## Quanto o piloto contra-esterça (rad) por rad/s de guinada a mais ou a menos.
const CONTRA_ESTERCO: float = 0.15
## Correção de guinada (1/s) em uma roda só, quando o guidão não vira a moto.
const GUINADA_UMA_RODA: float = 8.0
const INCLINACAO_MAX_UMA_RODA: float = deg_to_rad(16.0)
const VELOCIDADE_CORPO: float = 4.0
## Passou do ponto de equilíbrio por esta folga: não tem mais volta.
const FOLGA_QUEDA: float = deg_to_rad(22.0)
const INCLINACAO_QUEDA: float = deg_to_rad(68.0)
## Mudança de velocidade em um passo (m/s) que faz barulho e que derruba o piloto.
const BARULHO_BATIDA: float = 1.2
const BATIDA_MIN: float = 4.0
## Rolagem (rad/s) que a moto ganha ao cair.
const TOMBO: float = 2.5
const VIRADA_SETA: float = deg_to_rad(50.0)
## Botões de grau e RL: velocidade de arfagem pedida por rad de erro (1/s), seu limite (rad/s) e a força do ajuste (1/s).
const MANOBRA_RESPOSTA: float = 5.0
const MANOBRA_GIRO_MAX: float = 1.8
## Desce mais devagar, dentro do que conta como pouso limpo.
const MANOBRA_GIRO_DESCIDA: float = 1.0
const MANOBRA_FORCA: float = 30.0
const ANGULO_RL: float = deg_to_rad(28.0)
## Raspadão: a barra da rabeta segura a moto no chão, mas só por um tempo (s) e se encostar devagar (rad/s).
const RASPAR_MAX: float = 3.0
const RASPAR_GIRO_MAX: float = 3.0
const RASPAR_FREADA: float = 1.0
const FREADA_RL: float = 4.5
## Abaixo disto (m/s) não há embalo para o RL.
const VELOCIDADE_MIN_RL: float = 4.0
## Passo de quem empurra a moto para trás com os pés (m/s), e a força das pernas (N).
const VELOCIDADE_RE: float = 1.2
const EMPURRAO_RE: float = 320.0
## O braço do piloto é o mesmo em toda moto: quanto mais peso, mais ela demora a deitar (comando por segundo × kg).
const BRACO_DO_PILOTO: float = 570.0
## Nesta velocidade (m/s) o giro das rodas dobra a resistência a mudar de lado.
const VELOCIDADE_GIROSCOPIO: float = 60.0
## Conjunto (kg) em que os botões de manobra foram ajustados. Mais pesada, a frente sobe mais devagar.
const MASSA_MANOBRA: float = 203.0
## Borrachão e zerinho: começa quase parado (m/s), roda nesta guinada (rad/s) e deita para dentro.
const VELOCIDADE_QUEIMAR: float = 2.5
const GIRO_ZERINHO: float = 2.6
const INCLINACAO_ZERINHO: float = deg_to_rad(13.0)
## Parte da aderência que sobra no pneu que patina.
const ADERENCIA_QUEIMANDO: float = 0.3
## Manobra com o corpo: segura até aqui (s), balançando cada vez mais (rad).
const POSE_MAX: float = 4.0
const ANGULO_POSE: float = deg_to_rad(20.0)
const BALANCO_POSE: float = deg_to_rad(9.0)
## Altura do centro de massa da moto sem piloto (m).
const MASSA_BAIXA: float = 0.5
const CAMADA_PISO: int = 1
const GRUPO_TERRA: StringName = &"terra"


class Roda:
	var cubo_estendido: Vector3
	var eixo_suspensao: Vector3
	var raio: float
	var curso: float
	var mola: float
	var amortecedor: float
	var compressao: float = 0.0
	var carga: float = 0.0
	var giro: float = 0.0
	## rad/s
	var rotacao: float = 0.0
	var no_chao: bool = false
	var na_terra: bool = false
	## Velocidade com que o pneu escorrega no piso (m/s).
	var deslize: float = 0.0


@export var dados: DadosMoto

var acelerador: float = 0.0
var freio_dianteiro: float = 0.0
var freio_traseiro: float = 0.0
## -1 esquerda, 1 direita.
var direcao: float = 0.0
## -1 peso atrás, 1 peso à frente.
var corpo: float = 0.0
## Botão que faz a manobra sozinho: 1 grau, -1 RL, 0 nenhum.
var manobra: int = 0
## Empurrar para trás com os pés.
var re: bool = false
## Queimar o pneu; com o guidão virado, a moto roda.
var zerinho: bool = false
## Fazer uma manobra com o corpo no grau. A cada aperto, a próxima.
var estilo: bool = false
var ajuda: Ajuda = Ajuda.INICIANTE
## Moto de outro jogador: não simula nada, só mostra o que chega pela rede.
var remota: bool = false
## Quantas vezes a moto do jogador foi reposicionada. Da classe, porque trocar de moto cria outra.
static var saltos: int = 0

var caido: bool = false
var pontuacao: Pontuacao = Pontuacao.new()
## Posição atual do corpo, atrasada em relação ao comando.
var corpo_suave: float = 0.0
var trem: TremDeForca
var dianteira: Roda = Roda.new()
var traseira: Roda = Roda.new()
## Ângulo do guidão em rad, positivo para a direita.
var esterco: float = 0.0

var pose: Pose = Pose.NENHUMA
## Há quanto tempo o piloto está fora da posição (s). Em POSE_MAX, cai.
var posando_ha: float = 0.0
## O pneu está patinando a pedido do piloto.
var queimando: bool = false

## Seta ligada: -1 esquerda, 1 direita.
var seta: int = 0
## Cor da pintura, em Catalogo.CORES.
var cor: int = 0:
	set(nova):
		cor = nova
		if is_node_ready():
			($Visual as VisualMoto).pintar()

## Peças da oficina: id -> opção.
var pecas: Dictionary = {}

## Quanto a moto já virou para o lado da seta (rad).
var _ultima_pose: int = 0
var _virou: float = 0.0
var _direcao_suave: float = 0.0
## Manobra que o botão começou; vale até a roda voltar ao chão.
var _conduzida: int = 0
## Há quanto tempo a rabeta está no chão (s). Perto de RASPAR_MAX, o piloto cai.
var raspando_ha: float = 0.0
## Depois da queda a moto rola e a frente dela não serve de referência.
var _rumo_na_queda: Vector3 = Vector3.FORWARD
var _velocidade_anterior: Vector3 = Vector3.ZERO
## Empurrar pelo chão também arfa a moto, então o pneu "sente" menos que a massa toda.
var _massa_contato: float


func _ready() -> void:
	if remota:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_layer = 0
		collision_mask = 0
	_montar()


## Troca as peças com a moto parada na oficina.
func equipar(novas: Dictionary) -> void:
	pecas = novas
	dados = Oficina.montar(dados.id(), pecas)
	_montar()
	($Visual as VisualMoto).equipar()
	$Som.call("equipar")


func _montar() -> void:
	mass = dados.massa_moto + dados.massa_piloto
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = dados.centro_de_massa
	inertia = dados.inercia

	var modo: TremDeForca.Modo = trem.modo if trem else TremDeForca.Modo.AUTOMATICO
	trem = TremDeForca.new(dados)
	trem.modo = modo
	var altura: float = dados.centro_de_massa.y
	_massa_contato = 1.0 / (1.0 / mass + altura * altura / dados.inercia.x)

	var meio: float = dados.entre_eixos / 2.0
	var eixo_frente: Vector3 = Vector3(0, cos(dados.caster), sin(dados.caster))
	dianteira.raio = dados.raio_dianteiro
	dianteira.cubo_estendido = Vector3(0, dados.raio_dianteiro, -meio) + eixo_frente * dados.rebaixo
	dianteira.eixo_suspensao = eixo_frente
	dianteira.curso = dados.curso_dianteiro
	dianteira.mola = dados.mola_dianteira
	dianteira.amortecedor = dados.amortecedor_dianteiro
	traseira.raio = dados.raio_traseiro
	traseira.cubo_estendido = Vector3(0, dados.raio_traseiro + dados.rebaixo, meio)
	traseira.eixo_suspensao = Vector3.UP
	traseira.curso = dados.curso_traseiro
	traseira.mola = dados.mola_traseira
	traseira.amortecedor = dados.amortecedor_traseiro
	$RodaDianteira.position = dianteira.cubo_estendido
	$RodaTraseira.position = traseira.cubo_estendido
	$Guidao.position = dados.mesa()


## Quanto do comando de direção (-1 a 1) muda por segundo.
func agilidade(v: float) -> float:
	return BRACO_DO_PILOTO / mass / (1.0 + absf(v) / VELOCIDADE_GIROSCOPIO)


## Velocidade para a frente em m/s.
func velocidade() -> float:
	return linear_velocity.dot(-global_basis.z)


## Inclinação lateral em rad, positiva para a direita.
func inclinacao() -> float:
	return inclinacao_de(global_basis)


static func inclinacao_de(base: Basis) -> float:
	return -asin(clampf(base.x.y, -1.0, 1.0))


## Arfagem em rad, positiva com a frente alta. Vai de -PI a PI.
func arfagem() -> float:
	return arfagem_de(global_basis)


static func arfagem_de(base: Basis) -> float:
	var frente: Vector3 = -base.z
	return atan2(frente.y, Vector2(frente.x, frente.z).length() * signf(base.y.y))


## Arfagem em que o peso fica bem acima do eixo da roda de apoio.
func ponto_de_equilibrio(no_grau: bool) -> float:
	var roda: Roda = traseira if no_grau else dianteira
	var peso: Vector3 = center_of_mass + _deslocamento_corpo()
	return atan2(absf(roda.cubo_estendido.z - peso.z), peso.y - roda.cubo_estendido.y)


## Quanto o corpo do piloto desloca o centro de massa do conjunto.
func _deslocamento_corpo() -> Vector3:
	return Vector3(0, 0, -corpo_suave * dados.alcance_corpo * dados.massa_piloto / mass)


func reposicionar(destino: Transform3D, velocidade_inicial: float = 0.0) -> void:
	saltos = (saltos + 1) % 256
	global_transform = destino
	linear_velocity = -destino.basis.z * velocidade_inicial
	angular_velocity = Vector3.ZERO
	_direcao_suave = 0.0
	esterco = 0.0
	corpo_suave = 0.0
	_conduzida = 0
	raspando_ha = 0.0
	pose = Pose.NENHUMA
	posando_ha = 0.0
	queimando = false
	trem.reiniciar(velocidade_inicial)
	pontuacao.cair()
	seta = 0
	_velocidade_anterior = linear_velocity
	_mudar_queda(false)
	reset_physics_interpolation()


func _integrate_forces(estado: PhysicsDirectBodyState3D) -> void:
	# Presa: moto de outro jogador ou no rolo da oficina.
	if freeze:
		return
	var v: float = velocidade()
	var batida: float = (linear_velocity - _velocidade_anterior).length()
	_velocidade_anterior = linear_velocity
	if batida > BARULHO_BATIDA:
		bateu.emit(batida)
	estado.apply_central_force(
		-0.5 * DENSIDADE_AR * dados.arrasto_cda * linear_velocity.length() * linear_velocity)
	if caido:
		return
	if batida > BATIDA_MIN or _passou_do_ponto() or _raspar(estado) or _posar(estado.step):
		_cair()
		return

	_direcao_suave = move_toward(_direcao_suave, direcao, agilidade(v) * estado.step)
	var uma_roda: bool = dianteira.no_chao != traseira.no_chao
	if manobra != 0:
		_conduzida = manobra
	elif not uma_roda or absf(corpo) > 0.5:
		_conduzida = 0
	corpo_suave = move_toward(corpo_suave, corpo if manobra == 0 else -0.6 * manobra, VELOCIDADE_CORPO * estado.step)

	# A curva pedida é limitada pelo batente do guidão ou pela inclinação máxima.
	var inclinacao_max: float = INCLINACAO_MAX_UMA_RODA if uma_roda else dados.inclinacao_max
	var curvatura_max: float = minf(
		tan(dados.esterco_max) / dados.entre_eixos,
		GRAVIDADE * tan(inclinacao_max) / maxf(v * v, 0.01))
	var curvatura: float = _direcao_suave * curvatura_max
	var falta_guinada: float = curvatura * v + angular_velocity.y
	# Com a moto deitada, o mesmo ângulo de guidão vira mais no chão (1/cos).
	esterco = atan(curvatura * dados.entre_eixos * cos(inclinacao()))
	esterco = clampf(esterco + CONTRA_ESTERCO * falta_guinada, -dados.esterco_max, dados.esterco_max)
	queimando = _pode_queimar()
	var deitar: float = atan(curvatura * v * v / GRAVIDADE)
	if queimando:
		deitar = _direcao_suave * INCLINACAO_ZERINHO
		esterco = _direcao_suave * dados.esterco_max * 0.6
	elif pose != Pose.NENHUMA:
		deitar += sin(posando_ha * 5.0) * BALANCO_POSE * posando_ha / POSE_MAX
	_equilibrar(estado, deitar)

	trem.acelerador = acelerador
	# Frente leve, a poucos graus do chão, ainda não é grau: o automático pode trocar.
	trem.frente_no_chao = dianteira.no_chao or arfagem() < Pontuacao.ANGULO_MIN
	var freio_frente: float = freio_dianteiro
	if uma_roda:
		estado.apply_torque(Vector3.DOWN * falta_guinada * GUINADA_UMA_RODA * dados.inercia.y)
		if _conduzida == 0:
			_amortecer_arfagem(estado)
		if ajuda == Ajuda.INICIANTE and _conduzida == 0:
			# Alivia o gás ou o freio antes de passar do ponto. No RL segura mais baixo,
			# porque a moto está parando e sobra menos tempo.
			var limite: float = ponto_de_equilibrio(traseira.no_chao) - deg_to_rad(4.0 if traseira.no_chao else 16.0)
			# Sem puxar o corpo, o iniciante não quer empinar: moto forte só levanta um pouco.
			if traseira.no_chao and corpo_suave > -0.3:
				limite = deg_to_rad(12.0)
			var alivio: float = 1.0 - smoothstep(limite - deg_to_rad(12.0), limite, absf(arfagem()))
			if traseira.no_chao:
				trem.acelerador *= alivio
			else:
				freio_frente *= alivio

	if _conduzida != 0:
		freio_frente = _conduzir(estado, v, freio_frente)
	if queimando:
		freio_frente = 1.0
		_queimar(estado)
	elif re:
		_dar_re(estado, v)
	_cuidar_da_seta(estado.step)
	_simular_roda(estado, dianteira, esterco, freio_frente * dados.freio_dianteiro_max)
	_simular_roda(estado, traseira, 0.0, freio_traseiro * dados.freio_traseiro_max)
	pontuacao.avancar(estado.step, dianteira.no_chao, traseira.no_chao, arfagem(),
		angular_velocity.dot(global_basis.x), v, inclinacao(), trem.marcha,
		traseira.deslize, angular_velocity.y, pose)


## Faz a manobra do botão e, solto ele, pousa macio. Devolve o freio dianteiro a usar.
func _conduzir(estado: PhysicsDirectBodyState3D, v: float, freio: float) -> float:
	var no_grau: bool = _conduzida > 0
	var alvo: float = 0.0
	if no_grau and manobra != 0:
		if trem.marcha == 0:
			trem.descer()
		if not trem.ligado:
			return freio
		# Puxando o corpo para trás, vai até a rabeta encostar.
		alvo = Pontuacao.ANGULO_RASPAR + deg_to_rad(6.0) if corpo < -0.5 else ponto_de_equilibrio(true) - deg_to_rad(4.0)
		# Anda sozinha, para o botão bastar até com a moto parada.
		trem.acelerador = maxf(acelerador, clampf((7.0 - v) * 0.15, 0.0, 0.5))
		trem.acelerador *= 1.0 - smoothstep(alvo, alvo + deg_to_rad(8.0), arfagem())
	elif not no_grau:
		trem.acelerador = 0.0
		if manobra != 0:
			# Perto de parar, a traseira desce.
			alvo = -minf(ANGULO_RL, ponto_de_equilibrio(false) - deg_to_rad(12.0)) * smoothstep(1.0, VELOCIDADE_MIN_RL, v)
			# Jogar o corpo para a frente é exagero: passa do ponto e capota.
			if corpo > 0.5 and not traseira.no_chao:
				alvo = -PI / 2.0
			freio = maxf(freio, mass * FREADA_RL / dados.freio_dianteiro_max)
	# No ar não há apoio; com as duas no chão, só para levantar.
	if (traseira if no_grau else dianteira).no_chao and (alvo != 0.0 or not dianteira.no_chao or not traseira.no_chao):
		var pedido: float = (alvo - arfagem()) * MANOBRA_RESPOSTA
		var subindo: bool = pedido * _conduzida > 0.0
		var limite: float = MANOBRA_GIRO_MAX * MASSA_MANOBRA / mass if subindo else MANOBRA_GIRO_DESCIDA
		var falta: float = clampf(pedido, -limite, limite) - angular_velocity.dot(global_basis.x)
		# O teto evita que o ajuste passe do pedido em um passo só, quando a roda perde o apoio.
		var forca: float = minf(MANOBRA_FORCA * _inercia_no_apoio(), dados.inercia.x * 0.5 / estado.step)
		estado.apply_torque(global_basis.x * falta * forca)
	return freio


## O piloto anda com os pés no chão. Em movimento, espera a moto quase parar.
func _dar_re(estado: PhysicsDirectBodyState3D, v: float) -> void:
	trem.acelerador = 0.0
	if v > 1.0 or not dianteira.no_chao or not traseira.no_chao:
		return
	var empurrao: float = clampf((-VELOCIDADE_RE - v) * 4.0 * mass, -EMPURRAO_RE, EMPURRAO_RE)
	estado.apply_central_force(-global_basis.z * empurrao)


## Para começar, quase parada; rodando, a traseira anda de lado e pode ir mais rápido.
func _pode_queimar() -> bool:
	return zerinho and manobra == 0 and trem.ligado and dianteira.no_chao and traseira.no_chao \
		and absf(velocidade()) < VELOCIDADE_QUEIMAR and linear_velocity.length() < VELOCIDADE_QUEIMAR * (2.0 if queimando else 1.0)


## A frente fica presa no lugar, o motor gira alto e a traseira roda em volta dela.
func _queimar(estado: PhysicsDirectBodyState3D) -> void:
	if trem.marcha == 0:
		trem.descer()
	# Com a roda patinando, o automático subiria as marchas.
	trem.frente_no_chao = false
	trem.acelerador = clampf((dados.corte_giro * 0.8 - trem.rpm()) / 1500.0 + 0.3, 0.0, 1.0)
	var falta: float = -_direcao_suave * GIRO_ZERINHO - angular_velocity.y
	estado.apply_torque(Vector3.UP * falta * 80.0 * dados.inercia.y)
	var ponta: Vector3 = global_basis * (dianteira.cubo_estendido - center_of_mass)
	var fuga: Vector3 = (linear_velocity + angular_velocity.cross(ponta)).slide(Vector3.UP)
	estado.apply_central_force((-fuga * 12.0).limit_length(12.0) * mass)


## Manobra com o corpo, só no meio do grau. Devolve true se demorou demais e o piloto cai.
func _posar(passo: float) -> bool:
	var minimo: float = ANGULO_POSE if pose == Pose.NENHUMA else Pontuacao.ANGULO_MIN
	if not estilo or dianteira.no_chao or raspando() or arfagem() < minimo:
		pose = Pose.NENHUMA
		posando_ha = maxf(posando_ha - passo, 0.0)
		return false
	if pose == Pose.NENHUMA:
		_ultima_pose = _ultima_pose % (Pose.size() - 1) + 1
		pose = _ultima_pose as Pose
	posando_ha += passo
	return posando_ha > POSE_MAX


## Inércia em torno do pneu de apoio, não do centro de massa.
func _inercia_no_apoio() -> float:
	return dados.inercia.x + mass * dados.centro_de_massa.length_squared() * 2.0


## Com as duas rodas no ar é salto: só conta como queda se passar muito do ponto.
func _passou_do_ponto() -> bool:
	var angulo: float = arfagem()
	var limite: float = ponto_de_equilibrio(angulo > 0.0) + FOLGA_QUEDA
	if angulo > 0.0:
		limite = maxf(limite, Pontuacao.ANGULO_RASPAR + deg_to_rad(8.0))
	elif manobra < 0 and corpo > 0.5:
		# RL exagerado: daqui a moto já não volta, e mais perto do ponto ela rodaria de lado.
		limite = ponto_de_equilibrio(false) - deg_to_rad(10.0)
	return absf(angulo) > limite \
		or absf(inclinacao()) > INCLINACAO_QUEDA


## A rabeta está no chão? Vale também para a moto dos outros.
func raspando() -> bool:
	return not caido and traseira.no_chao and arfagem() > Pontuacao.ANGULO_RASPAR - deg_to_rad(1.0)


## Apoia a moto na barra da rabeta. Devolve true se foi demais e o piloto cai.
func _raspar(estado: PhysicsDirectBodyState3D) -> bool:
	if not raspando():
		raspando_ha = maxf(raspando_ha - estado.step, 0.0)
		return false
	var giro: float = angular_velocity.dot(global_basis.x)
	if raspando_ha == 0.0 and giro > RASPAR_GIRO_MAX and ajuda != Ajuda.INICIANTE:
		return true
	raspando_ha += estado.step
	var passou: float = maxf(arfagem() - Pontuacao.ANGULO_RASPAR, 0.0)
	estado.apply_torque(-global_basis.x * (passou * 400.0 + maxf(giro, 0.0) * 20.0) * _inercia_no_apoio())
	var rumo: Vector3 = linear_velocity.slide(Vector3.UP)
	estado.apply_central_force(-rumo.limit_length(1.0) * RASPAR_FREADA * mass)
	return raspando_ha > RASPAR_MAX


## Freia a subida só perto do ponto de equilíbrio, e a descida pela metade.
func _amortecer_arfagem(estado: PhysicsDirectBodyState3D) -> void:
	var angulo: float = arfagem()
	var ponto: float = ponto_de_equilibrio(traseira.no_chao)
	var giro: float = angular_velocity.dot(global_basis.x)
	var quanto: float = AMORTECIMENTO_AJUDA[ajuda]
	if angulo * giro > 0.0:
		quanto *= smoothstep(ponto * 0.4, ponto * 0.8, absf(angulo))
	else:
		quanto *= 0.5
	var inercia_apoio: float = _inercia_no_apoio()
	var torque: float = -giro * quanto * inercia_apoio
	# No iniciante, uma mola segura a moto antes do ponto.
	if ajuda == Ajuda.INICIANTE:
		torque -= signf(angulo) * maxf(absf(angulo) - ponto + deg_to_rad(6), 0.0) * 20.0 * inercia_apoio
	estado.apply_torque(global_basis.x * torque)


## Põe a moto em pé, parada, onde caiu.
func levantar() -> void:
	# Um pouco para trás, para não voltar encostada no que bateu.
	var onde: Vector3 = global_position - _rumo_na_queda * 1.5
	var piso: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(onde + Vector3.UP * 2.0, onde + Vector3.DOWN * 20.0, CAMADA_PISO, [get_rid()]))
	if not piso.is_empty():
		onde = piso["position"]
	reposicionar(Transform3D(Basis.looking_at(_rumo_na_queda), onde + Vector3.UP * 0.05))


## Liga a seta do lado, ou desliga se já estava ligada.
func sinalizar(lado: int) -> void:
	seta = 0 if seta == lado else lado
	_virou = 0.0


## Terminada a curva, a seta apaga sozinha. Trocar de faixa não vira o bastante.
func _cuidar_da_seta(passo: float) -> void:
	if seta == 0:
		return
	_virou = maxf(_virou - angular_velocity.y * seta * passo, 0.0)
	if _virou > VIRADA_SETA and absf(angular_velocity.y) < 0.15:
		seta = 0


## Só para moto remota: a queda acontece no aparelho do dono dela.
func mostrar_queda(nova: bool) -> void:
	if nova == caido:
		return
	_mudar_queda(nova)
	if nova:
		caiu.emit()


func _cair() -> void:
	trem.ligado = false
	trem.motor = 0.0
	var rumo: Vector3 = (-global_basis.z).slide(Vector3.UP)
	if rumo.length() > 0.01:
		_rumo_na_queda = rumo.normalized()
	# Sem o piloto, a moto tomba de lado; reta demais, ficaria em pé sobre o guidão.
	angular_velocity += global_basis.z * TOMBO
	pose = Pose.NENHUMA
	posando_ha = 0.0
	queimando = false
	pontuacao.cair()
	_mudar_queda(true)
	caiu.emit()


func _mudar_queda(novo: bool) -> void:
	caido = novo
	# Caída, a moto rola só com o próprio peso: o piloto foi para o outro lado.
	mass = dados.massa_moto + (0.0 if novo else dados.massa_piloto)
	inertia = dados.inercia * mass / (dados.massa_moto + dados.massa_piloto)
	center_of_mass = Vector3(0, MASSA_BAIXA, dados.centro_de_massa.z) if novo else dados.centro_de_massa
	# De pé, o raio de cada roda apoia a moto. Caída, ela rola sobre formas sólidas.
	$RodaDianteira.set_deferred("disabled", not novo)
	$RodaTraseira.set_deferred("disabled", not novo)
	$Guidao.set_deferred("disabled", not novo)
	$Piloto.set_deferred("disabled", novo)


func _equilibrar(estado: PhysicsDirectBodyState3D, alvo: float) -> void:
	if global_basis.y.y < 0.0:
		return
	var frente: Vector3 = -global_basis.z
	var aceleracao: float = EQUILIBRIO_P * (alvo - inclinacao()) \
		- EQUILIBRIO_D * angular_velocity.dot(frente)
	estado.apply_torque(frente * aceleracao * dados.inercia.z)


func _simular_roda(estado: PhysicsDirectBodyState3D, roda: Roda, angulo: float,
		freio: float) -> void:
	var base: Basis = global_basis
	var eixo: Vector3 = base.x.rotated(base.y, -angulo)
	var suspensao: Vector3 = base * roda.eixo_suspensao
	var cubo: Vector3 = global_transform * (roda.cubo_estendido + roda.eixo_suspensao * roda.compressao)

	# shortcut: um raio por roda, só vê relevo suave; usar vários ao criar guias e degraus.
	var para_baixo: Vector3 = _no_plano(Vector3.DOWN, eixo)
	var consulta: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cubo - para_baixo * roda.raio,
		cubo + para_baixo * (roda.raio + roda.curso),
		CAMADA_PISO, [get_rid()])
	var toque: Dictionary = estado.get_space_state().intersect_ray(consulta)

	roda.no_chao = false
	roda.deslize = 0.0
	roda.carga = 0.0
	if not toque.is_empty():
		var normal: Vector3 = toque["normal"]
		var alinhamento: float = suspensao.dot(normal)
		if alinhamento > 0.1:
			# Compressão que deixa o pneu encostado no plano do piso.
			var altura: float = (global_transform * roda.cubo_estendido - (toque["position"] as Vector3)).dot(normal)
			var raio_vertical: float = roda.raio * sqrt(1.0 - pow(eixo.dot(normal), 2.0))
			roda.compressao = (raio_vertical - altura) / alinhamento
			roda.no_chao = roda.compressao > 0.0
			if roda.no_chao:
				_aplicar_contato(estado, roda, eixo, suspensao, toque, freio)
	if not roda.no_chao:
		roda.compressao = 0.0
		if roda == traseira:
			trem.avancar(estado.step, velocidade(), 0.0, freio * roda.raio, _massa_contato)
	roda.rotacao = trem.roda if roda == traseira else velocidade() / roda.raio
	roda.compressao = minf(roda.compressao, roda.curso)
	roda.giro = fmod(roda.giro + roda.rotacao * estado.step, TAU)


func _aplicar_contato(estado: PhysicsDirectBodyState3D, roda: Roda, eixo: Vector3,
		suspensao: Vector3, toque: Dictionary, freio: float) -> void:
	var normal: Vector3 = toque["normal"]
	var cubo: Vector3 = global_transform * (roda.cubo_estendido + roda.eixo_suspensao * roda.compressao)
	var contato: Vector3 = cubo + _no_plano(-normal, eixo) * roda.raio
	var braco: Vector3 = contato - global_position
	var v: Vector3 = linear_velocity + angular_velocity.cross(braco - global_basis * center_of_mass)

	var forca_mola: float = roda.mola * roda.compressao \
		+ RIGIDEZ_BATENTE * maxf(roda.compressao - roda.curso, 0.0) \
		- roda.amortecedor * v.dot(normal) / suspensao.dot(normal)
	roda.carga = maxf(forca_mola, 0.0)

	var lado: Vector3 = _no_plano(eixo, normal)
	var frente: Vector3 = normal.cross(lado)
	var v_frente: float = v.dot(frente)
	var resistencia: float = freio + ATRITO_ROLAMENTO * roda.carga
	var lateral: float = -dados.rigidez_lateral * roda.carga * v.dot(lado) \
		/ maxf(absf(v_frente), VELOCIDADE_MIN_DERIVA)
	roda.na_terra = (toque["collider"] as Node).is_in_group(GRUPO_TERRA)
	var limite: float = roda.carga * dados.aderencia * (dados.aderencia_terra if roda.na_terra else 1.0)
	if queimando and roda == traseira:
		limite *= ADERENCIA_QUEIMANDO

	var pneu: Vector2
	if roda == traseira:
		# O que a curva já usa de aderência falta para tração e freio, e vice-versa.
		var uso_lateral: float = minf(absf(lateral) / maxf(limite, 0.001), 1.0)
		var limite_tracao: float = limite * clampf(sqrt(1.0 - uso_lateral * uso_lateral), 0.3, 0.95)
		pneu.x = trem.avancar(estado.step, v_frente, limite_tracao, resistencia * roda.raio, _massa_contato)
		if dianteira.no_chao:
			estado.apply_central_force(frente * maxf(pneu.x, 0.0) * (dados.impulso - 1.0) * smoothstep(8.0, 16.0, v_frente))
		var sobra: float = sqrt(limite * limite - pneu.x * pneu.x)
		pneu.y = clampf(lateral, -sobra, sobra)
		roda.deslize = Vector2(trem.roda * roda.raio - v_frente, v.dot(lado)).length()
	else:
		# Perto de zero o freio só pode anular a velocidade, nunca inverter.
		var parar: float = mass * 0.25 * absf(v_frente) / estado.step
		pneu = Vector2(-signf(v_frente) * minf(resistencia, parar), lateral).limit_length(limite)
		roda.deslize = absf(v.dot(lado))
		if minf(resistencia, parar) > limite:
			roda.deslize += absf(v_frente)
	estado.apply_force(normal * roda.carga + frente * pneu.x + lado * pneu.y,
		# Mover o piloto muda a distância do chão ao centro de massa.
		braco - global_basis * _deslocamento_corpo())


func _no_plano(vetor: Vector3, normal_do_plano: Vector3) -> Vector3:
	return vetor.slide(normal_do_plano).normalized()
