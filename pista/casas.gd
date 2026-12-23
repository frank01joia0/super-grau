class_name Casas
extends RefCounted
## Desenha construções em um lote. Espaço do lote: rua em +Z, x ao longo da calçada,
## origem no meio da frente. `grosso` é visto de longe; `fino` só de perto.

const PAREDES: Array[Color] = [
	Color(0.93, 0.89, 0.78), Color(0.95, 0.83, 0.5), Color(0.62, 0.8, 0.84), Color(0.93, 0.68, 0.55), Color(0.72, 0.84, 0.66),
	Color(0.96, 0.95, 0.92), Color(0.86, 0.6, 0.42), Color(0.66, 0.72, 0.9), Color(0.94, 0.75, 0.78), Color(0.8, 0.77, 0.7),
]
const ESQUADRIAS: Array[Color] = [
	Color(0.93, 0.93, 0.9), Color(0.1, 0.32, 0.55), Color(0.12, 0.4, 0.25), Color(0.36, 0.2, 0.1), Color(0.5, 0.1, 0.08),
]
const PORTOES: Array[Color] = [Color(0.85, 0.85, 0.83), Color(0.2, 0.2, 0.22), Color(0.35, 0.2, 0.12), Color(0.15, 0.3, 0.2)]
const LOJAS: Array[String] = [
	"PADARIA PÃO DE MINAS", "MERCADINHO SÃO JOSÉ", "OFICINA DO ZÉ · MOTOS", "FARMÁCIA CENTRAL", "BAR DO TONHO",
	"LANCHONETE DA PRAÇA", "AÇOUGUE BOI BOM", "SALÃO DA CIDA", "CASA DE RAÇÃO", "SORVETERIA GELADINHO", "BORRACHARIA 24H", "PAPELARIA ESCOLAR",
]
const VIDRO: Color = Color(0.16, 0.2, 0.24)
const CONCRETO: Color = Color(0.7, 0.69, 0.66)

var grosso: Construtor = Construtor.new()
var fino: Construtor = Construtor.new()
## Caixas de colisão no espaço do mapa: [Transform3D, Vector3 tamanho].
var colisoes: Array[Array] = []
## Letreiros: [Transform3D, texto, altura, cor].
var letreiros: Array[Array] = []
## [nome, porta (Transform3D), com +Z para a rua].
var lojas: Array[Array] = []

var _sorte: RandomNumberGenerator
var _loja: int = 0


func _init(sorte: RandomNumberGenerator) -> void:
	_sorte = sorte


func no_lote(lote: Transform3D) -> void:
	grosso.base = lote
	fino.base = lote


func casa(largura: float, fundo: float) -> void:
	match _sorte.randi_range(0, 9):
		0, 1, 2, 3: _terrea(largura, fundo)
		4, 5: _na_calcada(largura, fundo)
		6, 7: _sobrado(largura, fundo)
		8: _tijolo(largura, fundo)
		9: comercio(largura, fundo)


