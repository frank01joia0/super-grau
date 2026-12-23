class_name PainelReal
extends Control
## Mostrador de cada moto, desenhado como o da moto de verdade e posto no modelo por `VisualMoto`.
## Medidas em milímetros a partir do meio do painel, com y para cima; iguais às de `visor` em ferramentas/.

const NEGRITO: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
const TEXTO: Font = preload("res://interface/fontes/BarlowCondensed-SemiBold.ttf")
## Pixels por milímetro.
const PX: float = 2.4
const TAMANHO: Dictionary[String, Vector2] = {
	"cg_150": Vector2(214, 94), "sahara_300": Vector2(165, 85), "xj6": Vector2(230, 104), "s1000rr": Vector2(170, 104),
}
## Quanto cada moto anda com um tanque (km).
const AUTONOMIA: Dictionary[String, float] = { "cg_150": 450.0, "sahara_300": 380.0, "xj6": 300.0, "s1000rr": 250.0 }
const RESERVA: float = 0.12
const MOSTRADOR: Color = Color(0.025, 0.027, 0.03)
const BRANCO: Color = Color(0.92, 0.93, 0.92)
const APAGADO: Color = Color(0.1, 0.105, 0.11)
const VERDE: Color = Color(0.15, 1.0, 0.35)
const AMBAR: Color = Color(1.0, 0.62, 0.05)
const VERMELHO: Color = Color(1.0, 0.16, 0.1)
const AZUL: Color = Color(0.2, 0.45, 1.0)
const LARANJA: Color = Color(1.0, 0.36, 0.08)
## Segmentos acesos por algarismo, na ordem: alto, direita alta, direita baixa, baixo, esquerda baixa, esquerda alta, meio.
const SEGMENTOS: Dictionary[String, int] = {
	"0": 0b0111111, "1": 0b0000110, "2": 0b1011011, "3": 0b1001111, "4": 0b1100110, "5": 0b1101101,
	"6": 0b1111101, "7": 0b0000111, "8": 0b1111111, "9": 0b1101111, "-": 0b1000000, " ": 0, "N": 0b0110111,
}
## Curva do conta-giros da S1000RR: milhares de rpm, x, y de cima e y de baixo.
const CURVA_BMW: Array[Vector4] = [
	Vector4(0, -58, -23, -25), Vector4(4, -45, -22.5, -25), Vector4(8, -31, -20.5, -24), Vector4(9, -18, -12, -20),
	Vector4(10, -4, -4, -13), Vector4(11, 10, 3, -6), Vector4(12, 23, 8, -1), Vector4(14, 37, 10.5, 0), Vector4(16, 51, 11, 0),
]
## Segundos que o motor leva para esquentar.
const AQUECE: float = 120.0

static var _ligado_ha: float = 0.0

var moto: Moto
var id: String
## Quilômetros rodados com esta moto neste aparelho, e desde a largada.
var total: float
var parcial: float = 0.0
var _mostra_giro: float = 0.0
var _mostra_velocidade: float = 0.0


func _ready() -> void:
	id = moto.dados.id()
	size = TAMANHO[id] * PX
	if not moto.remota:
		total = Recordes.ler("odometro", id)


## O celular pode encerrar o jogo depois da pausa, sem passar pela saída.
func _notification(aviso: int) -> void:
	if aviso == NOTIFICATION_EXIT_TREE or aviso == NOTIFICATION_APPLICATION_PAUSED:
		_guardar()


func _guardar() -> void:
	if parcial > 0.01 and not moto.remota:
		Recordes.gravar("odometro", id, total)


## Conta a distância e move os ponteiros, que têm inércia.
func avancar(delta: float) -> void:
	var km: float = absf(moto.velocidade()) * delta / 1000.0
	total += km
	parcial += km
	if moto.trem.ligado and not moto.remota:
		_ligado_ha += delta
	var suave: float = 1.0 - exp(-18.0 * delta)
	_mostra_giro = lerpf(_mostra_giro, moto.trem.rpm() if moto.trem.ligado else 0.0, suave)
	_mostra_velocidade = lerpf(_mostra_velocidade, absf(moto.velocidade()) * 3.6, suave)


## shortcut: o tanque sai do hodômetro e se enche sozinho; guardar o nível quando houver posto de gasolina.
func tanque() -> float:
	return 1.0 - fmod(total / AUTONOMIA[id], 1.0) * (1.0 - RESERVA / 2.0)


