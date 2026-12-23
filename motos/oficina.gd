class_name Oficina
## Peças que o jogador pode pôr em cada moto e o que elas mudam na ficha (`DadosMoto`).
## Uma moto montada é um dicionário id da peça -> opção; o que falta está original.

enum Aba { MOTOR, REMAP, CICLISTICA, VISUAL }

const ABAS: Dictionary[Aba, String] = { Aba.MOTOR: "Motor", Aba.REMAP: "Remap", Aba.CICLISTICA: "Ciclística", Aba.VISUAL: "Visual" }
const PASSOS: Array[String] = ["−3", "−2", "−1", "0", "+1", "+2", "+3"]
const CORES_RODA: Array[Color] = [
	Color.TRANSPARENT, Color(0.95, 0.95, 0.95), Color(0.75, 0.52, 0.12), Color(0.8, 0.04, 0.04), Color(0.05, 0.2, 0.75),
	Color(0.1, 0.7, 0.15), Color(1.0, 0.35, 0.02), Color(0.95, 0.75, 0.05), Color(0.9, 0.1, 0.5),
]
const CORES_FAROL: Array[Color] = [Color(1, 0.95, 0.82), Color(0.6, 0.78, 1.0), Color(1.0, 0.78, 0.2)]
const CORES_NEON: Array[Color] = [
	Color.TRANSPARENT, Color(0.1, 0.4, 1.0), Color(1.0, 0.05, 0.05), Color(0.1, 1.0, 0.2), Color(0.7, 0.1, 1.0), Color(1.0, 0.5, 0.05), Color(1, 1, 1),
]

## `padrao` é a opção original. Pôr, tirar ou reordenar opções muda o número que viaja pela rede: suba Salas.VERSAO.
const PECAS: Array[Dictionary] = [
	{ "id": "motor", "nome": "Motor", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["original", "1", "2", "3", "4"], "texto": "Troca o motor inteiro, com câmbio e escape." },
	{ "id": "cilindrada", "nome": "Cilindrada", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["original", "kit +12%", "kit +25%"], "texto": "Pistão e cilindro maiores: mais força em todo giro." },
	{ "id": "comando", "nome": "Comando", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["original", "esportivo", "de pista"], "texto": "Gira mais alto e ganha no fim. Perde embaixo." },
	{ "id": "turbo", "nome": "Turbo", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["sem", "pequeno", "grande"], "texto": "O pequeno enche cedo; o grande demora e empurra muito mais." },
	{ "id": "filtro", "nome": "Filtro de ar", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["original", "esportivo", "corneta"], "texto": "Mais ar no alto. Pede mais combustível no remap." },
	{ "id": "escape", "nome": "Escapamento", "aba": Aba.MOTOR, "padrao": 0,
		"opcoes": ["original", "ponteira esportiva", "completo de titânio", "só o cano"], "texto": "Mais leve, mais solto e mais alto. Só o cano perde força embaixo." },

	{ "id": "baixa", "nome": "Mistura em baixa", "aba": Aba.REMAP, "padrao": 3, "opcoes": PASSOS, "texto": "Do giro mínimo até um terço." },
	{ "id": "media", "nome": "Mistura em média", "aba": Aba.REMAP, "padrao": 3, "opcoes": PASSOS, "texto": "O meio da faixa, onde mais se anda." },
	{ "id": "alta", "nome": "Mistura em alta", "aba": Aba.REMAP, "padrao": 3, "opcoes": PASSOS, "texto": "Perto do corte. Passando do ponto, perde força: confira no rolo." },
	{ "id": "corte", "nome": "Corte de giro", "aba": Aba.REMAP, "padrao": 0,
		"opcoes": ["original", "+3%", "+6%", "+9%"], "texto": "Deixa o motor girar mais antes de cortar." },
	{ "id": "pipoco", "nome": "Pipoco", "aba": Aba.REMAP, "padrao": 0,
		"opcoes": ["desligado", "ligado"], "texto": "Estoura no escape ao tirar a mão em giro alto." },

	{ "id": "relacao", "nome": "Relação", "aba": Aba.CICLISTICA, "padrao": 2,
		"opcoes": ["muito curta", "curta", "original", "longa", "muito longa"], "texto": "Curta arranca e empina mais; longa corre mais." },
	{ "id": "cambio", "nome": "Câmbio", "aba": Aba.CICLISTICA, "padrao": 0,
		"opcoes": ["original", "quickshifter", "quickshifter e deslizante"], "texto": "Troca mais rápida. A deslizante não trava a roda na redução." },
	{ "id": "freio", "nome": "Freios", "aba": Aba.CICLISTICA, "padrao": 0,
		"opcoes": ["original", "pastilha esportiva", "disco e pinça maiores"], "texto": "Mais força com o mesmo aperto." },
	{ "id": "suspensao", "nome": "Suspensão", "aba": Aba.CICLISTICA, "padrao": 0,
		"opcoes": ["original", "esportiva", "rebaixada", "alta"], "texto": "Firme, no chão ou para a terra." },
	{ "id": "pneu", "nome": "Pneus", "aba": Aba.CICLISTICA, "padrao": 0,
		"opcoes": ["original", "macio", "misto"], "texto": "O macio agarra no asfalto; o misto, na terra." },
	{ "id": "peso", "nome": "Alívio de peso", "aba": Aba.CICLISTICA, "padrao": 0,
		"opcoes": ["original", "peças de fibra", "fibra e titânio"], "texto": "Menos peso para acelerar, frear e virar." },

	{ "id": "retrovisor", "nome": "Retrovisores", "aba": Aba.VISUAL, "padrao": 0, "opcoes": ["com", "sem"], "texto": "" },
	{ "id": "roda", "nome": "Cor das rodas", "aba": Aba.VISUAL, "padrao": 0,
		"opcoes": ["original", "branca", "dourada", "vermelha", "azul", "verde", "laranja", "amarela", "rosa"], "texto": "" },
	{ "id": "farol", "nome": "Farol", "aba": Aba.VISUAL, "padrao": 0, "opcoes": ["original", "xênon", "amarelo"], "texto": "" },
	{ "id": "neon", "nome": "Neon embaixo", "aba": Aba.VISUAL, "padrao": 0,
		"opcoes": ["sem", "azul", "vermelho", "verde", "roxo", "laranja", "branco"], "texto": "" },
]

