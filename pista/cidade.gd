class_name Cidade
extends Cenario
## Serra Clara: cidade pequena do interior, avenida longa, estrada de terra, área de manobras
## e uma rodovia que dá a volta em tudo.
## A largada fica na avenida, em (3, 0, 225), virada para -Z. Tudo é plano, com y = 0 no asfalto.

const LARGADA: Vector3 = Vector3(3, 0.05, 225)
const NOME: String = "SERRA CLARA"
const AVENIDA: float = 14.0
const RUA: float = 8.0
const CALCADA: float = 2.4
const ALTURA_CALCADA: float = 0.12
## Eixos das ruas.
const RUAS_X: Array[float] = [-150.0, -80.0, 0.0, 80.0, 150.0]
const RUAS_Z: Array[float] = [30.0, 100.0, 170.0, 240.0]
const BORDA_X: float = 186.0
## A avenida vai de uma ponta à outra da rodovia.
const INICIO_AVENIDA: float = 511.0
const FIM_AVENIDA: float = -841.0
## Volta da rodovia, pelo eixo da pista: um retângulo de cantos redondos.
const VOLTA: Rect2 = Rect2(-520, -855, 1040, 1380)
const RAIO_CURVA: float = 150.0
const RODOVIA: float = 28.0
## Três faixas para cada lado; o que sobra até a borda é o acostamento.
const FAIXA: float = 3.5
## A última rua segue até a rodovia, dos dois lados.
const ACESSO_X: float = 506.0
## Cerca que fecha o mapa.
const MUNDO: Rect2 = Rect2(-600, -935, 1200, 1540)
## Casas à beira do acesso, entre a cidade e a rodovia (x menor e x maior).
const VILA: Vector2 = Vector2(290, 430)
## Fora da cidade, na esquina da avenida com a rodovia.
const POSTO_DA_RODOVIA: Rect2 = Rect2(7, 440, 62, 68)
const NIVEL_MATO: float = -0.03
const MANOBRAS: Rect2 = Rect2(16, -200, 95, 150)
const LOTE_MIN: float = 9.0
const LOTE_MAX: float = 12.5
const ALCANCE_FINO: float = 75.0
const ALCANCE_CARRO: float = 170.0
const CARRO_CHEIO: float = 24.0
## Distâncias em que a árvore perde folhas e em que vira duas fotos em cruz.
const ARVORE_MEDIA: float = 60.0
const ARVORE_LONGE: float = 130.0
## Dali em diante a árvore some; na qualidade alta, 50% mais longe.
const ARVORE_FIM: float = 420.0
## Lado das regiões de plantas (m).
const REGIAO: float = 80.0
const LONGE: String = "res://modelos/longe/"
const TEXTURAS: String = "res://pista/texturas/"
const OBJETOS: String = "res://modelos/cenario/"
const CAMADA_PAREDE: int = 2
## Curva da estrada de terra (x, z). Sai da avenida e volta a ela.
const ESTRADA: Array[Vector2] = [
	Vector2(-4, -15), Vector2(-45, -22), Vector2(-95, -55), Vector2(-120, -110), Vector2(-85, -160), Vector2(-60, -215),
	Vector2(-105, -265), Vector2(-150, -320), Vector2(-120, -385), Vector2(-60, -410), Vector2(-4, -430),
]
const CORES_CARRO: Array[Color] = [
	Color(0.85, 0.85, 0.84), Color(0.55, 0.57, 0.6), Color(0.05, 0.05, 0.06), Color(0.5, 0.04, 0.05), Color(0.06, 0.14, 0.35), Color(0.75, 0.7, 0.55),
]

## Traçado da estrada de terra.
var estrada: Curve3D = Curve3D.new()

## Eixo da rodovia, em volta fechada; `lado` aponta para o meio do mapa.
var rodovia: PackedVector3Array = _tracar_rodovia()

## Onde parar para pegar um pedido: [nome da loja, lugar na rua].
var lojas: Array[Array] = []

var _materiais: Dictionary[StringName, Material] = {}
var _sorte: RandomNumberGenerator = RandomNumberGenerator.new()
var _arvores: Array[Transform3D] = []
var _arbustos: Array[Transform3D] = []


func _ready() -> void:
	_sorte.seed = 2026
	_criar_materiais()
	_terreno()
	_ruas()
	_quarteiroes()
	_postes()
	_area_de_manobras()
	_estrada_de_terra()
	_fazer_rodovia()
	_vilas()
	_mato()
	_morros()
	_portal()


