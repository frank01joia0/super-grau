extends Node3D
## Grau, RL, quedas, ajudas e pontuação.

const PASSO: float = 1.0 / 120.0

var _moto: Moto
var _quedas: int = 0
var _falhas: int = 0


func _ready() -> void:
	_pontuacao()
	add_child(PistaTeste.new())
	_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
	add_child(_moto)
	_moto.caiu.connect(func() -> void: _quedas += 1)
	await _grau_precisa_de_tecnica()
	await _grau_iniciante()
	await _grau_nos_dois_modos()
	await _grau_controlado()
	await _curva_e_troca_no_grau()
	await _freio_traseiro_baixa()
	await _rl()
	await _batida_e_volta()
	print("FALHAS MANOBRAS: %d" % _falhas)
	await _encerrar()


## Solta a moto antes de sair: o áudio precisa de um instante para largar os sons.
func _encerrar() -> void:
	if is_instance_valid(_moto):
		_moto.free()
	await get_tree().process_frame
	OS.delay_msec(300)
	await get_tree().process_frame
	get_tree().quit(mini(_falhas, 1))


func _pontuacao() -> void:
	var base: int = _pontos_de_grau(2.0, 30.0)
	_conferir("grau de 2 s a 30° e 10 m/s vale 120", absi(base - 120) <= 1, str(base))
	_conferir("mais ângulo vale mais", _pontos_de_grau(2.0, 50.0) > base, "")
	_conferir("mais tempo vale mais", _pontos_de_grau(4.0, 30.0) > base * 1.9, "")
	_conferir("curva no grau vale 50% a mais", absi(_pontos_de_grau(2.0, 30.0, 12.0) - 180) <= 1, "")
	_conferir("troca de marcha no grau vale 50", absi(_pontos_de_grau(2.0, 30.0, 0.0, 2) - 170) <= 1, "")
	_conferir("raspadão vale o triplo", absi(_pontos_de_grau(2.0, 76.0) - roundi(2.0 * (20.0 + 76.0 + 10.0) * 3.0)) <= 2, "")
	_conferir("toque curto não pontua", _pontos_de_grau(0.2, 30.0) == 0, "")

	var limpo: int = _pontos_de_rl(0.5)
	var bruto: int = _pontos_de_rl(3.0)
	_conferir("pouso limpo no RL vale 50% a mais", absf(float(limpo) / bruto - 1.5) < 0.02, "%d e %d" % [limpo, bruto])

	var p: Pontuacao = Pontuacao.new()
	for i: int in 240:
		p.avancar(PASSO, false, true, 0.6, 0.0, 10.0, 0.0, 1)
	p.cair()
	_conferir("queda perde os pontos", p.total == 0 and p.tipo == Pontuacao.Tipo.NENHUMA, "")
	# A roda quica por 50 ms no meio do grau.
	for i: int in 240:
		p.avancar(PASSO, i in range(100, 106), true, 0.6, 0.0, 10.0, 0.0, 1)
	_conferir("quique rápido não encerra o grau", p.tipo == Pontuacao.Tipo.GRAU and p.total == 0, "")
	for i: int in 240:
		p.avancar(PASSO, false, false, 0.6, 0.0, 10.0, 0.0, 1)
	_conferir("salto não conta tempo de grau", p.tempo < 2.0, "%.2f s" % p.tempo)


func _pontos_de_grau(tempo: float, graus: float, inclinacao: float = 0.0, marcha_final: int = 1) -> int:
	var p: Pontuacao = Pontuacao.new()
	var passos: int = roundi(tempo / PASSO)
	p.avancar(PASSO, false, true, deg_to_rad(graus), 0.0, 10.0, 0.0, 1)
	for i: int in passos:
		p.avancar(PASSO, false, true, deg_to_rad(graus), 0.0, 10.0, deg_to_rad(inclinacao),
			1 if i < passos / 2.0 else marcha_final)
	for i: int in 30:
		p.avancar(PASSO, true, true, 0.0, 0.0, 10.0, 0.0, marcha_final)
	return p.total


