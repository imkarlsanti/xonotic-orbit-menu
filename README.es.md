# Orbit: un menú principal nuevo para Xonotic

**Mod no oficial.** Orbit no está hecho ni respaldado por el equipo de Xonotic.

[Read in English](README.md)

![Pantalla de inicio de Orbit](docs/img/home-es.jpg)

Orbit cambia el menú principal con zoom de [Xonotic](https://xonotic.org) por una pantalla de inicio: las secciones van a la izquierda y un panel a la derecha muestra lo que puedes hacer en cada una. Mantiene el estilo del juego (el planeta, el logo del fénix, la fuente Xolonium, el brillo azul con detalles naranjas). Se instala como un solo archivo `.pk3` y no modifica ningún archivo del juego.

Versión 0.1, la primera.

## Novedades

- **Pantalla de inicio** con seis secciones: Un jugador, Multijugador, Multimedia, Ajustes, Créditos y Salir. Cada una trae una descripción corta y sus acciones principales, como Acción inmediata, Buscar servidor, Demos o Gráficos.
- **Sin zoom.** Las secciones se abren con un fundido corto.
- **Créditos y Salir son opciones normales.** Las skins originales los dejan en parte por debajo del borde de la pantalla.
- **Pensado para el teclado.** Las flechas, Enter y Esc funcionan en toda la pantalla de inicio, y la barra de abajo indica qué teclas usar. Con el ratón, al pasar sobre una sección se muestra su panel.
- **En partida**, la sección Salir también ofrece *Abandonar la partida actual*.
- **Skin Orbit**, que se activa sola la primera vez que abres el juego con el mod. Puedes cambiar de skin en *Ajustes → Usuario → Skin del menú*.
- **Dos arreglos del menú original:**
  - La música del menú ya no suena encima de la de la partida después de `menu_restart` ([#2910](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/2910)).
  - La lista de servidores mantiene el servidor seleccionado al cambiar los filtros ([#3041](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3041)).
- Los textos nuevos están en español e inglés.

| En partida | Ajustes |
|---|---|
| ![La sección Salir durante una partida](docs/img/ingame-es.jpg) | ![Los ajustes sobre la pantalla de inicio](docs/img/settings-es.jpg) |

## Instalación

Descarga `zzz-orbit-menu-0.1.1.pk3` de [Releases](../../releases) y elige una de estas dos formas.

### A. Rápida: la carpeta data

Copia el archivo en la carpeta `data` de tu carpeta de usuario de Xonotic:

| Sistema | Carpeta |
|---|---|
| Linux | `~/.xonotic/data/` |
| Windows | `C:\Users\<tu usuario>\Saved Games\xonotic\data\` |
| macOS | `~/Library/Application Support/xonotic/data/` |

Abre el juego. Para desinstalarlo, borra el archivo: vuelven el menú y la skin originales.

### B. Aparte: una carpeta mods

Así el mod y sus ajustes quedan separados de tu juego normal.

1. Crea una carpeta `mods` junto a `data` (por ejemplo `~/.xonotic/mods/`) y pon ahí el archivo.
2. Abre el juego con `-game mods`:
   - Linux: `./xonotic-linux-sdl.sh -game mods`
   - Windows: añade `-game mods` al final del destino del acceso directo.
   - macOS: `Xonotic.app/Contents/MacOS/xonotic-macos-sdl -game mods`

Abierto así, el juego guarda todo (ajustes, capturas, demos) en `mods/`. La primera vez parte de una copia de tus ajustes normales. Si abres el juego como siempre, no carga nada de `mods/`. Para quitarlo todo, borra la carpeta `mods`.

### Actualizar

Borra el `zzz-orbit-menu-*.pk3` anterior antes de copiar el nuevo. El juego carga los `.pk3` en orden alfabético y gana el último, y `zzz-orbit-menu-0.1.pk3` va después de `zzz-orbit-menu-0.1.1.pk3`, así que la versión vieja seguiría mandando.

## Compatibilidad

- Orbit está compilado a partir del código de la autobuild de Xonotic 0.8.6 del 13-12-2026 y se probó en Linux con esa versión.
- El menú es código compilado (`menu.dat`), así que puede no funcionar con otras versiones, incluida la 0.8.6 oficial. Mientras esté instalado, no verás los arreglos del menú que traigan versiones más nuevas del juego.
- Puedes jugar en línea en cualquier servidor, porque el menú solo corre en tu computadora.
- Solo puede haber un mod que reemplace el menú a la vez.

## Lo que falta

- Las pantallas que se abren desde el inicio (lista de servidores, ajustes, perfil, crear partida…) siguen siendo las originales, con la skin nueva. Está previsto reorganizar los ajustes con una descripción para cada opción.
- La pantalla de inicio todavía no muestra servidores en vivo ni tiene partida rápida.
- En idiomas que no sean español o inglés, los textos nuevos salen en inglés.

## Compilarlo

Necesitas:

- Xonotic instalado. La compilación toma el arte de su `.pk3` de datos y el código del compilador gmqcc de su carpeta `source/gmqcc`.
- Un compilador de C y C++ (gcc, clang o zig).
- Python 3 con Pillow.

```bash
XONOTIC_DIR=/ruta/a/Xonotic scripts/build-gmqcc.sh   # una vez: compila build/gmqcc
XONOTIC_DIR=/ruta/a/Xonotic scripts/build-mod.sh     # genera build/zzz-orbit-menu-0.1.1.pk3
```

`scripts/run-game.sh` abre el juego con un perfil de prueba en `testuser/`, sin tocar tus ajustes. Los scripts de `scripts/tests/` manejan el menú desde la consola; necesitan un menú compilado con los comandos de prueba de `scripts/tests/orbittest.patch`, que genera `scripts/tests/build-test-menu.sh`.

Dónde está cada cosa:

- `qcsrc/`: el código QuakeC de Xonotic con los cambios del menú. El primer commit es una copia sin cambios del código de la autobuild del 13-12-2026, así que `git diff` contra él muestra todos los cambios. El código nuevo está en `qcsrc/menu/xonotic/orbit.qc`.
- `tools/make_skin.py`: dibuja las imágenes de la skin Orbit.
- `skin/orbit/skinvalues.txt`: colores y tamaños de la skin.
- `po/`: traducciones de los textos nuevos.
- `scripts/`: scripts para compilar y probar.

## Créditos y licencia

- El código del menú es del equipo de Xonotic, tomado del código de Xonotic, con los cambios descritos arriba.
- Las imágenes de la skin las dibuja `tools/make_skin.py`, en parte a partir de la skin Luma de sev. El fondo, el logo y los íconos vienen de los datos de Xonotic.
- Orbit es software libre bajo la Licencia Pública General de GNU, versión 3 o posterior, igual que el código del juego de Xonotic. Consulta [LICENSE](LICENSE).