## Casa recuada, com muro, portão e varanda.
func _terrea(largura: float, fundo: float) -> void:
	var cor: Color = _uma(PAREDES)
	var esq: Color = _uma(ESQUADRIAS)
	var w: float = largura - _sorte.randf_range(1.2, 2.6)
	var d: float = _sorte.randf_range(9.0, 12.0)
	var recuo: float = _sorte.randf_range(3.2, 5.0)
	var lado: float = 1.0 if _sorte.randf() < 0.5 else -1.0
	var x: float = (largura - w) / 2.0 * lado * 0.9
	_corpo(&"reboco", Vector3(x, 0, -recuo - d / 2.0), Vector3(w, 3.0, d), cor)
	grosso.caixa(&"liso", Vector3(x, 0, -recuo - d / 2.0), Vector3(w + 0.05, 0.5, d + 0.05), cor.darkened(0.35), false)
	grosso.duas_aguas(Vector3(x, 3.0, -recuo - d / 2.0), w, d, d * 0.2, 0.6, &"reboco", cor)
	# Varanda na metade da frente.
	var xv: float = x - w * 0.22 * lado
	var wv: float = w * 0.5
	grosso.quad(&"telha", Vector3(xv - wv / 2.0, 2.85, -recuo - 0.1), Vector3(xv + wv / 2.0, 2.85, -recuo - 0.1),
		Vector3(xv + wv / 2.0, 2.4, -recuo + 2.0), Vector3(xv - wv / 2.0, 2.4, -recuo + 2.0))
	grosso.caixa(&"calcada", Vector3(xv, 0, -recuo + 1.0), Vector3(wv, 0.12, 2.0))
	for s: float in [-1.0, 1.0]:
		grosso.caixa(&"reboco", Vector3(xv + s * (wv / 2.0 - 0.15), 0, -recuo + 1.8), Vector3(0.22, 2.42, 0.22), Color(0.95, 0.95, 0.93))
	_porta(Vector3(xv - wv * 0.22, 0.12, -recuo), esq)
	_janela(Vector3(xv + wv * 0.2, 1.0, -recuo), Vector2(1.3, 1.15), esq, true)
	_janela(Vector3(x + w * 0.27 * lado, 1.0, -recuo), Vector2(1.5, 1.2), esq, true)
	_janelas_laterais(x, w, -recuo, d, 1.1, esq)
	_muro(largura, _sorte.randf_range(0.9, 2.2), cor.lerp(Color.WHITE, 0.3), lado)
	_divisas(largura, fundo)
	if _sorte.randf() < 0.6:
		_caixa_dagua(Vector3(x - w * 0.2, 3.0 + d * 0.2 * 0.5, -recuo - d * 0.72))
	_antena(Vector3(x + w * 0.3, 3.0 + d * 0.2, -recuo - d / 2.0))


## Casa antiga, com a parede na calçada e portas coloridas.
func _na_calcada(largura: float, fundo: float) -> void:
	var cor: Color = _uma(PAREDES)
	var esq: Color = ESQUADRIAS[_sorte.randi_range(1, 4)]
	var w: float = largura - 0.1
	var d: float = _sorte.randf_range(10.0, 13.0)
	var h: float = _sorte.randf_range(3.4, 3.9)
	_corpo(&"reboco", Vector3(0, 0, -d / 2.0 - 0.1), Vector3(w, h, d), cor)
	grosso.caixa(&"liso", Vector3(0, 0, -d / 2.0 - 0.1), Vector3(w + 0.04, 0.7, d + 0.04), esq.lerp(cor, 0.35), false)
	grosso.caixa(&"reboco", Vector3(0, h - 0.25, -0.1), Vector3(w, 0.25, 0.3), Color(0.97, 0.97, 0.95))
	for s: float in [-1.0, 1.0]:
		grosso.caixa(&"reboco", Vector3(s * (w / 2.0 - 0.17), 0, -0.1), Vector3(0.34, h, 0.12), Color(0.97, 0.97, 0.95))
	grosso.duas_aguas(Vector3(0, h, -d / 2.0 - 0.1), w, d, d * 0.22, 0.45, &"reboco", cor)
	var vaos: int = maxi(int(w / 2.3), 2)
	var porta: int = _sorte.randi_range(0, vaos - 1)
	for i: int in vaos:
		var x: float = -w / 2.0 + w * (i + 0.5) / vaos
		if i == porta:
			_porta(Vector3(x, 0.05, -0.1), esq, 2.5)
		else:
			_janela(Vector3(x, 1.05, -0.1), Vector2(1.05, 1.5), esq, false)
	_divisas(largura, fundo)


