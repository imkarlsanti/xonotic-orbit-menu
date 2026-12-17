#!/usr/bin/env bash
# Compila gmqcc, el compilador de QuakeC de Xonotic. Resultado: build/gmqcc
#
#   XONOTIC_DIR=ruta  carpeta de Xonotic (por defecto ~/Downloads/Xonotic-latest/Xonotic)
#   GMQCC_SRC=ruta    código de gmqcc (por defecto ./gmqcc-src si existe, si no <Xonotic>/source/gmqcc)
#   CXX="..."         compilador de C++ (por defecto zig c++ si está en ~/.local/zig, si no c++)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XON="${XONOTIC_DIR:-$HOME/Downloads/Xonotic-latest/Xonotic}"
ZIG="${ZIG:-$HOME/.local/zig/zig}"
SRC="${GMQCC_SRC:-$ROOT/gmqcc-src}"
[ -d "$SRC" ] || SRC="$XON/source/gmqcc"
[ -f "$SRC/main.cpp" ] || { echo "No encuentro el código de gmqcc en $SRC (usa XONOTIC_DIR=... o GMQCC_SRC=...)" >&2; exit 1; }
if [ -z "${CXX-}" ]; then
	if [ -x "$ZIG" ]; then CXX="$ZIG c++"; else CXX="c++"; fi
fi

mkdir -p "$ROOT/build"

files=()
for f in ast code conout fold ftepp intrin ir lexer main opts parser stat utf8 util; do
	files+=("$SRC/$f.cpp")
done

# $CXX puede traer argumentos («zig c++»), por eso va sin comillas
# shellcheck disable=SC2086
$CXX -std=c++11 -O2 -fno-exceptions -fno-rtti \
	-Wno-parentheses -Wno-implicit-fallthrough -Wno-unqualified-std-cast-call \
	-Wno-date-time \
	"${files[@]}" -o "$ROOT/build/gmqcc"

"$ROOT/build/gmqcc" --version
