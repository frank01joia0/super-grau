class_name Qualidade
## Opções de vídeo: qualidade, limite de quadros e alcance de cada nível de detalhe.

enum Nivel { BAIXA, MEDIA, ALTA }

const NOMES: Dictionary[Nivel, String] = { Nivel.BAIXA: "baixa", Nivel.MEDIA: "média", Nivel.ALTA: "alta" }
## Limites oferecidos; zero é sem limite.
const QUADROS: Array[int] = [30, 60, 0]
## Multiplica as distâncias em que o detalhe muda.
const ALCANCE: Dictionary[Nivel, float] = { Nivel.BAIXA: 0.55, Nivel.MEDIA: 1.0, Nivel.ALTA: 1.5 }
const PARTICULAS: Dictionary[Nivel, float] = { Nivel.BAIXA: 0.35, Nivel.MEDIA: 0.7, Nivel.ALTA: 1.0 }
const ESCALA_CELULAR: Dictionary[Nivel, float] = { Nivel.BAIXA: 0.55, Nivel.MEDIA: 0.75, Nivel.ALTA: 1.0 }
const ESCALA_PC: Dictionary[Nivel, float] = { Nivel.BAIXA: 0.7, Nivel.MEDIA: 1.0, Nivel.ALTA: 1.0 }
const ALCANCE_SOMBRA: Dictionary[Nivel, float] = { Nivel.BAIXA: 18.0, Nivel.MEDIA: 45.0, Nivel.ALTA: 70.0 }
const GRUPO: StringName = &"alcance"
## Lido pelo Godot antes de abrir o jogo (`project_settings_override`).
const ARQUIVO_MOTOR: String = "user://motor.cfg"


static func aplicar(tela: Viewport, sol: DirectionalLight3D) -> void:
	var nivel: Nivel = Controles.qualidade
	tela.scaling_3d_scale = (ESCALA_CELULAR if OS.has_feature("mobile") else ESCALA_PC)[nivel]
	tela.msaa_3d = Viewport.MSAA_DISABLED if nivel == Nivel.BAIXA else Viewport.MSAA_2X
	tela.mesh_lod_threshold = 4.0 if nivel == Nivel.BAIXA else 1.0
	RenderingServer.directional_shadow_atlas_set_size(1024 if nivel == Nivel.BAIXA else 2048, true)
	if compativel():
		# O OpenGL soma as luzes de outro jeito e a cena sairia clara demais.
		sol.light_energy = 0.75
		tela.find_world_3d().environment.ambient_light_energy = 0.45
	sol.directional_shadow_max_distance = ALCANCE_SOMBRA[nivel]
	Engine.max_fps = Controles.quadros
	for no: Node in tela.get_tree().get_nodes_in_group(GRUPO):
		_ajustar(no as GeometryInstance3D)


## Mostra `no` só entre estas distâncias (m), na qualidade média; `ate` zero é sem fim.
static func alcance(no: GeometryInstance3D, de: float, ate: float) -> void:
	no.set_meta(GRUPO, Vector2(de, ate))
	no.add_to_group(GRUPO)
	_ajustar(no)


static func _ajustar(no: GeometryInstance3D) -> void:
	var faixa: Vector2 = (no.get_meta(GRUPO) as Vector2) * ALCANCE[Controles.qualidade]
	no.visibility_range_begin = faixa.x
	no.visibility_range_end = faixa.y


static func compativel() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## O Vulkan já troca sozinho para o OpenGL quando falta; isto é para o aparelho em que ele falha.
## Vale na próxima vez que o jogo abrir.
static func pedir_compativel(ligado: bool) -> void:
	if not ligado:
		DirAccess.remove_absolute(ARQUIVO_MOTOR)
		return
	var arquivo: ConfigFile = ConfigFile.new()
	for chave: String in ["renderer/rendering_method", "renderer/rendering_method.mobile"]:
		arquivo.set_value("rendering", chave, "gl_compatibility")
	var erro: Error = arquivo.save(ARQUIVO_MOTOR)
	if erro != OK:
		push_warning("Opção de vídeo não foi salva: %s" % error_string(erro))


static func pediu_compativel() -> bool:
	return FileAccess.file_exists(ARQUIVO_MOTOR)
