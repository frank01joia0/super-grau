extends "res://tests/testes_manobras.gd"
## Peças da oficina: guardar, mandar pela rede, mudar a física e medir no rolo.

const BRAVA: Dictionary = { "motor": 4, "turbo": 2, "cilindrada": 2, "comando": 2, "escape": 3, "filtro": 2, "alta": 5, "corte": 3, "relacao": 4 }


func _ready() -> void:
	add_child(PistaTeste.new())
	_numero()
	_fichas()
	_rolo()
	for caso: Array in [["cg_150", BRAVA], ["s1000rr", { "motor": 1, "suspensao": 2 }], ["sahara_300", { "motor": 3, "suspensao": 3, "pneu": 2 }], ["xj6", { "turbo": 1, "peso": 2, "cambio": 2 }]]:
		await _andar(caso[0], caso[1])
	await _trocar_parada()
	await _na_sala()
	print("FALHAS OFICINA: %d" % _falhas)
	await _encerrar()


func _numero() -> void:
	var erros: int = 0
	var maior: int = 0
	for i: int in 400:
		var pecas: Dictionary = {}
		for p: Dictionary in Oficina.PECAS:
			pecas[p["id"]] = randi() % (p["opcoes"] as Array).size()
		pecas = Oficina.limpar("xj6", pecas)
		var numero: int = Oficina.fechar(pecas)
		maior = maxi(maior, numero)
		erros += int(Oficina.abrir("xj6", numero) != pecas)
	_conferir("peças vão e voltam em um número", erros == 0 and maior > 0 and maior < 1 << 53 and Oficina.fechar({}) == 0, "%d erros" % erros)
	var suja: Dictionary = Oficina.limpar("cg_150", { "turbo": 99, "escape": "x", "motor": 1, "nada": 2, "freio": 1, "alta": 3 })
	_conferir("peça inventada é descartada", suja == { "freio": 1 }, str(suja))
	_conferir("número de fora não quebra", Oficina.abrir("cg_150", -5).is_empty() and Oficina.abrir("cg_150", 9223372036854775807).size() > 0, "")


func _fichas() -> void:
	for id: String in Catalogo.ids():
		var original: DadosMoto = Catalogo.dados(id)
		_conferir("%s: sem peças é a ficha original" % id, Oficina.montar(id, {}) == original, "")
		var cv: float = original.potencia_cv()
		var caladas: Array[String] = []
		for p: Dictionary in Oficina.PECAS:
			if p["aba"] == Oficina.Aba.VISUAL or p["id"] in ["pipoco", "motor"]:
				continue
			for i: int in (p["opcoes"] as Array).size():
				var d: DadosMoto = Oficina.montar(id, { p["id"]: i })
				if i != p["padrao"] and d == original:
					caladas.append("%s %d" % [p["id"], i])
		_conferir("%s: toda peça muda a ficha" % id, caladas.is_empty(), str(caladas))
		var turbo: float = Oficina.montar(id, { "turbo": 1 }).potencia_cv()
		var cano: DadosMoto = Oficina.montar(id, { "escape": 3 })
		_conferir("%s: turbo empurra; só o cano ganha em cima e perde embaixo" % id, turbo > cv * 1.25 and cano.potencia_cv() > cv
			and cano.curva_torque.sample(original.corte_giro * 0.2) < original.curva_torque.sample(original.corte_giro * 0.2)
			and cano.massa_moto < original.massa_moto, "%.0f, %.0f e %.0f cv" % [cv, turbo, cano.potencia_cv()])
		var um: float = Oficina.montar(id, { "alta": 4 }).potencia_cv()
		var tres: float = Oficina.montar(id, { "alta": 6 }).potencia_cv()
		var com_filtro: float = Oficina.montar(id, { "filtro": 1, "alta": 5 }).potencia_cv()
		_conferir("%s: remap tem ponto certo, que muda com o filtro" % id, um > cv and tres < um and com_filtro > um, "%.1f, %.1f, %.1f, %.1f cv" % [cv, um, tres, com_filtro])
		_conferir("%s: original intacta" % id, is_equal_approx(Catalogo.dados(id).potencia_cv(), cv) and original.origem == "", "")
	var troca: DadosMoto = Oficina.montar("cg_150", { "motor": 4 })
	_conferir("CG com motor da S1000RR", absf(troca.potencia_cv() - Catalogo.dados("s1000rr").potencia_cv()) < 3.0
		and troca.id() == "cg_150" and troca.id_motor() == "s1000rr" and troca.relacoes.size() == 6, "%.0f cv" % troca.potencia_cv())
	_conferir("um motor para cada moto", (Oficina.peca("motor")["opcoes"] as Array).size() == Catalogo.ids().size() + 1 and Oficina.nome_opcao("motor", 4) == Catalogo.nome("s1000rr"), Oficina.nome_opcao("motor", 4))
	_conferir("servidor aceita a moto preparada", Salas.velocidade_max("cg_150", 2 + 16 * Oficina.fechar(BRAVA)) > Oficina.final_kmh(Oficina.montar("cg_150", BRAVA)) / 3.6
		and Salas.velocidade_max("cg_150", 2) == Salas.velocidade_max("cg_150"), "%.0f km/h" % (Salas.velocidade_max("cg_150", 2 + 16 * Oficina.fechar(BRAVA)) * 3.6))


