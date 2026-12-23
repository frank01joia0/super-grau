class_name Piloto
extends Node3D
## Humano sobre a moto: tronco segue o corpo, braços e pernas por IK. Na queda, vira ragdoll.
## `giro` de um osso é sempre a rotação em relação ao repouso, no espaço deste nó.

const MODELO: PackedScene = preload("res://modelos/piloto.glb")
const COLUNA: Array[String] = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01"]
## Quanto da inclinação do tronco cada osso da coluna recebe.
const CURVA_COLUNA: Array[float] = [0.45, 0.75, 1.05, 1.25, 0.8]
const DEDOS: Array[String] = ["index", "middle", "ring", "pinky"]
## Estes dois saem da manopla e puxam a manete.
const DEDOS_MANETE: Array[String] = ["index", "middle"]
## Quanto o polegar anda para apertar um botão do punho (rad), e por quanto tempo (s).
const POLEGAR: float = 0.5
const TOQUE_POLEGAR: float = 0.35
## Do osso, até o osso, raio, massa, peça onde se prende e abertura da junta em graus.
const PECAS: Array[Array] = [
	["pelvis", "neck_01", 0.14, 35.0, -1, 0.0],
	["head", "", 0.13, 5.0, 0, 35.0],
	["thigh_l", "calf_l", 0.075, 9.0, 0, 70.0], ["calf_l", "foot_l", 0.055, 5.0, 2, 65.0],
	["thigh_r", "calf_r", 0.075, 9.0, 0, 70.0], ["calf_r", "foot_r", 0.055, 5.0, 4, 65.0],
	["upperarm_l", "lowerarm_l", 0.05, 2.5, 0, 80.0], ["lowerarm_l", "hand_l", 0.042, 2.0, 6, 65.0],
	["upperarm_r", "lowerarm_r", 0.05, 2.5, 0, 80.0], ["lowerarm_r", "hand_r", 0.042, 2.0, 8, 65.0],
]
const CAMADA_RAGDOLL: int = 4
const MASCARA_RAGDOLL: int = 3
const PARADO: float = 0.8
## Quanto a moto anda enquanto um pé fica no chão (m).
const PASSO_RE: float = 0.32

## Para a câmera nos olhos não ver o capacete por dentro.
var sem_cabeca: bool = false

var _esqueleto: Skeleton3D
var _modelo: Node3D
var _para_osso: Transform3D
var _ossos: Dictionary[String, int] = {}
## Repouso de cada osso no espaço deste nó.
var _repouso: Dictionary[String, Transform3D] = {}
var _giro: Dictionary[String, Basis] = {}
var _lugar: Dictionary[String, Vector3] = {}
var _pe_no_chao: float = 1.0
## Andando para trás: 0 parado, 1 com os dois pés; e onde está a passada, em ciclos.
var _recuo: float = 0.0
var _passada: float = 0.0
var _curva: float = 0.0
## Quanto de cada Moto.Pose o corpo já mostra.
var _poses: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _cima: Vector3 = Vector3.UP
## Dedos fechados na manopla, por osso; quanto os da manete já chegaram nela; e o toque do polegar.
var _fechada: Dictionary[String, Quaternion] = {}
var _na_manete: Dictionary[String, float] = { "l": 0.0, "r": 0.0 }
var _polegar: Dictionary[String, float] = { "l": 0.0, "r": 0.0 }
var _seta: int = 0
var _ragdoll: Node3D
var _corpos: Array[RigidBody3D] = []
var _encaixes: Array[Transform3D] = []

@onready var _moto: Moto = get_parent() as Moto
@onready var _visual: VisualMoto = $"../Visual"


func _ready() -> void:
	_modelo = MODELO.instantiate() as Node3D
	# O modelo olha para +Z.
	_modelo.rotation.y = PI
	add_child(_modelo)
	_esqueleto = _modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var no: Node3D = _esqueleto
	var t: Transform3D = Transform3D.IDENTITY
	while no != self:
		t = no.transform * t
		no = no.get_parent() as Node3D
	_para_osso = t.affine_inverse()
	for i: int in _esqueleto.get_bone_count():
		var nome: String = _esqueleto.get_bone_name(i)
		_ossos[nome] = i
		_repouso[nome] = t * _esqueleto.get_bone_global_rest(i)
	_criar_niveis()
	for lado: String in ["l", "r"]:
		_fechar_mao(lado)
	_moto.caiu.connect(_virar_ragdoll)