func _criar_materiais() -> void:
	# nome: arquivo, repetições por metro, cor
	var lista: Dictionary[StringName, Array] = {
		&"asfalto": ["asphalt_02", 0.22, Color(0.85, 0.85, 0.88)],
		&"paralelepipedo": ["cobblestone_floor_08", 0.45, Color.WHITE],
		&"calcada": ["concrete_pavement", 0.5, Color(1.35, 1.38, 1.4)],
		&"telha": ["clay_roof_tiles_02", 0.42, Color(0.95, 0.85, 0.8)],
		&"reboco": ["painted_plaster_wall", 0.35, Color.WHITE],
		&"tijolo": ["brick_wall_003", 0.75, Color(1.15, 0.68, 0.5)],
		&"terra": ["brown_mud_dry", 0.3, Color(1.1, 0.75, 0.56)],
		&"mato": ["leafy_grass", 0.25, Color(0.62, 0.74, 0.46)],
		&"zinco": ["corrugated_iron_02", 0.7, Color.WHITE],
	}
	for nome: StringName in lista:
		var arquivo: String = TEXTURAS + str(lista[nome][0])
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_texture = load(arquivo + "_Diffuse.jpg")
		m.normal_enabled = true
		m.normal_texture = load(arquivo + "_nor_gl.jpg")
		m.roughness_texture = load(arquivo + "_Rough.jpg")
		m.albedo_color = lista[nome][2]
		m.uv1_scale = Vector3.ONE * float(lista[nome][1])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		_materiais[nome] = m
	(_materiais[&"telha"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var liso: StandardMaterial3D = StandardMaterial3D.new()
	liso.vertex_color_use_as_albedo = true
	liso.vertex_color_is_srgb = true
	liso.roughness = 0.7
	liso.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materiais[&"liso"] = liso
	var tinta: StandardMaterial3D = liso.duplicate() as StandardMaterial3D
	tinta.render_priority = 1
	_materiais[&"tinta"] = tinta
	var vidro: StandardMaterial3D = StandardMaterial3D.new()
	vidro.albedo_color = Color(0.1, 0.13, 0.16)
	vidro.metallic = 0.6
	vidro.roughness = 0.12
	_materiais[&"vidro"] = vidro
	var metal: StandardMaterial3D = liso.duplicate() as StandardMaterial3D
	metal.metallic = 0.8
	metal.roughness = 0.45
	metal.albedo_color = Color(0.7, 0.7, 0.72)
	_materiais[&"metal"] = metal


## Chãos de colisão, invisíveis: o desenho é feito à parte.
func _terreno() -> void:
	_piso(Rect2(-1000, -1300, 2000, 2300), NIVEL_MATO).add_to_group(Moto.GRUPO_TERRA)
	_piso(Rect2(-BORDA_X, RUAS_Z[0] - RUA / 2.0, BORDA_X * 2.0, RUAS_Z[-1] - RUAS_Z[0] + RUA), 0.0)
	_piso(Rect2(-AVENIDA / 2.0, FIM_AVENIDA, AVENIDA, INICIO_AVENIDA - FIM_AVENIDA), 0.0)
	_piso(Rect2(-ACESSO_X, RUAS_Z[-1] - RUA / 2.0, ACESSO_X * 2.0, RUA), 0.0)
	_piso(MANOBRAS, 0.0)
	_piso(Rect2(AVENIDA / 2.0, -126, MANOBRAS.position.x - AVENIDA / 2.0, 14), 0.0)
	var c: Construtor = Construtor.new()
	for x: int in range(-10, 10):
		for z: int in range(-13, 10):
			_chao(c, &"mato", Rect2(x * 100, z * 100, 100, 100), NIVEL_MATO)
	add_child(c.montar(_materiais))
	# Cerca o mundo.
	var m: Rect2 = MUNDO
	for lado: Rect2 in [Rect2(m.position, Vector2(m.size.x, 1)), Rect2(m.position.x, m.end.y, m.size.x, 1),
			Rect2(m.position, Vector2(1, m.size.y)), Rect2(m.end.x, m.position.y, 1, m.size.y)]:
		_parede(Transform3D(Basis.IDENTITY, Vector3(lado.get_center().x, 2, lado.get_center().y)), Vector3(lado.size.x, 4, lado.size.y))
	var cerca: Construtor = Construtor.new()
	var cantos: Array[Vector3] = [Vector3(m.position.x, NIVEL_MATO, m.position.y), Vector3(m.end.x, NIVEL_MATO, m.position.y),
		Vector3(m.end.x, NIVEL_MATO, m.end.y), Vector3(m.position.x, NIVEL_MATO, m.end.y)]
	for i: int in 4:
		_cerca(cerca, cantos[i], cantos[(i + 1) % 4])
	add_child(cerca.montar(_materiais))


func _ruas() -> void:
	var c: Construtor = Construtor.new()
	var t: Construtor = Construtor.new()
	var amarelo: Color = Color(0.92, 0.68, 0.08)
	var branco: Color = Color(0.88, 0.88, 0.85)
	var meia: float = AVENIDA / 2.0
	# Avenida em pedaços de 40 m: ajuda a luz e o descarte fora da tela.
	var z: float = INICIO_AVENIDA
	while z > FIM_AVENIDA:
		_chao(c, &"asfalto", Rect2(-meia, maxf(z - 40.0, FIM_AVENIDA), AVENIDA, minf(40.0, z - FIM_AVENIDA)), 0.0)
		z -= 40.0
	for trecho: Vector2 in _entre_ruas(RUAS_Z, INICIO_AVENIDA, FIM_AVENIDA):
		for x: float in [-0.14, 0.14]:
			_faixa(t, Rect2(x - 0.06, trecho.x, 0.12, trecho.y - trecho.x), amarelo)
		for s: float in [-1.0, 1.0]:
			_faixa(t, Rect2(s * (meia - 0.35) - 0.06, trecho.x, 0.12, trecho.y - trecho.x), branco)
			var zt: float = trecho.x + 2.0
			while zt < trecho.y - 4.0:
				_faixa(t, Rect2(s * meia * 0.5 - 0.06, zt, 0.12, 3.0), branco)
				zt += 8.0
	# Ruas: as do centro, de paralelepípedo; as outras, de asfalto.
	for i: int in RUAS_Z.size():
		var material: StringName = &"paralelepipedo" if i in [1, 2] else &"asfalto"
		var borda: float = ACESSO_X if i == RUAS_Z.size() - 1 else BORDA_X
		for faixa: Vector2 in [Vector2(-borda, -meia), Vector2(meia, borda)]:
			_chao(c, material, Rect2(faixa.x, RUAS_Z[i] - RUA / 2.0, faixa.y - faixa.x, RUA), 0.0)
			if material == &"asfalto":
				var x: float = faixa.x + 6.0
				while x < faixa.y - 6.0:
					_faixa(t, Rect2(x, RUAS_Z[i] - 0.06, 2.0, 0.12), amarelo)
					x += 6.0
		_faixa_de_pedestre(t, RUAS_Z[i] + RUA / 2.0 + 2.2, branco)
		_faixa_de_pedestre(t, RUAS_Z[i] - RUA / 2.0 - 2.2, branco)
		for s: float in [-1.0, 1.0]:
			_faixa(t, Rect2(s * (meia + 1.4) - 0.2, RUAS_Z[i] - (RUA / 2.0 if s < 0 else 0.0) + 0.2, 0.4, RUA / 2.0 - 0.4), branco)
			var pare: Label3D = _letreiro(Transform3D(Basis(Vector3.UP, s * PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0),
				Vector3(s * (meia + 3.4), 0.015, RUAS_Z[i] + s * RUA / 4.0)), "PARE", 1.3, branco)
			Qualidade.alcance(pare, 0.0, 80.0)
	for x: float in RUAS_X:
		if x == 0.0:
			continue
		for trecho: Vector2 in _entre_ruas(RUAS_Z, RUAS_Z[-1], RUAS_Z[0]):
			_chao(c, &"asfalto" if absf(x) > 100.0 else &"paralelepipedo", Rect2(x - RUA / 2.0, trecho.x, RUA, trecho.y - trecho.x), 0.0)
	# Quebra-molas pintados.
	for onde: Vector2 in [Vector2(-80, 65), Vector2(80, 135), Vector2(-150, 205), Vector2(150, 65), Vector2(80, 205), Vector2(-80, 205)]:
		_quebra_molas(Vector3(onde.x, 0, onde.y), 0.0, RUA)
	for x: float in [-115.0, 115.0]:
		_quebra_molas(Vector3(x, 0, 30), PI / 2.0, RUA)
	_quebra_molas(Vector3(0, 0, 70), 0.0, AVENIDA)
	add_child(c.montar(_materiais))
	var tinta: MeshInstance3D = t.montar(_materiais)
	tinta.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tinta)


## Trechos livres entre os cruzamentos: (z menor, z maior).
func _entre_ruas(ruas: Array[float], de: float, ate: float) -> Array[Vector2]:
	var trechos: Array[Vector2] = []
	var z: float = ate
	for r: float in ruas:
		if r - RUA / 2.0 > z:
			trechos.append(Vector2(z, r - RUA / 2.0))
		z = r + RUA / 2.0
	if de > z:
		trechos.append(Vector2(z, de))
	return trechos


func _faixa_de_pedestre(t: Construtor, z: float, cor: Color) -> void:
	var x: float = -AVENIDA / 2.0 + 0.6
	while x < AVENIDA / 2.0 - 0.6:
		_faixa(t, Rect2(x, z - 1.3, 0.45, 2.6), cor)
		x += 0.95


func _quebra_molas(onde: Vector3, giro: float, largura: float) -> void:
	var no: StaticBody3D = _lombada(onde, 0.08, 1.5, _material(Color(0.3, 0.3, 0.32)), largura)
	no.rotation.y = giro
	# Listras amarelas acompanhando o arco.
	var c: Construtor = Construtor.new()
	c.base = Transform3D(Basis(Vector3.UP, giro), onde)
	var x: float = -largura / 2.0 + 0.3
	while x < largura / 2.0 - 0.4:
		for i: int in 6:
			var a: float = -0.7 + 1.4 * i / 6.0
			var b: float = a + 1.4 / 6.0
			var ya: float = 0.08 * (1.0 - pow(a / 0.75, 2.0)) + 0.006
			var yb: float = 0.08 * (1.0 - pow(b / 0.75, 2.0)) + 0.006
			c.quad(&"tinta", Vector3(x, ya, a), Vector3(x + 0.5, ya, a), Vector3(x + 0.5, yb, b), Vector3(x, yb, b), Color(0.95, 0.72, 0.05))
		x += 1.0
	add_child(c.montar(_materiais, 160.0))


func _quarteiroes() -> void:
	var limites: Array[Vector2] = [Vector2(-BORDA_X, RUAS_X[0] - RUA / 2.0)]
	for i: int in RUAS_X.size() - 1:
		limites.append(Vector2(RUAS_X[i] + _meia_rua(i), RUAS_X[i + 1] - _meia_rua(i + 1)))
	limites.append(Vector2(RUAS_X[-1] + RUA / 2.0, BORDA_X))
	for ix: int in limites.size():
		for iz: int in RUAS_Z.size() - 1:
			var r: Rect2 = Rect2(limites[ix].x, RUAS_Z[iz] + RUA / 2.0, limites[ix].y - limites[ix].x, RUAS_Z[iz + 1] - RUAS_Z[iz] - RUA)
			_calcada_do_quarteirao(r)
			if ix == 2 and iz == 1:
				_praca(r)
			elif ix == 4 and iz == 2:
				_campinho(r)
			elif ix == 3 and iz == 0:
				_posto(r)
			else:
				_fileiras(r, ix, iz)
	# Uma fileira ao longo da última rua, para fechar a vista.
	for s: float in [-1.0, 1.0]:
		var r: Rect2 = Rect2(AVENIDA / 2.0 if s > 0 else -BORDA_X, RUAS_Z[-1] + RUA / 2.0, BORDA_X - AVENIDA / 2.0, 32)
		_calcada_do_quarteirao(r)
		var casas: Casas = Casas.new(_sorte)
		_fileira(casas, Vector3(r.end.x - CALCADA, ALTURA_CALCADA, r.position.y + CALCADA), Vector3.LEFT, r.size.x - CALCADA * 2.0, 26.0, 0.1)
		_fechar(casas)


func _meia_rua(i: int) -> float:
	return (AVENIDA if RUAS_X[i] == 0.0 else RUA) / 2.0


func _calcada_do_quarteirao(r: Rect2) -> void:
	var c: Construtor = Construtor.new()
	_chao(c, &"calcada", r, ALTURA_CALCADA)
	var a: Vector3 = Vector3(r.position.x, 0, r.position.y)
	var b: Vector3 = Vector3(r.end.x, 0, r.end.y)
	var h: Vector3 = Vector3.UP * ALTURA_CALCADA
	var guia: Color = Color(0.82, 0.81, 0.78)
	var cantos: Array[Vector3] = [Vector3(a.x, 0, b.z), b, Vector3(b.x, 0, a.z), a]
	for i: int in 4:
		var p: Vector3 = cantos[i]
		var q: Vector3 = cantos[(i + 1) % 4]
		c.quad(&"liso", p + h, q + h, q, p, guia)
		var dentro: Vector3 = Vector3.UP.cross(q - p).normalized() * 0.16 + Vector3.UP * 0.006
		c.quad(&"liso", p + h + dentro, q + h + dentro, q + h + Vector3.UP * 0.006, p + h + Vector3.UP * 0.006, guia)
	add_child(c.montar(_materiais))
	# A guia sobe em rampa: a roda usa um raio só e não aguenta degrau.
	var forma: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var pontos: PackedVector3Array = []
	for folga: Vector2 in [Vector2(0.0, -0.3), Vector2(0.3, ALTURA_CALCADA)]:
		for x: float in [r.position.x + folga.x, r.end.x - folga.x]:
			for z: float in [r.position.y + folga.x, r.end.y - folga.x]:
				pontos.append(Vector3(x, 0.0 if folga.y < 0.0 else folga.y, z))
	forma.points = pontos
	var corpo: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.shape = forma
	corpo.add_child(colisao)
	add_child(corpo)


func _fileiras(r: Rect2, ix: int, iz: int) -> void:
	var casas: Casas = Casas.new(_sorte)
	var fundo: float = (r.size.x - CALCADA * 2.0) / 2.0
	var comprido: float = r.size.y - CALCADA * 2.0
	# Quarteirões estreitos têm uma fileira só.
	var duas: bool = r.size.x > 45.0
	if not duas:
		fundo = minf(r.size.x - CALCADA * 2.0, 27.0)
	var na_avenida_e: float = 0.75 if ix == 3 else 0.12
	var na_avenida_d: float = 0.75 if ix == 2 else 0.12
	if duas or ix == RUAS_X.size():
		_fileira(casas, Vector3(r.position.x + CALCADA, ALTURA_CALCADA, r.position.y + CALCADA), Vector3.BACK, comprido, fundo, na_avenida_e)
	if duas or ix == 0:
		_fileira(casas, Vector3(r.end.x - CALCADA, ALTURA_CALCADA, r.end.y - CALCADA), Vector3.FORWARD, comprido, fundo, na_avenida_d)
	_fechar(casas)
	# Árvores na calçada e carros na rua.
	for lado: float in [r.position.x + 0.9, r.end.x - 0.9]:
		var z: float = r.position.y + _sorte.randf_range(8, 16)
		while z < r.end.y - 8.0:
			if _sorte.randf() < 0.55:
				_arvores.append(_em_pe(Vector3(lado, ALTURA_CALCADA, z), _sorte.randf_range(0.75, 1.15)))
			z += _sorte.randf_range(12, 20)
	for i: int in _sorte.randi_range(2, 4):
		var direita: bool = _sorte.randf() < 0.5
		var x: float = r.end.x + 1.1 if direita else r.position.x - 1.1
		if absf(x) > BORDA_X:
			continue
		_carro(Vector3(x, 0, r.position.y + _sorte.randf_range(9.0, r.size.y - 9.0)), 0.0 if direita else PI)


## Lotes lado a lado a partir de `inicio`, andando para `rumo`, com a rua à direita.
func _fileira(casas: Casas, inicio: Vector3, rumo: Vector3, comprido: float, fundo: float, comercio: float) -> void:
	var quantos: int = maxi(roundi(comprido / _sorte.randf_range(LOTE_MIN, LOTE_MAX)), 1)
	var largura: float = comprido / quantos
	var rua: Vector3 = rumo.cross(Vector3.UP)
	for i: int in quantos:
		# Espaço do lote: +Z olha para a rua.
		casas.no_lote(Transform3D(Basis(Vector3.UP.cross(rua), Vector3.UP, rua), inicio + rumo * largura * (i + 0.5)))
		if _sorte.randf() < comercio:
			casas.comercio(largura, fundo)
		else:
			casas.casa(largura, fundo)
		if _sorte.randf() < 0.45:
			_arvores.append(_em_pe(casas.grosso.base * Vector3(_sorte.randf_range(-2, 2), 0, -fundo + 4.0), _sorte.randf_range(0.9, 1.6)))


func _fechar(casas: Casas) -> void:
	add_child(casas.grosso.montar(_materiais))
	if not casas.fino.vazio():
		add_child(casas.fino.montar(_materiais, ALCANCE_FINO))
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.collision_layer = CAMADA_PAREDE
	for c: Array in casas.colisoes:
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = c[1]
		var no: CollisionShape3D = CollisionShape3D.new()
		no.shape = forma
		no.transform = c[0]
		corpo.add_child(no)
	add_child(corpo)
	for loja: Array in casas.lojas:
		# Além da calçada e dos carros parados.
		var na_rua: Vector3 = (loja[1] as Transform3D) * Vector3(0, 0, CALCADA + 3.6)
		lojas.append([loja[0], Vector3(na_rua.x, 0.05, na_rua.z)])
	for l: Array in casas.letreiros:
		Qualidade.alcance(_letreiro(l[0], l[1], l[2], l[3]), 0.0, 120.0)


func _praca(r: Rect2) -> void:
	var c: Construtor = Construtor.new()
	var meio: Vector3 = Vector3(r.get_center().x, ALTURA_CALCADA, r.get_center().y)
	# Canteiros nos quatro cantos, com caminhos em cruz.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var canteiro: Rect2 = Rect2(meio.x + 6 + (sx * 14.0 - 9.0), meio.z + sz * 16.5 - 11.0, 18, 22)
			_chao(c, &"mato", canteiro, ALTURA_CALCADA + 0.02)
			for i: int in 4:
				_arvores.append(_em_pe(Vector3(canteiro.position.x + _sorte.randf_range(3, 15), ALTURA_CALCADA, canteiro.position.y + _sorte.randf_range(3, 19)), _sorte.randf_range(1.2, 1.9)))
			for i: int in 5:
				_arbustos.append(_em_pe(Vector3(canteiro.position.x + _sorte.randf_range(2, 16), ALTURA_CALCADA, canteiro.position.y + _sorte.randf_range(1.5, 20.5)), _sorte.randf_range(0.18, 0.3)))
			for k: float in [-6.0, 0.0, 6.0]:
				_banco_de_praca(c, Vector3(meio.x + 6 + sx * 3.6, ALTURA_CALCADA, meio.z + sz * 16.5 + k), sx * -PI / 2.0)
	# Coreto.
	var o: Vector3 = Vector3(meio.x + 6, ALTURA_CALCADA, meio.z)
	c.cilindro(&"calcada", o, 3.6, 0.8, Color.WHITE, 8)
	for i: int in 8:
		var a: Vector3 = Vector3(3.2, 0.8, 0).rotated(Vector3.UP, i * TAU / 8.0)
		var b: Vector3 = Vector3(3.2, 0.8, 0).rotated(Vector3.UP, (i + 1) * TAU / 8.0)
		c.cilindro(&"liso", o + a, 0.09, 2.7, Color(0.95, 0.95, 0.92), 8)
		if i != 2:
			c.barra(&"liso", o + a + Vector3.UP * 0.9, o + b + Vector3.UP * 0.9, 0.07, Color(0.2, 0.42, 0.7))
			c.barra(&"liso", o + a + Vector3.UP * 0.45, o + b + Vector3.UP * 0.45, 0.04, Color(0.2, 0.42, 0.7))
		var alto: Vector3 = o + Vector3.UP * 5.0
		c.triangulo(&"telha", alto, o + b * Vector3(1.25, 1, 1.25) + Vector3.UP * 2.6, o + a * Vector3(1.25, 1, 1.25) + Vector3.UP * 2.6)
	_cilindro_solido(o, 3.5, 0.8)
	add_child(c.montar(_materiais))
	var igreja: Casas = Casas.new(_sorte)
	igreja.no_lote(Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(r.position.x + 30.0, ALTURA_CALCADA, meio.z)))
	igreja.igreja()
	_fechar(igreja)


