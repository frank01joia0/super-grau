class_name EstadoMoto
extends RefCounted
## Retrato de uma moto que viaja pela rede, em 53 bytes.

const TAMANHO: int = 53
const LIMITE: float = 5000.0

## Relógio de quem enviou.
var ms: int = 0
## Muda a cada reposicionamento: quem recebe não desliza a moto pelo caminho.
var saltos: int = 0
var caido: bool = false
var ligado: bool = false
var cortando: bool = false
var partida: bool = false
var frente_no_chao: bool = false
var tras_no_chao: bool = false
var frente_na_terra: bool = false
var tras_na_terra: bool = false
var marcha: int = 0
## Moto.Pose; com a seta, viaja no mesmo byte da marcha.
var pose: int = 0
## Seta ligada: -1 esquerda, 1 direita.
var seta: int = 0
var posicao: Vector3 = Vector3.ZERO
var rotacao: Quaternion = Quaternion.IDENTITY
var velocidade: Vector3 = Vector3.ZERO
var giro: Vector3 = Vector3.ZERO
## rad/s
var roda: float = 0.0
var rpm: float = 0.0
## esterço, corpo, gás, freio dianteiro, freio traseiro, manete, compressão D e T, deslize D e T.
var finos: PackedFloat32Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

## Maior valor de cada um dos `finos`. Os dois primeiros têm sinal.
const ESCALAS: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.4, 0.4, 30.0, 30.0]


static func da_moto(moto: Moto, agora: int) -> EstadoMoto:
	var e: EstadoMoto = EstadoMoto.new()
	var trem: TremDeForca = moto.trem
	e.ms = agora
	e.saltos = moto.saltos
	e.caido = moto.caido
	e.ligado = trem.ligado
	e.cortando = trem.cortando
	e.partida = trem.partida
	e.frente_no_chao = moto.dianteira.no_chao
	e.tras_no_chao = moto.traseira.no_chao
	e.frente_na_terra = moto.dianteira.na_terra
	e.tras_na_terra = moto.traseira.na_terra
	e.marcha = trem.marcha
	e.seta = moto.seta
	e.pose = moto.pose
	e.posicao = moto.global_position
	e.rotacao = moto.global_basis.get_rotation_quaternion()
	e.velocidade = moto.linear_velocity
	e.giro = moto.angular_velocity
	e.roda = trem.roda
	e.rpm = trem.rpm()
	e.finos = [moto.esterco, moto.corpo_suave, trem.gas, moto.freio_dianteiro, moto.freio_traseiro, trem.manete,
		moto.dianteira.compressao, moto.traseira.compressao, moto.dianteira.deslize, moto.traseira.deslize]
	return e


## Põe o retrato em uma moto guiada pela rede.
func aplicar(moto: Moto, delta: float) -> void:
	moto.global_transform = Transform3D(Basis(rotacao), posicao)
	moto.esterco = finos[0]
	moto.corpo_suave = finos[1]
	moto.freio_dianteiro = finos[3]
	moto.freio_traseiro = finos[4]
	var trem: TremDeForca = moto.trem
	trem.gas = finos[2]
	trem.manete = finos[5]
	trem.marcha = marcha
	moto.seta = seta
	moto.pose = pose as Moto.Pose
	trem.ligado = ligado
	trem.cortando = cortando
	trem.partida = partida
	trem.motor = rpm * TremDeForca.RPM
	trem.roda = roda
	var frente: Moto.Roda = moto.dianteira
	var tras: Moto.Roda = moto.traseira
	frente.no_chao = frente_no_chao
	tras.no_chao = tras_no_chao
	frente.na_terra = frente_na_terra
	tras.na_terra = tras_na_terra
	frente.compressao = finos[6]
	tras.compressao = finos[7]
	frente.deslize = finos[8]
	tras.deslize = finos[9]
	frente.giro = fmod(frente.giro + moto.velocidade() / frente.raio * delta, TAU)
	tras.giro = fmod(tras.giro + roda * delta, TAU)
	moto.mostrar_queda(caido)


