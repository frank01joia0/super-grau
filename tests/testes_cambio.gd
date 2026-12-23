extends Node
## Motor, embreagem e câmbio sobre um "carrinho" de uma dimensão, sem física 3D.

const PASSO: float = 1.0 / 120.0
const MASSA: float = 203.0

var _dados: DadosMoto = load("res://motos/cg_150.tres")
var _trem: TremDeForca
var _v: float = 0.0
var _limite_pneu: float = 1300.0
var _giro_max: float = 0.0
var _recusas: int = 0
var _falhas: int = 0


func _ready() -> void:
	_embreagem()
	_motor_morre()
	_roda_travada()
	_partida()
	_corte_de_giro()
	_ordem_das_marchas()
	_semiautomatico()
	_automatico()
	_grau_trava_automatico()
	_troca_de_modo()
	_recursos_da_s1000rr()
	print("FALHAS CAMBIO: %d" % _falhas)
	get_tree().quit(mini(_falhas, 1))


func _embreagem() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	# Meia embreagem com giro alto patina; solta toda, motor e roda giram juntos.
	_engatar_primeira()
	_trem.acelerador = 0.6
	_andar(0.5)
	_conferir("manete apertada desliga o motor da roda", _trem.acoplamento == 0.0 and _v < 0.05, "")
	_trem.manete = 0.52
	_andar(0.3)
	var patinagem: float = _trem.rpm() - _rpm_da_roda(1)
	_conferir("meia embreagem patina e empurra", patinagem > 1000.0 and _v > 0.3,
		"%.0f rpm, %.1f m/s" % [patinagem, _v])
	_soltar_manete(0.5)
	_andar(1.0)
	_conferir("embreagem presa não patina", absf(_trem.rpm() - _rpm_da_roda(1)) < 5.0 and _trem.ligado,
		"%.0f / %.0f rpm" % [_trem.rpm(), _rpm_da_roda(1)])


func _motor_morre() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	_andar(10.0)
	_conferir("marcha lenta estável", _trem.ligado and absf(_trem.rpm() - 1400.0) < 100.0, "%.0f rpm" % _trem.rpm())
	_engatar_primeira()
	_trem.manete = 0.0
	_andar(1.0)
	_conferir("soltar a embreagem na lenta não mata o motor", _trem.ligado, "%.0f rpm" % _trem.rpm())


func _roda_travada() -> void:
	for arquivo: String in ["cg_150", "s1000rr"]:
		_dados = load("res://motos/%s.tres" % arquivo)
		_novo(TremDeForca.Modo.SEMIAUTOMATICO, 12.0)
		_trem.marcha = 1
		_andar(0.5)
		_andar(2.0, 1500.0)
		_conferir("%s: travar a roda traseira não mata o motor" % arquivo, _trem.ligado and absf(_trem.roda) < 1.0,
			"%.0f rpm" % _trem.rpm())
	_dados = load("res://motos/cg_150.tres")


func _partida() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	_desligar()
	_trem.partida = true
	_andar(1.0)
	_conferir("partida liga em neutro", _trem.ligado, "%.0f rpm" % _trem.rpm())
	_desligar()
	_trem.marcha = 1
	_trem.manete = 1.0
	_trem.partida = true
	_andar(1.0)
	_conferir("partida liga engatada com embreagem", _trem.ligado and absf(_v) < 0.1, "")
	_desligar()
	_trem.partida = false
	_andar(2.0)
	_conferir("motor desligado para e não volta sozinho", not _trem.ligado and _trem.rpm() < 1.0, "%.1f rpm" % _trem.rpm())


func _corte_de_giro() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	_trem.acelerador = 1.0
	_giro_max = 0.0
	var cortes: int = 0
	var antes: bool = false
	for i: int in 240:
		_andar(PASSO)
		cortes += int(_trem.cortando and not antes)
		antes = _trem.cortando
	_conferir("corte de giro segura e repete", cortes > 3 and _giro_max < _dados.corte_giro * 1.03,
		"%d cortes, máx %.0f rpm" % [cortes, _giro_max])


func _ordem_das_marchas() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	_trem.manete = 1.0
	_andar(PASSO)
	var ordem: Array[int] = []
	_trem.descer()
	_andar(0.3)
	ordem.append(_trem.marcha)
	for i: int in 7:
		_trem.subir()
		_andar(0.3)
		ordem.append(_trem.marcha)
	_conferir("ordem parada: 1-N-2-3-4-5", str(ordem) == "[1, 0, 2, 3, 4, 5, 5, 5]", str(ordem))
	ordem.clear()
	for i: int in 7:
		_trem.descer()
		_andar(0.3)
		ordem.append(_trem.marcha)
	_conferir("ordem descendo", str(ordem) == "[4, 3, 2, 0, 1, 1, 1]", str(ordem))
	_novo(TremDeForca.Modo.SEMIAUTOMATICO, 8.0)
	_trem.manete = 1.0
	_andar(PASSO)
	_trem.descer()
	_andar(0.3)
	_trem.subir()
	_conferir("em movimento, 1ª para 2ª pula o neutro", _trem.marcha == 2, str(_trem.marcha))


