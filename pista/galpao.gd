class_name Galpao
extends Node3D
## A oficina por dentro, montada longe da cidade só enquanto está aberta. O rolo fica sob a roda traseira.

const ONDE: Vector3 = Vector3(0, 0, 1500)
const LARGURA: float = 13.0
const ALTURA: float = 4.2
const TEXTURAS: String = "res://pista/texturas/"
const RAIO_ROLO: float = 0.12

var _camera: Camera3D = Camera3D.new()
var _volta: float = 0.0
var _materiais: Dictionary[StringName, Material] = {}


func _init(dados: DadosMoto) -> void:
	position = ONDE
	for caso: Array in [[&"piso", "concrete_pavement", 0.9, 0.0], [&"parede", "brick_wall_003", 0.9, 0.0], [&"liso", "", 0.7, 0.0], [&"metal", "", 0.4, 0.8]]:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = caso[2]
		material.metallic = caso[3]
		if caso[1] != "":
			material.albedo_texture = load(TEXTURAS + caso[1] + "_Diffuse.jpg") as Texture2D
			material.normal_enabled = true
			material.normal_texture = load(TEXTURAS + caso[1] + "_nor_gl.jpg") as Texture2D
			material.uv1_scale = Vector3(0.4, 0.4, 0.4)
		_materiais[caso[0]] = material
	_paredes()
	_moveis()
	_rolo(dados)
	_camera.fov = 50.0
	# A moto fica à direita da lista de peças e acima do gráfico.
	_camera.h_offset = -1.15
	_camera.v_offset = -0.5
	add_child(_camera)


func _ready() -> void:
	_camera.make_current()


## Vai e vem do lado do escape, da frente até a traseira.
func _process(delta: float) -> void:
	_volta += delta * 0.3
	_camera.position = Vector3(0, 1.15, 3.9).rotated(Vector3.UP, PI * 0.5 + sin(_volta) * 0.9)
	_camera.look_at(global_position + Vector3.UP * 0.6)



func _paredes() -> void:
	var m: float = LARGURA / 2.0
	var c: Construtor = Construtor.new()
	c.quad(&"piso", Vector3(-m, 0, -m), Vector3(m, 0, -m), Vector3(m, 0, m), Vector3(-m, 0, m), Color(0.62, 0.62, 0.64))
	c.quad(&"liso", Vector3(-m, ALTURA, m), Vector3(m, ALTURA, m), Vector3(m, ALTURA, -m), Vector3(-m, ALTURA, -m), Color(0.3, 0.31, 0.33))
	for i: int in 4:
		c.base = Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		c.quad(&"liso", Vector3(-m, 1.3, -m), Vector3(m, 1.3, -m), Vector3(m, 0, -m), Vector3(-m, 0, -m), Color(0.12, 0.13, 0.15))
		c.quad(&"liso", Vector3(-m, 1.36, -m), Vector3(m, 1.36, -m), Vector3(m, 1.3, -m), Vector3(-m, 1.3, -m), Color(1.0, 0.72, 0.08))
		c.quad(&"parede", Vector3(-m, ALTURA, -m), Vector3(m, ALTURA, -m), Vector3(m, 1.36, -m), Vector3(-m, 1.36, -m), Color(0.85, 0.85, 0.87))
	c.base = Transform3D.IDENTITY
	# Porta de enrolar, vigas e luminárias.
	for i: int in 16:
		c.caixa(&"metal", Vector3(0, i * 0.19, m - 0.05), Vector3(4.2, 0.17, 0.08), Color(0.55, 0.57, 0.6))
	for z: float in [-3.5, 0.0, 3.5]:
		c.caixa(&"metal", Vector3(0, ALTURA - 0.3, z), Vector3(LARGURA, 0.28, 0.16), Color(0.28, 0.29, 0.31))
	var casca: MeshInstance3D = c.montar(_materiais)
	# Tampa o sol, que é o da cidade.
	casca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(casca)
	var chao: StaticBody3D = StaticBody3D.new()
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(LARGURA, 1, LARGURA)
	forma.shape = caixa
	forma.position.y = -0.5
	chao.add_child(forma)
	add_child(chao)

	var aceso: StandardMaterial3D = StandardMaterial3D.new()
	aceso.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aceso.albedo_color = Color(1.0, 0.98, 0.92)
	for lado: float in [-1.0, 1.0]:
		var tubo: MeshInstance3D = MeshInstance3D.new()
		var malha: BoxMesh = BoxMesh.new()
		malha.size = Vector3(0.18, 0.05, 5.0)
		malha.material = aceso
		tubo.mesh = malha
		tubo.position = Vector3(lado * 2.2, ALTURA - 0.45, 0)
		add_child(tubo)
		var luz: OmniLight3D = OmniLight3D.new()
		luz.position = Vector3(lado * 2.6, ALTURA - 0.8, 0.8)
		luz.omni_range = 11.0
		luz.light_energy = 1.8
		luz.light_color = Color(1.0, 0.96, 0.9)
		add_child(luz)