func _criar_niveis() -> void:
	var materiais: Dictionary[String, StandardMaterial3D] = {}
	var primeira: MeshInstance3D
	for no: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		primeira = no as MeshInstance3D
		Qualidade.alcance(primeira, 0.0, VisualMoto.MEDIA)
	for caso: Array in [["piloto_media", VisualMoto.MEDIA, VisualMoto.LONGE], ["piloto_longe", VisualMoto.LONGE, 0.0]]:
		var nivel: MeshInstance3D = VisualMoto._nivel(caso[0], materiais, caso[1], caso[2])
		nivel.skin = primeira.skin
		primeira.get_parent().add_child(nivel)
		nivel.transform = primeira.transform
		nivel.skeleton = nivel.get_path_to(_esqueleto)


func _physics_process(delta: float) -> void:
	if _moto.caido:
		_seguir_ragdoll()
		return
	if _ragdoll:
		_ragdoll.queue_free()
		_ragdoll = null
		_corpos.clear()
		_modelo.top_level = false
		_modelo.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		_modelo.reset_physics_interpolation()
	var v: float = _moto.velocidade()
	var no_chao: bool = _moto.dianteira.no_chao and _moto.traseira.no_chao
	# Vale também para a moto dos outros, da qual só chega a velocidade.
	var recuando: bool = no_chao and v < -0.25 and v > -2.0
	_pe_no_chao = move_toward(_pe_no_chao, 1.0 if recuando or (no_chao and absf(v) < PARADO) else 0.0, delta * 3.0)
	_recuo = move_toward(_recuo, 1.0 if recuando else 0.0, delta * 4.0)
	_passada = fposmod(_passada - v * delta / (PASSO_RE * 2.0), 1.0) if recuando else _passada
	# Para que lado fica "em cima", visto da moto: o tronco cai para dentro da curva e a cabeça fica em pé.
	var cima: Vector3 = _moto.global_basis.inverse() * Vector3.UP
	_cima = cima
	for i: int in range(1, _poses.size()):
		_poses[i] = move_toward(_poses[i], 1.0 if _moto.pose == i else 0.0, delta * 4.0)
	_curva = lerpf(_curva, clampf(cima.x, -0.7, 0.7), 1.0 - exp(-8.0 * delta))
	_tronco(0.0)
	var falta: float = maxf(_falta_braco("l"), _falta_braco("r"))
	if falta > 0.0:
		_tronco(falta * 2.2)
	for lado: String in ["l", "r"]:
		_braco(lado)
		_dedos(lado, delta)
		_perna(lado)


## `extra`: inclinação a mais para as mãos alcançarem o guidão.
func _tronco(extra: float) -> void:
	var dados: DadosMoto = _moto.dados
	var corpo: float = _moto.corpo_suave
	var quadril: Vector3 = Vector3(-_curva * 0.07, dados.altura_banco + 0.085, 0.24 - corpo * 0.12)
	var inclina: float = 0.33 + corpo * 0.4 + dados.postura + extra
	for i: int in COLUNA.size():
		var giro: Basis = Basis(Vector3.BACK, _curva * 0.3 * minf(i / 3.0, 1.0)) * Basis(Vector3.RIGHT, -inclina * CURVA_COLUNA[i])
		_por(COLUNA[i], "" if i == 0 else COLUNA[i - 1], giro, quadril)
	# A cabeça olha para a frente e para dentro da curva.
	_por("head", "neck_01", Basis(Vector3.UP, _curva * 0.5 - _moto.esterco * 0.6) * Basis(Vector3.BACK, -_curva * 0.6)
		* Basis(Vector3.RIGHT, -0.12 - maxf(dados.postura, 0.0) * 0.2))
	if sem_cabeca:
		# O pescoço some junto, recolhido para dentro da gola, senão tapa o painel.
		_esqueleto.set_bone_pose_scale(_ossos["neck_01"], Vector3.ONE * 0.001)
		_esqueleto.set_bone_pose_position(_ossos["neck_01"], _esqueleto.get_bone_rest(_ossos["neck_01"]).origin * 0.4)


