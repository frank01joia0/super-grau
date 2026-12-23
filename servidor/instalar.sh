#!/usr/bin/env bash
# Uso: sudo bash instalar.sh
# Instala ou atualiza o servidor do Super Grau. Não mexe no firewall nem no roteador.
set -euo pipefail
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "Rode com sudo ou como root."; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "Este servidor é só para x86_64."; exit 1; }
glibc="$(getconf GNU_LIBC_VERSION | cut -d' ' -f2)"
[ "$(printf '%s\n' 2.34 "$glibc" | sort -V | head -1)" = 2.34 ] || { echo "Precisa do Debian 12 ou mais novo."; exit 1; }
install -d /opt/super-grau
install -m 755 super-grau-servidor.x86_64 /opt/super-grau/
install -m 644 super-grau.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable super-grau
systemctl restart super-grau
sleep 5
if ! systemctl is-active --quiet super-grau || [ "$(systemctl show -p NRestarts --value super-grau)" != 0 ]; then
	journalctl -u super-grau -n 30 --no-pager
	echo "O servidor não ficou de pé; o motivo está acima."
	exit 1
fi
echo "Servidor ligado na porta 24680/UDP. Endereços desta máquina: $(hostname -I)"