func _banco_de_praca(c: Construtor, onde: Vector3, giro: float) -> void:
	var antes: Transform3D = c.base
	c.base = Transform3D(Basis(Vector3.UP, giro), onde)
	for x: float in [-0.7, 0.7]:
		c.caixa(&"liso", Vector3(x, 0, 0), Vector3(0.1, 0.42, 0.42), Color(0.75, 0.74, 0.7))
	for i: int in 4:
		c.caixa(&"liso", Vector3(0, 0.42, -0.16 + i * 0.11), Vector3(1.8, 0.04, 0.09), Color(0.45, 0.26, 0.13))
	for y: float in [0.58, 0.74]:
		c.caixa(&"liso", Vector3(0, y, -0.23), Vector3(1.8, 0.1, 0.035), Color(0.45, 0.26, 0.13))
	c.base = antes


## Campo de terra com traves e arquibancada.
func _campinho(r: Rect2) -> void:
	var c: Construtor = Construtor.new()
	var campo: Rect2 = r.grow(-5.0)
	_chao(c, &"terra", campo, ALTURA_CALCADA + 0.02)
	var cal: Color = Color(0.95, 0.93, 0.88)
	var y: float = ALTURA_CALCADA + 0.03
	var d: Rect2 = campo.grow(-3.0)
	for linha: Rect2 in [Rect2(d.position, Vector2(d.size.x, 0.12)), Rect2(d.position.x, d.end.y, d.size.x, 0.12), Rect2(d.position, Vector2(0.12, d.size.y)),
			Rect2(d.end.x, d.position.y, 0.12, d.size.y), Rect2(d.position.x, d.get_center().y, d.size.x, 0.12)]:
		_chao(c, &"liso", linha, y, cal)
	for s: float in [-1.0, 1.0]:
		var z: float = d.get_center().y + s * d.size.y / 2.0
		var x: float = d.get_center().x
		for lado: float in [-2.5, 2.5]:
			c.cilindro(&"liso", Vector3(x + lado, y, z), 0.06, 2.2, cal, 8)
			c.barra(&"liso", Vector3(x + lado, y + 2.2, z), Vector3(x + lado, y, z + s * 1.2), 0.05, cal)
		c.barra(&"liso", Vector3(x - 2.5, y + 2.2, z), Vector3(x + 2.5, y + 2.2, z), 0.11, cal)
	for canto: Vector2 in [campo.position, Vector2(campo.end.x, campo.position.y), campo.end, Vector2(campo.position.x, campo.end.y)]:
		_arvores.append(_em_pe(Vector3(canto.x, ALTURA_CALCADA, canto.y), 1.5))
	add_child(c.montar(_materiais))


