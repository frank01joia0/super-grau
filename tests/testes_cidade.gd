extends "res://tests/testes_manobras.gd"
## A cidade é rodável e o piloto alcança manoplas e pedaleiras em todas as motos.


func _ready() -> void:
	var cidade: Cidade = Cidade.new()
	add_child(cidade)
	_testar_dobra()
	for id: String in Catalogo.ids():
		_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
		_moto.dados = Catalogo.dados(id)
		add_child(_moto)
		await _maos_e_pes(id)
		if id == "cg_150":
			await _livre(cidade)
			await _avenida()
			await _guia()
			await _estrada(cidade)
		if id == "s1000rr":
			await _rodovia(cidade)
		_moto.free()
	print("FALHAS CIDADE: %d" % _falhas)
	await _encerrar()


func _testar_dobra() -> void:
	var meio: Vector3 = Piloto.dobrar(Vector3.ZERO, Vector3(0, -0.4, 0), 0.3, 0.25, Vector3.FORWARD)
	_conferir("IK mantém o tamanho dos ossos e dobra para o lado certo",
		absf(meio.length() - 0.3) < 0.001 and absf(meio.distance_to(Vector3(0, -0.4, 0)) - 0.25) < 0.001 and meio.z < 0.0, "")
	var longe: Vector3 = Piloto.dobrar(Vector3.ZERO, Vector3(0, -9, 0), 0.3, 0.25, Vector3.FORWARD)
	_conferir("IK com alvo longe demais só estica", longe.is_finite() and absf(longe.length() - 0.3) < 0.001, "")


func _maos_e_pes(id: String) -> void:
	_moto.ajuda = Moto.Ajuda.INICIANTE
	for corpo: float in [-1.0, 0.0, 1.0]:
		_preparar(12.0, TremDeForca.Modo.AUTOMATICO, Cidade.LARGADA)
		_moto.corpo = corpo
		_moto.acelerador = 0.3
		await _passos(150)
		var esqueleto: Skeleton3D = _moto.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var pior: float = -INF
		for par: Array in [["hand_l", "PunhoE", 0.11], ["hand_r", "PunhoD", 0.11], ["foot_l", "PedaleiraE", 0.16], ["foot_r", "PedaleiraD", 0.16]]:
			var osso: Vector3 = _moto.to_local((esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(par[0]))).origin)
			pior = maxf(pior, osso.distance_to((_moto.get_node("Visual") as VisualMoto).ponto(par[1])) - float(par[2]))
		_conferir("%s: mãos e pés no lugar com o corpo em %.0f" % [id, corpo], pior < 0.0, "sobra %.3f m" % -pior)


## Nada sólido no caminho das ruas, da entrada das manobras e da estrada.
func _livre(cidade: Cidade) -> void:
	var pontos: Array[Vector3] = []
	for z: int in range(int(Cidade.FIM_AVENIDA) + 5, int(Cidade.INICIO_AVENIDA), 3):
		pontos.append_array([Vector3(3, 1, z), Vector3(-3, 1, z)])
	for z: float in Cidade.RUAS_Z:
		for x: int in range(-180, 181, 3):
			pontos.append(Vector3(x, 1, z))
	for x: int in range(-510, 511, 3):
		pontos.append(Vector3(x, 1, Cidade.RUAS_Z[-1]))
	for i: int in cidade.rodovia.size():
		var p: Vector3 = cidade.rodovia[i]
		var q: Vector3 = cidade.rodovia[(i + 1) % cidade.rodovia.size()]
		var lado: Vector3 = (q - p).normalized().cross(Vector3.UP)
		for s: float in [-13.0, -9.0, -5.0, 0.0, 5.0, 9.0, 13.0]:
			pontos.append((p + q) / 2.0 + lado * s + Vector3.UP)
	for x: float in Cidade.RUAS_X:
		for z: int in range(30, 241, 3):
			pontos.append(Vector3(x, 1, z))
	for x: int in range(3, 40, 2):
		pontos.append(Vector3(x, 1, -119))
	for d: int in range(0, int(cidade.estrada.get_baked_length()), 3):
		pontos.append(cidade.estrada.sample_baked(d) + Vector3.UP)
	# Onde se para nas entregas: a moto inteira cabe, e é rua.
	for c: Array in Entrega.CLIENTES:
		pontos.append(Vector3((c[1] as Vector2).x, 1, (c[1] as Vector2).y))
	for l: Array in cidade.lojas:
		pontos.append((l[1] as Vector3) + Vector3.UP)
	_conferir("há lojas para as entregas", cidade.lojas.size() > 15, "%d lojas" % cidade.lojas.size())
	var forma: SphereShape3D = SphereShape3D.new()
	forma.radius = 0.9
	var busca: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	busca.shape = forma
	busca.collision_mask = Cidade.CAMADA_PAREDE
	var presos: Array[Vector3] = []
	for p: Vector3 in pontos:
		busca.transform.origin = p
		if not get_world_3d().direct_space_state.intersect_shape(busca, 1).is_empty():
			presos.append(p)
	_conferir("ruas, avenida e estrada livres", presos.is_empty(), "%d pontos, presos %s" % [pontos.size(), presos.slice(0, 5)])


