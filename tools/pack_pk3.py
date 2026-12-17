#!/usr/bin/env python3
"""Empaqueta una carpeta en un .pk3 (zip) reproducible: orden fijo y fecha fija.

Uso: python3 tools/pack_pk3.py <carpeta> <salida.pk3>
"""
import os
import sys
import zipfile

STORED = (".jpg", ".png", ".ogg")  # ya vienen comprimidos


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, out = sys.argv[1], sys.argv[2]
    files = []
    for base, _dirs, names in os.walk(src):
        for n in names:
            full = os.path.join(base, n)
            files.append((os.path.relpath(full, src).replace(os.sep, "/"), full))
    files.sort()
    tmp = out + ".tmp"
    with zipfile.ZipFile(tmp, "w") as z:
        for rel, full in files:
            info = zipfile.ZipInfo(rel, date_time=(2026, 12, 16, 0, 0, 0))
            info.compress_type = zipfile.ZIP_STORED if rel.lower().endswith(STORED) else zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            with open(full, "rb") as f:
                z.writestr(info, f.read(), compresslevel=9 if info.compress_type == zipfile.ZIP_DEFLATED else None)
    os.replace(tmp, out)
    print("%s: %d archivos, %.1f MB" % (out, len(files), os.path.getsize(out) / 1e6))


if __name__ == "__main__":
    main()
