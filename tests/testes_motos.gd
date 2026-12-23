extends "res://tests/testes_manobras.gd"
## As quatro motos: números de cada uma e se a diferença entre elas é clara.

const FINAL_KMH: Dictionary[String, Array] = {
	"cg_150": [110, 130], "sahara_300": [135, 160], "xj6": [190, 220], "s1000rr": [255, 285],
}

var _medidas: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	add_child(PistaTeste.new())
	for id: String in Catalogo.ids():
		_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
		_moto.dados = Catalogo.dados(id)
		add_child(_moto)
		_medidas[id] = {}
		await _desempenho(id)
		await _modos(id)
		await _manobras(id)
		await _terra(id)
		await _peso(id)
		print("MEDIDAS %s %s" % [id, _medidas[id]])
		_moto.free()
	_comparar()
	print("FALHAS MOTOS: %d" % _falhas)
	await _encerrar()


func _desempenho(id: String) -> void:
	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(60)
	_conferir("%s: parada em pé" % id, _moto.global_basis.y.y > 0.99 and absf(_moto.velocidade()) < 0.05, "")
	_moto.acelerador = 1.0
	_moto.corpo = 1.0
	_medidas[id]["0-80"] = await _tempo_ate(80.0 / 3.6)
	for i: int in 45:
		await _passos(120)
		_moto.global_position = Vector3(0, _moto.global_position.y, 180)
	var final: float = _moto.velocidade() * 3.6
	_medidas[id]["final"] = roundi(final)
	_conferir("%s: velocidade final" % id, final > FINAL_KMH[id][0] and final < FINAL_KMH[id][1], "%.0f km/h" % final)

	_preparar(15.0, TremDeForca.Modo.AUTOMATICO, Vector3(0, 0.05, 100))
	_moto.acelerador = 0.3
	_moto.direcao = 1.0
	await _passos(200)
	var angulo: float = rad_to_deg(_moto.inclinacao())
	_medidas[id]["curva"] = roundi(angulo)
	_conferir("%s: faz curva no limite sem rodar" % id, absf(angulo - rad_to_deg(_moto.dados.inclinacao_max)) < 5.0
		and absf(-_moto.angular_velocity.y * _moto.linear_velocity.length() / (9.8 * tan(deg_to_rad(angulo))) - 1.0) < 0.15,
		"%.0f graus" % angulo)

	_preparar(80.0 / 3.6, TremDeForca.Modo.AUTOMATICO)
	await _passos(30)
	var inicio: float = _moto.global_position.z
	_moto.freio_dianteiro = 0.7
	_moto.freio_traseiro = 0.5
	_moto.corpo = -1.0
	await _passos(700)
	_medidas[id]["80-0"] = snappedf(inicio - _moto.global_position.z, 0.1)
	_conferir("%s: para em pé" % id, not _moto.caido and absf(_moto.velocidade()) < 0.05, "%.1f m" % _medidas[id]["80-0"])


func _modos(id: String) -> void:
	for modo: TremDeForca.Modo in TremDeForca.NOMES_MODO:
		_preparar(0.0, modo)
		_moto.corpo = 1.0
		_moto.trem.manete = 1.0
		await _passos(10)
		_moto.trem.descer()
		_moto.acelerador = 0.5
		await _passos(40)
		for i: int in 90:
			_moto.trem.manete = 1.0 - i / 89.0
			await _passos(1)
		await _tempo_ate(4.5)
		if modo != TremDeForca.Modo.AUTOMATICO:
			_moto.trem.subir()
		else:
			_moto.acelerador = 1.0
			for i: int in 1200:
				if _moto.trem.marcha >= 2:
					break
				await _passos(1)
		await _passos(120)
		_conferir("%s: sai e troca no %s" % [id, TremDeForca.NOMES_MODO[modo].to_lower()],
			_moto.trem.ligado and _moto.trem.marcha >= 2 and _moto.velocidade() > 5.0 and not _moto.caido,
			"marcha %d, %.0f km/h" % [_moto.trem.marcha, _moto.velocidade() * 3.6])


func _manobras(id: String) -> void:
	# Quanto cada moto empina sem ajuda, só no gás e com o corpo atrás.
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	for corpo: float in [0.0, -1.0]:
		_preparar(5.0, TremDeForca.Modo.AUTOMATICO)
		await _passos(60)
		_moto.corpo = corpo
		_moto.acelerador = 1.0
		_medidas[id]["gas" if corpo == 0.0 else "gas+corpo"] = roundi(await _angulo_max(300))
	_moto.ajuda = Moto.Ajuda.INICIANTE
	await _embalar(-1.0)
	await _passos(420)
	var iniciante: float = rad_to_deg(_moto.arfagem())
	_conferir("%s: iniciante segura o grau com gás todo" % id, not _moto.caido and iniciante > 15.0, "%.0f graus" % iniciante)
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	if _medidas[id]["gas+corpo"] > 15:
		# Nesta, soltar a embreagem em giro alto derruba. Basta o acelerador.
		# Abaixo de 15 graus, aliviar o gás ainda pode derrubar a frente.
		_preparar(5.0)
		_moto.trem.marcha = 1
		_moto.corpo = -1.0
		await _passos(40)
		_moto.acelerador = 1.0
		for i: int in 240:
			if _moto.arfagem() > deg_to_rad(15.0):
				break
			await _passos(1)
	else:
		await _embalar(-1.0)
	await _pilotar_grau(480)
	_conferir("%s: dá para equilibrar o grau sem ajuda" % id, not _moto.caido and _moto.pontuacao.tempo > 2.5,
		"%.1f s, %.0f graus" % [_moto.pontuacao.tempo, rad_to_deg(_moto.arfagem())])

	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(20.0)
	_moto.corpo = 1.0
	_moto.trem.manete = 1.0
	await _passos(60)
	_moto.freio_dianteiro = 1.0
	await _passos(110)
	var rl: float = rad_to_deg(_moto.arfagem())
	_moto.freio_dianteiro = 0.0
	_moto.corpo = 0.0
	await _passos(240)
	_conferir("%s: RL com ajuda levanta e pousa" % id, rl < -12.0 and not _moto.caido and _moto.pontuacao.total > 0,
		"%.0f graus, %d pontos" % [rl, _moto.pontuacao.total])


