extends Control
## O nome do jogo: GRAU empina a partir da faixa da rua.

const FONTE: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
const AMARELO: Color = Color(1, 0.76, 0.1)
const BRANCO: Color = Color(0.96, 0.96, 0.94)
const EMPINO: float = deg_to_rad(-9.0)
const CORPO: int = 136


func _draw() -> void:
	var chao: float = size.y - 8.0
	draw_string(FONTE, Vector2(4, 44), "SUPER", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, BRANCO)
	for i: int in 5:
		var x: float = i * 66.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + 3, chao), Vector2(x + 47, chao), Vector2(x + 44, chao + 6), Vector2(x, chao + 6)]), BRANCO)
	draw_set_transform(Vector2(0, chao - 6.0), EMPINO)
	draw_string(FONTE, Vector2(0, 0), "GRAU", HORIZONTAL_ALIGNMENT_LEFT, -1, CORPO, AMARELO)
