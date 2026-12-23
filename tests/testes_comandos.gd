extends "res://tests/testes_manobras.gd"
## O piloto aperta de verdade os comandos, e o painel de cada moto marca o que ela faz.


func _ready() -> void:
	Recordes.caminho = "user://recordes_teste.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Recordes.caminho))
	add_child(PistaTeste.new())
	for id: String in Catalogo.ids():
		_moto = (load("res://motos/moto.tscn") as PackedScene).instantiate() as Moto
		_moto.dados = Catalogo.dados(id)
		add_child(_moto)
		await _maos(id)
		await _painel(id)
		await _primeira_pessoa(id)
		_moto.free()
		_conferir("%s: hodômetro guardado" % id, Recordes.ler("odometro", id) > 0.05, "%.3f km" % Recordes.ler("odometro", id))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Recordes.caminho))
	print("FALHAS COMANDOS: %d" % _falhas)
	await _encerrar()


## Onde está um osso, no espaço da moto.
func _osso(nome: String) -> Vector3:
	var esqueleto: Skeleton3D = _moto.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return _moto.global_transform.affine_inverse() * (esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(nome))).origin


## Da ponta do dedo à linha da manete.
func _ate_a_manete(lado: String) -> float:
	var visual: VisualMoto = _moto.get_node("Visual") as VisualMoto
	var dedo: Vector3 = _osso("index_03_" + lado)
	return dedo.distance_to(Geometry3D.get_closest_point_to_segment(dedo, visual.manete(lado, -0.3), visual.manete(lado, 1.0)))


func _maos(id: String) -> void:
	var visual: VisualMoto = _moto.get_node("Visual") as VisualMoto
	_preparar(0.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(90)
	var solto: float = _ate_a_manete("r")
	var pulso: Vector3 = _osso("hand_r")
	var pe: Vector3 = _osso("ball_r")
	_conferir("%s: parado engatado, segura a embreagem" % id, visual.embreagem > 0.8, "%.2f" % visual.embreagem)
	var perto: float = _ate_a_manete("l")
	_conferir("%s: dedos na manete da embreagem" % id, perto < 0.03, "%.3f m" % perto)
	_moto.freio_dianteiro = 1.0
	_moto.freio_traseiro = 1.0
	await _passos(90)
	perto = _ate_a_manete("r")
	_conferir("%s: dedos vão à manete do freio" % id, perto < 0.03 and solto > perto + 0.01, "de %.3f para %.3f m" % [solto, perto])
	_conferir("%s: pé direito pisa no freio" % id, _osso("ball_r").y < pe.y - 0.003, "%.3f m" % (pe.y - _osso("ball_r").y))
	_moto.freio_dianteiro = 0.0
	_moto.freio_traseiro = 0.0
	_moto.acelerador = 1.0
	# Na troca de marcha o piloto alivia o acelerador: vale o quanto o punho chegou a girar.
	var girou: float = 0.0
	var embreagem: float = 1.0
	for i: int in 30:
		await _passos(10)
		girou = maxf(girou, _osso("hand_r").distance_to(pulso))
		embreagem = minf(embreagem, visual.embreagem)
	_conferir("%s: punho gira com o acelerador" % id, girou > 0.06, "%.3f m" % girou)
	_conferir("%s: solta o freio" % id, _ate_a_manete("r") > 0.03, "%.3f m" % _ate_a_manete("r"))
	_conferir("%s: solta a embreagem ao andar" % id, embreagem < 0.1, "%.2f a %.1f m/s" % [embreagem, _moto.velocidade()])


func _painel(id: String) -> void:
	var painel: PainelReal = (_moto.get_node("Visual") as VisualMoto).painel
	_preparar(16.0, TremDeForca.Modo.AUTOMATICO)
	_moto.acelerador = 0.3
	var antes: float = painel.total
	var de: Vector3 = _moto.global_position
	await _passos(480)
	var andou: float = _moto.global_position.distance_to(de) / 1000.0
	_conferir("%s: painel marca velocidade, giro e distância" % id, absf(painel._mostra_velocidade - _moto.velocidade() * 3.6) < 3.0
		and absf(painel._mostra_giro - _moto.trem.rpm()) < 400.0 and absf(painel.total - antes - andou) < 0.005,
		"%.0f km/h, %.0f rpm, %.3f de %.3f km" % [painel._mostra_velocidade, painel._mostra_giro, painel.total - antes, andou])
	var total: float = painel.total
	painel.total = PainelReal.AUTONOMIA[id] * 0.99
	var fim: float = painel.tanque()
	painel.total = PainelReal.AUTONOMIA[id] * 1.01
	_conferir("%s: tanque desce até a reserva e enche" % id, fim < PainelReal.RESERVA and painel.tanque() > 0.95, "%.2f e %.2f" % [fim, painel.tanque()])
	painel.total = total


## Painel e as duas mãos aparecem na vista do piloto.
func _primeira_pessoa(id: String) -> void:
	var antes: Controles.Vista = Controles.vista
	Controles.vista = Controles.Vista.OLHOS
	var camera: Camera3D = (load("res://camera/camera_perseguicao.gd") as GDScript).new() as Camera3D
	camera.set("moto", _moto)
	add_child(camera)
	camera.make_current()
	_preparar(12.0, TremDeForca.Modo.AUTOMATICO)
	await _passos(240)
	var tela: Vector2 = camera.get_viewport().get_visible_rect().size
	var fora: String = ""
	for ponto: String in ["Tela", "PunhoE", "PunhoD"]:
		var onde: Vector3 = _moto.to_global((_moto.get_node("Visual") as VisualMoto).ponto(ponto))
		var na_tela: Vector2 = camera.unproject_position(onde) / tela
		if camera.is_position_behind(onde) or not Rect2(0, 0, 1, 1).has_point(na_tela):
			fora += " %s %s" % [ponto, na_tela]
	_conferir("%s: painel e mãos à vista do piloto" % id, fora.is_empty(), fora)
	camera.free()
	Controles.vista = antes
