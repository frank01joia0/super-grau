class_name VisualMoto
extends Node3D
## Modelo da moto: anima rodas, suspensão, guidão, manetes, pedais, painel e luzes.

const PASTA: String = "res://modelos/"
const ELOS_POR_VOLTA: float = 22.0
const MANETE: float = 0.32
const PEDAL: float = 0.18
## Quanto a manopla do acelerador gira (rad), e em torno de que eixo: o da barra, do lado direito.
const GIRO_GAS: float = 0.8
const EIXO_GAS: Vector3 = Vector3(0.9736, -0.0899, 0.2097)
## Segundos entre um desenho do painel e o próximo quando não se está olhando de perto para ele.
const PAINEL_DE_LONGE: float = 0.15
## Para onde o painel olha, igual ao do modelo.
const FRENTE_PAINEL: Vector3 = Vector3(0, 0.7317, 0.6816)
## Distâncias (m) em que entram os modelos simples: o de poucas peças e o de uma só.
const MEDIA: float = 16.0
const LONGE: float = 45.0
const PASTA_LONGE: String = "res://modelos/longe/"
const PISCA: float = 0.7
## Barra de raspar: distância do cubo traseiro para cima e para trás. Encosta no chão junto com Pontuacao.ANGULO_RASPAR.
const BARRA: Vector2 = Vector2(0.28, 0.4)
const ALCANCE_BARRA: float = 0.37
## Peças do modelo que saem junto quando o motor é trocado.
const DO_MOTOR: Array[String] = ["Motor", "Escape", "Ponteira", "PonteiraEsportiva", "Cano", "Turbo"]
const PLACA: String = "GRA0U26"

var _pecas: Dictionary[String, Node3D] = {}
var _materiais: Dictionary[String, StandardMaterial3D] = {}
## Por amortecedor: a peça, o apoio na balança e o vetor entre eles em repouso.
var _amortecedores: Array[Array] = []
var painel: PainelReal
## O que o piloto está fazendo com as mãos e os pés, de 0 a 1; o câmbio é 1 subindo e -1 descendo.
var gas: float = 0.0
var freio: float = 0.0
var embreagem: float = 0.0
var pedal_freio: float = 0.0
var _tela: SubViewport
var _outro_motor: Node3D
var _neon: OmniLight3D
var _tela_ha: float = 0.0
var _logos: Array[Label3D] = []
var _marcha: int = 0
var toque_cambio: float = 0.0
var _descanso_balanca: float

@onready var _moto: Moto = get_parent() as Moto


func _ready() -> void:
	var dados: DadosMoto = _moto.dados
	var modelo: Node3D = (load(PASTA + dados.id() + ".glb") as PackedScene).instantiate() as Node3D
	add_child(modelo)
	for no: Node in modelo.find_children("*", "Node3D", true, false):
		_pecas[String(no.name)] = no as Node3D
		if no is MeshInstance3D:
			_separar_materiais(no as MeshInstance3D)
	_criar_niveis(modelo)
	_criar_barra(modelo, dados)
	_materiais["Corrente"].albedo_texture = _textura_corrente()
	_materiais["Corrente"].albedo_color = Color.WHITE
	for nome: String in ["AmortecedorC", "AmortecedorD", "AmortecedorE"]:
		if nome in _pecas:
			_amortecedores.append([_pecas[nome], _pecas[nome + "Base"], _ate(_pecas[nome], _pecas[nome + "Base"])])
	# As rodas da moto só são montadas depois deste _ready; em repouso, o cubo está onde dizem os dados.
	_descanso_balanca = _angulo_balanca(Vector3(0, dados.raio_traseiro, dados.entre_eixos / 2.0))

	for lado: String in ["D", "E"]:
		var logo: Label3D = _texto(_pecas["Logo" + lado], Catalogo.logo(dados.id()), 0.045, Color.WHITE)
		_logos.append(logo)
		logo.rotation.y = PI / 2.0 if lado == "D" else -PI / 2.0
	for nome: String in ["Pintura", "Pintura2"]:
		_materiais[nome].clearcoat_enabled = true
		_materiais[nome].clearcoat_roughness = 0.08
	pintar()
	_texto(_pecas["Placa"], PLACA, 0.036, Color(0.05, 0.05, 0.08)).rotation.x = -0.25
	_criar_painel()
	_materiais["Farol"].emission_enabled = true
	_materiais["Lanterna"].emission_enabled = true
	_materiais["Lanterna"].emission = Color(1, 0.03, 0.02)
	for nome: String in ["PiscaE", "PiscaD"]:
		_materiais[nome].emission = Color(1, 0.45, 0.02)
	equipar()