## Ganho de torque (%) em baixa, média e alta, por opção.
const GANHO: Dictionary[String, Array] = {
	"cilindrada": [Vector3.ZERO, Vector3(12, 12, 11), Vector3(25, 25, 22)],
	"comando": [Vector3.ZERO, Vector3(-4, 2, 6), Vector3(-10, 1, 12)],
	"filtro": [Vector3.ZERO, Vector3(0, 1, 2), Vector3(-2, 1, 4)],
	"escape": [Vector3.ZERO, Vector3(0, 2, 3), Vector3(1, 4, 6), Vector3(-6, 1, 4)],
}
## Quantos passos de mistura a mais o motor aproveita, em baixa, média e alta. Original aproveita um.
const RESPIRO: Dictionary[String, Array] = {
	"comando": [Vector3.ZERO, Vector3(0, 0, 1), Vector3(-1, 0, 1)],
	"filtro": [Vector3.ZERO, Vector3(0, 0, 1), Vector3(0, 1, 1)],
	"escape": [Vector3.ZERO, Vector3(0, 1, 0), Vector3(1, 1, 1), Vector3(-1, 0, 1)],
	"turbo": [Vector3.ZERO, Vector3(0, 1, 1), Vector3(0, 0, 1)],
}
## Quanto cada passo certo dá e quanto cada passo além do ponto tira (%).
const PASSO_CERTO: float = 2.0
const PASSO_DEMAIS: float = 3.5
## Turbo: quanto empurra cheio, e entre que partes do giro ele enche.
const TURBO: Array[Vector3] = [Vector3(0, 0, 1), Vector3(0.35, 0.3, 0.55), Vector3(0.7, 0.45, 0.75)]
const ESTICA_COMANDO: Array[float] = [1.0, 1.04, 1.08]
const RELACAO: Array[float] = [1.25, 1.12, 1.0, 0.9, 0.82]
const PESO_ESCAPE: Array[float] = [0.0, -2.0, -4.5, -4.0]
const PESO_TURBO: Array[float] = [0.0, 6.0, 9.0]
const PESO_MOTOR: Dictionary[String, float] = { "cg_150": 27.0, "sahara_300": 36.0, "xj6": 62.0, "s1000rr": 60.0 }
const DO_MOTOR: Array[String] = [
	"curva_torque", "marcha_lenta", "corte_giro", "giro_minimo", "freio_motor", "inercia_motor", "torque_partida", "giro_partida",
	"embreagem_folga", "embreagem_inicio", "embreagem_fim", "relacoes", "reducao_primaria", "tempo_troca", "torque_reducao", "camadas_som",
]