func _temperatura() -> int:
	return roundi(lerpf(88.0, 26.0, exp(-_ligado_ha / AQUECE)) + 8.0 * _mostra_giro / moto.dados.corte_giro)


func _draw() -> void:
	match id:
		"cg_150": _cg()
		"sahara_300": _sahara()
		"xj6": _xj6()
		"s1000rr": _bmw()


# ---------------------------------------------------------------- Honda CG 150: dois relógios
func _cg() -> void:
	draw_rect(Rect2(_p(-30, 36), Vector2(60, 72) * PX), Color(0.05, 0.05, 0.055))
	var a: Vector2 = Vector2(-60, 0)
	var b: Vector2 = Vector2(60, 0)
	for c: Vector2 in [a, b]:
		draw_circle(_p(c.x, c.y), 47.0 * PX, MOSTRADOR, true, -1.0, true)
	# Velocímetro: 0 à esquerda, 60 no alto, 140 embaixo à direita.
	for v: int in range(0, 141, 5):
		var g: float = _grau_cg(v)
		var cheio: bool = v % 20 == 0
		_risco(a, g, 38.0 if cheio else (39.5 if v % 10 == 0 else 41.0), 43.5, 0.9 if cheio else 0.5, BRANCO)
		if cheio:
			_texto(NEGRITO, a + _raio(g, 31.0), str(v), 7.5, BRANCO)
	_tambor(a + Vector2(3, 13), "%05d" % (int(total) % 100000), str(int(total * 10.0) % 10), 5.6)
	_tambor(a + Vector2(2, -13), "%03d" % (int(parcial) % 1000), str(int(parcial * 10.0) % 10), 5.6)
	_texto(NEGRITO, a + Vector2(0, -26), "km/h", 6.5, BRANCO)
	_ponteiro(a, _grau_cg(minf(_mostra_velocidade, 145.0)), 36.0, 9.0, 1.7, Color(1.0, 0.2, 0.08))
	# Setas, na janela do meio.
	draw_rect(Rect2(_p(-11, 27), Vector2(22, 20) * PX), Color(0.01, 0.03, 0.025))
	for lado: int in [-1, 1]:
		_seta(Vector2(lado * 5.0, 17), lado, 4.0, VERDE if _pisca(lado) else Color(0.1, 0.2, 0.15))
	# Neutro, farol alto e combustível.
	_setor(b, 200.0, 305.0, 12.0, 33.0, Color(0.95, 0.24, 0.12))
	_setor(b, 311.0, 400.0, 12.0, 33.0, Color(0.95, 0.24, 0.12))
	_setor(b, 204.0, 301.0, 15.0, 30.0, Color(0.1, 0.9, 0.35) if _neutro() else Color(0.02, 0.13, 0.08))
	_setor(b, 315.0, 396.0, 15.0, 30.0, Color(0.02, 0.05, 0.2))
	_texto(NEGRITO, b + _raio(250.0, 22.0), "N", 11.0, Color.WHITE if _neutro() else Color(0.55, 0.65, 0.6))
	_farol(b + _raio(355.0, 22.5), 4.5, Color(0.5, 0.58, 0.8))
	_em_arco(b, "NEUTRAL", 218.0, 37.0, 5.6)
	_em_arco(b, "HI-BEAM", 322.0, 37.0, 5.6)
	var eixo: Vector2 = Vector2(b.x + 3.0, -20.0)
	for i: int in 5:
		_setor(eixo, 200.0 + i * 24.0, 218.0 + i * 24.0, 16.0, 19.0, VERMELHO if i == 0 else BRANCO)
	_texto(TEXTO, eixo + Vector2(-19, -9), "E", 6.0, VERMELHO)
	_texto(TEXTO, eixo + Vector2(12.5, 5), "F", 6.0, BRANCO)
	_bomba(eixo + Vector2(-3, 8.5), 2.6, BRANCO)
	_ponteiro(eixo, lerpf(203.0, 310.0, tanque()), 17.0, 2.0, 1.3, Color(1.0, 0.2, 0.08))


func _grau_cg(v: float) -> float:
	return 180.0 + v * 205.0 / 140.0


