#!/usr/bin/env python3
"""Genera las imágenes de la skin «orbit» del menú de Xonotic.

Uso:
    python3 tools/make_skin.py <xonotic-data.pk3> <carpeta de salida>

Lee del pk3 del juego la foto de fondo y el logo de la skin «luma», y los iconos
que no rediseñamos (tipos de partida, iconos de servidor, cursores secundarios...).
Todo lo demás (marcos, botones, casillas, deslizadores...) se dibuja aquí.
"""
import io
import math
import os
import sys
import posixpath
import zipfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4  # supermuestreo para bordes suaves
LUMA = "gfx/menu/luma/"


# ---------------------------------------------------------------- utilidades

def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def color_at(stops, t):
    if t <= stops[0][0]:
        return stops[0][1]
    for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
        if t <= p1:
            u = 0.0 if p1 == p0 else (t - p0) / (p1 - p0)
            return tuple(c0[i] + (c1[i] - c0[i]) * u for i in range(4))
    return stops[-1][1]


def gradient(W, H, stops, axis):
    n = W if axis == "x" else H
    strip = Image.new("RGBA", (n, 1) if axis == "x" else (1, n))
    px = strip.load()
    for i in range(n):
        c = tuple(int(round(v)) for v in color_at(stops, i / max(1, n - 1)))
        if axis == "x":
            px[i, 0] = c
        else:
            px[0, i] = c
    return strip.resize((W, H), Image.Resampling.NEAREST)


def make_fill(W, H, spec):
    if spec[0] == "solid":
        return Image.new("RGBA", (W, H), spec[1])
    return gradient(W, H, spec[2], spec[1])


def cham(x0, y0, x1, y1, tl=0, tr=0, br=0, bl=0):
    """Rectángulo con esquinas cortadas a 45 grados."""
    pts = [(x0 + tl, y0)]
    pts += [(x1 - tr, y0), (x1, y0 + tr)] if tr else [(x1, y0)]
    pts += [(x1, y1 - br), (x1 - br, y1)] if br else [(x1, y1)]
    pts += [(x0 + bl, y1), (x0, y1 - bl)] if bl else [(x0, y1)]
    if tl:
        pts += [(x0, y0 + tl)]
    return pts


def poly_mask(W, H, poly):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m


def masked(fill, mask):
    out = fill.copy()
    out.putalpha(ImageChops.multiply(fill.getchannel("A"), mask))
    return out


