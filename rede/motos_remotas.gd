class_name MotosRemotas
extends Node3D
## Envia a moto do jogador e mostra as dos outros.

const CENA_MOTO: PackedScene = preload("res://motos/moto.tscn")
## Um estado a cada 4 passos de física: 30 por segundo.
const PASSOS_POR_ENVIO: int = 4
const CAMADA_REMOTA: int = 8
## Só vira sólida a esta distância da moto do jogador, para nunca nascer uma dentro da outra.
const DISTANCIA_SOLIDA: float = 3.0
const ALTURA_NOME: float = 2.1


class Remota:
	var moto: Moto
	var nome: Label3D
	var fila: FilaEstados = FilaEstados.new()
	var saltos: int = -1


@export var moto: Moto

var remotas: Dictionary[int, Remota] = {}

var _passo: int = 0
var _meus_saltos: int = -1


func _ready() -> void:
	Rede.mudou.connect(_atualizar)
	Rede.estado_recebido.connect(func(vaga: int, estado: EstadoMoto) -> void:
		if vaga in remotas:
			remotas[vaga].fila.receber(estado, Time.get_ticks_msec()))
	_atualizar()


func _physics_process(delta: float) -> void:
	if not Rede.na_sala():
		return
	_passo += 1
	if _passo % PASSOS_POR_ENVIO == 0:
		Rede.enviar_estado(EstadoMoto.da_moto(moto, Time.get_ticks_msec()))
	var pulei: bool = moto.saltos != _meus_saltos
	_meus_saltos = moto.saltos
	for remota: Remota in remotas.values():
		_mover(remota, delta, pulei)


func _mover(remota: Remota, delta: float, pulei: bool) -> void:
	var estado: EstadoMoto = remota.fila.avancar(delta, Time.get_ticks_msec())
	remota.moto.visible = estado != null
	if estado == null:
		return
	estado.aplicar(remota.moto, delta)
	var pulou: bool = estado.saltos != remota.saltos
	if pulou:
		remota.saltos = estado.saltos
		remota.moto.reset_physics_interpolation()
	if pulei or pulou or not Rede.colisao:
		remota.moto.collision_layer = 0
	elif remota.moto.global_position.distance_to(moto.global_position) > DISTANCIA_SOLIDA:
		remota.moto.collision_layer = CAMADA_REMOTA


## Cria, troca e tira motos conforme a lista da sala.
func _atualizar() -> void:
	for vaga: int in remotas.keys():
		var j: Dictionary = Rede.jogadores.get(vaga, {})
		if j.is_empty() or not j["conectado"] or not Rede.andando or j["moto"] != remotas[vaga].moto.dados.id() \
				or Oficina.abrir(j["moto"], int(j["cor"]) / Controles.CORES_NA_REDE) != remotas[vaga].moto.pecas:
			remotas[vaga].moto.queue_free()
			remotas.erase(vaga)
	if not Rede.andando:
		return
	for vaga: int in Rede.jogadores:
		var j: Dictionary = Rede.jogadores[vaga]
		if vaga == Rede.vaga or not j["conectado"]:
			continue
		if vaga not in remotas:
			remotas[vaga] = _criar(j["moto"], int(j["cor"]) / Controles.CORES_NA_REDE)
		remotas[vaga].nome.text = j["nome"]
		var cor: int = int(j["cor"]) % Controles.CORES_NA_REDE
		if remotas[vaga].moto.cor != cor:
			remotas[vaga].moto.cor = cor


func _criar(id: String, pecas: int) -> Remota:
	var remota: Remota = Remota.new()
	remota.moto = CENA_MOTO.instantiate() as Moto
	remota.moto.pecas = Oficina.abrir(id, pecas)
	remota.moto.dados = Oficina.montar(id, remota.moto.pecas)
	remota.moto.remota = true
	remota.moto.visible = false
	add_child(remota.moto)
	remota.nome = Label3D.new()
	remota.nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	remota.nome.font_size = 48
	remota.nome.pixel_size = 0.005
	remota.nome.outline_size = 14
	remota.nome.position.y = ALTURA_NOME
	remota.nome.visibility_range_end = 90.0
	remota.moto.add_child(remota.nome)
	return remota
