#!/usr/bin/env bash
# Instala el mod empaquetado y el menú de prueba en testuser/mods (perfil de prueba).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
rm -rf "$ROOT/testuser/mods"
mkdir -p "$ROOT/testuser/mods"
cp "$ROOT"/build/zzz-orbit-menu-*.pk3 "$ROOT/testuser/mods/"
cp "$ROOT/build/menu-orbittest.dat" "$ROOT/testuser/mods/menu.dat"
printf 'Xonotic con mods\n' > "$ROOT/testuser/mods/modinfo.txt"
