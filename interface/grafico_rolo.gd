class_name GraficoRolo
extends Control
## Curvas do dinamômetro: potência e torque desta puxada e, apagadas, as da anterior.

const POTENCIA: Color = Color(1, 0.76, 0.1)
const TORQUE: Color = Color(0.35, 0.75, 1.0)
const MARGEM: Vector4 = Vector4(46, 12, 46, 30)
const FONTE: int = 15

var rolo: Rolo
var giro_max: float = 10000.0


func _draw() -> void:
	var area: Rect2 = Rect2(MARGEM.x, MARGEM.y, size.x - MARGEM.x - MARGEM.z, size.y - MARGEM.y - MARGEM.w)
	var cv: float = _teto(maxf(Rolo.pico(rolo.curva).y, Rolo.pico(rolo.anterior).y))
	var kgfm: float = _teto(maxf(Rolo.pico_torque(rolo.curva), Rolo.pico_torque(rolo.anterior)))
	var fonte: Font = get_theme_default_font()
	for i: int in 5:
		var y: float = area.end.y - area.size.y * i / 4.0
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(1, 1, 1, 0.12))
		draw_string(fonte, Vector2(0, y + 5), _numero(cv * i / 4.0), HORIZONTAL_ALIGNMENT_RIGHT, MARGEM.x - 6, FONTE, POTENCIA)
		draw_string(fonte, Vector2(area.end.x + 6, y + 5), _numero(kgfm * i / 4.0), HORIZONTAL_ALIGNMENT_LEFT, MARGEM.z - 6, FONTE, TORQUE)
	var passo: int = 2 if giro_max > 9000.0 else 1
	for mil: int in range(0, int(giro_max / 1000.0) + 1, passo):
		var x: float = area.position.x + area.size.x * mil * 1000.0 / giro_max
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), Color(1, 1, 1, 0.07))
		draw_string(fonte, Vector2(x - 20, size.y - 8), str(mil), HORIZONTAL_ALIGNMENT_CENTER, 40, FONTE, Color(1, 1, 1, 0.7))
	for caso: Array in [[rolo.anterior, 0.35, 2.0], [rolo.curva, 1.0, 3.5]]:
		var medidas: PackedVector2Array = caso[0]
		if medidas.size() < 2:
			continue
		var potencia: PackedVector2Array = []
		var torque: PackedVector2Array = []
		for p: Vector2 in medidas:
			var x: float = area.position.x + area.size.x * minf(p.x / giro_max, 1.0)
			potencia.append(Vector2(x, area.end.y - area.size.y * p.y / cv))
			torque.append(Vector2(x, area.end.y - area.size.y * Rolo.torque(p) / kgfm))
		draw_polyline(torque, Color(TORQUE, caso[1]), caso[2], true)
		draw_polyline(potencia, Color(POTENCIA, caso[1]), caso[2], true)


## Fim da escala: o próximo número redondo.
static func _teto(maior: float) -> float:
	if maior <= 0.0:
		return 20.0
	var casa: float = pow(10.0, floorf(log(maior) / log(10.0)))
	for vezes: float in [1.2, 1.6, 2.0, 3.0, 4.0, 6.0, 8.0]:
		if maior <= casa * vezes:
			return casa * vezes
	return casa * 10.0


static func _numero(valor: float) -> String:
	return str(roundi(valor)) if valor >= 10.0 or is_zero_approx(valor) else ("%.1f" % valor).replace(".", ",")
