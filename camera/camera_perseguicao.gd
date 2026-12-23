extends Camera3D
## Três vistas: atrás da moto, nos olhos do piloto e de lado. No menu, dá voltas na moto parada.

const DISTANCIA: float = 4.2
const ALTURA: float = 1.9
const ALTURA_DO_ALVO: float = 1.0
## Quanto a câmera se afasta na queda, para mostrar moto e piloto.
const AFASTAMENTO_QUEDA: float = 1.7
const SUAVIDADE: float = 6.0
const LADO: Vector3 = Vector3(5.2, 1.1, 0.4)
## Quanto da inclinação e da arfagem da moto a cabeça acompanha.
const CABECA_ACOMPANHA: float = 0.45
## Os olhos ficam um pouco abaixo do horizonte, para o guidão aparecer (rad).
const OLHAR_BAIXO: float = 0.2
const CORTE_PERTO: float = 0.05
const CORTE_PERTO_OLHOS: float = 0.12

@export var moto: Moto

var _rumo: Vector3 = Vector3.FORWARD
var _afastamento: float = 1.0
var _volta: float = 0.6
## 1 filma da direita, -1 da esquerda.
var _lado: float = 1.0

@onready var _piloto: Piloto = moto.get_node("VisualPiloto") as Piloto


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	var alvo: Transform3D = moto.get_global_transform_interpolated()
	# Na queda, só de longe dá para entender o que aconteceu.
	var vista: Controles.Vista = Controles.Vista.ATRAS if moto.caido or Partida.no_menu else Controles.vista
	_piloto.sem_cabeca = vista == Controles.Vista.OLHOS
	near = CORTE_PERTO_OLHOS if _piloto.sem_cabeca else CORTE_PERTO
	h_offset = 0.0
	if Partida.no_menu:
		_volta += delta * 0.25
		fov = 50.0
		h_offset = -1.1
		global_position = alvo.origin + Vector3(0, 1.3, 4.3).rotated(Vector3.UP, _volta)
		look_at(alvo.origin + Vector3.UP * 0.8)
		return
	var frente: Vector3 = (-alvo.basis.z).slide(Vector3.UP)
	# Na queda a moto rola; a câmera mantém o último rumo.
	# No zerinho ela fica no lugar, senão tudo roda junto.
	if frente.length() > 0.2 and not moto.caido and not moto.queimando:
		var angulo: float = _rumo.signed_angle_to(frente, Vector3.UP)
		_rumo = _rumo.rotated(Vector3.UP, angulo * (1.0 - exp(-SUAVIDADE * delta)))
	fov = lerpf(65.0, 95.0, clampf(moto.linear_velocity.length() / 40.0, 0.0, 1.0))
	_afastamento = lerpf(_afastamento, AFASTAMENTO_QUEDA if moto.caido else 1.0, 1.0 - exp(-SUAVIDADE * delta))
	match vista:
		Controles.Vista.OLHOS:
			var reto: Quaternion = Basis.looking_at(frente if frente.length() > 0.2 else _rumo).get_rotation_quaternion()
			global_transform = Transform3D(Basis(reto.slerp(alvo.basis.get_rotation_quaternion(), CABECA_ACOMPANHA)) * Basis(Vector3.RIGHT, -OLHAR_BAIXO), alvo * _piloto.olhos())
		Controles.Vista.LADO:
			fov = 60.0
			var base: Basis = Basis.looking_at(_rumo)
			if _tapado(alvo.origin, base, _lado) and not _tapado(alvo.origin, base, -_lado):
				_lado = -_lado
			global_position = alvo.origin + base * (LADO * Vector3(_lado, 1, 1))
			look_at(alvo.origin + Vector3.UP * 0.8)
		_:
			global_position = alvo.origin + (Vector3.UP * ALTURA - _rumo * DISTANCIA) * _afastamento
			look_at(alvo.origin + Vector3.UP * ALTURA_DO_ALVO)


## Carro, parede ou muro entre a moto e a câmera lateral?
func _tapado(moto_em: Vector3, base: Basis, lado: float) -> bool:
	var caminho: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		moto_em + Vector3.UP * 0.8, moto_em + base * (LADO * Vector3(lado, 1, 1)), Cidade.CAMADA_PAREDE)
	return not get_world_3d().direct_space_state.intersect_ray(caminho).is_empty()