## Hodômetro de rodinhas; a dos décimos é branca.
func _tambor(meio: Vector2, inteiros: String, decimo: String, altura: float) -> void:
	var passo: float = altura * 0.72
	var x: float = meio.x - passo * inteiros.length() / 2.0
	for i: int in inteiros.length() + 1:
		var ultimo: bool = i == inteiros.length()
		draw_rect(Rect2(_p(x - passo * 0.46, meio.y + altura * 0.62), Vector2(passo * 0.92, altura * 1.24) * PX), BRANCO if ultimo else Color(0.0, 0.0, 0.0))
		_texto(TEXTO, Vector2(x, meio.y), decimo if ultimo else inteiros[i], altura * 1.15, Color.BLACK if ultimo else BRANCO)
		x += passo


# ---------------------------------------------------------------- Honda Sahara 300: LCD azul
func _sahara() -> void:
	_placa(TAMANHO[id], 14.0, 24.0, Color(0.008, 0.008, 0.01))
	_seta(Vector2(-58, 34), -1, 4.0, VERDE if _pisca(-1) else APAGADO)
	_seta(Vector2(58, 34), 1, 4.0, VERDE if _pisca(1) else APAGADO)
	_texto(NEGRITO, Vector2(0, 34), "N", 8.0, VERDE if _neutro() else APAGADO)
	_texto(TEXTO, Vector2(-38, 34), "(ABS)", 5.5, AMBAR if _mostra_velocidade < 5.0 else APAGADO)
	_bomba(Vector2(-20, 34), 3.2, AMBAR if tanque() < RESERVA else APAGADO)
	_motor(Vector2(22, 34), 3.6, APAGADO if moto.trem.ligado else AMBAR)
	var tela: StyleBoxFlat = StyleBoxFlat.new()
	tela.bg_color = Color(0.03, 0.07, 0.62)
	tela.set_corner_radius_all(int(4.0 * PX))
	draw_style_box(tela, Rect2(_p(-58, 27), Vector2(116, 56) * PX))
	var cor: Color = Color(0.93, 0.96, 1.0)
	# Conta-giros em arco, 0 a 12, com a marcha no meio.
	var c: Vector2 = Vector2(-34, 2)
	var corte: float = moto.dados.corte_giro / 1000.0
	for i: int in 24:
		var mil: float = i * 0.5
		var aceso: bool = _mostra_giro / 1000.0 > mil + 0.2
		var vermelho: bool = mil >= corte - 0.8
		_setor(c, 155.0 + i * 9.6, 163.8 + i * 9.6, 20.0, 23.5, (VERMELHO if vermelho else cor) if aceso else Color(VERMELHO if vermelho else cor, 0.16))
	for i: int in range(0, 13, 2):
		_texto(NEGRITO, c + _raio(155.0 + i * 19.2, 16.0), str(i), 5.2, cor)
	draw_arc(_p(c.x, c.y), 10.5 * PX, 0.0, TAU, 48, cor, 0.6 * PX, true)
	_sete(c, _marcha(), 12.0, cor, 0.08)
	_texto(TEXTO, c + Vector2(0, -13.5), "GEAR", 3.6, cor)
	_texto(TEXTO, c + Vector2(22, -15), "x1000 r/min", 3.4, cor)
	# Combustível: seis barras.
	_texto(TEXTO, Vector2(-51, -24), "E", 5.0, VERMELHO)
	for i: int in 6:
		draw_rect(Rect2(_p(-48 + i * 4.4, -21.5), Vector2(3.8, 4.6) * PX), Color(cor, 1.0 if tanque() * 6.0 > i + 0.15 else 0.12))
	_texto(TEXTO, Vector2(-19, -24), "F", 5.0, cor)
	_sete(Vector2(14, 3), "%3d" % roundi(_mostra_velocidade), 21.0, cor, 0.07)
	_texto(NEGRITO, Vector2(43, -5.5), "km/h", 6.0, cor)
	_sete(Vector2(45, 19), _hora(), 7.0, cor, 0.07)
	_texto(TEXTO, Vector2(0, -15.5), "TOTAL", 3.6, cor)
	_sete(Vector2(9, -23), "%6d" % int(total), 7.0, cor, 0.07)
	_texto(TEXTO, Vector2(26, -24.5), "km", 4.0, cor)
	_sete(Vector2(44, -23), "14.1" if moto.trem.ligado else "12.4", 7.0, cor, 0.0)
	_texto(TEXTO, Vector2(55, -24.5), "v", 4.5, cor)