func _sobrado(largura: float, fundo: float) -> void:
	var cor: Color = _uma(PAREDES)
	var esq: Color = _uma(ESQUADRIAS)
	var w: float = largura - 1.4
	var d: float = _sorte.randf_range(9.0, 11.5)
	var recuo: float = 3.6
	_corpo(&"reboco", Vector3(-0.5, 0, -recuo - d / 2.0), Vector3(w, 6.0, d), cor)
	grosso.caixa(&"reboco", Vector3(-0.5, 2.9, -recuo - d / 2.0), Vector3(w + 0.16, 0.22, d + 0.16), Color(0.95, 0.95, 0.93))
	# Sacada com guarda-corpo.
	grosso.caixa(&"calcada", Vector3(-0.5, 2.9, -recuo + 0.65), Vector3(w * 0.62, 0.16, 1.3))
	var ws: float = w * 0.62
	for i: int in int(ws / 0.16):
		fino.caixa(&"liso", Vector3(-0.5 - ws / 2.0 + i * 0.16 + 0.05, 3.06, -recuo + 1.25), Vector3(0.025, 0.9, 0.025), esq, false)
	grosso.caixa(&"liso", Vector3(-0.5, 3.96, -recuo + 1.25), Vector3(ws, 0.06, 0.06), esq)
	for y: float in [0.05, 3.1]:
		_porta(Vector3(-0.5 - w * 0.12, y, -recuo), esq)
	_janela(Vector3(-0.5 + w * 0.18, 4.0, -recuo), Vector2(1.4, 1.2), esq, false)
	_portao_garagem(Vector3(-0.5 + w * 0.24, 0, -recuo + 0.02), Vector2(2.7, 2.35), _uma(PORTOES))
	_janelas_laterais(-0.5, w, -recuo, d, 1.1, esq)
	_janelas_laterais(-0.5, w, -recuo, d, 4.1, esq)
	if _sorte.randf() < 0.5:
		grosso.duas_aguas(Vector3(-0.5, 6.0, -recuo - d / 2.0), w, d, 1.7, 0.6, &"reboco", cor)
	else:
		grosso.caixa(&"reboco", Vector3(-0.5, 6.0, -recuo - d / 2.0), Vector3(w + 0.2, 0.55, d + 0.2), cor.lightened(0.2))
		_caixa_dagua(Vector3(-0.5, 6.55, -recuo - d * 0.7))
	_muro(largura, 1.9, cor.lerp(Color.WHITE, 0.4), 1.0)
	_divisas(largura, fundo)


## Casa em obra: tijolo aparente, laje e vergalhões.
func _tijolo(largura: float, fundo: float) -> void:
	var w: float = largura - 1.6
	var d: float = 9.0
	var recuo: float = 2.2
	var andares: int = _sorte.randi_range(1, 2)
	for a: int in andares:
		var y: float = a * 2.95
		if a == 0:
			_corpo(&"tijolo", Vector3(-0.6, 0, -recuo - d / 2.0), Vector3(w, 2.95 * andares, d), Color.WHITE)
		grosso.caixa(&"liso", Vector3(-0.6, y + 2.75, -recuo - d / 2.0), Vector3(w + 0.12, 0.2, d + 0.12), CONCRETO)
		for x: float in [-w / 2.0 + 0.1, 0.0, w / 2.0 - 0.1]:
			grosso.caixa(&"liso", Vector3(-0.6 + x, y, -recuo + 0.01), Vector3(0.2, 2.75, 0.05), CONCRETO)
		_janela(Vector3(-0.6 - w * 0.25, y + 1.0, -recuo), Vector2(1.3, 1.1), Color(0.75, 0.76, 0.78), a == 0)
		if a == 0:
			_porta(Vector3(-0.6 + w * 0.22, 0.05, -recuo), Color(0.45, 0.28, 0.16))
		else:
			_janela(Vector3(-0.6 + w * 0.25, y + 1.0, -recuo), Vector2(1.3, 1.1), Color(0.75, 0.76, 0.78), false)
	var topo: float = andares * 2.95
	for x: float in [-w / 2.0 + 0.2, w / 2.0 - 0.2]:
		for z: float in [-recuo - 0.2, -recuo - d + 0.2]:
			for k: Vector2 in [Vector2(-0.05, -0.05), Vector2(0.05, 0.05), Vector2(0.05, -0.05)]:
				fino.caixa(&"liso", Vector3(-0.6 + x + k.x, topo, z + k.y), Vector3(0.018, 0.9, 0.018), Color(0.4, 0.2, 0.12), false)
	_caixa_dagua(Vector3(-0.6, topo, -recuo - d * 0.65))
	_muro(largura, 1.4, Color(0.75, 0.73, 0.7), 1.0)
	_divisas(largura, fundo)


