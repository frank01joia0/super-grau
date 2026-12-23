extends Control
## Barra do ângulo de grau ou RL, com a zona do ponto de equilíbrio em verde.

const FAIXA: float = 1.4
const MEIA_ZONA: float = deg_to_rad(10.0)

var angulo: float = 0.0
var ponto: float = 1.0


func mostrar(novo_angulo: float, novo_ponto: float) -> void:
	angulo = novo_angulo
	ponto = novo_ponto
	queue_redraw()


func _draw() -> void:
	var maximo: float = ponto * FAIXA
	var inicio: float = (ponto - MEIA_ZONA) / maximo * size.x
	var fim: float = (ponto + MEIA_ZONA) / maximo * size.x
	var barra: Rect2 = Rect2(0, 6, size.x, size.y - 12)
	draw_rect(barra, Color(1, 1, 1, 0.16))
	draw_rect(Rect2(inicio, 6, fim - inicio, barra.size.y), Color(0.2, 0.8, 0.36))
	draw_rect(Rect2(fim, 6, size.x - fim, barra.size.y), Color(1, 0.3, 0.22))
	draw_rect(Rect2(ponto / maximo * size.x - 1, 6, 2, barra.size.y), Color.WHITE)
	# Ponteiro inclinado, como o resto da interface.
	var x: float = clampf(angulo / maximo, 0.0, 1.0) * size.x
	var ponteiro: PackedVector2Array = [Vector2(x - 2, 0), Vector2(x + 8, 0), Vector2(x + 2, size.y), Vector2(x - 8, size.y)]
	draw_colored_polygon(ponteiro, Color(1, 0.76, 0.1))
	draw_polyline(ponteiro + PackedVector2Array([ponteiro[0]]), Color(0.06, 0.07, 0.09), 2.0, true)