func _avenida() -> void:
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO, Cidade.LARGADA)
	await _passos(60)
	_conferir("largada parada em pé", _moto.global_position.distance_to(Cidade.LARGADA) < 0.3 and _moto.global_basis.y.y > 0.99, "")
	_moto.acelerador = 0.8
	for i: int in 45:
		await _passos(120)
		if _moto.global_position.z < -500.0:
			break
	_conferir("anda a avenida toda, com quebra-molas, sem cair", not _moto.caido and _moto.global_position.z < -500.0
		and absf(_moto.global_position.x - 3.0) < 3.0, "parou em %s" % _moto.global_position)


func _guia() -> void:
	# Atravessa a guia de frente, saindo da avenida para a calçada em um trecho sem parede.
	_moto.reposicionar(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(3, 0.05, 135)), 6.0)
	_moto.acelerador = 0.3
	await _passos(360)
	_conferir("sobe a guia da praça", not _moto.caido and _moto.global_position.x < -9.0 and _moto.global_position.y > Cidade.ALTURA_CALCADA - 0.06,
		"em %s" % _moto.global_position)


func _estrada(cidade: Cidade) -> void:
	var p: Vector3 = cidade.estrada.sample_baked(120.0)
	var frente: Vector3 = (cidade.estrada.sample_baked(121.0) - p).normalized()
	_moto.reposicionar(Transform3D(Basis.looking_at(frente), p + Vector3.UP * 0.05), 8.0)
	_moto.acelerador = 0.25
	await _passos(180)
	_conferir("a estrada é de terra e dá para andar", not _moto.caido and _moto.traseira.na_terra and _moto.velocidade() > 4.0,
		"%.1f m/s" % _moto.velocidade())


## A volta inteira, a uns 120 km/h, seguindo o eixo da faixa da direita.
func _rodovia(cidade: Cidade) -> void:
	var total: int = cidade.rodovia.size()
	var pontos: PackedVector3Array = []
	for i: int in total:
		pontos.append(cidade.rodovia[i] + (cidade.rodovia[(i + 1) % total] - cidade.rodovia[i]).normalized().cross(Vector3.UP) * 5.55)
	var i: int = 30
	_moto.reposicionar(Transform3D(Basis.looking_at(pontos[i + 1] - pontos[i]), pontos[i] + Vector3.UP * 0.05), 30.0)
	_moto.trem.modo = TremDeForca.Modo.AUTOMATICO
	var feitos: int = 0
	var passos: int = 0
	var fora: int = 0
	while feitos < total and passos < 120 * 220 and not _moto.caido:
		while _moto.global_position.distance_to(pontos[i % total]) < 28.0:
			i += 1
			feitos += 1
		var para: Vector3 = _moto.to_local(pontos[i % total])
		_moto.direcao = clampf(atan2(para.x, -para.z) * 4.0, -1.0, 1.0)
		_moto.acelerador = clampf((33.0 - _moto.velocidade()) * 0.2, 0.0, 0.6)
		fora += int(_moto.traseira.na_terra)
		passos += 1
		await _passos(1)
	_conferir("dá a volta na rodovia sem sair do asfalto", feitos >= total and not _moto.caido and fora == 0,
		"%d de %d, %d s, %d passos fora, em %s" % [feitos, total, passos / 120.0, fora, _moto.global_position])
	_conferir("a rodovia tem três faixas e acostamento de cada lado", Cidade.RODOVIA / 2.0 - Cidade.FAIXA * 3.0 > 2.5, "%.1f m por lado" % (Cidade.RODOVIA / 2.0))
