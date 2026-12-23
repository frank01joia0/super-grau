extends CanvasLayer
## Fim da corrida, da disputa ou do tutorial.

signal de_novo
signal menu_pedido
signal sala_pedida

@export var partida: Partida

@onready var _titulo: Label = %Titulo
@onready var _linhas: Label = %Linhas
@onready var _repetir: Button = %Repetir
@onready var _menu: Button = %Menu


func _ready() -> void:
	hide()
	partida.acabou.connect(_mostrar)
	partida.comecou.connect(hide)
	Rede.mudou.connect(func() -> void:
		if visible:
			_mostrar_botoes())
	_repetir.pressed.connect(de_novo.emit)
	_menu.pressed.connect(func() -> void:
		if partida.em_sala():
			sala_pedida.emit()
		else:
			menu_pedido.emit())


func _mostrar() -> void:
	show()
	var linhas: PackedStringArray = []
	var id: String = partida.moto.dados.id()
	_titulo.text = { Modos.Modo.CORRIDA: "Chegada!", Modos.Modo.MANOBRAS: "Tempo esgotado!" }.get(Partida.modo, "Tutorial completo!")
	if partida.em_sala():
		var lista: Array[Dictionary] = Modos.classificar(Partida.modo, Rede.jogadores.values())
		for i: int in lista.size():
			linhas.append("%dº   %s   %s" % [i + 1, lista[i]["nome"], marca(Partida.modo, lista[i])])
	elif Partida.modo == Modos.Modo.CORRIDA:
		linhas = ["Seu tempo: %s" % Modos.relogio(partida.tempo), "Melhor com esta moto: %s" % Modos.relogio(Recordes.ler("corrida", id))]
	elif Partida.modo == Modos.Modo.MANOBRAS:
		linhas = ["%d pontos" % partida.moto.pontuacao.total, "Melhor com esta moto: %d" % roundi(Recordes.ler("manobras", id))]
	else:
		linhas = ["Você já sabe usar a embreagem, dar grau e fazer RL.", "No treino há oito metas para ir além."]
	if partida.recorde_novo:
		linhas.append("Recorde novo!")
	_linhas.text = "\n".join(linhas)
	_mostrar_botoes()
	(_menu if _repetir.disabled else _repetir).grab_focus()


## Resultado de um jogador da sala, em texto.
static func marca(modo: Modos.Modo, j: Dictionary) -> String:
	if modo != Modos.Modo.CORRIDA:
		return "%d" % j["pontos"]
	return Modos.relogio(j["tempo"] / 1000.0) if j["tempo"] > 0 else "%d/%d" % [j["portao"], Modos.PORTOES.size()]


func _mostrar_botoes() -> void:
	var sala: bool = partida.em_sala()
	_repetir.disabled = sala and not Rede.sou_dono()
	_repetir.text = "Só o dono recomeça" if _repetir.disabled else ("Ir para o treino" if Partida.modo == Modos.Modo.TUTORIAL else "De novo")
	_menu.text = "Sala" if sala else "Menu inicial"