# ---------------------------------------------------------------- Yamaha XJ6: LCD laranja e conta-giros de ponteiro
func _xj6() -> void:
	draw_colored_polygon(_pontos([-115, -30, -115, 12, -85, 34, 20, 44, 30, -40, -95, -46]), Color(0.01, 0.01, 0.012))
	draw_colored_polygon(_pontos([-93, -34, -88, 13, -76, 23, 6, 27, 13, 18, 13, -26, 6, -33]), LARANJA)
	var cor: Color = Color(0.1, 0.03, 0.0)
	_sete(Vector2(-72, 14), "%3d" % _temperatura(), 6.5, cor, 0.05)
	_texto(TEXTO, Vector2(-60, 13.5), "°C", 5.0, cor)
	_texto(TEXTO, Vector2(-84, -3), "E", 5.0, cor)
	_bomba(Vector2(-84, 4.5), 2.4, cor)
	for i: int in 6:
		var alto: float = 4.0 + i * 0.9
		draw_rect(Rect2(_p(-80 + i * 3.9, -5.5 + alto), Vector2(3.0, alto) * PX), Color(cor, 1.0 if tanque() * 6.0 > i + 0.15 else 0.08))
	_texto(TEXTO, Vector2(-54, -3), "F", 5.0, cor)
	_sete(Vector2(-26, 8), "%3d" % roundi(_mostra_velocidade), 26.0, cor, 0.05)
	_texto(NEGRITO, Vector2(5, -8.5), "km/h", 5.4, cor)
	_sete(Vector2(-75, -21), _hora(), 9.5, cor, 0.05)
	_texto(TEXTO, Vector2(-50, -21), "ODO", 4.4, cor)
	_sete(Vector2(-19, -21), "%6d" % int(total), 9.5, cor, 0.05)
	# Conta-giros até 13 mil, vermelho a partir de 11,5 mil.
	var c: Vector2 = Vector2(66, 3)
	draw_circle(_p(c.x, c.y), 49.0 * PX, MOSTRADOR, true, -1.0, true)
	_setor(c, _grau_xj6(11.5), _grau_xj6(13.0), 42.0, 45.5, VERMELHO)
	draw_arc(_p(c.x, c.y), 45.5 * PX, deg_to_rad(_grau_xj6(0)), deg_to_rad(_grau_xj6(13)), 64, Color(BRANCO, 0.5), 0.5 * PX, true)
	for i: int in 27:
		var cheio: bool = i % 2 == 0
		_risco(c, _grau_xj6(i / 2.0), 39.0 if cheio else 42.0, 45.5, 1.0 if cheio else 0.6, BRANCO)
		if cheio:
			_texto(NEGRITO, c + _raio(_grau_xj6(i / 2.0), 33.0), str(roundi(i / 2.0)), 7.0, BRANCO)
	_texto(NEGRITO, c + Vector2(0, 14), "x1000 r/min", 4.6, BRANCO)
	# Luzes: neutro, setas, farol alto, óleo e motor.
	var parado: bool = not moto.trem.ligado
	_luz(c + Vector2(4, -16), "N", VERDE if _neutro() else APAGADO)
	_seta(c + Vector2(-11, -25), -1, 3.4, VERDE if _pisca(-1) else APAGADO)
	_seta(c + Vector2(-3, -25), 1, 3.4, VERDE if _pisca(1) else APAGADO)
	_farol(c + Vector2(-9, -34), 2.8, Color(AZUL, 0.25))
	_luz(c + Vector2(6, -29), "!", AMBAR if parado else APAGADO)
	_luz(c + Vector2(17, -25), "ÓL", VERMELHO if parado else APAGADO)
	_ponteiro(c, _grau_xj6(_mostra_giro / 1000.0), 40.0, 8.0, 1.8, Color.WHITE, 7.5)


func _grau_xj6(mil: float) -> float:
	return 157.0 + clampf(mil, 0.0, 13.2) * 16.15