func _pontos_de_rl(giro_no_pouso: float) -> int:
	var p: Pontuacao = Pontuacao.new()
	for i: int in 120:
		p.avancar(PASSO, true, false, deg_to_rad(-25.0), 0.0, 8.0, 0.0, 1)
	for i: int in 30:
		p.avancar(PASSO, true, true, 0.0, giro_no_pouso, 5.0, 0.0, 1)
	return p.total


func _grau_precisa_de_tecnica() -> void:
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	_moto.acelerador = 1.0
	var so_gas: float = await _angulo_max(360)
	_conferir("CG não empina só no acelerador", so_gas < 5.0, "%.1f graus" % so_gas)
	await _embalar(0.0, TremDeForca.Modo.SEMIAUTOMATICO, 111)
	var embreagem: float = await _angulo_max(240)
	_conferir("embreagem em giro médio levanta e volta", embreagem > 12.0 and not _moto.caido, "%.1f graus" % embreagem)
	await _embalar(-1.0)
	# A barra da rabeta segura a moto por até RASPAR_MAX antes da queda.
	var corpo: float = await _angulo_max(360 + roundi(Moto.RASPAR_MAX / PASSO))
	_conferir("sem ajuda, gás demais cai para trás", _moto.caido and corpo > 60.0, "%.1f graus" % corpo)
	await _passos(180)
	_moto.levantar()
	_conferir("depois de capotar, volta com o mesmo rumo", (-_moto.global_basis.z).dot(Vector3.FORWARD) > 0.95, "")
	_conferir("queda perde o grau", _moto.pontuacao.total == 0, "")


func _grau_iniciante() -> void:
	_moto.ajuda = Moto.Ajuda.INICIANTE
	await _embalar(-1.0)
	await _passos(600)
	_conferir("iniciante segura o grau com gás todo", not _moto.caido and rad_to_deg(_moto.arfagem()) > 25.0,
		"%.1f graus" % rad_to_deg(_moto.arfagem()))
	_moto.acelerador = 0.0
	_moto.corpo = 0.0
	await _passos(360)
	_conferir("tirar o gás baixa a frente e pontua", _moto.dianteira.no_chao and _moto.pontuacao.total > 200,
		"%d pontos" % _moto.pontuacao.total)


func _grau_nos_dois_modos() -> void:
	for modo: TremDeForca.Modo in TremDeForca.NOMES_MODO:
		await _embalar(-1.0, modo)
		await _passos(240)
		var alto: bool = rad_to_deg(_moto.arfagem()) > 25.0
		_conferir("grau no modo %s" % TremDeForca.NOMES_MODO[modo].to_lower(),
			alto and not _moto.caido and _moto.pontuacao.tipo == Pontuacao.Tipo.GRAU and _moto.trem.marcha == 1,
			"%.1f graus" % rad_to_deg(_moto.arfagem()))


## Um "piloto" simples que só usa gás, freio traseiro e corpo.
func _grau_controlado() -> void:
	for ajuda: Moto.Ajuda in [Moto.Ajuda.NORMAL, Moto.Ajuda.DESLIGADA]:
		_moto.ajuda = ajuda
		await _embalar(-1.0)
		await _pilotar_grau(480)
		_conferir("grau de 4 s no equilíbrio, ajuda %s" % Moto.NOMES_AJUDA[ajuda].to_lower(),
			not _moto.caido and _moto.pontuacao.tempo > 3.5,
			"%.1f s, %.1f graus" % [_moto.pontuacao.tempo, rad_to_deg(_moto.arfagem())])