## No espaço da moto.
func olhos() -> Vector3:
	return _lugar["head"] + _giro["head"] * Vector3(0, 0.1, -0.1)


func _frente_da_mao(s: float) -> Vector3:
	return Vector3(-s * 0.12, -0.28, -1).normalized()


func _pulso(lado: String) -> Vector3:
	return _visual.ponto("PunhoE" if lado == "l" else "PunhoD") \
		+ _torcida(lado) * (Vector3.UP * 0.028 - _frente_da_mao(-1.0 if lado == "l" else 1.0) * 0.085)


## A mão direita gira junto com a manopla.
func _torcida(lado: String) -> Basis:
	return Basis(VisualMoto.EIXO_GAS, _visual.gas * VisualMoto.GIRO_GAS) if lado == "r" else Basis.IDENTITY


## Quanto o braço esticado não alcança, em metros.
func _falta_braco(lado: String) -> float:
	var ombro: Vector3 = _lugar["spine_03"] + _giro["spine_03"] * (_repouso["upperarm_" + lado].origin - _repouso["spine_03"].origin)
	var braco: float = _repouso["upperarm_" + lado].origin.distance_to(_repouso["lowerarm_" + lado].origin) \
		+ _repouso["lowerarm_" + lado].origin.distance_to(_repouso["hand_" + lado].origin)
	return ombro.distance_to(_pulso(lado)) - braco * 0.98


func _braco(lado: String) -> void:
	var s: float = -1.0 if lado == "l" else 1.0
	_por("clavicle_" + lado, "spine_03", _giro["spine_03"])
	var frente: Vector3 = _torcida(lado) * _frente_da_mao(s)
	var fora: Vector3 = Vector3(s, -0.12, 0.12)
	var pulso: Vector3 = _pulso(lado)
	if lado == "l" and _poses[Moto.Pose.SEM_MAO] > 0.0:
		# Mão esquerda para o alto, seja qual for a inclinação da moto.
		var solta: float = smoothstep(0.0, 1.0, _poses[Moto.Pose.SEM_MAO])
		var ombro: Vector3 = _lugar["clavicle_l"] + _giro["clavicle_l"] * (_repouso["upperarm_l"].origin - _repouso["clavicle_l"].origin)
		pulso = pulso.lerp(ombro + _cima * 0.42 + Vector3(-0.22, 0, 0), solta) + Vector3(-0.12, 0, 0) * sin(solta * PI)
		frente = frente.slerp(_cima, solta)
	var mao: Basis = _quadro(frente, fora) * _quadro_mao(lado).inverse()
	_membro("upperarm_" + lado, "lowerarm_" + lado, "hand_" + lado, "clavicle_" + lado,
		pulso, Vector3(s * 0.75, -0.55, 0.45), mao)


