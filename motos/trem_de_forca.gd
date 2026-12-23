class_name TremDeForca
extends RefCounted
## Motor → embreagem → câmbio → roda traseira. Não usa nós, para ser testado sozinho.
##
## Embreagem e pneu são atritos com limite: ou andam presos, ou patinam no limite.
## A cada passo resolvemos qual dos casos vale, o que é estável em qualquer marcha.

## Os números ficam salvos nas opções do jogador.
enum Modo { SEMIAUTOMATICO = 1, AUTOMATICO = 2 }

const NOMES_MODO: Dictionary[Modo, String] = {
	Modo.SEMIAUTOMATICO: "Semiautomático",
	Modo.AUTOMATICO: "Automático",
}
const RPM: float = TAU / 60.0
const RENDIMENTO: float = 0.9
## Acima disto (m/s), a troca entre 1ª e 2ª pula o neutro.
const VELOCIDADE_PULA_NEUTRO: float = 2.8
const ESPERA_ENTRE_TROCAS: float = 0.6
const TEMPO_REACOPLAR: float = 0.25

signal marcha_recusada

var modo: Modo = Modo.AUTOMATICO
var acelerador: float = 0.0
## Manete: 0 solta, 1 apertada. Ela só pode soltar mais a embreagem automática.
var manete: float = 0.0
var partida: bool = false
var frente_no_chao: bool = true

## 0 é o neutro.
var marcha: int = 0
var ligado: bool = true
var cortando: bool = false
## Quanto a embreagem está presa: 0 livre, 1 toda presa.
var acoplamento: float = 0.0
## Acelerador que chega ao motor, já com corte de giro e troca. Usado pelo som.
var gas: float = 0.0
## Velocidades angulares em rad/s.
var motor: float = 0.0
var roda: float = 0.0

var _dados: DadosMoto
var _capacidade_embreagem: float
var _acoplamento_automatico: float = 0.0
var _soltou_manete: bool = false
var _tempo_troca: float = 0.0
var _tempo_desde_troca: float = 0.0


func _init(dados: DadosMoto) -> void:
	_dados = dados
	_capacidade_embreagem = dados.embreagem_folga * dados.curva_torque.max_value
	reiniciar()


## Motor ligado e em neutro. Com velocidade, a roda já começa girando junto.
func reiniciar(v: float = 0.0) -> void:
	marcha = 0
	ligado = true
	cortando = false
	acoplamento = 0.0
	_acoplamento_automatico = 0.0
	_soltou_manete = false
	motor = _dados.marcha_lenta * RPM
	roda = v / _dados.raio_traseiro
	_tempo_troca = 0.0
	_tempo_desde_troca = ESPERA_ENTRE_TROCAS


func rpm() -> float:
	return absf(motor) / RPM


func mudar_modo(novo: Modo) -> void:
	modo = novo


func subir() -> void:
	if modo != Modo.AUTOMATICO:
		_pedir_marcha(_vizinha(1))


func descer() -> void:
	if modo != Modo.AUTOMATICO:
		_pedir_marcha(_vizinha(-1))


## Avança um passo e devolve a força do pneu traseiro para a frente (N).
## `massa_contato`: massa que o chão "sente" ao empurrar a moto pelo pneu.
func avancar(passo: float, v: float, limite_pneu: float, torque_freio: float,
		massa_contato: float) -> float:
	_tempo_desde_troca += passo
	_tempo_troca = maxf(_tempo_troca - passo, 0.0)
	if modo == Modo.AUTOMATICO:
		_escolher_marcha()
	_mover_embreagem(passo)

	var reducao: float = _reducao(marcha)
	var capacidade: float = _capacidade_embreagem * acoplamento if marcha > 0 else 0.0
	var inercia_motor: float = _dados.inercia_motor
	var inercia_roda: float = _dados.inercia_roda_traseira
	var raio: float = _dados.raio_traseiro
	var torque_motor: float = _torque_motor(passo)

	var sentido: float = signf(roda) if absf(roda) > 0.01 else signf(v)
	# Perto de zero o freio só pode parar a roda, nunca inverter.
	var freio: float = sentido * minf(torque_freio,
		massa_contato * 0.5 * maxf(absf(v), absf(roda * raio)) / passo * raio)

	# 1) Embreagem e pneu presos.
	var forca: float = _forca_presa(passo, v, massa_contato,
		reducao * RENDIMENTO * (torque_motor + inercia_motor * motor / passo) - freio,
		inercia_roda + inercia_motor * reducao * reducao * RENDIMENTO)
	var roda_presa: float = (v + passo * forca / massa_contato) / raio
	var torque: float = torque_motor + inercia_motor * (motor - reducao * roda_presa) / passo
	# 2) Passou do limite da embreagem: ela patina.
	var capacidade_reducao: float = capacidade * _dados.torque_reducao
	if torque > capacidade or torque < -capacidade_reducao:
		torque = clampf(torque, -capacidade_reducao, capacidade)
		forca = _forca_presa(passo, v, massa_contato, torque * reducao * RENDIMENTO - freio, inercia_roda)
	# 3) Passou do limite do pneu: ele patina, e a embreagem se reajusta.
	if absf(forca) > limite_pneu:
		forca = clampf(forca, -limite_pneu, limite_pneu)
		torque = (motor - reducao * roda + passo * torque_motor / inercia_motor
			+ passo * reducao * (freio + forca * raio) / inercia_roda) \
			/ (passo * (1.0 / inercia_motor + reducao * reducao * RENDIMENTO / inercia_roda))
		torque = clampf(torque, -capacidade_reducao, capacidade)

	motor += passo * (torque_motor - torque) / inercia_motor
	var antes: float = roda
	roda += passo * (torque * reducao * RENDIMENTO - freio - forca * raio) / inercia_roda
	if torque_freio > 0.0 and antes * roda < 0.0 and roda * v <= 0.0:
		roda = 0.0
	_atualizar_ignicao()
	return forca