func _curva_e_troca_no_grau() -> void:
	_moto.ajuda = Moto.Ajuda.NORMAL
	await _embalar(-1.0)
	await _pilotar_grau(180)
	_moto.direcao = 0.7
	var rumo: Vector3 = -_moto.global_basis.z
	await _pilotar_grau(180)
	var virou: float = rad_to_deg(rumo.slide(Vector3.UP).signed_angle_to((-_moto.global_basis.z).slide(Vector3.UP), Vector3.DOWN))
	_conferir("faz curva no grau", not _moto.caido and virou > 15.0 and _moto.pontuacao.tipo == Pontuacao.Tipo.GRAU, "%.0f graus" % virou)
	_moto.direcao = 0.0
	await _pilotar_grau(60)
	_moto.trem.manete = 1.0
	await _pilotar_grau(3)
	_moto.trem.subir()
	_moto.trem.manete = 0.0
	await _pilotar_grau(60)
	_conferir("troca para 2ª no grau", not _moto.caido and _moto.pontuacao.trocas == 1, "%.0f graus" % rad_to_deg(_moto.arfagem()))


func _freio_traseiro_baixa() -> void:
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	var quedas: Array[float] = []
	for freio: float in [0.0, 1.0]:
		await _embalar(-1.0)
		await _pilotar_grau(180)
		_moto.acelerador = 0.0
		_moto.freio_traseiro = freio
		_moto.trem.manete = 1.0
		var passos: int = 0
		while not _moto.dianteira.no_chao and passos < 600 and not _moto.caido:
			await _passos(1)
			passos += 1
		quedas.append(passos * PASSO)
	_conferir("freio traseiro baixa a frente mais rápido", quedas[1] < quedas[0], "%.2f s contra %.2f s" % [quedas[1], quedas[0]])


func _rl() -> void:
	for caso: Array in [
			[Moto.Ajuda.DESLIGADA, 0.0, false, "sem o corpo à frente a traseira não sobe"],
			[Moto.Ajuda.DESLIGADA, 1.0, true, "sem ajuda, freio demais capota"]]:
		_moto.ajuda = caso[0]
		_preparar(16.0)
		_moto.corpo = caso[1]
		await _passos(60)
		_moto.freio_dianteiro = 1.0
		var menor: float = 0.0
		for i: int in 300:
			await _passos(1)
			menor = minf(menor, rad_to_deg(_moto.arfagem()))
		_conferir("RL: " + (caso[3] as String), _moto.caido == caso[2] and (caso[2] or menor > -8.0), "%.1f graus" % menor)

	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(18.0)
	_moto.corpo = 1.0
	await _passos(60)
	_moto.freio_dianteiro = 1.0
	await _passos(150)
	var angulo: float = rad_to_deg(_moto.arfagem())
	_moto.freio_dianteiro = 0.0
	_moto.corpo = 0.0
	await _passos(300)
	_conferir("iniciante faz RL, pousa e pontua", angulo < -15.0 and not _moto.caido and _moto.pontuacao.total > 0 and _moto.traseira.no_chao,
		"%.1f graus, %d pontos" % [angulo, _moto.pontuacao.total])

	# Modula só a pressão do freio, sem ajuda.
	_moto.ajuda = Moto.Ajuda.DESLIGADA
	_preparar(20.0)
	_moto.corpo = 1.0
	await _passos(60)
	for i: int in 220:
		var erro: float = deg_to_rad(25.0) + _moto.arfagem()
		var giro: float = _moto.angular_velocity.dot(_moto.global_basis.x)
		_moto.freio_dianteiro = clampf(0.72 + erro * 1.2 + giro * 0.5, 0.0, 1.0)
		await _passos(1)
	_conferir("RL controlado só no freio, sem ajuda", not _moto.caido and _moto.pontuacao.tempo > 0.7,
		"%.2f s, %.1f graus" % [_moto.pontuacao.tempo, rad_to_deg(_moto.arfagem())])