static func peca(id: String) -> Dictionary:
	for p: Dictionary in PECAS:
		if p["id"] == id:
			return p
	return {}


static func opcao(montada: Dictionary, id: String) -> int:
	return montada.get(id, peca(id)["padrao"])


## Nome da opção na tela. Os motores levam o nome da moto, na ordem do catálogo.
static func nome_opcao(id: String, qual: int) -> String:
	return Catalogo.nome(Catalogo.ids()[qual - 1]) if id == "motor" and qual > 0 else peca(id)["opcoes"][qual]


## Só o que existe e difere do original: o que vem do arquivo ou da rede passa por aqui.
static func limpar(moto: String, montada: Dictionary) -> Dictionary:
	var limpa: Dictionary = {}
	for p: Dictionary in PECAS:
		var valor: Variant = montada.get(p["id"])
		if valor is int and valor in range((p["opcoes"] as Array).size()) and valor != p["padrao"]:
			limpa[p["id"]] = valor
	if limpa.get("motor", 0) == Catalogo.ids().find(moto) + 1:
		limpa.erase("motor")
	return limpa


## Tudo em um número, para viajar junto com a cor. Zero é a moto original.
static func fechar(montada: Dictionary) -> int:
	var numero: int = 0
	for i: int in range(PECAS.size() - 1, -1, -1):
		var p: Dictionary = PECAS[i]
		var n: int = (p["opcoes"] as Array).size()
		numero = numero * n + posmod(int(montada.get(p["id"], p["padrao"])) - int(p["padrao"]), n)
	return numero


static func abrir(moto: String, numero: int) -> Dictionary:
	var montada: Dictionary = {}
	numero = maxi(numero, 0)
	for p: Dictionary in PECAS:
		var n: int = (p["opcoes"] as Array).size()
		montada[p["id"]] = (numero % n + int(p["padrao"])) % n
		numero /= n
	return limpar(moto, montada)


## De que moto é o motor montado.
static func motor(moto: String, montada: Dictionary) -> String:
	var qual: int = montada.get("motor", 0)
	return Catalogo.ids()[qual - 1] if qual > 0 else moto


## Quantos passos de mistura o motor aproveita em cada faixa.
static func ponto_da_mistura(montada: Dictionary) -> Vector3:
	var ponto: Vector3 = Vector3.ONE
	for id: String in RESPIRO:
		ponto += RESPIRO[id][opcao(montada, id)] as Vector3
	return ponto


## A ficha da moto com as peças. Sem peças, é a própria ficha original.
static func montar(moto: String, montada: Dictionary) -> DadosMoto:
	montada = limpar(moto, montada)
	var original: DadosMoto = Catalogo.dados(moto)
	if montada.is_empty():
		return original
	var d: DadosMoto = original.duplicate() as DadosMoto
	d.origem = moto
	d.motor = motor(moto, montada)
	if d.motor != moto:
		var doador: DadosMoto = Catalogo.dados(d.motor)
		for campo: String in DO_MOTOR:
			d.set(campo, doador.get(campo))
		# A coroa acompanha o motor, corrigida pelo tamanho da roda.
		d.reducao_final = doador.reducao_final * d.raio_traseiro / doador.raio_traseiro
		d.massa_moto += PESO_MOTOR[d.motor] - PESO_MOTOR[moto]
	_preparar_motor(d, montada)

	d.reducao_final *= RELACAO[opcao(montada, "relacao")]
	d.massa_moto += PESO_ESCAPE[opcao(montada, "escape")] + PESO_TURBO[opcao(montada, "turbo")]
	d.massa_moto -= original.massa_moto * 0.035 * opcao(montada, "peso")
	d.inercia *= (d.massa_moto + d.massa_piloto) / (original.massa_moto + original.massa_piloto)
	var cambio: int = opcao(montada, "cambio")
	if cambio > 0:
		d.tempo_troca *= 0.4
	if cambio > 1:
		d.torque_reducao = minf(d.torque_reducao, 0.35)
	d.freio_dianteiro_max *= 1.0 + 0.14 * opcao(montada, "freio")
	d.freio_traseiro_max *= 1.0 + 0.1 * opcao(montada, "freio")
	match opcao(montada, "suspensao"):
		1:
			d.mola_dianteira *= 1.25
			d.mola_traseira *= 1.25
			d.amortecedor_dianteiro *= 1.3
			d.amortecedor_traseiro *= 1.3
			d.inclinacao_max += 0.03
		2:
			d.rebaixo = 0.035
			d.curso_dianteiro -= 0.03
			d.curso_traseiro -= 0.025
			d.mola_dianteira *= 1.4
			d.mola_traseira *= 1.4
			d.amortecedor_dianteiro *= 1.3
			d.amortecedor_traseiro *= 1.3
		3:
			d.rebaixo = -0.035
			d.curso_dianteiro += 0.035
			d.curso_traseiro += 0.03
			d.mola_dianteira *= 0.9
			d.mola_traseira *= 0.9
			d.aderencia_terra *= 1.08
	match opcao(montada, "pneu"):
		1:
			d.aderencia *= 1.09
			d.aderencia_terra *= 0.85
			d.inclinacao_max += 0.05
		2:
			d.aderencia *= 0.95
			d.aderencia_terra *= 1.28
	return d


