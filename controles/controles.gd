extends Node
## Ações do jogo, teclas configuráveis, modo de câmbio, ajuda e moto escolhida (autoload `Controles`).
## Cada ação tem uma tecla e uma entrada de controle, guardadas como números simples.

signal modo_alterado
signal ajuda_alterada
signal moto_alterada
signal vista_alterada
signal cor_alterada
signal pecas_alteradas
signal video_alterado

## Como virar na tela de toque.
enum Direcao { ALAVANCA, SETAS, INCLINACAO }

enum Vista { ATRAS, OLHOS, LADO }

## Quantas cores cabem no número da rede.
const CORES_NA_REDE: int = 16
const ARQUIVO: String = "user://controles.cfg"
const NOMES_VISTA: Dictionary[Vista, String] = {
	Vista.ATRAS: "terceira pessoa", Vista.OLHOS: "primeira pessoa", Vista.LADO: "lateral",
}
const NOMES_DIRECAO: Dictionary[Direcao, String] = {
	Direcao.ALAVANCA: "alavanca", Direcao.SETAS: "duas setas", Direcao.INCLINACAO: "inclinar o aparelho",
}
const NOMES: Dictionary[String, String] = {
	"acelerador": "Acelerador",
	"freio_dianteiro": "Freio dianteiro",
	"freio_traseiro": "Freio traseiro",
	"esquerda": "Virar à esquerda",
	"direita": "Virar à direita",
	"corpo_frente": "Corpo à frente",
	"corpo_tras": "Corpo atrás",
	"embreagem": "Embreagem",
	"grau": "Fazer grau",
	"rl": "Fazer RL",
	"re": "Ré com os pés",
	"zerinho": "Borrachão e zerinho",
	"estilo": "Manobra com o corpo",
	"subir_marcha": "Subir marcha",
	"descer_marcha": "Descer marcha",
	"partida": "Partida",
	"modo_cambio": "Modo do câmbio",
	"nivel_ajuda": "Ajuda de equilíbrio",
	"trocar_moto": "Trocar de moto",
	"camera": "Câmera",
	"seta_esquerda": "Seta esquerda",
	"seta_direita": "Seta direita",
	"reiniciar": "Voltar",
	"pausa": "Pausa",
}
const TECLAS_PADRAO: Dictionary[String, int] = {
	"acelerador": KEY_W,
	"freio_dianteiro": KEY_S,
	"freio_traseiro": KEY_SPACE,
	"esquerda": KEY_A,
	"direita": KEY_D,
	"corpo_frente": KEY_UP,
	"corpo_tras": KEY_DOWN,
	"embreagem": KEY_SHIFT,
	"grau": KEY_G,
	"rl": KEY_V,
	"re": KEY_B,
	"zerinho": KEY_N,
	"estilo": KEY_J,
	"subir_marcha": KEY_E,
	"descer_marcha": KEY_Q,
	"partida": KEY_F,
	"modo_cambio": KEY_M,
	"nivel_ajuda": KEY_H,
	"trocar_moto": KEY_T,
	"camera": KEY_C,
	"seta_esquerda": KEY_Z,
	"seta_direita": KEY_X,
	"reiniciar": KEY_R,
	"pausa": KEY_ESCAPE,
}
## Botão: [índice]. Eixo: [índice, sentido].
const CONTROLE_PADRAO: Dictionary[String, Array] = {
	"acelerador": [JOY_AXIS_TRIGGER_RIGHT, 1],
	"freio_dianteiro": [JOY_AXIS_TRIGGER_LEFT, 1],
	"freio_traseiro": [JOY_BUTTON_A],
	"esquerda": [JOY_AXIS_LEFT_X, -1],
	"direita": [JOY_AXIS_LEFT_X, 1],
	"corpo_frente": [JOY_AXIS_LEFT_Y, -1],
	"corpo_tras": [JOY_AXIS_LEFT_Y, 1],
	"embreagem": [JOY_AXIS_RIGHT_Y, 1],
	"grau": [JOY_AXIS_RIGHT_X, -1],
	"rl": [JOY_AXIS_RIGHT_X, 1],
	"re": [JOY_BUTTON_LEFT_STICK],
	"zerinho": [JOY_BUTTON_RIGHT_STICK],
	"estilo": [JOY_AXIS_RIGHT_Y, -1],
	"subir_marcha": [JOY_BUTTON_RIGHT_SHOULDER],
	"descer_marcha": [JOY_BUTTON_LEFT_SHOULDER],
	"partida": [JOY_BUTTON_Y],
	"modo_cambio": [JOY_BUTTON_DPAD_UP],
	"nivel_ajuda": [JOY_BUTTON_DPAD_DOWN],
	"trocar_moto": [JOY_BUTTON_DPAD_RIGHT],
	"camera": [JOY_BUTTON_DPAD_LEFT],
	"seta_esquerda": [JOY_BUTTON_X],
	"seta_direita": [JOY_BUTTON_B],
	"reiniciar": [JOY_BUTTON_BACK],
	"pausa": [JOY_BUTTON_START],
}
## O Godot só dá o nome destas teclas em inglês.
const NOMES_TECLAS: Dictionary[int, String] = {
	KEY_SPACE: "Espaço", KEY_ESCAPE: "Esc", KEY_BACKSPACE: "Apagar",
	KEY_UP: "Seta para cima", KEY_DOWN: "Seta para baixo",
	KEY_LEFT: "Seta para a esquerda", KEY_RIGHT: "Seta para a direita",
}
const NOMES_BOTOES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A / ✕", JOY_BUTTON_B: "B / ○", JOY_BUTTON_DPAD_UP: "Direcional ↑", JOY_BUTTON_DPAD_DOWN: "Direcional ↓",
	JOY_BUTTON_DPAD_RIGHT: "Direcional →", JOY_BUTTON_DPAD_LEFT: "Direcional ←", JOY_BUTTON_X: "X / □", JOY_BUTTON_Y: "Y / △",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "Analógico esq. (apertar)", JOY_BUTTON_RIGHT_STICK: "Analógico dir. (apertar)",
	JOY_BUTTON_LEFT_SHOULDER: "LB / L1", JOY_BUTTON_RIGHT_SHOULDER: "RB / R1",
}
const NOMES_EIXOS: Dictionary[int, String] = {
	JOY_AXIS_LEFT_X: "Analógico esq. X", JOY_AXIS_LEFT_Y: "Analógico esq. Y",
	JOY_AXIS_RIGHT_X: "Analógico dir. X", JOY_AXIS_RIGHT_Y: "Analógico dir. Y",
	JOY_AXIS_TRIGGER_LEFT: "LT / L2", JOY_AXIS_TRIGGER_RIGHT: "RT / R2",
}
## Centro (fração da área livre) e escala de cada peça da tela de toque.
const TOQUE_PADRAO: Dictionary[String, Vector3] = {
	"guidao": Vector3(0.12, 0.8, 1), "embreagem": Vector3(0.05, 0.42, 1), "freio_traseiro": Vector3(0.28, 0.9, 1),
	"acelerador": Vector3(0.95, 0.84, 1), "freio_dianteiro": Vector3(0.83, 0.9, 1),
	"subir_marcha": Vector3(0.96, 0.52, 1), "descer_marcha": Vector3(0.86, 0.6, 1),
	"partida": Vector3(0.5, 0.62, 1), "reiniciar": Vector3(0.13, 0.03, 1), "pausa": Vector3(0.03, 0.03, 1),
	"camera": Vector3(0.235, 0.03, 1),
	"grau": Vector3(0.73, 0.9, 1), "rl": Vector3(0.73, 0.68, 1), "re": Vector3(0.28, 0.68, 1),
	"zerinho": Vector3(0.625, 0.68, 1), "estilo": Vector3(0.385, 0.68, 1),
	"esquerda": Vector3(0.055, 0.86, 1), "direita": Vector3(0.175, 0.86, 1),
	"corpo_tras": Vector3(0.055, 0.63, 1), "corpo_frente": Vector3(0.15, 0.63, 1),
	"seta_esquerda": Vector3(0.03, 0.18, 1), "seta_direita": Vector3(0.1, 0.18, 1),
}

