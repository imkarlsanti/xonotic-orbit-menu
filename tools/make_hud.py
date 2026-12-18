#!/usr/bin/env python3
"""Genera la skin «orbit» del HUD de Xonotic (gfx/hud/orbit/).

Uso:
    python3 tools/make_hud.py <xonotic-data.pk3> <carpeta de salida>

Copia del pk3 del juego los iconos de la skin «luma» del HUD (armas, objetos,
banderas...) y dibuja aquí los fondos de los paneles y las barras de progreso.

Las imágenes nuevas van en escala de grises: el HUD las tiñe con
hud_panel_bg_color (o con el color del equipo), así que el relleno oscuro queda
azul marino y el borde claro queda azul, igual que en el menú.
"""
import io
import os
import posixpath
import sys
import zipfile

from PIL import Image, ImageDraw

SS = 4  # supermuestreo para bordes suaves
LUMA = "gfx/hud/luma/"

# nombres que dibujamos aquí; de luma no se copia ninguna variante de ellos
OWN = ["border_default", "border_plain", "progressbar", "progressbar_vertical"]
SIDES = ["north", "south", "east", "west"]


def own_names():
    names = set()
    for base in ("border_default", "border_plain"):
        names.add(base)
        for s in SIDES:
            names.add("%s_%s" % (base, s))
    names.update(("progressbar", "progressbar_vertical"))
    return names


def gray(v, a):
    g = int(round(255 * v))
    return (g, g, g, int(round(255 * a)))


def panel(open_side=None, plain=False, size=128):
    """Fondo de panel: esquinas recortadas arriba a la derecha y abajo a la
    izquierda, borde fino claro y relleno oscuro con un brillo arriba.

    La imagen se dibuja en nueve trozos: cada esquina es 1/4 del lado, así que el
    recorte y el borde caben dentro de esas esquinas.
    """
    W = H = size * SS
    cut = 18 * SS
    line = 4 * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # lados abiertos (el panel está pegado a ese borde de la pantalla): sin recorte ni línea
    tr = cut if open_side not in ("north", "east") else 0
    bl = cut if open_side not in ("south", "west") else 0
    poly = [(0, 0), (W - tr, 0), (W, tr), (W, H), (bl, H), (0, H - bl)]

    # relleno con un brillo suave en la parte de arriba
    fill = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fill)
    for y in range(H):
        t = y / (H - 1)
        v = 0.12 + (0.0 if plain else 0.07 * max(0.0, 1 - t / 0.45))
        fd.line([(0, y), (W, y)], fill=gray(v, 0.5))
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    img.paste(fill, (0, 0), mask)

    # borde: todos los tramos menos los del lado abierto
    edges = list(zip(poly, poly[1:] + poly[:1]))

    def on_open(p, q):
        if open_side == "north":
            return p[1] == 0 and q[1] == 0
        if open_side == "south":
            return p[1] == H and q[1] == H
        if open_side == "east":
            return p[0] == W and q[0] == W
        if open_side == "west":
            return p[0] == 0 and q[0] == 0
        return False

    half = line // 2
    for p, q in edges:
        if on_open(p, q):
            continue
        # la línea va por dentro del contorno
        px, py = p
        qx, qy = q
        px = min(max(px, half), W - half)
        qx = min(max(qx, half), W - half)
        py = min(max(py, half), H - half)
        qy = min(max(qy, half), H - half)
        d.line([(px, py), (qx, qy)], fill=gray(0.95, 0.95), width=line)

    # marca más clara en la esquina de arriba a la izquierda
    if not plain and open_side != "north":
        d.rectangle([0, 0, 30 * SS, line + 2 * SS], fill=gray(1.0, 1.0))

    return img.resize((size, size), Image.LANCZOS)


def progressbar(w=256, h=64):
    """Barra de progreso: el HUD la dibuja detrás del icono y del número, a todo
    el alto. Aquí solo es una línea fina abajo (blanca: el HUD la tiñe) con el
    final cortado en diagonal, y un brillo muy suave que sube desde ella; así el
    número queda limpio y la barra no tapa nada. El cuarto de la derecha es la punta."""
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    line_top = int(H * 0.86)
    for y in range(H):
        t = y / (H - 1)
        if y >= line_top:
            d.line([(0, y), (W, y)], fill=gray(1.0, 1.0))
        else:
            # brillo: nada arriba, un poco junto a la línea
            a = 0.16 * (t / 0.86) ** 2
            d.line([(0, y), (W, y)], fill=gray(1.0, a))
    slant = 10 * SS
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon([(0, 0), (W, 0), (W, line_top), (W - slant, H), (0, H)], fill=255)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out.resize((w, h), Image.LANCZOS)


def save_tga(img, path):
    img.save(path, format="TGA")


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    pk3, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    own = own_names()

    # iconos de luma
    copied = fixed = 0
    with zipfile.ZipFile(pk3) as z:
        names = set(z.namelist())

        def resolve(path, depth=0):
            """Bytes de una imagen del pk3. En el pk3 del juego, muchas imágenes de
            luma son enlaces simbólicos guardados como texto (por ejemplo
            flag_red_taken.jpg contiene «notify_red_taken.jpg») y el juego no puede
            cargarlas: aquí se sigue el enlace hasta la imagen de verdad."""
            data = z.read(path)
            if len(data) < 128 and depth < 8 and not data.startswith(b"\xff\xd8"):
                try:
                    target = data.decode("ascii").strip()
                except UnicodeDecodeError:
                    return data, False
                if target.endswith((".jpg", ".tga", ".png")) and "\n" not in target:
                    full = posixpath.normpath(posixpath.join(posixpath.dirname(path), target))
                    if full.startswith("gfx/hud/") and full in names:
                        return resolve(full, depth + 1)[0], True
            return data, False

        for n in sorted(names):
            if not n.startswith(LUMA) or n.endswith("/"):
                continue
            rel = n[len(LUMA):]
            if "/" in rel or ".." in rel:
                continue
            base = os.path.splitext(rel)[0]
            if base.endswith("_alpha"):
                base = base[:-len("_alpha")]
            if base in own:
                continue
            data, was_link = resolve(n)
            fixed += was_link
            with open(os.path.join(out, rel), "wb") as f:
                f.write(data)
            copied += 1

    made = 0
    for plain, base in ((False, "border_default"), (True, "border_plain")):
        save_tga(panel(None, plain), os.path.join(out, base + ".tga"))
        made += 1
        for s in SIDES:
            save_tga(panel(s, plain), os.path.join(out, "%s_%s.tga" % (base, s)))
            made += 1
    bar = progressbar()
    save_tga(bar, os.path.join(out, "progressbar.tga"))
    # vertical: la punta arriba
    save_tga(bar.rotate(90, expand=True), os.path.join(out, "progressbar_vertical.tga"))
    made += 2
    print("hud orbit: %d imágenes generadas, %d copiadas de luma (%d enlaces rotos resueltos) -> %s" % (made, copied, fixed, out))


if __name__ == "__main__":
    main()
