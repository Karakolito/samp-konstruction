<div align="center">

<img src="docs/logo.png" width="96" alt="SA:MP Konstruction logo">

# SA:MP Konstruction

**A map editor for SA-MP. A direct improvement on the original [Map Construction](https://github.com/JernejL/samp-map-editor).**

[![Version](https://img.shields.io/github/v/release/Karakolito/samp-konstruction?label=version&color=FFD91A)](https://github.com/Karakolito/samp-konstruction/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/Karakolito/samp-konstruction/total?label=downloads&color=464A50)](https://github.com/Karakolito/samp-konstruction/releases)

### [⬇ Download the latest version](https://github.com/Karakolito/samp-konstruction/releases/latest)

[Install](#install) · [Main keys](#main-keys) · [Full manual](docs/MANUAL.md) · [Translate](#languages) · [Build](#build)

</div>

## Highlights

- **Move and rotate with the mouse:** axes on the object, a ruler with measurements and a magnet to line things up.
- **Path:** fences, lamps or any object along a straight or curved path, stacked or rising.
- **Brush:** paints many objects at once over the terrain.
- **Textures, colors and texts:** `SetObjectMaterial` and `SetObjectMaterialText`, visible while you edit.
- **Groups and prefabs:** join objects, save them and reuse them in other maps.
- **Finders:** every object and texture in the game, with previews and favorites.
- **Light of the game:** weather, hour, street lamps and traffic lights.
- **Export:** a `.pwn` ready to compile or just the code, with `CreateObject` or the streamer.

<img src="docs/axes-and-ruler.jpg" alt="Moving an object with the axes and the ruler">

<table>
<tr>
<td width="33%"><img src="docs/path.jpg" alt="A fence along a curved path"></td>
<td width="33%"><img src="docs/object-finder.jpg" alt="The object finder"></td>
<td width="33%"><img src="docs/lights.jpg" alt="Street lamps at night"></td>
</tr>
<tr>
<td align="center"><b>Path</b></td>
<td align="center"><b>Object Finder</b></td>
<td align="center"><b>Lights at night</b></td>
</tr>
</table>

## What it improves over the original

| | Map Construction | SA:MP Konstruction |
|---|---|---|
| **Move and rotate** | Mouse and arrow keys, no axes in the view | Axes, ruler, magnet, pivot and axes at any angle |
| **Place objects** | One by one, or duplicating | Also with Path, Brush and prefabs |
| **Textures** | Only look them up | Change texture, color and text |
| **Organize** | Multiple selection | Also groups, subgroups, notes and hidden objects |
| **Undo** | Undo | Undo and redo |
| **Your work** | Export to `.pwn` or `.ipl` | Also `.map` projects that continue where you left them, and autosave |
| **Light** | Ambient light and night colors | Weather and hour of the game, street lamps and traffic lights |
| **Interface** | Classic windows | New interface, configurable keys, tutorial, full screen and several languages |
| **Versions** | By hand | Tells you about new ones and installs them |

## Install

1. Download the `.zip` of the [latest version](https://github.com/Karakolito/samp-konstruction/releases/latest).
2. Extract its four files into your GTA San Andreas folder.
3. Open `editor_mod.exe`. The first time, a tutorial explains everything as you go.

It is for Windows. To keep it in another folder, pass it the one of the game: `editor_mod.exe "D:\Games\GTA San Andreas"`.

## Main keys

| Key | Action | Key | Action |
|---|---|---|---|
| `W` `A` `S` `D` | Move the camera | `Ctrl`+`S` | Save |
| Right button | Look around and fly faster | `Ctrl`+`Z` / `Ctrl`+`Y` | Undo / redo |
| `B` | Find objects | `Q` / `E` | Turn 90° |
| `T` | Find textures | `H` | Hide the selection |
| `X` | Brush | `R` | Ruler |
| `Z` | Path | `M` | Map of the game |
| `K` | Export | `Esc` | Menu |

You can change them in "Menu" > "Controls". The rest are in the [manual](docs/MANUAL.md).

## Languages

English, Spanish and Brazilian Portuguese. Choose yours in "Editor Options" > "Language".

Want to add another one, or fix a text? Each language is a single `.po` file: see [how to translate](docs/MANUAL.md#translating-the-editor).

## Build

With 32-bit Lazarus 4.8:

```
C:\lazarus\lazbuild.exe editor_mod.lpi
```

## Credits

Based on [SA-MP Map Construction, by JernejL](https://github.com/JernejL/samp-map-editor), and on the [fork by vsergeenko777](https://github.com/vsergeenko777/samp-map-editor).
