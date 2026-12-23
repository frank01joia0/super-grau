extends Node
## Um jogador de mentira na cena real, comandado por tests/rede.py. Anota onde ele e os outros estão.

var _opcoes: Dictionary[String, String] = {}
var _jogo: Node3D
var _moto: Moto
var _remotas: MotosRemotas
var _notas: FileAccess
var _corrigido: int = 0
var _voltas: int = 0
var _anotar: bool = false


func _ready() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		_opcoes[argumento.get_slice("=", 0)] = argumento.get_slice("=", 1)
	Partida.no_menu = false
	Controles.nome = _opcoes["nome"]
	Controles.moto = _opcoes["moto"]
	Controles.modo_cambio = TremDeForca.Modo.SEMIAUTOMATICO
	_jogo = (load("res://pista/jogo.tscn") as PackedScene).instantiate() as Node3D
	add_child(_jogo)
	_moto = _jogo.get_node("Moto") as Moto
	_remotas = _jogo.get_node("Remotas") as MotosRemotas
	_notas = FileAccess.open(_opcoes["notas"], FileAccess.WRITE)
	Rede.corrigido.connect(func(_onde: Vector3, _rumo: float) -> void: _corrigido += 1)
	Rede.mudou.connect(func() -> void:
		if Rede.situacao == Rede.Situacao.VOLTANDO:
			_voltas += 1)
	var total: int = _opcoes["total"].to_int()
	if not await _entrar():
		return
	if not await _ate(func() -> bool: return Rede.jogadores.size() == total, "todos na sala"):
		return
	if Rede.sou_dono():
		Rede.mudar_colisao(true)
		await get_tree().create_timer(0.5).timeout
		Rede.comecar()
	if not await _ate(func() -> bool: return Rede.andando and _remotas.remotas.size() == total - 1, "partida"):
		return
	print("vaga %d %s" % [Rede.vaga, _moto.global_position])
	await _dirigir()
	if "espera" in _opcoes:
		# Os outros param de ouvir, voltam, e a sala continua a mesma.
		var vaga: int = Rede.vaga
		if not await _ate(func() -> bool: return _voltas > 0, "queda da rede", 20.0) \
				or not await _ate(func() -> bool: return Rede.situacao == Rede.Situacao.NA_SALA, "volta", 30.0) \
				or not await _ate(func() -> bool: return Rede.jogadores.size() == total and _remotas.remotas.size() == total - 1, "todos de volta", 30.0):
			return
		print("mesma vaga: %s" % (vaga == Rede.vaga))
	var pontos: Dictionary[String, int] = {}
	for j: Dictionary in Rede.jogadores.values():
		pontos[j["nome"]] = j["pontos"]
	pontos.sort()
	print("RESUMO %s" % JSON.stringify({ "corrigido": _corrigido, "pontos": pontos, "meus": _moto.pontuacao.total,
		"pings": Rede.jogadores.values().map(func(j: Dictionary) -> int: return j["ping"]) }))
	_notas.close()
	# Quem voltou primeiro espera os outros o verem: cada nova tentativa leva até 3 s.
	await get_tree().create_timer(8.0 if "espera" in _opcoes else 2.0).timeout
	get_tree().quit()


func _entrar() -> bool:
	match _opcoes["papel"]:
		"anfitriao":
			Rede.hospedar(true)
		"busca":
			Rede.procurando = true
			if not await _ate(func() -> bool: return not Rede.achadas.is_empty(), "achar a sala"):
				return false
			print("achou %s" % [Rede.achadas.values()[0]["nome"]])
			Rede.conectar(Rede.achadas.keys()[0], "", false)
		"cria":
			Rede.conectar(_opcoes["endereco"], "", true)
		"codigo":
			if not await _ate(func() -> bool: return FileAccess.file_exists(_opcoes["codigo"]), "código"):
				return false
			Rede.conectar(_opcoes["endereco"], FileAccess.get_file_as_string(_opcoes["codigo"]), false)
	if not await _ate(func() -> bool: return Rede.na_sala() and not Rede.jogadores.is_empty(), "entrar"):
		return false
	if _opcoes["papel"] == "cria":
		var arquivo: FileAccess = FileAccess.open(_opcoes["codigo"] + ".novo", FileAccess.WRITE)
		arquivo.store_string(Rede.codigo)
		arquivo.close()
		DirAccess.rename_absolute(_opcoes["codigo"] + ".novo", _opcoes["codigo"])
	return true


## Sai no grau com a embreagem, baixa e segue pela avenida trocando marchas.
func _dirigir() -> void:
	Input.action_press("embreagem")
	await get_tree().create_timer(0.3).timeout
	_moto.trem.descer()
	Input.action_press("corpo_tras")
	Input.action_press("acelerador")
	await get_tree().create_timer(1.0).timeout
	_anotar = true
	Input.action_release("embreagem")
	await get_tree().create_timer(2.5).timeout
	Input.action_release("corpo_tras")
	Input.action_release("acelerador")
	await get_tree().create_timer(1.0).timeout
	Input.action_press("acelerador", 0.6)
	for i: int in 3:
		_moto.trem.subir()
		await get_tree().create_timer(1.5).timeout
	_anotar = false
	Input.action_release("acelerador")
	Input.action_press("freio_dianteiro", 0.4)
	await get_tree().create_timer(2.0).timeout


func _physics_process(_delta: float) -> void:
	if not _anotar:
		return
	var agora: float = Time.get_unix_time_from_system() * 1000.0
	_nota("eu", agora, _moto)
	for vaga: int in _remotas.remotas:
		_nota(_remotas.remotas[vaga].nome.text, agora, _remotas.remotas[vaga].moto)


func _nota(nome: String, agora: float, moto: Moto) -> void:
	var p: Vector3 = moto.global_position
	_notas.store_line("%s %.1f %.3f %.3f %.3f %.3f" % [nome, agora, p.x, p.y, p.z, moto.arfagem()])


func _ate(pronto: Callable, nome: String, prazo: float = 25.0) -> bool:
	var fim: int = Time.get_ticks_msec() + int(prazo * 1000.0)
	while not pronto.call():
		if Time.get_ticks_msec() > fim:
			print("ESGOTOU %s (%s, %d jogadores, %d voltas)" % [nome, Rede.aviso, Rede.jogadores.size(), _voltas])
			get_tree().quit(1)
			return false
		await get_tree().process_frame
	return true