func _perna(lado: String) -> void:
	var s: float = -1.0 if lado == "l" else 1.0
	var apoio: Vector3 = _visual.ponto("PedaleiraE" if lado == "l" else "PedaleiraD") + Vector3(s * 0.01, 0.092, 0.1)
	var joelho: Vector3 = Vector3(s * 0.3, 0.3, -1)
	var descido: float = _pe_no_chao if lado == "l" else minf(_pe_no_chao, _recuo)
	if descido > 0.0:
		var chao: Vector3 = Vector3(s * 0.31, _repouso["foot_" + lado].origin.y, 0.02)
		# Meio ciclo fincado, empurrando; meio ciclo no ar, voltando para trás.
		var fase: float = fposmod(_passada + (0.0 if lado == "l" else 0.5), 1.0) * 2.0
		var ida: float = fase if fase < 1.0 else 2.0 - fase
		chao += Vector3(0, 0.07 * sin(maxf(fase - 1.0, 0.0) * PI), PASSO_RE * (0.5 - ida)) * _recuo
		apoio = apoio.lerp(chao, descido) + Vector3(s * 0.08, 0.05, 0) * sin(descido * PI)
	var giro: float = 0.0
	if lado == "l" and _poses[Moto.Pose.PE_NO_CHAO] > 0.0:
		var desce: float = smoothstep(0.0, 1.0, _poses[Moto.Pose.PE_NO_CHAO])
		var quadril: Vector3 = _moto.to_global(_lugar["thigh_l"])
		var rumo: Vector3 = (-_moto.global_basis.z).slide(Vector3.UP).normalized()
		var no_chao: Vector3 = quadril + rumo * 0.12 - _moto.global_basis.x * 0.2
		no_chao.y = _moto.to_global(_moto.traseira.cubo_estendido).y - _moto.traseira.raio + 0.09
		apoio = apoio.lerp(_moto.to_local(no_chao), desce) + Vector3(-0.1, 0, 0) * sin(desce * PI)
		giro = -_moto.arfagem() * desce
	elif lado == "r" and _poses[Moto.Pose.PERNA_CRUZADA] > 0.0:
		# Passa por cima do tanque e descansa do outro lado.
		var cruza: float = smoothstep(0.0, 1.0, _poses[Moto.Pose.PERNA_CRUZADA])
		apoio = apoio.lerp(Vector3(-0.34, _moto.dados.altura_banco + 0.3, -0.2), cruza) + Vector3(0.1, 0.25, 0) * sin(cruza * PI)
		joelho = joelho.lerp(Vector3(0.5, 1.0, -0.3), cruza)
	var pisada: float = _visual.pedal_freio * 0.24
	if lado == "l":
		# Para subir a marcha a ponta do pé passa por baixo do pedal e levanta; para descer, pisa.
		var toque: float = sin(absf(_visual.toque_cambio) * PI) * (1.0 - descido)
		apoio += Vector3(-0.012, -0.03, 0) * toque if _visual.toque_cambio > 0.0 else Vector3.ZERO
		pisada = -signf(_visual.toque_cambio) * toque * 0.3
	_membro("thigh_" + lado, "calf_" + lado, "foot_" + lado, "pelvis", apoio, joelho, Basis(Vector3.RIGHT, giro - pisada))


## IK de dois ossos. `lado_da_dobra` diz para onde vai o cotovelo ou o joelho.
func _membro(cima: String, baixo: String, ponta: String, pai: String, alvo: Vector3, lado_da_dobra: Vector3, giro_ponta: Basis) -> void:
	var a0: Vector3 = _repouso[cima].origin
	var b0: Vector3 = _repouso[baixo].origin
	var c0: Vector3 = _repouso[ponta].origin
	var raiz: Vector3 = _lugar[pai] + _giro[pai] * (a0 - _repouso[pai].origin)
	var dobra: Vector3 = dobrar(raiz, alvo, a0.distance_to(b0), b0.distance_to(c0), lado_da_dobra)
	var eixo0: Vector3 = b0 - (a0 + c0) / 2.0
	var ate: Vector3 = alvo - raiz
	var polo: Vector3 = lado_da_dobra - ate * lado_da_dobra.dot(ate) / ate.length_squared()
	_por(cima, pai, _quadro(dobra - raiz, polo) * _quadro(b0 - a0, eixo0).inverse())
	_por(baixo, cima, _quadro(alvo - dobra, polo) * _quadro(c0 - b0, eixo0).inverse())
	_por(ponta, baixo, giro_ponta)


## Onde fica a junta do meio entre `de` e `ate`, com ossos de comprimento `a` e `b`.
static func dobrar(de: Vector3, ate: Vector3, a: float, b: float, lado: Vector3) -> Vector3:
	var d: Vector3 = (ate - de).normalized()
	var distancia: float = clampf(de.distance_to(ate), absf(a - b) + 0.001, a + b - 0.001)
	var ao_longo: float = (a * a - b * b + distancia * distancia) / (2.0 * distancia)
	var altura: float = sqrt(maxf(a * a - ao_longo * ao_longo, 0.0))
	return de + d * ao_longo + (lado - d * lado.dot(d)).normalized() * altura


## Põe um osso no lugar; sem pai, em `onde`.
func _por(nome: String, pai: String, giro: Basis, onde: Vector3 = Vector3.ZERO) -> void:
	var repouso: Transform3D = _repouso[nome]
	_giro[nome] = giro
	_lugar[nome] = onde if pai.is_empty() else _lugar[pai] + _giro[pai] * (repouso.origin - _repouso[pai].origin)
	_esqueleto.set_bone_global_pose(_ossos[nome], _para_osso * Transform3D(giro * repouso.basis, _lugar[nome]))


func _quadro(frente: Vector3, lado: Vector3) -> Basis:
	var f: Vector3 = frente.normalized()
	var l: Vector3 = (lado - f * lado.dot(f)).normalized()
	return Basis(f, l, f.cross(l))


