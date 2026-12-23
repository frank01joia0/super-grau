class_name DadosMoto
extends Resource
## Ficha de uma moto. Unidades SI: kg, m, N, W, rad.

@export_group("Motor")
## Torque (N.m) com acelerador todo aberto, por rpm.
@export var curva_torque: Curve
@export var marcha_lenta: float
@export var corte_giro: float
## Abaixo deste giro o motor morre.
@export var giro_minimo: float
## Torque que o motor segura, sem acelerador, no giro de corte (N.m).
@export var freio_motor: float
@export var inercia_motor: float
@export var torque_partida: float
## Giro que o motor de partida alcança sem carga.
@export var giro_partida: float

@export_group("Embreagem e câmbio")
## Capacidade da embreagem em relação ao torque máximo do motor.
@export var embreagem_folga: float
## Posição da manete (1 apertada, 0 solta) onde começa a pegar e onde prende toda.
@export_range(0, 1) var embreagem_inicio: float
@export_range(0, 1) var embreagem_fim: float
@export var relacoes: PackedFloat32Array
@export var reducao_primaria: float
@export var reducao_final: float
## Duração da troca (s).
@export var tempo_troca: float
## Fração da embreagem que segura na redução. Menor que 1 = embreagem deslizante.
@export var torque_reducao: float
@export var inercia_roda_traseira: float

@export_group("Chassi")
@export var massa_moto: float
@export var massa_piloto: float
@export var entre_eixos: float
## Conjunto moto + piloto. Origem no chão, no meio do entre-eixos; frente = -Z.
@export var centro_de_massa: Vector3
## Momentos de inércia: X arfagem, Y guinada, Z rolagem (kg.m²).
@export var inercia: Vector3
@export var arrasto_cda: float
## Tração em relação à real, para acertar a velocidade do jogo. Só entra andando e com a frente
## no chão: na saída ou no grau ela mudaria a força que levanta a moto.
@export var impulso: float
## Quanto o piloto desloca o próprio peso para a frente ou para trás (m).
@export var alcance_corpo: float

@export_group("Direção")
@export_range(0, 90, 0.1, "radians_as_degrees") var inclinacao_max: float
@export_range(0, 90, 0.1, "radians_as_degrees") var esterco_max: float
@export_range(0, 45, 0.1, "radians_as_degrees") var caster: float

@export_group("Freios")
@export var freio_dianteiro_max: float
@export var freio_traseiro_max: float

@export_group("Suspensão")
@export var curso_dianteiro: float
@export var mola_dianteira: float
@export var amortecedor_dianteiro: float
@export var curso_traseiro: float
@export var mola_traseira: float
@export var amortecedor_traseiro: float

@export_group("Pneus")
@export var raio_dianteiro: float
@export var raio_traseiro: float
@export var aderencia: float
## Aderência na terra em relação ao asfalto.
@export var aderencia_terra: float
## Força lateral por carga e por radiano de deriva.
@export var rigidez_lateral: float

@export_group("Som e visual")
## Giro em que cada gravação do motor foi feita, em ordem crescente.
@export var camadas_som: PackedInt32Array
@export var cor: Color
@export var altura_banco: float
@export var comprimento_garfo: float
## Quanto o piloto se debruça sobre o tanque (rad).
@export var postura: float
@export var carenagem: bool


## Quanto a oficina baixou a moto em relação às rodas (m).
@export var rebaixo: float = 0.0

## Preenchidos por Oficina.montar: a moto de onde a ficha saiu e a dona do motor.
var origem: String = ""
var motor: String = ""


## Nome do arquivo, usado para achar o modelo e o nome da moto.
func id() -> String:
	return origem if origem != "" else resource_path.get_file().get_basename()


## De quem é o motor, para achar os sons.
func id_motor() -> String:
	return motor if motor != "" else id()


## Mesa do garfo, onde fica o guidão, no espaço da moto.
func mesa() -> Vector3:
	return Vector3(0, raio_dianteiro, -entre_eixos / 2.0) \
		+ Vector3(0, cos(caster), sin(caster)) * comprimento_garfo


func potencia_cv() -> float:
	var maior: float = 0.0
	for giro: int in range(1000, int(corte_giro), 100):
		maior = maxf(maior, curva_torque.sample(giro) * giro * TAU / 60.0)
	return maior / 735.5
