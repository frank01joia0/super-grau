class_name Minimapa
extends Control
## Mapa redondo do lugar em volta, com a frente da moto para cima.

const FONTE: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
## Metros do centro à borda.
const ALCANCE: float = 210.0
const FUNDO: Color = Color(0.1, 0.16, 0.11, 0.8)
const RUA: Color = Color(0.82, 0.84, 0.86)
const TERRA: Color = Color(0.72, 0.5, 0.33)
const AMARELO: Color = Color(1, 0.76, 0.1)
const AMIGO: Color = Color(0.35, 0.75, 1.0)

@export var moto: Moto
@export var partida: Partida
@export var remotas: MotosRemotas

static var _caminhos: Array[Array] = Cidade.caminhos()

var _frente: Vector2 = Vector2.UP


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var meio: Vector2 = size / 2.0
	var raio: float = size.x / 2.0
	var eu: Transform3D = moto.get_global_transform_interpolated()
	var frente: Vector2 = Vector2(-eu.basis.z.x, -eu.basis.z.z)
	# Caída ou quase de pé, a moto não diz para onde aponta.
	if not moto.caido and frente.length() > 0.2:
		_frente = frente
	var no_mapa: Transform2D = para_o_mapa(Vector2(eu.origin.x, eu.origin.z), _frente, raio)
	draw_circle(meio, raio, FUNDO, true, -1.0, true)
	for c: Array in _caminhos:
		var trecho: PackedVector2Array = cortar(no_mapa * (c[0] as Vector2), no_mapa * (c[1] as Vector2), raio - 2.0)
		if not trecho.is_empty():
			draw_line(meio + trecho[0], meio + trecho[1], TERRA if c[3] else RUA, maxf(c[2] * raio / ALCANCE, 2.5))
	draw_arc(meio, raio, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 2.0, true)
	var norte: Vector2 = no_mapa.basis_xform(Vector2.UP).normalized() * (raio - 11.0)
	draw_string(FONTE, meio + norte + Vector2(-5, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.8))
	for outra: MotosRemotas.Remota in remotas.remotas.values():
		if outra.moto.visible:
			var onde: Vector3 = outra.moto.global_position
			draw_circle(meio + (no_mapa * Vector2(onde.x, onde.z)).limit_length(raio - 5.0), 5.0, AMIGO, true, -1.0, true)
	var alvo: Vector3 = partida.alvo()
	if alvo.is_finite():
		var ate: Vector2 = no_mapa * Vector2(alvo.x, alvo.z)
		var preso: Vector2 = meio + ate.limit_length(raio - 7.0)
		draw_circle(preso, 8.0, Color(0.06, 0.07, 0.09), true, -1.0, true)
		draw_circle(preso, 6.0, AMARELO, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([meio + Vector2(0, -10), meio + Vector2(7, 8), meio + Vector2(0, 4), meio + Vector2(-7, 8)]), Color.WHITE)


## Leva (x, z) do mundo para a tela, com a moto em (0, 0) e `frente` para cima.
static func para_o_mapa(onde: Vector2, frente: Vector2, raio: float) -> Transform2D:
	return Transform2D(frente.angle_to(Vector2.UP), Vector2.ZERO).scaled(Vector2.ONE * raio / ALCANCE) * Transform2D(0.0, -onde)


## O pedaço do segmento dentro do círculo de centro (0, 0); vazio se passa por fora.
static func cortar(de: Vector2, ate: Vector2, raio: float) -> PackedVector2Array:
	var d: Vector2 = ate - de
	var a: float = d.length_squared()
	var b: float = de.dot(d)
	var delta: float = b * b - a * (de.length_squared() - raio * raio)
	if a == 0.0 or delta <= 0.0:
		return []
	var t0: float = maxf((-b - sqrt(delta)) / a, 0.0)
	var t1: float = minf((-b + sqrt(delta)) / a, 1.0)
	return [de + d * t0, de + d * t1] if t0 < t1 else []
