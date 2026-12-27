# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).
Versionado [SemVer](https://semver.org/lang/es/).

## [1.1.0] - 2026-12-27

### Añadido

- `install.sh` / `make install`: instala la app en `~/.local/share/ssc` y crea
  el comando `ssc` (misma interfaz que `start.sh`) usable desde cualquier
  terminal; la instalación es autónoma (el repo puede borrarse después).
- `uninstall.sh` / `make uninstall`: elimina por completo la instalación
  (carpeta instalada, comando `ssc` y línea del PATH añadida).
- Opción **Desinstalar SSC** en el menú de `start.sh` y de la TUI (debajo de
  *Salir*).
- Banner ASCII integrado en la TUI (antes `lib/banner.sh`) y limpieza de la
  terminal al iniciar/salir en `start.sh`.

### Corregido

- `start.sh` no cargaba `lib/db.sh`: el modo shell fallaba con
  `db_list_sessions: command not found`.
- La TUI resolvía `keep-sessions.txt` y `backups/` según el directorio actual;
  ahora los resuelve junto al ejecutable (igual que el modo shell).
- Tests adaptados al contrato actual de `cleanup-sessions.sh` (antes 2/13 con
  bloqueos; ahora cubren también install/uninstall).

## [1.0.0] - 2026-10-22

### Añadido

- Limpieza de sesiones de opencode en modo lista blanca estricto.
- `--init-list` para generar `keep-sessions.txt` con todas las sesiones raíz.
- Dry-run por defecto; `--apply` para borrar, con confirmación interactiva.
- Backup consistente de la DB (API de backup de SQLite) antes de borrar.
- `--vacuum` opcional para recuperar espacio.
- Borrado en cascada (`session`, `message`, `part`, `todo`, `session_message`).
- Tests automáticos contra una DB de ejemplo + CI con ShellCheck.

[1.1.0]: https://github.com/<usuario>/session-cleanup/releases/tag/v1.1.0
[1.0.0]: https://github.com/<usuario>/session-cleanup/releases/tag/v1.0.0
