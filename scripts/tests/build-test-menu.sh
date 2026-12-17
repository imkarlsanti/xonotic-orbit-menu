#!/usr/bin/env bash
# Compila build/menu-orbittest.dat: el menú con los comandos de prueba de
# scripts/tests/orbittest.patch («menu_cmd orbittest ...»). No deja cambios en qcsrc.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
git apply scripts/tests/orbittest.patch
trap 'git apply -R scripts/tests/orbittest.patch' EXIT
scripts/build-menu.sh > build/build-test-menu.log 2>&1 || true
grep -aq "writing '.*menu.dat'" build/build-test-menu.log || { cat build/build-test-menu.log; exit 1; }
cp build/menu.dat build/menu-orbittest.dat
echo "build/menu-orbittest.dat listo"
