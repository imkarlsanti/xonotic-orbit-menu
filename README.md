# Orbit: a new main menu and HUD for Xonotic

**Unofficial mod.** Orbit is not made or endorsed by Team Xonotic.

Made with the help of Claude, an AI by Anthropic, which wrote most of the new code, including the scripts that draw the skin and HUD images.

[Leer en español](README.es.md)

![Orbit home screen](docs/img/home-en.jpg)

Orbit replaces the zooming main menu of [Xonotic](https://xonotic.org) with a home screen: the sections are listed on the left, and a panel on the right shows what you can do in each one. The menu's sections and windows and the in-game HUD share one style, which keeps the game's look (the planet, the phoenix logo, the Xolonium font, blue glow with orange accents). It installs as a single `.pk3` file and doesn't change any of the game's files.

Version 0.3.

## What it changes

- **Home screen** with six sections: Singleplayer, Multiplayer, Media, Settings, Credits and Quit. Each one has a short description and its main actions, such as Instant action, Play now, Demos or Graphics settings.
- **Play now.** In Multiplayer, one button joins the busiest server near you. When nobody is playing online, it starts a match against bots instead. Below it, the *Online now* panel shows how many people are playing and the three busiest servers, ready to join, and the Multiplayer entry shows the player count. Bots don't count as players, and each server counts once even if it is listed twice (IPv4 and IPv6).
- **No zoom.** Sections open full screen with a short fade, all with the same frame, tabs and bottom bar.
- **Reorganized settings.** In Graphics, Game, Audio and Misc each setting has its own row, grouped by topic. A details panel explains the selected setting and shows its current and default values, whether it applies at once or when you press Apply, and, for graphics, what each quality preset sets it to.
- **Small windows** (server info, mutators, map info, key binding, confirmations, the match menu, team selection, welcome) use a compact panel with an *ESC Close* button.
- **Orbit HUD**, a compact in-game HUD: health, armor, weapons and ammo sit together at the bottom center, and the radar, timer, score and kill feed stay small in the top corners.
- **Keyboard first.** Arrow keys, Enter and Esc work everywhere, and the bottom bar shows which keys to use. With the mouse, pointing at a section shows its panel.
- **In a match**, the Quit section also offers *Leave the current match*, and Quit (F10 or the match menu) opens over the match.
- **Credits and Quit are normal entries.** The stock skins place them partly below the bottom edge of the screen.
- **Fixes for the stock game:**
  - The menu music no longer plays over the match music after `menu_restart` ([#2910](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/2910)).
  - The server list keeps the selected server when you change the filters ([#3041](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3041)).
  - In the server list, the first server no longer looks as bright as a server with players before you pick one ([#3045](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3045)).
  - 74 images of the stock Luma HUD don't load, because the game's data file stores them as links (for example, the flag icons in Capture the Flag). The Orbit HUD includes the real images.
- The new texts are in English and Spanish.

| Settings | Create a match |
|---|---|
| ![Settings with the details panel](docs/img/settings-en.jpg) | ![The mutators window over Create a match](docs/img/create-en.jpg) |
| **HUD** | **Quit during a match** |
| ![The Orbit HUD in a match](docs/img/hud-en.jpg) | ![The quit window over a match](docs/img/ingame-en.jpg) |

### New in 0.3

*Play now* and the *Online now* panel in Multiplayer, and the fix for [#3045](https://gitlab.com/xonotic/xonotic-data.pk3dir/-/issues/3045).

While the home screen is open (not during a match), Orbit asks the master servers for the server list every 90 seconds, as the server browser does. To turn off the panel and *Play now*, type `menu_orbit_online 0` in the console; Multiplayer then shows *Find a server* again.

Screens that aren't 16:9 now work too: on 4:3, 5:4 and 16:10 the home screen and the full-screen windows fill the height and get narrower instead of shrinking between empty bands, and on 21:9 they stay centered. The same goes for `vid_pixelheight`.

Smaller fixes:
- Titles keep the font's kerning, so there's no longer a gap between letters like the L and T in MULTIPLAYER.
- The close X of the windows that still use the classic frame sits inside the frame instead of over its cut corner.
- The glow around the orange buttons fades out instead of ending in a faint box.

### New in 0.2

Every section and window in the Orbit style, the reorganized settings, the Orbit HUD, and Quit opening over the match instead of over the home screen.

## Install

Download `zzz-orbit-menu-0.3.pk3` from [Releases](../../releases), then pick one of these two ways.

### A. Quick: the data folder

Copy the file into the `data` folder of your Xonotic user folder:

| System | Folder |
|---|---|
| Linux | `~/.xonotic/data/` |
| Windows | `C:\Users\<your user>\Saved Games\xonotic\data\` |
| macOS | `~/Library/Application Support/xonotic/data/` |

Start the game. The Orbit menu skin and the Orbit HUD are selected automatically the first time.

To uninstall, delete the file: the stock menu and skin come back. The HUD keeps Orbit's layout with the game's default images; to change it, pick another HUD in *Settings → Game → HUD*.

### B. Separate: a mods folder

This keeps the mod and its settings apart from your normal game.

1. Create a `mods` folder next to `data` and put the file there. On Linux:

   ```bash
   mkdir -p ~/.xonotic/mods
   cp zzz-orbit-menu-0.3.pk3 ~/.xonotic/mods/
   ```

   On Windows it's `C:\Users\<your user>\Saved Games\xonotic\mods\`, and on macOS `~/Library/Application Support/xonotic/mods/`.
2. Start the game with `-game mods`:
   - Linux: `./xonotic-linux-sdl.sh -game mods`
   - Windows: add `-game mods` at the end of the shortcut's target.
   - macOS: `Xonotic.app/Contents/MacOS/xonotic-macos-sdl -game mods`

If the game stops with `Gamedir "mods" empty or not found!`, the `mods` folder doesn't exist in that place or has no `.pk3` in it.

Started this way, the game saves everything (settings, screenshots, demos) in `mods/`. The first time, it starts from a copy of your normal settings. When you start the game normally, nothing from `mods/` is loaded. To remove everything, delete the `mods` folder.

### Updating

Delete the old `zzz-orbit-menu-*.pk3` before copying the new one. The game loads the `.pk3` files in alphabetical order and the last one wins, and `zzz-orbit-menu-0.1.pk3` comes after `zzz-orbit-menu-0.1.1.pk3`, so an old version can keep winning.

## Compatibility

- Orbit is built from the source of the Xonotic 0.8.6 autobuild of 2026-12-13 and was tested on Linux with that version.
- The menu is compiled code (`menu.dat`), so it may not work with other versions, including the official 0.8.6 release. While it's installed, menu fixes from newer game versions won't show up.
- Online play works on any server: the menu runs only on your computer, and the HUD's images and layout are yours too.
- Only one mod that replaces the menu can be active at a time.

## Not done yet

- The HUD editor and the screenshot viewer keep the stock layout, with the new skin.
- Languages other than English and Spanish show the new texts in English.

## Building

You need:

- Xonotic installed. The build takes the art from its data `.pk3` and the source of the gmqcc compiler from its `source/gmqcc` folder.
- A C and C++ compiler (gcc, clang or zig).
- Python 3 with Pillow.

```bash
XONOTIC_DIR=/path/to/Xonotic scripts/build-gmqcc.sh   # once: builds build/gmqcc
XONOTIC_DIR=/path/to/Xonotic scripts/build-mod.sh     # builds build/zzz-orbit-menu-0.3.pk3
```

`scripts/run-game.sh` starts the game with a test profile in `testuser/`, without touching your own settings. The scripts in `scripts/tests/` drive the menu from the console; they need a menu built with the test commands from `scripts/tests/orbittest.patch`, which `scripts/tests/build-test-menu.sh` builds.

What's where:

- `qcsrc/`: Xonotic's QuakeC source with the menu changes. The first commit is an unchanged copy of the 2026-12-13 autobuild source, so `git diff` against it shows every change. The new code is in `qcsrc/menu/xonotic/orbit.qc` (home screen), `orbit_frame.qc` (the shared frame of sections and windows) and `orbit_settings.qc` (settings rows and details panel).
- `tools/make_skin.py`: draws the Orbit menu skin images.
- `tools/make_hud.py`: draws the Orbit HUD images and copies the rest from the Luma HUD, fixing its broken images.
- `skin/orbit/skinvalues.txt`: menu skin colors and sizes.
- `skin/hud/hud_orbit.cfg`: HUD layout.
- `po/`: translations of the new texts.
- `scripts/`: build and test scripts.

## Credits and license

- The menu code is Team Xonotic's, from the Xonotic source, with the changes described above.
- The skin and HUD images are drawn by `tools/make_skin.py` and `tools/make_hud.py`, partly from the Luma skin and HUD by sev. The HUD layout starts from Luma's. The background, logo and icons come from Xonotic's data.
- Orbit is free software under the GNU General Public License, version 3 or later, like Xonotic's game code. See [LICENSE](LICENSE).
