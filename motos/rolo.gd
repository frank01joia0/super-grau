class_name Rolo
extends RefCounted
## Dinamômetro de rolo: a roda traseira acelera um rolo pesado, e a força medida nele dá a potência.
## Usa o mesmo trem de força da pista, então mede a moto como ela anda.

enum Fase { PARADO, PUXANDO, FREANDO }

## Quanto dura a puxada (s), do giro inicial ao corte.
const DURACAO: float = 6.0
const PARADA: float = 2.0
const GIRO_INICIAL: float = 0.28
const PASSO_CURVA: float = 100.0

var fase: Fase = Fase.PARADO
## Medidas: x é o giro, y a potência na roda (cv).
var curva: PackedVector2Array = []
## A puxada anterior, para comparar.
var anterior: PackedVector2Array = []
## Velocidade da superfície do rolo (m/s).
var v: float = 0.0

var _trem: TremDeForca
var _massa: float
var _reducao: float
## Parte da força que só acelera o motor e a roda; o rolo devolve essa conta.
var _giratoria: float
var _freada: float


func puxar(trem: TremDeForca, dados: DadosMoto) -> void:
	_trem = trem
	if not curva.is_empty():
		anterior = curva
	curva = []
	fase = Fase.PUXANDO
	# Penúltima marcha, perto de 1 para 1.
	var marcha: int = maxi(dados.relacoes.size() - 1, 1)
	var por_giro: float = TremDeForca.RPM * dados.raio_traseiro / (dados.relacoes[marcha - 1] * dados.reducao_primaria * dados.reducao_final)
	v = dados.corte_giro * GIRO_INICIAL * por_giro
	var fim: float = dados.corte_giro * por_giro
	# Rolo do tamanho da moto: a puxada dura o mesmo na CG e na S1000RR.
	_massa = dados.potencia_cv() * 735.5 * 0.6 * DURACAO * 2.0 / (fim * fim - v * v)
	_reducao = dados.relacoes[marcha - 1] * dados.reducao_primaria * dados.reducao_final
	_giratoria = (dados.inercia_roda_traseira + dados.inercia_motor * _reducao * _reducao * TremDeForca.RENDIMENTO) / (dados.raio_traseiro * dados.raio_traseiro * _massa)
	trem.mudar_modo(TremDeForca.Modo.SEMIAUTOMATICO)
	trem.reiniciar(v)
	trem.marcha = marcha
	trem.motor = dados.corte_giro * GIRO_INICIAL * TremDeForca.RPM


## Um passo de simulação. Falso quando não há mais o que fazer.
func avancar(passo: float) -> bool:
	match fase:
		Fase.PUXANDO:
			_trem.acelerador = 1.0
			# Enquanto a embreagem patina, a força medida não é a do motor.
			var presa: bool = absf(_trem.motor - _trem.roda * _reducao) < _trem.motor * 0.002
			var forca: float = _trem.avancar(passo, v, INF, 0.0, _massa)
			v += forca / _massa * passo
			var giro: float = _trem.rpm()
			if _trem.cortando or not _trem.ligado:
				fase = Fase.FREANDO
				_freada = v / PARADA
			elif presa and _trem.acoplamento > 0.99 and (curva.is_empty() or giro >= curva[-1].x + PASSO_CURVA):
				curva.append(Vector2(giro, forca * (1.0 + _giratoria) * v / 735.5))
		Fase.FREANDO:
			_trem.acelerador = 0.0
			_trem.manete = 1.0
			v = maxf(v - _freada * passo, 0.0)
			_trem.avancar(passo, v, INF, 0.0, _massa)
			if v <= 0.0:
				_trem.manete = 0.0
				_trem.reiniciar()
				fase = Fase.PARADO
	return fase != Fase.PARADO


## Maior potência da curva: x é o giro, y os cv.
static func pico(medidas: PackedVector2Array) -> Vector2:
	var melhor: Vector2 = Vector2.ZERO
	for p: Vector2 in medidas:
		if p.y > melhor.y:
			melhor = p
	return melhor


## Torque em kgf.m no giro e na potência dados.
static func torque(p: Vector2) -> float:
	return p.y * 735.5 / (p.x * TremDeForca.RPM) / 9.80665


static func pico_torque(medidas: PackedVector2Array) -> float:
	var melhor: float = 0.0
	for p: Vector2 in medidas:
		melhor = maxf(melhor, torque(p))
	return melhor