# ---------------------------------------------------------------- BMW S1000RR: TFT, tela Pure Ride
func _bmw() -> void:
	_placa(TAMANHO[id], 22.0, 26.0, Color(0.004, 0.004, 0.006))
	var ciano: Color = Color(0.45, 0.85, 0.9)
	draw_rect(Rect2(_p(-62, 34), Vector2(124, 68) * PX), Color(0.01, 0.016, 0.024))
	# Faixa do alto: combustível e modo.
	draw_line(_p(-62, 25.5), _p(62, 25.5), Color(ciano, 0.45), 0.4 * PX, true)
	_bomba(Vector2(-15, 30), 2.4, BRANCO if tanque() > RESERVA else AMBAR)
	for i: int in 8:
		var x: float = -10.0 + i * 2.6
		draw_colored_polygon(_pontos([x, 28, x + 1.8, 28, x + 2.8, 32, x + 1, 32]), Color(BRANCO, 1.0 if tanque() * 8.0 > i + 0.1 else 0.15))
	_texto(TEXTO, Vector2(43, 29.8), ["RAIN", "ROAD", "RACE"][moto.ajuda], 6.5, ciano)
	_sete(Vector2(-22, 17), "%3d" % roundi(_mostra_velocidade), 13.0, Color.WHITE, 0.0)
	_texto(TEXTO, Vector2(1, 12), "km/h", 5.4, BRANCO)
	# A faixa enche ao longo da curva; de 14 mil em diante é vermelha.
	var giro: float = clampf(_mostra_giro / 1000.0, 0.0, 16.0)
	_faixa_bmw(0.0, 16.0, Color(0.09, 0.13, 0.15))
	_faixa_bmw(14.0, 16.0, Color(0.35, 0.05, 0.04))
	_faixa_bmw(0.0, minf(giro, 14.0), Color(0.3, 0.62, 0.68))
	if giro > 14.0:
		_faixa_bmw(14.0, giro, Color(1.0, 0.28, 0.2))
	for i: int in CURVA_BMW.size():
		var k: Vector4 = CURVA_BMW[i]
		var cor: Color = Color(1.0, 0.35, 0.28) if k.x >= 14.0 else BRANCO
		if i > 0:
			draw_line(_p(CURVA_BMW[i - 1].y, CURVA_BMW[i - 1].z), _p(k.y, k.z), cor, 0.8 * PX, true)
		draw_line(_p(k.y, k.z), _p(k.y, k.z - 2.2), cor, 0.6 * PX, true)
		_texto(NEGRITO, Vector2(k.y + 0.5, k.z + 4.0), str(int(k.x)), 9.0 if i == 0 else 6.0, cor)
	_texto(TEXTO, Vector2(2, -26), "RPM x 1000", 3.6, Color(BRANCO, 0.6))
	var caixa: Color = Color(0.1, 0.5, 0.2) if _neutro() else Color(0.12, 0.16, 0.19)
	# Perto do corte a marcha pisca, avisando a troca.
	if giro > moto.dados.corte_giro / 1000.0 * 0.93 and fmod(Time.get_ticks_msec() / 1000.0, 0.16) < 0.08:
		caixa = Color(1.0, 0.25, 0.15)
	draw_rect(Rect2(_p(37, -5), Vector2(17, 17) * PX), caixa)
	_texto(NEGRITO, Vector2(45, -13.8), _marcha(), 18.0, Color.WHITE)
	_texto(TEXTO, Vector2(46, -28), _hora(), 7.0, BRANCO)
	# Luzes ao lado da tela.
	for lado: int in [-1, 1]:
		_seta(Vector2(lado * 72, 22), lado, 5.0, VERDE if _pisca(lado) else APAGADO)
	_texto(TEXTO, Vector2(72, -6), "(ABS)", 5.0, AMBAR if _mostra_velocidade < 5.0 else APAGADO)
	_motor(Vector2(72, -16), 3.4, APAGADO if moto.trem.ligado else AMBAR)


func _faixa_bmw(de: float, ate: float, cor: Color) -> void:
	for i: int in CURVA_BMW.size() - 1:
		var a: Vector4 = CURVA_BMW[i]
		var b: Vector4 = CURVA_BMW[i + 1]
		if ate <= a.x + 0.01 or de >= b.x:
			continue
		var e: Vector4 = a.lerp(b, clampf(inverse_lerp(a.x, b.x, de), 0.0, 1.0))
		var f: Vector4 = a.lerp(b, clampf(inverse_lerp(a.x, b.x, ate), 0.0, 1.0))
		draw_colored_polygon(_pontos([e.y, e.z, f.y, f.z, f.y, f.w, e.y, e.w]), cor)


# ---------------------------------------------------------------- peças
func _neutro() -> bool:
	return moto.trem.marcha == 0


func _marcha() -> String:
	return "N" if _neutro() else str(moto.trem.marcha)