func comercio(largura: float, fundo: float) -> void:
	var cor: Color = _uma(PAREDES)
	var faixa: Color = [Color(0.75, 0.12, 0.1), Color(0.1, 0.3, 0.6), Color(0.1, 0.45, 0.25), Color(0.9, 0.6, 0.05)][_sorte.randi_range(0, 3)]
	var w: float = largura - 0.1
	var d: float = 13.0
	var h: float = _sorte.randf_range(4.3, 5.0)
	_corpo(&"reboco", Vector3(0, 0, -d / 2.0 - 0.1), Vector3(w, h, d), cor)
	# Platibanda com o letreiro.
	grosso.caixa(&"liso", Vector3(0, h - 1.5, -0.02), Vector3(w * 0.96, 1.05, 0.16), faixa)
	letreiros.append([grosso.base * Transform3D(Basis.IDENTITY, Vector3(0, h - 0.97, 0.075)), LOJAS[_loja % LOJAS.size()], minf(0.5, w * 0.92 / 12.0), Color.WHITE])
	lojas.append([LOJAS[_loja % LOJAS.size()], grosso.base])
	_loja += 1
	# Toldo listrado.
	var listras: int = int(w * 0.9 / 0.5)
	for i: int in listras:
		var x0: float = -listras * 0.25 + i * 0.5
		var c: Color = faixa if i % 2 == 0 else Color(0.95, 0.95, 0.93)
		grosso.quad(&"liso", Vector3(x0, h - 1.55, 0), Vector3(x0 + 0.5, h - 1.55, 0), Vector3(x0 + 0.5, h - 1.95, 1.3), Vector3(x0, h - 1.95, 1.3), c)
		grosso.quad(&"liso", Vector3(x0, h - 1.95, 1.3), Vector3(x0 + 0.5, h - 1.95, 1.3), Vector3(x0 + 0.5, h - 2.15, 1.3), Vector3(x0, h - 2.15, 1.3), c)
	var portas: int = maxi(int(w / 3.6), 2)
	for i: int in portas:
		var x: float = -w / 2.0 + w * (i + 0.5) / portas
		if _sorte.randf() < 0.35:
			_portao_garagem(Vector3(x, 0, -0.08), Vector2(2.7, 2.5), Color(0.72, 0.73, 0.75))
		else:
			# Loja aberta: vitrine com moldura.
			grosso.caixa(&"liso", Vector3(x, 0, -0.1), Vector3(2.8, 2.55, 0.06), Color(0.85, 0.86, 0.88))
			grosso.caixa(&"vidro", Vector3(x, 0.45, -0.08), Vector3(2.6, 2.0, 0.06), Color.WHITE)
			grosso.caixa(&"liso", Vector3(x, 0.05, -0.07), Vector3(2.6, 0.38, 0.06), faixa)
			fino.caixa(&"liso", Vector3(x, 0.45, -0.04), Vector3(0.06, 2.0, 0.04), Color(0.85, 0.86, 0.88))
	_divisas(largura, fundo)