func _posto(r: Rect2) -> void:
	var c: Construtor = Construtor.new()
	var meio: Vector3 = Vector3(r.position.x + 20.0, ALTURA_CALCADA, r.get_center().y + 6.0)
	var verde: Color = Color(0.05, 0.42, 0.22)
	c.caixa(&"liso", meio + Vector3(0, 5.0, 0), Vector3(20, 0.9, 13), Color(0.96, 0.96, 0.95))
	c.caixa(&"liso", meio + Vector3(0, 5.2, 0), Vector3(20.2, 0.5, 13.2), verde, false)
	c.quad(&"liso", meio + Vector3(-10, 5, -6.5), meio + Vector3(-10, 5, 6.5), meio + Vector3(10, 5, 6.5), meio + Vector3(10, 5, -6.5), Color(0.9, 0.9, 0.9))
	for x: float in [-5.5, 5.5]:
		for z: float in [-3.2, 3.2]:
			c.caixa(&"liso", meio + Vector3(x, 0, z), Vector3(0.4, 5, 0.4), Color(0.95, 0.95, 0.95))
			_parede(Transform3D(Basis.IDENTITY, meio + Vector3(x, 1.5, z)), Vector3(0.4, 3, 0.4))
		c.caixa(&"calcada", meio + Vector3(x, 0, 0), Vector3(1.2, 0.15, 5.5), Color(1, 0.9, 0.4))
		for z: float in [-1.4, 1.4]:
			c.caixa(&"liso", meio + Vector3(x, 0.15, z), Vector3(0.55, 1.7, 0.9), Color(0.93, 0.93, 0.92))
			c.caixa(&"liso", meio + Vector3(x, 1.55, z), Vector3(0.58, 0.35, 0.93), verde)
			for s: float in [-1.0, 1.0]:
				c.caixa(&"vidro", meio + Vector3(x + s * 0.28, 1.05, z), Vector3(0.03, 0.35, 0.6))
				c.barra(&"liso", meio + Vector3(x + s * 0.3, 1.3, z + 0.3), meio + Vector3(x + s * 0.42, 0.5, z + 0.36), 0.04, Color(0.05, 0.05, 0.05))
			_parede(Transform3D(Basis.IDENTITY, meio + Vector3(x, 1, z)), Vector3(0.6, 2, 0.95))
	add_child(c.montar(_materiais))
	for s: float in [-1.0, 1.0]:
		_letreiro(Transform3D(Basis(Vector3.UP, s * PI / 2.0), meio + Vector3(s * 10.12, 5.45, 0)), "POSTO SERRA", 0.42, Color.WHITE)
	var casas: Casas = Casas.new(_sorte)
	_fileira(casas, Vector3(r.end.x - CALCADA, ALTURA_CALCADA, r.end.y - CALCADA), Vector3.FORWARD, r.size.y - CALCADA * 2.0, 26.0, 0.1)
	casas.no_lote(Transform3D(Basis.IDENTITY, Vector3(meio.x, ALTURA_CALCADA, r.position.y + 17.0)))
	casas.comercio(18.0, 13.5)
	_fechar(casas)
	_carro(meio + Vector3(-2.6, 0, 0.5), PI)


## Postes de concreto com luminária, dos dois lados da avenida e nas ruas, e a fiação.
func _postes() -> void:
	var c: Construtor = Construtor.new()
	var fios: Construtor = Construtor.new()
	var linhas: Array[Array] = [
		[Vector3(AVENIDA / 2.0 + 0.7, 0, 506), Vector3.FORWARD, 39, 34.0],
		[Vector3(-AVENIDA / 2.0 - 0.7, 0, 251), Vector3.FORWARD, 8, 34.0],
	]
	for x: float in RUAS_X:
		if x != 0.0:
			linhas.append([Vector3(x + RUA / 2.0 + 0.6, 0, 228), Vector3.FORWARD, 7, 31.5])
	for z: float in RUAS_Z:
		linhas.append([Vector3(-172, 0, z + RUA / 2.0 + 0.6), Vector3.RIGHT, 11, 33.6])
	for linha: Array in linhas:
		var rumo: Vector3 = linha[1]
		var rua: Vector3 = Vector3.LEFT if rumo.x == 0.0 and (linha[0] as Vector3).x > -AVENIDA else Vector3.FORWARD
		if (linha[0] as Vector3).x == -AVENIDA / 2.0 - 0.7:
			rua = Vector3.RIGHT
		var anterior: Vector3 = Vector3.INF
		for i: int in int(linha[2]):
			var p: Vector3 = linha[0] + rumo * float(linha[3]) * i
			if absf(p.x) < AVENIDA / 2.0:
				anterior = Vector3.INF
				continue
			p.y = NIVEL_MATO
			_poste_de_luz(c, p, rua, i % 5 == 2)
			if anterior != Vector3.INF:
				for f: Vector2 in [Vector2(-0.8, 8.15), Vector2(0.0, 8.15), Vector2(0.8, 8.15), Vector2(0.18, 6.6), Vector2(0.18, 6.1)]:
					_fio(fios, anterior + rua * f.x + Vector3.UP * f.y, p + rua * f.x + Vector3.UP * f.y)
			anterior = p
	add_child(c.montar(_materiais))
	var no: MeshInstance3D = fios.montar(_materiais)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _poste_de_luz(c: Construtor, p: Vector3, rua: Vector3, transformador: bool) -> void:
	var cinza: Color = Color(0.66, 0.65, 0.62)
	c.cilindro(&"liso", p, 0.17, 8.6, cinza, 8, 0.1)
	c.barra(&"liso", p + rua * -1.0 + Vector3.UP * 8.0, p + rua * 1.0 + Vector3.UP * 8.0, 0.1, Color(0.4, 0.3, 0.22))
	for x: float in [-0.8, 0.0, 0.8]:
		c.cilindro(&"liso", p + rua * x + Vector3.UP * 8.03, 0.05, 0.14, Color(0.3, 0.16, 0.1), 6)
	c.barra(&"metal", p + Vector3.UP * 7.0, p + rua * 2.2 + Vector3.UP * 7.6, 0.06, Color.WHITE)
	c.caixa(&"liso", p + rua * 2.45 + Vector3.UP * 7.55, Vector3(0.6, 0.12, 0.6) * Vector3(1.0 if rua.x != 0.0 else 0.5, 1, 1.0 if rua.z != 0.0 else 0.5), Color(0.8, 0.81, 0.82))
	if transformador:
		c.cilindro(&"liso", p - rua * 0.45 + Vector3.UP * 6.4, 0.28, 0.9, Color(0.55, 0.57, 0.58), 10)
	_cilindro_solido(p, 0.17, 5.0, CAMADA_PAREDE)