func _pisca(lado: int) -> bool:
	return (moto.caido or moto.seta == lado) and VisualMoto.piscou()


func _hora() -> String:
	var agora: Dictionary = Time.get_time_dict_from_system()
	return "%2d:%02d" % [agora["hour"], agora["minute"]]


func _p(x: float, y: float) -> Vector2:
	return size / 2.0 + Vector2(x, -y) * PX


func _pontos(mm: Array[float]) -> PackedVector2Array:
	var saida: PackedVector2Array = []
	for i: int in range(0, mm.size(), 2):
		saida.append(_p(mm[i], mm[i + 1]))
	return saida


## Do meio do relógio até `mm` de distância. Graus como na tela: 0 à direita, 270 em cima.
func _raio(graus: float, mm: float) -> Vector2:
	var v: Vector2 = Vector2.from_angle(deg_to_rad(graus)) * mm
	return Vector2(v.x, -v.y)


func _risco(c: Vector2, graus: float, de: float, ate: float, largura: float, cor: Color) -> void:
	var a: Vector2 = c + _raio(graus, de)
	var b: Vector2 = c + _raio(graus, ate)
	draw_line(_p(a.x, a.y), _p(b.x, b.y), cor, largura * PX, true)


func _setor(c: Vector2, de: float, ate: float, dentro: float, fora: float, cor: Color) -> void:
	draw_arc(_p(c.x, c.y), (dentro + fora) / 2.0 * PX, deg_to_rad(de), deg_to_rad(ate), maxi(4, int((ate - de) / 5.0)), cor, (fora - dentro) * PX, true)


func _ponteiro(c: Vector2, graus: float, ponta: float, cauda: float, largura: float, cor: Color, miolo: float = 5.0) -> void:
	var lado: Vector2 = _raio(graus + 90.0, largura / 2.0)
	var a: Vector2 = c - _raio(graus, cauda)
	var b: Vector2 = c + _raio(graus, ponta)
	draw_colored_polygon(_pontos([a.x - lado.x, a.y - lado.y, a.x + lado.x, a.y + lado.y, b.x + lado.x * 0.4, b.y + lado.y * 0.4, b.x - lado.x * 0.4, b.y - lado.y * 0.4]), cor)
	draw_circle(_p(c.x, c.y), miolo * PX, Color(0.06, 0.06, 0.065), true, -1.0, true)


func _placa(tamanho: Vector2, topo: float, baixo: float, cor: Color) -> void:
	var l: float = tamanho.x / 2.0
	var a: float = tamanho.y / 2.0
	draw_colored_polygon(_pontos([-l, -a + baixo, -l, a - topo, -l + topo, a, l - topo, a, l, a - topo, l, -a + baixo, l - baixo, -a, -l + baixo, -a]), cor)