func igreja() -> void:
	var branco: Color = Color(0.97, 0.96, 0.92)
	var azul: Color = Color(0.2, 0.42, 0.7)
	_corpo(&"reboco", Vector3(0, 0, -14), Vector3(11, 8, 22), branco)
	grosso.base = grosso.base.rotated_local(Vector3.UP, PI / 2.0)
	grosso.duas_aguas(Vector3(14, 8, 0), 22, 11, 3.6, 0.4, &"reboco", branco)
	grosso.base = grosso.base.rotated_local(Vector3.UP, -PI / 2.0)
	# Frontão e duas torres.
	_corpo(&"reboco", Vector3(0, 0, -2.2), Vector3(8, 10, 2), branco)
	grosso.triangulo(&"reboco", Vector3(0, 13.4, -1.2), Vector3(4, 10, -1.2), Vector3(-4, 10, -1.2), branco)
	grosso.triangulo(&"reboco", Vector3(0, 13.4, -3.2), Vector3(-4, 10, -3.2), Vector3(4, 10, -3.2), branco)
	for s: float in [-1.0, 1.0]:
		grosso.quad(&"telha", Vector3(0, 13.45, -3.3 if s > 0 else -1.1), Vector3(0, 13.45, -1.1 if s > 0 else -3.3),
			Vector3(4.2 * s, 9.9, -1.1 if s > 0 else -3.3), Vector3(4.2 * s, 9.9, -3.3 if s > 0 else -1.1))
		var x: float = s * 5.6
		_corpo(&"reboco", Vector3(x, 0, -2.4), Vector3(3.4, 14, 3.4), branco)
		for y: float in [4.6, 9.4, 13.8]:
			grosso.caixa(&"liso", Vector3(x, y, -2.4), Vector3(3.7, 0.3, 3.7), azul)
		# Telhado em ponta e cruz.
		for i: int in 4:
			var a: Vector3 = Vector3(1.9, 14.1, 1.9).rotated(Vector3.UP, i * PI / 2.0)
			var b: Vector3 = Vector3(1.9, 14.1, 1.9).rotated(Vector3.UP, (i + 1) * PI / 2.0)
			grosso.triangulo(&"telha", Vector3(x, 18.4, -2.4), Vector3(x + b.x, 14.1, -2.4 + b.z), Vector3(x + a.x, 14.1, -2.4 + a.z))
		grosso.caixa(&"liso", Vector3(x, 18.2, -2.4), Vector3(0.12, 1.5, 0.12), Color(0.85, 0.7, 0.25))
		grosso.caixa(&"liso", Vector3(x, 19.1, -2.4), Vector3(0.7, 0.12, 0.12), Color(0.85, 0.7, 0.25))
		for face: Vector3 in [Vector3(0, 0, 1), Vector3(s, 0, 0)]:
			_arco(Vector3(x, 10.4, -2.4) + face * 1.71, face, Vector2(1.2, 2.6), Color(0.12, 0.1, 0.1))
		_arco(Vector3(x, 5.6, -0.69), Vector3.BACK, Vector2(0.9, 2.2), azul)
	_arco(Vector3(0, 0.1, -1.19), Vector3.BACK, Vector2(2.6, 4.2), Color(0.4, 0.22, 0.12))
	for x: float in [-2.6, 2.6]:
		_arco(Vector3(x, 5.8, -1.19), Vector3.BACK, Vector2(1.0, 2.2), azul)
	_arco(Vector3(0, 6.4, -1.19), Vector3.BACK, Vector2(1.7, 2.4), azul)
	for i: int in 5:
		for s: float in [-1.0, 1.0]:
			_arco(Vector3(s * 5.51, 3.4, -7 - i * 3.8), Vector3(s, 0, 0), Vector2(1.1, 2.6), azul)
	for i: int in 3:
		grosso.caixa(&"calcada", Vector3(0, 0, 0.9 - i * 0.4), Vector3(9 - i * 0.6, 0.14 * (i + 1), 2.4))


## Vão com topo redondo, colado na parede.
func _arco(base: Vector3, frente: Vector3, tam: Vector2, cor: Color) -> void:
	var lado: Vector3 = Vector3.UP.cross(frente)
	var moldura: Color = Color(0.98, 0.97, 0.94)
	for camada: Array in [[0.18, 0.02, moldura], [0.0, 0.04, cor]]:
		var folga: float = camada[0]
		var o: Vector3 = base + frente * float(camada[1])
		var r: float = tam.x / 2.0 + folga
		var h: float = tam.y - tam.x / 2.0
		var c: Color = camada[2]
		grosso.quad(&"liso", o + lado * -r + Vector3.UP * h, o + lado * r + Vector3.UP * h, o + lado * r, o + lado * -r, c)
		for i: int in 8:
			var a: float = PI * i / 8.0
			var b: float = PI * (i + 1) / 8.0
			var meio: Vector3 = o + Vector3.UP * h
			grosso.triangulo(&"liso", meio, meio + (lado * cos(a) + Vector3.UP * sin(a)) * r, meio + (lado * cos(b) + Vector3.UP * sin(b)) * r, c)
	# Os triângulos acima giram ao contrário do quad; a luz vem da normal, não da ordem.


