#!/usr/bin/env bash
# Genera en patches/ los arreglos del menú original, listos para aplicarse con
# «git am» en un fork de xonotic-data.pk3dir y enviarse como merge request.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
rm -rf patches
mkdir patches
n=1
for subject in \
	"Menu: don't start the menu music on menu_restart during a match" \
	"Server list: keep the selected server when changing the filters" \
	"Server list: don't highlight the first entry before a server is selected"
do
	c="$(git log --format=%H --fixed-strings --grep="$subject" -n 1)"
	[ -n "$c" ] || { echo "No encuentro el commit «$subject»" >&2; exit 1; }
	git format-patch -1 "$c" -o patches --start-number "$n" --no-signature
	n=$((n + 1))
done