var teclas: Dictionary[String, int] = {}
var controle: Dictionary[String, Array] = {}
var modo_cambio: TremDeForca.Modo = TremDeForca.Modo.AUTOMATICO
var ajuda: Moto.Ajuda = Moto.Ajuda.INICIANTE
var moto: String = Catalogo.ids()[0]
var vista: Vista = Vista.ATRAS
## Moto -> cor escolhida, em Catalogo.CORES.
var cores: Dictionary[String, int] = {}
## Moto -> peças da oficina.
var pecas: Dictionary[String, Dictionary] = {}
var qualidade: Qualidade.Nivel = Qualidade.Nivel.MEDIA if OS.has_feature("mobile") else Qualidade.Nivel.ALTA
## Limite de quadros por segundo; zero é sem limite.
var quadros: int = 60 if OS.has_feature("mobile") else 0
## Multiplayer: nome do jogador e servidor escolhido; vazio é o do jogo, Rede.servidor_do_jogo.
var nome: String = "Piloto"
var servidor: String = ""

var toque: Dictionary[String, Vector3] = TOQUE_PADRAO.duplicate()
var direcao: Direcao = Direcao.ALAVANCA
var vibracao: bool = true
## Vale o último aparelho usado: tela, teclado ou controle.
var usando_toque: bool = OS.has_feature("mobile")

