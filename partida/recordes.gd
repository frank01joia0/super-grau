class_name Recordes
## Melhores marcas e progresso, guardados no aparelho. Zero é "ainda não tem".

static var caminho: String = "user://recordes.cfg"
static var _arquivo: ConfigFile


static func ler(secao: String, chave: String) -> float:
	if _arquivo == null:
		_arquivo = ConfigFile.new()
		_arquivo.load(caminho)
	var valor: Variant = _arquivo.get_value(secao, chave, 0.0)
	return maxf(valor, 0.0) if (valor is float or valor is int) and is_finite(valor) else 0.0


static func gravar(secao: String, chave: String, valor: float) -> void:
	ler(secao, chave)
	_arquivo.set_value(secao, chave, valor)
	var erro: Error = _arquivo.save(caminho)
	if erro != OK:
		push_warning("Recorde não foi salvo: %s" % error_string(erro))


## Guarda se for melhor. Devolve se foi.
static func melhorar(secao: String, chave: String, valor: float, menor_vence: bool = false) -> bool:
	var antes: float = ler(secao, chave)
	if valor <= 0.0 or (antes > 0.0 and (valor >= antes if menor_vence else valor <= antes)):
		return false
	gravar(secao, chave, valor)
	return true