func _batida_e_volta() -> void:
	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(14.0, TremDeForca.Modo.AUTOMATICO, Vector3(-30, 0.05, -185))
	_quedas = 0
	await _passos(480)
	_conferir("bater no muro derruba, uma vez só", _moto.caido and _quedas == 1, "")
	var menor: float = 100.0
	var pecas: int = 0
	for corpo: Node in _corpos_do_ragdoll():
		menor = minf(menor, (corpo as Node3D).global_position.y)
		pecas += 1
	_conferir("ragdoll cai e fica sobre o chão", pecas == Piloto.PECAS.size() and menor > -0.05 and menor < 0.6, "%d peças, menor y %.2f" % [pecas, menor])
	_moto.levantar()
	await _passos(240)
	_conferir("voltar deixa a moto em pé e o motor ligado",
		not _moto.caido and _moto.global_basis.y.y > 0.99 and _moto.trem.ligado and _corpos_do_ragdoll().is_empty(), "")
	_moto.acelerador = 1.0
	_moto.direcao = 1.0
	await _passos(240)
	_conferir("depois de voltar, anda", _moto.linear_velocity.length() > 2.0 or _moto.caido, "%.1f m/s" % _moto.linear_velocity.length())


func _corpos_do_ragdoll() -> Array[Node]:
	return find_children("*", "RigidBody3D", true, false).filter(
		func(no: Node) -> bool: return (no as RigidBody3D).collision_layer == Piloto.CAMADA_RAGDOLL)


func _preparar(v: float, modo: TremDeForca.Modo = TremDeForca.Modo.SEMIAUTOMATICO, onde: Vector3 = Vector3(0, 0.05, 180)) -> void:
	_moto.reposicionar(Transform3D(Basis.IDENTITY, onde), v)
	_moto.pontuacao.total = 0
	_moto.trem.modo = modo
	_moto.trem.manete = 0.0
	_moto.acelerador = 0.0
	_moto.freio_dianteiro = 0.0
	_moto.freio_traseiro = 0.0
	_moto.direcao = 0.0
	_moto.corpo = 0.0
	_moto.manobra = 0
	_moto.re = false


## Giro alto com a embreagem apertada, solta de uma vez.
func _embalar(corpo: float, modo: TremDeForca.Modo = TremDeForca.Modo.SEMIAUTOMATICO, espera: int = 100) -> void:
	_preparar(0.0, modo)
	_moto.trem.manete = 1.0
	await _passos(10)
	_moto.trem.descer()
	_moto.corpo = corpo
	_moto.acelerador = 1.0
	await _passos(espera)
	_moto.trem.manete = 0.0


func _pilotar_grau(passos: int) -> void:
	# Moto forte pede mão leve: o comando cai conforme a aceleração em 1ª.
	var d: DadosMoto = _moto.dados
	var aceleracao: float = d.curva_torque.max_value * d.relacoes[0] * d.reducao_primaria * d.reducao_final \
		* TremDeForca.RENDIMENTO / d.raio_traseiro / _moto.mass
	var mao: float = minf(1.0, 8.0 / aceleracao)
	for i: int in passos:
		var alvo: float = _moto.ponto_de_equilibrio(true) - deg_to_rad(2.0)
		var giro: float = _moto.angular_velocity.dot(_moto.global_basis.x)
		var comando: float = (alvo - _moto.arfagem()) * 12.0 - giro * 4.0
		_moto.acelerador = clampf((0.15 + comando) * mao, 0.0, mao)
		_moto.freio_traseiro = clampf(-comando - 0.1, 0.0, 1.0)
		await _passos(1)


func _angulo_max(passos: int) -> float:
	var maior: float = 0.0
	for i: int in passos:
		await _passos(1)
		maior = maxf(maior, rad_to_deg(_moto.arfagem()))
	return maior


func _passos(quantidade: int) -> void:
	for i: int in quantidade:
		await get_tree().physics_frame


func _conferir(nome: String, passou: bool, detalhe: String) -> void:
	print("%s %s  %s" % ["OK   " if passou else "FALHA", nome, detalhe])
	if not passou:
		_falhas += 1
