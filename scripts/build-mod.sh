#!/usr/bin/env bash
# Construye el mod completo: compila menu.dat, genera la skin «orbit» a partir
# de los archivos del juego y lo empaqueta todo en build/zzz-orbit-menu-<versión>.pk3
#
#   XONOTIC_DIR=ruta  carpeta de Xonotic (por defecto ~/Downloads/Xonotic-latest/Xonotic)
#   VERSION=x.y       versión que va en el nombre del archivo (por defecto 0.1.1)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XON="${XONOTIC_DIR:-$HOME/Downloads/Xonotic-latest/Xonotic}"
DATA_PK3="$(ls "$XON"/data/xonotic-*-data.pk3 2>/dev/null | head -n 1 || true)"
[ -n "$DATA_PK3" ] || { echo "No encuentro xonotic-*-data.pk3 en $XON/data (usa XONOTIC_DIR=...)" >&2; exit 1; }
VERSION="${VERSION:-0.1.1}"
OUT="$ROOT/build/pk3"

rm -rf "$OUT"
mkdir -p "$OUT/gfx/menu/orbit" "$OUT/gfx/hud/orbit"

mkdir -p "$ROOT/build"
WATERMARK="orbit-$VERSION" "$ROOT/scripts/build-menu.sh" > "$ROOT/build/build-menu.log" 2>&1 || { cat "$ROOT/build/build-menu.log"; exit 1; }
grep -aq "writing '.*menu.dat'" "$ROOT/build/build-menu.log" || { cat "$ROOT/build/build-menu.log"; exit 1; }
cp "$ROOT/build/menu.dat" "$OUT/menu.dat"

python3 -I "$ROOT/tools/make_skin.py" "$DATA_PK3" "$OUT/gfx/menu/orbit"
cp "$ROOT/skin/orbit/skinvalues.txt" "$OUT/gfx/menu/orbit/"
python3 -I "$ROOT/tools/make_hud.py" "$DATA_PK3" "$OUT/gfx/hud/orbit"
cp "$ROOT/skin/hud/hud_orbit.cfg" "$OUT/"
cp "$ROOT"/po/*.po "$OUT/"

python3 -I "$ROOT/tools/pack_pk3.py" "$OUT" "$ROOT/build/zzz-orbit-menu-$VERSION.pk3"