func _fio(c: Construtor, de: Vector3, ate: Vector3) -> void:
	var anterior: Vector3 = de
	for i: int in range(1, 7):
		var k: float = i / 6.0
		var p: Vector3 = de.lerp(ate, k) + Vector3.DOWN * 0.55 * 4.0 * k * (1.0 - k)
		c.barra(&"liso", anterior, p, 0.018, Color(0.04, 0.04, 0.04))
		anterior = p


func _area_de_manobras() -> void:
	var c: Construtor = Construtor.new()
	var r: Rect2 = MANOBRAS
	for x: int in 2:
		for z: int in 3:
			_chao(c, &"asfalto", Rect2(r.position + Vector2(x * r.size.x / 2.0, z * 50.0), Vector2(r.size.x / 2.0, 50)), 0.0)
	_chao(c, &"asfalto", Rect2(AVENIDA / 2.0, -126, r.position.x - AVENIDA / 2.0, 14), 0.0)
	# Muro com a entrada virada para a avenida.
	var muros: Array[Rect2] = [Rect2(r.position.x, r.position.y, r.size.x, 0.2), Rect2(r.position.x, r.end.y, r.size.x, 0.2), Rect2(r.end.x, r.position.y, 0.2, r.size.y),
		Rect2(r.position.x, r.position.y, 0.2, 74), Rect2(r.position.x, -112, 0.2, 62)]
	for i: int in muros.size():
		var m: Rect2 = muros[i]
		var centro: Vector3 = Vector3(m.get_center().x, 0, m.get_center().y)
		c.caixa(&"tijolo", centro, Vector3(m.size.x, 2.4, m.size.y))
		c.caixa(&"liso", centro + Vector3.UP * 2.4, Vector3(m.size.x + 0.1, 0.1, m.size.y + 0.1), Color(0.75, 0.74, 0.7))
		_parede(Transform3D(Basis.IDENTITY, centro + Vector3.UP * 1.2), Vector3(m.size.x, 2.4, m.size.y))
	for z: float in [-126.0, -112.0]:
		c.caixa(&"reboco", Vector3(r.position.x, 0, z), Vector3(0.7, 4.6, 0.7), Color(0.95, 0.75, 0.15))
		_parede(Transform3D(Basis.IDENTITY, Vector3(r.position.x, 1.5, z)), Vector3(0.7, 3, 0.7))
	c.caixa(&"liso", Vector3(r.position.x, 4.0, -119), Vector3(0.3, 1.3, 14.5), Color(0.1, 0.1, 0.12))
	_letreiro(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(r.position.x - 0.17, 4.62, -119)), "ÁREA DE MANOBRAS", 0.85, Color(1, 0.8, 0.1))
	# Pista de grau: corredor com marcas a cada 10 m.
	var amarelo: Color = Color(0.95, 0.72, 0.05)
	var branco: Color = Color(0.9, 0.9, 0.88)
	for x: float in [r.end.x - 22.0, r.end.x - 12.0]:
		_faixa(c, Rect2(x, r.position.y + 8, 0.15, r.size.y - 16), branco)
	for i: int in 14:
		var z: float = r.end.y - 10.0 - i * 10.0
		_faixa(c, Rect2(r.end.x - 22.0, z, 10.15, 0.15), amarelo if i % 5 == 0 else branco)
		if i > 0:
			Qualidade.alcance(_letreiro(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(r.end.x - 9.6, 0.015, z)), "%d m" % (i * 10), 0.9, branco), 0.0, 90.0)
	# Círculo para RL e curva fechada.
	var o: Vector3 = Vector3(r.position.x + 28, 0.012, -88)
	for raio: float in [9.0, 16.0]:
		for i: int in 64:
			var a: Vector3 = Vector3(raio, 0, 0).rotated(Vector3.UP, i * TAU / 64.0)
			var b: Vector3 = Vector3(raio, 0, 0).rotated(Vector3.UP, (i + 1) * TAU / 64.0)
			c.quad(&"tinta", o + b * (1.0 + 0.15 / raio), o + a * (1.0 + 0.15 / raio), o + a, o + b, amarelo)
	for i: int in 9:
		_cone(Vector3(r.position.x + 48, 0.3, -70 - i * 9))
	# Arquibancada.
	for i: int in 5:
		var centro: Vector3 = Vector3(r.position.x + 30, 0, r.position.y + 7.0 - i * 1.0)
		c.caixa(&"calcada", centro, Vector3(36, 0.45 * (i + 1), 1.0))
		_parede(Transform3D(Basis.IDENTITY, centro + Vector3.UP * 0.225 * (i + 1)), Vector3(36, 0.45 * (i + 1), 1.0))
	# Pilhas de pneu.
	for i: int in 12:
		var p: Vector3 = Vector3(r.position.x + 3.0 + i * 0.72, 0, r.end.y - 2.0)
		for k: int in 4:
			c.cilindro(&"liso", p + Vector3.UP * k * 0.2, 0.33, 0.18, Color(0.05, 0.05, 0.05) if (i + k) % 3 else Color(0.85, 0.85, 0.83), 12)
	_parede(Transform3D(Basis.IDENTITY, Vector3(r.position.x + 7.0, 0.4, r.end.y - 2.0)), Vector3(8.6, 0.8, 0.7))
	add_child(c.montar(_materiais))
	_rampa(Vector3(r.position.x + 28, 0, -140), 1.2)
	_rampa(Vector3(r.position.x + 28, 0, -165), 1.2, PI)


## Rampa de madeira; sobe para -Z.
func _rampa(onde: Vector3, altura: float, giro: float = 0.0) -> void:
	var comprido: float = altura * 4.5
	var largura: float = 5.0
	var base: Transform3D = Transform3D(Basis(Vector3.UP, giro), onde)
	var c: Construtor = Construtor.new()
	c.base = base
	var madeira: Color = Color(0.6, 0.42, 0.25)
	var x: float = largura / 2.0
	var tabuas: int = 16
	for i: int in tabuas:
		var a: float = float(i) / tabuas
		var b: float = float(i + 1) / tabuas
		c.quad(&"liso", Vector3(-x, b * altura, -b * comprido), Vector3(x, b * altura, -b * comprido), Vector3(x, a * altura, -a * comprido), Vector3(-x, a * altura, -a * comprido), madeira.darkened(0.12 * (i % 2)))
	for s: float in [-1.0, 1.0]:
		c.triangulo(&"liso", Vector3(s * x, 0, 0), Vector3(s * x, altura, -comprido), Vector3(s * x, 0, -comprido), Color(0.85, 0.15, 0.1))
	c.quad(&"liso", Vector3(x, altura, -comprido), Vector3(-x, altura, -comprido), Vector3(-x, 0, -comprido), Vector3(x, 0, -comprido), Color(0.85, 0.15, 0.1))
	add_child(c.montar(_materiais))
	var forma: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	forma.points = PackedVector3Array([Vector3(-x, 0, 0), Vector3(x, 0, 0), Vector3(-x, 0, -comprido), Vector3(x, 0, -comprido), Vector3(-x, altura, -comprido), Vector3(x, altura, -comprido)])
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.transform = base
	var no: CollisionShape3D = CollisionShape3D.new()
	no.shape = forma
	corpo.add_child(no)
	add_child(corpo)


