extends "res://tests/testes_manobras.gd"
## Borrachão, zerinho e manobras com o corpo nas quatro motos; regra das entregas e recorte do mapa.


func _ready() -> void:
	_regra_da_entrega()
	_mapa()
	_pontos_do_zerinho()
	add_child(PistaTeste.new())
	for id: String in Catalogo.ids():
		_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
		_moto.dados = Catalogo.dados(id)
		add_child(_moto)
		_moto.ajuda = Moto.Ajuda.DESLIGADA
		await _queima(id)
		await _poses(id)
		_moto.free()
	print("FALHAS ESTILO: %d" % _falhas)
	await _encerrar()


func _queima(id: String) -> void:
	for modo: TremDeForca.Modo in TremDeForca.NOMES_MODO:
		var nome: String = "%s, %s" % [id, TremDeForca.NOMES_MODO[modo].to_lower()]
		_preparar(0.0, modo)
		await _passos(30)
		var inicio: Vector3 = _moto.global_position
		_moto.zerinho = true
		await _passos(360)
		_conferir("%s: borrachão patina sem sair do lugar" % nome, _moto.traseira.deslize > 6.0 and _moto.global_position.distance_to(inicio) < 0.8
			and _moto.trem.marcha == 1 and _moto.pontuacao.tipo == Pontuacao.Tipo.ZERINHO, "%.1f m/s de pneu, andou %.2f m, marcha %d" % [
			_moto.traseira.deslize, _moto.global_position.distance_to(inicio), _moto.trem.marcha])
		for lado: float in [-1.0, 1.0]:
			_moto.direcao = lado
			var antes: float = _moto.pontuacao.rodou
			await _passos(480)
			var voltas: float = (_moto.pontuacao.rodou - antes) / TAU
			_conferir("%s: zerinho roda para o lado do guidão" % nome, voltas * -lado > 1.0 and not _moto.caido and _moto.inclinacao() * lado > 0.05
				and _moto.global_position.distance_to(inicio) < 4.0, "%.1f voltas, a %.1f m do começo, %.0f graus" % [voltas, _moto.global_position.distance_to(inicio), rad_to_deg(_moto.inclinacao())])
		_moto.zerinho = false
		_moto.direcao = 0.0
		await _passos(240)
		_conferir("%s: soltar para, em pé, e pontua" % nome, not _moto.caido and _moto.pontuacao.total > 100 and _moto.linear_velocity.length() < 2.5 and _moto.trem.ligado,
			"%d pontos, %.1f m/s" % [_moto.pontuacao.total, _moto.linear_velocity.length()])
	_preparar(15.0, TremDeForca.Modo.AUTOMATICO)
	_moto.zerinho = true
	await _passos(60)
	_conferir("%s: em movimento não queima" % id, not _moto.queimando and _moto.velocidade() > 10.0, "")
	_moto.zerinho = false


func _poses(id: String) -> void:
	var esqueleto: Skeleton3D = _moto.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var osso: Callable = func(nome: String) -> Vector3:
		return (esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(nome))).origin
	_preparar(12.0, TremDeForca.Modo.AUTOMATICO)
	_moto._ultima_pose = 0
	_moto.estilo = true
	await _passos(30)
	_conferir("%s: sem grau não há manobra com o corpo" % id, _moto.pose == Moto.Pose.NENHUMA, "")
	_moto.estilo = false
	_moto.manobra = 1
	await _passos(300)
	var feitas: Array[int] = []
	for i: int in 3:
		_moto.estilo = true
		await _passos(120)
		feitas.append(_moto.pose)
		var ok: bool = false
		var medida: float = 0.0
		match _moto.pose:
			Moto.Pose.SEM_MAO:
				medida = (osso.call("hand_l") as Vector3).y - (osso.call("upperarm_l") as Vector3).y
				ok = medida > 0.25
			Moto.Pose.PE_NO_CHAO:
				medida = (osso.call("foot_l") as Vector3).y
				ok = medida < 0.2 and medida > 0.0
			Moto.Pose.PERNA_CRUZADA:
				medida = _moto.to_local(osso.call("foot_r") as Vector3).x
				ok = medida < -0.1
		_conferir("%s: %s" % [id, Moto.NOMES_POSE.get(_moto.pose, "nenhuma")], ok and not _moto.caido and _moto.pontuacao.tipo == Pontuacao.Tipo.GRAU, "%.2f m" % medida)
		_moto.estilo = false
		await _passos(180)
	_conferir("%s: cada aperto é uma manobra, e voltar a tempo salva" % id, feitas == [1, 2, 3] and not _moto.caido and _moto.pose == Moto.Pose.NENHUMA, str(feitas))
	_moto.estilo = true
	await _passos(roundi(Moto.POSE_MAX / PASSO) + 30)
	_conferir("%s: demorar fora da posição derruba" % id, _moto.caido, "")
	_moto.estilo = false
	_moto.levantar()


