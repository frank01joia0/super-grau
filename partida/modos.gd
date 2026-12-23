class_name Modos
## Regras dos modos de jogo, sem nós: valem no aparelho e no servidor.

enum Modo { LIVRE, TREINO, CORRIDA, MANOBRAS, TUTORIAL, ENTREGAS }

const NOMES: Dictionary[Modo, String] = {
	Modo.LIVRE: "Passeio livre",
	Modo.TREINO: "Treino de grau e RL",
	Modo.CORRIDA: "Corrida",
	Modo.MANOBRAS: "Disputa de manobras",
	Modo.TUTORIAL: "Tutorial",
	Modo.ENTREGAS: "Entregas",
}
const EM_SALA: Array[Modo] = [Modo.LIVRE, Modo.CORRIDA, Modo.MANOBRAS]
## Segundos entre a largada e o sinal verde.
const CONTAGEM: float = 3.5
const DURACAO_MANOBRAS: float = 120.0
## Depois do primeiro a chegar, os outros têm este tempo.
const ESPERA_CHEGADA: float = 45.0
const DURACAO_MAX: float = 600.0
const RAIO_PORTAO: float = 9.0
## Distância entre as motos na largada em grupo.
const FILA_LARGADA: Vector2 = Vector2(2.4, 3.5)
## Começo do corredor marcado da área de manobras.
const PATIO: Vector3 = Vector3(94, 0.05, -66)

## Desce a avenida, volta pela estrada de terra e chega na entrada da cidade.
static var PORTOES: Array[Vector3] = _montar_portoes()


static func _montar_portoes() -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for z: float in [130.0, 20.0, -100.0, -220.0, -340.0, -425.0]:
		lista.append(Vector3(0, 0.05, z))
	for i: int in range(Cidade.ESTRADA.size() - 2, 0, -1):
		lista.append(Vector3(Cidade.ESTRADA[i].x, 0.05, Cidade.ESTRADA[i].y))
	for z: float in [-5.0, 50.0, 110.0]:
		lista.append(Vector3(0, 0.05, z))
	return lista


static func tem_contagem(modo: Modo) -> bool:
	return modo == Modo.CORRIDA or modo == Modo.MANOBRAS


## Duas motos por fila, uma atrás da outra.
static func lugar_na_fila(vaga: int) -> Vector3:
	return Vector3((vaga % 2 - 0.5) * FILA_LARGADA.x, 0, floorf(vaga / 2.0) * FILA_LARGADA.y)


## Onde a moto começa. `vaga` menor que zero é quem joga sozinho.
static func largada(modo: Modo, vaga: int = -1) -> Transform3D:
	var onde: Vector3 = PATIO if modo in [Modo.TREINO, Modo.MANOBRAS] else Cidade.LARGADA
	return Transform3D(Basis.IDENTITY, onde + (lugar_na_fila(vaga) if vaga >= 0 else Vector3.ZERO))


## Onde o botão de voltar põe a moto: no último portão da corrida, ou na largada.
static func volta(modo: Modo, vaga: int, portao: int) -> Transform3D:
	if modo != Modo.CORRIDA or portao <= 0:
		return largada(modo, vaga)
	var onde: Vector3 = PORTOES[mini(portao, PORTOES.size()) - 1]
	var rumo: Vector3 = PORTOES[portao] - onde if portao < PORTOES.size() else Vector3.BACK
	return Transform3D(Basis.looking_at(rumo), onde)


## O caminho de `de` até `ate` passou pelo portão?
static func cruzou(portao: int, de: Vector3, ate: Vector3) -> bool:
	if portao >= PORTOES.size():
		return false
	var p: Vector2 = Vector2(PORTOES[portao].x, PORTOES[portao].z)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(de.x, de.z), Vector2(ate.x, ate.z))) < RAIO_PORTAO


## Do primeiro ao último. Cada jogador: { portao, tempo, pontos, ... }; tempo 0 é quem não chegou.
static func classificar(modo: Modo, jogadores: Array[Dictionary]) -> Array[Dictionary]:
	var lista: Array[Dictionary] = jogadores.duplicate()
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if modo != Modo.CORRIDA:
			return a["pontos"] > b["pontos"]
		if a["tempo"] > 0 and b["tempo"] > 0:
			return a["tempo"] < b["tempo"]
		return a["tempo"] > 0 if a["tempo"] > 0 or b["tempo"] > 0 else a["portao"] > b["portao"])
	return lista


static func relogio(segundos: float) -> String:
	var decimos: int = floori(maxf(segundos, 0.0) * 10.0)
	@warning_ignore("integer_division")
	return "%d:%02d,%d" % [decimos / 600, decimos / 10 % 60, decimos % 10]