## Tecla e botão da tela só ligam e desligam; gatilho é analógico.
var _em_rampa: bool = true


## Antes do _ready: a cena principal já escolhe a moto salva ao entrar na árvore.
func _enter_tree() -> void:
	for acao: String in NOMES:
		InputMap.add_action(acao, 0.08)
	restaurar_padrao()
	carregar(ARQUIVO)


func _input(evento: InputEvent) -> void:
	if evento is InputEventKey:
		_em_rampa = true
		usando_toque = false
	elif evento is InputEventScreenTouch:
		_em_rampa = true
		usando_toque = true
	elif not _entrada_do_controle(evento).is_empty():
		_em_rampa = false
		usando_toque = false


## Força da ação de 0 a 1. Tecla e toque sobem e descem em rampa.
func ler(acao: String, atual: float, subida: float, descida: float, delta: float) -> float:
	var alvo: float = Input.get_action_strength(acao)
	if not _em_rampa:
		return alvo
	return move_toward(atual, alvo, (subida if alvo > atual else descida) * delta)


func proximo_modo() -> void:
	modo_cambio = TremDeForca.Modo.AUTOMATICO if modo_cambio == TremDeForca.Modo.SEMIAUTOMATICO else TremDeForca.Modo.SEMIAUTOMATICO
	salvar_opcoes()
	modo_alterado.emit()


func proxima_ajuda() -> void:
	ajuda = ((ajuda + 1) % Moto.Ajuda.size()) as Moto.Ajuda
	salvar_opcoes()
	ajuda_alterada.emit()


func proxima_vista() -> void:
	vista = ((vista + 1) % Vista.size()) as Vista
	salvar_opcoes()
	vista_alterada.emit()


func proxima_qualidade() -> void:
	qualidade = ((qualidade + 1) % Qualidade.Nivel.size()) as Qualidade.Nivel
	salvar_opcoes()
	video_alterado.emit()


func proximo_limite() -> void:
	quadros = Qualidade.QUADROS[(Qualidade.QUADROS.find(quadros) + 1) % Qualidade.QUADROS.size()]
	salvar_opcoes()
	video_alterado.emit()


func cor() -> int:
	return cores.get(moto, 0)


## Cor e peças em um número só, como viaja pela rede. Um servidor antigo só entende a cor.
func pintura() -> int:
	return cor() + CORES_NA_REDE * Oficina.fechar(pecas.get(moto, {}))


func mudar_pecas(novas: Dictionary) -> void:
	pecas[moto] = Oficina.limpar(moto, novas)
	salvar_opcoes()
	pecas_alteradas.emit()


func mudar_cor(nova: int) -> void:
	cores[moto] = nova
	salvar_opcoes()
	cor_alterada.emit()