func _pontos_do_zerinho() -> void:
	var p: Pontuacao = Pontuacao.new()
	for i: int in 240:
		p.avancar(PASSO, true, true, 0.0, 0.0, 0.0, 0.0, 1, 10.0, TAU / 2.0)
	_conferir("uma volta em 2 s vale 80", roundi(p.pontos) in [79, 80] and absf(p.voltas() - 1.0) < 0.01, "%.1f" % p.pontos)
	p.avancar(PASSO, false, true, 0.5, 0.0, 5.0, 0.0, 1, 0.0, 0.0)
	_conferir("levantar a frente fecha o zerinho", p.tipo == Pontuacao.Tipo.NENHUMA and p.total in [79, 80], str(p.total))
	p = Pontuacao.new()
	for i: int in 60:
		p.avancar(PASSO, true, true, 0.0, 0.0, 1.0, 0.0, 1, 10.0)
	for i: int in 60:
		p.avancar(PASSO, true, true, 0.0, 0.0, 8.0, 0.0, 1, 10.0)
	_conferir("arrancada forte não vira borrachão", p.total == 0 and p.tipo == Pontuacao.Tipo.NENHUMA, "")
	var totais: Array[int] = []
	for pose: int in 4:
		p = Pontuacao.new()
		for i: int in 241:
			p.avancar(PASSO, false, true, deg_to_rad(30.0), 0.0, 10.0, 0.0, 1, 0.0, 0.0, pose)
		totais.append(roundi(p.pontos))
	_conferir("manobra com o corpo multiplica os pontos", totais == [120, 180, 210, 240], str(totais))
	var e: EstadoMoto = EstadoMoto.new()
	var ida: bool = true
	for pose: int in 4:
		for seta: int in [-1, 0, 1]:
			e.pose = pose
			e.seta = seta
			e.marcha = 6
			var volta: EstadoMoto = EstadoMoto.de_bytes(e.para_bytes())
			ida = ida and volta != null and volta.pose == pose and volta.seta == seta and volta.marcha == 6
	_conferir("a manobra viaja na rede com seta e marcha", ida, "")


func _regra_da_entrega() -> void:
	var loja: Array = ["PADARIA", Vector3(0, 0, 0)]
	var e: Entrega = Entrega.new(loja, ["Casa", Vector2(300, 200)])
	_conferir("passar correndo não pega o pedido", e.avancar(1.0, Vector3.ZERO, 10.0) == Entrega.Evento.NADA and e.faltam == e.prazo, "")
	_conferir("parar na loja pega", e.avancar(1.0, Vector3(3, 0, 0), 0.5) == Entrega.Evento.PEGOU and e.alvo() == e.ate, "")
	_conferir("prazo e valor seguem a distância", absf(e.prazo - (20.0 + 500.0 / 11.0)) < 0.01 and e.valor == 18, "%.1f s, R$ %d" % [e.prazo, e.valor])
	e.pontos = 300
	var limpa: int = e.total()
	e.quedas = 1
	var caiu: int = e.total()
	e.quedas = 9
	e.pontos = 99999
	_conferir("gorjeta tem teto e queda desconta", limpa == 23 and caiu == roundi(18 * 0.75) + 5 and e.total() == roundi(18 * 0.25) + 18, "%d %d %d" % [limpa, caiu, e.total()])
	_conferir("parar no cliente entrega", e.avancar(1.0, e.ate, 0.0) == Entrega.Evento.ENTREGOU, "")
	_conferir("sem tempo, o cliente cancela", e.avancar(999.0, Vector3.ZERO, 5.0) == Entrega.Evento.ATRASOU, "")
	var certo: bool = true
	for i: int in 200:
		var s: Entrega = Entrega.sortear([["OFICINA DO ZÉ", Vector3.ONE], loja], "Vila Poente")
		certo = certo and s.loja == "PADARIA" and s.cliente != "Vila Poente"
	_conferir("sorteio só usa loja que entrega e não repete cliente", certo, "")


func _mapa() -> void:
	var t: Transform2D = Minimapa.para_o_mapa(Vector2(10, 20), Vector2.RIGHT, Minimapa.ALCANCE)
	_conferir("a frente da moto fica para cima no mapa", (t * Vector2(10, 20)).length() < 0.01 and (t * Vector2(60, 20)).distance_to(Vector2(0, -50)) < 0.01
		and (t * Vector2(10, 70)).distance_to(Vector2(50, 0)) < 0.01, str(t * Vector2(60, 20)))
	var dentro: PackedVector2Array = Minimapa.cortar(Vector2(-100, 0), Vector2(5, 0), 10.0)
	_conferir("rua é cortada na borda do mapa", dentro.size() == 2 and dentro[0].distance_to(Vector2(-10, 0)) < 0.01 and dentro[1].distance_to(Vector2(5, 0)) < 0.01
		and Minimapa.cortar(Vector2(-100, 20), Vector2(100, 20), 10.0).is_empty() and Minimapa.cortar(Vector2(20, 0), Vector2(90, 0), 10.0).is_empty(), str(dentro))
