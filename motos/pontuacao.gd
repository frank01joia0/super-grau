class_name Pontuacao
extends RefCounted
## Reconhece e pontua grau, RL e pneu queimando (borrachão e zerinho). Não usa nós, para o servidor poder repetir a conta.

enum Tipo { NENHUMA, GRAU, RL, ZERINHO }

const ANGULO_MIN: float = deg_to_rad(8.0)
const TEMPO_MIN: float = 0.4
const VELOCIDADE_MIN: float = 0.5
## A roda pode tocar o chão por este tempo sem encerrar a manobra.
const TOLERANCIA_TOQUE: float = 0.12
const INCLINACAO_CURVA: float = deg_to_rad(6.0)
## Velocidade de arfagem (rad/s) até a qual o pouso conta como limpo.
const POUSO_LIMPO_MAX: float = 1.3
## Raspadão: daqui para cima a rabeta encosta no chão, em todas as motos.
const ANGULO_RASPAR: float = deg_to_rad(75.0)
const BONUS_RASPAR: float = 3.0
## Quanto cada manobra com o corpo, em Moto.Pose, multiplica o grau.
const BONUS_POSE: Array[float] = [1.0, 1.5, 1.75, 2.0]
## Pneu queimando: escorrega mais que isto (m/s) com a moto quase no lugar (m/s).
const DESLIZE_BORRACHA: float = 4.0
const VELOCIDADE_BORRACHA: float = 3.0
const TEMPO_MIN_BORRACHA: float = 1.0
const TOLERANCIA_BORRACHA: float = 0.3
const PONTOS_BORRACHA: float = 10.0
const PONTOS_VOLTA: float = 60.0
const PONTOS_TROCA: float = 50.0
const BONUS_CURVA: float = 1.5
const BONUS_POUSO: float = 1.5

signal terminou(tipo: Tipo, pontos: int, pouso_limpo: bool)
signal perdeu(tipo: Tipo)

var tipo: Tipo = Tipo.NENHUMA
var tempo: float = 0.0
var distancia: float = 0.0
var angulo_max: float = 0.0
var trocas: int = 0
var pontos: float = 0.0
var raspou: bool = false
## Quanto a moto já rodou no zerinho (rad), com sinal.
var rodou: float = 0.0
var total: int = 0
var recorde: int = 0

var _marcha: int = 0
var _tempo_toque: float = 0.0
var _pouso_limpo: bool = false


## `angulo`: arfagem em rad, positiva com a frente alta. `deslize`: do pneu traseiro (m/s). `guinada` em rad/s.
func avancar(passo: float, frente_no_chao: bool, tras_no_chao: bool, angulo: float,
		velocidade_arfagem: float, v: float, inclinacao: float, marcha: int,
		deslize: float = 0.0, guinada: float = 0.0, pose: int = 0) -> void:
	var queimando: bool = frente_no_chao and tras_no_chao and deslize > DESLIZE_BORRACHA and absf(v) < VELOCIDADE_BORRACHA
	if tipo == Tipo.NENHUMA:
		if v > VELOCIDADE_MIN and tras_no_chao and not frente_no_chao and angulo > ANGULO_MIN:
			_comecar(Tipo.GRAU, marcha)
		elif v > VELOCIDADE_MIN and frente_no_chao and not tras_no_chao and angulo < -ANGULO_MIN:
			_comecar(Tipo.RL, marcha)
		elif queimando:
			_comecar(Tipo.ZERINHO, marcha)
		return

	if tipo == Tipo.ZERINHO:
		_tempo_toque = 0.0 if queimando else _tempo_toque + passo
		if queimando:
			tempo += passo
			rodou += guinada * passo
			pontos += (PONTOS_BORRACHA + absf(guinada) / TAU * PONTOS_VOLTA) * passo
		elif _tempo_toque > TOLERANCIA_BORRACHA or not frente_no_chao or not tras_no_chao:
			_encerrar()
		return

	var roda_alta_no_chao: bool = frente_no_chao if tipo == Tipo.GRAU else tras_no_chao
	var roda_baixa_no_chao: bool = tras_no_chao if tipo == Tipo.GRAU else frente_no_chao
	if roda_alta_no_chao:
		if _tempo_toque == 0.0:
			_pouso_limpo = absf(velocidade_arfagem) < POUSO_LIMPO_MAX
		_tempo_toque += passo
		if _tempo_toque > TOLERANCIA_TOQUE:
			_encerrar()
		return
	_tempo_toque = 0.0
	if not roda_baixa_no_chao or v < VELOCIDADE_MIN:
		return

	var graus: float = rad_to_deg(absf(angulo))
	tempo += passo
	distancia += v * passo
	angulo_max = maxf(angulo_max, absf(angulo))
	if tipo == Tipo.GRAU:
		var ganho: float = (20.0 + graus + v) * passo
		if absf(inclinacao) > INCLINACAO_CURVA:
			ganho *= BONUS_CURVA
		if angulo > ANGULO_RASPAR - deg_to_rad(1.0):
			ganho *= BONUS_RASPAR
			raspou = true
		ganho *= BONUS_POSE[pose]
		pontos += ganho
		if marcha > 0 and marcha != _marcha:
			trocas += 1
			pontos += PONTOS_TROCA
			_marcha = marcha
	else:
		pontos += (40.0 + graus * 2.0 + v * 2.0) * passo


func voltas() -> float:
	return absf(rodou) / TAU


## Caiu: perde os pontos da manobra.
func cair() -> void:
	if tipo != Tipo.NENHUMA:
		var perdida: Tipo = tipo
		tipo = Tipo.NENHUMA
		perdeu.emit(perdida)


func _comecar(novo: Tipo, marcha: int) -> void:
	tipo = novo
	tempo = 0.0
	distancia = 0.0
	angulo_max = 0.0
	trocas = 0
	pontos = 0.0
	raspou = false
	rodou = 0.0
	_marcha = marcha
	_tempo_toque = 0.0


func _encerrar() -> void:
	var feita: Tipo = tipo
	tipo = Tipo.NENHUMA
	if tempo < (TEMPO_MIN_BORRACHA if feita == Tipo.ZERINHO else TEMPO_MIN):
		return
	if feita == Tipo.RL and _pouso_limpo:
		pontos *= BONUS_POUSO
	var ganhos: int = roundi(pontos)
	total += ganhos
	recorde = maxi(recorde, ganhos)
	terminou.emit(feita, ganhos, _pouso_limpo)