func proxima_moto(passo: int = 1) -> void:
	var ids: Array[String] = Catalogo.ids()
	moto = ids[posmod(ids.find(moto) + passo, ids.size())]
	salvar_opcoes()
	moto_alterada.emit()


## Troca o lugar dos dois freios na tela.
func inverter_freios() -> void:
	var antes: Vector3 = toque["freio_dianteiro"]
	toque["freio_dianteiro"] = toque["freio_traseiro"]
	toque["freio_traseiro"] = antes


func salvar_opcoes() -> void:
	var erro: Error = salvar()
	if erro != OK:
		push_warning("Opção não foi salva: %s" % error_string(erro))


func restaurar_padrao() -> void:
	teclas = TECLAS_PADRAO.duplicate()
	controle = CONTROLE_PADRAO.duplicate()
	_aplicar()


## Troca a tecla ou o botão da ação. Se já era de outra ação, as duas trocam entre si.
## Devolve false se o evento não serve.
func redefinir(acao: String, evento: InputEvent) -> bool:
	var tecla: InputEventKey = evento as InputEventKey
	if tecla:
		var outra: Variant = teclas.find_key(int(tecla.physical_keycode))
		if outra != null:
			teclas[outra as String] = teclas[acao]
		teclas[acao] = tecla.physical_keycode
	else:
		var entrada: Array = _entrada_do_controle(evento)
		if entrada.is_empty():
			return false
		var outra: Variant = controle.find_key(entrada)
		if outra != null:
			controle[outra as String] = controle[acao]
		controle[acao] = entrada
	_aplicar()
	return true


func nome_tecla(acao: String) -> String:
	var tecla: int = teclas[acao]
	if tecla in NOMES_TECLAS:
		return NOMES_TECLAS[tecla]
	# Celular e modo sem tela não sabem o desenho do teclado.
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(tecla)
	return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(tecla as Key))


## Nome da entrada no aparelho que o jogador está usando.
func nome_entrada(acao: String) -> String:
	if usando_toque:
		return Toque.PECAS[acao][2]
	return nome_tecla(acao) if _em_rampa else nome_controle(acao)


func nome_controle(acao: String) -> String:
	var entrada: Array = controle[acao]
	var indice: int = entrada[0]
	if entrada.size() == 1:
		return NOMES_BOTOES.get(indice, "Botão %d" % indice)
	var nome: String = NOMES_EIXOS.get(indice, "Eixo %d" % indice)
	if indice in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return nome
	return nome + (" +" if int(entrada[1]) > 0 else " −")


func salvar(caminho: String = ARQUIVO) -> Error:
	var arquivo: ConfigFile = ConfigFile.new()
	for acao: String in NOMES:
		arquivo.set_value("teclas", acao, teclas[acao])
		arquivo.set_value("controle", acao, controle[acao])
	arquivo.set_value("opcoes", "modo_cambio", modo_cambio)
	arquivo.set_value("opcoes", "ajuda", ajuda)
	arquivo.set_value("opcoes", "moto", moto)
	arquivo.set_value("opcoes", "vista", vista)
	arquivo.set_value("video", "qualidade", qualidade)
	arquivo.set_value("video", "quadros", quadros)
	for id: String in cores:
		arquivo.set_value("cores", id, cores[id])
	for id: String in pecas:
		arquivo.set_value("pecas", id, pecas[id])
	arquivo.set_value("opcoes", "nome", nome)
	arquivo.set_value("opcoes", "servidor", servidor)
	arquivo.set_value("opcoes", "direcao", direcao)
	arquivo.set_value("opcoes", "vibracao", vibracao)
	for peca: String in TOQUE_PADRAO:
		arquivo.set_value("toque", peca, toque[peca])
	return arquivo.save(caminho)