func _corpo(material: StringName, centro: Vector3, tam: Vector3, cor: Color) -> void:
	grosso.caixa(material, centro, tam, cor)
	colisoes.append([grosso.base * Transform3D(Basis.IDENTITY, centro + Vector3.UP * tam.y / 2.0), tam])


func _porta(onde: Vector3, cor: Color, altura: float = 2.15) -> void:
	grosso.caixa(&"liso", onde, Vector3(1.05, altura + 0.08, 0.08), Color(0.94, 0.93, 0.9))
	grosso.caixa(&"liso", onde, Vector3(0.88, altura, 0.12), cor)
	for y: float in [0.25, altura * 0.55]:
		for s: float in [-1.0, 1.0]:
			fino.caixa(&"liso", onde + Vector3(s * 0.2, y, 0.03), Vector3(0.28, altura * 0.33, 0.08), cor.darkened(0.25))
	fino.caixa(&"metal", onde + Vector3(0.34, altura * 0.47, 0.06), Vector3(0.04, 0.12, 0.05), Color(0.8, 0.75, 0.55))


func _janela(onde: Vector3, tam: Vector2, cor: Color, grade: bool, giro: float = 0.0) -> void:
	var antes_g: Transform3D = grosso.base
	var antes_f: Transform3D = fino.base
	var t: Transform3D = Transform3D(Basis(Vector3.UP, giro), onde)
	grosso.base = grosso.base * t
	fino.base = fino.base * t
	grosso.caixa(&"liso", Vector3(0, -0.07, 0), Vector3(tam.x + 0.16, tam.y + 0.14, 0.08), Color(0.94, 0.93, 0.9))
	grosso.caixa(&"vidro", Vector3.ZERO, Vector3(tam.x, tam.y, 0.1), Color.WHITE)
	fino.caixa(&"liso", Vector3(0, -0.12, 0.04), Vector3(tam.x + 0.26, 0.07, 0.16), Color(0.85, 0.84, 0.8))
	for x: float in [-tam.x / 2.0 + 0.03, 0.0, tam.x / 2.0 - 0.03]:
		fino.caixa(&"liso", Vector3(x, 0, 0.03), Vector3(0.06, tam.y, 0.08), cor)
	for y: float in [0.0, tam.y - 0.06]:
		fino.caixa(&"liso", Vector3(0, y, 0.03), Vector3(tam.x, 0.06, 0.08), cor)
	if grade:
		for i: int in int(tam.x / 0.13):
			fino.caixa(&"liso", Vector3(-tam.x / 2.0 + i * 0.13 + 0.06, -0.03, 0.12), Vector3(0.015, tam.y + 0.06, 0.015), Color(0.9, 0.9, 0.88), false)
		for y: float in [0.15, tam.y - 0.15]:
			fino.caixa(&"liso", Vector3(0, y, 0.12), Vector3(tam.x + 0.05, 0.025, 0.02), Color(0.9, 0.9, 0.88))
	grosso.base = antes_g
	fino.base = antes_f