def glow_layer(W, H, mask, color, radius):
    blurred = mask.filter(ImageFilter.GaussianBlur(radius))
    g = Image.new("RGBA", (W, H), color[:3] + (0,))
    g.putalpha(blurred.point(lambda v: v * color[3] // 255))
    return g


def edge_fade(W, H, dist):
    """Máscara que va de 0 en el borde de la imagen a 255 a «dist» píxeles de él:
    el resplandor se apaga del todo antes del borde en vez de cortarse en seco
    (si no, alrededor del botón se ve una caja tenue con esquinas rectas)."""
    def ramp(n):
        out = []
        for i in range(n):
            t = min(1.0, min(i, n - 1 - i) / dist) if dist > 0 else 1.0
            out.append(int(255 * t * t * (3 - 2 * t)))
        return out
    h = Image.new("L", (W, 1))
    h.putdata(ramp(W))
    v = Image.new("L", (1, H))
    v.putdata(ramp(H))
    return ImageChops.darker(h.resize((W, H), Image.NEAREST), v.resize((W, H), Image.NEAREST))


def comp(base, layer):
    return Image.alpha_composite(base, layer)


class Canvas:
    """Lienzo supermuestreado: se dibuja en coordenadas de la textura final."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.W, self.H = w * SS, h * SS
        self.im = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))

    def s(self, v):
        return v * SS

    def poly(self, pts):
        return [(x * SS, y * SS) for x, y in pts]

    def fill_poly(self, pts, spec):
        m = poly_mask(self.W, self.H, self.poly(pts))
        self.im = comp(self.im, masked(make_fill(self.W, self.H, spec), m))

    def faded(self, glow, pts):
        """Resplandor apagado hacia el borde de la imagen, en el margen libre que
        queda entre la figura (pts) y ese borde."""
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        room = min(min(xs), min(ys), self.w - max(xs), self.h - max(ys))
        if room <= 0:
            return glow
        glow.putalpha(ImageChops.multiply(glow.getchannel("A"), edge_fade(self.W, self.H, room * SS)))
        return glow

    def glow_poly(self, pts, color, radius):
        m = poly_mask(self.W, self.H, self.poly(pts))
        self.im = comp(self.im, self.faded(glow_layer(self.W, self.H, m, color, radius * SS), pts))

    def lines(self, segments, color, width, glow=None):
        layer = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for seg in segments:
            d.line([(x * SS, y * SS) for x, y in seg], fill=color, width=int(width * SS), joint="curve")
        if glow:
            g = glow_layer(self.W, self.H, layer.getchannel("A"), glow[0], glow[1] * SS)
            self.im = comp(self.im, self.faded(g, [p for seg in segments for p in seg]))
        self.im = comp(self.im, layer)

    def plate(self, box, cuts, outer=None, inner=None, inset=1.0, glow=None):
        """Placa al estilo del boceto: borde (outer) y relleno (inner) encima."""
        x0, y0, x1, y1 = box
        tl, tr, br, bl = cuts
        outer_pts = cham(x0, y0, x1, y1, tl, tr, br, bl)
        if glow:
            self.glow_poly(outer_pts, glow[0], glow[1])
        if outer:
            self.fill_poly(outer_pts, outer)
        if inner:
            k = (2 - math.sqrt(2)) * inset
            cut = lambda c: max(0.0, c - k) if c else 0
            inner_pts = cham(x0 + inset, y0 + inset, x1 - inset, y1 - inset,
                             cut(tl), cut(tr), cut(br), cut(bl))
            self.fill_poly(inner_pts, inner)

    def done(self, alpha=1.0):
        out = self.im.reduce(SS)
        if alpha != 1.0:
            out.putalpha(out.getchannel("A").point(lambda v: int(v * alpha)))
        return out


# ---------------------------------------------------------------- paleta

CYAN = hexc("58b8ff")
EDGE_HOT = ("grad", "x", [(0, hexc("a6ddff")), (0.6, hexc("3d8fe0")), (1, hexc("2a6fc0"))])
FILL_HOT = ("grad", "x", [(0, (36, 110, 210, 240)), (0.55, (18, 62, 130, 235)), (1, (10, 34, 72, 235))])
EDGE_ORANGE = ("grad", "x", [(0, hexc("ffc27a")), (0.5, hexc("ff7a1a")), (1, hexc("c2410c"))])
FILL_ORANGE = ("grad", "x", [(0, (196, 78, 10, 245)), (0.6, (120, 40, 6, 240)), (1, (62, 20, 4, 235))])
EDGE_ORANGE_HOT = ("grad", "x", [(0, hexc("ffe0b0")), (0.5, hexc("ff9a3d")), (1, hexc("e0560f"))])
FILL_ORANGE_HOT = ("grad", "x", [(0, (230, 104, 22, 248)), (0.6, (152, 56, 10, 242)), (1, (82, 28, 6, 238))])
FILL_ORANGE_PRESS = ("grad", "x", [(0, (255, 150, 60, 250)), (0.6, (196, 80, 14, 245)), (1, (110, 40, 8, 240))])
ORANGE = hexc("ff8a2a")
ORANGE_GLOW = (255, 122, 26, 200)


def chevrons(cv, x, cy, scale, color, glow=None):
    segs = []
    for off in (2, 14, 26):
        segs.append([(x + off * scale, cy - 8 * scale), (x + (off + 9) * scale, cy), (x + off * scale, cy + 8 * scale)])
    cv.lines(segs, color, 3 * scale, glow)


def marker(cv, x0, y0, x1, y1, color=ORANGE, glow=ORANGE_GLOW, radius=4):
    pts = cham(x0, y0, x1, y1)
    cv.glow_poly(pts, glow, radius)
    cv.fill_poly(pts, ("solid", color))


# ---------------------------------------------------------------- texturas

def nav(state):
    """Placa del menú de la izquierda (512x128, 3 tramos, con margen para el brillo)."""
    cv = Canvas(512, 128)
    box, cuts = (12, 12, 500, 116), (21, 0, 21, 0)
    if state in ("n", "d"):
        cv.plate(box, cuts, ("solid", (110, 180, 255, 71)),
                 ("grad", "x", [(0, (8, 20, 38, 240)), (1, (8, 18, 34, 184))]), 1.2)
    elif state == "f":
        cv.plate(box, cuts, EDGE_HOT, FILL_HOT, 2.4, glow=((70, 170, 255, 150), 9))
        marker(cv, 12, 40, 18, 88)
        chevrons(cv, 423, 64, 1.17, hexc("ff9a3d"), glow=((255, 120, 30, 140), 3))
    elif state == "c":
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_HOT, 2.4, glow=((255, 130, 40, 150), 9))
        marker(cv, 12, 40, 18, 88, color=hexc("fff1e0"))
        chevrons(cv, 423, 64, 1.17, hexc("fff1e0"))
    return cv.done(0.45 if state == "d" else 1.0)


def row(state):
    """Fila de acción del panel derecho (512x128)."""
    cv = Canvas(512, 128)
    box, cuts = (4, 4, 508, 124), (19, 0, 19, 0)
    if state in ("n", "d"):
        cv.plate(box, cuts, ("solid", (110, 180, 255, 46)), ("solid", (14, 34, 64, 190)), 1.2)
    elif state == "f":
        cv.plate(box, cuts, ("grad", "x", [(0, hexc("a6ddff", 235)), (1, hexc("3d8fe0", 200))]),
                 ("grad", "x", [(0, (30, 86, 170, 238)), (1, (14, 40, 84, 228))]), 2.0)
        marker(cv, 4, 36, 9, 92, radius=3)
        chevrons(cv, 452, 64, 1.0, hexc("ff9a3d"))
    elif state == "c":
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_HOT, 2.0)
        chevrons(cv, 452, 64, 1.0, hexc("fff1e0"))
    return cv.done(0.45 if state == "d" else 1.0)


def tab(state):
    """Pestaña de Ajustes (256x64). La elegida (c) lleva el subrayado naranja."""
    cv = Canvas(256, 64)
    box, cuts = (4, 4, 252, 60), (12, 0, 12, 0)
    if state in ("n", "d"):
        cv.plate(box, cuts, ("solid", (110, 180, 255, 64)), ("solid", (10, 26, 50, 205)), 1.2)
    elif state == "f":
        cv.plate(box, cuts, ("solid", (160, 210, 255, 170)),
                 ("grad", "y", [(0, (26, 70, 132, 225)), (1, (12, 36, 74, 225))]), 1.6)
    elif state == "c":
        cv.plate(box, cuts, ("grad", "x", [(0, hexc("a6ddff", 240)), (1, hexc("3d8fe0", 215))]),
                 ("grad", "y", [(0, (36, 110, 210, 238)), (1, (16, 56, 116, 238))]), 2.0)
        cv.fill_poly([(18, 53), (238, 53), (238, 57), (18, 57)], ("solid", ORANGE))
    return cv.done(0.45 if state == "d" else 1.0)


def setrow(state):
    """Fila de Ajustes (512x64): normal (n) y elegida (f, con la marca naranja)."""
    cv = Canvas(512, 64)
    box, cuts = (2, 2, 510, 62), (10, 0, 10, 0)
    if state == "n":
        cv.plate(box, cuts, ("solid", (110, 180, 255, 34)),
                 ("grad", "x", [(0, (10, 24, 46, 205)), (1, (10, 24, 46, 150))]), 1.0)
    else:
        cv.plate(box, cuts, ("grad", "x", [(0, hexc("a6ddff", 225)), (1, hexc("3d8fe0", 130))]),
                 ("grad", "x", [(0, (30, 86, 170, 228)), (1, (14, 40, 84, 196))]), 1.6)
        marker(cv, 2, 14, 7, 50, radius=3)
    return cv.done()


def cta(state, pad=12):
    """Botón principal naranja (512x128)."""
    cv = Canvas(512, 128)
    box = (pad, pad, 512 - pad, 128 - pad)
    c = round(0.18 * (128 - 2 * pad))
    cuts = (c, 0, c, 0)
    glow_n = ((255, 120, 30, 110), 9) if pad else None
    glow_f = ((255, 140, 40, 175), 11) if pad else None
    if state == "n":
        cv.plate(box, cuts, EDGE_ORANGE, FILL_ORANGE, 2.4 if pad else 3, glow=glow_n)
    elif state == "f":
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_HOT, 2.4 if pad else 3, glow=glow_f)
        if pad:
            chevrons(cv, 423, 64, 1.17, hexc("fff1e0"), glow=((255, 200, 140, 120), 3))
    elif state == "c":
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_PRESS, 2.4 if pad else 3, glow=glow_f)
    elif state == "d":
        cv.plate(box, cuts, ("solid", (150, 150, 150, 120)), ("solid", (40, 40, 40, 170)), 2.4 if pad else 3)
    return cv.done()


def chip(state):
    """Tarjeta del jugador, arriba a la derecha (512x128)."""
    cv = Canvas(512, 128)
    box, cuts = (4, 4, 508, 124), (19, 0, 19, 0)
    if state == "n":
        cv.plate(box, cuts, ("solid", (110, 180, 255, 82)), ("solid", (6, 14, 28, 225)), 1.4)
    elif state == "f":
        cv.plate(box, cuts, EDGE_HOT, ("solid", (14, 40, 84, 235)), 2.0)
    else:
        cv.plate(box, cuts, EDGE_ORANGE_HOT, ("solid", (70, 28, 6, 235)), 2.0)
    # «avatar»: cuadro naranja en el tramo izquierdo
    cv.plate((20, 20, 108, 108), (14, 0, 14, 0),
             ("grad", "x", [(0, hexc("ffad5c")), (1, hexc("c2410c"))]), None)
    head = [(64 + 13 * math.cos(t / 20 * 2 * math.pi), 50 + 13 * math.sin(t / 20 * 2 * math.pi)) for t in range(20)]
    cv.fill_poly(head, ("solid", (31, 10, 0, 225)))
    cv.fill_poly(cham(38, 70, 90, 96, 10, 10, 0, 0), ("solid", (31, 10, 0, 225)))  # hombros
    return cv.done()


def button(state, w=256, h=64, cut=10):
    cv = Canvas(w, h)
    box, cuts = (0, 0, w, h), (cut, 0, cut, 0)
    if state == "n":
        cv.plate(box, cuts, ("solid", (130, 200, 255, 140)), ("solid", (10, 28, 54, 235)), 1.3 * h / 64)
    elif state == "f":
        cv.plate(box, cuts, EDGE_HOT, FILL_HOT, 1.8 * h / 64)
        marker(cv, 3 * h / 64, 0.34 * h, 6 * h / 64, 0.66 * h, radius=2)
    elif state == "c":
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_HOT, 1.8 * h / 64)
    elif state == "d":
        cv.plate(box, cuts, ("solid", (130, 200, 255, 60)), ("solid", (10, 28, 54, 150)), 1.3 * h / 64)
    return cv.done()


def buttongray(state, w=256, h=64, cut=10):
    """Botón que el juego tiñe con un color (rojo en «Sí» al salir, verde en «Unirse»...).
    Va en grises con el estilo de los demás: borde claro y placa oscura con degradado,
    así al teñirlo queda un borde de color sobre fondo oscuro en vez de un bloque plano."""
    cv = Canvas(w, h)
    box, cuts = (0, 0, w, h), (cut, 0, cut, 0)
    k = h / 64
    g = lambda v, a: (v, v, v, a)
    edge = lambda left, right, a: ("grad", "x", [(0, g(left, a)), (1, g(right, a))])
    fill = lambda left, right, a: ("grad", "x", [(0, g(left, a)), (0.6, g((left + right) // 2, a)), (1, g(right, a))])
    if state == "n":
        cv.plate(box, cuts, edge(235, 150, 225), fill(72, 24, 232), 1.4 * k)
    elif state == "f":
        cv.plate(box, cuts, edge(255, 205, 255), fill(125, 42, 240), 1.9 * k)
        marker(cv, 3 * k, 0.34 * h, 6 * k, 0.66 * h, color=g(255, 255), glow=g(255, 160), radius=2)
    elif state == "c":
        cv.plate(box, cuts, edge(255, 235, 255), fill(180, 80, 245), 1.9 * k)
    elif state == "d":
        cv.plate(box, cuts, edge(165, 110, 110), fill(46, 18, 150), 1.3 * k)
    return cv.done()


def bigbutton(state):
    return cta(state, pad=0)


def inputbox(state):
    cv = Canvas(256, 64)
    box, cuts = (0, 0, 256, 64), (8, 0, 8, 0)
    if state == "n":
        cv.plate(box, cuts, ("solid", (110, 180, 255, 95)), ("solid", (2, 8, 18, 235)), 1.3)
    else:
        cv.plate(box, cuts, ("grad", "x", [(0, hexc("a6ddff")), (1, hexc("3d8fe0"))]), ("solid", (4, 14, 32, 242)), 1.8)
        marker(cv, 3, 22, 6, 42, radius=2)
    return cv.done()


def slider_track():
    cv = Canvas(256, 64)
    cv.plate((2, 27, 254, 37), (0, 0, 0, 0), ("solid", (110, 180, 255, 115)), ("solid", (2, 8, 18, 225)), 1.3)
    return cv.done()


def slider_knob(state):
    cv = Canvas(64, 64)
    box, cuts = (21, 8, 43, 56), (6, 0, 6, 0)
    if state == "n":
        cv.plate(box, cuts, ("grad", "y", [(0, hexc("a6ddff")), (1, hexc("3d8fe0"))]),
                 ("grad", "y", [(0, (70, 150, 235, 248)), (1, (22, 74, 156, 248))]), 2)
    elif state == "f":
        cv.plate(box, cuts, ("grad", "y", [(0, hexc("ffe0b0")), (1, hexc("ff7a1a"))]),
                 ("grad", "y", [(0, (255, 150, 60, 250)), (1, (200, 80, 15, 250))]), 2, glow=((255, 120, 30, 150), 3))
    elif state == "c":
        cv.plate(box, cuts, ("solid", hexc("fff1e0")), ("grad", "y", [(0, (255, 190, 120, 255)), (1, (240, 120, 30, 255))]), 2,
                 glow=((255, 150, 60, 190), 3))
    else:
        cv.plate(box, cuts, ("solid", (150, 150, 150, 150)), ("solid", (60, 60, 60, 200)), 2)
    cv.lines([[(26, 32), (38, 32)]], (255, 255, 255, 150), 2)
    return cv.done()


def scrollbar_track():
    cv = Canvas(64, 256)
    cv.plate((28, 2, 36, 254), (0, 0, 0, 0), ("solid", (110, 180, 255, 70)), ("solid", (2, 8, 18, 190)), 1.3)
    return cv.done()


def scrollbar_thumb(state):
    cv = Canvas(64, 256)
    box, cuts = (18, 4, 46, 252), (8, 0, 8, 0)
    spec = {
        "n": ((88, 184, 255, 175), (30, 90, 170, 205)),
        "f": ((255, 154, 61, 235), (200, 90, 20, 225)),
        "c": ((255, 194, 122, 255), (240, 120, 30, 238)),
    }[state]
    cv.plate(box, cuts, ("solid", spec[0]), ("solid", spec[1]), 1.6)
    return cv.done()


def checkbox(state, checked, diamond=False):
    cv = Canvas(48, 48)
    if diamond:
        outer = [(24, 5), (43, 24), (24, 43), (5, 24)]
        inner = [(24, 8), (40, 24), (24, 40), (8, 24)]
        mark = [(24, 15), (33, 24), (24, 33), (15, 24)]
    else:
        outer = cham(7, 7, 41, 41, 7, 0, 7, 0)
        inner = cham(8.6, 8.6, 39.4, 39.4, 6.1, 0, 6.1, 0)
        mark = cham(16, 16, 32, 32, 3, 0, 3, 0)
    edge, fill = {
        "n": ((130, 200, 255, 165), (4, 12, 26, 232)),
        "f": ((166, 221, 255, 255), (16, 50, 100, 238)),
        "c": ((255, 154, 61, 255), (90, 34, 6, 238)),
        "d": ((130, 200, 255, 165), (4, 12, 26, 232)),
    }[state]
    cv.fill_poly(outer, ("solid", edge))
    cv.fill_poly(inner, ("solid", fill))
    if checked:
        cv.glow_poly(mark, ORANGE_GLOW, 2.5)
        cv.fill_poly(mark, ("grad", "y", [(0, hexc("ffc27a")), (1, hexc("ff7a1a"))]))
    return cv.done(0.4 if state == "d" else 1.0)


def closebutton(state):
    """X de las ventanas con el marco clásico. El juego la pone en el cuadro de la
    esquina superior derecha, el mismo que ocupa la esquina cortada del marco
    («border»: en ese cuadro el corte va de (34, 8) a (88, 62)). La placa va a la
    izquierda del corte y centrada con el título, así no se sale del marco."""
    cv = Canvas(96, 96)
    box, cuts = (6, 28, 50, 72), (0, 10, 0, 10)
    if state == "n":
        cv.plate(box, cuts, ("solid", (130, 200, 255, 120)), ("solid", (10, 28, 54, 200)), 1.6)
        col = (214, 235, 255, 230)
    elif state == "f":
        cv.plate(box, cuts, EDGE_HOT, FILL_HOT, 2)
        col = hexc("ff9a3d")
    else:
        cv.plate(box, cuts, EDGE_ORANGE_HOT, FILL_ORANGE_HOT, 2)
        col = hexc("fff1e0")
    cv.lines([[(19, 41), (37, 59)], [(37, 41), (19, 59)]], col, 5)
    return cv.done()


def clearbutton(state):
    cv = Canvas(64, 64)
    col = {"n": (143, 187, 230, 210), "f": hexc("ff9a3d"), "c": hexc("ffc27a")}[state]
    cv.lines([[(23, 23), (41, 41)], [(41, 23), (23, 41)]], col, 5)
    return cv.done()


def colorbutton(state):
    cv = Canvas(64, 64)
    edge = {"n": (90, 90, 90, 255), "f": (255, 255, 255, 255), "c": (255, 255, 255, 255)}[state]
    fill = {"n": (225, 225, 225, 255), "f": (240, 240, 240, 255), "c": (255, 255, 255, 255)}[state]
    inset = 3 if state == "n" else 5
    cv.plate((6, 6, 58, 58), (8, 0, 8, 0), ("solid", edge), ("solid", fill), inset)
    return cv.done()


def nine_slice_frame(size, pad, cut, inset, band=None, glow=None):
    """Marco de 9 tramos con esquinas superior derecha e inferior izquierda cortadas."""
    cv = Canvas(size, size)
    box = (pad, pad, size - pad, size - pad)
    cuts = (0, cut, 0, cut)
    outer = ("grad", "y", [(0, (150, 210, 255, 210)), (0.4, (70, 140, 230, 95)), (1, (70, 140, 230, 145))])
    inner = ("grad", "y", [(0, (12, 30, 58, 242)), (0.25, (10, 26, 50, 240)), (1, (5, 13, 27, 236))])
    cv.plate(box, cuts, outer, inner, inset, glow=glow)
    if band:
        q = size / 4
        k = (2 - math.sqrt(2)) * inset
        band_pts = cham(pad + inset, pad + inset, size - pad - inset, q, 0, cut - k, 0, 0)
        cv.fill_poly(band_pts, ("grad", "y", [(0, (40, 90, 160, 95)), (1, (20, 50, 100, 35))]))
        cv.fill_poly(cham(pad + inset, q - 2.5, size - pad - inset, q - 0.5), ("solid", (110, 180, 255, 120)))
    return cv.done()


def tooltip():
    cv = Canvas(256, 256)
    cv.plate((0, 0, 256, 256), (14, 0, 14, 0), ("solid", (110, 180, 255, 160)), ("solid", (4, 10, 22, 242)), 2.5)
    return cv.done()


def hline():
    cv = Canvas(512, 8)
    cv.fill_poly(cham(0, 3, 512, 5), ("grad", "x", [(0, (120, 190, 255, 160)), (0.7, (120, 190, 255, 32)), (1, (120, 190, 255, 0))]))
    return cv.done()


def glowbar():
    cv = Canvas(256, 32)
    marker(cv, 16, 14, 240, 18, radius=5)
    return cv.done()


def cursor():
    cv = Canvas(128, 128)
    tip = (32, 16)
    shape = [(0, 0), (0, 62), (15, 49), (26, 74), (36, 70), (25, 45), (44, 45)]
    pts = [(tip[0] + x, tip[1] + y) for x, y in shape]
    cv.glow_poly(pts, (88, 184, 255, 170), 5)
    cv.lines([pts + [pts[0]]], (2, 6, 14, 235), 5)
    cv.fill_poly(pts, ("grad", "y", [(0, (255, 255, 255, 255)), (1, (180, 225, 255, 255))]))
    return cv.done()


def checkmark():
    cv = Canvas(128, 128)
    cv.lines([[(28, 66), (54, 92), (100, 38)]], hexc("ff9a3d"), 14, glow=((255, 120, 30, 170), 5))
    return cv.done()


# ---------------------------------------------------------------- fondo y logo

def background(photo):
    W, H = 2560, 1440
    src = photo.convert("RGB")
    top = (src.size[1] - H) // 2
    bg = src.crop((0, top, W, top + H)).convert("RGBA")
    # degradado horizontal oscuro (más opaco a la izquierda, donde va el menú)
    bg = comp(bg, gradient(W, H, [(0, (2, 6, 14, 242)), (0.36, (2, 6, 14, 204)), (0.62, (2, 6, 14, 89)),
                                  (1, (2, 6, 14, 153))], "x"))
    # viñeta elíptica, calculada en baja resolución y ampliada
    w, h = 320, 180
    vig = Image.new("L", (w, h))
    px = vig.load()
    cx, cy, rx, ry = 0.62 * w, 0.46 * h, 0.8 * w, 0.7 * h
    for y in range(h):
        for x in range(w):
            d = math.hypot((x - cx) / rx, (y - cy) / ry)
            t = 0.0 if d <= 0.4 else min(1.0, (d - 0.4) / 0.6)
            px[x, y] = int(209 * t)
    vig = vig.resize((W, H), Image.Resampling.BILINEAR)
    dark = Image.new("RGBA", (W, H), (1, 3, 8, 0))
    dark.putalpha(vig)
    bg = comp(bg, dark)
    # cuadrícula y líneas de barrido
    over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    step = 48 * W / 1600
    x = 0.0
    while x < W:
        d.line([(round(x), 0), (round(x), H)], fill=(90, 170, 255, 12), width=2)
        x += step
    y = 0.0
    while y < H:
        d.line([(0, round(y)), (W, round(y))], fill=(90, 170, 255, 12), width=2)
        y += step
    for yy in range(0, H, 5):
        d.line([(0, yy), (W, yy)], fill=(150, 210, 255, 8), width=1)
    bg = comp(bg, over)
    return bg.convert("RGB")


def logo(l2rgb, l2alpha):
    rgb = l2rgb.convert("RGB")
    a = l2alpha.convert("L")
    rgb.putalpha(a)
    # solo la marca: deja fuera la línea de la versión, que va debajo
    solid = a.point(lambda v: 255 if v > 40 else 0)
    rows = [solid.crop((0, y, a.size[0], y + 1)).histogram()[255] for y in range(a.size[1] // 4)]
    ys = [y for y, n in enumerate(rows) if n]
    top, bottom = ys[0], ys[-1]
    # la versión va justo debajo de la marca: se corta en el valle de densidad que las separa
    lo = top + int(0.75 * (bottom - top))
    crop_bottom = min(range(lo, top + int(0.88 * (bottom - top))), key=lambda y: rows[y])
    box = a.point(lambda v: 255 if v > 24 else 0).crop((0, 0, a.size[0], crop_bottom)).getbbox()
    out = rgb.crop((box[0], box[1], box[2], crop_bottom))
    scale = 1024 / out.size[0]
    return out.resize((1024, max(1, round(out.size[1] * scale))), Image.Resampling.LANCZOS)


def skinpreview(bg, lg, navn, navf, panel):
    W, H = 256, 192
    pv = bg.resize((341, 192), Image.Resampling.LANCZOS).crop((40, 0, 296, 192)).convert("RGBA")
    l = lg.resize((100, round(lg.size[1] * 100 / lg.size[0])), Image.Resampling.LANCZOS)
    pv.alpha_composite(l, (10, 10))
    for i in range(4):
        img = (navf if i == 1 else navn).resize((112, 28), Image.Resampling.LANCZOS)
        pv.alpha_composite(img, (6, 52 + i * 26))
    p = panel.resize((118, 118), Image.Resampling.LANCZOS)
    pv.alpha_composite(p, (130, 50))
    return pv.convert("RGB")


# ---------------------------------------------------------------- principal

GENERATED_PREFIXES = ("background", "border", "bigbutton", "button", "checkbox", "checkmark", "clearbutton",
                      "closebutton", "colorbutton", "inputbox", "radiobutton", "scrollbar", "slider", "tooltip",
                      "skinpreview", "skinvalues")


def save_tga(img, path):
    img.save(path, compression="tga_rle")


def read_entry(z, name, depth=0):
    """Lee una entrada del pk3 siguiendo los enlaces simbólicos: el pk3 del juego
    guarda algunas imágenes como enlaces (p. ej. luma/colorpicker.jpg -> ../../hslimage.jpg)."""
    info = z.getinfo(name)
    data = z.read(name)
    if (info.external_attr >> 16) & 0o170000 == 0o120000:
        if depth >= 8:
            sys.exit("demasiados enlaces encadenados en " + name)
        target = posixpath.normpath(posixpath.join(posixpath.dirname(name), data.decode("utf-8")))
        return read_entry(z, target, depth + 1)
    return data


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    pk3, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    z = zipfile.ZipFile(pk3)
    rd = lambda name: Image.open(io.BytesIO(read_entry(z, LUMA + name)))

    def put(name, img):
        save_tga(img, os.path.join(out, name + ".tga"))

    for s in "nfcd":
        put("nav_" + s, nav(s))
        put("row_" + s, row(s))
        put("cta_" + s, cta(s))
        put("button_" + s, button(s))
        put("buttongray_" + s, buttongray(s))
        put("bigbutton_" + s, bigbutton(s))
        put("bigbuttongray_" + s, buttongray(s, 512, 128, 23))
        put("tab_" + s, tab(s))
    for s in "nfc":
        put("chip_" + s, chip(s))
        put("closebutton_" + s, closebutton(s))
        put("clearbutton_" + s, clearbutton(s))
        put("colorbutton_" + s, colorbutton(s))
        put("scrollbar_" + s, scrollbar_thumb(s))
        put("slider_" + s, slider_knob(s))
    for s in "nf":
        put("setrow_" + s, setrow(s))
    put("slider_d", slider_knob("d"))
    put("slider_s", slider_track())
    put("scrollbar_s", scrollbar_track())
    for s in "nf":
        put("inputbox_" + s, inputbox(s))
    for s in "nfcd":
        for c in (0, 1):
            put("checkbox_%s%d" % (s, c), checkbox(s, c))
            put("radiobutton_%s%d" % (s, c), checkbox(s, c, diamond=True))
    put("border", nine_slice_frame(384, 8, 54, 7, band=True, glow=((50, 150, 255, 90), 5)))
    panel = nine_slice_frame(512, 20, 96, 6, glow=((50, 150, 255, 110), 12))
    put("panel", panel)
    put("tooltip", tooltip())
    put("hline", hline())
    put("glowbar", glowbar())
    put("cursor", cursor())
    put("checkmark", checkmark())
    put("background_ingame", Image.new("RGBA", (1, 1), (2, 6, 14, 185)))

    bg = background(rd("background.jpg"))
    bg.save(os.path.join(out, "background.jpg"), quality=90)
    lg = logo(rd("background_l2.jpg"), rd("background_l2_alpha.jpg"))
    put("logo", lg)
    put("skinpreview", skinpreview(bg, lg, nav("n"), nav("f"), panel))

    # lo que no rediseñamos se copia tal cual de luma (iconos, cursores secundarios...)
    copied = 0
    for name in z.namelist():
        if not name.startswith(LUMA) or name.endswith("/"):
            continue
        base = name[len(LUMA):]
        if base.startswith(GENERATED_PREFIXES) or base.endswith(".txt"):
            continue
        if base.startswith("cursor") and base.split(".")[0] in ("cursor", "cursor_alpha"):
            continue
        with open(os.path.join(out, base), "wb") as f:
            f.write(read_entry(z, name))
        copied += 1
    print("skin orbit: %d imágenes generadas, %d copiadas de luma -> %s"
          % (len([n for n in os.listdir(out) if n.endswith(".tga")]) + 1, copied, out))


if __name__ == "__main__":
    main()
