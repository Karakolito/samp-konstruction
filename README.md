<div align="center">

<img src="docs/logo.png" width="96" alt="Logo de SA:MP Konstruction">

# SA:MP Konstruction

**Editor de mapas para SA-MP. Una mejora directa del [Map Construction](https://github.com/JernejL/samp-map-editor) original.**

[![Versión](https://img.shields.io/github/v/release/Karakolito/samp-konstruction?label=versi%C3%B3n&color=FFD91A)](https://github.com/Karakolito/samp-konstruction/releases/latest)
[![Descargas](https://img.shields.io/github/downloads/Karakolito/samp-konstruction/total?label=descargas&color=464A50)](https://github.com/Karakolito/samp-konstruction/releases)

### [⬇ Descargar la última versión](https://github.com/Karakolito/samp-konstruction/releases/latest)

[Instalar](#instalar) · [Teclas](#teclas-principales) · [Manual completo](docs/MANUAL.md) · [Compilar](#compilar)

</div>

## Lo más importante

- **Mover y girar con el ratón:** ejes sobre el objeto, regla con medidas e imán para alinear.
- **Path:** vallas, farolas o cualquier objeto a lo largo de un camino, recto o curvo, en pisos o en subida.
- **Brush:** pinta muchos objetos a la vez sobre el terreno.
- **Texturas, colores y textos:** `SetObjectMaterial` y `SetObjectMaterialText`, a la vista mientras editas.
- **Grupos y prefabs:** une objetos, guárdalos y reutilízalos en otros mapas.
- **Buscadores:** todos los objetos y texturas del juego, con vista previa y favoritos.
- **Luz del juego:** clima, hora, farolas y semáforos.
- **Exportar:** un `.pwn` listo para compilar o solo el código, con `CreateObject` o el streamer.

<img src="docs/ejes-y-regla.jpg" alt="Mover un objeto con los ejes y la regla">

<table>
<tr>
<td width="33%"><img src="docs/path.jpg" alt="Una valla a lo largo de un camino curvo"></td>
<td width="33%"><img src="docs/object-finder.jpg" alt="El buscador de objetos"></td>
<td width="33%"><img src="docs/luces.jpg" alt="Farolas encendidas de noche"></td>
</tr>
<tr>
<td align="center"><b>Path</b></td>
<td align="center"><b>Object Finder</b></td>
<td align="center"><b>Luces de noche</b></td>
</tr>
</table>

## Qué mejora del original

| | Map Construction | SA:MP Konstruction |
|---|---|---|
| **Mover y girar** | Ratón y flechas, sin ejes en la vista | Ejes, regla, imán, pivote y ejes con ángulo propio |
| **Colocar objetos** | Uno a uno o duplicando | También con Path, Brush y prefabs |
| **Texturas** | Solo consultarlas | Cambiar textura, color y texto |
| **Organizar** | Selección múltiple | Además, grupos, subgrupos, notas y objetos ocultos |
| **Deshacer** | Deshacer | Deshacer y rehacer |
| **Tu trabajo** | Exportar a `.pwn` o `.ipl` | Además, proyectos `.map` que siguen donde los dejaste y autoguardado |
| **Luz** | Luz ambiental y colores de noche | Clima y hora del juego, farolas y semáforos |
| **Interfaz** | Ventanas clásicas | Interfaz nueva, teclas configurables, tutorial y pantalla completa |
| **Versiones** | A mano | Avisa de las nuevas y las instala |

## Instalar

1. Descarga el `.zip` de la [última versión](https://github.com/Karakolito/samp-konstruction/releases/latest).
2. Descomprime sus cuatro archivos en la carpeta de GTA San Andreas.
3. Abre `editor_mod.exe`. La primera vez, un tutorial te va explicando cada cosa.

Es para Windows. Si prefieres tenerlo en otra carpeta, pásale la del juego: `editor_mod.exe "D:\Juegos\GTA San Andreas"`.

## Teclas principales

| Tecla | Acción | Tecla | Acción |
|---|---|---|---|
| `W` `A` `S` `D` | Mover la cámara | `Ctrl`+`S` | Guardar |
| Botón derecho | Mirar y volar más rápido | `Ctrl`+`Z` / `Ctrl`+`Y` | Deshacer / rehacer |
| `B` | Buscar objetos | `Q` / `E` | Girar 90° |
| `T` | Buscar texturas | `H` | Ocultar lo seleccionado |
| `X` | Brush | `R` | Regla |
| `Z` | Path | `M` | Mapa del juego |
| `K` | Exportar | `Esc` | Menú |

Se pueden cambiar en "Menu" > "Controls". El resto está en el [manual](docs/MANUAL.md).

## Compilar

Con Lazarus 4.8 de 32 bits:

```
C:\lazarus\lazbuild.exe editor_mod.lpi
```

## Créditos

Basado en [SA-MP Map Construction, de JernejL](https://github.com/JernejL/samp-map-editor), y en el [fork de vsergeenko777](https://github.com/vsergeenko777/samp-map-editor).