## A mão em repouso: para onde apontam os dedos e o lado do mindinho.
func _quadro_mao(lado: String) -> Basis:
	return _quadro(_repouso["middle_01_" + lado].origin - _repouso["hand_" + lado].origin,
		_repouso["pinky_01_" + lado].origin - _repouso["index_01_" + lado].origin)


## Dedos enrolados na manopla. A pose é local, então basta uma vez.
func _fechar_mao(lado: String) -> void:
	var eixo: Vector3 = _quadro_mao(lado).y * (1.0 if lado == "l" else -1.0)
	for dedo: String in DEDOS + (["thumb"] as Array[String]):
		var antes: Basis = _repouso["hand_" + lado].basis.orthonormalized()
		for i: int in 3:
			var nome: String = "%s_%02d_%s" % [dedo, i + 1, lado]
			var angulo: float = (0.25 + 0.3 * i) if dedo == "thumb" else (0.75 + 1.05 * i)
			var agora: Basis = Basis(eixo, angulo) * _repouso[nome].basis.orthonormalized()
			_fechada[nome] = (antes.inverse() * agora).get_rotation_quaternion()
			_esqueleto.set_bone_pose_rotation(_ossos[nome], _fechada[nome])
			antes = agora


## Dois dedos vão à manete quando ela é usada e puxam junto com ela; o polegar aperta seta e partida.
func _dedos(lado: String, delta: float) -> void:
	var puxando: float = _visual.embreagem if lado == "l" else _visual.freio
	var solta: bool = lado == "l" and _poses[Moto.Pose.SEM_MAO] > 0.0
	var antes: float = _na_manete[lado]
	_na_manete[lado] = move_toward(antes, 1.0 if puxando > 0.01 and not solta else 0.0, delta * (12.0 if puxando > 0.01 else 5.0))
	if antes > 0.0 or _na_manete[lado] > 0.0:
		for i: int in DEDOS_MANETE.size():
			_puxar(DEDOS_MANETE[i], lado, smoothstep(0.0, 1.0, _na_manete[lado]))
	if lado == "l" and _moto.seta != _seta:
		_seta = _moto.seta
		_polegar["l"] = 1.0
	elif lado == "r" and _moto.trem.partida:
		_polegar["r"] = 1.0
	if _polegar[lado] > 0.0:
		_polegar[lado] = maxf(_polegar[lado] - delta / TOQUE_POLEGAR, 0.0)
		var nome: String = "thumb_02_" + lado
		_esqueleto.set_bone_pose_rotation(_ossos[nome], _fechada[nome] * Quaternion(Vector3.RIGHT, sin(_polegar[lado] * PI) * POLEGAR))


## A junta da ponta do dedo fica em cima da manete e a ponta desce pela frente dela.
func _puxar(dedo: String, lado: String, quanto: float) -> void:
	var nomes: Array[String] = []
	for i: int in 3:
		nomes.append("%s_%02d_%s" % [dedo, i + 1, lado])
	if quanto > 0.0:
		var mao: String = "hand_" + lado
		var quadro: Basis = _giro[mao] * _quadro_mao(lado)
		var costas: Vector3 = quadro.z if quadro.z.y > 0.0 else -quadro.z
		var costas_repouso: Vector3 = _giro[mao].inverse() * costas
		var base: Vector3 = _lugar[mao] + _giro[mao] * (_repouso[nomes[0]].origin - _repouso[mao].origin)
		# O dedo cai no ponto da manete que está à frente dele.
		var a: Vector3 = _visual.manete(lado, 0.0)
		var b: Vector3 = _visual.manete(lado, 1.0)
		var t: float = clampf((base - a).dot(quadro.y) / (b - a).dot(quadro.y), -0.3, 1.0)
		var alvo: Vector3 = a.lerp(b, t) + Vector3(0, 0.013, -0.007)
		var r0: Vector3 = _repouso[nomes[0]].origin
		var r1: Vector3 = _repouso[nomes[1]].origin
		var r2: Vector3 = _repouso[nomes[2]].origin
		var dobra: Vector3 = dobrar(base, alvo, r0.distance_to(r1), r1.distance_to(r2), costas)
		_por(nomes[0], mao, _quadro(dobra - base, costas) * _quadro(r1 - r0, costas_repouso).inverse())
		_por(nomes[1], nomes[0], _quadro(alvo - dobra, costas) * _quadro(r2 - r1, costas_repouso).inverse())
		_por(nomes[2], nomes[1], _quadro(Vector3(0, -1, -0.15), Vector3.FORWARD) * _quadro(r2 - r1, costas_repouso).inverse())
	for nome: String in nomes:
		var na_manete: Quaternion = _esqueleto.get_bone_pose_rotation(_ossos[nome])
		_esqueleto.set_bone_pose_rotation(_ossos[nome], _fechada[nome].slerp(na_manete, quanto) if quanto > 0.0 else _fechada[nome])