func _moveis() -> void:
	var m: float = LARGURA / 2.0
	var c: Construtor = Construtor.new()
	var madeira: Color = Color(0.5, 0.33, 0.18)
	var vermelho: Color = Color(0.72, 0.05, 0.05)
	for i: int in 4:
		c.base = Transform3D(Basis(Vector3.UP, i * PI / 2.0), Vector3.ZERO)
		if i == 2:
			continue
		# Bancada com gavetas e, em cima, o quadro de ferramentas.
		c.caixa(&"liso", Vector3(-1.2, 0.86, -m + 0.4), Vector3(4.4, 0.07, 0.75), madeira)
		for x: float in [-3.2, 0.8]:
			c.caixa(&"metal", Vector3(x, 0, -m + 0.4), Vector3(0.1, 0.86, 0.6), Color(0.3, 0.3, 0.32))
		c.caixa(&"metal", Vector3(-2.2, 0.1, -m + 0.42), Vector3(1.2, 0.72, 0.6), vermelho)
		for k: int in 4:
			c.caixa(&"metal", Vector3(-2.2, 0.22 + k * 0.17, -m + 0.735), Vector3(0.9, 0.025, 0.03), Color(0.8, 0.8, 0.82))
		c.caixa(&"liso", Vector3(-1.2, 1.55, -m + 0.03), Vector3(3.6, 1.2, 0.04), Color(0.2, 0.24, 0.3))
		for k: int in 13:
			var alto: float = 0.22 + 0.05 * float(k * 7 % 6)
			var x: float = -2.8 + k * 0.265
			c.caixa(&"metal", Vector3(x, 2.55 - alto, -m + 0.08), Vector3(0.035, alto, 0.02), Color(0.78, 0.79, 0.82))
			c.caixa(&"metal", Vector3(x, 2.55, -m + 0.08), Vector3(0.075, 0.07, 0.025), Color(0.78, 0.79, 0.82))
		# Armário alto e pneus empilhados.
		c.caixa(&"metal", Vector3(2.7, 0, -m + 0.35), Vector3(1.1, 2.0, 0.6), vermelho)
		c.caixa(&"liso", Vector3(2.7, 0.05, -m + 0.66), Vector3(0.015, 1.9, 0.01), Color(0.05, 0.05, 0.05))
		for k: int in 4:
			c.cilindro(&"liso", Vector3(4.4, k * 0.17, -m + 0.7), 0.31, 0.16, Color(0.035, 0.035, 0.04), 20)
			c.cilindro(&"liso", Vector3(5.2, k * 0.17, -m + 0.85), 0.3, 0.16, Color(0.03, 0.03, 0.035), 20)
		c.cilindro(&"metal", Vector3(-4.6, 0, -m + 0.6), 0.29, 0.88, Color(0.05, 0.2, 0.5), 20)
	add_child(c.montar(_materiais))
	var placa: Label3D = Label3D.new()
	placa.text = "OFICINA SUPER GRAU"
	placa.font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
	placa.font_size = 160
	placa.pixel_size = 0.0045
	placa.modulate = Color(1.0, 0.76, 0.1)
	placa.outline_modulate = Color(0.05, 0.05, 0.06)
	for i: int in 4:
		var uma: Label3D = placa.duplicate() as Label3D
		uma.basis = Basis(Vector3.UP, i * PI / 2.0)
		uma.position = uma.basis * Vector3(0, 3.35, -m + 0.06)
		add_child(uma)
	placa.free()


## Dois cilindros de aço que encostam no pneu por baixo.
func _rolo(dados: DadosMoto) -> void:
	var z: float = dados.entre_eixos / 2.0
	var c: Construtor = Construtor.new()
	c.caixa(&"metal", Vector3(0, 0, z), Vector3(0.72, 0.012, 0.86), Color(0.16, 0.17, 0.19))
	for lado: float in [-1.0, 1.0]:
		c.caixa(&"liso", Vector3(lado * 0.42, 0, z), Vector3(0.1, 0.05, 0.9), Color(1.0, 0.72, 0.08))
	c.caixa(&"metal", Vector3(0, 0, -z - 0.02), Vector3(0.34, 0.012, 0.5), Color(0.16, 0.17, 0.19))
	# Caixa do computador do rolo.
	c.caixa(&"metal", Vector3(-1.5, 0, z + 0.4), Vector3(0.5, 1.0, 0.4), Color(0.2, 0.21, 0.24))
	c.caixa(&"liso", Vector3(-1.5, 1.05, z + 0.4), Vector3(0.62, 0.4, 0.05), Color(0.04, 0.05, 0.07))
	add_child(c.montar(_materiais))
	var soma: float = dados.raio_traseiro + RAIO_ROLO
	for lado: float in [-1.0, 1.0]:
		var no: MeshInstance3D = MeshInstance3D.new()
		var malha: CylinderMesh = CylinderMesh.new()
		malha.top_radius = RAIO_ROLO
		malha.bottom_radius = RAIO_ROLO
		malha.height = 0.6
		malha.material = _materiais[&"metal"]
		no.mesh = malha
		no.rotation.z = PI / 2.0
		no.position = Vector3(0, dados.raio_traseiro - sqrt(soma * soma - 0.05), z + lado * sqrt(0.05))
		add_child(no)