## O mostrador é uma tela 2D colada no modelo; só é redesenhada quando alguém pode ver.
func _criar_painel() -> void:
	painel = PainelReal.new()
	painel.moto = _moto
	_tela = SubViewport.new()
	_tela.disable_3d = true
	_tela.transparent_bg = true
	_tela.msaa_2d = Viewport.MSAA_4X
	_tela.size = Vector2i(PainelReal.TAMANHO[_moto.dados.id()] * PainelReal.PX)
	_tela.render_target_update_mode = SubViewport.UPDATE_ONCE
	_tela.add_child(painel)
	add_child(_tela)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = _tela.get_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.emission_enabled = true
	material.emission_texture = _tela.get_texture()
	material.emission_energy_multiplier = 0.55
	material.roughness = 0.9
	material.metallic_specular = 0.1
	var folha: QuadMesh = QuadMesh.new()
	folha.size = PainelReal.TAMANHO[_moto.dados.id()] / 1000.0
	folha.material = material
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = folha
	no.quaternion = Quaternion(Vector3.BACK, FRENTE_PAINEL)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Qualidade.alcance(no, 0.0, MEDIA)
	_pecas["Tela"].add_child(no)


func _atualizar_painel(delta: float) -> void:
	painel.avancar(delta)
	_tela_ha += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > MEDIA * MEDIA:
		return
	var de_perto: bool = not _moto.remota and not Partida.no_menu and Controles.vista == Controles.Vista.OLHOS
	if de_perto or _tela_ha > PAINEL_DE_LONGE:
		_tela_ha = 0.0
		painel.queue_redraw()
		_tela.render_target_update_mode = SubViewport.UPDATE_ONCE


## Mão e pé levam um instante para chegar, mesmo quando o comando vem de um botão.
func _mover_comandos(delta: float) -> void:
	var trem: TremDeForca = _moto.trem
	gas = move_toward(gas, trem.gas, delta * 7.0)
	freio = move_toward(freio, _moto.freio_dianteiro, delta * 9.0)
	pedal_freio = move_toward(pedal_freio, _moto.freio_traseiro, delta * 9.0)
	if trem.marcha != _marcha:
		toque_cambio = signf(trem.marcha - _marcha)
		_marcha = trem.marcha
	toque_cambio = move_toward(toque_cambio, 0.0, delta * 4.0)
	# No câmbio automático ninguém aperta a manete, mas o piloto tem de apertar: na troca e parado engatado.
	var apertada: float = trem.manete
	if trem.marcha > 0 and not _moto.caido:
		if absf(toque_cambio) > 0.35:
			apertada = 1.0
		elif absf(_moto.velocidade()) < 4.0:
			apertada = maxf(apertada, 1.0 - gas * 2.0 if _moto.remota else 1.0 - trem.acoplamento)
	embreagem = move_toward(embreagem, apertada, delta * 9.0)

	_pecas["Acelerador"].basis = Basis(EIXO_GAS, gas * GIRO_GAS)
	_pecas["ManeteFreio"].rotation.y = -freio * MANETE
	_pecas["ManeteEmbreagem"].rotation.y = embreagem * MANETE
	_pecas["PedalFreio"].rotation.x = -pedal_freio * PEDAL
	_pecas["PedalCambio"].rotation.x = sin(toque_cambio * PI) * PEDAL


