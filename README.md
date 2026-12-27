# session-cleanup

Limpia la base de datos de sesiones de [opencode](https://opencode.ai) conservando
solo las sesiones que tú decidas (modo lista blanca / estricto).

Pensado para cuando la DB acumula miles de sesiones y quieres recuperar espacio
sin perder las que te importan.

Se usa desde la terminal con `./start.sh` (o el comando `ssc` una vez
instalado): interfaz con banner (TUI en Rust) o menú de texto, más un modo
directo no interactivo (`cleanup-sessions.sh`) para scripts y CI.

## Requisitos

- `bash` 4+ (usa arrays asociativos)
- `python3` (accede a SQLite con la librería estándar)
- `opencode` en el `PATH` (solo para localizar la DB)

La interfaz con banner (TUI, en Rust/ratatui) viene compilada en el repo
(`session-cleanup-tui`). Para recompilarla desde el código fuente necesitas
`cargo` (Rust): `cd tui && cargo build --release` y copia el binario a la raíz.

## Instalación

### Desde el repo (sin instalar)

```bash
git clone https://github.com/<usuario>/session-cleanup.git
cd session-cleanup
./start.sh
```

### Instalar el comando `ssc`

Instala la app fuera del repo (en `~/.local/share/ssc`) y crea el comando
`ssc`, que abre la misma interfaz que `./start.sh` desde cualquier terminal.
La instalación es autónoma: puedes borrar el repo y `ssc` sigue funcionando.

```bash
./install.sh        # o: make install
ssc                 # abre la app desde cualquier ruta
```

Opciones de `install.sh`: `--dir RUTA`, `--bin-dir DIR`, `--yes`.

### Desinstalar

```bash
./uninstall.sh      # o: make uninstall
```

Elimina la carpeta instalada (incl. su `keep-sessions.txt` y `backups/`), el
comando `ssc` y la línea del PATH que añadió el instalador. También hay una
opción **Desinstalar SSC** en el menú de la app (debajo de *Salir*). El repo
no se toca: `./start.sh` sigue disponible.

## Uso

### Interfaz interactiva (`./start.sh` o `ssc`)

Con terminal interactiva abre la **TUI** (banner + menús con teclado); sin
ella (o desde un script) usa el menú de texto. Opciones de cada interfaz:

| # | TUI (con terminal) | Menú de texto |
| --- | --- | --- |
| 1 | Ver sesiones | Ver todas las sesiones |
| 2 | Seleccionar conservar/eliminar | Seleccionar conservar/eliminar |
| 3 | Editar keep-sessions.txt | Limpieza automática |
| 4 | Limpieza automática | Generar/actualizar keep-sessions.txt |
| 5 | Marcar todas y guardar | Editar keep-sessions.txt |
| 0 | Salir | Salir |
| 6 | Desinstalar SSC | Desinstalar SSC |

En la TUI: ↑↓ navegar, ENTER seleccionar, ESPACIO alternar, A/N/I marca
todas/ninguna/invierte, ESC/q volver.

Flujo típico: generar la lista (opción 4 del menú de texto o
`cleanup-sessions.sh --init-list`) → editar `keep-sessions.txt` dejando solo
lo que quieres conservar → limpieza automática → confirmar escribiendo
`BORRAR`. La limpieza siempre es **estricta**: solo sobreviven las IDs
listadas.

### Flujo directo (sin menú, para scripts/CI)

```bash
# 1. Genera keep-sessions.txt con TODAS las sesiones raíz
./cleanup-sessions.sh --init-list

# 2. Edita keep-sessions.txt y deja SOLO las que quieras conservar
$EDITOR keep-sessions.txt

# 3. Borrar (pide escribir BORRAR para confirmar)
./cleanup-sessions.sh --apply

# 4. Borrar sin preguntar (para scripts)
./cleanup-sessions.sh --apply --yes

# 5. Compactar la DB tras borrar
./cleanup-sessions.sh --apply --vacuum
```

### Opciones

Válidas para `cleanup-sessions.sh` y `start.sh`/`ssc`:

| Opción | Descripción |
| --- | --- |
| `--init-list` | Genera/regenera `keep-sessions.txt` con todas las sesiones raíz |
| `--force` | Permite que `--init-list` sobrescriba una lista existente |
| `--apply` | Borra según `keep-sessions.txt` (pide confirmar escribiendo `BORRAR`); sin esta opción no se borra nada |
| `--yes`, `-y` | No pide confirmación interactiva |
| `--no-backup` | No hace copia de seguridad antes de borrar |
| `--vacuum` | Compacta la DB después de borrar (recupera disco) |
| `-h`, `--help` | Muestra la ayuda |

## Cómo funciona

- Lee la tabla viva `session_v2` y la tabla legada `session`.
- **Modo estricto**: solo sobreviven las IDs listadas literalmente en
  `keep-sessions.txt`. Las sub-sesiones (hijas) de una sesión conservada también
  se borran; para mantener una hija, añádela a la lista.
- Antes de borrar crea una copia de la DB en `backups/`: copia consistente con
  la API de backup de SQLite en el modo shell (`backups/<fecha>/opencode.db`);
  en la TUI es una copia simple junto al ejecutable.
- Borra en cascada los registros asociados (`message`, `part`, `todo`,
  `session_message`).

## Ejemplo

`keep-sessions.example.txt` es la plantilla de la lista blanca. Para probar la
app sin arriesgar tu DB real:

```bash
make test
```

Los tests crean una SQLite de ejemplo con sesiones ficticias y un `opencode`
falso en el `PATH`; verifican que sin `--apply` no se borra nada, el borrado en
cascada, el modo estricto, la idempotencia y el ciclo completo de
install/uninstall del comando `ssc`. Nunca tocan `~/.local/share/opencode/`.

## Estructura

```
start.sh                    punto de inicio: TUI con banner o menú de texto
cleanup-sessions.sh         modo directo/no interactivo (aplicar borrado)
install.sh                  instala la app y crea el comando `ssc`
uninstall.sh                elimina por completo la instalación
session-cleanup-tui         binario de la TUI (código en tui/)
tui/                        fuente Rust de la TUI (ratatui + rusqlite)
lib/                        funciones comunes (DB, colores, menús)
skills/                     habilidades reutilizables (lista, whitelist, backup)
keep-sessions.example.txt   plantilla de lista blanca
tests/run-tests.sh          tests contra una DB de ejemplo
.github/workflows/ci.yml    CI: bash -n + ShellCheck + tests
Makefile                    make test / lint / check / install / uninstall / clean
```

## Seguridad

- **No se borra nada** sin `--apply` (o la opción de limpieza del menú) y sin
  confirmar escribiendo `BORRAR` (salvo `--yes`).
- Antes de borrar se crea una copia de la DB en `backups/` (junto al repo o a
  la carpeta instalada), salvo que pases `--no-backup`.
- Cierra opencode antes de borrar (o al menos antes de `--vacuum`) para evitar
  bloqueos y resultados inconsistentes.
- `keep-sessions.txt`, `backups/` y `*.db` están en `.gitignore`: contienen tus
  IDs, títulos y datos personales. No los subas a git.

## Contribuir

Ver [CONTRIBUTING.md](CONTRIBUTING.md). Para vulnerabilidades, ver
[SECURITY.md](SECURITY.md). Historial de cambios en [CHANGELOG.md](CHANGELOG.md).

## Licencia

MIT. Ver [LICENSE](LICENSE).