## O peso tem de aparecer ao deitar, ao empurrar com os pés e no tombo.
func _peso(id: String) -> void:
	var medidas: Dictionary = _medidas[id]
	_preparar(15.0, TremDeForca.Modo.AUTOMATICO, Vector3(0, 0.05, 100))
	_moto.acelerador = 0.2
	_moto.direcao = 1.0
	var passos: int = 0
	while _moto.inclinacao() < _moto.dados.inclinacao_max * 0.85 and passos < 300:
		await _passos(1)
		passos += 1
	medidas["deitar"] = snappedf(passos * PASSO, 0.01)
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(60)
	var pecas: Dictionary = (_moto.get_node("Visual") as VisualMoto)._pecas
	_conferir("%s: balança traseira no lugar" % id, absf(pecas["Balanca"].rotation.x) < 0.2, "%.2f rad" % pecas["Balanca"].rotation.x)
	_moto.re = true
	await _passos(30)
	medidas["empurrar"] = snappedf(-_moto.velocidade(), 0.01)
	await _passos(180)
	_conferir("%s: dá para empurrar para trás" % id, _moto.velocidade() < -0.8, "%.2f m/s" % _moto.velocidade())
	_moto.re = false
	var de_pe: float = _moto.mass
	_moto._cair()
	await _passos(5)
	_conferir("%s: caída, pesa só a moto" % id, is_equal_approx(_moto.mass, _moto.dados.massa_moto), "%.0f kg" % _moto.mass)
	_moto.levantar()
	await _passos(5)
	_conferir("%s: em pé, pesa a moto e o piloto" % id, is_equal_approx(_moto.mass, de_pe), "%.0f kg" % _moto.mass)


func _terra(id: String) -> void:
	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(60.0 / 3.6, TremDeForca.Modo.AUTOMATICO, Vector3(150, 0.05, 150))
	await _passos(30)
	var inicio: float = _moto.global_position.z
	_moto.freio_dianteiro = 0.7
	_moto.freio_traseiro = 0.7
	await _passos(900)
	_medidas[id]["terra 60-0"] = snappedf(inicio - _moto.global_position.z, 0.1)
	# Costelas a 50 km/h: quanto tempo as rodas ficam no chão.
	_preparar(50.0 / 3.6, TremDeForca.Modo.AUTOMATICO, Vector3(150, 0.05, 80))
	_moto.acelerador = 0.25
	var contato: int = 0
	for i: int in 540:
		await _passos(1)
		contato += int(_moto.dianteira.no_chao) + int(_moto.traseira.no_chao)
	_medidas[id]["contato"] = roundi(contato / 10.8)
	_conferir("%s: passa nas costelas de terra" % id, not _moto.caido, "%d%% do tempo no chão" % _medidas[id]["contato"])


func _comparar() -> void:
	var cg: Dictionary = _medidas["cg_150"]
	var sahara: Dictionary = _medidas["sahara_300"]
	var xj6: Dictionary = _medidas["xj6"]
	var bmw: Dictionary = _medidas["s1000rr"]
	_conferir("aceleração: CG < Sahara < XJ6 < S1000RR",
		cg["0-80"] > sahara["0-80"] * 1.2 and sahara["0-80"] > xj6["0-80"] * 1.2 and xj6["0-80"] > bmw["0-80"] * 1.05, "")
	_conferir("a leve deita antes das pesadas", cg["deitar"] < sahara["deitar"] and sahara["deitar"] < xj6["deitar"] and cg["deitar"] < bmw["deitar"] * 0.85, "")
	_conferir("a pesada demora mais para sair do lugar empurrada", cg["empurrar"] > sahara["empurrar"] and sahara["empurrar"] > bmw["empurrar"] and bmw["empurrar"] > xj6["empurrar"] * 0.99, "")
	_conferir("XJ6 é estável: no gás a frente quase não sobe", xj6["gas+corpo"] < 12, "")
	_conferir("CG não empina no gás, nem com o corpo", cg["gas+corpo"] < 5, "")
	_conferir("Sahara empina no gás com o corpo", sahara["gas+corpo"] > 15, "")
	_conferir("S1000RR empina só no gás", bmw["gas"] > 15, "")
	_conferir("Sahara é a que melhor freia na terra",
		sahara["terra 60-0"] < cg["terra 60-0"] and sahara["terra 60-0"] < xj6["terra 60-0"] and sahara["terra 60-0"] < bmw["terra 60-0"], "")
	_conferir("Sahara é a que melhor copia as costelas",
		sahara["contato"] > cg["contato"] and sahara["contato"] > xj6["contato"] and sahara["contato"] > bmw["contato"], "")


func _tempo_ate(v: float) -> float:
	var passos: int = 0
	while _moto.velocidade() < v and passos < 3600 and not _moto.caido:
		await _passos(1)
		passos += 1
	return snappedf(passos * PASSO, 0.01)