## Ponto da manete, no espaço da moto: 0 perto do punho, 1 na ponta.
func manete(lado: String, quanto: float) -> Vector3:
	var nome: String = "ManeteEmbreagem" if lado == "l" else "ManeteFreio"
	return ponto(nome + "Dentro").lerp(ponto(nome + "Fora"), quanto)


## Peça que as motos de grau usam para apoiar a rabeta sem quebrar a lanterna.
func _criar_barra(modelo: Node3D, dados: DadosMoto) -> void:
	var aco: StandardMaterial3D = StandardMaterial3D.new()
	aco.albedo_color = Color(0.45, 0.46, 0.48)
	aco.metallic = 0.8
	aco.roughness = 0.4
	var cubo: Vector3 = Vector3(0, dados.raio_traseiro, dados.entre_eixos / 2.0)
	var ponta: Vector3 = cubo + Vector3(0, BARRA.x, BARRA.y - 0.012)
	var banco: Vector3 = Vector3(0, dados.altura_banco - 0.06, cubo.z + 0.05)
	var lado: Vector3 = Vector3(0.1, 0, 0)
	for ponto_a_ponto: Array in [[ponta - lado, ponta + lado], [ponta - lado, banco - lado], [ponta + lado, banco + lado]]:
		var tubo: CylinderMesh = CylinderMesh.new()
		var ate: Vector3 = (ponto_a_ponto[1] as Vector3) - (ponto_a_ponto[0] as Vector3)
		tubo.top_radius = 0.012
		tubo.bottom_radius = 0.012
		tubo.height = ate.length()
		tubo.radial_segments = 8
		tubo.rings = 1
		tubo.material = aco
		var no: MeshInstance3D = MeshInstance3D.new()
		no.mesh = tubo
		no.position = ((ponto_a_ponto[0] as Vector3) + (ponto_a_ponto[1] as Vector3)) / 2.0
		no.quaternion = Quaternion(Vector3.UP, ate.normalized())
		modelo.add_child(no)
		Qualidade.alcance(no, 0.0, MEDIA)


## Mostra as peças da oficina. O modelo já traz as ponteiras e a turbina; o motor de outra moto vem do modelo dela.
func equipar() -> void:
	var pecas: Dictionary = _moto.pecas
	if is_instance_valid(_outro_motor):
		_outro_motor.free()
	var id: String = _moto.dados.id()
	var doador: String = _moto.dados.id_motor()
	var donos: Dictionary[String, Node3D] = {}
	for nome: String in DO_MOTOR:
		_pecas[nome].visible = doador == id
		donos[nome] = _pecas[nome]
	if doador != id:
		_outro_motor = Node3D.new()
		var modelo: Node3D = (load(PASTA + doador + ".glb") as PackedScene).instantiate() as Node3D
		# Alinhado pelo pinhão, para a corrente continuar reta.
		_outro_motor.position = _pecas["Corrente"].position - (modelo.find_child("Corrente") as Node3D).position
		_outro_motor.position.x = 0.0
		for nome: String in DO_MOTOR:
			var no: MeshInstance3D = modelo.find_child(nome) as MeshInstance3D
			no.owner = null
			no.reparent(_outro_motor, false)
			_separar_materiais(no)
			Qualidade.alcance(no, 0.0, MEDIA)
			donos[nome] = no
		modelo.free()
		_pecas["Motor"].get_parent().add_child(_outro_motor)
	var escape: int = Oficina.opcao(pecas, "escape")
	donos["Ponteira"].visible = donos["Ponteira"].visible and escape == 0
	donos["PonteiraEsportiva"].visible = donos["PonteiraEsportiva"].visible and escape in [1, 2]
	donos["Cano"].visible = donos["Cano"].visible and escape == 3
	donos["Turbo"].visible = donos["Turbo"].visible and Oficina.opcao(pecas, "turbo") > 0
	_pecas["Retrovisor"].visible = Oficina.opcao(pecas, "retrovisor") == 0
	_materiais["Farol"].emission = Oficina.CORES_FAROL[Oficina.opcao(pecas, "farol")]

	var cor_roda: int = Oficina.opcao(pecas, "roda")
	for nome: String in ["RodaDianteira", "RodaTraseira"]:
		var malha: MeshInstance3D = _pecas[nome] as MeshInstance3D
		for i: int in malha.mesh.get_surface_count():
			if malha.mesh.surface_get_material(i).resource_name == "PretoBrilho":
				var tinta: StandardMaterial3D = _materiais["PretoBrilho"]
				if cor_roda > 0:
					tinta = tinta.duplicate() as StandardMaterial3D
					tinta.albedo_color = Oficina.CORES_RODA[cor_roda]
				malha.set_surface_override_material(i, tinta)

	var neon: int = Oficina.opcao(pecas, "neon")
	if _neon == null and neon > 0:
		_neon = OmniLight3D.new()
		_neon.position = Vector3(0, 0.22, 0)
		_neon.omni_range = 1.6
		_neon.light_energy = 3.0
		_neon.distance_fade_enabled = true
		_neon.distance_fade_begin = MEDIA
		add_child(_neon)
	if _neon:
		_neon.visible = neon > 0
		_neon.light_color = Oficina.CORES_NEON[neon]


