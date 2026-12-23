class_name Cenario
extends Node3D
## Sólidos simples usados pela pista de teste e pela cidade.


func _bloco(posicao: Vector3, tamanho: Vector3, material: Material) -> StaticBody3D:
	var malha: BoxMesh = BoxMesh.new()
	malha.size = tamanho
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	return _solido(posicao, malha, forma, material)


func _solido(posicao: Vector3, malha: PrimitiveMesh, forma: Shape3D, material: Material) -> StaticBody3D:
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.position = posicao
	_montar(corpo, malha, forma, material)
	add_child(corpo)
	return corpo


func _montar(corpo: PhysicsBody3D, malha: PrimitiveMesh, forma: Shape3D, material: Material) -> void:
	malha.material = material
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = malha
	corpo.add_child(visual)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.shape = forma
	corpo.add_child(colisao)


## Cilindro deitado e enterrado: só aparece um arco com esta altura e este comprimento.
func _lombada(posicao: Vector3, altura: float, comprimento: float, material: Material, largura: float = 12.0) -> StaticBody3D:
	var raio: float = (comprimento * comprimento / 4.0 + altura * altura) / (2.0 * altura)
	var malha: CylinderMesh = CylinderMesh.new()
	malha.top_radius = raio
	malha.bottom_radius = raio
	malha.height = largura
	malha.radial_segments = 180
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = raio
	forma.height = largura
	var corpo: StaticBody3D = _solido(posicao + Vector3(0, altura - raio, 0), malha, forma, material)
	corpo.rotation.z = PI / 2.0
	return corpo


func _cone(posicao: Vector3) -> void:
	var malha: CylinderMesh = CylinderMesh.new()
	malha.top_radius = 0.03
	malha.bottom_radius = 0.18
	malha.height = 0.6
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = 0.15
	forma.height = 0.6
	var cone: RigidBody3D = RigidBody3D.new()
	cone.mass = 1.5
	cone.position = posicao
	# Fora da camada do piso: a roda bate no cone, mas não sobe nele.
	cone.collision_layer = 2
	cone.collision_mask = 3
	_montar(cone, malha, forma, _material(Color(1, 0.3, 0.02)))
	add_child(cone)


func _poste(posicao: Vector3) -> void:
	var malha: CylinderMesh = CylinderMesh.new()
	malha.top_radius = 0.08
	malha.bottom_radius = 0.12
	malha.height = 6.0
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = 0.12
	forma.height = 6.0
	_solido(posicao, malha, forma, _material(Color(0.6, 0.6, 0.58)))


func _pintura(posicao: Vector3, tamanho: Vector2, material: Material) -> void:
	var malha: PlaneMesh = PlaneMesh.new()
	malha.size = tamanho
	malha.material = material
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


## O granulado do piso dá noção de velocidade.
func _material(cor: Color, granulado: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.95
	if granulado:
		var ruido: NoiseTexture2D = NoiseTexture2D.new()
		ruido.seamless = true
		ruido.generate_mipmaps = true
		ruido.noise = FastNoiseLite.new()
		(ruido.noise as FastNoiseLite).frequency = 0.05
		ruido.color_ramp = Gradient.new()
		ruido.color_ramp.colors = PackedColorArray([Color(0.65, 0.65, 0.65), Color.WHITE])
		material.albedo_texture = ruido
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.2
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material