func _janelas_laterais(x: float, w: float, z0: float, d: float, y: float, cor: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for k: float in [0.28, 0.7]:
			_janela(Vector3(x + s * w / 2.0, y, z0 - d * k), Vector2(1.1, 1.0), cor, false, s * PI / 2.0)


func _portao_garagem(onde: Vector3, tam: Vector2, cor: Color) -> void:
	grosso.caixa(&"liso", onde, Vector3(tam.x + 0.14, tam.y + 0.1, 0.06), cor.darkened(0.4))
	grosso.caixa(&"zinco", onde, Vector3(tam.x, tam.y, 0.1), cor)


## Muro da frente com portão de carro e de gente.
func _muro(largura: float, altura: float, cor: Color, lado: float) -> void:
	var portao: float = 2.9
	var xg: float = lado * -(largura / 2.0 - portao / 2.0 - 0.4)
	var a: float = -largura / 2.0
	var cor_portao: Color = _uma(PORTOES)
	for trecho: Vector2 in [Vector2(a, xg - portao / 2.0), Vector2(xg + portao / 2.0, -a)]:
		var w: float = trecho.y - trecho.x
		if w > 0.2:
			_corpo(&"reboco", Vector3((trecho.x + trecho.y) / 2.0, 0, -0.1), Vector3(w, altura, 0.16), cor)
			grosso.caixa(&"liso", Vector3((trecho.x + trecho.y) / 2.0, altura, -0.1), Vector3(w + 0.04, 0.07, 0.24), CONCRETO)
			if altura < 1.3:
				# Grade em cima do muro baixo.
				for i: int in int(w / 0.14):
					fino.caixa(&"liso", Vector3(trecho.x + i * 0.14 + 0.07, altura, -0.1), Vector3(0.02, 0.85, 0.02), cor_portao, false)
				fino.caixa(&"liso", Vector3((trecho.x + trecho.y) / 2.0, altura + 0.75, -0.1), Vector3(w, 0.04, 0.04), cor_portao)
	var hp: float = maxf(altura, 1.7)
	colisoes.append([grosso.base * Transform3D(Basis.IDENTITY, Vector3(xg, hp / 2.0, -0.1)), Vector3(portao, hp, 0.1)])
	if _sorte.randf() < 0.5:
		grosso.caixa(&"zinco", Vector3(xg, 0.05, -0.1), Vector3(portao, hp, 0.06), cor_portao)
	else:
		for i: int in int(portao / 0.13):
			fino.caixa(&"liso", Vector3(xg - portao / 2.0 + i * 0.13 + 0.05, 0.06, -0.1), Vector3(0.025, hp, 0.025), cor_portao, false)
		for y: float in [0.1, hp * 0.5, hp]:
			grosso.caixa(&"liso", Vector3(xg, y, -0.1), Vector3(portao, 0.05, 0.05), cor_portao)
	# Relógio de luz.
	fino.caixa(&"liso", Vector3(xg + portao / 2.0 + 0.35, minf(altura - 0.5, 1.0), -0.01), Vector3(0.32, 0.42, 0.1), Color(0.6, 0.62, 0.62))


func _divisas(largura: float, fundo: float) -> void:
	# Quintal de grama atrás da casa.
	var x: float = largura / 2.0
	grosso.quad(&"mato", Vector3(-x, 0.02, -fundo), Vector3(x, 0.02, -fundo), Vector3(x, 0.02, -14), Vector3(-x, 0.02, -14))
	for s: float in [-1.0, 1.0]:
		grosso.caixa(&"reboco", Vector3(s * largura / 2.0, 0, -fundo / 2.0), Vector3(0.14, 1.9, fundo), Color(0.78, 0.76, 0.72))
	grosso.caixa(&"reboco", Vector3(0, 0, -fundo), Vector3(largura, 1.9, 0.14), Color(0.78, 0.76, 0.72))


func _caixa_dagua(onde: Vector3) -> void:
	grosso.caixa(&"liso", onde, Vector3(1.5, 0.5, 1.5), CONCRETO)
	grosso.cilindro(&"liso", onde + Vector3.UP * 0.5, 0.58, 0.8, Color(0.1, 0.35, 0.7), 14, 0.7)
	grosso.cilindro(&"liso", onde + Vector3.UP * 1.3, 0.74, 0.12, Color(0.12, 0.4, 0.76), 14, 0.5)


func _antena(onde: Vector3) -> void:
	fino.barra(&"metal", onde, onde + Vector3.UP * 1.8, 0.035, Color.WHITE)
	for i: int in 6:
		var c: Vector3 = onde + Vector3(0, 1.7, -0.5 + i * 0.2)
		fino.barra(&"metal", c - Vector3.RIGHT * (0.45 - i * 0.04), c + Vector3.RIGHT * (0.45 - i * 0.04), 0.015, Color.WHITE)
	fino.barra(&"metal", onde + Vector3(0, 1.7, -0.55), onde + Vector3(0, 1.7, 0.55), 0.02, Color.WHITE)


func _uma(lista: Array[Color]) -> Color:
	return lista[_sorte.randi_range(0, lista.size() - 1)]
