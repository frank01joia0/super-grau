extends Node3D
## Mistura os sons da moto: camadas por giro e carga, corte, trocas, pneu, vento e batidas.

const PASTA: String = "res://sons/"
const VOLUME_MOTOR: float = 0.75
## Original, ponteira esportiva, completo de titânio e só o cano.
const VOLUME_ESCAPE: Array[float] = [1.0, 1.25, 1.35, 1.6]
const SUAVIDADE: float = 18.0
const DESLIZE_MIN: float = 1.6
const DESLIZE_TOTAL: float = 7.0
const VENTO_TOTAL: float = 60.0

var _giros: PackedInt32Array
var _carga: Array[AudioStreamPlayer3D] = []
var _solto: Array[AudioStreamPlayer3D] = []
var _pneu: AudioStreamPlayer3D
var _terra: AudioStreamPlayer3D
var _raspa: AudioStreamPlayer3D
var _vento: AudioStreamPlayer3D
var _partida: AudioStreamPlayer3D
var _troca: AudioStreamPlayer3D
var _batida: AudioStreamPlayer3D
var _estouro: AudioStreamPlayer3D
var _assobio: AudioStreamPlayer3D
var _escape: int = 0
var _turbo: int = 0
var _pipoca: bool = false
var _estouros: int = 0
var _ate_estouro: float = 0.0
var _gas: float = 0.0
var _marcha: int = 0
var _cortava: bool = false

@onready var _moto: Moto = get_parent() as Moto


func _ready() -> void:
	equipar()
	_pneu = _tocador("pneu", true)
	_terra = _tocador("terra", true)
	_raspa = _tocador("raspa", true)
	_vento = _tocador("vento", true)
	_partida = _tocador("partida", true)
	_troca = _tocador("troca", false)
	_batida = _tocador("batida", false)
	_estouro = _tocador("estouro", false)
	_moto.bateu.connect(_ao_bater)


## Escolhe as gravações do motor montado e o que o escape faz com elas.
func equipar() -> void:
	for tocador: AudioStreamPlayer3D in _carga + _solto:
		tocador.queue_free()
	_carga.clear()
	_solto.clear()
	_escape = Oficina.opcao(_moto.pecas, "escape")
	_giros = _moto.dados.camadas_som
	for giro: int in _giros:
		_carga.append(_tocador("%s_carga_%d" % [_moto.dados.id_motor(), giro], true))
		_solto.append(_tocador("%s_solto_%d" % [_moto.dados.id_motor(), giro], true))
	for tocador: AudioStreamPlayer3D in _carga + _solto:
		tocador.bus = _canal(_escape)
	_pipoca = Oficina.opcao(_moto.pecas, "pipoco") > 0
	_turbo = Oficina.opcao(_moto.pecas, "turbo")
	if _turbo > 0 and _assobio == null:
		_assobio = _tocador("vento", true)
	elif _assobio:
		_volume(_assobio, 0.0)


## Sem abafador o som ganha grave e rasga. Um canal por tipo de escape, dividido por todas as motos.
static func _canal(escape: int) -> StringName:
	if escape == 0:
		return &"Master"
	var nome: StringName = &"Aberto" if escape == 3 else &"Esportivo"
	if AudioServer.get_bus_index(nome) < 0:
		AudioServer.add_bus()
		var qual: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(qual, nome)
		var rasga: AudioEffectDistortion = AudioEffectDistortion.new()
		rasga.mode = AudioEffectDistortion.MODE_ATAN
		rasga.drive = 0.35 if escape == 3 else 0.12
		rasga.post_gain = -4.0 if escape == 3 else -1.0
		var tom: AudioEffectEQ6 = AudioEffectEQ6.new()
		var ganhos: PackedFloat32Array = PackedFloat32Array([2, 5, 4, 3, 5, 3] if escape == 3 else [1, 3, 2, 0, 2, 0])
		for i: int in 6:
			tom.set_band_gain_db(i, ganhos[i])
		AudioServer.add_bus_effect(qual, tom)
		AudioServer.add_bus_effect(qual, rasga)
	return nome


## Gasolina que sobra queima no cano quando se fecha o acelerador em giro alto.
func _pipocar(trem: TremDeForca, delta: float) -> void:
	if _gas > 0.5 and trem.rpm() > _moto.dados.corte_giro * 0.5:
		_estouros = randi_range(3, 7)
	elif _estouros > 0 and trem.gas < 0.1 and trem.ligado:
		_ate_estouro -= delta
		if _ate_estouro <= 0.0:
			_estouros -= 1
			_ate_estouro = randf_range(0.05, 0.2)
			_estouro.pitch_scale = randf_range(0.75, 1.35)
			_estouro.play()