func pintar() -> void:
	var cor: Color = Catalogo.cor(_moto.dados.id(), _moto.cor)
	_materiais["Pintura"].albedo_color = cor
	for logo: Label3D in _logos:
		logo.modulate = Color(0.95, 0.95, 0.95) if cor.get_luminance() < 0.6 else Color(0.08, 0.08, 0.1)


## O modelo cheio some de longe; no lugar entram as malhas de `ferramentas/gerar_lods.gd`.
func _criar_niveis(modelo: Node3D) -> void:
	var id: String = _moto.dados.id()
	for malha: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		Qualidade.alcance(malha as GeometryInstance3D, 0.0, MEDIA)
	for parte: String in ["Corpo", "Direcao", "RodaDianteira", "RodaTraseira"]:
		var pai: Node3D = modelo if parte == "Corpo" else _pecas[parte]
		pai.add_child(_nivel("%s_%s" % [id, parte], _materiais, MEDIA, LONGE))
	modelo.add_child(_nivel(id + "_longe", _materiais, LONGE, 0.0))


## Uma malha de média ou longa distância. As superfícies usam os materiais de mesmo nome.
static func _nivel(nome: String, materiais: Dictionary[String, StandardMaterial3D], de: float, ate: float) -> MeshInstance3D:
	if "Cores" not in materiais:
		materiais["Cores"] = StandardMaterial3D.new()
		materiais["Cores"].vertex_color_use_as_albedo = true
		materiais["Cores"].vertex_color_is_srgb = true
		materiais["Cores"].roughness = 0.6
		materiais["Cores"].metallic = 0.1
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = load(PASTA_LONGE + nome + ".res") as Mesh
	for i: int in no.mesh.get_surface_count():
		no.set_surface_override_material(i, materiais[(no.mesh as ArrayMesh).surface_get_name(i)])
	Qualidade.alcance(no, de, ate)
	return no


## Onde ficam as mãos e os pés do piloto, no espaço da moto.
func ponto(nome: String) -> Vector3:
	return to_local(_pecas[nome].global_position)


