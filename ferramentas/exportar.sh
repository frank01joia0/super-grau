#!/usr/bin/env bash
# Gera em build/ as versões finais: Android, Linux, Windows e servidor. Uso:
#   GODOT=/caminho/do/godot CHAVE=/pasta/da/chave ferramentas/exportar.sh
# CHAVE tem super-grau.keystore e senha.txt. Sem a mesma chave, o Android recusa a atualização.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
CHAVE="${CHAVE:-../chaves}"
[ -s "$CHAVE/super-grau.keystore" ] && [ -s "$CHAVE/senha.txt" ] || { echo "Falta a chave em $CHAVE (veja o README)"; exit 1; }
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$(realpath "$CHAVE/super-grau.keystore")
GODOT_ANDROID_KEYSTORE_RELEASE_USER=super-grau
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(<"$CHAVE/senha.txt")
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

mkdir -p build
exportar() {
	rm -f "$2"
	# O Godot às vezes falha e ainda sai com zero.
	if ! "$GODOT" --headless --path . --export-release "$1" "$2" >build/exportar.log 2>&1 || [ ! -s "$2" ]; then
		cat build/exportar.log
		echo "FALHA ao exportar $1"
		exit 1
	fi
}
"$GODOT" --headless --path . --import >/dev/null 2>&1
exportar Android build/super-grau.apk
exportar Linux build/super-grau.x86_64
exportar Windows build/super-grau.exe
exportar "Servidor Linux" build/super-grau-servidor.x86_64
tar -czf build/super-grau-linux.tar.gz -C build --transform 's,^,super-grau/,' super-grau.x86_64
tar -czf build/super-grau-servidor.tar.gz -C build super-grau-servidor.x86_64 -C ../servidor instalar.sh super-grau.service
rm -f build/super-grau-windows.zip
zip -qj build/super-grau-windows.zip build/super-grau.exe
rm -f build/exportar.log build/super-grau.apk.idsig
ls -lh build
