#!/usr/bin/env bash
# Lanza Xonotic en una ventana con un perfil de prueba propio (testuser/),
# sin tocar tu configuración de ~/.xonotic, usando build/menu.dat si existe.
#
# Uso: scripts/run-game.sh [archivo.cfg con comandos de consola] [segundos máximos]
#   STOCK_MENU=1  usa el menú original del juego en vez de build/menu.dat
#   MENU_DAT=ruta usa otro menu.dat compilado (por ejemplo uno de prueba)
#   GAME=carpeta  carga además esa carpeta de mods del perfil (-game carpeta)
#   SOUND=1       deja el sonido activado (por defecto se lanza en silencio)
#   USERDIR=ruta  usa otra carpeta de perfil en vez de testuser/
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XON="${XONOTIC_DIR:-$HOME/Downloads/Xonotic-latest/Xonotic}"
USERDIR="${USERDIR:-$ROOT/testuser}"
CFG="${1-}"
MAXTIME="${2:-60}"

mkdir -p "$USERDIR/data"

MENU_DAT="${MENU_DAT:-$ROOT/build/menu.dat}"
if [ -f "$MENU_DAT" ] && [ -z "${STOCK_MENU-}" ]; then
	cp -f "$MENU_DAT" "$USERDIR/data/menu.dat"
else
	rm -f "$USERDIR/data/menu.dat"
fi

args=(-basedir "$XON" -userdir "$USERDIR" -condebug
	+vid_fullscreen 0 +vid_width 1280 +vid_height 720)
if [ -n "${GAME-}" ]; then
	args+=(-game "$GAME")
fi
if [ -z "${SOUND-}" ]; then
	args+=(+volume 0)
fi
if [ -n "$CFG" ]; then
	cp -f "$CFG" "$USERDIR/data/autotest.cfg"
	args+=(+exec autotest.cfg)
fi

rm -f "$USERDIR/data/qconsole.log"
timeout "$MAXTIME" "$XON/xonotic-linux64-sdl" "${args[@]}" || true