func _virar_ragdoll() -> void:
	# Caiu de novo antes de o boneco da queda anterior sair.
	if _ragdoll:
		_ragdoll.queue_free()
		_corpos.clear()
	_ragdoll = Node3D.new()
	# O sinal chega no meio do passo de física, quando não se pode criar corpos.
	_montar_ragdoll.call_deferred(_moto.linear_velocity, _moto.angular_velocity)


func _montar_ragdoll(velocidade: Vector3, giro: Vector3) -> void:
	var raiz: Node3D = _ragdoll
	# Levantou antes de o boneco ficar pronto, ou ele já foi montado.
	if raiz == null or raiz.is_inside_tree():
		return
	_moto.get_parent().add_child(raiz)
	var centro: Vector3 = _moto.to_global(_moto.center_of_mass)
	_encaixes.clear()
	for peca: Array in PECAS:
		var osso: Transform3D = _esqueleto.global_transform * _esqueleto.get_bone_global_pose(_ossos[peca[0]])
		var de: Vector3 = osso.origin
		var ate: Vector3 = de + global_basis * _giro["head"] * Vector3(0, 0.12, 0)
		if peca[1] != "":
			ate = (_esqueleto.global_transform * _esqueleto.get_bone_global_pose(_ossos[peca[1]])).origin
		var forma: CapsuleShape3D = CapsuleShape3D.new()
		forma.radius = peca[2]
		forma.height = de.distance_to(ate) + forma.radius * 2.0
		var colisao: CollisionShape3D = CollisionShape3D.new()
		colisao.shape = forma
		var corpo: RigidBody3D = RigidBody3D.new()
		corpo.mass = peca[3]
		corpo.collision_layer = CAMADA_RAGDOLL
		corpo.collision_mask = MASCARA_RAGDOLL
		corpo.angular_damp = 1.5
		corpo.continuous_cd = true
		corpo.add_child(colisao)
		raiz.add_child(corpo)
		corpo.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, de.direction_to(ate))), (de + ate) / 2.0)
		corpo.linear_velocity = velocidade + giro.cross(corpo.global_position - centro)
		corpo.angular_velocity = giro
		# A moto não pode empurrar o piloto para dentro do chão.
		corpo.add_collision_exception_with(_moto)
		_corpos.append(corpo)
		_encaixes.append(corpo.global_transform.affine_inverse() * osso)
		if int(peca[4]) >= 0:
			_prender(raiz, _corpos[peca[4]], corpo, de, deg_to_rad(peca[5]))
	var onde: Transform3D = _modelo.global_transform
	_modelo.top_level = true
	_modelo.global_transform = onde
	_modelo.reset_physics_interpolation()


func _seguir_ragdoll() -> void:
	for i: int in _corpos.size():
		_esqueleto.set_bone_global_pose(_ossos[PECAS[i][0]],
			_esqueleto.global_transform.affine_inverse() * _corpos[i].global_transform * _encaixes[i])


func _prender(raiz: Node3D, pai: RigidBody3D, filho: RigidBody3D, onde: Vector3, abertura: float) -> void:
	var junta: ConeTwistJoint3D = ConeTwistJoint3D.new()
	junta.swing_span = abertura
	junta.twist_span = deg_to_rad(20)
	raiz.add_child(junta)
	# O eixo da junta é o X local; ela fica no começo da peça.
	junta.global_transform = Transform3D(Basis(Quaternion(Vector3.RIGHT, filho.global_basis.y)), onde)
	junta.node_a = junta.get_path_to(pai)
	junta.node_b = junta.get_path_to(filho)
