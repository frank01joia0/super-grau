extends Node3D
## Mistura os sons da moto: camadas por giro e carga, corte, trocas, pneu, vento e batidas.

const PASTA: String = "res://sons/"
const VOLUME_MOTOR: float = 0.75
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
var _gas: float = 0.0
var _marcha: int = 0
var _cortava: bool = false

@onready var _moto: Moto = get_parent() as Moto


func _ready() -> void:
	_giros = _moto.dados.camadas_som
	for giro: int in _giros:
		_carga.append(_tocador("%s_carga_%d" % [_moto.dados.id(), giro], true))
		_solto.append(_tocador("%s_solto_%d" % [_moto.dados.id(), giro], true))
	_pneu = _tocador("pneu", true)
	_terra = _tocador("terra", true)
	_raspa = _tocador("raspa", true)
	_vento = _tocador("vento", true)
	_partida = _tocador("partida", true)
	_troca = _tocador("troca", false)
	_batida = _tocador("batida", false)
	_estouro = _tocador("estouro", false)
	_moto.bateu.connect(_ao_bater)


func _process(delta: float) -> void:
	var trem: TremDeForca = _moto.trem
	_gas = lerpf(_gas, trem.gas, 1.0 - exp(-SUAVIDADE * delta))
	_misturar_motor(trem.rpm(), trem.ligado)

	if trem.marcha != _marcha:
		_marcha = trem.marcha
		if not _moto.caido:
			_troca.play()
	if trem.cortando and not _cortava:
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
	var geral: float = VOLUME_MOTOR if ligado else VOLUME_MOTOR * clampf(giro / _giros[0] - 0.3, 0.0, 0.5)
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