func _texto(fonte: Font, onde: Vector2, texto: String, altura: float, cor: Color) -> void:
	var corpo: int = roundi(altura * PX)
	var largura: float = fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	draw_string(fonte, _p(onde.x, onde.y) + Vector2(-largura / 2.0, corpo * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, cor)


func _em_arco(c: Vector2, texto: String, de: float, raio: float, altura: float) -> void:
	var corpo: int = roundi(altura * PX)
	var graus: float = de
	for letra: String in texto:
		var largura: float = NEGRITO.get_string_size(letra, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
		var passo: float = rad_to_deg((largura / PX + 0.7) / raio)
		var onde: Vector2 = c + _raio(graus + passo / 2.0, raio)
		draw_set_transform(_p(onde.x, onde.y), deg_to_rad(graus + passo / 2.0 + 90.0))
		draw_string(NEGRITO, Vector2(-largura / 2.0, corpo * 0.35), letra, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, BRANCO)
		graus += passo
	draw_set_transform(Vector2.ZERO)


## Algarismos de sete segmentos, centrados em `onde`. `fantasma`: quanto os apagados ainda aparecem.
func _sete(onde: Vector2, texto: String, altura: float, cor: Color, fantasma: float) -> void:
	var l: float = altura * 0.46
	var passo: float = l * 1.38
	var largura: float = 0.0
	for letra: String in texto:
		largura += passo * (0.45 if letra in ":." else 1.0)
	var x: float = onde.x - largura / 2.0
	var e: float = altura * 0.075
	var h: float = altura / 2.0
	for letra: String in texto:
		if letra in ":.":
			for y: float in ([-0.45] if letra == "." else [-0.2, 0.2]) as Array[float]:
				draw_circle(_p(x + passo * 0.16 + y * altura * 0.16, onde.y + y * altura), e * PX, cor, true, -1.0, true)
			x += passo * 0.45
			continue
		var m: float = x + passo / 2.0
		var pontas: Array[Vector4] = [
			Vector4(-l / 2, h, l / 2, h), Vector4(l / 2, h, l / 2, 0), Vector4(l / 2, 0, l / 2, -h), Vector4(-l / 2, -h, l / 2, -h),
			Vector4(-l / 2, 0, -l / 2, -h), Vector4(-l / 2, h, -l / 2, 0), Vector4(-l / 2, 0, l / 2, 0),
		]
		for i: int in 7:
			var aceso: bool = SEGMENTOS[letra] >> i & 1
			if not aceso and fantasma <= 0.0:
				continue
			var a: Vector2 = Vector2(pontas[i].x, pontas[i].y)
			var b: Vector2 = Vector2(pontas[i].z, pontas[i].w)
			var d: Vector2 = (b - a).normalized()
			var n: Vector2 = Vector2(-d.y, d.x) * e
			a += d * e * 0.35
			b -= d * e * 0.35
			var mm: Array[float] = []
			for q: Vector2 in [a, a + d * e + n, b - d * e + n, b, b - d * e - n, a + d * e - n]:
				# Inclinados como no visor de verdade.
				mm.append_array([m + q.x + q.y * 0.12, onde.y + q.y])
			draw_colored_polygon(_pontos(mm), cor if aceso else Color(cor, fantasma))
		x += passo


func _seta(c: Vector2, lado: int, r: float, cor: Color) -> void:
	draw_colored_polygon(_pontos([c.x + lado * r, c.y, c.x, c.y + r, c.x, c.y + r * 0.4, c.x - lado * r, c.y + r * 0.4,
		c.x - lado * r, c.y - r * 0.4, c.x, c.y - r * 0.4, c.x, c.y - r]), cor)


func _luz(c: Vector2, letra: String, cor: Color) -> void:
	draw_circle(_p(c.x, c.y), 4.4 * PX, cor, true, -1.0, true)
	_texto(NEGRITO, c, letra, 5.6, Color(0, 0, 0, 0.75))


func _farol(c: Vector2, r: float, cor: Color) -> void:
	draw_arc(_p(c.x, c.y), r * 0.8 * PX, -PI / 2.0, PI / 2.0, 12, cor, 0.6 * PX, true)
	draw_line(_p(c.x, c.y + r * 0.8), _p(c.x, c.y - r * 0.8), cor, 0.6 * PX, true)
	for i: int in 4:
		var y: float = c.y + (i - 1.5) * r * 0.45
		draw_line(_p(c.x - r * 0.4, y), _p(c.x - r * 1.5, y), cor, 0.5 * PX, true)


func _bomba(c: Vector2, r: float, cor: Color) -> void:
	draw_rect(Rect2(_p(c.x - r * 0.8, c.y + r), Vector2(r * 1.2, r * 2.0) * PX), cor)
	draw_rect(Rect2(_p(c.x - r * 0.55, c.y + r * 0.75), Vector2(r * 0.7, r * 0.6) * PX), Color(0, 0, 0, 0.7))
	draw_polyline(_pontos([c.x + r * 0.4, c.y - r * 0.1, c.x + r * 0.75, c.y - r * 0.1, c.x + r * 0.75, c.y - r * 0.8, c.x + r * 1.05, c.y - r * 0.8, c.x + r * 1.05, c.y + r * 0.4, c.x + r * 0.7, c.y + r * 0.9]), cor, 0.45 * PX, true)


func _motor(c: Vector2, r: float, cor: Color) -> void:
	draw_colored_polygon(_pontos([c.x - r, c.y - r * 0.7, c.x - r, c.y + r * 0.4, c.x - r * 0.4, c.y + r * 0.8, c.x + r * 0.6, c.y + r * 0.8,
		c.x + r * 0.7, c.y + r * 0.3, c.x + r * 1.2, c.y + r * 0.3, c.x + r * 1.2, c.y - r * 0.6, c.x + r * 0.5, c.y - r * 0.9, c.x - r * 0.5, c.y - r * 0.9]), cor)
