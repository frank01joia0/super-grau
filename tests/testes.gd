extends Node3D
## Testes automáticos. Rode com tests/rodar.sh.

var _moto: Moto
var _falhas: int = 0


func _ready() -> void:
	add_child(PistaTeste.new())
	_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
	add_child(_moto)
	await _parada()
	await _aceleracao_e_final()
	await _frenagem()
	await _curva(1.0)
	await _curva(-1.0)
	await _lombadas()
	await _terra_escorrega()
	_teclas()
	print("FALHAS: %d" % _falhas)
	_moto.free()
	await get_tree().process_frame
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(mini(_falhas, 1))


func _parada() -> void:
	_preparar(PistaTeste.LARGADA)
	await _passos(360)
	var desvio: float = _moto.global_position.distance_to(PistaTeste.LARGADA)
	_conferir("parada fica em pé e no lugar", desvio < 0.1 and _em_pe(), "desvio %.3f m" % desvio)
	var peso: float = _moto.dianteira.carga + _moto.traseira.carga
	_conferir("rodas sustentam o peso", absf(peso / (_moto.mass * 9.8) - 1.0) < 0.02, "%.0f N" % peso)


func _aceleracao_e_final() -> void:
	_preparar(PistaTeste.LARGADA)
	_moto.acelerador = 1.0
	var passos: int = 0
	while _moto.velocidade() < 60.0 / 3.6 and passos < 2400:
		await _passos(1)
		passos += 1
	_conferir("0 a 60 km/h entre 3,5 e 8 s", passos > 420 and passos < 960, "%.2f s" % (passos / 120.0))
	# Mede a final voltando à largada antes do muro, sem perder velocidade.
	for i: int in 30:
		await _passos(120)
		_moto.global_position.z = PistaTeste.LARGADA.z
	var final: float = _moto.velocidade() * 3.6
	_conferir("final entre 110 e 130 km/h", final > 110.0 and final < 130.0, "%.1f km/h" % final)


func _frenagem() -> void:
	_preparar(PistaTeste.LARGADA, 60.0 / 3.6)
	await _passos(60)
	var inicio: float = _moto.global_position.z
	_moto.freio_dianteiro = 1.0
	_moto.freio_traseiro = 1.0
	await _passos(60)
	_conferir("freio transfere peso para a frente", _moto.dianteira.carga > _moto.traseira.carga * 1.5,
		"%.0f / %.0f N" % [_moto.dianteira.carga, _moto.traseira.carga])
	await _passos(420)
	var distancia: float = inicio - _moto.global_position.z
	_conferir("60 a 0 em 13 a 25 m", distancia > 13.0 and distancia < 25.0, "%.1f m" % distancia)
	_conferir("para de vez e em pé", absf(_moto.velocidade()) < 0.05 and _em_pe(), "%.3f m/s" % _moto.velocidade())


func _curva(lado: float) -> void:
	_preparar(Vector3(0, 0.05, 0), 12.0)
	_moto.acelerador = 0.25
	_moto.direcao = lado
	await _passos(180)
	var angulo: float = rad_to_deg(_moto.inclinacao()) * lado
	var guinada: float = -_moto.angular_velocity.y * lado
	_conferir("curva %+d inclina para dentro" % int(lado), angulo > 34.0 and angulo < 48.0, "%.1f graus" % angulo)
	var esperada: float = 9.8 * tan(deg_to_rad(angulo)) / _moto.linear_velocity.length()
	_conferir("curva %+d vira conforme a inclinação" % int(lado), absf(guinada / esperada - 1.0) < 0.2,
		"%.2f rad/s, teoria %.2f" % [guinada, esperada])


func _lombadas() -> void:
	_preparar(Vector3(0, 0.05, -20), 40.0 / 3.6)
	_moto.acelerador = 0.3
	var compressao: float = 0.0
	for i: int in 720:
		await _passos(1)
		compressao = maxf(compressao, _moto.dianteira.compressao)
	_conferir("passa nas lombadas em pé", _moto.global_position.z < -75.0 and _em_pe(), "z %.1f" % _moto.global_position.z)
	_conferir("suspensão trabalha na lombada", compressao > 0.06, "%.3f m" % compressao)
	print("TRAJETORIA %s" % _moto.global_transform)


func _terra_escorrega() -> void:
	var distancias: Array[float] = []
	for x: float in [0.0, 150.0]:
		_preparar(Vector3(x, 0.05, 100), 60.0 / 3.6)
		_moto.freio_dianteiro = 1.0
		_moto.freio_traseiro = 1.0
		await _passos(600)
		distancias.append(100.0 - _moto.global_position.z)
	_conferir("terra freia menos que asfalto", distancias[1] > distancias[0] * 1.1,
		"%.1f m contra %.1f m" % [distancias[1], distancias[0]])


func _teclas() -> void:
	var caminho: String = "user://teste_controles.cfg"
	Controles.restaurar_padrao()
	var evento: InputEventKey = InputEventKey.new()
	evento.physical_keycode = KEY_S
	Controles.redefinir("acelerador", evento)
	_conferir("tecla repetida troca com a outra ação",
		Controles.teclas["acelerador"] == KEY_S and Controles.teclas["freio_dianteiro"] == KEY_W, "")
	Controles.salvar(caminho)
	Controles.restaurar_padrao()
	Controles.carregar(caminho)
	_conferir("teclas salvas voltam ao carregar",
		InputMap.event_is_action(evento, "acelerador") and Controles.teclas["freio_dianteiro"] == KEY_W, "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))


func _preparar(posicao: Vector3, velocidade: float = 0.0) -> void:
	_moto.acelerador = 0.0
	_moto.freio_dianteiro = 0.0
	_moto.freio_traseiro = 0.0
	_moto.direcao = 0.0
	_moto.reposicionar(Transform3D(Basis.IDENTITY, posicao), velocidade)


func _em_pe() -> bool:
	return _moto.global_basis.y.y > 0.95


func _passos(quantidade: int) -> void:
	for i: int in quantidade:
		await get_tree().physics_frame


func _conferir(nome: String, passou: bool, detalhe: String) -> void:
	print("%s %s  %s" % ["OK   " if passou else "FALHA", nome, detalhe])
	if not passou:
		_falhas += 1
