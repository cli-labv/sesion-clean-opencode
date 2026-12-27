#!/usr/bin/env bash
#
# install.sh
# Instala SSC (session-cleanup) para llamarlo con un comando simple desde
# cualquier terminal: `ssc` (abre la misma interfaz que ./start.sh).
#
# La instalación es autónoma (no depende del repo): se puede borrar el repo
# y `ssc` sigue funcionando. El repo además sigue usando ./start.sh con
# normalidad.
#
# Uso:
#   ./install.sh                           -> ~/.local/share/ssc + ~/.local/bin/ssc
#   ./install.sh --dir RUTA                -> carpeta de la app personalizada
#   ./install.sh --bin-dir DIR             -> carpeta del comando personalizada
#   ./install.sh --yes                     -> sin preguntas (PATH automático si toca)
#
# Desinstalar: ./uninstall.sh (o la opción del menú de la app).
#
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"
init_colors

INSTALL_DIR="$HOME/.local/share/ssc"
BIN_DIR="$HOME/.local/bin"
ASSUME_YES=0

usage() {
  cat <<'EOF'
Uso:
  ./install.sh                           Instala SSC y crea el comando `ssc`
  ./install.sh --dir RUTA                Carpeta de la app (por defecto ~/.local/share/ssc)
  ./install.sh --bin-dir DIR             Carpeta del comando ssc (por defecto ~/.local/bin)
  ./install.sh --yes                     No preguntar (añade el PATH si hace falta)
  ./install.sh -h|--help                 Esta ayuda

Requisitos: bash, python3 y opencode en el PATH (para usar la app).
La TUI debe estar compilada (tui/target/release/session-cleanup-tui copiado
a la raíz del repo); sin binario, ssc usa el menú de texto.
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

for f in start.sh cleanup-sessions.sh uninstall.sh; do
  if [ ! -f "$SCRIPT_DIR/$f" ]; then
    echo "${RED}ERROR:${RESET} falta $SCRIPT_DIR/$f" >&2
    exit 1
  fi
done
if [ ! -x "$SCRIPT_DIR/session-cleanup-tui" ]; then
  echo "${YELLOW}⚠${RESET} No hay binario TUI: ssc abrirá el menú de texto"
fi

mkdir -p "$INSTALL_DIR" "$BIN_DIR"

# Código de la app (lib/skills se reemplazan completos; keep-sessions.txt y
# backups/ de una instalación previa NO se tocan).
rm -rf "$INSTALL_DIR/lib" "$INSTALL_DIR/skills"
cp -R "$SCRIPT_DIR/lib" "$SCRIPT_DIR/skills" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/start.sh" "$SCRIPT_DIR/cleanup-sessions.sh" "$SCRIPT_DIR/uninstall.sh" "$INSTALL_DIR/"
if [ -f "$SCRIPT_DIR/keep-sessions.example.txt" ]; then
  cp "$SCRIPT_DIR/keep-sessions.example.txt" "$INSTALL_DIR/"
fi
if [ -x "$SCRIPT_DIR/session-cleanup-tui" ]; then
  cp "$SCRIPT_DIR/session-cleanup-tui" "$INSTALL_DIR/"
  chmod +x "$INSTALL_DIR/session-cleanup-tui"
fi

cat > "$BIN_DIR/ssc" <<EOF
#!/usr/bin/env bash
# Lanzador de SSC — generado por install.sh (no editar)
exec "$INSTALL_DIR/start.sh" "\$@"
EOF
chmod +x "$BIN_DIR/ssc"

# PATH: solo se toca ~/.bashrc si el bin dir es el estándar y falta en PATH.
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    if [ "$BIN_DIR" != "$HOME/.local/bin" ]; then
      echo "${YELLOW}⚠${RESET} Añade ${CYAN}$BIN_DIR${RESET} al PATH para poder usar ${BOLD}ssc${RESET}"
    else
      RC="$HOME/.bashrc"
      want=0
      if [ "$ASSUME_YES" -eq 1 ]; then
        want=1
      else
        read -rp "  $BIN_DIR no está en el PATH. ¿Añadirlo a ~/.bashrc? (s/N) " ans || ans=""
        case "$ans" in s|S|y|Y) want=1 ;; esac
      fi
      if [ "$want" -eq 1 ] && ! grep -q "ssc-session-cleanup" "$RC" 2>/dev/null; then
        printf 'export PATH="%s:$PATH"  # ssc-session-cleanup\n' "$BIN_DIR" >> "$RC"
        echo "${GREEN}✓${RESET} PATH añadido en $RC (abre una terminal nueva o: source $RC)"
      fi
    fi
    ;;
esac

echo
echo "${GREEN}✓${RESET} SSC instalado en ${CYAN}$INSTALL_DIR${RESET}"
echo "  Comando: ${BOLD}ssc${RESET} — abre la app (igual que ./start.sh del repo)"
echo "  Desinstalar: ./uninstall.sh o la opción del menú de la app"