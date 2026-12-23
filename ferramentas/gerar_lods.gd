extends Node
## Gera os modelos de média e longa distância a partir dos .glb. Precisa de tela, para fotografar a árvore:
##   godot --path . ferramentas/gerar_lods.tscn
## Depois rode `godot --path . --import`.

const DESTINO: String = "res://modelos/longe/"
## Tamanho da grade (m): vértices na mesma célula viram um só. É também o maior erro de forma.
const GRADE_MEDIA: float = 0.028
const GRADE_LONGE: float = 0.07
## Superfícies que mudam de cor ou acendem; as outras viram uma só, com a cor no vértice.
const VIVAS: Array[String] = ["Pintura", "Farol", "Lanterna", "PiscaE", "PiscaD"]
const VIVAS_LONGE: Array[String] = ["Pintura", "Farol", "Lanterna"]
## Partes que se movem na média distância.
const PARTES: Array[String] = ["RodaDianteira", "Direcao", "RodaTraseira"]
const FOTO: int = 512
## Peças da oficina, que não vêm na moto original.
const DA_OFICINA: Array[String] = ["PonteiraEsportiva", "Cano", "Turbo"]

var _imagens: Dictionary[Texture2D, Image] = {}


## Uma superfície em construção: junta triângulos e depois os vértices de cada célula.
class Monte:
	var pontos: PackedVector3Array = []
	var normais: PackedVector3Array = []
	var cores: PackedColorArray = []
	var ossos: PackedInt32Array = []
	var pesos: PackedFloat32Array = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DESTINO))
	for id: String in Catalogo.ids():
		_moto(id)
	_piloto()
	_carro()
	_arvore_media()
	await _arvore_longe()
	get_tree().quit()


func _moto(id: String) -> void:
	var modelo: Node3D = _abrir("res://modelos/%s.glb" % id)
	var tudo: Dictionary[String, Monte] = {}
	var partes: Dictionary[String, Dictionary] = {}
	for malha: MeshInstance3D in _malhas(modelo):
		if String(malha.name) in DA_OFICINA:
			continue
		_juntar(tudo, malha, _ate(malha, modelo), VIVAS_LONGE)
		var parte: Node = malha
		while parte != modelo and String(parte.name) not in PARTES:
			parte = parte.get_parent()
		var nome: String = "Corpo" if parte == modelo else String(parte.name)
		if nome not in partes:
			var novos: Dictionary[String, Monte] = {}
			partes[nome] = novos
		_juntar(partes[nome], malha, _ate(malha, parte as Node3D), VIVAS)
	for nome: String in partes:
		_gravar("%s_%s" % [id, nome], partes[nome], GRADE_MEDIA)
	_gravar(id + "_longe", tudo, GRADE_LONGE)
	modelo.free()


func _piloto() -> void:
	var modelo: Node3D = _abrir("res://modelos/piloto.glb")
	for caso: Array in [["piloto_media", 0.022], ["piloto_longe", 0.075]]:
		var montes: Dictionary[String, Monte] = {}
		for malha: MeshInstance3D in _malhas(modelo):
			_juntar(montes, malha, Transform3D.IDENTITY, [])
		_gravar(caso[0], montes, caso[1])
	modelo.free()


func _carro() -> void:
	var modelo: Node3D = _abrir("res://modelos/cenario/carro.glb")
	var montes: Dictionary[String, Monte] = {}
	for malha: MeshInstance3D in _malhas(modelo):
		_juntar(montes, malha, _ate(malha, modelo), ["Pintura"])
	_gravar("carro_longe", montes, 0.1)
	modelo.free()


