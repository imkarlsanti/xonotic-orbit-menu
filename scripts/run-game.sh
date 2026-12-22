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
#   NO_MASTERS=1  vacía los 7 servidores maestros: la lista de servidores queda vacía
#   ALLOW_CONNECT=1 deja que «Jugar ahora» y las filas de servidores se conecten de verdad
#                 (por defecto el menú solo anota a qué servidor entraría)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XON="${XONOTIC_DIR:-$HOME/Downloads/Xonotic-latest/Xonotic}"
USERDIR="${USERDIR:-$ROOT/testuser}"
CFG="${1-}"
MAXTIME="${2:-60}"

mkdir -p "$USERDIR/data"

# el menu.dat suelto va en data/ y, con GAME, también en esa carpeta: allí
# pesa más que el de data/ y que el del .pk3 del mod, y una copia vieja
# haría que se probara otro menú sin que se note
MENU_DAT="${MENU_DAT:-$ROOT/build/menu.dat}"
MENU_DIRS=("$USERDIR/data")
[ -n "${GAME-}" ] && MENU_DIRS+=("$USERDIR/$GAME")
for d in "${MENU_DIRS[@]}"; do
	if [ -f "$MENU_DAT" ] && [ -z "${STOCK_MENU-}" ]; then
		mkdir -p "$d"
		cp -f "$MENU_DAT" "$d/menu.dat"
	else
		rm -f "$d/menu.dat"
	fi
done

args=(-basedir "$XON" -userdir "$USERDIR" -condebug
	+vid_fullscreen 0 +vid_width 1280 +vid_height 720)
if [ -n "${GAME-}" ]; then
	args+=(-game "$GAME")
fi
if [ -z "${ALLOW_CONNECT-}" ]; then
	args+=(+set menu_orbit_dryrun 1)
fi
if [ -n "${NO_MASTERS-}" ]; then
	for m in sv_master1 sv_master2 sv_master3 sv_master4 sv_masterextra1 sv_masterextra2 sv_masterextra3; do
		args+=(+set "$m" '""')  # entre comillas: el motor descarta los argumentos vacíos
	done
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