func _estrada_de_terra() -> void:
	var c: Construtor = Construtor.new()
	var curva: Curve3D = estrada
	for i: int in ESTRADA.size():
		var antes: Vector2 = ESTRADA[maxi(i - 1, 0)]
		var depois: Vector2 = ESTRADA[mini(i + 1, ESTRADA.size() - 1)]
		var t: Vector2 = (depois - antes) / 6.0
		curva.add_point(Vector3(ESTRADA[i].x, 0, ESTRADA[i].y), Vector3(-t.x, 0, -t.y), Vector3(t.x, 0, t.y))
	var total: float = curva.get_baked_length()
	var passo: float = 3.0
	var y: Vector3 = Vector3.UP * (NIVEL_MATO + 0.015)
	var s: float = 0.0
	while s < total - passo:
		var p: Vector3 = curva.sample_baked(s, true)
		var q: Vector3 = curva.sample_baked(s + passo, true)
		var lp: Vector3 = _lado_da_curva(curva, s)
		var lq: Vector3 = _lado_da_curva(curva, s + passo)
		# Entra no asfalto por baixo dele.
		c.quad(&"terra", q - lq * 3.6 + y, q + lq * 3.6 + y, p + lp * 3.6 + y, p - lp * 3.6 + y, Color.WHITE, Vector2(0, s))
		for k: float in [-1.0, 1.0]:
			# Trilhos dos pneus, mais claros.
			var w: Vector3 = Vector3.UP * 0.006
			c.quad(&"terra", q + lq * (k * 1.3 - 0.35) + y + w, q + lq * (k * 1.3 + 0.35) + y + w, p + lp * (k * 1.3 + 0.35) + y + w, p + lp * (k * 1.3 - 0.35) + y + w, Color(1.25, 1.2, 1.15), Vector2(3, s))
			if fmod(s, 9.0) < passo and s > 15.0 and s < total - 18.0:
				_arbustos.append(_em_pe(p + lp * k * _sorte.randf_range(5.0, 7.0) + Vector3.UP * NIVEL_MATO, _sorte.randf_range(0.12, 0.3)))
		s += passo
	add_child(c.montar(_materiais))
	# Costelas de vaca e saltos.
	var terra: StandardMaterial3D = (_materiais[&"terra"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	terra.uv1_triplanar = true
	terra.uv1_world_triplanar = true
	for i: int in 9:
		_monte(curva, 150.0 + i * 3.6, 0.1, 1.8, terra)
	for d: float in [235.0, 262.0, 380.0, 410.0]:
		_monte(curva, d, 0.55, 9.0, terra)


func _monte(curva: Curve3D, distancia: float, altura: float, comprimento: float, material: Material) -> void:
	var p: Vector3 = curva.sample_baked(distancia, true)
	var no: StaticBody3D = _lombada(p + Vector3.UP * NIVEL_MATO, altura, comprimento, material, 7.0)
	var lado: Vector3 = _lado_da_curva(curva, distancia)
	no.rotation.y = atan2(-lado.z, lado.x)
	no.add_to_group(Moto.GRUPO_TERRA)


func _lado_da_curva(curva: Curve3D, s: float) -> Vector3:
	var frente: Vector3 = (curva.sample_baked(s + 0.5, true) - curva.sample_baked(s - 0.5, true)).normalized()
	return frente.cross(Vector3.UP)


static func _tracar_rodovia() -> PackedVector3Array:
	var pontos: PackedVector3Array = []
	var dentro: Rect2 = VOLTA.grow(-RAIO_CURVA)
	var centros: Array[Vector2] = [dentro.end, Vector2(dentro.position.x, dentro.end.y), dentro.position, Vector2(dentro.end.x, dentro.position.y)]
	for i: int in 4:
		for k: int in 19:
			var p: Vector2 = centros[i] + Vector2.from_angle((i + k / 18.0) * PI / 2.0) * RAIO_CURVA
			pontos.append(Vector3(p.x, 0, p.y))
		# Reta até a próxima curva, em pedaços de uns 10 m.
		var fim: Vector2 = centros[(i + 1) % 4] + Vector2.from_angle((i + 1) * PI / 2.0) * RAIO_CURVA
		var de: Vector3 = pontos[-1]
		var ate: Vector3 = Vector3(fim.x, 0, fim.y)
		var quantos: int = roundi(de.distance_to(ate) / 10.0)
		for k: int in range(1, quantos):
			pontos.append(de.lerp(ate, float(k) / quantos))
	return pontos


## Ruas e estradas como linhas, para o mapa: [de, até, largura, é de terra].
static func caminhos() -> Array[Array]:
	var lista: Array[Array] = [[Vector2(0, INICIO_AVENIDA), Vector2(0, FIM_AVENIDA), AVENIDA, false]]
	for x: float in RUAS_X:
		if x != 0.0:
			lista.append([Vector2(x, RUAS_Z[0]), Vector2(x, RUAS_Z[-1]), RUA, false])
	for z: float in RUAS_Z:
		var ponta: float = ACESSO_X if z == RUAS_Z[-1] else BORDA_X
		lista.append([Vector2(-ponta, z), Vector2(ponta, z), RUA, false])
	for i: int in ESTRADA.size() - 1:
		lista.append([ESTRADA[i], ESTRADA[i + 1], RUA, true])
	var volta: PackedVector3Array = _tracar_rodovia()
	var inicio: Vector2 = Vector2(volta[0].x, volta[0].z)
	for i: int in range(1, volta.size() + 1):
		var p: Vector3 = volta[i % volta.size()]
		var q: Vector3 = volta[(i + 1) % volta.size()]
		var aqui: Vector2 = Vector2(p.x, p.z)
		# Reta é uma linha só.
		if i == volta.size() or absf((aqui - inicio).angle_to(Vector2(q.x, q.z) - aqui)) > 0.01:
			lista.append([inicio, aqui, RODOVIA, false])
			inicio = aqui
	return lista


## Três faixas e acostamento para cada lado, com, defensa metálica e placas.
func _fazer_rodovia() -> void:
	var total: int = rodovia.size()
	var lados: PackedVector3Array = []
	for i: int in total:
		lados.append((rodovia[(i + 1) % total] - rodovia[posmod(i - 1, total)]).normalized().cross(Vector3.UP))
	var pista: StaticBody3D = StaticBody3D.new()
	var defensa: StaticBody3D = StaticBody3D.new()
	defensa.collision_layer = CAMADA_PAREDE
	var amarelo: Color = Color(0.92, 0.68, 0.08)
	var branco: Color = Color(0.88, 0.88, 0.85)
	var c: Construtor
	var t: Construtor
	for i: int in total:
		# Um pedaço a cada 100 m: o que está fora da tela não é desenhado.
		if i % 10 == 0:
			c = Construtor.new()
			t = Construtor.new()
		var j: int = (i + 1) % total
		var p: Vector3 = rodovia[i]
		var q: Vector3 = rodovia[j]
		var trecho: Callable = func(quem: Construtor, material: StringName, de: float, ate: float, y: float, cor: Color, ponta: float) -> void:
			var fim: Vector3 = p.lerp(q, ponta)
			var lado_fim: Vector3 = lados[i].lerp(lados[j], ponta)
			var alto: Vector3 = Vector3.UP * y
			quem.quad(material, fim + lado_fim * de + alto, fim + lado_fim * ate + alto, p + lados[i] * ate + alto, p + lados[i] * de + alto, cor, Vector2(0, i * 10.0))
		var meia: float = RODOVIA / 2.0
		trecho.call(c, &"asfalto", -meia, meia, 0.0, Color(0.82, 0.82, 0.84), 1.0)
		for x: float in [-0.16, 0.16]:
			trecho.call(t, &"tinta", x - 0.06, x + 0.06, 0.012, amarelo, 1.0)
		for s: float in [-1.0, 1.0]:
			for n: int in range(1, 4):
				var x: float = s * (0.3 + n * FAIXA)
				trecho.call(t, &"tinta", x - 0.07, x + 0.07, 0.012, branco, 1.0 if n == 3 else 0.45)
		var rumo: Vector3 = (q - p).normalized()
		var giro: Basis = Basis(Vector3.UP.cross(-rumo), Vector3.UP, -rumo)
		_forma(pista, Transform3D(giro, (p + q) / 2.0 + Vector3.DOWN * 0.5), Vector3(RODOVIA, 1, p.distance_to(q) + 1.4))
		# Por fora, em toda a volta; por dentro, só nas curvas.
		var curva: bool = lados[i].distance_to(lados[j]) > 0.01
		for s: float in ([-1.0, 1.0] if curva else [-1.0]):
			var a: Vector3 = p + lados[i] * s * (meia + 0.9)
			var b: Vector3 = q + lados[j] * s * (meia + 0.9)
			for y: float in [0.5, 0.68]:
				c.barra(&"metal", a + Vector3.UP * y, b + Vector3.UP * y, 0.13, Color(0.85, 0.86, 0.88))
			c.caixa(&"metal", a + Vector3.UP * NIVEL_MATO - lados[i] * s * -0.12, Vector3(0.12, 0.78, 0.12), Color(0.7, 0.7, 0.72))
			_forma(defensa, Transform3D(giro, (a + b) / 2.0 + Vector3.UP * 0.4), Vector3(0.2, 0.9, a.distance_to(b) + 0.1))
		if i % 10 == 9 or i == total - 1:
			add_child(c.montar(_materiais))
			var tinta: MeshInstance3D = t.montar(_materiais, 350.0)
			add_child(tinta)
		if i % 50 == 25:
			_placa(p + lados[i] * (meia + 2.6), rumo, "km %d" % (i / 100.0 + 1), 1.5)
	add_child(pista)
	add_child(defensa)
	# Aviso antes de cada entrada, nos dois sentidos.
	for entrada: Vector3 in [Vector3(0, 0, VOLTA.end.y), Vector3(0, 0, VOLTA.position.y), Vector3(VOLTA.position.x, 0, RUAS_Z[-1]), Vector3(VOLTA.end.x, 0, RUAS_Z[-1])]:
		var para_dentro: Vector3 = (Vector3(0, 0, clampf(entrada.z, -500, 240)) - entrada).normalized()
		var ao_longo: Vector3 = para_dentro.cross(Vector3.UP)
		for s: float in [-1.0, 1.0]:
			# Quem vai no sentido `rumo` lê a placa à sua direita.
			var rumo: Vector3 = ao_longo * -s
			_placa(entrada - rumo * 110.0 + rumo.cross(Vector3.UP) * (RODOVIA / 2.0 + 2.8), rumo, "SERRA CLARA\n%s a 100 m" % ("à direita" if rumo.cross(Vector3.UP).dot(para_dentro) > 0.0 else "à esquerda"), 5.2)


## Placa verde lida por quem anda para `rumo`.
func _placa(pe: Vector3, rumo: Vector3, texto: String, largura: float) -> void:
	var c: Construtor = Construtor.new()
	var base: Transform3D = Transform3D(Basis(Vector3.UP.cross(-rumo), Vector3.UP, -rumo), pe + Vector3.UP * NIVEL_MATO)
	c.base = base
	var altura: float = 0.9 * (texto.count("\n") + 1)
	for s: float in [-1.0, 1.0]:
		c.caixa(&"metal", Vector3(s * largura * 0.35, 0, -0.08), Vector3(0.1, 2.0 + altura, 0.1), Color(0.6, 0.6, 0.62))
	c.caixa(&"liso", Vector3(0, 2.0, 0), Vector3(largura, altura, 0.06), Color(0.9, 0.9, 0.88))
	c.caixa(&"liso", Vector3(0, 2.04, 0.01), Vector3(largura - 0.1, altura - 0.08, 0.06), Color(0.02, 0.32, 0.17))
	add_child(c.montar(_materiais, 220.0))
	Qualidade.alcance(_letreiro(base * Transform3D(Basis.IDENTITY, Vector3(0, 2.0 + altura / 2.0, 0.06)), texto, 0.55, Color.WHITE), 0.0, 180.0)
	_parede(base * Transform3D(Basis.IDENTITY, Vector3(0, 1.0, -0.05)), Vector3(largura * 0.75, 2.0, 0.15))


func _forma(corpo: StaticBody3D, onde: Transform3D, tam: Vector3) -> void:
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tam
	var no: CollisionShape3D = CollisionShape3D.new()
	no.shape = forma
	no.transform = onde
	corpo.add_child(no)


## O que há fora da cidade: duas vilas no acesso, um posto na rodovia e sítios.
func _vilas() -> void:
	var z: float = RUAS_Z[-1]
	for s: float in [-1.0, 1.0]:
		var x: float = VILA.x if s > 0 else -VILA.y
		for lado: float in [-1.0, 1.0]:
			var r: Rect2 = Rect2(x, z + RUA / 2.0 if lado > 0 else z - RUA / 2.0 - 32.0, VILA.y - VILA.x, 32)
			_calcada_do_quarteirao(r)
			var casas: Casas = Casas.new(_sorte)
			var inicio: Vector3 = Vector3(r.end.x - CALCADA, ALTURA_CALCADA, r.position.y + CALCADA) if lado > 0 else Vector3(r.position.x + CALCADA, ALTURA_CALCADA, r.end.y - CALCADA)
			_fileira(casas, inicio, Vector3.LEFT if lado > 0 else Vector3.RIGHT, r.size.x - CALCADA * 2.0, 26.0, 0.25)
			_fechar(casas)
	_calcada_do_quarteirao(POSTO_DA_RODOVIA)
	_posto(POSTO_DA_RODOVIA)


## Árvores e arbustos fora da cidade, sempre longe das pistas.
func _mato() -> void:
	var trilha: PackedVector2Array = PackedVector2Array(ESTRADA)
	var eixo: PackedVector2Array = []
	for p: Vector3 in rodovia:
		eixo.append(Vector2(p.x, p.z))
	for i: int in 2000:
		var p: Vector2 = Vector2(_sorte.randf_range(-680, 680), _sorte.randf_range(-1020, 690))
		if absf(p.x) < 12.0 or MANOBRAS.grow(5).has_point(p) or Rect2(-BORDA_X - 4, 15, BORDA_X * 2 + 8, 270).has_point(p) \
				or Rect2(6, -128, 12, 18).has_point(p) or POSTO_DA_RODOVIA.grow(4).has_point(p) or absf(p.y - RUAS_Z[-1]) < 8.0 \
				or (absf(p.y - RUAS_Z[-1]) < 40.0 and absf(p.x) > VILA.x - 4.0 and absf(p.x) < VILA.y + 4.0):
			continue
		var na_pista: bool = false
		for q: Vector2 in eixo:
			na_pista = na_pista or p.distance_squared_to(q) < 540.0
		if na_pista:
			continue
		var perto: float = INF
		for k: int in trilha.size() - 1:
			perto = minf(perto, p.distance_to(Geometry2D.get_closest_point_to_segment(p, trilha[k], trilha[k + 1])))
		if perto < 17.0:
			continue
		if i % 3 == 0:
			_arbustos.append(_em_pe(Vector3(p.x, NIVEL_MATO, p.y), _sorte.randf_range(0.2, 0.45)))
		else:
			_arvores.append(_em_pe(Vector3(p.x, NIVEL_MATO, p.y), _sorte.randf_range(1.3, 2.6)))
	_plantar("arvore", _arvores, 260.0)
	_plantar("arbusto", _arbustos, 130.0)
	for t: Transform3D in _arvores:
		if MUNDO.has_point(Vector2(t.origin.x, t.origin.z)):
			_cilindro_solido(t.origin, 0.16 * t.basis.get_scale().x, 2.5, CAMADA_PAREDE)
	var c: Construtor = Construtor.new()
	for s: float in [-1.0, 1.0]:
		var x: float = s * 13.0
		if s < 0:
			_cerca(c, Vector3(x, NIVEL_MATO, 10), Vector3(x, NIVEL_MATO, -8))
			_cerca(c, Vector3(x, NIVEL_MATO, -30), Vector3(x, NIVEL_MATO, -418))
			_cerca(c, Vector3(x, NIVEL_MATO, -440), Vector3(x, NIVEL_MATO, FIM_AVENIDA + 8.0))
		else:
			_cerca(c, Vector3(x, NIVEL_MATO, 10), Vector3(x, NIVEL_MATO, -48))
			_cerca(c, Vector3(x, NIVEL_MATO, -202), Vector3(x, NIVEL_MATO, FIM_AVENIDA + 8.0))
	add_child(c.montar(_materiais))


## Um MultiMesh por região, para o que está fora da tela não ser desenhado.
func _plantar(nome: String, lugares: Array[Transform3D], alcance: float) -> void:
	var malha: Mesh = _malha(nome)
	for i: int in malha.get_surface_count():
		var m: StandardMaterial3D = malha.surface_get_material(i) as StandardMaterial3D
		if m.resource_name == "Folhas":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = true
			m.backlight = Color(0.25, 0.32, 0.1)
	# Malha, de onde e até onde aparece.
	var niveis: Array[Array] = [[malha, 0.0, alcance]]
	if nome == "arvore":
		var foto: StandardMaterial3D = StandardMaterial3D.new()
		foto.albedo_texture = load(LONGE + "arvore_foto.png")
		# Sem a sombra das próprias folhas, a foto sairia mais clara que a árvore.
		foto.albedo_color = Color(0.62, 0.62, 0.62)
		foto.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		foto.alpha_scissor_threshold = 0.4
		niveis = [[malha, 0.0, ARVORE_MEDIA], [load(LONGE + "arvore_media.res"), ARVORE_MEDIA, ARVORE_LONGE], [load(LONGE + "arvore_longe.res"), ARVORE_LONGE, ARVORE_FIM]]
		for i: int in malha.get_surface_count():
			if malha.surface_get_material(i).resource_name == "Folhas":
				_vestir(niveis[1][0], "Folhas", malha.surface_get_material(i))
		_vestir(niveis[1][0], "Tronco", _materiais[&"liso"])
		_vestir(niveis[2][0], "Folhas", foto)
	var regioes: Dictionary[Vector2i, Array] = {}
	for t: Transform3D in lugares:
		var chave: Vector2i = Vector2i(floori(t.origin.x / REGIAO), floori(t.origin.z / REGIAO))
		if chave not in regioes:
			regioes[chave] = []
		regioes[chave].append(t)
	for chave: Vector2i in regioes:
		for nivel: Array in niveis:
			var multi: MultiMesh = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = nivel[0]
			multi.instance_count = regioes[chave].size()
			for i: int in multi.instance_count:
				multi.set_instance_transform(i, regioes[chave][i])
			var no: MultiMeshInstance3D = MultiMeshInstance3D.new()
			no.multimesh = multi
			Qualidade.alcance(no, nivel[1], nivel[2])
			add_child(no)


static func _vestir(malha: ArrayMesh, superficie: String, material: Material) -> void:
	for i: int in malha.get_surface_count():
		if malha.surface_get_name(i) == superficie:
			malha.surface_set_material(i, material)


## Serra ao fundo, só para ver.
func _morros() -> void:
	var ruido: FastNoiseLite = FastNoiseLite.new()
	ruido.seed = 5
	ruido.frequency = 0.0035
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var voltas: int = 12
	var gomos: int = 160
	for j: int in voltas + 1:
		var raio: float = 1.0 + 1.7 * j / voltas
		for i: int in gomos + 1:
			var a: float = i * TAU / gomos
			var p: Vector3 = Vector3(cos(a) * 900.0 * raio, 0, -165.0 + sin(a) * 1120.0 * raio)
			var n: float = ruido.get_noise_2d(p.x, p.z) * 0.5 + 0.5
			p.y = -1.0 + smoothstep(0.0, 1.0, float(j) / voltas) * (40.0 + 230.0 * n * n) * (0.6 + 0.4 * sin(a * 3.0))
			st.set_uv(Vector2(p.x, p.z) * 0.15)
			st.set_color(Color(0.42, 0.55, 0.36).lerp(Color(0.62, 0.68, 0.4), ruido.get_noise_2d(p.x * 4.0, p.z * 4.0) * 0.5 + 0.5))
			st.add_vertex(p)
	for j: int in voltas:
		for i: int in gomos:
			var k: int = j * (gomos + 1) + i
			for v: int in [k, k + gomos + 1, k + 1, k + 1, k + gomos + 1, k + gomos + 2]:
				st.add_index(v)
	st.generate_normals()
	st.generate_tangents()
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = st.commit()
	no.material_override = _materiais[&"mato"]
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _portal() -> void:
	var c: Construtor = Construtor.new()
	for x: float in [-9.2, 9.2]:
		c.caixa(&"tijolo", Vector3(x, NIVEL_MATO, 12), Vector3(1.4, 6.4, 1.4))
		c.caixa(&"liso", Vector3(x, 6.3, 12), Vector3(1.7, 0.25, 1.7), Color(0.9, 0.88, 0.82))
		_parede(Transform3D(Basis.IDENTITY, Vector3(x, 2, 12)), Vector3(1.4, 4, 1.4))
	c.duas_aguas(Vector3(0, 6.5, 12), 19.5, 2.0, 0.8, 0.4, &"reboco", Color(0.95, 0.93, 0.85))
	c.caixa(&"liso", Vector3(0, 5.2, 12), Vector3(17, 1.25, 0.35), Color(0.12, 0.3, 0.2))
	add_child(c.montar(_materiais))
	_letreiro(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 5.8, 11.8)), "BEM-VINDO A " + NOME, 0.85, Color(1, 0.95, 0.8))
	_letreiro(Transform3D(Basis.IDENTITY, Vector3(0, 5.8, 12.2)), "BOA VIAGEM · " + NOME, 0.85, Color(1, 0.95, 0.8))