## Tronco na grade; de cada três folhas, uma, maior.
func _arvore_media() -> void:
	var modelo: Node3D = _abrir("res://modelos/cenario/arvore.glb")
	var original: MeshInstance3D = _malhas(modelo)[0]
	var malha: ArrayMesh = ArrayMesh.new()
	for i: int in original.mesh.get_surface_count():
		var a: Array = original.mesh.surface_get_arrays(i)
		if original.mesh.surface_get_material(i).resource_name != "Folhas":
			var montes: Dictionary[String, Monte] = {}
			_juntar(montes, original, Transform3D.IDENTITY, [], i)
			_por(malha, "Tronco", montes["Cores"], 0.12)
			continue
		var pontos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var ilha: PackedInt32Array = _ilhas(pontos.size(), indices)
		var centro: Dictionary[int, Vector3] = {}
		var conta: Dictionary[int, int] = {}
		for v: int in pontos.size():
			centro[ilha[v]] = centro.get(ilha[v], Vector3.ZERO) + pontos[v]
			conta[ilha[v]] = conta.get(ilha[v], 0) + 1
		var ficam: Dictionary[int, bool] = {}
		var n: int = 0
		for k: int in conta:
			centro[k] /= conta[k]
			if n % 3 == 0:
				ficam[k] = true
			n += 1
		for v: int in pontos.size():
			pontos[v] = centro[ilha[v]] + (pontos[v] - centro[ilha[v]]) * 1.65
		var novos: PackedInt32Array = []
		for t: int in range(0, indices.size(), 3):
			if ilha[indices[t]] in ficam:
				novos.append_array(indices.slice(t, t + 3))
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: int in novos:
			st.set_normal(a[Mesh.ARRAY_NORMAL][v])
			st.set_uv(a[Mesh.ARRAY_TEX_UV][v])
			st.add_vertex(pontos[v])
		st.index()
		st.commit(malha)
		malha.surface_set_name(malha.get_surface_count() - 1, "Folhas")
	_salvar("arvore_media", malha)
	modelo.free()


## Duas fotos em cruz: da frente e de lado.
func _arvore_longe() -> void:
	var modelo: Node3D = _abrir("res://modelos/cenario/arvore.glb")
	var malha: MeshInstance3D = _malhas(modelo)[0]
	for i: int in malha.mesh.get_surface_count():
		var m: StandardMaterial3D = malha.mesh.surface_get_material(i) as StandardMaterial3D
		if m.resource_name == "Folhas":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var caixa: AABB = malha.get_aabb()
	var lado: float = maxf(caixa.size.y, maxf(caixa.size.x, caixa.size.z)) * 1.02
	var meio: Vector3 = Vector3(caixa.get_center().x, caixa.position.y + lado / 2.0, caixa.get_center().z)
	var tela: SubViewport = SubViewport.new()
	tela.size = Vector2i(FOTO, FOTO)
	tela.own_world_3d = true
	tela.transparent_bg = true
	tela.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(tela)
	modelo.reparent(tela)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = lado
	tela.add_child(camera)
	var folha: Image = Image.create(FOTO * 2, FOTO, false, Image.FORMAT_RGBA8)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 2:
		var base: Basis = Basis(Vector3.UP, i * PI / 2.0)
		camera.transform = Transform3D(base, meio + base.z * 20.0)
		for espera: int in 4:
			await RenderingServer.frame_post_draw
		var foto: Image = tela.get_texture().get_image()
		foto.convert(Image.FORMAT_RGBA8)
		folha.blit_rect(foto, Rect2i(0, 0, FOTO, FOTO), Vector2i(i * FOTO, 0))
		# Ida e volta: em face dupla o motor inverteria a normal e o verso ficaria escuro.
		for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1),
				Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0)]:
			# Normal para cima: a luz fica igual dos dois lados.
			st.set_normal((Vector3.UP + base.x * (canto.x - 0.5)).normalized())
			st.set_uv(Vector2((canto.x + i) / 2.0, canto.y))
			st.add_vertex(meio + (base.x * (canto.x - 0.5) + Vector3.UP * (0.5 - canto.y)) * lado)
	folha.fix_alpha_edges()
	folha.save_png(DESTINO + "arvore_foto.png")
	st.index()
	var cruz: ArrayMesh = st.commit()
	cruz.surface_set_name(0, "Folhas")
	_salvar("arvore_longe", cruz)