func carregar(caminho: String) -> void:
	var arquivo: ConfigFile = ConfigFile.new()
	if arquivo.load(caminho) != OK:
		return
	for acao: String in NOMES:
		var tecla: Variant = _lido(arquivo, "teclas", acao)
		if tecla is int:
			teclas[acao] = tecla
		var entrada: Variant = _lido(arquivo, "controle", acao)
		if entrada is Array and _entrada_valida(entrada as Array):
			controle[acao] = entrada
	var modo: Variant = _lido(arquivo, "opcoes", "modo_cambio")
	if modo is int and TremDeForca.NOMES_MODO.has(modo):
		modo_cambio = modo as TremDeForca.Modo
	var nivel: Variant = _lido(arquivo, "opcoes", "ajuda")
	if nivel is int and Moto.NOMES_AJUDA.has(nivel):
		ajuda = nivel as Moto.Ajuda
	var id: Variant = _lido(arquivo, "opcoes", "moto")
	if id is String and id in Catalogo.ids():
		moto = id
	var olhar: Variant = _lido(arquivo, "opcoes", "vista")
	if olhar is int and NOMES_VISTA.has(olhar):
		vista = olhar as Vista
	var nivel_video: Variant = _lido(arquivo, "video", "qualidade")
	if nivel_video is int and Qualidade.NOMES.has(nivel_video):
		qualidade = nivel_video as Qualidade.Nivel
	var limite: Variant = _lido(arquivo, "video", "quadros")
	if limite is int and limite in Qualidade.QUADROS:
		quadros = limite
	for id_cor: String in Catalogo.ids():
		var escolhida: Variant = _lido(arquivo, "cores", id_cor)
		if escolhida is int and escolhida in range(Catalogo.CORES.size()):
			cores[id_cor] = escolhida
		var montada: Variant = _lido(arquivo, "pecas", id_cor)
		if montada is Dictionary:
			pecas[id_cor] = Oficina.limpar(id_cor, montada as Dictionary)
	nome = Salas.limpar_nome(str(arquivo.get_value("opcoes", "nome", nome)))
	servidor = str(arquivo.get_value("opcoes", "servidor", servidor))
	var virar: Variant = _lido(arquivo, "opcoes", "direcao")
	if virar is int and NOMES_DIRECAO.has(virar):
		direcao = virar as Direcao
	elif arquivo.get_value("opcoes", "por_inclinacao", false) == true:
		# Até a versão 1.1.
		direcao = Direcao.INCLINACAO
	vibracao = arquivo.get_value("opcoes", "vibracao", true) == true
	for peca: String in TOQUE_PADRAO:
		var ajuste: Variant = _lido(arquivo, "toque", peca)
		if ajuste is Vector3 and (ajuste as Vector3).is_finite():
			toque[peca] = (ajuste as Vector3).clamp(Vector3(0, 0, Toque.ESCALA_MIN), Vector3(1, 1, Toque.ESCALA_MAX))
	_aplicar()


## null se a chave não existe: o arquivo pode ser de uma versão antiga.
func _lido(arquivo: ConfigFile, secao: String, chave: String) -> Variant:
	return arquivo.get_value(secao, chave) if arquivo.has_section_key(secao, chave) else null


func _entrada_valida(entrada: Array) -> bool:
	return entrada.size() in [1, 2] and entrada.all(func(n: Variant) -> bool: return n is int)


func _entrada_do_controle(evento: InputEvent) -> Array:
	if evento is InputEventJoypadButton:
		return [int((evento as InputEventJoypadButton).button_index)]
	if evento is InputEventJoypadMotion:
		var eixo: InputEventJoypadMotion = evento
		if absf(eixo.axis_value) > 0.6:
			return [int(eixo.axis), int(signf(eixo.axis_value))]
	return []


func _aplicar() -> void:
	for acao: String in NOMES:
		InputMap.action_erase_events(acao)
		var tecla: InputEventKey = InputEventKey.new()
		tecla.physical_keycode = teclas[acao] as Key
		InputMap.action_add_event(acao, tecla)
		var entrada: Array = controle[acao]
		if entrada.size() == 1:
			var botao: InputEventJoypadButton = InputEventJoypadButton.new()
			botao.device = -1
			botao.button_index = int(entrada[0]) as JoyButton
			InputMap.action_add_event(acao, botao)
		else:
			var eixo: InputEventJoypadMotion = InputEventJoypadMotion.new()
			eixo.device = -1
			eixo.axis = int(entrada[0]) as JoyAxis
			eixo.axis_value = float(entrada[1])
			InputMap.action_add_event(acao, eixo)
