#!/usr/bin/env bash
#
# tests/run-tests.sh
# Pruebas de cleanup-sessions.sh e install/uninstall contra una base de datos
# de EJEMPLO. No toca tu base real: crea un entorno temporal y un 'opencode'
# falso en PATH.
#
# Uso: ./tests/run-tests.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/cleanup-sessions.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0

ok()   { PASS=$((PASS + 1)); echo "  ok   $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL $1" >&2; }

assert_eq() { # <esperado> <real> <mensaje>
  if [ "$1" = "$2" ]; then ok "$3"; else fail "$3 (esperado='$1' real='$2')"; fi
}

assert_contains() { # <texto> <subcadena> <mensaje>
  if [[ "$1" == *"$2"* ]]; then ok "$3"; else fail "$3 (no contiene '$2')"; fi
}

# ---------- entorno de ejemplo ----------
DB="$TMP/opencode.db"
mkdir -p "$TMP/bin"

cat > "$TMP/bin/opencode" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = "debug" ] && [ "${2:-}" = "paths" ]; then
  echo "db $DEMO_DB"
  exit 0
fi
exit 1
EOF
chmod +x "$TMP/bin/opencode"
export PATH="$TMP/bin:$PATH"
export DEMO_DB="$DB"

python3 - "$DB" <<'PY'
import sqlite3, sys
db = sys.argv[1]
c = sqlite3.connect(db)
c.executescript("""
CREATE TABLE session_v2 (
  id TEXT PRIMARY KEY, title TEXT, directory TEXT,
  time_created INTEGER, parent_id TEXT
);
CREATE TABLE session (
  id TEXT PRIMARY KEY, title TEXT, directory TEXT,
  time_created INTEGER, parent_id TEXT
);
CREATE TABLE message (id TEXT PRIMARY KEY, session_id TEXT);
CREATE TABLE part (id TEXT PRIMARY KEY, session_id TEXT);
CREATE TABLE todo (id TEXT PRIMARY KEY, session_id TEXT);
CREATE TABLE session_message (id TEXT PRIMARY KEY, session_id TEXT);
""")

# (id, titulo, padre)  -> 3 raices, 1 hija colgando de la raiz 1
rows = [
    ("ses_keep0000000000000000000001", "raiz conservada", None),
    ("ses_keep0000000000000000000002", "otra raiz conservada", None),
    ("ses_del00000000000000000000003", "raiz a borrar", None),
    ("ses_del00000000000000000000004", "hija de la raiz 1", "ses_keep0000000000000000000001"),
]
for i, (sid, title, parent) in enumerate(rows):
    c.execute(
        "INSERT INTO session_v2 (id,title,directory,time_created,parent_id) VALUES (?,?,?,?,?)",
        (sid, title, "/tmp/demo", 1700000000000 + i * 1000, parent),
    )
    c.execute("INSERT INTO session (id,title,directory,time_created,parent_id) VALUES (?,?,?,?,?)",
              (sid, title, "/tmp/demo", 1700000000000 + i * 1000, parent))
    for table in ("message", "part", "todo", "session_message"):
        c.execute(f"INSERT INTO {table} (id,session_id) VALUES (?,?)", (f"{table}_{i}", sid))
c.commit()
PY

KEEP="$TMP/keep-sessions.txt"
run() { KEEP_FILE="$KEEP" "$SCRIPT" "$@"; }

# Quita secuencias ANSI/escape para poder asertar sobre texto plano
strip_ansi() { sed 's/\x1b\[[0-9;]*[A-Za-z]//g'; }

count() { python3 - "$DB" "$1" <<'PY'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
print(c.execute(f"SELECT count(*) FROM {sys.argv[2]}").fetchone()[0])
PY
}

echo "== --init-list"
out="$(run --init-list | strip_ansi)"
grep -q '^ses_keep0000000000000000000001' "$KEEP" \
  && ok "genera la lista con las sesiones" || fail "no genero la lista"
assert_contains "$out" "sesiones raíz" "informa cuantas sesiones raiz hay"

# Solo conservamos la primera raiz; el resto (incluida su hija) debe caer.
cat > "$KEEP" <<'EOF'
# prueba
ses_keep0000000000000000000001
EOF

echo "== sin --apply (solo simulacion/ayuda)"
out="$(run | strip_ansi)"
assert_contains "$out" "--apply" "indica que hace falta --apply"
assert_eq "4" "$(count session_v2)" "sin --apply no modifica la DB"

echo "== --apply (modo estricto)"
out="$(run --apply --yes --no-backup | strip_ansi)"
assert_contains "$out" "Conservar: 1" "resume 1 a conservar"
[[ "$out" =~ Borrar:\ +3 ]] && ok "resume 3 a borrar" || fail "resume 3 a borrar (no encontrado)"
assert_eq "1" "$(count session_v2)" "sobrevive solo la sesion listada"
assert_eq "1" "$(count session)" "borra tambien de la tabla legada"
assert_eq "1" "$(count message)" "borra mensajes en cascada"
assert_eq "1" "$(count part)" "borra parts en cascada"
assert_eq "1" "$(count todo)" "borra todos en cascada"
assert_eq "1" "$(count session_message)" "borra session_message en cascada"

echo "== segunda ejecucion"
out="$(run --apply --yes --no-backup)"
assert_contains "$out" "Nada que borrar" "idempotente"

echo "== install/uninstall (comando ssc)"
INST="$TMP/inst"
INST_BIN="$TMP/inst-bin"
KEEP2="$TMP/keep-inst.txt"
"$ROOT/install.sh" --dir "$INST" --bin-dir "$INST_BIN" --yes >/dev/null
if [ -x "$INST_BIN/ssc" ]; then ok "crea el comando ssc"; else fail "crea el comando ssc"; fi
if [ -x "$INST/session-cleanup-tui" ]; then ok "copia el binario TUI"; else fail "copia el binario TUI"; fi
if [ -f "$INST/lib/db.sh" ]; then ok "copia lib/"; else fail "copia lib/"; fi
# La DB ya tiene 1 sesión (las demás se borraron arriba); ssc debe verla.
KEEP_FILE="$KEEP2" "$INST_BIN/ssc" --init-list >/dev/null
if grep -q '^ses_keep0000000000000000000001' "$KEEP2" 2>/dev/null; then
  ok "ssc funciona instalado (init-list)"
else
  fail "ssc funciona instalado (init-list)"
fi
"$ROOT/uninstall.sh" --dir "$INST" --bin-dir "$INST_BIN" --yes >/dev/null
if [ ! -e "$INST" ] && [ ! -e "$INST_BIN/ssc" ]; then
  ok "uninstall elimina la instalación completa"
else
  fail "uninstall elimina la instalación completa"
fi

echo
echo "Resultado: $PASS ok, $FAIL fallos"
[ "$FAIL" -eq 0 ] || exit 1
