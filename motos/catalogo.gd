class_name Catalogo
## Motos disponíveis e os nomes de `nomes.cfg`.

const ARQUIVO: String = "res://motos/nomes.cfg"
## Opcional e fora do git: nomes próprios e o servidor já preenchido.
const LOCAL: String = "res://local.cfg"

## A primeira é a de fábrica de cada moto (`DadosMoto.cor`).
const CORES: Array[Color] = [
	Color.TRANSPARENT, Color(0.7, 0.04, 0.05), Color(0.05, 0.16, 0.6), Color(0.04, 0.04, 0.05), Color(0.88, 0.88, 0.9),
	Color(0.95, 0.62, 0.02), Color(0.04, 0.38, 0.12), Color(0.9, 0.25, 0.02), Color(0.35, 0.06, 0.5),
]
const NOMES_CORES: Array[String] = ["original", "vermelha", "azul", "preta", "branca", "amarela", "verde", "laranja", "roxa"]

static var _nomes: Dictionary[String, String] = {}
static var _logos: Dictionary[String, String] = {}


static func ids() -> Array[String]:
	if _nomes.is_empty():
		var arquivo: ConfigFile = ConfigFile.new()
		var erro: Error = arquivo.load(ARQUIVO)
		if erro != OK:
			push_error("Não foi possível ler %s: %s" % [ARQUIVO, error_string(erro)])
		for id: String in arquivo.get_sections():
			_nomes[id] = particular(id, "nome", arquivo.get_value(id, "nome", id))
			_logos[id] = particular(id, "logo", arquivo.get_value(id, "logo", ""))
	return _nomes.keys()


static func particular(secao: String, chave: String, padrao: String) -> String:
	var local: ConfigFile = ConfigFile.new()
	return str(local.get_value(secao, chave, padrao)) if local.load(LOCAL) == OK else padrao


static func nome(id: String) -> String:
	ids()
	return _nomes.get(id, id)


static func logo(id: String) -> String:
	ids()
	return _logos.get(id, "")


static func dados(id: String) -> DadosMoto:
	return load("res://motos/%s.tres" % id) as DadosMoto


static func cor(id: String, qual: int) -> Color:
	return CORES[qual] if qual > 0 and qual < CORES.size() else dados(id).cor
