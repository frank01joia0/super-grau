extends Node3D
## Fumaça e marca de pneu, poeira na terra e faíscas da moto arrastando no asfalto.

const DESLIZE_FUMACA: float = 3.0
const VELOCIDADE_POEIRA: float = 4.0
const VELOCIDADE_FAISCA: float = 4.0
const ALCANCE: float = 90.0
## Pedaços de marca de pneu que ficam no chão, por moto; o mais antigo some primeiro.
const MARCAS: int = 300
const PASSO_MARCA: float = 0.14

## Emissor -> quantas partículas na qualidade alta.
var _quantas: Dictionary[CPUParticles3D, int] = {}
var _fumaca: CPUParticles3D
var _poeira: CPUParticles3D
var _faisca: CPUParticles3D
var _marcas: MultiMesh
var _proxima_marca: int = 0
var _ultima_marca: Vector3 = Vector3.INF

@onready var _moto: Moto = get_parent() as Moto


func _ready() -> void:
	_fumaca = _nuvem(Color(0.82, 0.82, 0.84, 0.3), 56, 1.0)
	_poeira = _nuvem(Color(0.62, 0.42, 0.28, 0.32), 60, 1.2)
	_faisca = _emissor(48, 0.45)
	var risco: BoxMesh = BoxMesh.new()
	risco.size = Vector3(0.022, 0.022, 0.09)
	var brasa: StandardMaterial3D = StandardMaterial3D.new()
	brasa.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brasa.albedo_color = Color(1.0, 0.72, 0.25)
	risco.material = brasa
	_faisca.mesh = risco
	_faisca.particle_flag_align_y = false
	_faisca.spread = 35.0
	_faisca.gravity = Vector3(0, -9.8, 0)
	_criar_marcas()
	_dosar()
	Controles.video_alterado.connect(_dosar)


func _physics_process(_delta: float) -> void:
	var roda: Moto.Roda = _moto.traseira
	if _moto.dianteira.deslize > roda.deslize and _moto.dianteira.no_chao or not roda.no_chao:
		roda = _moto.dianteira
	var andando: bool = roda.no_chao and not _moto.caido and _moto.visible
	var ligar_poeira: bool = andando and roda.na_terra and maxf(_moto.linear_velocity.length(), roda.deslize) > VELOCIDADE_POEIRA
	var ligar_fumaca: bool = andando and not roda.na_terra and roda.deslize > DESLIZE_FUMACA
	if ligar_fumaca:
		_marcar(roda)
	else:
		_ultima_marca = Vector3.INF
	var chao: Vector3 = _moto.to_global(roda.cubo_estendido) + Vector3.DOWN * (roda.raio - 0.15)
	_soltar(_poeira, ligar_poeira, chao)
	_soltar(_fumaca, ligar_fumaca, chao)
	if _moto.raspando():
		# Atrás do pneu, onde a barra da rabeta encosta.
		var atras: Vector3 = _moto.global_basis.z.slide(Vector3.UP).normalized() * VisualMoto.ALCANCE_BARRA
		_soltar(_faisca, not _moto.traseira.na_terra and _moto.linear_velocity.length() > 1.0, chao + atras + Vector3.DOWN * 0.13)
		return
	_soltar(_faisca, _moto.caido and _moto.visible and not _moto.traseira.na_terra and _moto.linear_velocity.length() > VELOCIDADE_FAISCA
		and _moto.global_position.y < 0.8, _moto.global_position + Vector3.UP * 0.05)


func _criar_marcas() -> void:
	var quadro: PlaneMesh = PlaneMesh.new()
	quadro.size = Vector2(0.13, PASSO_MARCA + 0.03)
	var borracha: StandardMaterial3D = StandardMaterial3D.new()
	borracha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	borracha.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	borracha.albedo_color = Color(0.03, 0.03, 0.035, 0.55)
	borracha.render_priority = 2
	quadro.material = borracha
	_marcas = MultiMesh.new()
	_marcas.transform_format = MultiMesh.TRANSFORM_3D
	_marcas.mesh = quadro
	_marcas.instance_count = MARCAS
	_marcas.visible_instance_count = 0
	# As marcas se espalham pelo mapa; sem isto, sumiriam ao sair de perto da primeira.
	_marcas.custom_aabb = AABB(Vector3(-1000, -5, -1000), Vector3(2000, 20, 2000))
	var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
	no.multimesh = _marcas
	no.top_level = true
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _marcar(roda: Moto.Roda) -> void:
	var onde: Vector3 = _moto.to_global(roda.cubo_estendido + roda.eixo_suspensao * roda.compressao) + Vector3.DOWN * (roda.raio - 0.015)
	if _ultima_marca.is_finite():
		var andou: Vector3 = (onde - _ultima_marca).slide(Vector3.UP)
		if andou.length() < PASSO_MARCA:
			return
		_marcas.set_instance_transform(_proxima_marca, Transform3D(Basis.looking_at(andou), (onde + _ultima_marca) / 2.0))
		_proxima_marca = (_proxima_marca + 1) % MARCAS
		_marcas.visible_instance_count = maxi(_marcas.visible_instance_count, _proxima_marca if _proxima_marca > 0 else MARCAS)
	_ultima_marca = onde


func _soltar(emissor: CPUParticles3D, ligado: bool, onde: Vector3) -> void:
	emissor.emitting = ligado
	if ligado:
		emissor.global_position = onde
		# A nuvem é arrastada pela moto, senão vira uma fila de bolinhas.
		var arrasto: Vector3 = _moto.linear_velocity * 0.4 + Vector3.UP
		emissor.direction = arrasto.normalized()
		emissor.initial_velocity_min = arrasto.length() * 0.3
		emissor.initial_velocity_max = arrasto.length()


func _dosar() -> void:
	for emissor: CPUParticles3D in _quantas:
		emissor.amount = maxi(roundi(_quantas[emissor] * Qualidade.PARTICULAS[Controles.qualidade]), 4)


func _emissor(quantas: int, vida: float) -> CPUParticles3D:
	var emissor: CPUParticles3D = CPUParticles3D.new()
	emissor.emitting = false
	emissor.lifetime = vida
	emissor.local_coords = false
	emissor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emissor)
	Qualidade.alcance(emissor, 0.0, ALCANCE)
	_quantas[emissor] = quantas
	return emissor


## Bolas macias que crescem e somem.
func _nuvem(cor: Color, quantas: int, vida: float) -> CPUParticles3D:
	var emissor: CPUParticles3D = _emissor(quantas, vida)
	var borrao: GradientTexture2D = GradientTexture2D.new()
	borrao.width = 64
	borrao.height = 64
	borrao.fill = GradientTexture2D.FILL_RADIAL
	borrao.fill_from = Vector2(0.5, 0.5)
	borrao.fill_to = Vector2(0.5, 0.0)
	borrao.gradient = Gradient.new()
	borrao.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = borrao
	var quadro: QuadMesh = QuadMesh.new()
	quadro.material = material
	emissor.mesh = quadro
	emissor.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emissor.emission_sphere_radius = 0.15
	emissor.spread = 25.0
	emissor.gravity = Vector3(0, 0.5, 0)
	emissor.scale_amount_min = 1.0
	emissor.scale_amount_max = 1.9
	emissor.scale_amount_curve = Curve.new()
	emissor.scale_amount_curve.add_point(Vector2(0, 0.25))
	emissor.scale_amount_curve.add_point(Vector2(1, 1))
	emissor.color = cor
	emissor.color_ramp = Gradient.new()
	emissor.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	return emissor