func _cerca(c: Construtor, de: Vector3, ate: Vector3) -> void:
	var quantos: int = maxi(int(de.distance_to(ate) / 4.0), 1)
	for i: int in quantos + 1:
		c.caixa(&"liso", de.lerp(ate, float(i) / quantos), Vector3(0.11, 1.35, 0.11), Color(0.42, 0.33, 0.25))
	for y: float in [0.4, 0.8, 1.2]:
		c.barra(&"liso", de + Vector3.UP * y, ate + Vector3.UP * y, 0.015, Color(0.5, 0.5, 0.5))


func _carro(onde: Vector3, giro: float) -> void:
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = _malha("carro")
	no.transform = Transform3D(Basis(Vector3.UP, giro), onde)
	Qualidade.alcance(no, 0.0, CARRO_CHEIO)
	var longe: MeshInstance3D = MeshInstance3D.new()
	longe.mesh = load(LONGE + "carro_longe.res") as Mesh
	longe.transform = no.transform
	Qualidade.alcance(longe, CARRO_CHEIO, ALCANCE_CARRO)
	for i: int in no.mesh.get_surface_count():
		if no.mesh.surface_get_material(i).resource_name == "Pintura":
			var pintura: StandardMaterial3D = no.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
			pintura.albedo_color = CORES_CARRO[_sorte.randi_range(0, CORES_CARRO.size() - 1)]
			no.set_surface_override_material(i, pintura)
			for k: int in longe.mesh.get_surface_count():
				longe.set_surface_override_material(k, pintura if (longe.mesh as ArrayMesh).surface_get_name(k) == "Pintura" else _materiais[&"liso"])
	add_child(no)
	add_child(longe)
	_parede(Transform3D(Basis(Vector3.UP, giro), onde + Vector3.UP * 0.7), Vector3(1.6, 1.4, 3.8))


