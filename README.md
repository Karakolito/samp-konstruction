# SA:MP Konstruction: Map Editor

Editor de mapas para SA-MP. Adaptación a Lazarus del
[fork de vsergeenko777](https://github.com/vsergeenko777/samp-map-editor), basado en el
[original de JernejL](https://github.com/JernejL/samp-map-editor).

## Compilar

El logo y el icono se dibujan en `logo.py`, que escribe `editor_mod.ico`.

Con Lazarus 4.8 de 32 bits (el editor depende de DLL de 32 bits):

```
C:\lazarus\lazbuild.exe editor_mod.lpi
```

Para diseñar las ventanas en el IDE, instala antes los controles de `components/`.

## Usar

`editor_mod.exe` necesita a su lado `GTAINTERFACE.dll`, `newton.dll` y `background.txd`.
Puede ir en la carpeta del juego o recibirla como parámetro:

```
editor_mod.exe "D:\Juegos\GTA San Andreas"
```

Para ver las texturas de un objeto, haz doble clic sobre él en la vista 3D. En negrita salen las que
usa el modelo; doble clic en una miniatura la amplía.

Al abrirse pregunta qué hacer: seguir con el proyecto que se dejó, abrir otro mapa, crear uno o importarlo. "New Map" pide
el nombre y el lugar sobre el mapa del juego; con "Interior Map" la cámara empieza en el cielo, a altura 1000. "Editor Options" cambia ahí mismo las opciones del editor, por si
alguna da problemas al cargar; se guardan al volver. Hasta que se abre un mapa no salen el botón "Menu" ni el icono de la cámara.

El botón "Menu", encima de los FPS, o Esc sin nada seleccionado, abre el menú de pausa: "Map Options" (P), "Editor Options" (O) y
"Controls". Cada opción abre a su derecha todas sus ventanas, una por sección; las que no caben en la fila pasan debajo de las
primeras, y si la pantalla es muy pequeña, la rueda del ratón las desplaza. Mientras, la vista queda oscurecida, con el logo y los
créditos atenuados, que se apartan si hace falta sitio. Solo se sale con Esc o con el mismo botón, y al volver a abrirlo sigue todo
como estaba. Cancelar algo empezado en el menú vuelve a él; crear, abrir o importar un mapa lo cierra.

"Controls" muestra todas las teclas y permite cambiarlas: un clic en una y se pulsa la nueva, sola o con Ctrl, Alt y Shift. Si otra
acción la usaba, esa se queda sin tecla y se avisa. El clic derecho devuelve la de fábrica y "Reset all", todas. Las que se nombran
aquí son las de fábrica.

Al abrir el programa, el panel de inicio entra con una animación de unos dos segundos y medio (`u_intro.pas`; las piezas del logo las hace `logo.py`); cualquier tecla o un clic en
la vista la salta. No sale si en Windows están apagados los efectos de animación.

"Map Options" hace lo mismo que el panel de inicio y además guarda (Ctrl+S), importa desde el portapapeles
("Import Paste"), borra el mapa y muestra su código. Importar añade los objetos de un `.pwn` o `.txt` al mapa
abierto y lleva la cámara a la zona donde hay más. "Delete Map" no borra el archivo guardado.

"Export Map" (tecla K, que lo abre y lo cierra) escribe el mapa para el servidor, con el formato de Texture Studio: un `.pwn` es un filterscript listo para
compilar y un `.txt`, solo las líneas de código. Se elige entre `CreateObject`, `CreateDynamicObject` y
`CreateDynamicObjectEx`, la distancia de dibujado de los objetos que no tienen una propia y, con el streamer, el tag de la
variable (`DynamicObject:` de fábrica; vacío, sin tag).

"Map Settings" guarda con el mapa su nombre, creador, servidor, versión y descripción, que salen en la cabecera del archivo
exportado. El creador y el servidor se proponen en el siguiente mapa. Si están en blanco, "Export Map" los pide antes.

Los mapas se guardan en la carpeta `Maps` del juego, con extensión `.map`: líneas de código de SA-MP y, en la
primera, la posición de la cámara; debajo, como comentarios, los datos de "Map Settings".

El proyecto en marcha va aparte del mapa guardado, como en la partida de un juego. El `.map` solo cambia con Ctrl+S; lo que se está
haciendo se autoguarda en `editor_mod_project`, junto al programa, y también al cerrar, que no pregunta nada. "Continue Map" sigue justo
donde se dejó y "Load Map" vuelve a lo guardado; si se perderían cambios, antes ofrece guardarlos. La cuenta para el autoguardado sale al
lado de los FPS y vuelve a empezar con Ctrl+S; en "Editor Options", "Autosave" cambia los minutos (2 de fábrica) o lo apaga. Con dos editores
abiertos a la vez, solo el primero autoguarda; el otro pregunta al cerrar.

"Editor Options", en el menú, reparte sus opciones en secciones: "Loading", "Water", "Light and effects", "Objects", "Axes" y "Autosave".
Todas se guardan al cerrar el menú y valen para la próxima vez que se abra el programa.

En "Objects", "Show on objects" pone sobre cada objeto un texto flotante con su nota ("Notes") y si es estático ("Static objects").
De lejos no se lee y no sale, igual que si algo tapa el objeto; entonces la nota se ve, como siempre, al pasar el ratón.

El icono de la cámara, en la esquina superior derecha, o la tecla C, muestra sus coordenadas y permite ir a otras (`X, Y, Z`; sin Z usa la altura del suelo).

En el mismo panel, "Raw positions" guarda posiciones como `/rs` en SA-MP. "Character" pone el personaje 0 bajo el ratón y
"Vehicle", el vehículo del botón de al lado, que se cambia con un clic: Q y E lo giran, un clic lo coloca y pide la nota, Ctrl+clic coloca varios seguidos y Esc cancela. Después se mueve, copia y borra como un objeto, aunque
solo gira sobre sí mismo. En la lista, un clic lo selecciona y doble clic lleva la cámara; "Copy all" copia las líneas `x,y,z,ángulo ; nota`;
las de vehículo son `modelo,x,y,z,ángulo,color1,color2 ; nota`, como en los archivos de vehículos de SA-MP (-1: color al azar).
Van en el `.map` y, al exportar, en un comentario al principio. "Import Map" y "Import Paste" leen también un `rawpositions.txt`.

En "Editor Options", "Hitbox" dibuja en verde la colisión de los objetos: "Selected", la de los seleccionados; "Selected + hover",
también, en azul, la del que hay bajo el ratón, o la de su prefab entero; "Always", la de todos los que haya a menos de 60 unidades. Un objeto sin
colisión lo dice ("No hitbox") al seleccionarlo.

En "Editor Options", "Particles animation" muestra las partículas (fuego, humo, agua...) y "Object animation" mueve los
objetos animados, como las bombas de petróleo o las cascadas. Las dos están activadas por defecto. Los efectos de una sola vez, como una explosión, se repiten; no se simulan el viento ni la
deformación por el calor.

Con algo seleccionado, abajo a la derecha, "Object options" muestra su nombre, su posición y su rotación (un clic las copia) y el
icono de los ejes, que abre el panel del objeto: ID, distancia de dibujado, posición y rotación del objeto
(Enter aplica, Esc descarta) y botones para mover o girar toda la selección paso a paso. Con "Toggle Axis" apagado, las
teclas 1 a 5 eligen qué hace arrastrar un objeto. "Reset rotation" pone a 0 la rotación de cada objeto seleccionado, sin moverlo. Si es un vehículo sale arriba un icono de coche, para sus colores.

Un clic elige el objeto que se ve en ese punto. Las rejas, los vidrios y demás texturas de trama fina cuentan como sólidos;
por los huecos grandes se elige lo de detrás. Otro clic en el mismo sitio, sin prisa, pasa al siguiente objeto que haya
detrás, al final a los invisibles, y después vuelve al primero.

Ese cuadro reúne además acciones para lo seleccionado. "Swap for another object" abre el buscador y
el doble clic cambia todos los objetos seleccionados por ese, en el mismo sitio y con el mismo giro. Los creados
conservan sus texturas; los del mapa del juego se borran y se crea uno en su lugar.

"Add note" le pone una nota a cada objeto seleccionado: al pasar el ratón por encima se lee abajo en el centro, y en el
código sale como comentario al final de su línea (`CreateObject(...); // nota`). Al importar, esos comentarios vuelven a
ser notas. Con varios objetos, la nota puede llevar un número en el orden en que se seleccionaron: "caja" da caja1, caja2...
El formato se elige con un botón (`caja1`, `caja_1`, `caja-1`, `caja 1`) o se escribe, con `#` en el lugar del número y varios
para rellenar con ceros: `_##` da caja_01. "Properties" reúne ajustes del objeto; "Static Object" añade al exportar
`Streamer_ToggleItemStatic(STREAMER_TYPE_OBJECT, ..., true);`, que solo existe con `CreateDynamicObject` y
`CreateDynamicObjectEx`; con `CreateObject` queda anotado en el comentario como `[static]`, para no perderlo al importar.
El `.map` guarda las dos cosas. Al pasar el ratón, las propiedades puestas se leen al lado de la nota. Los botones salen en amarillo si el objeto ya las tiene.

Con varios objetos creados seleccionados, "Group these objects" los une en un grupo, que se guarda con el mapa. Cada grupo es un aro
de una cadena en el medio del borde derecho: al señalarlo se lee su nombre y sus objetos se ven con su color, también a través de lo que
los tape; un clic los selecciona, el clic derecho lleva la cámara hasta él y doble clic abre su nombre y su color, con "Ungroup". El aro está lleno
si el grupo está seleccionado entero y lleva un punto si lo está en parte. Si no caben todos, la rueda recorre la cadena.
El aro gris con tres rayas, encima de la cadena, abre la lista de todos los grupos. Un clic en uno lo selecciona y permite cambiarle ahí
mismo el nombre y el color; con Ctrl se suma a la selección y con doble clic la cámara va hasta él. Las flechas y Enter pasan de uno a otro
sin soltar el teclado. "Show colors", en el título, pinta en el mapa todos los grupos a la vez.
Al pasar el ratón por un objeto agrupado, el nombre y el color de su grupo salen abajo en el centro, junto a su nota.
En la vista, Ctrl+clic en un objeto agrupado selecciona el grupo entero, o lo quita; un clic normal sigue eligiendo solo ese objeto.
El mismo botón cambia según lo elegido: "Ungroup", "Remove from..." con una parte del grupo y "Add to..." con un grupo y objetos sueltos.
Al copiar un grupo entero, la copia es otro grupo. "Group colors", en "Editor Options", muestra todos con su color.
"Group names", ahí mismo, pone los nombres junto a los aros: aparecen poco a poco al acercar el ratón ("Near the mouse"), siempre
("Always") o nunca ("Off"). Los largos se cortan a 18 letras; al señalar el aro se lee entero.
En el código, cada objeto lo lleva en su comentario (`// nota [group: Estantes #4DA3FF]`), para recuperarlo al importar.

Un prefab es un objeto hecho con varios. Con un grupo entero seleccionado, "Create prefab" pide un nombre y lo guarda; ese grupo pasa
a ser el primero colocado y los demás se ponen desde "Prefabs", en el Object Finder. En el mapa es un solo objeto: un clic en
cualquier parte lo elige entero, y se mueve, gira, copia y borra junto. "Pos" y "Rot" son los de todo él, y "Reset rotation" lo deja
como se guardó. Las notas y propiedades se ponen a todas sus piezas; las texturas, solo a la pieza en la que se hizo clic. También se
puede agrupar con otros objetos.
Ctrl+Shift+clic en una pieza elige solo esa, sin separar el prefab: se puede mover, girar, cambiar por otra, pintar, copiar (la copia
sale suelta) o borrar como cualquier objeto. Al elegir otra cosa vuelve a ir con las demás. Solo cambia ese prefab del mapa, no el guardado.
"Unpack prefab" lo separa en objetos sueltos. Para cambiar uno guardado: separarlo, editarlo,
agruparlo y crearlo con el mismo nombre; los que ya están en el mapa no cambian.
Cada uno es un archivo de la carpeta `Prefabs` del juego, que se puede copiar para compartirlo. En el código, cada pieza lo lleva en
su comentario (`// [prefab: Casa #3]`), así que el mapa se abre bien aunque el prefab ya no esté guardado.

Buscadores, en un panel sobre la vista 3D (Esc lo cierra):

- "Object Finder" (tecla B) muestra todos los objetos y los busca por nombre o ID. Un clic enseña sus datos y una
  vista previa (arrastrar la gira, la rueda la acerca). Doble clic lo crea delante de la cámara, lo
  selecciona y cierra el panel; con Ctrl pulsado lo deja abierto. Con Shift pulsado, el objeto de la miniatura que hay
  bajo el ratón se ve ya en el mapa, sin crearlo. "Recent" muestra los últimos colocados.
  "Placed" muestra uno por uno los objetos que hay en el mapa y también los busca por su nota: un clic lo selecciona (con
  Ctrl, junto a los demás), doble clic lleva la cámara hasta él y Shift la lleva solo mientras se señala.
  "Prefabs" muestra los guardados: doble clic coloca uno, Shift lo previsualiza, y abajo se renombra o se borra.
- "Texture Finder" (tecla T) busca texturas por nombre en todos los archivos del juego y muestra en qué TXD están
  y qué modelos las usan. Doble clic copia el nombre y "Enlarge" amplía la elegida. El clic derecho la guarda en "Saved",
  con un corazón, o la quita. "Recent" muestra las últimas usadas. En las texturas que salen con doble clic en un objeto,
  un clic las pone en "Recent" y el derecho en "Saved". Las dos listas valen para todos los mapas. Con objetos seleccionados sale
  al lado "Material index": se elige el index y el doble clic les pone la textura (`SetObjectMaterial`). "Reset"
  devuelve la original y "Reset All", las de todos los index. "Invisible" lo oculta y, pulsado otra vez, le devuelve
  la original. Solo vale para objetos creados, no para los del mapa ni para vehículos. Mientras ese cuadro está abierto, la
  vista oculta los ejes, la hitbox, los grupos, las notas y el cuadro de controles; vuelven al cerrarlo.

Debajo de "Material index", "Color and text" cambia el index elegido de los objetos creados que estén seleccionados: el
color de la textura y su opacidad, o un texto con su letra, tamaño, alineación, color y fondo. Con `{RRGGBB}` dentro del
texto se cambia de color a mitad. "Image" es la resolución del texto; más alta, más nítido y letras más pequeñas.

Encima, "Copy" y "Paste" copian todas las texturas, colores y textos de un objeto, también de los del mapa del juego, y
los ponen en los objetos creados seleccionados. En otro modelo se aplican los index que tenga.

Los colores de `SetObjectMaterial` y los textos de `SetObjectMaterialText` (y sus versiones `Dynamic`) se leen al
importar, se ven en la vista 3D y se guardan con el mapa. Los colores con nombre (`#define`) se guardan con su valor.
Como en el juego, un objeto con color pierde su iluminación propia, y el fondo de un texto solo es transparente si su
color es exactamente 0: con `0x00FFFFFF` sale blanco opaco.

La vista usa la luz del juego (`u_gamelight.pas`): la calcula con `data\timecyc.dat` para el clima y la hora elegidos
en "Editor Options" > "Light and effects", los mismos números que `SetWeather` y `SetWorldTime`. Al apagar "Light of the
game" vuelve la luz clara, más cómoda para trabajar en sitios oscuros. "Walls with Prelight Fix" imita esa modificación,
que aclara las paredes 19353 a 19457; hay que apagarla si el juego no la lleva. Está ajustada con capturas de un interior
con el clima 12 a las 12; en exteriores, la luz que llega del suelo es aproximada, y no se cuentan las lámparas cercanas.

"Toggle Axis", en "Editor Options", muestra u oculta los ejes de lo seleccionado (uno o varios
objetos). Las flechas mueven en un eje (la punta suelta del otro lado hace lo mismo), los cuadrados en un plano y los anillos giran (el blanco, según
se mira). Las flechas y los cuadrados salen siempre hacia el lado de la cámara. Con "Axis follows view", los ejes se ven
en el punto de lo seleccionado más cercano al centro de la vista y se deslizan por él al mover la cámara; un punto blanco
marca la posición del objeto, sobre la que gira. Sin esa opción se quedan siempre ahí. Con los ejes visibles, arrastrar fuera de ellos no mueve nada. Al usar un eje se muestra su
valor. Después de agarrarlo:

- Shift: el giro va de 5 en 5 grados; al mover, se pega a los objetos cercanos. Al bajar un solo objeto
  hasta el suelo, toma además su inclinación.
- Ctrl: 10 veces más lento.

Al mover algo hacia el borde de la vista, la cámara lo sigue.

Para seleccionar varios, mantén Shift y el botón izquierdo fuera de los ejes y pasa el cursor por encima. Si lo
seleccionado son objetos creados, solo se añaden creados; si son del mapa, solo del mapa.

Shift + doble clic en un objeto selecciona todos los de su mismo ID, estén o no a la vista, con esa misma separación.

El cuadro de abajo a la izquierda recuerda los controles y permite elegir si se pega a los objetos
creados, a los del mapa o a ambos.

Teclado: Ctrl+C copia, Ctrl+V pega en el mismo sitio, Supr borra, Ctrl+Z deshace y Ctrl+Y rehace
(hasta que se cambie otra cosa). Q y E giran lo seleccionado 90° y -90° en horizontal (eje Z);
con Shift, sobre el eje X, y con Ctrl, sobre el Y: los del mapa, como los anillos rojo y verde. Varios objetos giran juntos alrededor de su
centro. "Object options" tiene un botón por eje: clic gira 90° y clic derecho, -90°.
Ahí mismo, "Bring to camera" (Shift+C) trae lo seleccionado delante de la cámara, sin girarlo y conservando las distancias entre los objetos.

Cámara: W, A, S y D la mueven despacio y a velocidad constante. Manteniendo Alt se mira con el ratón a esa
misma velocidad; con el botón derecho, además, las teclas van más deprisa y aceleran, y con Ctrl aún más.

La tecla M abre el mapa del juego: un clic lleva la cámara a ese punto. Los círculos amarillos son los lugares con
objetos creados, con su número; un clic en uno lleva hasta ellos.

La velocidad y la suavidad de la cámara se ajustan en las constantes de `u_freecamera.pas`.

El aspecto es común: colores y paneles en `u_overlay.pas`; botones, casillas, ventanas y mensajes en `u_theme.pas`.

## Diferencias con la versión Delphi

- Sin "Report a problem", que enviaba el usuario y el nombre del PC sin cifrar.
- Sin "Test!", que abría el juego con el mapa cargado; en su lugar está "Texture Finder".
- "Insert Object" se sustituye por "Object Finder". La tecla Insert sigue pidiendo un ID.
- Se cierra con normalidad, sin matar procesos.
- `Geometry.pas` está reescrita en Pascal puro; ya no hacen falta GLScene ni `EliRT.obj`.