func _rolo() -> void:
	for caso: Array in [["cg_150", {}], ["sahara_300", {}], ["xj6", {}], ["s1000rr", {}], ["cg_150", BRAVA]]:
		var dados: DadosMoto = Oficina.montar(caso[0], caso[1])
		var trem: TremDeForca = TremDeForca.new(dados)
		var rolo: Rolo = Rolo.new()
		rolo.puxar(trem, dados)
		var passos: int = 0
		while rolo.avancar(1.0 / 120.0) and passos < 120 * 30:
			passos += 1
		var medido: float = Rolo.pico(rolo.curva).y
		var esperado: float = dados.potencia_cv() * TremDeForca.RENDIMENTO
		_conferir("%s: rolo mede a potência na roda" % caso[0], absf(medido / esperado - 1.0) < 0.06 and rolo.curva.size() > 30 and passos < 120 * 15,
			"%.1f de %.1f cv em %.1f s" % [medido, esperado, passos / 120.0])
		var pior: float = 0.0
		for p: Vector2 in rolo.curva:
			pior = maxf(pior, absf(Rolo.torque(p) * 9.80665 / (dados.curva_torque.sample(p.x) * TremDeForca.RENDIMENTO) - 1.0))
		_conferir("%s: a curva inteira bate com o motor" % caso[0], pior < 0.06, "%.1f%%, de %d a %d rpm" % [pior * 100.0, rolo.curva[0].x, rolo.curva[-1].x])


## Com as peças a moto anda, acelera e para sem cair na ajuda de iniciante.
func _andar(id: String, pecas: Dictionary) -> void:
	_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
	_moto.pecas = Oficina.limpar(id, pecas)
	_moto.dados = Oficina.montar(id, _moto.pecas)
	add_child(_moto)
	_moto.ajuda = Moto.Ajuda.INICIANTE
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(90)
	var parada: bool = _moto.global_basis.y.y > 0.99 and _moto.dianteira.no_chao and _moto.traseira.no_chao
	_moto.acelerador = 1.0
	_moto.corpo = 1.0
	for i: int in 12:
		await _passos(60)
		_moto.global_position.z = 180.0
	var v: float = _moto.velocidade() * 3.6
	_moto.acelerador = 0.0
	_moto.freio_dianteiro = 0.6
	_moto.freio_traseiro = 0.4
	for i: int in 22:
		await _passos(60)
		_moto.global_position.z = 180.0
	_conferir("%s preparada: arranca e para em pé" % id, parada and not _moto.caido and v > 45.0 and absf(_moto.velocidade()) < 1.0, "%.0f km/h em 6 s, %.1f km/h no fim, caiu %s, firme %s" % [v, _moto.velocidade() * 3.6, _moto.caido, parada])
	_moto.free()


## Na oficina a troca é na mesma moto, sem recarregar nada.
func _trocar_parada() -> void:
	_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
	_moto.dados = Catalogo.dados("cg_150")
	add_child(_moto)
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	var visual: VisualMoto = _moto.get_node("Visual") as VisualMoto
	var original: bool = visual._pecas["Ponteira"].visible and not visual._pecas["Cano"].visible and not visual._pecas["Turbo"].visible
	_moto.equipar({ "escape": 3, "turbo": 1, "retrovisor": 1, "neon": 2, "roda": 2 })
	var trocou: bool = visual._pecas["Cano"].visible and not visual._pecas["Ponteira"].visible and visual._pecas["Turbo"].visible and not visual._pecas["Retrovisor"].visible
	_moto.equipar({ "motor": 3 })
	await _passos(60)
	var motor: bool = not visual._pecas["Motor"].visible and is_instance_valid(visual._outro_motor)
	_moto.equipar({})
	await _passos(60)
	_conferir("troca peças com a moto montada", original and trocou and motor and visual._pecas["Motor"].visible and not is_instance_valid(visual._outro_motor)
		and _moto.dados == Catalogo.dados("cg_150") and _moto.global_basis.y.y > 0.99, "%s %s %s" % [original, trocou, motor])
	_moto.free()


## A moto preparada passa pelo servidor e aparece igual no jogo do outro.
func _na_sala() -> void:
	var salas: Salas = Salas.new()
	var listas: Array[Array] = []
	salas.enviar = func(_peer: int, o_que: StringName, dados: Array, _confiavel: bool = true) -> void:
		if o_que == &"cli_sala":
			listas.append(dados)
	salas.chegou(1)
	salas.entrar(1, Salas.VERSAO, true, "", "A", "cg_150", 3 + 16 * Oficina.fechar(BRAVA), "")
	var lista: Array = []
	for dado: Variant in listas[-1]:
		if dado is Array:
			lista = dado
	var remotas: MotosRemotas = MotosRemotas.new()
	add_child(remotas)
	Rede.andando = true
	Rede.vaga = 5
	Rede.jogadores = { 0: lista[0] }
	Rede.mudou.emit()
	var moto: Moto = remotas.remotas[0].moto
	_conferir("o outro vê as peças e a cor", moto.pecas == BRAVA and moto.cor == 3 and moto.dados.id_motor() == "s1000rr", str(moto.pecas))
	lista[0]["cor"] = 3
	Rede.mudou.emit()
	_conferir("e vê quando elas saem", remotas.remotas[0].moto.pecas.is_empty() and remotas.remotas[0].moto.dados.id_motor() == "cg_150", "")
	Rede.andando = false
	Rede.jogadores = {}
	remotas.free()
