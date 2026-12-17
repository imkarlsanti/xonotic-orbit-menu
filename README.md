# Orbit: a new main menu for Xonotic

**Unofficial mod.** Orbit is not made or endorsed by Team Xonotic.

[Leer en español](README.es.md)

![Orbit home screen](docs/img/home-en.jpg)

Orbit replaces the zooming main menu of [Xonotic](https://xonotic.org) with a home screen: the sections are listed on the left, and a panel on the right shows what you can do in each one. It keeps the game's look (the planet, the phoenix logo, the Xolonium font, blue glow with orange accents). It installs as a single `.pk3` file and doesn't change any of the game's files.

Version 0.1, the first release.

## What's new

- **Home screen** with six sections: Singleplayer, Multiplayer, Media, Settings, Credits and Quit. Each one has a short description and its main actions, such as Instant action, Find a server, Demos or Graphics settings.
- **No zoom.** Sections open with a short fade.
- **Credits and Quit are normal entries.** The stock skins place them partly below the bottom edge of the screen.
- **Keyboard first.** Arrow keys, Enter and Esc work everywhere on the home screen, and the bottom bar shows which keys to use. With the mouse, pointing at a section shows its panel.
- **In a match**, the Quit section also offers *Leave the current match*.
- **Orbit skin**, selected automatically the first time the game starts with the mod. You can switch skins in *Settings → User → Menu Skin*.
- **Two fixes for the stock menu:**
  - The menu music no longer plays over the match music after `menu_restart` ([#2910](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/2910)).
  - The server list keeps the selected server when you change the filters ([#3041](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3041)).
- The new texts are in English and Spanish.

| In a match | Settings |
|---|---|
| ![The Quit section during a match](docs/img/ingame-en.jpg) | ![The settings dialog over the home screen](docs/img/settings-en.jpg) |

## Install

Download `zzz-orbit-menu-0.1.1.pk3` from [Releases](../../releases), then pick one of these two ways.

### A. Quick: the data folder

Copy the file into the `data` folder of your Xonotic user folder:

| System | Folder |
|---|---|
| Linux | `~/.xonotic/data/` |
| Windows | `C:\Users\<your user>\Saved Games\xonotic\data\` |
| macOS | `~/Library/Application Support/xonotic/data/` |

Start the game. To uninstall, delete the file: the stock menu and skin come back.

### B. Separate: a mods folder

This keeps the mod and its settings apart from your normal game.

1. Create a `mods` folder next to `data` (for example `~/.xonotic/mods/`) and put the file there.
2. Start the game with `-game mods`:
   - Linux: `./xonotic-linux-sdl.sh -game mods`
   - Windows: add `-game mods` at the end of the shortcut's target.
   - macOS: `Xonotic.app/Contents/MacOS/xonotic-macos-sdl -game mods`

Started this way, the game saves everything (settings, screenshots, demos) in `mods/`. The first time, it starts from a copy of your normal settings. When you start the game normally, nothing from `mods/` is loaded. To remove everything, delete the `mods` folder.

### Updating

Delete the old `zzz-orbit-menu-*.pk3` before copying the new one. The game loads the `.pk3` files in alphabetical order and the last one wins, and `zzz-orbit-menu-0.1.pk3` comes after `zzz-orbit-menu-0.1.1.pk3`, so the old version would keep winning.

## Compatibility

- Orbit is built from the source of the Xonotic 0.8.6 autobuild of 2026-12-13 and was tested on Linux with that version.
- The menu is compiled code (`menu.dat`), so it may not work with other versions, including the official 0.8.6 release. While it's installed, menu fixes from newer game versions won't show up.
- Online play works on any server, since the menu only runs on your computer.
- Only one mod that replaces the menu can be active at a time.

## Not done yet

- The screens you open from the home screen (server list, settings, profile, create a match…) are still the stock ones, with the new skin. A reorganized settings screen with a description for each option is planned.
- No live server info or quick play on the home screen yet.
- Languages other than English and Spanish show the new texts in English.

## Building

You need:

- Xonotic installed. The build takes the art from its data `.pk3` and the source of the gmqcc compiler from its `source/gmqcc` folder.
- A C and C++ compiler (gcc, clang or zig).
- Python 3 with Pillow.

```bash
XONOTIC_DIR=/path/to/Xonotic scripts/build-gmqcc.sh   # once: builds build/gmqcc
XONOTIC_DIR=/path/to/Xonotic scripts/build-mod.sh     # builds build/zzz-orbit-menu-0.1.1.pk3
```

`scripts/run-game.sh` starts the game with a test profile in `testuser/`, without touching your own settings. The scripts in `scripts/tests/` drive the menu from the console; they need a menu built with the test commands from `scripts/tests/orbittest.patch`, which `scripts/tests/build-test-menu.sh` builds.

What's where:

- `qcsrc/`: Xonotic's QuakeC source with the menu changes. The first commit is an unchanged copy of the 2026-12-13 autobuild source, so `git diff` against it shows every change. The new code is in `qcsrc/menu/xonotic/orbit.qc`.
- `tools/make_skin.py`: draws the Orbit skin images.
- `skin/orbit/skinvalues.txt`: skin colors and sizes.
- `po/`: translations of the new texts.
- `scripts/`: build and test scripts.

## Credits and license

- The menu code is Team Xonotic's, from the Xonotic source, with the changes described above.
- The skin images are drawn by `tools/make_skin.py`, partly from the Luma skin by sev. The background, logo and icons come from Xonotic's data.
- Orbit is free software under the GNU General Public License, version 3 or later, like Xonotic's game code. See [LICENSE](LICENSE).
