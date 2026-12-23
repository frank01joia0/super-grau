extends "res://tests/testes_manobras.gd"
## Botões de grau, RL e ré, e o raspadão, nas quatro motos.


func _ready() -> void:
	add_child(PistaTeste.new())
	for id: String in Catalogo.ids():
		_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
		_moto.dados = Catalogo.dados(id)
		add_child(_moto)
		await _botoes(id)
		_moto.free()
	print("FALHAS BOTOES: %d" % _falhas)
	await _encerrar()


## Um botão só, sem mais nenhum comando, com a ajuda desligada.
func _botoes(id: String) -> void:
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	for modo: TremDeForca.Modo in TremDeForca.NOMES_MODO:
		_preparar(0.0, modo)
		await _passos(30)
		_moto.manobra = 1
		await _passos(600)
		var graus: float = rad_to_deg(_moto.arfagem())
		_conferir("%s: botão faz grau desde parada, %s" % [id, TremDeForca.NOMES_MODO[modo].to_lower()], not _moto.caido and graus > 40.0
			and _moto.pontuacao.tempo > 3.0, "%.0f graus, %.1f s, %.0f km/h" % [graus, _moto.pontuacao.tempo, _moto.velocidade() * 3.6])
	_moto.acelerador = 1.0
	await _passos(240)
	_conferir("%s: gás todo não derruba o grau do botão" % id, not _moto.caido and _moto.arfagem() > deg_to_rad(40.0), "%.0f graus" % rad_to_deg(_moto.arfagem()))
	_moto.acelerador = 0.0
	# Raspadão: corpo para trás. Largar a tempo salva; insistir derruba.
	for insiste: bool in [false, true]:
		_moto.corpo = -1.0
		await _passos(200)
		_conferir("%s: corpo atrás encosta a rabeta" % id, _moto.raspando() and _moto.pontuacao.raspou, "%.0f graus" % rad_to_deg(_moto.arfagem()))
		if insiste:
			await _passos(360)
			_conferir("%s: raspar demais derruba" % id, _moto.caido, "")
			_moto.levantar()
		else:
			_moto.corpo = 0.0
			await _passos(180)
			_conferir("%s: soltar o corpo volta ao grau" % id, not _moto.caido and not _moto.raspando() and _moto.pontuacao.tipo == Pontuacao.Tipo.GRAU, "")
	_preparar(12.0, TremDeForca.Modo.AUTOMATICO)
	_moto.manobra = 1
	await _passos(240)
	_moto.manobra = 0
	await _passos(240)
	_conferir("%s: soltar o botão pousa e pontua" % id, not _moto.caido and _moto.dianteira.no_chao and _moto.pontuacao.total > 50, "%d pontos" % _moto.pontuacao.total)

	_preparar(16.0, TremDeForca.Modo.AUTOMATICO)
	_moto.manobra = -1
	var menor: float = 0.0
	for i: int in 600:
		await _passos(1)
		menor = minf(menor, _moto.arfagem())
	_conferir("%s: botão faz RL e para em pé" % id, menor < deg_to_rad(-18.0) and not _moto.caido and _moto.traseira.no_chao
		and _moto.velocidade() < 1.0 and _moto.pontuacao.total > 50, "%.0f graus, %d pontos" % [rad_to_deg(menor), _moto.pontuacao.total])
	_preparar(16.0, TremDeForca.Modo.AUTOMATICO)
	_moto.manobra = -1
	_moto.corpo = 1.0
	await _passos(360)
	_conferir("%s: corpo à frente no RL capota" % id, _moto.caido, "")
	_moto.levantar()

	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(30)
	var inicio: float = _moto.global_position.z
	_moto.re = true
	await _passos(360)
	var v: float = _moto.velocidade()
	_moto.re = false
	_conferir("%s: ré com os pés" % id, _moto.global_position.z - inicio > 2.0 and absf(v + Moto.VELOCIDADE_RE) < 0.3 and _moto.trem.ligado
		and not _moto.caido, "%.1f m, %.1f m/s" % [_moto.global_position.z - inicio, v])
