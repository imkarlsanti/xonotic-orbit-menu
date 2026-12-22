#!/usr/bin/env python3
"""Saca de la fuente del juego (xolonium-bold.otf, tabla 'kern') los pares de
mayúsculas, cifras y signos que llevan ajuste, para orbit_kern.qh.

El motor no aplica ese ajuste al texto del menú, y Orbit dibuja los títulos
letra a letra con espacio extra; sin él, pares como «LT» o «AV» quedan con un
hueco. Uso: tools/font_kern.py ruta/al/font-xolonium-*.pk3 > qcsrc/menu/xonotic/orbit_kern.qh
"""
import io
import struct
import sys
import zipfile

CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/.:-'"


def tables(d):
    n = struct.unpack(">H", d[4:6])[0]
    out = {}
    for i in range(n):
        tag, _, off, ln = struct.unpack(">4sIII", d[12 + 16 * i: 28 + 16 * i])
        out[tag.decode("latin1")] = (off, ln)
    return out


def cmap(d, t):
    co = t["cmap"][0]
    nt = struct.unpack(">H", d[co + 2:co + 4])[0]
    sub = None
    for i in range(nt):
        pid, eid, off = struct.unpack(">HHI", d[co + 4 + 8 * i: co + 12 + 8 * i])
        if pid == 3 and eid == 1:
            sub = co + off
    if sub is None or struct.unpack(">H", d[sub:sub + 2])[0] != 4:
        raise SystemExit("la fuente no tiene un cmap de formato 4")
    segx2 = struct.unpack(">H", d[sub + 6:sub + 8])[0]
    seg = segx2 // 2
    ends = struct.unpack(">%dH" % seg, d[sub + 14:sub + 14 + segx2])
    starts = struct.unpack(">%dH" % seg, d[sub + 16 + segx2:sub + 16 + 2 * segx2])
    deltas = struct.unpack(">%dh" % seg, d[sub + 16 + 2 * segx2:sub + 16 + 3 * segx2])
    ro = sub + 16 + 3 * segx2
    ros = struct.unpack(">%dH" % seg, d[ro:ro + segx2])

    def gid(ch):
        c = ord(ch)
        for i in range(seg):
            if starts[i] <= c <= ends[i]:
                if ros[i] == 0:
                    return (c + deltas[i]) & 0xFFFF
                a = ro + 2 * i + ros[i] + 2 * (c - starts[i])
                g = struct.unpack(">H", d[a:a + 2])[0]
                return (g + deltas[i]) & 0xFFFF if g else 0
        return 0
    return gid


def kern_pairs(d, t):
    ko = t["kern"][0]
    nt = struct.unpack(">H", d[ko + 2:ko + 4])[0]
    p, pairs = ko + 4, {}
    for _ in range(nt):
        _, slen, cov = struct.unpack(">HHH", d[p:p + 6])
        if cov >> 8 == 0:
            n = struct.unpack(">H", d[p + 6:p + 8])[0]
            for i in range(n):
                l, r, v = struct.unpack(">HHh", d[p + 14 + 6 * i:p + 20 + 6 * i])
                pairs[(l, r)] = v
        p += slen
    return pairs


def main():
    with zipfile.ZipFile(sys.argv[1]) as z:
        d = z.read("fonts/xolonium-bold.otf")
    t = tables(d)
    upm = struct.unpack(">H", d[t["head"][0] + 18:t["head"][0] + 20])[0]
    gid, pairs = cmap(d, t), kern_pairs(d, t)
    found = []
    for a in CHARS:
        for b in CHARS:
            v = pairs.get((gid(a), gid(b)), 0)
            if v:
                found.append("%s%s%+d" % (a, b, round(v * 1000 / upm)))
    print("#pragma once\n")
    print("// Generado por tools/font_kern.py a partir de fonts/xolonium-bold.otf: no editar a mano.")
    print("// Ajuste entre pares de letras (kerning) en milésimas del tamaño de la letra.")
    print("// Cada entrada: un espacio, las dos letras y el valor con signo.")
    print("const string ORBIT_KERN = \"", end="")
    line = ""
    for i, f in enumerate(found):
        line += " " + f
        if len(line) > 90:
            print(line + "\"\n\t\"", end="")
            line = ""
    print(line + " \";")
    print("// %d pares" % len(found), file=sys.stderr)


main()
