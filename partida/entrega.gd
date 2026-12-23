class_name Entrega
extends RefCounted
## Um pedido: pegar na loja, levar ao cliente antes do prazo. Sem nós, para testar a regra sozinha.

enum Evento { NADA, PEGOU, ENTREGOU, ATRASOU }

const RAIO: float = 5.0
## É preciso parar (m/s) para pegar e para entregar.
const VELOCIDADE_PARADA: float = 2.0
const VELOCIDADE_MEDIA: float = 11.0
const FOLGA_PRAZO: float = 20.0
const PERDA_QUEDA: float = 0.25
const PONTOS_POR_REAL: float = 60.0
## Lojas que não mandam nada para a casa de ninguém.
const NAO_ENTREGAM: Array[String] = ["OFICINA", "SALÃO", "BORRACHARIA"]
const CLIENTES: Array[Array] = [
	["Rua de baixo", Vector2(-150, 65)], ["Rua da praça", Vector2(-80, 135)], ["Rua do posto", Vector2(80, 65)],
	["Rua de cima", Vector2(150, 205)], ["Travessa da entrada", Vector2(-115, 30)], ["Rua do campinho", Vector2(115, 170)],
	["Fim da cidade", Vector2(-40, 240)], ["Vila Nascente", Vector2(360, 240)], ["Vila Poente", Vector2(-360, 240)],
	["Posto da rodovia", Vector2(3, 474)], ["Sítio da estrada de terra", Vector2(-120, -110)], ["Área de manobras", Vector2(24, -119)],
	["Obra na rodovia", Vector2(515, -100)], ["Fazenda do fim da avenida", Vector2(3, -600)],
]

var loja: String
var de: Vector3
var cliente: String
var ate: Vector3
var valor: int
## Segundos para entregar, contados de quando pega.
var prazo: float
var faltam: float
var levando: bool = false
var quedas: int = 0
var pontos: int = 0


## `lojas`: [nome, lugar na rua]. Nunca repete o cliente anterior.
static func sortear(lojas: Array[Array], anterior: String = "") -> Entrega:
	var servem: Array[Array] = lojas.filter(func(l: Array) -> bool:
		return not NAO_ENTREGAM.any(func(nome: String) -> bool: return (l[0] as String).begins_with(nome)))
	var destinos: Array[Array] = CLIENTES.filter(func(c: Array) -> bool: return c[0] != anterior)
	return Entrega.new(servem.pick_random(), destinos.pick_random())


func _init(de_onde: Array, para: Array) -> void:
	loja = de_onde[0]
	de = de_onde[1]
	cliente = para[0]
	ate = Vector3((para[1] as Vector2).x, 0.05, (para[1] as Vector2).y)
	# As ruas são em grade: a distância é a dos dois lados somados.
	var metros: float = absf(ate.x - de.x) + absf(ate.z - de.z)
	prazo = FOLGA_PRAZO + metros / VELOCIDADE_MEDIA
	faltam = prazo
	valor = roundi(8.0 + metros * 0.02)


func alvo() -> Vector3:
	return ate if levando else de


## Manobras no caminho viram gorjeta, no máximo o valor do pedido.
func gorjeta() -> int:
	return mini(floori(pontos / PONTOS_POR_REAL), valor)


func total() -> int:
	return roundi(valor * maxf(1.0 - quedas * PERDA_QUEDA, 0.25)) + gorjeta()


func avancar(passo: float, onde: Vector3, v: float) -> Evento:
	var chegou: bool = Vector2(onde.x - alvo().x, onde.z - alvo().z).length() < RAIO and v < VELOCIDADE_PARADA
	if not levando:
		levando = chegou
		return Evento.PEGOU if chegou else Evento.NADA
	if chegou:
		return Evento.ENTREGOU
	faltam -= passo
	return Evento.ATRASOU if faltam <= 0.0 else Evento.NADA