func _process(delta: float) -> void:
	var trem: TremDeForca = _moto.trem
	_gas = lerpf(_gas, trem.gas, 1.0 - exp(-SUAVIDADE * delta))
	_misturar_motor(trem.rpm(), trem.ligado)
	if _pipoca:
		_pipocar(trem, delta)
	if _turbo > 0:
		var cheio: float = clampf(trem.rpm() / _moto.dados.corte_giro, 0.0, 1.0)
		_volume(_assobio, _gas * cheio * cheio * 0.55)
		_assobio.pitch_scale = 1.6 + cheio * (2.6 if _turbo == 1 else 1.8)

	if trem.marcha != _marcha:
		_marcha = trem.marcha
		if not _moto.caido:
			_troca.play()
	if trem.cortando and not _cortava:
		_estouro.pitch_scale = 1.0
		_estouro.play()
	_cortava = trem.cortando

	var asfalto: float = 0.0
	var terra: float = 0.0
	if not _moto.caido:
		for roda: Moto.Roda in [_moto.dianteira, _moto.traseira]:
			var forca: float = clampf((roda.deslize - DESLIZE_MIN) / DESLIZE_TOTAL, 0.0, 1.0)
			if roda.na_terra and roda.no_chao:
				terra = maxf(terra, maxf(forca, clampf(_moto.velocidade() / 25.0, 0.0, 0.5)))
			else:
				asfalto = maxf(asfalto, forca)
	_volume(_pneu, sqrt(asfalto) * 0.7)
	_volume(_terra, terra)
	_volume(_raspa, clampf(_moto.linear_velocity.length() / 8.0, 0.0, 1.0) if _moto.raspando() else 0.0)
	var vento: float = clampf(_moto.linear_velocity.length() / VENTO_TOTAL, 0.0, 1.0)
	_volume(_vento, vento * vento * 1.2)
	_vento.pitch_scale = 0.8 + vento * 0.8
	_volume(_partida, 0.8 if trem.partida and not trem.ligado and not _moto.caido else 0.0)


## Cruza as duas gravações mais próximas do giro, com potência constante.
func _misturar_motor(giro: float, ligado: bool) -> void:
	var acima: int = 0
	while acima < _giros.size() and _giros[acima] < giro:
		acima += 1
	var abaixo: int = maxi(acima - 1, 0)
	acima = mini(acima, _giros.size() - 1)
	var mistura: float = 0.0
	if acima != abaixo:
		mistura = (giro - _giros[abaixo]) / (_giros[acima] - _giros[abaixo])
	# Desligando, o som some junto com o giro.
	var cheio: float = VOLUME_MOTOR * VOLUME_ESCAPE[_escape]
	var geral: float = cheio if ligado else cheio * clampf(giro / _giros[0] - 0.3, 0.0, 0.5)
	for i: int in _giros.size():
		var peso: float = 0.0
		if i == abaixo:
			peso = cos(mistura * PI / 2.0)
		elif i == acima:
			peso = sin(mistura * PI / 2.0)
		var tom: float = maxf(giro / _giros[i], 0.05)
		_carga[i].pitch_scale = tom
		_solto[i].pitch_scale = tom
		_volume(_carga[i], geral * peso * sqrt(_gas))
		_volume(_solto[i], geral * peso * sqrt(1.0 - _gas))


func _ao_bater(forca: float) -> void:
	_volume(_batida, clampf(forca / 8.0, 0.2, 1.0))
	_batida.pitch_scale = randf_range(0.9, 1.1)
	_batida.play()


func _tocador(nome: String, laco: bool) -> AudioStreamPlayer3D:
	var tocador: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	tocador.stream = load(PASTA + nome + ".wav") as AudioStream
	tocador.unit_size = 8.0
	add_child(tocador)
	if laco:
		_volume(tocador, 0.0)
		tocador.play(randf() * tocador.stream.get_length())
	return tocador


## Laço mudo fica em pausa, para não gastar processador à toa.
func _volume(tocador: AudioStreamPlayer3D, linear: float) -> void:
	tocador.volume_linear = linear
	tocador.stream_paused = linear < 0.002
