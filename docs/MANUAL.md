# SA:MP Konstruction manual

[← Back to the README](../README.md)

The keys named here are the default ones; you can change them in "Menu" > "Controls".

[Start](#start) · [Menu and keys](#menu-and-keys) · [Updates](#updates) · [Tutorial](#tutorial) · [Maps: save, import and export](#maps-save-import-and-export) · [Editor options](#editor-options) · [Saved positions](#saved-positions) · [Hitbox, particles and lights of the models](#hitbox-particles-and-lights-of-the-models) · [Select and edit objects](#select-and-edit-objects) · [Groups](#groups) · [Prefabs](#prefabs) · [Object Finder and Texture Finder](#object-finder-and-texture-finder) · [Brush](#brush) · [Path](#path) · [Colors, texts and textures](#colors-texts-and-textures) · [Light of the game](#light-of-the-game) · [Move and rotate](#move-and-rotate) · [Ruler](#ruler) · [Multiple selection and keyboard](#multiple-selection-and-keyboard) · [Your own axes and pivot](#your-own-axes-and-pivot) · [Camera and map of the game](#camera-and-map-of-the-game) · [Translating the editor](#translating-the-editor) · [For developers](#for-developers)

## Start

When it opens, it asks what to do: continue the project you left, open another map, create one or import one. "New Map" asks for
the name and the place on the map of the game. The place is shown beside it from above and, below that, as if you were standing there: drag to
look around (the mouse stays hidden and still until you release it), fly with the movement keys, faster with the right button, and move forward with the wheel. The "3D view" button turns that view on or off. With "Interior Map" you build in the sky, at height 1000, and a list
lets you choose the floor: by default, 19531 (concrete, 125 x 125). "Object Finder…" lets you use any other object and
"No floor", none. The floor is centered on that place, with its surface at height 1000; a flat wall is laid down for you.
"Editor Options" changes the options of the editor right there, in case
one of them causes trouble while loading; they are saved when you go back. The "Menu" button and the camera icon do not appear until a map is open.

Below the FPS you can read which zone the camera is in, with the names of the game: "Ganton" and, dimmer, "Los Santos"; at the height of the interiors, "Interior".

## Menu and keys

The "Menu" button, above the FPS, or Esc with nothing selected, opens the pause menu: "Map Options" (P), "Editor Options" (O) and
"Controls". Each option opens all its windows to the right, one per section; the ones that do not fit in the row go below the
first ones, and on a very small screen the mouse wheel scrolls them. Meanwhile the view is darkened, with the logo and the
credits dimmed, which move aside if room is needed. You only leave with Esc or the same button, and everything is as you left it
when you open it again. Canceling something started in the menu goes back to it; creating, opening or importing a map closes it.

"Controls" shows all the keys and lets you change them: click one and press the new one, alone or with Ctrl, Alt and Shift. If another
action was using it, that one is left without a key and you are told. Right-click puts back the default one and "Reset all", all of them.

When the program opens, the start panel comes in with an animation of about two and a half seconds (`u_intro.pas`; the pieces of the logo are made by `logo.py`); any key or a click on
the view skips it. It is not shown if animation effects are turned off in Windows.

## Updates

When it opens, and then every 5 minutes in the background, it checks GitHub for a new version; it sends nothing about your maps. Beside the start panel you can read which version you have,
whether it is up to date and what changed in it, also without a connection after the first time. If there is a new one, you see its changes and a button,
which is also next to "Menu" when the menu is open: it shows what is new, and "Update and restart" installs it and opens the editor again, with your project
saved. If something fails, you keep the version you had. If
one comes out while you are building, you are told and that button stays at the top until you open it. "Skip this version" stops telling you about that one. In "Editor Options" > "Updates" you can check
by hand or turn off the automatic check.

## Tutorial

**Tutorial mode** ("Editor Options" > "Tutorial"): a card explains what you have open or selected, with the keys you use, and leaving the mouse on a button
tells you what it is for. "Got it" closes the card of that topic, "Turn off" turns the mode off and "Show all again" brings them all back. It is on the first time you use the
editor. The texts are in `u_tutorialtext.pas`: a new panel or button needs its own.

## Maps: save, import and export

"Map Options" does the same as the start panel and also saves (Ctrl+S), imports from the clipboard
("Import Paste"), deletes the map and shows its code. Importing adds the objects of a `.pwn` or `.txt` to the open
map and takes the camera to where most of them are. "Delete Map" does not delete the saved file.

"Export Map" (K, which opens and closes it) writes the map for the server, in the format of Texture Studio: a `.pwn` is a filterscript ready to
compile and a `.txt`, only the lines of code. You choose between `CreateObject`, `CreateDynamicObject` and
`CreateDynamicObjectEx`, the draw distance of the objects without their own and, with the streamer, the tag of the
variable (`DynamicObject:` by default; empty, no tag).

"Map Settings" saves with the map its name, author, server, version and description, which go at the top of the exported
file. The author and the server are proposed again in the next map. If they are empty, "Export Map" asks for them first.

Maps are saved in the `Maps` folder of the game, with the `.map` extension: lines of SA-MP code and, in the
first one, the position of the camera; below it, as comments, the data of "Map Settings".

The project in progress is kept apart from the saved map, like a game in progress. The `.map` only changes with Ctrl+S; what you are
doing is autosaved in `editor_mod_project`, next to the program, and also when you close it, without asking anything. "Continue Map" goes on exactly
where you left it and "Load Map" goes back to what was saved; if changes would be lost, it offers to save them first. The countdown to the autosave is
next to the FPS and starts again with Ctrl+S; in "Editor Options", "Autosave" changes the minutes (2 by default) or turns it off. With two editors
open at once, only the first one autosaves; the other asks when you close it.

## Editor options

"Editor Options", in the menu, has these sections: "Screen", "Language", "Loading", "Water", "Light and effects", "Objects", "Axes and ruler", "World Map", "Autosave", "Updates" and "Tutorial".
They are all saved when you close the menu and kept for the next time you open the program.

"Full screen", in "Screen", or F11 at any time, removes the title bar and covers the taskbar. When you turn it off, the window
goes back to where it was. The program opens as you left it; without a title bar, Alt+F4 closes it.

"Language" changes the language of the editor. It is seen the next time you open it: "Open again now" closes it and opens it
at once, with your project saved. The code it writes is the same in all languages.

With the camera still, the editor keeps loading the models around you even if they are not in view, so that they are ready when you turn. It stops when
memory runs low.

In "Objects", "Show on objects" puts a floating text over each object with its note ("Notes") and whether it is static ("Static objects").
From far away it cannot be read and is not shown, nor when something covers the object; then you see the note, as always, under the mouse.

## Saved positions

The camera icon, in the top right corner, or the C key, shows its coordinates and lets you go to others (`X, Y, Z`; without Z it uses the height of the ground).

In the same panel, "Raw positions" saves positions like `/rs` in SA-MP. "Character" puts character 0 under the mouse and
"Vehicle", the vehicle of the button beside it, which you change with a click: Q and E turn it, a click places it and asks for a note, Ctrl+click places several in a row and Esc cancels. Afterwards you move, copy and delete it like an object, although
it only turns on itself. In the list, a click selects it and a double click takes the camera there; "Copy all" copies the lines `x,y,z,angle ; note`;
the ones of vehicles are `model,x,y,z,angle,color1,color2 ; note`, as in the vehicle files of SA-MP (-1: random color).
They go in the `.map` and, when exporting, in a comment at the top. "Import Map" and "Import Paste" also read a `rawpositions.txt`.

## Hitbox, particles and lights of the models

In "Editor Options", "Hitbox" draws the collision of the objects in green: "Selected", the one of what is selected; "Selected + hover",
also, in blue, the one under the mouse, or of its whole prefab; "Always", the one of everything within 60 units. An object without
collision says so ("No hitbox") when you select it.

In "Editor Options", "Particles animation" shows the particles (fire, smoke, water...) and "Object animation" moves the
animated objects, like the oil pumps or the waterfalls. Both are on by default. Effects that happen once, like an explosion, repeat; the wind and the
heat haze are not simulated.

"Lamps: glow and light around them" shows the lights of the models (`u_lights.pas`): the glow of the street lamps and what they
light up. Most of them turn on at 20 and off at 7, according to "Hour" (with "Light of the game" off, with "Night Colors Mode"). Traffic lights work at any hour, with the cycle of the game and its pedestrian signal. As in the game:

- The patch of light on the ground only falls on the original map, even if you created the lamp; a floor you created does not get it.
- Objects, created or not, only get light on the parts without light of their own (without vertex colors, or with a color from
  `SetObjectMaterial`). Walls 19353 to 19457 only get it without "Walls with Prelight Fix". What counts is the distance from the lamp to the position of the object, not to each of its parts. It needs "Light of the game".
- A lamp tilted more than about 16 degrees gives no light.

Lights that depend on the rain are not imitated.

## Select and edit objects

With something selected, at the bottom right, "Object options" shows its name, its position and its rotation (a click copies them) and the
icon with the axes, which opens the panel of the object: ID, draw distance, position and rotation
(Enter applies, Esc discards) and buttons to move or turn the whole selection step by step. "Reset rotation" sets the rotation of each selected object to 0, without moving it. If it is a vehicle, a car icon appears at the top, for its colors.
Of the parts that the game chooses at random, like the signs of the Mule, you always see the same one; on the server it may be another.

A click picks the object you see at that point. Grilles, glass and other finely patterned textures count as solid;
through large gaps you pick what is behind. Another click in the same place, unhurried, goes to the next object
behind, in the end to the invisible ones, and then back to the first.

That box also has actions for what is selected. "Swap for another object" opens the finder, and
a double click changes all the selected objects for that one, in the same place and with the same rotation. Created ones
keep their textures; the ones of the map of the game are removed and a new one is created in their place.

"Add note" puts a note on each selected object: with the mouse over it you read it at the bottom center, and in the
code it goes as a comment at the end of its line (`CreateObject(...); // note`). When importing, those comments become
notes again. With several objects, the note can carry a number in the order they were selected: "box" gives box1, box2...
You choose the format with a button (`box1`, `box_1`, `box-1`, `box 1`) or write it, with `#` in place of the number and several
to pad with zeros: `_##` gives box_01. "Properties" has settings of the object; "Static Object" adds to the exported code
`Streamer_ToggleItemStatic(STREAMER_TYPE_OBJECT, ..., true);`, which only exists with `CreateDynamicObject` and
`CreateDynamicObjectEx`; with `CreateObject` it is noted in the comment as `[static]`, so it is not lost when importing.
The `.map` keeps both. With the mouse over an object, its properties are read next to the note. The buttons are yellow if the object already has them.

## Groups

With several created objects selected, "Group these objects" joins them in a group, which is saved with the map. Each group is a ring
of a chain in the middle of the right edge: point at it to read its name and see its objects in its color, even through what
covers them; a click selects them, right-click takes the camera to it and a double click opens its name and color, with "Ungroup". The ring is filled
if the whole group is selected and has a dot if part of it is. If they do not all fit, the wheel scrolls the chain.
The gray ring with three lines, above the chain, opens the list of all the groups. A click on one selects it and lets you change
its name and color right there; with Ctrl it is added to the selection and with a double click the camera goes to it. The arrow keys and Enter go from one to another
without leaving the keyboard. "Show colors", in the title, paints all the groups on the map at once.
An object can be in several groups, and a group whose objects are all in a larger one is a subgroup of it: with "House" made,
choose some of its objects and the same button, "New subgroup in House", joins them apart without taking them out of it. The other way round too:
several selected groups can be joined in a new one that contains them. In the lists, subgroups go below theirs, and in
the chain they have a smaller ring. What you add to or paint in a subgroup also goes in the one that contains it.
"Groups...", beside it, shows them all with a check box: a click puts the selection in that group or takes it out, without touching the others.
With the mouse over a grouped object, the names of its groups and the color of the smallest one are shown at the bottom center, next to its note.
In the view, Ctrl+click on a grouped object selects the whole group, or removes it; if it is in several, each Ctrl+click goes to
the next one, from the smallest to the largest, and the last one removes them. A normal click still picks only that object.
The same button changes with what is chosen: "Ungroup", which keeps the subgroups, "Remove from..." with only one of its objects and "Add to..." with a group and loose objects.
When you copy a whole group, the copy is another group, with its subgroups. "Group colors", in "Editor Options", shows all of them in their color.
"Group names", right there, puts the names next to the rings: they appear gradually as the mouse gets close ("Near the mouse"), always
("Always") or never ("Off"). Long ones are cut at 18 letters; point at the ring to read it whole.
In the code, each object carries it in its comment (`// note [group: Shelves #4DA3FF]`, one after another if there are several), so that it comes back when importing.

## Prefabs

A prefab is one object made of several. With a whole group selected, "Create prefab" asks for a name and saves it; that group
becomes the first one placed and the others are placed from "Prefabs", in the Object Finder. On the map it is a single object: a click on
any part picks it whole, and it is moved, rotated, copied and deleted together. "Pos" and "Rot" are the ones of all of it, and "Reset rotation" leaves it
as it was saved. Notes and properties go to all its pieces; textures, only to the piece you clicked. It can also be
grouped with other objects.
Ctrl+Shift+click on a piece picks only that one, without taking the prefab apart: you can move, rotate, swap, paint, copy (the copy
is loose) or delete it like any object. When you pick something else it goes with the others again. Only that prefab on the map changes, not the saved one.
"Unpack prefab" separates it into loose objects. To change a saved one: unpack it, edit it,
group it and create it with the same name; the ones already on the map do not change.
Each one is a file in the `Prefabs` folder of the game, which you can copy to share it. In the code, each piece carries it in
its comment (`// [prefab: House #3]`), so the map opens well even if the prefab is no longer saved.

## Object Finder and Texture Finder

Finders, in a panel over the 3D view (Esc closes it). Their sections are tabs, and each one keeps its search and its position:

- "Object Finder" (B) shows all the objects and finds them by name or ID. A click shows its data and a
  preview (drag turns it, the wheel zooms). A double click creates it in front of the camera,
  selects it and closes the panel; holding Ctrl leaves it open. Holding Shift, the object of the picture
  under the mouse is already seen on the map, without creating it. "Recent" shows the last ones placed or
  picked on the map with a click or by dragging with Shift, also the ones of the game.
  Right-click keeps the object in "Saved", with a heart, or removes it; the list is for all your maps. "Add to Saved", in "Object options", does the same with the selection.
  "Placed" shows one by one the objects on the map and also finds them by their note: a click selects it (with
  Ctrl, along with the others), a double click takes the camera to it and Shift takes it there only while you point at it.
  "Prefabs" shows the saved ones: a double click places one, Shift previews it, and below you can rename or delete it.
- "Texture Finder" (T) finds textures by name in all the files of the game and shows which TXD they are in
  and which models use them. A double click copies the name and "Enlarge" enlarges the chosen one. Right-click keeps it in "Saved",
  with a heart, or removes it. "Recent" shows the last ones used. In the textures shown by a double click on an object,
  a click puts them in "Recent" and right-click in "Saved". Both lists are for all your maps. With objects selected,
  "Material index" appears beside it: choose the index and a double click puts the texture on them (`SetObjectMaterial`). "Reset"
  puts back the original and "Reset All", the ones of every index. "Invisible" hides it and, pressed again, puts back
  the original. It only works on created objects, not on the ones of the map or on vehicles. While that box is open, the
  view hides the axes, the hitbox, the groups, the notes and the box of controls; they come back when you close it.

To see the textures of an object, double-click it in the 3D view. The ones the model uses
are in bold; double-click a picture to enlarge it.

## Brush

"Brush" (X, or the brush icon, next to the camera) paints many objects at once: a click spreads them over the
circle, and dragging keeps painting. The right button still moves the camera.

- "Size" is the radius of the circle. The amount of each object is what goes in a whole circle, and "Strength", how much of it is placed.
- A stroke does not paint the same place twice; another stroke on top adds more. Ctrl+Z removes the whole stroke.
- "Keep adding while held": while you hold the button, more objects keep appearing inside the circle, as many as "per second" says, also over what is already painted. The ones with a larger amount appear more; "Strength" does not count here.
- "Random turn" turns each object at random. "Follow the slope" leans them with the ground: for rubbish or rocks, not for trees.
- "Group" puts everything you paint in a group: one of the map or "New group", which is created with the first stroke and also gets the following ones. To start another, choose "New group" again. Each object in the list can go to another group with its own selector; with "Same as brush" it goes to the one of the brush.
- "Add the selected ones" copies each object with all it has: textures, colors, texts, note, "Static Object" and draw distance. The same model can be there several times if they are not equal.
- "Edit", on each object, opens "Brush object", where you change all that; it is yellow if it has something set. "Textures, colors and text" opens the Texture Finder and its boxes, which there change the object of the brush and not the selection. Ctrl+Z does not undo these changes, and what is already painted does not change.
- The "Saved brushes" tab saves the brush with a name: its settings and its objects with all they have. There you load, rename and delete them. Each one is a file in the `Brushes` folder of the game, which you can copy to share it.
- The objects of the brush do not count as ground, so they do not pile up. Neither does water: it paints on the bottom.

## Path

"Path" (Z, or its icon, next to the brush) spreads objects along a path: fences, railings, lamps...
Each click on the map marks a point, and dragging one moves it. The view shows in blue how it would look; Enter or "Create"
creates it, and Ctrl+Z removes the last point or, if there is none, undoes the whole path.

With Shift, the line is straight and guided by the ruler:

- Shift+click marks the point with a straight line from the previous one, even if the path is curved. Holding Shift already shows where it would go.
- Without releasing the button, you carry that point. It lines up with the axes (the ones of the map or the ones you have set) and at 45°, with the previous stretch, with the other points and with nearby objects. The ruler shows how long it is.
- Shift+dragging a straight stretch moves the whole of it, without turning it; and a point is adjusted in the same way. With Ctrl too, nothing pulls them.
- Shift+click on the first point closes the path. On another one, it changes what arrives at it from curved to straight, or back.
- The options of the ruler apply, as with the axes: if it is off, or does not pull, the line is straight but goes where you release it.

The options of the panel:

- "Pieces" are the objects, in order: at the end of the list it starts again. "In a row" is how many of each one go together. "Add the selected ones" copies them with their textures, note and properties.
- "Edit", on each piece, changes its textures, color, text, note and properties before placing it, as in the brush.
- "Direction", on each piece, chooses where it looks, without touching the others: "Along the path" turns with the path, plus the degrees of "Turn"; "One direction", always the same angle; "At a point", towards a point you mark on the map; "Random", each one its own way. So you can have lamps looking at the street among trees turned at random.
- "Spacing": "Joined" puts one after another by the size of each one, with "Gap" meters between them; "Distance", one every so many meters; "Amount", so many in the whole path.
- "To the side" moves them away from the line and, with "Both sides", puts another row on the other side. "Height" is added to each one, and "Turn", to the ones that turn with the path.
- "Upwards" places them going up: "Stacked" puts rows on top, as many as "Levels", by the size of each piece and with "Gap" meters between them; "Rising" puts each one "Each one" meters higher than the last, for stairs. To raise them all equally there is "Height".
- "Fit to the path" puts the long side of the piece along the path and shares out what is left over or missing between them, so that they end exactly at the last point. With "Straight", also at each corner. If they do not fit whole, they overlap a little.
- "On the ground" follows the terrain between the points and "Lean on slopes" tilts them on the slopes.
- "Paths in the map" is the list of the ones already created: go to one, change it or delete it. If it was moved as a whole, "Edit" finds it in its new place. Applying the changes replaces all its pieces, also the ones you retouched by hand. It goes in the `.map`, in a `// map path:` line.

## Colors, texts and textures

Below "Material index", "Color and text" changes the chosen index of the created objects that are selected: the
color of the texture and its opacity, or a text with its font, size, alignment, color and background. `{RRGGBB}` inside the
text changes the color halfway. "Image" is the resolution of the text; higher is sharper, with smaller letters.

Above it, "Copy" and "Paste" copy all the textures, colors and texts of an object, also of the ones of the map of the game, and
put them on the selected created objects. On another model, the indexes it has are applied.

The colors of `SetObjectMaterial` and the texts of `SetObjectMaterialText` (and their `Dynamic` versions) are read when
importing, are seen in the 3D view and are saved with the map. Colors with a name (`#define`) are saved as their value.
As in the game, an object with a color loses its own lighting, and the background of a text is only transparent if its
color is exactly 0: `0x00FFFFFF` comes out opaque white.

## Light of the game

The view uses the light of the game (`u_gamelight.pas`): it is worked out from `data\timecyc.dat` for the weather and the hour chosen
in "Editor Options" > "Light and effects", the same numbers as `SetWeather` and `SetWorldTime`. Turning off "Light of the
game" brings back the clear light, easier to work with in dark places. "Walls with Prelight Fix" imitates that mod,
which makes walls 19353 to 19457 lighter; turn it off if your game does not have it. It is adjusted with screenshots of an interior
with weather 12 at 12:00; outdoors, the light coming from the ground is approximate.

The game does not draw the very transparent parts of a model, except in an interior other than 0 (`SetPlayerInterior`).
There it blends them with the sky and they cover what is behind: the beam of lamp 945 looks white and solid. The same
happens with a wall that has a glass texture: behind it you only see the objects without changed textures and the ones
with a large distance, like floor 19531. For a window, it is better to use a model that is already glass, like 19325 or 19466.
"Faint parts, as in interiors" shows it in the same way with the camera above height 900; turn it off if the place
uses interior 0.

## Move and rotate

The selection, one or several objects, is moved and rotated with its axes. The arrows move along one axis (the loose tip on the other side does the same), the squares on a plane and the rings rotate (the white one, as
you see it). The arrows and the squares always point to the side of the camera. With "Axis follows view", the axes are shown
at the point of the selection closest to the center of the view and slide along it as you move the camera; a white dot
marks the position of the object, around which it turns. Of trees and posts, only the trunk counts, also for the ruler. Without that option they always stay there. Dragging outside the axes moves nothing. While you use an axis, its
value is shown. After grabbing it:

- Shift: rotation goes 5 by 5 degrees; when moving, it snaps to nearby objects. When a single object is lowered
  to the ground, it also takes its slope.
- Ctrl: 10 times slower.

When you move something towards the edge of the view, the camera follows it.

## Ruler

The ruler (R: while moving, always or off; also in "Editor Options") appears on its own when you move, rotate or create something:

- In white, the free space up to the first thing on each side and down to the ground, with a mark for each unit of the
  game. In yellow and with "=", if it is in the middle of two things or repeats the gap there already is between two equal objects.
- A yellow line if the center or an edge lines up with another object, and a gray dotted one if it almost does.
  They follow the rotation of that object: they also work for diagonal rows.
- While rotating, the degrees to the nearest object, or which one it has lined up with.

With "Align with the ruler" (the magnet), what you drag goes to those lines when it passes near. Ctrl releases it and Shift uses
the snap to nearby objects instead. When each object turns in its place (Ctrl+Shift), the one closest to lining
up is adjusted, and the angle is shown on it. The guides come from the objects ticked in the box at the bottom left.

In "Editor Options" > "Axes and ruler" you choose each part separately; all are on by default. "Show on the ruler":
distance to the sides, height to the ground, lines, repeated spacing and angle while rotating. "Magnet of the ruler": whether it
pulls while moving and while rotating. Right-click on one leaves only that one of its row, and again, all of them. The magnet does not depend on what
you see: with everything in "Show" off it still works.

## Multiple selection and keyboard

To select several, hold Shift and the left button outside the axes and pass the cursor over them. If the
selection is of created objects, only created ones are added; if it is of the map, only ones of the map.

Shift + double click on an object adds to the selection all the ones with its same ID, in view or not, with that same separation.
On a prefab, it adds all the ones with its name.

The box at the bottom left reminds you of the controls and lets you choose whether to snap to created objects,
to the ones of the map or to both.

Keyboard: Ctrl+C copies, Ctrl+V pastes in the same place, Del deletes, Ctrl+Z undoes and Ctrl+Y redoes
(until something else is changed). Q and E turn the selection 90° and -90° horizontally (Z axis);
with Shift, on the X axis, and with Ctrl, on the Y axis: the ones of the map, like the red and green rings. Several objects turn together around their
center; dragging a ring with Ctrl+Shift, each one turns in its place. "Object options" has a button for each axis: click turns 90° and right-click, -90°.
Right there, "Hide" (H) hides the selection so that you can work on what it covers: it is not seen and cannot be picked, but it is saved
and exported all the same. While something is hidden, "Hidden: X" appears at the top, next to the pivot notice. Shift+H, or a click there, shows everything again; it is also
shown when you close the map, choose it in the list of created objects or undo something of it.
Next to "Menu", "Obj(s): X  Rem(s): X" says how many objects are created and how many of the game are removed; a click opens "Placed", in the
"Object Finder".

## Your own axes and pivot

The "Axes" button, next to "Menu", sets the axes at the angle of what you are building, to work on a map that is not
straight with the one of the game. "Pick it in the view" takes it from the view: a click on an edge (a wall, a curb; the one closest to the mouse is
shown in yellow) or a line drawn by dragging. You can also write it in degrees, adjust it with the buttons of 1 and 0.1, or take the
one of the selected object; with "Take the slope too", its tilt as well. They are followed by the arrows, the rings, Q/E, what snaps with
Shift, the ruler and the steps of the object panel. New objects and prefabs start with that rotation, and the ones of the brush without
"Random turn" also face that way. It is saved with the map, and N switches between those axes and the ones of the map.

If you would rather follow a specific object, "Set as pivot" (V), in "Object options", makes the selection the pivot: it gets
an orange box and the axes take its rotation instead of the one of the map, whatever you select. It is followed by the arrows, the rings,
Q/E, what snaps with Shift, the ruler and the steps of the object panel; while dragging you read how far it went along that axis. An object
of the game works too. With "Turn around the pivot" ticked, rotations are around it; without it, each selection turns
in its place. V again removes it. While there is one, "Pivot" is shown at the top left; a click takes the camera to it. It is not saved with the map.

"Bring to camera" (Shift+C) brings the selection in front of the camera, without turning it and keeping the distances between the objects.

## Camera and map of the game

Camera: W, A, S and D move it slowly and at a constant speed. Holding Alt, you look with the mouse at that
same speed; with the right button, the keys also go faster and accelerate, and with Ctrl even more. In the camera panel (C),
"Movement" changes both speeds, the acceleration and the mouse sensitivity, with the bar or by writing the number.

M opens the map of the game: a click takes the camera to that point. The yellow circles are the places with
created objects, with how many; a click on one takes you to them. In "Editor Options" > "World Map", and also in "New Map", you
choose between "Original", the map of the game, and "Realistic", the world seen from above. The realistic one is drawn the first time and kept
in `editor_mod_worldmap.jpg`, next to the program; to draw it again, for example after installing a mod, delete that file.

How smooth the camera is can be adjusted in the constants of `u_freecamera.pas`.

The look is shared: colors and panels in `u_overlay.pas`; buttons, check boxes, tabs, windows and messages in `u_theme.pas`; animations in `u_motion.pas`.

## Translating the editor

Each language is a `.po` file in `languages/`, which you can edit with [Poedit](https://poedit.net) or any text editor. To fix a text, change its `msgstr`. To add a language:

1. Copy `pt_BR.po` with the code of yours (`fr.po`) and, in its header, change `Language` and `X-Language-Name`, the name shown in the options.
2. Translate each `msgstr`. What is empty is shown in English.
3. Put the file in a `Languages` folder next to `editor_mod.exe` to try it: it appears in "Editor Options" > "Language", without building anything.

Things to keep as they are: `%d`, `%s` and the like, in the same order (a text with different ones is not used); `%undo%` and other
keys between `%`; the `~` of the tutorial cards; the spaces at the start and the end; and the `*` at the end of some texts. Most buttons have a fixed width, so keep them short.

`python languages/update.py` adds the new texts of the code to every `.po`, removes the ones no longer used and warns about what is missing or wrong.

For the language to come inside the program, add its file to `<Resources>` in `editor_mod.lpi`, as `LANG_FR`. In the code, every text of the interface is
written in English inside `Tr('...')` (`u_lang.pas`).

## For developers

- The logo and the icon are drawn by `logo.py`, which writes `editor_mod.ico` and `logo_layers.bin`.
- To design the windows in the Lazarus IDE, install the controls of `components/` first.

### Publishing a version

The editor tells about the versions on GitHub and installs them (`u_updates.pas`). For it to do so with a new one:

1. Raise the number in `editor_mod.lpi` and build.
2. Create the version `vX.Y.Z` on GitHub, with the same number, and a single `.zip` with `editor_mod.exe`, `GTAINTERFACE.dll`, `newton.dll` and
   `background.txd`, without folders. What you write in it is what people read in the notice.

### Internal differences from the Delphi version

- No "Report a problem", which sent the user name and the name of the PC unencrypted.
- No "Test!", which opened the game with the map loaded; "Texture Finder" is in its place.
- "Insert Object" is replaced by "Object Finder". The Insert key still asks for an ID.
- It closes normally, without killing processes.
- `Geometry.pas` is rewritten in pure Pascal; GLScene and `EliRT.obj` are no longer needed.