static func _preparar_motor(d: DadosMoto, montada: Dictionary) -> void:
	var ganho: Vector3 = Vector3.ZERO
	for id: String in GANHO:
		ganho += GANHO[id][opcao(montada, id)] as Vector3
	var ponto: Vector3 = ponto_da_mistura(montada)
	var faixas: Array[String] = ["baixa", "media", "alta"]
	for i: int in 3:
		var mistura: float = opcao(montada, faixas[i]) - 3.0
		ganho[i] += PASSO_CERTO * minf(mistura, ponto[i]) - PASSO_DEMAIS * maxf(mistura - ponto[i], 0.0)
	var estica: float = ESTICA_COMANDO[opcao(montada, "comando")]
	var turbo: Vector3 = TURBO[opcao(montada, "turbo")]
	var antes: Curve = d.curva_torque
	var corte_antes: float = d.corte_giro
	d.corte_giro = roundf(corte_antes * estica * (1.0 + 0.03 * opcao(montada, "corte")) / 50.0) * 50.0

	var pontos: Array[Vector2] = []
	var fim: float = d.corte_giro + 500.0
	for i: int in 41:
		var giro: float = fim * i / 40.0
		var parte: float = giro / corte_antes
		var alta: float = smoothstep(0.55, 0.8, parte)
		var baixa: float = 1.0 - smoothstep(0.25, 0.5, parte)
		var cento: float = ganho.x * baixa + ganho.z * alta + ganho.y * (1.0 - alta - baixa)
		var sopro: float = 1.0 + turbo.x * smoothstep(turbo.y, turbo.z, parte)
		# Depois do fim da curva original o motor perde o fôlego.
		var passou: float = maxf(giro / estica - antes.max_domain, 0.0) / antes.max_domain
		pontos.append(Vector2(giro, antes.sample(giro / estica) * (1.0 + cento / 100.0) * sopro * maxf(1.0 - passou * 3.0, 0.2)))
	var maior: float = 0.0
	for p: Vector2 in pontos:
		maior = maxf(maior, p.y)
	var curva: Curve = Curve.new()
	curva.max_domain = fim
	curva.max_value = maior
	for p: Vector2 in pontos:
		curva.add_point(p, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	d.curva_torque = curva


## Velocidade final (km/h) em que a força da roda empata com o ar, sem passar do corte.
static func final_kmh(d: DadosMoto) -> int:
	var melhor: float = 0.0
	for relacao: float in d.relacoes:
		var reducao: float = relacao * d.reducao_primaria * d.reducao_final
		for giro: int in range(2000, int(d.corte_giro), 100):
			var v: float = giro * TremDeForca.RPM / reducao * d.raio_traseiro
			var forca: float = d.curva_torque.sample(giro) * reducao * TremDeForca.RENDIMENTO / d.raio_traseiro * d.impulso
			if forca >= 0.5 * Moto.DENSIDADE_AR * d.arrasto_cda * v * v:
				melhor = maxf(melhor, v)
	return roundi(melhor * 3.6)
