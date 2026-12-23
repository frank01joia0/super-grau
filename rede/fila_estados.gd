class_name FilaEstados
extends RefCounted
## Guarda os retratos de uma moto remota e a mostra um pouco no passado, para esconder perda e atraso irregular.

const INTERVALO: float = 1000.0 / 30.0
const ATRASO_MIN: float = 80.0
const ATRASO_MAX: float = 250.0
## Sem notícia, a moto segue reto por até este tempo (ms) e para.
const ADIANTE_MAX: float = 250.0
const MAXIMO: int = 40
## Diferença (ms) que vale mais pular do que alcançar aos poucos.
const PULO: float = 500.0

var _fila: Array[EstadoMoto] = []
## Diferença média entre o relógio daqui e o de lá, com o atraso da rede embutido.
var _diferenca: float = 0.0
var _variacao: float = 10.0
var _tempo: float = 0.0
var _mostrado: EstadoMoto
var _origem: EstadoMoto
var _seguia_reto: bool = false
var _resto: Vector3 = Vector3.ZERO


func receber(e: EstadoMoto, agora: int) -> void:
	var diferenca: float = agora - e.ms
	if _fila.is_empty() or absf(diferenca - _diferenca) > PULO * 4.0:
		_fila.clear()
		_diferenca = diferenca
		_tempo = agora - _diferenca - atraso()
	_variacao = lerpf(_variacao, absf(diferenca - _diferenca), 0.05)
	_diferenca = lerpf(_diferenca, diferenca, 0.05)
	var onde: int = _fila.size()
	while onde > 0 and _fila[onde - 1].ms > e.ms:
		onde -= 1
	if onde > 0 and _fila[onde - 1].ms == e.ms or onde == 0 and not _fila.is_empty():
		return
	_fila.insert(onde, e)
	if _fila.size() > MAXIMO:
		_fila.pop_front()


## Quanto a moto é mostrada no passado: cobre um pacote perdido e a variação da rede.
func atraso() -> float:
	return clampf(INTERVALO * 2.0 + _variacao * 3.0, ATRASO_MIN, ATRASO_MAX)


## null enquanto não chegou nada.
func avancar(delta: float, agora: int) -> EstadoMoto:
	if _fila.is_empty():
		return null
	var alvo: float = agora - _diferenca - atraso()
	if absf(alvo - _tempo) > PULO:
		_tempo = alvo
	else:
		_tempo += maxf(delta * 1000.0 + (alvo - _tempo) * delta * 2.0, 0.0)
	while _fila.size() >= 2 and _fila[1].ms <= _tempo:
		_fila.pop_front()

	var a: EstadoMoto = _fila[0]
	var novo: EstadoMoto
	var segue_reto: bool = false
	if _tempo <= a.ms:
		novo = a.adiante(0.0)
	elif _fila.size() == 1:
		novo = a.adiante(minf(_tempo - a.ms, ADIANTE_MAX) / 1000.0)
		segue_reto = true
	elif _fila[1].saltos != a.saltos:
		novo = a.adiante(0.0)
	else:
		novo = a.misturar(_fila[1], (_tempo - a.ms) / (_fila[1].ms - a.ms))

	# A notícia chegou e o palpite estava errado: corrige aos poucos em vez de pular.
	if _seguia_reto and a != _origem or _seguia_reto and not segue_reto:
		_resto = _mostrado.posicao + _mostrado.velocidade * delta - novo.posicao
	if _mostrado and _mostrado.saltos != novo.saltos:
		_resto = Vector3.ZERO
	_resto *= exp(-10.0 * delta)
	novo.posicao += _resto
	_seguia_reto = segue_reto
	_origem = a
	_mostrado = novo
	return novo
