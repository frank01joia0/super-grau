extends Control
## Desenha icone.png com o logotipo. Uso: godot --path . --resolution 512x512 ferramentas/gerar_icone.tscn

const FONTE: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")


func _ready() -> void:
	await RenderingServer.frame_post_draw
	var foto: Image = get_viewport().get_texture().get_image()
	foto.convert(Image.FORMAT_RGB8)
	foto.save_png("res://icone.png")
	get_tree().quit()


func _draw() -> void:
	# A janela muda de tamanho com o tema; o desenho é sempre em 512 pontos.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * minf(size.x, size.y) / 512.0)
	var escala: Vector2 = Vector2.ONE * minf(size.x, size.y) / 512.0
	draw_rect(Rect2(0, 0, 512, 512), Color(1, 0.76, 0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 334), Vector2(512, 334), Vector2(512, 512), Vector2(0, 512)]), Color(0.1, 0.12, 0.15))
	for i: int in 5:
		var x: float = -30.0 + i * 122.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + 14, 364), Vector2(x + 92, 364), Vector2(x + 82, 384), Vector2(x + 4, 384)]), Color(0.96, 0.96, 0.94))
	draw_set_transform(Vector2(98, 326) * escala, deg_to_rad(-12.0), escala)
	draw_string(FONTE, Vector2.ZERO, "GRAU", HORIZONTAL_ALIGNMENT_LEFT, -1, 176, Color(0.06, 0.07, 0.09))