func _physics_process(delta: float) -> void:
	var frente: Moto.Roda = _moto.dianteira
	var tras: Moto.Roda = _moto.traseira
	var trem: TremDeForca = _moto.trem
	# Gira em torno da coluna de direção, que é inclinada pelo caster.
	var pivo: Vector3 = frente.cubo_estendido - frente.eixo_suspensao * _moto.dados.rebaixo
	var giro: Basis = Basis(frente.eixo_suspensao, -_moto.esterco)
	_pecas["Direcao"].transform = Transform3D(giro, pivo - giro * pivo)
	_pecas["Garfo"].position = frente.eixo_suspensao * (frente.compressao + _moto.dados.rebaixo)
	_pecas["RodaDianteira"].rotation.x = -frente.giro
	_pecas["RodaTraseira"].position = tras.cubo_estendido + tras.eixo_suspensao * tras.compressao
	_pecas["RodaTraseira"].rotation.x = -tras.giro
	_pecas["Balanca"].rotation.x = _angulo_balanca(_pecas["RodaTraseira"].position) - _descanso_balanca
	for a: Array in _amortecedores:
		var repouso: Vector3 = a[2]
		var agora: Vector3 = _ate(a[0], a[1])
		var estica: float = agora.length() / repouso.length()
		var direcao: Basis = Basis(Quaternion(Vector3.UP, repouso.normalized()))
		(a[0] as Node3D).basis = Basis(Quaternion(repouso.normalized(), agora.normalized())) \
			* direcao * Basis.from_scale(Vector3(1, estica, 1)) * direcao.inverse()
	_materiais["Corrente"].uv1_offset.x = tras.giro / TAU * ELOS_POR_VOLTA

	_mover_comandos(delta)
	_atualizar_painel(delta)
	_materiais["Farol"].emission_energy_multiplier = 2.5 if trem.ligado else 0.0
	var freando: bool = maxf(_moto.freio_dianteiro, _moto.freio_traseiro) > 0.05
	_materiais["Lanterna"].emission_energy_multiplier = 4.0 if freando else 0.6
	# Caída, a moto liga o alerta.
	_materiais["PiscaE"].emission_enabled = piscou() and (_moto.caido or _moto.seta < 0)
	_materiais["PiscaD"].emission_enabled = piscou() and (_moto.caido or _moto.seta > 0)


static func piscou() -> bool:
	return fmod(Time.get_ticks_msec() / 1000.0, PISCA) < PISCA / 2.0


func _angulo_balanca(cubo: Vector3) -> float:
	var braco: Vector3 = cubo - _pecas["Balanca"].position
	return atan2(-braco.y, braco.z)


func _ate(de: Node3D, ate: Node3D) -> Vector3:
	return to_local(ate.global_position) - to_local(de.global_position)


## Cada moto precisa de materiais próprios: a cor e as luzes mudam.
func _separar_materiais(malha: MeshInstance3D) -> void:
	for i: int in malha.mesh.get_surface_count():
		var original: StandardMaterial3D = malha.mesh.surface_get_material(i) as StandardMaterial3D
		var nome: String = original.resource_name
		if nome not in _materiais:
			_materiais[nome] = original.duplicate() as StandardMaterial3D
		malha.set_surface_override_material(i, _materiais[nome])


func _texto(onde: Node3D, conteudo: String, altura: float, cor: Color) -> Label3D:
	var rotulo: Label3D = Label3D.new()
	rotulo.text = conteudo
	rotulo.font_size = 64
	rotulo.pixel_size = altura / 64.0
	rotulo.outline_size = 0
	rotulo.modulate = cor
	rotulo.double_sided = false
	rotulo.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	rotulo.line_spacing = -18.0
	Qualidade.alcance(rotulo, 0.0, MEDIA)
	onde.add_child(rotulo)
	return rotulo


## Dois elos por repetição: um de placas largas, outro estreito, com os pinos.
func _textura_corrente() -> ImageTexture:
	var imagem: Image = Image.create(64, 32, true, Image.FORMAT_RGB8)
	for x: int in 64:
		for y: int in 32:
			var u: float = fposmod(x / 32.0, 1.0)
			var meia: float = 0.30 + 0.16 * cos(u * TAU)
			var fora: float = absf(y / 31.0 - 0.5)
			var cor: Color = Color(0.33, 0.31, 0.28) if x < 32 else Color(0.22, 0.21, 0.19)
			if fora > meia:
				cor = Color(0.02, 0.02, 0.02)
			elif Vector2(minf(u, 1.0 - u), fora).length() < 0.13:
				cor = Color(0.62, 0.6, 0.56)
			imagem.set_pixel(x, y, cor)
	imagem.generate_mipmaps()
	return ImageTexture.create_from_image(imagem)