func _abrir(caminho: String) -> Node3D:
	var modelo: Node3D = (load(caminho) as PackedScene).instantiate() as Node3D
	add_child(modelo)
	return modelo


func _malhas(modelo: Node3D) -> Array[MeshInstance3D]:
	var lista: Array[MeshInstance3D] = []
	lista.assign(modelo.find_children("*", "MeshInstance3D", true, false))
	return lista


func _ate(no: Node3D, pai: Node3D) -> Transform3D:
	return pai.global_transform.affine_inverse() * no.global_transform


func _juntar(montes: Dictionary[String, Monte], no: MeshInstance3D, onde: Transform3D, vivas: Array, so: int = -1) -> void:
	for i: int in no.mesh.get_surface_count():
		if so >= 0 and i != so:
			continue
		var m: StandardMaterial3D = no.mesh.surface_get_material(i) as StandardMaterial3D
		# Vidro de longe não faz falta.
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.albedo_color.a < 0.9:
			continue
		var viva: bool = m.resource_name in vivas
		var nome: String = m.resource_name if viva else "Cores"
		if nome not in montes:
			montes[nome] = Monte.new()
		var monte: Monte = montes[nome]
		var a: Array = no.mesh.surface_get_arrays(i)
		var imagem: Image = _imagem(m.albedo_texture)
		for v: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
			monte.pontos.append(onde * (a[Mesh.ARRAY_VERTEX][v] as Vector3))
			monte.normais.append((onde.basis * (a[Mesh.ARRAY_NORMAL][v] as Vector3)).normalized())
			var cor: Color = Color.WHITE if viva else m.albedo_color
			if imagem and not viva:
				var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][v]
				cor *= imagem.get_pixel(int(fposmod(uv.x, 1.0) * imagem.get_width()) % imagem.get_width(), int(fposmod(uv.y, 1.0) * imagem.get_height()) % imagem.get_height())
			# Sombra dos cantos, gravada no modelo.
			if a[Mesh.ARRAY_COLOR] != null and not viva:
				cor *= (a[Mesh.ARRAY_COLOR][v] as Color).linear_to_srgb()
			monte.cores.append(cor)
			if a[Mesh.ARRAY_BONES] != null:
				monte.ossos.append_array((a[Mesh.ARRAY_BONES] as PackedInt32Array).slice(v * 4, v * 4 + 4))
				monte.pesos.append_array((a[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).slice(v * 4, v * 4 + 4))


## Reduzida: a cor de um ponto da textura cheia seria um grão, não a cor da região.
func _imagem(textura: Texture2D) -> Image:
	if textura == null:
		return null
	if textura not in _imagens:
		var imagem: Image = textura.get_image()
		if imagem.is_compressed():
			imagem.decompress()
		imagem.resize(128, 128, Image.INTERPOLATE_TRILINEAR)
		_imagens[textura] = imagem
	return _imagens[textura]


func _gravar(nome: String, montes: Dictionary[String, Monte], grade: float) -> void:
	var malha: ArrayMesh = ArrayMesh.new()
	for superficie: String in montes:
		# Uma lanterna some em grade grossa, e é ela que se vê de longe.
		_por(malha, superficie, montes[superficie], grade if superficie in ["Cores", "Pintura"] else GRADE_MEDIA)
	_salvar(nome, malha)


## Junta os vértices de cada célula e descarta os triângulos que somem ou se repetem.
func _por(malha: ArrayMesh, superficie: String, monte: Monte, grade: float) -> void:
	var celulas: Dictionary[Array, int] = {}
	var pontos: PackedVector3Array = []
	var normais: PackedVector3Array = []
	var cores: PackedColorArray = []
	var ossos: PackedInt32Array = []
	var pesos: PackedFloat32Array = []
	var conta: PackedInt32Array = []
	var de: PackedInt32Array = []
	for v: int in monte.pontos.size():
		var n: Vector3 = monte.normais[v]
		# A face mais próxima da normal separa os dois lados de uma chapa fina e mantém as quinas.
		var eixo: int = n.abs().max_axis_index()
		var chave: Array = [Vector3i((monte.pontos[v] / grade).round()), eixo * 2 + int(n[eixo] > 0.0)]
		if chave not in celulas:
			celulas[chave] = pontos.size()
			pontos.append(Vector3.ZERO)
			normais.append(Vector3.ZERO)
			cores.append(Color(0, 0, 0, 0))
			conta.append(0)
			if not monte.ossos.is_empty():
				ossos.append_array(monte.ossos.slice(v * 4, v * 4 + 4))
				pesos.append_array(monte.pesos.slice(v * 4, v * 4 + 4))
		var c: int = celulas[chave]
		pontos[c] += monte.pontos[v]
		normais[c] += n
		cores[c] += monte.cores[v]
		conta[c] += 1
		de.append(c)
	for c: int in pontos.size():
		pontos[c] /= conta[c]
		normais[c] = normais[c].normalized() if normais[c].length() > 0.001 else Vector3.UP
		cores[c] = cores[c] / float(conta[c])
	var indices: PackedInt32Array = []
	var vistos: Dictionary[Vector3i, bool] = {}
	for t: int in range(0, de.size(), 3):
		var tri: Array[int] = [de[t], de[t + 1], de[t + 2]]
		var p: Vector3 = pontos[tri[0]]
		if (pontos[tri[1]] - p).cross(pontos[tri[2]] - p).length() < grade * grade * 0.02:
			continue
		var ordem: Array[int] = tri.duplicate()
		ordem.sort()
		var chave: Vector3i = Vector3i(ordem[0], ordem[1], ordem[2])
		if chave not in vistos:
			vistos[chave] = true
			indices.append_array(PackedInt32Array(tri))
	if indices.is_empty():
		return
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pontos
	a[Mesh.ARRAY_NORMAL] = normais
	if superficie not in VIVAS:
		a[Mesh.ARRAY_COLOR] = cores
	if not ossos.is_empty():
		a[Mesh.ARRAY_BONES] = ossos
		a[Mesh.ARRAY_WEIGHTS] = pesos
	a[Mesh.ARRAY_INDEX] = indices
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	malha.surface_set_name(malha.get_surface_count() - 1, superficie)


## Número da folha de cada vértice.
func _ilhas(quantos: int, indices: PackedInt32Array) -> PackedInt32Array:
	var pai: PackedInt32Array = PackedInt32Array(range(quantos))
	var raiz: Callable = func(v: int) -> int:
		while pai[v] != v:
			pai[v] = pai[pai[v]]
			v = pai[v]
		return v
	for t: int in range(0, indices.size(), 3):
		for k: int in [1, 2]:
			pai[raiz.call(indices[t + k])] = raiz.call(indices[t])
	for v: int in quantos:
		pai[v] = raiz.call(v)
	return pai


func _salvar(nome: String, malha: ArrayMesh) -> void:
	# O Godot ainda reduz cada nível aos poucos, conforme o tamanho na tela.
	var redutor: ImporterMesh = ImporterMesh.new()
	for i: int in malha.get_surface_count():
		redutor.add_surface(Mesh.PRIMITIVE_TRIANGLES, malha.surface_get_arrays(i), [], {}, null, malha.surface_get_name(i))
	redutor.generate_lods(60.0, 25.0, [])
	malha = redutor.get_mesh()
	var erro: Error = ResourceSaver.save(malha, DESTINO + nome + ".res", ResourceSaver.FLAG_COMPRESS)
	var tri: int = 0
	for i: int in malha.get_surface_count():
		@warning_ignore("integer_division")
		tri += malha.surface_get_array_index_len(i) / 3
	print("%s: %d triângulos, %d superfícies, %s" % [nome, tri, malha.get_surface_count(), error_string(erro)])
