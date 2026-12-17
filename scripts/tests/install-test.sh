#!/usr/bin/env bash
# Instala el mod empaquetado y el menú de prueba en testuser/mods (perfil de prueba).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
rm -rf "$ROOT/testuser/mods"
mkdir -p "$ROOT/testuser/mods"
# solo la versión más reciente: con dos, la de nombre posterior (p. ej. 0.1 frente a 0.1.1) taparía a la otra
cp "$(ls -t "$ROOT"/build/zzz-orbit-menu-*.pk3 | head -1)" "$ROOT/testuser/mods/"
cp "$ROOT/build/menu-orbittest.dat" "$ROOT/testuser/mods/menu.dat"
printf 'Xonotic con mods\n' > "$ROOT/testuser/mods/modinfo.txt"