## Força que mantém o pneu sem patinar, dado o torque e a inércia que chegam à roda.
func _forca_presa(passo: float, v: float, massa_contato: float, torque: float, inercia: float) -> float:
	var raio: float = _dados.raio_traseiro
	var impulso: float = torque + _dados.inercia_roda_traseira * roda / passo
	return (impulso - inercia * v / (passo * raio)) / (raio + inercia / (massa_contato * raio))


func _torque_motor(passo: float) -> float:
	var giro: float = rpm()
	var atrito: float = _dados.freio_motor * (0.35 + 0.65 * giro / _dados.corte_giro)
	gas = 0.0
	if not ligado:
		var arranque: float = 0.0
		if partida:
			arranque = _dados.torque_partida * maxf(1.0 - giro / _dados.giro_partida, 0.0)
		var livre: float = arranque + motor * _dados.inercia_motor / passo
		return arranque - clampf(livre, -atrito, atrito)

	if giro > _dados.corte_giro:
		cortando = true
	elif giro < _dados.corte_giro - 250.0:
		cortando = false
	var pleno: float = _dados.curva_torque.sample(giro)
	if _tempo_troca > 0.0:
		# O motor iguala o giro da nova marcha antes de acoplar.
		var alvo: float = clampf(_rpm_na_marcha(marcha), _dados.marcha_lenta, _dados.corte_giro) * RPM
		return clampf((alvo - motor) * _dados.inercia_motor / passo * 0.3, -atrito * 2.0, pleno)
	gas = 0.0 if cortando else acelerador
	var lenta: float = clampf(atrito + (_dados.marcha_lenta * RPM - motor) * 0.1, 0.0, atrito * 2.0)
	return lerpf(lenta - atrito, pleno, gas)


func _atualizar_ignicao() -> void:
	if ligado and motor < _dados.giro_minimo * RPM:
		ligado = false
		cortando = false
	elif not ligado and motor > _dados.giro_minimo * 1.15 * RPM:
		# Vale para o botão de partida e para pegar no tranco.
		ligado = true


func _mover_embreagem(passo: float) -> void:
	var pela_manete: float = pow(clampf(
		(_dados.embreagem_inicio - manete) / (_dados.embreagem_inicio - _dados.embreagem_fim),
		0.0, 1.0), 1.5)
	if _tempo_troca > 0.0 or not ligado:
		_acoplamento_automatico = 0.0
		acoplamento = 0.0
		return
	# Prende conforme o giro sobe na saída e fica presa com a moto andando.
	var lenta: float = _dados.marcha_lenta
	var saida: float = clampf(
		(rpm() - lenta * 1.15) / (_dados.corte_giro * 0.6 - lenta * 1.15), 0.0, 1.0)
	var andando: float = smoothstep(lenta * 1.1, lenta * 1.8, _rpm_na_marcha(marcha))
	# Quem usa a manete quer o tranco: prende toda, até o giro chegar perto de morrer.
	if manete > _dados.embreagem_inicio:
		_soltou_manete = true
	elif rpm() < lenta * 1.6:
		_soltou_manete = false
	if _soltou_manete:
		saida = 1.0
	# Abre na hora e fecha aos poucos: se demorasse a abrir, travar a roda mataria o motor.
	_acoplamento_automatico = minf(maxf(saida, andando), _acoplamento_automatico + passo / TEMPO_REACOPLAR)
	acoplamento = minf(pela_manete, _acoplamento_automatico)


func _escolher_marcha() -> void:
	if not frente_no_chao or _tempo_troca > 0.0 or _tempo_desde_troca < ESPERA_ENTRE_TROCAS:
		return
	var corte: float = _dados.corte_giro
	var sobe: float = lerpf(0.5, 0.93, acelerador) * corte
	if marcha == 0:
		var nova: int = 1
		while nova < _dados.relacoes.size() and _rpm_na_marcha(nova) > sobe:
			nova += 1
		_engatar(nova)
	elif _rpm_na_marcha(marcha) > sobe and marcha < _dados.relacoes.size():
		_engatar(marcha + 1)
	elif marcha > 1 and _rpm_na_marcha(marcha - 1) < sobe * 0.8:
		_engatar(marcha - 1)


## Ordem do pedal: 1, N, 2, 3...
func _vizinha(sentido: int) -> int:
	if marcha == 0:
		return 2 if sentido > 0 else 1
	var nova: int = marcha + sentido
	var passa_no_neutro: bool = (marcha == 1 and nova == 2) or (marcha == 2 and nova == 1)
	if passa_no_neutro and absf(roda) * _dados.raio_traseiro < VELOCIDADE_PULA_NEUTRO:
		return 0
	return clampi(nova, 1, _dados.relacoes.size())


func _pedir_marcha(nova: int) -> void:
	if nova == marcha:
		return
	var recusada: bool = _tempo_troca > 0.0
	if nova != 0 and nova < marcha:
		recusada = recusada or _rpm_na_marcha(nova) > _dados.corte_giro
	if recusada:
		marcha_recusada.emit()
	else:
		_engatar(nova)


func _engatar(nova: int) -> void:
	marcha = nova
	_tempo_desde_troca = 0.0
	_tempo_troca = _dados.tempo_troca


func _reducao(qual: int) -> float:
	if qual == 0:
		return 0.0
	return _dados.relacoes[qual - 1] * _dados.reducao_primaria * _dados.reducao_final


func _rpm_na_marcha(qual: int) -> float:
	return absf(roda) * _reducao(qual) / RPM
