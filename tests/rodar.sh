#!/usr/bin/env bash
# Uso: GODOT=/caminho/do/godot tests/rodar.sh
# Roda os testes de câmbio, de manobras, das quatro motos, dos botões de manobra, do zerinho com as entregas, da cidade com o piloto, do toque, das regras da rede, dos modos, dos comandos com o painel, da oficina e os da CG.
# O teste com jogos de verdade em uma rede ruim é separado: tests/rede.py.
# A CG roda a 30 e a 144 quadros por segundo; a trajetória deve ser idêntica.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
# Se o script do teste não carrega, --quit-after encerra logo e falta a linha "FALHAS".
rodar() {
	timeout 60 "$GODOT" --headless --path . --fixed-fps "$1" --quit-after 30000 "res://tests/$2.tscn" >"$logs/$3" 2>&1
	grep -q '^FALHAS.*: 0$' "$logs/$3"
}

logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
# Longe das opções e dos recordes de quem joga neste computador.
export XDG_DATA_HOME="$logs/dados"
rodar 144 testes 144 & pid144=$!
rodar 60 testes_cambio cambio & pidcambio=$!
rodar 60 testes_manobras manobras & pidmanobras=$!
rodar 60 testes_motos motos & pidmotos=$!
rodar 60 testes_botoes botoes & pidbotoes=$!
rodar 60 testes_estilo estilo & pidestilo=$!
rodar 60 testes_cidade cidade & pidcidade=$!
rodar 60 testes_toque toque & pidtoque=$!
rodar 60 testes_rede rede & pidrede=$!
rodar 60 testes_modos modos & pidmodos=$!
rodar 60 testes_comandos comandos & pidcomandos=$!
rodar 60 testes_oficina oficina & pidoficina=$!
rodar 30 testes 30 || falhou=1
wait "$pidcambio" || falhou=1
wait "$pidmanobras" || falhou=1
wait "$pidmotos" || falhou=1
wait "$pidbotoes" || falhou=1
wait "$pidestilo" || falhou=1
wait "$pidcidade" || falhou=1
wait "$pidtoque" || falhou=1
wait "$pidrede" || falhou=1
wait "$pidmodos" || falhou=1
wait "$pidcomandos" || falhou=1
wait "$pidoficina" || falhou=1
cat "$logs/cambio" "$logs/manobras" "$logs/motos" "$logs/botoes" "$logs/estilo" "$logs/cidade" "$logs/toque" "$logs/rede" "$logs/modos" "$logs/comandos" "$logs/oficina"
a30=$(<"$logs/30")
echo "$a30"
if [ "${falhou:-0}" = 1 ]; then echo "FALHA veja acima"; exit 1; fi
if grep -qE 'SCRIPT ERROR|^ERROR' "$logs/30" "$logs/cambio" "$logs/manobras" "$logs/motos" "$logs/botoes" "$logs/estilo" "$logs/cidade" "$logs/toque" "$logs/rede" "$logs/modos" "$logs/comandos" "$logs/oficina"; then echo "FALHA erros no log"; exit 1; fi
wait "$pid144" || { cat "$logs/144"; exit 1; }
a144=$(<"$logs/144")
if [ "$(grep TRAJETORIA <<<"$a30")" != "$(grep TRAJETORIA <<<"$a144")" ]; then
	echo "FALHA física muda com a taxa de quadros"
	grep TRAJETORIA <<<"$a144"
	exit 1
fi
echo "OK    física igual a 30 e 144 FPS"
