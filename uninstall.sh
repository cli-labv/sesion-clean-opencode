#!/usr/bin/env bash
#
# uninstall.sh
# Elimina por completo la instalación de SSC (session-cleanup):
#   - la carpeta de la app  (por defecto ~/.local/share/ssc)
#   - el comando `ssc`      (por defecto ~/.local/bin/ssc)
#   - la línea del PATH que añadió install.sh (marcador # ssc-session-cleanup)
#
# El repo NO se toca: tras desinstalar, ./start.sh sigue funcionando.
#
# Uso:
#   ./uninstall.sh                            # muestra qué borra y pide BORRAR
#   ./uninstall.sh --yes                      # sin confirmación
#   ./uninstall.sh --dir RUTA --bin-dir DIR   # instalación personalizada
#
set -e

ORIG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Si esta copia vive DENTRO de la carpeta que vamos a borrar (caso: menú de la
# app instalada), relanzamos desde una copia temporal para no borrar el script
# mientras se está ejecutando.
if [ "${SSC_UNINSTALL_REEXEC:-0}" != "1" ]; then
  TMP_SELF="$(mktemp)"
  cp "$ORIG_DIR/$(basename "${BASH_SOURCE[0]}")" "$TMP_SELF"
  SSC_UNINSTALL_REEXEC=1 SSC_ORIG_DIR="$ORIG_DIR" exec bash "$TMP_SELF" "$@"
fi
# shellcheck disable=SC2064  # $0 se expande al setear el trap: es la copia temporal
trap 'rm -f "$0"' EXIT

SCRIPT_DIR="${SSC_ORIG_DIR:-$ORIG_DIR}"
source "$SCRIPT_DIR/lib/common.sh"
init_colors

INSTALL_DIR="${SSC_INSTALL_DIR:-$HOME/.local/share/ssc}"
BIN_DIR="${SSC_BIN_DIR:-$HOME/.local/bin}"
LAUNCHER="$BIN_DIR/ssc"
ASSUME_YES=0

usage() {
  cat <<'EOF'
Uso:
  ./uninstall.sh                            Elimina la instalación de SSC
  ./uninstall.sh --yes                      Sin confirmación
  ./uninstall.sh --dir RUTA                 Carpeta instalada (por defecto ~/.local/share/ssc)
  ./uninstall.sh --bin-dir DIR              Carpeta del comando ssc (por defecto ~/.local/bin)
  ./uninstall.sh -h|--help                  Esta ayuda
EOF
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dir)     INSTALL_DIR="${2:?--dir requiere una ruta}"; shift ;;
    --bin-dir) BIN_DIR="${2:?--bin-dir requiere una ruta}"; shift ;;
    --yes|-y)  ASSUME_YES=1 ;;
    -h|--help) usage ;;
    *) echo "Opción desconocida: $1" >&2; exit 1 ;;
  esac
  shift
done

LAUNCHER="$BIN_DIR/ssc"
RC="$HOME/.bashrc"

if [ ! -e "$INSTALL_DIR" ] && [ ! -e "$LAUNCHER" ]; then
  echo "No hay instalación de SSC que eliminar:"
  echo "  $INSTALL_DIR"
  echo "  $LAUNCHER"
  exit 0
fi

echo "Se eliminará:"
if [ -e "$INSTALL_DIR" ]; then echo "  ${CYAN}$INSTALL_DIR${RESET}  (app instalada, incl. keep-sessions.txt y backups)"; fi
if [ -e "$LAUNCHER" ]; then echo "  ${CYAN}$LAUNCHER${RESET}  (comando ssc)"; fi
if grep -q "ssc-session-cleanup" "$RC" 2>/dev/null; then echo "  ${CYAN}$RC${RESET}  (línea del PATH)"; fi
echo

if [ "$ASSUME_YES" -ne 1 ]; then
  read -rp "  Escribe BORRAR para confirmar: " ans || ans=""
  if [ "$ans" != "BORRAR" ]; then
    echo "  ${DIM}Cancelado${RESET}"
    exit 1
  fi
fi

rm -rf "$INSTALL_DIR"
rm -f "$LAUNCHER"
if [ -f "$RC" ]; then
  sed -i '/# ssc-session-cleanup/d' "$RC" 2>/dev/null || true
fi

echo "  ${GREEN}✓${RESET} SSC desinstalado por completo"
echo "  ${DIM}El repo (si existe) sigue funcionando con ./start.sh${RESET}"