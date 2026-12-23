class_name PistaTeste
extends Cenario
## Pista de teste: reta com lombadas, slalom, rampa e uma faixa de terra ao lado.
## A largada fica em (0, 0, 180) e a reta segue para -Z.

const LARGADA: Vector3 = Vector3(0, 0.05, 180)
const LOMBADAS_Z: Array[float] = [-40.0, -55.0, -70.0]
const ASFALTO: Color = Color(0.27, 0.27, 0.29)
const TERRA: Color = Color(0.5, 0.27, 0.13)
const BRANCO: Color = Color(0.85, 0.85, 0.82)
const AMARELO: Color = Color(0.9, 0.65, 0.05)


func _ready() -> void:
	# As placas ficam lado a lado, no mesmo nível, para não criar degraus.
	_bloco(Vector3(0, -0.5, 0), Vector3(200, 1, 400), _material(ASFALTO, true))
	_bloco(Vector3(150, -0.5, 0), Vector3(100, 1, 400), _material(TERRA, true)).add_to_group(Moto.GRUPO_TERRA)

	var parede: StandardMaterial3D = _material(BRANCO)
	_bloco(Vector3(50, 0.6, -200.5), Vector3(302, 1.2, 1), parede)
	_bloco(Vector3(50, 0.6, 200.5), Vector3(302, 1.2, 1), parede)
	_bloco(Vector3(-100.5, 0.6, 0), Vector3(1, 1.2, 400), parede)
	_bloco(Vector3(200.5, 0.6, 0), Vector3(1, 1.2, 400), parede)

	var faixa: StandardMaterial3D = _material(BRANCO)
	for x: float in [-6.0, 6.0]:
		_pintura(Vector3(x, 0.01, 0), Vector2(0.15, 380), faixa)
	for i: int in 47:
		_pintura(Vector3(0, 0.01, 184 - i * 8), Vector2(0.15, 3), _material(AMARELO))
	_pintura(Vector3(0, 0.012, 176), Vector2(12, 0.5), faixa)

	for z: float in LOMBADAS_Z:
		_lombada(Vector3(0, 0, z), 0.08, 1.5, _material(AMARELO))
	# Costelas na terra, para trabalhar a suspensão.
	for i: int in 14:
		_lombada(Vector3(150, 0, 60 - i * 4), 0.13, 1.8, _material(TERRA, true)).add_to_group(Moto.GRUPO_TERRA)
	var rampa: StaticBody3D = _bloco(Vector3(-40, 0.1, -20), Vector3(6, 1, 10), _material(AMARELO))
	rampa.rotation.x = deg_to_rad(9)
	for i: int in 9:
		_cone(Vector3(40, 0.3, 80 - i * 12))
	for i: int in 13:
		for x: float in [-9.0, 9.0]:
			_poste(Vector3(x, 3, 180 - i * 30))
