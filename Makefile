.PHONY: test lint check install uninstall clean help

help:
	@echo "make test      - ejecuta los tests (DB de ejemplo)"
	@echo "make lint      - bash -n + shellcheck"
	@echo "make check     - lint + tests"
	@echo "make install   - instala SSC y crea el comando 'ssc'"
	@echo "make uninstall - elimina la instalación de SSC"
	@echo "make clean     - borra backups/ locales"

test:
	./tests/run-tests.sh

lint:
	bash -n start.sh cleanup-sessions.sh install.sh uninstall.sh tests/run-tests.sh
	@if command -v shellcheck >/dev/null 2>&1; then \
		shellcheck -S warning start.sh cleanup-sessions.sh install.sh uninstall.sh tests/run-tests.sh; \
	else \
		echo "shellcheck no instalado: se omite (apt install shellcheck)"; \
	fi

check: lint test

install:
	./install.sh

uninstall:
	./uninstall.sh

clean:
	rm -rf backups
