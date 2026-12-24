# Orbit: un menú principal y un HUD nuevos para Xonotic

**Mod no oficial.** Orbit no está hecho ni respaldado por el equipo de Xonotic.

Hecho con ayuda de Claude, una IA de Anthropic, que escribió la mayor parte del código nuevo, incluidos los scripts que dibujan las imágenes de la skin y del HUD.

[Read in English](README.md)

![Pantalla de inicio de Orbit](docs/img/home-es.jpg)

Orbit cambia el menú principal con zoom de [Xonotic](https://xonotic.org) por una pantalla de inicio: las secciones van a la izquierda y un panel a la derecha muestra lo que puedes hacer en cada una. Las secciones y ventanas del menú y el HUD de la partida comparten un mismo estilo, que mantiene el del juego (el planeta, el logo del fénix, la fuente Xolonium, el brillo azul con detalles naranjas). Se instala como un solo archivo `.pk3` y no modifica ningún archivo del juego.

Versión 0.3.

## Qué cambia

- **Pantalla de inicio** con seis secciones: Un jugador, Multijugador, Multimedia, Ajustes, Créditos y Salir. Cada una trae una descripción corta y sus acciones principales, como Acción inmediata, Jugar ahora, Demos o Gráficos.
- **Jugar ahora.** En Multijugador, un botón te mete al servidor con más gente cerca de ti. Si nadie está jugando en línea, empieza una partida contra bots. Debajo, el panel *En línea ahora* muestra cuánta gente está jugando y los tres servidores con más gente, listos para entrar, y la opción Multijugador muestra cuántos jugadores hay. Los bots no cuentan como jugadores, y cada servidor cuenta una sola vez aunque aparezca dos veces en la lista (IPv4 e IPv6).
- **Sin zoom.** Las secciones se abren a pantalla completa con un fundido corto, todas con el mismo marco, pestañas y barra inferior.
- **Ajustes reorganizados.** En Gráficos, Juego, Audio y Misc, cada ajuste tiene su fila, agrupada por tema. Un panel de detalles explica el ajuste elegido y muestra su valor actual y el de fábrica, si se aplica al instante o al pulsar Aplicar y, en gráficos, qué valor pone cada preajuste de calidad.
- **Ventanas pequeñas** (información del servidor, mutadores, información del mapa, asignar tecla, confirmaciones, el menú de partida, elegir equipo, bienvenida) con un panel compacto y un botón *ESC Cerrar*.
- **HUD Orbit**, un HUD compacto para la partida: salud, armadura, armas y munición van juntas abajo al centro, y el radar, el tiempo, los puntos y la lista de muertes quedan pequeños en las esquinas de arriba.
- **Pensado para el teclado.** Las flechas, Enter y Esc funcionan en todas partes, y la barra de abajo indica qué teclas usar. Con el ratón, al pasar sobre una sección se muestra su panel.
- **En partida**, la sección Salir también ofrece *Abandonar la partida actual*, y Salir (F10 o el menú de partida) se abre sobre la partida.
- **Créditos y Salir son opciones normales.** Las skins originales los dejan en parte por debajo del borde de la pantalla.
- **Arreglos del juego original:**
  - La música del menú ya no suena encima de la de la partida después de `menu_restart` ([#2910](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/2910)).
  - La lista de servidores mantiene el servidor seleccionado al cambiar los filtros ([#3041](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3041)).
  - En la lista de servidores, el primero ya no brilla como uno con jugadores antes de que elijas alguno ([#3045](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3045)).
  - 74 imágenes del HUD Luma original no cargan, porque el archivo de datos del juego las guarda como enlaces (por ejemplo, los íconos de bandera en Captura la bandera). El HUD Orbit trae las imágenes de verdad.
- Los textos nuevos están en español e inglés.

| Ajustes | Crear partida |
|---|---|
| ![Los ajustes con el panel de detalles](docs/img/settings-es.jpg) | ![La ventana de mutadores sobre Crear partida](docs/img/create-es.jpg) |
| **HUD** | **Salir en partida** |
| ![El HUD Orbit en una partida](docs/img/hud-es.jpg) | ![La ventana Salir sobre una partida](docs/img/ingame-es.jpg) |

### Novedades de la 0.3

*Jugar ahora* y el panel *En línea ahora* en Multijugador, y el arreglo de [#3045](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3045).

Mientras la pantalla de inicio está abierta (fuera de partida), Orbit pide la lista de servidores a los servidores maestros cada 90 segundos, igual que el buscador de servidores. Para quitar el panel y *Jugar ahora*, escribe `menu_orbit_online 0` en la consola; Multijugador vuelve a mostrar *Buscar servidor*.

Ahora también funciona en pantallas que no son 16:9: en 4:3, 5:4 y 16:10 la pantalla de inicio y las ventanas a pantalla completa llenan la altura y se estrechan, en vez de encogerse entre franjas vacías, y en 21:9 quedan centradas. Lo mismo con `vid_pixelheight`.

Arreglos menores:
- Los títulos respetan el ajuste entre letras de la fuente: ya no queda un hueco entre letras como la L y la T de MULTIJUGADOR.
- La X para cerrar las ventanas que aún usan el marco clásico queda dentro del marco, no encima de su esquina cortada.
- El brillo de los botones naranjas se desvanece en vez de terminar en una caja tenue.

### Novedades de la 0.2

Todas las secciones y ventanas con el estilo Orbit, los ajustes reorganizados, el HUD Orbit y Salir abriéndose sobre la partida en vez de sobre la pantalla de inicio.

## Instalación

Descarga `zzz-orbit-menu-0.3.pk3` de [Releases](../../releases) y elige una de estas dos formas.

### A. Rápida: la carpeta data

Copia el archivo en la carpeta `data` de tu carpeta de usuario de Xonotic:

| Sistema | Carpeta |
|---|---|
| Linux | `~/.xonotic/data/` |
| Windows | `C:\Users\<tu usuario>\Saved Games\xonotic\data\` |
| macOS | `~/Library/Application Support/xonotic/data/` |

Abre el juego. La primera vez se activan solos la skin del menú y el HUD Orbit.

Para desinstalarlo, borra el archivo: vuelven el menú y la skin originales. El HUD conserva la disposición de Orbit con las imágenes por defecto del juego; para cambiarlo, elige otro HUD en *Ajustes → Juego → HUD*.

### B. Aparte: una carpeta mods

Así el mod y sus ajustes quedan separados de tu juego normal.

1. Crea una carpeta `mods` junto a `data` y pon ahí el archivo. En Linux:

   ```bash
   mkdir -p ~/.xonotic/mods
   cp zzz-orbit-menu-0.3.pk3 ~/.xonotic/mods/
   ```

   En Windows es `C:\Users\<tu usuario>\Saved Games\xonotic\mods\`, y en macOS `~/Library/Application Support/xonotic/mods/`.
2. Abre el juego con `-game mods`:
   - Linux: `./xonotic-linux-sdl.sh -game mods`
   - Windows: añade `-game mods` al final del destino del acceso directo.
   - macOS: `Xonotic.app/Contents/MacOS/xonotic-macos-sdl -game mods`

Si el juego se detiene con `Gamedir "mods" empty or not found!`, la carpeta `mods` no existe en ese lugar o no tiene ningún `.pk3`.

Abierto así, el juego guarda todo (ajustes, capturas, demos) en `mods/`. La primera vez parte de una copia de tus ajustes normales. Si abres el juego como siempre, no carga nada de `mods/`. Para quitarlo todo, borra la carpeta `mods`.

### Actualizar

Borra el `zzz-orbit-menu-*.pk3` anterior antes de copiar el nuevo. El juego carga los `.pk3` en orden alfabético y gana el último, y `zzz-orbit-menu-0.1.pk3` va después de `zzz-orbit-menu-0.1.1.pk3`, así que una versión vieja puede seguir mandando.

## Compatibilidad

- Orbit está compilado a partir del código de la autobuild de Xonotic 0.8.6 del 13-12-2026 y se probó en Linux con esa versión.
- El menú es código compilado (`menu.dat`), así que puede no funcionar con otras versiones, incluida la 0.8.6 oficial. Mientras esté instalado, no verás los arreglos del menú que traigan versiones más nuevas del juego.
- Puedes jugar en línea en cualquier servidor: el menú solo corre en tu computadora, y las imágenes y la disposición del HUD también son tuyas.
- Solo puede haber un mod que reemplace el menú a la vez.

## Lo que falta

- El editor del HUD y el visor de capturas conservan su diseño original, con la skin nueva.
- En idiomas que no sean español o inglés, los textos nuevos salen en inglés.

## Compilarlo

Necesitas:

- Xonotic instalado. La compilación toma el arte de su `.pk3` de datos y el código del compilador gmqcc de su carpeta `source/gmqcc`.
- Un compilador de C y C++ (gcc, clang o zig).
- Python 3 con Pillow.

```bash
XONOTIC_DIR=/ruta/a/Xonotic scripts/build-gmqcc.sh   # una vez: compila build/gmqcc
XONOTIC_DIR=/ruta/a/Xonotic scripts/build-mod.sh     # genera build/zzz-orbit-menu-0.3.pk3
```

`scripts/run-game.sh` abre el juego con un perfil de prueba en `testuser/`, sin tocar tus ajustes. Los scripts de `scripts/tests/` manejan el menú desde la consola; necesitan un menú compilado con los comandos de prueba de `scripts/tests/orbittest.patch`, que genera `scripts/tests/build-test-menu.sh`.

Dónde está cada cosa:

- `qcsrc/`: el código QuakeC de Xonotic con los cambios del menú. El primer commit es una copia sin cambios del código de la autobuild del 13-12-2026, así que `git diff` contra él muestra todos los cambios. El código nuevo está en `qcsrc/menu/xonotic/orbit.qc` (pantalla de inicio), `orbit_frame.qc` (el marco común de secciones y ventanas) y `orbit_settings.qc` (filas y panel de detalles de los ajustes).
- `tools/make_skin.py`: dibuja las imágenes de la skin del menú.
- `tools/make_hud.py`: dibuja las imágenes del HUD Orbit y copia el resto del HUD Luma, arreglando sus imágenes rotas.
- `skin/orbit/skinvalues.txt`: colores y tamaños de la skin del menú.
- `skin/hud/hud_orbit.cfg`: disposición del HUD.
- `po/`: traducciones de los textos nuevos.
- `scripts/`: scripts para compilar y probar.

## Créditos y licencia

- El código del menú es del equipo de Xonotic, tomado del código de Xonotic, con los cambios descritos arriba.
- Las imágenes de la skin y del HUD las dibujan `tools/make_skin.py` y `tools/make_hud.py`, en parte a partir de la skin y el HUD Luma de sev. La disposición del HUD parte de la de Luma. El fondo, el logo y los íconos vienen de los datos de Xonotic.
- Orbit es software libre bajo la Licencia Pública General de GNU, versión 3 o posterior, igual que el código del juego de Xonotic. Consulta [LICENSE](LICENSE).
