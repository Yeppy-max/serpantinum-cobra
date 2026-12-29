# Cobra

A wallpaper picker for [Serpantinum](https://github.com/ilyamiro/serpantinum). Your wallpapers are a deck of cards in 3D, and the one in the middle is already on the whole screen behind it.

![The deck with a blue wallpaper in the middle and the hues of all wallpapers along the top edge](preview.png)

- Finds wallpapers by name or by colour. A click on the ribbon at the top jumps to that hue.
- Searches Wallhaven, with all its filters, in the same deck.
- Changes the colours of the shell: from the wallpaper, from a theme, from someone else's preset, or from a theme you make here.
- Gives a wallpaper its own desktop widgets, for each monitor.

## Install

You need Serpantinum 2.8.1 or newer, `python3`, `ffmpeg` and `matugen`. ffmpeg makes the thumbnails and matugen reads the palettes.

```sh
serpantinum plugin install Yeppy-max/serpantinum-cobra
```

Cobra is not in the marketplace, so Serpantinum warns you and asks you to confirm twice.

Then try it:

```sh
serpantinum plugin window yeppy-max.cobra deck toggle
```

### Open it with a key

In the config that comes with Serpantinum, Super+W opens the shell's own picker. Replace that line, or use a free key such as Super+Shift+W:

| Compositor | Line |
| --- | --- |
| Hyprland | `hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("serpantinum plugin window yeppy-max.cobra deck toggle"))` |
| Niri | `Mod+Shift+W { spawn "serpantinum" "plugin" "window" "yeppy-max.cobra" "deck" "toggle"; }` |
| Sway | `bindsym $mod+Shift+W exec serpantinum plugin window yeppy-max.cobra deck toggle` |
| Mango | `bind=SUPER+SHIFT,W,spawn,serpantinum plugin window yeppy-max.cobra deck toggle` |
| Umbriel | `"Mod+Shift+W" = { action = "spawn serpantinum plugin window yeppy-max.cobra deck toggle", repeat = false }` |

There is also a button for the bar: **Settings → Bar → General**, **Cobra: Button**. A middle click on it takes a wallpaper by chance.

## Use

| Key or mouse | What it does |
| --- | --- |
| ← →, H L, mouse wheel, touchpad, dragging | Goes through the cards |
| ↑ ↓, K J, U D, Page Up, Page Down | Five cards at once |
| Home, End | First card, last card |
| Enter, or a click on the middle card | Applies the wallpaper |
| Space | Hides everything but the wallpaper |
| Tab | Local, Favourites, Wallhaven |
| / | Search |
| F | Favourite. One from Wallhaven is downloaded first |
| R | A card by chance |
| S | Next sorting. In Wallhaven: the filters |
| C | Search by colour |
| V | Preview: cover, contain, stretch |
| M | Which monitors |
| T | Colours of the shell |
| W | Desktop widget profiles |
| P | Wallhaven: whole pictures in the preview, on or off |
| Escape | Closes a panel, then the deck |

The frame of a card has the colours the shell would get from that wallpaper. Favourites are the same as in the shell's own picker.

The preview can show a wallpaper in three ways, but Serpantinum itself always fills the screen.

### By colour

Choose a hue, how far off it may be, and where in the palette it may be: primary, secondary, tertiary, container or surface. The best matches come first. Colours are read in the background the first time, and kept.

### Colours of the shell

| Source | What it is |
| --- | --- |
| Wallpaper | The nine schemes of matugen, shown for the chosen card |
| Built in | The themes of Serpantinum |
| Community | The colours of the presets on the Serpantinum website, without the rest of the preset |
| Yours | Your own themes. **New theme** makes one from three colours, and you can change each of the others |

Your themes are saved where Serpantinum keeps them, in `~/.local/state/serpantinum/themes`, so they are in **Settings → Theme** too. Terminals and other apps that you switched on there get matching colours.

**Auto** makes the shell light by day and dark by night, by the sun at the place in your Serpantinum settings. Without a place it goes by seven and seven. Light, dark and Auto work while the colours come from the wallpaper. A theme is always one or the other.

### Desktop widget profiles

Arrange the widgets on your desktop, open the panel with W and press **Save layout**. The profile is tied to the wallpaper in the middle, and its widgets come back whenever that wallpaper is set, also by the shell's own picker or slide show.

- Only the monitor whose wallpaper changed gets other widgets.
- A tie to one monitor goes before a tie to all.
- If two profiles fit, Cobra asks which one.
- Before every change the old layout is kept. **Put back** brings it back. The last 20 are saved.

### Your own wallpaper program

In **Settings → Plugins → Cobra** you can hand the wallpaper to a program such as `awww`:

```sh
awww img --outputs "{output}" --transition-type grow "{path}"
```

`{path}` is the picture and `{output}` the monitor. The shell hides its own picture as soon as your command has worked. If you go back to Serpantinum, stop your program, or it may stay on top.

There is room for a second command that runs after every change, such as `matugen image "{path}"`.

### From the terminal

```sh
serpantinum plugin ipc yeppy-max.cobra random             # a wallpaper by chance
serpantinum plugin ipc yeppy-max.cobra random favourites
serpantinum plugin ipc yeppy-max.cobra mode auto          # dark, light or auto
serpantinum plugin ipc yeppy-max.cobra profiles           # lists the widget profiles
serpantinum plugin ipc yeppy-max.cobra profile Evening    # puts one on
serpantinum plugin ipc yeppy-max.cobra rescan             # reads the folders again
```

## What it does on your computer

| Permission | What it is for |
| --- | --- |
| `wallpaper` | Sets the wallpaper |
| `exec` | Runs `python3` with `cobra.py`, which runs `ffmpeg` and `matugen`, downloads pictures and runs the commands you typed in. Also deletes a theme of yours when you press **Delete** |
| `network` | Asks wallhaven.cc when you open its tab, and api.serpantinum.dev when you open **Community** |
| `theme-control`, `shell-settings` | Change the theme and the desktop widgets |
| `location` | The times of sunrise and sunset for **Auto**. They are worked out here and nothing is sent |

- Thumbnails, palettes and previews are in `~/.cache/serpantinum/plugins/yeppy-max.cobra`. You choose how much space the previews from Wallhaven may take.
- Widget profiles and their backups are in `~/.local/share/serpantinum/plugin-data/yeppy-max.cobra/profiles.json`.
- The Wallhaven API key is only needed for NSFW. It is kept as plain text in the settings of the shell and sent only to wallhaven.cc.

## Remove it

```sh
serpantinum plugin remove yeppy-max.cobra
```

Add `--purge` to delete your widget profiles too. Wallpapers, favourites and themes stay.

## Credits

The idea comes from [Wallpaper Deck](https://noctalia.dev/plugins/community/wallpaper-deck) by Ishan0121 for Noctalia. Cobra is written from scratch for Serpantinum and has no code from it.

## Licence

[MIT](LICENSE)