func para_bytes() -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray()
	b.resize(TAMANHO)
	b.encode_u32(0, ms)
	b.encode_u8(4, saltos)
	var sinais: Array[bool] = [caido, ligado, cortando, partida, frente_no_chao, tras_no_chao, frente_na_terra, tras_na_terra]
	var juntos: int = 0
	for i: int in 8:
		juntos |= int(sinais[i]) << i
	b.encode_u8(5, juntos)
	b.encode_u8(6, marcha | (seta + 1) << 4 | pose << 6)
	for i: int in 3:
		b.encode_float(7 + i * 4, posicao[i])
		b.encode_s16(27 + i * 2, _curto(velocidade[i] * 100.0))
		b.encode_s16(33 + i * 2, _curto(giro[i] * 100.0))
	var q: Vector4 = Vector4(rotacao.x, rotacao.y, rotacao.z, rotacao.w)
	for i: int in 4:
		b.encode_s16(19 + i * 2, _curto(q[i] * 32767.0))
	b.encode_s16(39, _curto(roda * 10.0))
	b.encode_u16(41, clampi(roundi(rpm), 0, 65535))
	for i: int in 10:
		var valor: float = finos[i] / ESCALAS[i]
		if i < 2:
			b.encode_s8(43 + i, roundi(clampf(valor, -1.0, 1.0) * 127.0))
		else:
			b.encode_u8(43 + i, roundi(clampf(valor, 0.0, 1.0) * 255.0))
	return b


## null se os bytes não formam um estado possível: eles vêm de outro aparelho.
static func de_bytes(b: PackedByteArray) -> EstadoMoto:
	if b.size() != TAMANHO:
		return null
	var e: EstadoMoto = EstadoMoto.new()
	e.ms = b.decode_u32(0)
	e.saltos = b.decode_u8(4)
	var juntos: int = b.decode_u8(5)
	e.caido = juntos & 1
	e.ligado = juntos & 2
	e.cortando = juntos & 4
	e.partida = juntos & 8
	e.frente_no_chao = juntos & 16
	e.tras_no_chao = juntos & 32
	e.frente_na_terra = juntos & 64
	e.tras_na_terra = juntos & 128
	e.marcha = b.decode_u8(6) & 15
	e.seta = (b.decode_u8(6) >> 4 & 3) - 1
	e.pose = b.decode_u8(6) >> 6
	for i: int in 3:
		e.posicao[i] = b.decode_float(7 + i * 4)
		e.velocidade[i] = b.decode_s16(27 + i * 2) / 100.0
		e.giro[i] = b.decode_s16(33 + i * 2) / 100.0
	var q: Vector4 = Vector4.ZERO
	for i: int in 4:
		q[i] = b.decode_s16(19 + i * 2) / 32767.0
	e.rotacao = Quaternion(q.x, q.y, q.z, q.w)
	e.roda = b.decode_s16(39) / 10.0
	e.rpm = b.decode_u16(41)
	for i: int in 10:
		e.finos[i] = (b.decode_s8(43 + i) / 127.0 if i < 2 else b.decode_u8(43 + i) / 255.0) * ESCALAS[i]
	if not e.posicao.is_finite() or e.posicao.length() > LIMITE or e.rotacao.length_squared() < 0.5 or e.marcha > 6 or e.seta > 1:
		return null
	e.rotacao = e.rotacao.normalized()
	return e


## Retrato entre este e `b`. As velocidades das pontas dão a curva do caminho.
func misturar(b: EstadoMoto, t: float) -> EstadoMoto:
	var e: EstadoMoto = _copia(self if t < 0.5 else b)
	var tempo: float = (b.ms - ms) / 1000.0
	e.ms = roundi(lerpf(ms, b.ms, t))
	e.posicao = posicao.bezier_interpolate(
		posicao + velocidade * tempo / 3.0, b.posicao - b.velocidade * tempo / 3.0, b.posicao, t)
	e.rotacao = rotacao.slerp(b.rotacao, t)
	e.velocidade = velocidade.lerp(b.velocidade, t)
	e.giro = giro.lerp(b.giro, t)
	e.roda = lerpf(roda, b.roda, t)
	e.rpm = lerpf(rpm, b.rpm, t)
	for i: int in 10:
		e.finos[i] = lerpf(finos[i], b.finos[i], t)
	return e


## Supõe que a moto segue em frente por `segundos`.
func adiante(segundos: float) -> EstadoMoto:
	var e: EstadoMoto = _copia(self)
	e.posicao += velocidade * segundos
	return e


static func _copia(de: EstadoMoto) -> EstadoMoto:
	return de_bytes(de.para_bytes())


static func _curto(valor: float) -> int:
	return clampi(roundi(valor), -32767, 32767)
