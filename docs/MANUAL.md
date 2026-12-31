# Manual de SA:MP Konstruction

[← Volver al README](../README.md)

Las teclas que se nombran son las de fábrica; se cambian en "Menu" > "Controls".

[Inicio](#inicio) · [Menú y teclas](#menú-y-teclas) · [Actualizaciones](#actualizaciones) · [Tutorial](#tutorial) · [Mapas: guardar, importar y exportar](#mapas-guardar-importar-y-exportar) · [Opciones del editor](#opciones-del-editor) · [Posiciones guardadas](#posiciones-guardadas) · [Hitbox, partículas y luces de los modelos](#hitbox-partículas-y-luces-de-los-modelos) · [Seleccionar y editar objetos](#seleccionar-y-editar-objetos) · [Grupos](#grupos) · [Prefabs](#prefabs) · [Object Finder y Texture Finder](#object-finder-y-texture-finder) · [Brush](#brush) · [Path](#path) · [Colores, textos y texturas](#colores-textos-y-texturas) · [Luz del juego](#luz-del-juego) · [Mover y girar](#mover-y-girar) · [Regla](#regla) · [Selección múltiple y teclado](#selección-múltiple-y-teclado) · [Ejes propios y pivote](#ejes-propios-y-pivote) · [Cámara y mapa del juego](#cámara-y-mapa-del-juego) · [Para desarrollar](#para-desarrollar)

## Inicio

Al abrirse pregunta qué hacer: seguir con el proyecto que se dejó, abrir otro mapa, crear uno o importarlo. "New Map" pide
el nombre y el lugar sobre el mapa del juego, que se ve al lado desde arriba al elegirlo y, debajo, como si se estuviera allí: arrastrar
mira alrededor (el ratón queda oculto y fijo hasta soltarlo), las teclas de volar mueven, más deprisa con el botón derecho, y la rueda avanza. El botón "3D view" quita o pone esa vista. Con "Interior Map" se construye en el cielo, a altura 1000, y sale una lista
para elegir el piso: de fábrica, el 19531 (hormigón, 125 x 125). "Object Finder…" deja usar cualquier otro objeto y
"No floor", ninguno. El piso queda centrado en ese lugar, con la superficie a altura 1000; una pared plana se tumba sola.
"Editor Options" cambia ahí mismo las opciones del editor, por si
alguna da problemas al cargar; se guardan al volver. Hasta que se abre un mapa no salen el botón "Menu" ni el icono de la cámara.

Debajo de los FPS se lee en qué zona está la cámara, con los nombres del juego: "Ganton" y, más apagado, "Los Santos"; a la altura de los interiores, "Interior".

## Menú y teclas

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

## Actualizaciones

Al abrirse, y después cada 5 minutos en segundo plano, mira en GitHub si hay una versión nueva; no envía nada de tus mapas. Al lado del panel de inicio se lee la versión que tienes,
si está al día y sus cambios, que también se ven sin conexión después de la primera vez. Si hay una nueva, salen los suyos y un botón,
también junto a "Menu" al abrir el menú: enseña las novedades y "Update and restart" la instala y vuelve a abrir el editor, con el proyecto
guardado. Si algo falla, se queda la que había. Si
sale una mientras construyes, avisa y deja ese botón arriba hasta que lo abras. "Skip this version" no avisa más de esa. En "Editor Options" > "Updates" se puede buscar
a mano o quitar la búsqueda automática.

## Tutorial

**Modo tutorial** ("Editor Options" > "Tutorial"): una tarjeta explica lo que tienes abierto o seleccionado, con las teclas que uses, y al dejar el ratón en un botón se
lee para qué sirve. "Got it" quita la tarjeta de ese tema, "Turn off" apaga el modo y "Show all again" las vuelve a mostrar todas. Viene encendido la primera vez que se usa el
editor. Los textos están en `u_tutorialtext.pas`: al añadir un panel o un botón, hay que darle los suyos.

## Mapas: guardar, importar y exportar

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

## Opciones del editor

"Editor Options", en el menú, reparte sus opciones en secciones: "Screen", "Loading", "Water", "Light and effects", "Objects", "Axes and ruler", "World Map", "Autosave", "Updates" y "Tutorial".
Todas se guardan al cerrar el menú y valen para la próxima vez que se abra el programa.

"Full screen", en "Screen", o F11 en cualquier momento, quita el título de la ventana y tapa la barra de tareas. Al apagarlo, la ventana
vuelve a donde estaba. El programa se abre como se dejó; sin título, se cierra con Alt+F4.

Con la cámara quieta, el editor va cargando los modelos de alrededor aunque no se vean, para que al girar ya estén. Se detiene si queda
poca memoria.

En "Objects", "Show on objects" pone sobre cada objeto un texto flotante con su nota ("Notes") y si es estático ("Static objects").
De lejos no se lee y no sale, igual que si algo tapa el objeto; entonces la nota se ve, como siempre, al pasar el ratón.

## Posiciones guardadas

El icono de la cámara, en la esquina superior derecha, o la tecla C, muestra sus coordenadas y permite ir a otras (`X, Y, Z`; sin Z usa la altura del suelo).

En el mismo panel, "Raw positions" guarda posiciones como `/rs` en SA-MP. "Character" pone el personaje 0 bajo el ratón y
"Vehicle", el vehículo del botón de al lado, que se cambia con un clic: Q y E lo giran, un clic lo coloca y pide la nota, Ctrl+clic coloca varios seguidos y Esc cancela. Después se mueve, copia y borra como un objeto, aunque
solo gira sobre sí mismo. En la lista, un clic lo selecciona y doble clic lleva la cámara; "Copy all" copia las líneas `x,y,z,ángulo ; nota`;
las de vehículo son `modelo,x,y,z,ángulo,color1,color2 ; nota`, como en los archivos de vehículos de SA-MP (-1: color al azar).
Van en el `.map` y, al exportar, en un comentario al principio. "Import Map" y "Import Paste" leen también un `rawpositions.txt`.

## Hitbox, partículas y luces de los modelos

En "Editor Options", "Hitbox" dibuja en verde la colisión de los objetos: "Selected", la de los seleccionados; "Selected + hover",
también, en azul, la del que hay bajo el ratón, o la de su prefab entero; "Always", la de todos los que haya a menos de 60 unidades. Un objeto sin
colisión lo dice ("No hitbox") al seleccionarlo.

En "Editor Options", "Particles animation" muestra las partículas (fuego, humo, agua...) y "Object animation" mueve los
objetos animados, como las bombas de petróleo o las cascadas. Las dos están activadas por defecto. Los efectos de una sola vez, como una explosión, se repiten; no se simulan el viento ni la
deformación por el calor.

"Lamps: glow and light around them" muestra las luces de los modelos (`u_lights.pas`): el halo de las farolas y lo que
alumbran. La mayoría se encienden a las 20 y se apagan a las 7, según "Hour" (con "Light of the game" apagada, con "Night Colors Mode"). Los semáforos funcionan a cualquier hora, con el ciclo del juego y su señal de peatones. Como en el juego:

- La mancha de luz del suelo solo cae sobre el mapa original, aunque la farola sea creada; un piso creado no la recibe.
- Los objetos, creados o no, solo reciben luz en las piezas sin luz propia (sin colores de vértice o con un color de
  `SetObjectMaterial`). Las paredes 19353 a 19457 la reciben solo sin "Walls with Prelight Fix". Cuenta la distancia de la farola a la posición del objeto, no a cada una de sus partes. Necesita "Light of the game".
- Una farola inclinada más de unos 16 grados no da luz.

No se imitan las luces que dependen de la lluvia.

## Seleccionar y editar objetos

Con algo seleccionado, abajo a la derecha, "Object options" muestra su nombre, su posición y su rotación (un clic las copia) y el
icono de los ejes, que abre el panel del objeto: ID, distancia de dibujado, posición y rotación del objeto
(Enter aplica, Esc descarta) y botones para mover o girar toda la selección paso a paso. "Reset rotation" pone a 0 la rotación de cada objeto seleccionado, sin moverlo. Si es un vehículo sale arriba un icono de coche, para sus colores.
De las piezas que el juego pone al azar, como los carteles de la Mule, se ve siempre la misma; en el servidor puede salir otra.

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

## Grupos

Con varios objetos creados seleccionados, "Group these objects" los une en un grupo, que se guarda con el mapa. Cada grupo es un aro
de una cadena en el medio del borde derecho: al señalarlo se lee su nombre y sus objetos se ven con su color, también a través de lo que
los tape; un clic los selecciona, el clic derecho lleva la cámara hasta él y doble clic abre su nombre y su color, con "Ungroup". El aro está lleno
si el grupo está seleccionado entero y lleva un punto si lo está en parte. Si no caben todos, la rueda recorre la cadena.
El aro gris con tres rayas, encima de la cadena, abre la lista de todos los grupos. Un clic en uno lo selecciona y permite cambiarle ahí
mismo el nombre y el color; con Ctrl se suma a la selección y con doble clic la cámara va hasta él. Las flechas y Enter pasan de uno a otro
sin soltar el teclado. "Show colors", en el título, pinta en el mapa todos los grupos a la vez.
Un objeto puede estar en varios grupos, y un grupo cuyos objetos están todos en otro mayor es un subgrupo suyo: con "Casa" hecha,
se eligen algunos de sus objetos y el mismo botón, "New subgroup in Casa", los une aparte sin sacarlos de ella. También al revés:
varios grupos seleccionados se pueden unir en uno nuevo que los contiene. En las listas, los subgrupos salen debajo del suyo, y en
la cadena, con un aro más pequeño. Lo que se añade o se pinta en un subgrupo entra también en el que lo contiene.
"Groups...", al lado, muestra todos con una casilla: un clic mete lo seleccionado en ese grupo o lo saca de él, sin tocar los demás.
Al pasar el ratón por un objeto agrupado, los nombres de sus grupos y el color del más pequeño salen abajo en el centro, junto a su nota.
En la vista, Ctrl+clic en un objeto agrupado selecciona el grupo entero, o lo quita; si está en varios, cada Ctrl+clic pasa al
siguiente, del más pequeño al más grande, y el último los quita. Un clic normal sigue eligiendo solo ese objeto.
El mismo botón cambia según lo elegido: "Ungroup", que deja los subgrupos, "Remove from..." con uno solo de sus objetos y "Add to..." con un grupo y objetos sueltos.
Al copiar un grupo entero, la copia es otro grupo, con sus subgrupos. "Group colors", en "Editor Options", muestra todos con su color.
"Group names", ahí mismo, pone los nombres junto a los aros: aparecen poco a poco al acercar el ratón ("Near the mouse"), siempre
("Always") o nunca ("Off"). Los largos se cortan a 18 letras; al señalar el aro se lee entero.
En el código, cada objeto lo lleva en su comentario (`// nota [group: Estantes #4DA3FF]`, uno detrás de otro si son varios), para recuperarlo al importar.

## Prefabs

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

## Object Finder y Texture Finder

Buscadores, en un panel sobre la vista 3D (Esc lo cierra). Sus secciones son pestañas, y cada una conserva su búsqueda y su posición:

- "Object Finder" (tecla B) muestra todos los objetos y los busca por nombre o ID. Un clic enseña sus datos y una
  vista previa (arrastrar la gira, la rueda la acerca). Doble clic lo crea delante de la cámara, lo
  selecciona y cierra el panel; con Ctrl pulsado lo deja abierto. Con Shift pulsado, el objeto de la miniatura que hay
  bajo el ratón se ve ya en el mapa, sin crearlo. "Recent" muestra los últimos colocados o
  elegidos en el mapa con un clic o arrastrando con Shift, también los del juego.
  El clic derecho guarda el objeto en "Saved", con un corazón, o lo quita; la lista vale para todos los mapas. "Add to Saved", en "Object options", hace lo mismo con lo seleccionado.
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

Para ver las texturas de un objeto, haz doble clic sobre él en la vista 3D. En negrita salen las que
usa el modelo; doble clic en una miniatura la amplía.

## Brush

"Brush" (tecla X, o el icono del pincel, junto al de la cámara) pinta muchos objetos a la vez: un clic los reparte por el
círculo y arrastrando se sigue pintando. El botón derecho sigue moviendo la cámara.

- "Size" es el radio del círculo. La cantidad de cada objeto es la que va en un círculo entero, y "Strength", qué parte de ella se pone.
- Un trazo no pinta dos veces el mismo sitio; otro trazo encima añade más. Ctrl+Z quita el trazo entero.
- "Keep adding while held": con el botón apretado se siguen poniendo objetos dentro del círculo, los que diga "per second", también encima de lo ya pintado. Salen más los que tienen más cantidad; "Strength" no cuenta aquí.
- "Random turn" gira cada objeto al azar. "Follow the slope" los inclina con el suelo: para basura o piedras, no para árboles.
- "Group" pone todo lo pintado en un grupo: uno de los del mapa o "New group", que se crea con el primer trazo y recibe también los siguientes. Para empezar otro, se elige "New group" de nuevo. Cada objeto de la lista puede ir a otro grupo con su propio selector; en "Same as brush" va al del pincel.
- "Add the selected ones" copia cada objeto con todo lo suyo: texturas, colores, textos, nota, "Static Object" y distancia de dibujado. El mismo modelo puede estar varias veces si no son iguales.
- "Edit", en cada objeto, abre "Brush object", donde se cambia todo eso; en amarillo, si tiene algo puesto. "Textures, colors and text" abre el Texture Finder y sus cuadros, que ahí cambian el objeto del pincel y no lo seleccionado. Ctrl+Z no deshace estos cambios, y lo ya pintado no cambia.
- La pestaña "Saved brushes" guarda el pincel con un nombre: sus ajustes y sus objetos con lo que llevan. Ahí se cargan, se renombran y se borran. Cada uno es un archivo de la carpeta `Brushes` del juego, que se puede copiar para compartirlo.
- Los objetos del pincel no cuentan como suelo, así que no se apilan. El agua tampoco: se pinta en el fondo.

## Path

"Path" (tecla Z, o su icono, junto al del pincel) reparte objetos a lo largo de un camino: vallas, barandillas, farolas...
Cada clic en el mapa marca un punto, y arrastrando uno se mueve. La vista enseña en azul cómo quedaría; Enter o "Create" lo
crea, y Ctrl+Z quita el último punto o, si no hay, deshace el camino entero.

Con Shift, la línea es recta y se guía con la regla:

- Shift+clic marca el punto con una línea recta desde el anterior, aunque el camino sea curvo. Con Shift apretado ya se ve dónde quedaría.
- Sin soltar el botón se lleva ese punto. Se alinea con los ejes (los del mapa o los que se hayan puesto) y a 45°, con el tramo anterior, con los demás puntos y con los objetos cercanos. La regla enseña lo que mide.
- Shift+arrastrar un tramo recto lo mueve entero, sin girarlo; y un punto, lo ajusta igual. Con Ctrl, además, nada los atrae.
- Shift+clic en el primer punto cierra el camino. En otro, cambia lo que llega a él de curvo a recto, o al revés.
- Valen las opciones de la regla, como con los ejes: apagada, o sin que atraiga, la línea es recta pero va donde se suelte.

- "Pieces" son los objetos, en orden: al acabar la lista se empieza otra vez. "In a row" es cuántos seguidos de cada uno. "Add the selected ones" los copia con sus texturas, nota y propiedades.
- "Edit", en cada pieza, le cambia texturas, color, texto, nota y propiedades antes de colocarla, como en el pincel.
- "Direction", en cada pieza, elige hacia dónde mira, sin tocar las demás: "Along the path" gira con el camino, más los grados de "Turn"; "One direction", siempre el mismo ángulo; "At a point", hacia un punto que se marca en el mapa; "Random", cada una a su aire. Así puede haber farolas mirando a la calle entre árboles girados al azar.
- "Spacing": "Joined" pone uno detrás de otro según lo que mide cada uno, con "Gap" metros entre ellos; "Distance", uno cada tantos metros; "Amount", tantos en todo el camino.
- "To the side" los aparta de la línea y, con "Both sides", pone otra fila al otro lado. "Height" se suma a cada uno, y "Turn", a los que giran con el camino.
- "Upwards" las coloca hacia arriba: "Stacked" encima pisos, tantos como "Levels", según lo que mide cada pieza y con "Gap" metros entre ellos; "Rising" pone cada una "Each one" metros más alta que la anterior, para escaleras. Para subirlas todas por igual está "Height".
- "Fit to the path" pone el lado largo de la pieza a lo largo del camino y reparte lo que sobre o falte entre ellas, para que acaben justo en el último punto. Con "Straight", también en cada esquina. Si no caben enteras, se montan un poco.
- "On the ground" sigue el terreno entre los puntos y "Lean on slopes" las inclina en las cuestas.
- "Paths in the map" es la lista de los ya creados: ir a uno, cambiarlo o borrarlo. Si se ha movido entero, "Edit" lo encuentra en su sitio nuevo. Al aplicar los cambios se sustituyen todas sus piezas, también las que se hayan retocado a mano. Va en el `.map`, en una línea `// map path:`.

## Colores, textos y texturas

Debajo de "Material index", "Color and text" cambia el index elegido de los objetos creados que estén seleccionados: el
color de la textura y su opacidad, o un texto con su letra, tamaño, alineación, color y fondo. Con `{RRGGBB}` dentro del
texto se cambia de color a mitad. "Image" es la resolución del texto; más alta, más nítido y letras más pequeñas.

Encima, "Copy" y "Paste" copian todas las texturas, colores y textos de un objeto, también de los del mapa del juego, y
los ponen en los objetos creados seleccionados. En otro modelo se aplican los index que tenga.

Los colores de `SetObjectMaterial` y los textos de `SetObjectMaterialText` (y sus versiones `Dynamic`) se leen al
importar, se ven en la vista 3D y se guardan con el mapa. Los colores con nombre (`#define`) se guardan con su valor.
Como en el juego, un objeto con color pierde su iluminación propia, y el fondo de un texto solo es transparente si su
color es exactamente 0: con `0x00FFFFFF` sale blanco opaco.

## Luz del juego

La vista usa la luz del juego (`u_gamelight.pas`): la calcula con `data\timecyc.dat` para el clima y la hora elegidos
en "Editor Options" > "Light and effects", los mismos números que `SetWeather` y `SetWorldTime`. Al apagar "Light of the
game" vuelve la luz clara, más cómoda para trabajar en sitios oscuros. "Walls with Prelight Fix" imita esa modificación,
que aclara las paredes 19353 a 19457; hay que apagarla si el juego no la lleva. Está ajustada con capturas de un interior
con el clima 12 a las 12; en exteriores, la luz que llega del suelo es aproximada.

El juego no dibuja las partes muy transparentes de un modelo, salvo en un interior distinto de 0 (`SetPlayerInterior`).
Allí las mezcla con el cielo y tapan lo que tienen detrás: el haz de luz de la lámpara 945 parece blanco y sólido. Pasa
lo mismo con una pared que lleva una textura de cristal: tras ella solo se ven los objetos sin texturas cambiadas y los
de gran distancia, como el piso 19531. Para una ventana conviene un modelo que ya sea de cristal, como el 19325 o el 19466.
"Faint parts, as in interiors" lo muestra igual con la cámara por encima de 900 de altura; hay que apagarla si el sitio
usa el interior 0.

## Mover y girar

Lo seleccionado, uno o varios objetos, se mueve y se gira con sus ejes. Las flechas mueven en un eje (la punta suelta del otro lado hace lo mismo), los cuadrados en un plano y los anillos giran (el blanco, según
se mira). Las flechas y los cuadrados salen siempre hacia el lado de la cámara. Con "Axis follows view", los ejes se ven
en el punto de lo seleccionado más cercano al centro de la vista y se deslizan por él al mover la cámara; un punto blanco
marca la posición del objeto, sobre la que gira. De los árboles y postes cuenta solo el tronco, también para la regla. Sin esa opción se quedan siempre ahí. Arrastrar fuera de los ejes no mueve nada. Al usar un eje se muestra su
valor. Después de agarrarlo:

- Shift: el giro va de 5 en 5 grados; al mover, se pega a los objetos cercanos. Al bajar un solo objeto
  hasta el suelo, toma además su inclinación.
- Ctrl: 10 veces más lento.

Al mover algo hacia el borde de la vista, la cámara lo sigue.

## Regla

Regla (tecla R: al mover, siempre o apagada; también en "Editor Options"). Sale sola al mover, girar o crear algo:

- En blanco, lo que falta hasta lo primero que hay a cada lado y hasta el suelo, con una marca por unidad del
  juego. En amarillo y con "=", si queda en medio de dos cosas o repite la separación que ya hay entre dos objetos iguales.
- Una línea amarilla si el centro o un borde queda alineado con otro objeto, y una gris de puntos si le falta poco.
  Siguen el giro de ese objeto: sirven también para filas en diagonal.
- Al girar, los grados que hay hasta el objeto más cercano, o con cuál ha quedado alineado.

Con "Align with the ruler" (el imán), lo que se arrastra se ajusta a esas líneas al pasar cerca. Ctrl lo suelta y Shift usa
en su lugar el ajuste a objetos cercanos. Al girar cada objeto en su sitio (Ctrl+Shift) se ajusta el que esté más cerca de quedar
alineado, y en él se ve el ángulo. Las guías salen de los objetos marcados en el cuadro de abajo a la izquierda.

En "Editor Options" > "Axes and ruler" se elige cada parte por separado; de fábrica están todas. "Show on the ruler":
distancia a los lados, altura hasta el suelo, líneas, separación repetida y ángulo al girar. "Magnet of the ruler": si
atrae al mover y al girar. Clic derecho en una deja solo esa de su fila, y otra vez, todas. El imán no depende de lo que
se ve: con todo lo de "Show" apagado sigue funcionando.

## Selección múltiple y teclado

Para seleccionar varios, mantén Shift y el botón izquierdo fuera de los ejes y pasa el cursor por encima. Si lo
seleccionado son objetos creados, solo se añaden creados; si son del mapa, solo del mapa.

Shift + doble clic en un objeto suma a la selección todos los de su mismo ID, estén o no a la vista, con esa misma separación.
En un prefab, suma todos los de su nombre.

El cuadro de abajo a la izquierda recuerda los controles y permite elegir si se pega a los objetos
creados, a los del mapa o a ambos.

Teclado: Ctrl+C copia, Ctrl+V pega en el mismo sitio, Supr borra, Ctrl+Z deshace y Ctrl+Y rehace
(hasta que se cambie otra cosa). Q y E giran lo seleccionado 90° y -90° en horizontal (eje Z);
con Shift, sobre el eje X, y con Ctrl, sobre el Y: los del mapa, como los anillos rojo y verde. Varios objetos giran juntos alrededor de su
centro; arrastrando un anillo con Ctrl+Shift, cada uno gira en su sitio. "Object options" tiene un botón por eje: clic gira 90° y clic derecho, -90°.
Ahí mismo, "Hide" (H) oculta lo seleccionado para trabajar con lo que tapa: no se ve ni se puede elegir, pero se guarda
y se exporta igual. Mientras haya algo oculto, arriba sale "Hidden: X", junto al aviso del pivote. Shift+H, o un clic ahí, vuelve a mostrarlo todo; también se
muestra al cerrar el mapa, al elegirlo en la lista de objetos creados o al deshacer algo suyo.
Junto a "Menu", "Obj(s): X  Rem(s): X" dice cuántos objetos hay creados y cuántos del juego borrados; un clic abre "Placed", en el
"Object Finder".

## Ejes propios y pivote

El botón "Axes", junto a "Menu", pone los ejes en el ángulo de lo que se está construyendo, para trabajar en un mapeo que no va
recto con el mapa. "Pick it in the view" lo toma de la vista: un clic en un borde (una pared, un bordillo; el más cercano al ratón se
ve en amarillo) o una línea trazada arrastrando. También se puede escribir en grados, ajustar con los botones de 1 y 0,1, o tomar el
del objeto seleccionado; con "Take the slope too", además su inclinación. Los siguen las flechas, los anillos, Q/E, lo que se pega con
Shift, la regla y los pasos del panel del objeto. Los objetos y prefabs que se crean nacen con ese giro, y los del pincel sin
"Random turn" también miran hacia ahí. Se guarda con el mapa, y N cambia entre esos ejes y los del mapa.

Si es mejor seguir a un objeto concreto, "Set as pivot" (V), en "Object options", hace de lo seleccionado el pivote: queda con
una caja naranja y los ejes toman su giro en vez del del mapa, se elija lo que se elija. Lo siguen las flechas, los anillos,
Q/E, lo que se pega con Shift, la regla y los pasos del panel del objeto; al arrastrar se lee lo recorrido por ese eje. Vale
también un objeto del juego. Con la casilla "Turn around the pivot" los giros son alrededor de él; sin ella, cada selección gira
en su sitio. V otra vez lo quita. Mientras hay uno se ve "Pivot" arriba a la izquierda; un clic lleva la cámara hasta él. No se guarda con el mapa.

"Bring to camera" (Shift+C) trae lo seleccionado delante de la cámara, sin girarlo y conservando las distancias entre los objetos.

## Cámara y mapa del juego

Cámara: W, A, S y D la mueven despacio y a velocidad constante. Manteniendo Alt se mira con el ratón a esa
misma velocidad; con el botón derecho, además, las teclas van más deprisa y aceleran, y con Ctrl aún más. En el panel de la cámara (tecla C),
"Movement" cambia las dos velocidades, la aceleración y la sensibilidad del ratón, con la barra o escribiendo el número.

La tecla M abre el mapa del juego: un clic lleva la cámara a ese punto. Los círculos amarillos son los lugares con
objetos creados, con su número; un clic en uno lleva hasta ellos. En "Editor Options" > "World Map", y también en "New Map", se
elige entre "Original", el mapa del juego, y "Realistic", el mundo visto desde arriba. El realista se dibuja la primera vez y queda
en `editor_mod_worldmap.jpg`, junto al programa; para dibujarlo de nuevo, por ejemplo tras instalar un mod, borra ese archivo.

La suavidad de la cámara se ajusta en las constantes de `u_freecamera.pas`.

El aspecto es común: colores y paneles en `u_overlay.pas`; botones, casillas, pestañas, ventanas y mensajes en `u_theme.pas`; animaciones en `u_motion.pas`.

## Para desarrollar

- El logo y el icono se dibujan en `logo.py`, que escribe `editor_mod.ico` y `logo_layers.bin`.
- Para diseñar las ventanas en el IDE de Lazarus, instala antes los controles de `components/`.

### Publicar una versión

El editor avisa de las versiones de GitHub y las instala (`u_updates.pas`). Para que lo haga con una nueva:

1. Sube el número en `editor_mod.lpi` y compila.
2. Crea en GitHub la versión `vX.Y.Z`, con el mismo número, y un solo `.zip` con `editor_mod.exe`, `GTAINTERFACE.dll`, `newton.dll` y
   `background.txd`, sin carpetas. Lo que escribas en ella es lo que se lee en el aviso.

### Diferencias internas con la versión Delphi

- Sin "Report a problem", que enviaba el usuario y el nombre del PC sin cifrar.
- Sin "Test!", que abría el juego con el mapa cargado; en su lugar está "Texture Finder".
- "Insert Object" se sustituye por "Object Finder". La tecla Insert sigue pidiendo un ID.
- Se cierra con normalidad, sin matar procesos.
- `Geometry.pas` está reescrita en Pascal puro; ya no hacen falta GLScene ni `EliRT.obj`.
