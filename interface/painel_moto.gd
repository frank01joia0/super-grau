class_name PainelMoto
extends Control
## Conta-giros, velocidade, marcha, setas e embreagem, desenhados em volta de um arco.

const NUMEROS: Font = preload("res://interface/fontes/BarlowCondensed-ExtraBoldItalic.ttf")
const TEXTO: Font = preload("res://interface/fontes/BarlowCondensed-SemiBold.ttf")
const AMARELO: Color = Color(1, 0.76, 0.1)
const VERMELHO: Color = Color(1, 0.3, 0.22)
const BRANCO: Color = Color(0.96, 0.96, 0.94)
const FUNDO: Color = Color(0.06, 0.07, 0.09, 0.78)
const INICIO: float = deg_to_rad(140.0)
const FIM: float = deg_to_rad(400.0)
const RAIO: float = 100.0
## Daqui para cima o arco é vermelho (parte do corte de giro).
const ALTO: float = 0.88

var moto: Moto


func _draw() -> void:
	if not moto:
		return
	var trem: TremDeForca = moto.trem
	var corte: float = moto.dados.corte_giro
	var meio: Vector2 = Vector2(size.x - RAIO - 10.0, RAIO + 8.0)
	draw_circle(meio, RAIO + 8.0, FUNDO, true, -1.0, true)
	var limite: float = lerpf(INICIO, FIM, ALTO)
	draw_arc(meio, RAIO - 8.0, INICIO, limite, 48, Color(BRANCO, 0.18), 12.0, true)
	draw_arc(meio, RAIO - 8.0, limite, FIM, 12, Color(VERMELHO, 0.45), 12.0, true)
	var giro: float = clampf(trem.rpm() / corte, 0.0, 1.0)
	if giro > 0.01:
		draw_arc(meio, RAIO - 8.0, INICIO, lerpf(INICIO, FIM, giro), 48, VERMELHO if giro > ALTO or trem.cortando else AMARELO, 12.0, true)
	# Um traço por mil giros; número só onde há espaço.
	var mil: int = floori(corte / 1000.0)
	for i: int in mil + 1:
		var lado: Vector2 = Vector2.from_angle(lerpf(INICIO, FIM, i * 1000.0 / corte))
		draw_line(meio + lado * (RAIO - 20.0), meio + lado * (RAIO - 15.0), Color(BRANCO, 0.8), 2.0, true)
		if i % (1 if mil <= 9 else 2) == 0:
			_centro(TEXTO, meio + lado * (RAIO - 30.0), str(i), 15, Color(BRANCO, 0.85))
	_centro(NUMEROS, meio + Vector2(-3, 0), str(roundi(absf(moto.velocidade()) * 3.6)), 62, BRANCO)
	_centro(TEXTO, meio + Vector2(0, 38), "km/h", 18, Color(BRANCO, 0.75))
	for lado: int in [-1, 1]:
		var acesa: bool = moto.seta == lado and VisualMoto.piscou()
		var p: Vector2 = meio + Vector2(lado * 34.0, 68)
		draw_colored_polygon(PackedVector2Array([p + Vector2(lado * 13, 0), p + Vector2(-lado * 6, -10), p + Vector2(-lado * 6, 10)]),
			Color(0.25, 1, 0.4) if acesa else Color(BRANCO, 0.16))
	# Marcha, na placa ao lado do arco.
	var placa: StyleBoxFlat = StyleBoxFlat.new()
	placa.bg_color = VERMELHO if trem.cortando else AMARELO
	placa.set_corner_radius_all(6)
	placa.skew = Vector2(0.15, 0)
	var caixa: Rect2 = Rect2(8, meio.y - 34.0, 64, 76)
	draw_style_box(placa, caixa)
	_centro(NUMEROS, caixa.get_center() + Vector2(-2, 0), "N" if trem.marcha == 0 else str(trem.marcha), 68, Color(0.06, 0.07, 0.09))
	# Embreagem: cheia quando presa.
	var barra: Rect2 = Rect2(8, caixa.end.y + 26.0, 64, 6)
	draw_string_outline(TEXTO, barra.position + Vector2(0, -6), "Embreagem", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.8))
	draw_string(TEXTO, barra.position + Vector2(0, -6), "Embreagem", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BRANCO)
	draw_rect(barra, Color(0, 0, 0, 0.65))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * trem.acoplamento, barra.size.y)), AMARELO)


func _centro(fonte: Font, onde: Vector2, texto: String, corpo: int, cor: Color) -> void:
	var largura: float = fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	draw_string(fonte, onde + Vector2(-largura / 2.0, corpo * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, cor)