func _semiautomatico() -> void:
	_novo(TremDeForca.Modo.SEMIAUTOMATICO)
	_trem.descer()
	_andar(2.0)
	_conferir("semi parado não anda nem morre", _trem.ligado and absf(_v) < 0.05 and _trem.marcha == 1, "%.2f m/s" % _v)
	_trem.acelerador = 1.0
	_andar(6.0)
	_conferir("semi não troca sozinho", _trem.marcha == 1 and _v > 8.0, "%.1f m/s" % _v)
	for i: int in 4:
		_trem.subir()
		_andar(2.0)
	_conferir("semi troca sem embreagem", _trem.marcha == 5 and _trem.ligado, str(_trem.marcha))
	_trem.descer()
	_andar(0.5)
	_recusas = 0
	for i: int in 3:
		_trem.descer()
		_andar(0.4)
	_conferir("semi recusa redução que estoura o giro", _recusas > 0 and _trem.marcha > 1, str(_trem.marcha))


func _automatico() -> void:
	_novo(TremDeForca.Modo.AUTOMATICO)
	_trem.acelerador = 1.0
	var trocas: int = 0
	var antes: int = 1
	for i: int in 40 * 120:
		_andar(PASSO)
		trocas += int(_trem.marcha != antes)
		antes = _trem.marcha
	_conferir("automático sobe até a 5ª sem ficar indo e voltando", _trem.marcha == 5 and trocas <= 6,
		"%d trocas, %.0f km/h" % [trocas, _v * 3.6])
	_trem.acelerador = 0.0
	_andar(12.0, 900.0)
	_conferir("automático para em 1ª, ligado", _trem.marcha == 1 and _trem.ligado and absf(_v) < 0.05,
		"marcha %d, %.0f rpm" % [_trem.marcha, _trem.rpm()])


func _grau_trava_automatico() -> void:
	_novo(TremDeForca.Modo.AUTOMATICO)
	_trem.acelerador = 1.0
	_andar(0.5)
	_trem.frente_no_chao = false
	_andar(6.0)
	var no_grau: int = _trem.marcha
	_trem.frente_no_chao = true
	_andar(1.0)
	_conferir("automático não troca no grau", no_grau == 1 and _trem.marcha > 1, "%d, depois %d" % [no_grau, _trem.marcha])


func _troca_de_modo() -> void:
	_novo(TremDeForca.Modo.AUTOMATICO)
	_andar(1.0)
	_trem.mudar_modo(TremDeForca.Modo.SEMIAUTOMATICO)
	_andar(1.0)
	_conferir("mudar para semi parado não mata o motor", _trem.ligado and _trem.marcha == 1, "")
	_novo(TremDeForca.Modo.AUTOMATICO, 12.0)
	_trem.acelerador = 0.3
	_andar(1.0)
	var marcha: int = _trem.marcha
	_trem.mudar_modo(TremDeForca.Modo.SEMIAUTOMATICO)
	_andar(1.0)
	_conferir("mudar para semi andando mantém a marcha", _trem.ligado and _trem.marcha == marcha and marcha > 0, str(marcha))


func _recursos_da_s1000rr() -> void:
	var cg: DadosMoto = _dados
	_dados = load("res://motos/s1000rr.tres")
	_novo(TremDeForca.Modo.SEMIAUTOMATICO, 25.0)
	_trem.marcha = 2
	_trem.acelerador = 1.0
	_andar(0.3)
	_trem.subir()
	_andar(0.08)
	_conferir("S1000RR troca quase na hora", _trem.marcha == 3 and _trem.ligado, "")
	# Pneu com aderência de sobra, para medir só a embreagem.
	_limite_pneu = 5000.0
	var trancos: Array[float] = []
	for deslizante: float in [_dados.torque_reducao, 1.0]:
		_dados = _dados.duplicate()
		_dados.torque_reducao = deslizante
		_novo(TremDeForca.Modo.SEMIAUTOMATICO, 28.0)
		_trem.marcha = 1
		_trem.motor = 200.0
		_trem._acoplamento_automatico = 1.0
		_andar(0.05)
		trancos.append(28.0 - _v)
	_conferir("embreagem deslizante alivia o tranco", trancos[0] < trancos[1] * 0.6, str(trancos))
	_dados = cg


func _novo(modo: TremDeForca.Modo, v: float = 0.0) -> void:
	_trem = TremDeForca.new(_dados)
	_trem.marcha_recusada.connect(func() -> void: _recusas += 1)
	_trem.modo = modo
	_trem.reiniciar(v)
	_v = v


func _engatar_primeira() -> void:
	_trem.manete = 1.0
	_andar(PASSO)
	_trem.descer()


func _soltar_manete(tempo: float) -> void:
	var inicio: float = _trem.manete
	var passos: int = roundi(tempo / PASSO)
	for i: int in passos:
		_trem.manete = inicio * (1.0 - float(i + 1) / passos)
		_andar(PASSO)


func _desligar() -> void:
	_trem.ligado = false
	_trem.motor = 0.0
	_trem.partida = false


func _andar(tempo: float, freio: float = 0.0) -> void:
	for i: int in roundi(tempo / PASSO):
		# 30 N de rolamento, como na moto.
		var forca: float = _trem.avancar(PASSO, _v, _limite_pneu, freio * _dados.raio_traseiro + 9.0, MASSA)
		_v += (forca - 0.3 * _v * absf(_v)) / MASSA * PASSO
		_giro_max = maxf(_giro_max, _trem.rpm())


func _rpm_da_roda(marcha: int) -> float:
	return _trem.roda * _dados.relacoes[marcha - 1] * _dados.reducao_primaria * _dados.reducao_final * 60.0 / TAU


func _conferir(nome: String, passou: bool, detalhe: String) -> void:
	print("%s %s  %s" % ["OK   " if passou else "FALHA", nome, detalhe])
	if not passou:
		_falhas += 1
