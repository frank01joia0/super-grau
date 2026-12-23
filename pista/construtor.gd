class_name Construtor
extends RefCounted
## Junta muitas peças em uma malha só, com uma superfície por material.
## As peças são dadas no espaço de `base`; o UV sai em metros.

var base: Transform3D = Transform3D.IDENTITY

var _superficies: Dictionary[StringName, SurfaceTool] = {}


func vazio() -> bool:
	return _superficies.is_empty()


## Quatro cantos em sentido horário, vistos de frente. `u` e `v`: tamanho em metros.
func quad(material: StringName, a: Vector3, b: Vector3, c: Vector3, d: Vector3, cor: Color = Color.WHITE,
		desvio_uv: Vector2 = Vector2.ZERO) -> void:
	var st: SurfaceTool = _superficie(material)
	var normal: Vector3 = (base.basis * (c - a).cross(b - a)).normalized()
	var u: float = a.distance_to(b)
	var v: float = b.distance_to(c)
	var pontos: Array[Vector3] = [a, b, c, a, c, d]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, 0), Vector2(u, v), Vector2(0, v)]
	for i: int in 6:
		st.set_color(cor)
		st.set_normal(normal)
		st.set_uv(uvs[i] + desvio_uv)
		st.add_vertex(base * pontos[i])


func triangulo(material: StringName, a: Vector3, b: Vector3, c: Vector3, cor: Color = Color.WHITE) -> void:
	var st: SurfaceTool = _superficie(material)
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var lado: Vector3 = Vector3.UP.cross(normal).normalized()
	for p: Vector3 in [a, b, c]:
		st.set_color(cor)
		st.set_normal((base.basis * normal).normalized())
		st.set_uv(Vector2(p.dot(lado), -p.y))
		st.add_vertex(base * p)


## Caixa sem fundo. `centro` é o meio da base.
func caixa(material: StringName, centro: Vector3, tam: Vector3, cor: Color = Color.WHITE, topo: bool = true) -> void:
	var a: Vector3 = centro - Vector3(tam.x, 0, tam.z) / 2.0
	var b: Vector3 = a + tam
	quad(material, Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), cor)
	quad(material, Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), cor)
	quad(material, Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), cor)
	quad(material, Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z), cor)
	if topo:
		quad(material, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), cor)


func cilindro(material: StringName, centro: Vector3, raio: float, altura: float, cor: Color = Color.WHITE,
		lados: int = 12, raio_topo: float = -1.0) -> void:
	var rt: float = raio if raio_topo < 0.0 else raio_topo
	var alto: Vector3 = centro + Vector3.UP * altura
	for i: int in lados:
		var a: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / lados)
		var b: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / lados)
		quad(material, alto + a * rt, alto + b * rt, centro + b * raio, centro + a * raio, cor)
		if rt > 0.0:
			triangulo(material, alto, alto + b * rt, alto + a * rt, cor)


## Barra fina de um ponto a outro.
func barra(material: StringName, de: Vector3, ate: Vector3, grossura: float, cor: Color) -> void:
	var d: Vector3 = (ate - de).normalized()
	var lado: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * grossura / 2.0
	var cima: Vector3 = lado.cross(d).normalized() * grossura / 2.0
	var cantos: Array[Vector3] = [lado + cima, cima - lado, -lado - cima, lado - cima]
	for i: int in 4:
		var p: Vector3 = cantos[i]
		var q: Vector3 = cantos[(i + 1) % 4]
		quad(material, de + p, de + q, ate + q, ate + p, cor)


## Telhado de duas águas com a cumeeira ao longo de X. `centro` no alto da parede.
func duas_aguas(centro: Vector3, largura: float, fundo: float, altura: float, beiral: float, parede: StringName, cor: Color) -> void:
	var x: float = largura / 2.0 + beiral
	var z: float = fundo / 2.0
	var queda: float = altura / z * beiral
	for s: float in [-1.0, 1.0]:
		var cume_e: Vector3 = centro + Vector3(-x * s, altura, 0)
		var cume_d: Vector3 = centro + Vector3(x * s, altura, 0)
		var pe_d: Vector3 = centro + Vector3(x * s, -queda, (z + beiral) * s)
		var pe_e: Vector3 = centro + Vector3(-x * s, -queda, (z + beiral) * s)
		quad(&"telha", cume_e, cume_d, pe_d, pe_e)
		var esp: Vector3 = Vector3.DOWN * 0.12
		quad(&"liso", pe_e, pe_d, pe_d + esp, pe_e + esp, Color(0.5, 0.3, 0.2))
		quad(&"liso", cume_d + esp, cume_e + esp, pe_e + esp, pe_d + esp, Color(0.55, 0.42, 0.3))
		for lado: Array in [[cume_d, pe_d], [pe_e, cume_e]]:
			var p: Vector3 = lado[0]
			var q: Vector3 = lado[1]
			quad(&"liso", p, q, q + esp, p + esp, Color(0.5, 0.3, 0.2))
	for s: float in [-1.0, 1.0]:
		var xp: float = largura / 2.0 * s
		triangulo(parede, centro + Vector3(xp, altura, 0), centro + Vector3(xp, 0, -z * s), centro + Vector3(xp, 0, z * s), cor)
	barra(&"liso", centro + Vector3(-x, altura + 0.03, 0), centro + Vector3(x, altura + 0.03, 0), 0.2, Color(0.55, 0.25, 0.15))


func montar(materiais: Dictionary[StringName, Material], alcance: float = 0.0) -> MeshInstance3D:
	var malha: ArrayMesh = ArrayMesh.new()
	for nome: StringName in _superficies:
		var st: SurfaceTool = _superficies[nome]
		st.index()
		st.generate_tangents()
		st.commit(malha)
		malha.surface_set_material(malha.get_surface_count() - 1, materiais[nome])
	var no: MeshInstance3D = MeshInstance3D.new()
	no.mesh = malha
	if alcance > 0.0:
		Qualidade.alcance(no, 0.0, alcance)
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return no


func _superficie(material: StringName) -> SurfaceTool:
	if material not in _superficies:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_superficies[material] = st
	return _superficies[material]
