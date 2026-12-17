#!/usr/bin/env bash
# Compila menu.dat a partir de ./qcsrc. Resultado: build/menu.dat (y build/menu.lno)
#
#   GMQCC=ruta      compilador de QuakeC (por defecto build/gmqcc, ver scripts/build-gmqcc.sh)
#   CPP="..."       preprocesador de C (por defecto zig cc si está en ~/.local/zig, si no cc)
#   WATERMARK=texto marca de versión dentro de menu.dat
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ZIG="${ZIG:-$HOME/.local/zig/zig}"
GMQCC="${GMQCC:-$ROOT/build/gmqcc}"
if [ -z "${CPP-}" ]; then
	if [ -x "$ZIG" ]; then CPP="$ZIG cc -xc -E -std=c23"; else CPP="cc -xc -E"; fi
fi
[ -x "$GMQCC" ] || { echo "Falta gmqcc en $GMQCC: ejecuta antes scripts/build-gmqcc.sh" >&2; exit 1; }

mkdir -p "$ROOT/build" "$ROOT/.tmp"
cd "$ROOT/qcsrc"

# qcc.sh espera WORKDIR relativo a qcsrc/ (lo usa también desde qcsrc/tools/)
WORKDIR=../.tmp \
CPP="$CPP" \
QCC="$GMQCC" \
QCCFLAGS_WATERMARK="${WATERMARK:-orbit-dev}" \
	./tools/qcc.sh menu "$ROOT/build/menu.dat" menu/progs.inc 2>&1 | grep -av '^+ ' || true

test -s "$ROOT/build/menu.dat" && ls -la "$ROOT/build/menu.dat"