func _malha(nome: String) -> Mesh:
	var cena: Node = (load(OBJETOS + nome + ".glb") as PackedScene).instantiate()
	var malha: Mesh = (cena.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	cena.free()
	return malha


func _em_pe(onde: Vector3, escala: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _sorte.randf() * TAU).scaled(Vector3(1, _sorte.randf_range(0.9, 1.15), 1) * escala), onde)


func _chao(c: Construtor, material: StringName, r: Rect2, y: float, cor: Color = Color.WHITE) -> void:
	c.quad(material, Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), cor, r.position)


func _faixa(c: Construtor, r: Rect2, cor: Color) -> void:
	_chao(c, &"tinta", r, 0.012, cor)


func _piso(r: Rect2, y: float) -> StaticBody3D:
	return _parede(Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, y - 0.5, r.get_center().y)), Vector3(r.size.x, 1, r.size.y), Moto.CAMADA_PISO)


func _parede(onde: Transform3D, tam: Vector3, camada: int = CAMADA_PAREDE) -> StaticBody3D:
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tam
	return _invisivel(onde, forma, camada)


func _cilindro_solido(pe: Vector3, raio: float, altura: float, camada: int = CAMADA_PAREDE) -> void:
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = raio
	forma.height = altura
	_invisivel(Transform3D(Basis.IDENTITY, pe + Vector3.UP * altura / 2.0), forma, camada)


func _invisivel(onde: Transform3D, forma: Shape3D, camada: int) -> StaticBody3D:
	var corpo: StaticBody3D = StaticBody3D.new()
	corpo.transform = onde
	corpo.collision_layer = camada
	var no: CollisionShape3D = CollisionShape3D.new()
	no.shape = forma
	corpo.add_child(no)
	add_child(corpo)
	return corpo


func _letreiro(onde: Transform3D, conteudo: String, altura: float, cor: Color) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = conteudo
	l.font_size = 96
	l.pixel_size = altura / 96.0
	l.outline_size = 0
	l.modulate = cor
	l.double_sided = false
	l.transform = onde
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(l)
	return l
