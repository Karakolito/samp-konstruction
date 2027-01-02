{ Los textos del modo tutorial (u_tutorial). Al cambiar como funciona algo, hay que mirar aqui
  tambien, y al anadir un panel o un boton, darle los suyos.

  PAGES: las tarjetas. Las paginas de un tema van seguidas y en orden. Cada linea de text es una
         explicacion; lo que va antes de '~' sale en amarillo a la izquierda. %id% es la tecla de
         esa accion, con el id de HOTKEYS en u_hotkeys, la que tenga puesta la persona.
  TIPS:  lo que se lee al dejar el raton en un control. area es el titulo de su panel, o '' si vale
         en cualquiera; name, su texto, que con '*' al final solo tiene que empezar asi. En las
         barras y los campos, name es el texto que tienen al lado. Los que ya traen su ayuda
         (Hint) se quedan con ella. }
unit u_tutorialtext;

{$mode delphi}

interface

type
  TTopic = (tpNone, tpStart, tpBasics, tpSelected, tpSeveral, tpPrefab, tpMenu, tpOptions, tpControls, tpExport,
    tpMapInfo, tpCode, tpObjects, tpTextures, tpBrush, tpPath, tpDirection, tpPiece, tpCamera, tpAxes, tpWorldMap,
    tpGroups, tpNumbers, tpCar, tpInfo);

  TPage = record
    topic: TTopic;
    title, text: string;
  end;

  TTip = record
    area, name, text: string;
  end;

const
  PAGES: array[0..36] of TPage = {tr} (
    (topic: tpStart; title: 'Welcome'; text:
      'This card explains what you have open, and changes as you open other things. Leave the mouse on a button to read what it does.'#10 +
      'Continue Map~Goes on where you left it, with what was not saved.'#10 +
      'Load Map~Opens one of your maps, as it was last saved.'#10 +
      'New/Import Map~Starts an empty one, or reads the code of another map (.pwn or .txt).'),

    (topic: tpBasics; title: 'Moving around'; text:
      'Right mouse~Hold it to look around. With %forward% %left% %back% %right% you fly, faster and faster.'#10 +
      '%forward% %left% %back% %right%~On their own, they move slowly. Hold %look% to look as well.'#10 +
      'Wheel~Forward and back.'#10 +
      '%world_map%~The map of San Andreas: click a place to go there.'#10 +
      '%camera%~Speed, sensitivity and coordinates of the camera.'),
    (topic: tpBasics; title: 'Placing objects'; text:
      '%objects%~Object Finder. Double-click an object to place it in front of the camera.'#10 +
      '%brush%~Brush. Paints many at once: trees, rocks, rubbish...'#10 +
      '%path%~Path. Fences, lamps or trees along a line you mark.'#10 +
      '%undo%~Undoes the last thing you did. %redo% does it again.'),
    (topic: tpBasics; title: 'Working with them'; text:
      'Click~Selects an object, yours or of the game. Its options appear at the bottom right.'#10 +
      '2 clicks~Its information and its textures.'#10 +
      'Esc~Closes a panel, deselects or opens the menu.'#10 +
      'The box at the bottom left always shows the keys you can use at that moment.'),
    (topic: tpBasics; title: 'Saving your map'; text:
      '%save%~Saves the map, in the "Maps" folder of the game.'#10 +
      '%export%~Export Map: writes the code for your server.'#10 +
      'What you are doing is also kept apart when you close the editor: "Continue Map" brings it back. "Autosave", in "Editor Options", does it every few minutes too.'),

    (topic: tpSelected; title: 'Moving an object'; text:
      'Arrows~Drag one to move it in that direction. The squares move it in two at once.'#10 +
      'Rings~Turn it. The white one turns it the way you see it.'#10 +
      'Shift~While you drag: snaps to nearby objects, and turns 5 by 5 degrees.'#10 +
      'Ctrl~While you drag: ten times slower.'#10 +
      '%turn_left% / %turn_right%~Turns it 90 degrees.'),
    (topic: tpSelected; title: 'What you can do with it'; text:
      '%copy% / %paste%~Copies it, and pastes it in the same place: then move the copy.'#10 +
      '%delete%~Deletes it, also if it is of the game.'#10 +
      '%textures%~Changes its textures and colors, or writes a text on it.'#10 +
      '%hide%~Hides it while you work on what is behind. %unhide%, or the notice at the top, shows everything again.'#10 +
      '"Object options", at the bottom right, has all the rest. The icon with the axes opens its exact numbers.'),
    (topic: tpSelected; title: 'Selecting more'; text:
      'Shift+Drag~Adds everything you pass over.'#10 +
      'Shift+2 clicks~Adds all the objects of that type.'#10 +
      'Ctrl+Click~Adds one, or takes it out. If it has a group, all the group.'#10 +
      'Click again~In the same place, selects what is behind.'),

    (topic: tpSeveral; title: 'Several objects'; text:
      'Drag an axis~Moves or turns all of them together, around their center.'#10 +
      'Ctrl+Shift~While you drag a ring: each one turns in its own place.'#10 +
      'Shift+Drag~Outside the axes, adds more objects.'#10 +
      'What you choose in "Object options" is done to all of them.'),
    (topic: tpSeveral; title: 'Groups and prefabs'; text:
      '"Group these objects", in "Object options", joins them. Then each group is a ring on the right side of the view.'#10 +
      'Click a ring~Selects the group. Right-click goes to it, 2 clicks change its name and color.'#10 +
      'Ctrl+Click~On an object: selects its whole group.'#10 +
      'Create prefab~With a whole group selected: saves it to place it again, in this map or in another.'),

    (topic: tpPrefab; title: 'A prefab'; text:
      'It is made of several objects, but it is selected, moved, copied and deleted as one.'#10 +
      'Ctrl+Shift+Click~Selects only one of its pieces, to change it.'#10 +
      'Unpack prefab~Turns it into loose objects again.'#10 +
      'The textures are put only on the piece you clicked. The saved prefab does not change.'),

    (topic: tpMenu; title: 'Map Options'; text:
      'Save Map~Writes the map you are making. %save% does it at any time.'#10 +
      'Import~Adds the objects of a .pwn or .txt to the open map. "Import Paste" reads the code you have copied.'#10 +
      'Export Map~Writes the code for your server.'#10 +
      'Map Settings~Name, author and description. They go at the top of the code.'#10 +
      'Esc~Closes the menu.'),

    (topic: tpOptions; title: 'Editor Options'; text:
      'They only change how you see and work, never the map. They are kept for the next time.'#10 +
      'Screen~Full screen, to see more of the map. %full_screen% also changes it.'#10 +
      'Language~The one of the menus and of these cards.'#10 +
      'Loading~If it runs slowly, lower "Draw Distance".'#10 +
      'Light and effects~If it is too dark to work, turn off "Light of the game".'#10 +
      'Axes and ruler~The arrows to move objects, and the distances that appear while you move them.'#10 +
      'Autosave~How often your work is kept.'),

    (topic: tpControls; title: 'Controls'; text:
      'All the keys of the editor.'#10 +
      'Click a key~Then press the new one, alone or with Ctrl, Alt or Shift.'#10 +
      'Right-click~Puts back the one it had.'#10 +
      'The ones without a box, like the mouse, cannot be changed.'),

    (topic: tpExport; title: 'Export Map'; text:
      'Writes the code your server needs.'#10 +
      '.pwn~A filterscript ready to compile.'#10 +
      '.txt~Only the lines of the objects, to paste them in yours.'#10 +
      'CreateObject~The one of SA-MP. The two "Dynamic" ones need the streamer plugin, which allows many more objects.'#10 +
      'It does not save the map: do that with %save%, to go on with it another day.'),

    (topic: tpMapInfo; title: 'Map Settings'; text:
      'Who made the map and what it is. It is saved with the map and written at the top of the exported code.'#10 +
      'The author and the server are proposed again in your next map.'),

    (topic: tpCode; title: 'The code'; text:
      'What would be exported, as it is now.'#10 +
      'Rebuild~Writes it again after you change something.'#10 +
      'You can select it and copy it with Ctrl+C.'),

    (topic: tpObjects; title: 'Finding objects'; text:
      'Write a name or an ID. Click one to see it: drag the picture to turn it.'#10 +
      '2 clicks~Places it in front of the camera. With Ctrl, the finder stays open to place more.'#10 +
      'Shift~Hold it over a picture to see the object in the map, without placing it.'#10 +
      'Right-click~Keeps it in "Saved", or takes it out.'),
    (topic: tpObjects; title: 'The tabs'; text:
      'All objects~Every one of the game.'#10 +
      'Recent~The last ones you placed or selected.'#10 +
      'Saved~The ones you kept with the right button. They are the same in all your maps.'#10 +
      'Placed~What there is in this map. Click selects it, 2 clicks take the camera there.'#10 +
      'Prefabs~The groups you saved as one object.'),

    (topic: tpTextures; title: 'Finding textures'; text:
      'Write a part of the name. "Recent" and "Saved" keep the ones you use.'#10 +
      'Click~Shows where the texture is and which models use it.'#10 +
      '2 clicks~Puts it on the selected object. With nothing selected, copies its name.'#10 +
      'Right-click~Keeps it in "Saved", or takes it out.'#10 +
      'To change an object, select it first. It has to be one you placed.'),
    (topic: tpTextures; title: 'Material index'; text:
      'An object has several parts, and each one is an index. Choose here which one you change.'#10 +
      'Reset~Puts back its own texture. "Reset All" does it in all the parts.'#10 +
      'Invisible~Hides that part, and shows it again.'),
    (topic: tpTextures; title: 'Colors and text'; text:
      'Texture color~Paints the chosen part. "Opacity" makes it transparent.'#10 +
      'Text~What you write replaces the texture: for signs. {FF0000} inside the text changes its color.'#10 +
      'Copy / Paste~Takes all the textures, colors and texts of an object to others.'),

    (topic: tpBrush; title: 'Painting objects'; text:
      '1~"Add object..." and choose what to paint. You can add several.'#10 +
      '2~Click on the map to fill the circle, or drag to keep painting.'#10 +
      'Size~How big the circle is.'#10 +
      'Strength~How much of each amount is placed.'#10 +
      'Right mouse~Still moves the camera. %undo% undoes a whole stroke.'),
    (topic: tpBrush; title: 'Each object of the brush'; text:
      'Amount~How many go in a whole circle.'#10 +
      'Edit~Its textures, color, note and properties, before painting it.'#10 +
      'Group~Puts what you paint in a group, to select it again with one click.'#10 +
      'Saved brushes~Keeps the brush with a name, to use it in another map.'),

    (topic: tpPath; title: 'Marking a path'; text:
      '1~"Add object..." and choose the piece: a fence, a lamp...'#10 +
      '2~Click on the map to mark the points of the path. Drag one to move it.'#10 +
      'Shift+Click~The line to that point is straight. Without letting go, move it: the ruler guides it. On a straight line, moves the whole of it. On the first point, closes the path.'#10 +
      '3~In blue you see how it will be. "Create", or Enter, places it.'#10 +
      '%undo%~Takes out the last point.'),
    (topic: tpPath; title: 'The pieces'; text:
      'With several, they take turns: lamp, tree, lamp, tree...'#10 +
      'In a row~How many of that one before the next.'#10 +
      'Edit~Its textures, color, note and properties.'#10 +
      'Direction~Where it looks. The lamps can look at the road while each tree looks anywhere.'),
    (topic: tpPath; title: 'How they are placed'; text:
      'Joined~One right after another, for fences. "Gap" separates them.'#10 +
      'Distance~One every so many meters.'#10 +
      'Amount~So many in the whole path.'#10 +
      'To the side~Moves them away from the line. With "Both sides", there is another row across it: for the two sides of a road.'#10 +
      'Upwards~"Stacked" puts more rows on top. In "Rising", each piece is higher than the last.'#10 +
      'Paths in the map~The ones already made, to change them.'),

    (topic: tpDirection; title: 'Direction'; text:
      'Only for this piece. The others stay as they are.'#10 +
      'Along the path~Turns with it. "Turn" is added: 90 to look to one side.'#10 +
      'One direction~The same for all, whatever the path does.'#10 +
      'At a point~Click on the map where they have to look.'#10 +
      'Random~Each one its own way. "Shuffle" changes them all.'),

    (topic: tpPiece; title: 'Before placing it'; text:
      'What you change here goes in every copy that is placed from now on. What is already in the map does not change.'#10 +
      'Textures~Opens the Texture Finder to change this object. The same button brings you back.'#10 +
      'Note~A comment in the code of each one.'#10 +
      'Draw distance~From how far it is seen. 0 uses the one of the export.'),

    (topic: tpCamera; title: 'The camera'; text:
      'Go to~Write X, Y, Z and it flies there. Without Z, it uses the height of the ground.'#10 +
      'Movement~How fast it goes and how much it turns with the mouse.'),
    (topic: tpCamera; title: 'Raw positions'; text:
      'Places to use in your code, like the ones of /rs in the game: spawns, doors, parked vehicles...'#10 +
      'Character, Vehicle~Put one under the mouse. Click to leave it there.'#10 +
      '%turn_left% / %turn_right%~Turn it before leaving it.'#10 +
      'Copy all~The coordinates of all of them, ready to paste.'),

    (topic: tpAxes; title: 'Axes at an angle'; text:
      'For something that is not straight with the map, like a house on a diagonal street.'#10 +
      'Pick it in the view~Click on the edge of a wall or a curb, and the arrows follow it.'#10 +
      'The arrows, the rings, the turns of 90 degrees and the ruler use that angle, and new objects start with it.'#10 +
      '%axes%~Changes between these axes and the ones of the map.'),

    (topic: tpWorldMap; title: 'World Map'; text:
      'Click~Takes the camera there.'#10 +
      'Yellow circles~Where you have objects, and how many. Click one to go to them.'#10 +
      '%world_map%~Closes it.'),

    (topic: tpGroups; title: 'Groups'; text:
      'An object can be in several groups, and a group can be inside another.'#10 +
      'Click~Selects the group, and lets you change its name and color. With Ctrl, adds it to the selection.'#10 +
      '2 clicks~Takes the camera to it.'#10 +
      'Ungroup~Separates it. The objects stay in the map.'),

    (topic: tpNumbers; title: 'Exact numbers'; text:
      'Write the position or the rotation, and press Enter. Esc leaves it as it was.'#10 +
      'Nudge~Moves or turns the selection step by step. "Step" says how much.'#10 +
      'By camera~The same, but as you see it: left, right, forward and back.'#10 +
      'Move by~Adds those X, Y, Z to where it is.'),

    (topic: tpCar; title: 'Vehicle colors'; text:
      'The two colors of the vehicle, the same numbers as in SA-MP.'#10 +
      'Random~Lets the server choose it.'),

    (topic: tpInfo; title: 'Information and textures'; text:
      'What the object is and the textures it has.'#10 +
      'Click~On a texture: keeps it in "Recent", in the Texture Finder.'#10 +
      'Right-click~Keeps it in "Saved".'));

  TIPS: array[0..160] of TTip = {tr} (
    (area: 'view'; name: #$E2#$89#$A1'  Menu'; text:
      'Opens the menu: save, load or export the map, the options and the keys. Esc does the same'),
    (area: 'Menu'; name: 'Map Options'; text: 'Save, load, import or export the map'),
    (area: 'Menu'; name: 'Editor Options'; text: 'How the editor looks and works'),
    (area: 'Menu'; name: 'Controls'; text: 'All the keys, and how to change them'),
    (area: 'Menu'; name: 'Back'; text: 'Goes back to the first panel'),
    (area: 'Map Options'; name: 'Create Map...'; text: 'A new empty map: choose the place where you start'),
    (area: 'Map Options'; name: 'Load Map...'; text: 'Opens one of your saved maps'),
    (area: 'Map Options'; name: 'Save Map'; text: 'Writes your changes in the file of the map'),
    (area: 'Map Options'; name: 'Import Map...'; text: 'Adds the objects of a .pwn or .txt file to this map'),
    (area: 'Map Options'; name: 'Import Paste'; text: 'Adds the objects of the code you have copied, without a file'),
    (area: 'Map Options'; name: 'Export Map...'; text: 'Writes the code of the map for your server'),
    (area: 'Map Options'; name: 'Delete Map'; text: 'Empties the map you have open. The saved file is not deleted'),
    (area: 'Map Options'; name: 'Map Settings...'; text: 'Name, author, server, version and description of the map'),
    (area: 'Map Options'; name: 'Show Code'; text: 'The code of the map as it is now, to read or copy it'),
    (area: ''; name: 'Continue Map*'; text: 'Goes on where you left it, also with what was not saved'),
    (area: ''; name: 'Load Map'; text: 'Opens one of your saved maps'),
    (area: ''; name: 'New/Import Map'; text: 'Start an empty map, or bring one from its code'),
    (area: ''; name: 'New Map'; text: 'An empty map: choose the place where you start'),
    (area: ''; name: 'Import Map'; text: 'Reads the objects of a .pwn or .txt file'),
    (area: ''; name: 'Load collision models'; text:
      'Needed to see the collisions of the game map. It takes longer to load'),
    (area: 'Screen'; name: 'Full screen'; text: 'The editor takes the whole screen, over the taskbar'),
    (area: 'Loading'; name: 'Streamed'; text: 'The list of what is loaded now'),
    (area: 'Loading'; name: 'LOD Distance Factor*'; text:
      'When the far, simple models are changed for the good ones. Higher shows fewer simple ones'),
    (area: 'Loading'; name: 'Draw Distance*'; text: 'How far you see. Lower it if the editor runs slowly'),
    (area: 'Loading'; name: 'Stream*'; text:
      'How many objects are loaded at a time. Higher loads sooner, but may stutter'),
    (area: 'Loading'; name: 'Load Textures'; text: 'Without them everything is plain, and it loads faster'),
    (area: 'Loading'; name: 'Show All Lods'; text:
      'Shows the simple models too, the ones the game uses from far away'),
    (area: 'Loading'; name: 'CULL zones'; text: 'Shows the zones where the game hides things or changes the light'),
    (area: 'Water'; name: 'Water Color'; text: 'The color of the sea in the editor. It does not change the map'),
    (area: 'Water'; name: 'Water Transparency'; text: 'How much you see through the water'),
    (area: 'Water'; name: 'Water Speed'; text: 'How fast the waves move'),
    (area: 'Water'; name: 'Animated water'; text: 'The water moves'),
    (area: 'Water'; name: 'Solid water'; text: 'You cannot see through it'),
    (area: 'Light and effects'; name: 'Light of the game'; text:
      'The same light as in the game, for the weather and the hour below. Off, everything is clear to work'),
    (area: 'Light and effects'; name: 'Walls with Prelight Fix'; text:
      'Like that mod, which makes the walls 19353 to 19457 lighter. Turn it off if your game does not have it'),
    (area: 'Light and effects'; name: 'Faint parts, as in interiors'; text:
      'Shows the very transparent parts, like the light of a lamp, as the game does in interiors'),
    (area: 'Light and effects'; name: 'Weather'; text: 'The same number as SetWeather'),
    (area: 'Light and effects'; name: 'Hour'; text: 'The same number as SetWorldTime'),
    (area: 'Light and effects'; name: 'Particles animation'; text: 'Fire, smoke, water...'),
    (area: 'Light and effects'; name: 'Object animation'; text: 'Moves the objects that move in the game'),
    (area: 'Light and effects'; name: 'Lamps: glow and light around them'; text:
      'The lights of the lamps, as in the game. Most are on from 20 to 7: choose the hour above'),
    (area: 'Light and effects'; name: 'Correct Alpha mode*'; text:
      'Draws glass and fences in the right order. Slower'),
    (area: 'Light and effects'; name: 'Ambient Lighting'; text:
      'How clear everything is, when the light of the game is off'),
    (area: 'Light and effects'; name: 'No vertex lighting'; text: 'Without the shadows painted on the models'),
    (area: 'Light and effects'; name: 'Night Colors Mode'; text: 'The models with their colors of the night'),
    (area: 'Objects'; name: 'Notes'; text: 'Shows the note of each object floating over it'),
    (area: 'Objects'; name: 'Static objects'; text: 'Shows which ones have "Static Object"'),
    (area: 'Objects'; name: 'Group colors'; text: 'Paints each object with the color of its group'),
    (area: 'Objects'; name: 'Group names'; text:
      'The names next to the rings of the groups, on the right side of the view'),
    (area: 'Objects'; name: 'Near the mouse'; text: 'They appear when the mouse is near'),
    (area: 'Objects'; name: 'Hitbox'; text: 'The part of an object you crash into, in green'),
    (area: 'Objects'; name: 'Selected'; text: 'Only the one of what is selected'),
    (area: 'Objects'; name: 'Selected + hover'; text: 'Also the one under the mouse, in blue'),
    (area: 'Objects'; name: 'Show colls'; text:
      'The collisions of the map of the game. They have to be loaded: see the first panel'),
    (area: 'Objects'; name: 'Wireframe colls'; text: 'Only their lines'),
    (area: 'Axes and ruler'; name: 'Axis follows view'; text:
      'The arrows stay in the part of the object you are looking at, for big ones'),
    (area: 'Axes and ruler'; name: 'Ruler'; text: 'Distances and lines that help you to align'),
    (area: 'Axes and ruler'; name: 'While moving'; text: 'Only while you move or turn something'),
    (area: 'Axes and ruler'; name: 'Always'; text: 'Also when nothing moves'),
    (area: 'Axes and ruler'; name: 'Magnet of the ruler'; text: 'What you drag goes to those lines when it is near'),
    (area: 'Autosave'; name: 'Minutes*'; text: 'How often your work is kept, apart from the saved map'),
    (area: 'Autosave'; name: 'Off'; text: 'It is only kept when you close the editor'),
    (area: 'Updates'; name: 'Check now'; text: 'Asks GitHub if there is a new version'),
    (area: 'Updates'; name: 'See it...'; text: 'What is new, and the button to install it'),
    (area: 'Updates'; name: 'Look for updates*'; text:
      'It tells you when there is one. It sends nothing about you or your maps'),
    (area: 'Tutorial'; name: 'Tutorial mode'; text: 'These explanations. Turn it off when you do not need them'),
    (area: 'Tutorial'; name: 'Show all again'; text: 'The cards you closed with "Got it" appear again'),
    (area: 'Change the keys'; name: 'Reset all'; text: 'All the keys as they were at first'),
    (area: 'Object options'; name: 'Swap for another object'; text:
      'Choose another one in the finder: it takes the place and the rotation of this'),
    (area: 'Object options'; name: 'Add note'; text: 'A comment for you, that also goes in the code'),
    (area: 'Object options'; name: 'Edit note'; text: 'A comment for you, that also goes in the code'),
    (area: 'Object options'; name: 'Properties'; text: 'Settings that go in the code, like "Static Object"'),
    (area: 'Object options'; name: 'Reset rotation'; text: 'Leaves it straight, without moving it'),
    (area: 'Object options'; name: 'Group'; text: 'Select several objects to join them'),
    (area: 'Object options'; name: 'Group these objects'; text:
      'Joins them, to select them again with one click. They can still be changed one by one'),
    (area: 'Object options'; name: 'New subgroup*'; text:
      'Joins these apart, without taking them out of the big group'),
    (area: 'Object options'; name: 'Ungroup'; text: 'Separates the group. The objects stay'),
    (area: 'Object options'; name: 'Remove from*'; text: 'Takes this object out of the group'),
    (area: 'Object options'; name: 'Add to*'; text: 'Puts these objects in that group'),
    (area: 'Object options'; name: 'Create prefab'; text:
      'Saves the group as one object, to place it again in any map'),
    (area: 'Object options'; name: 'Unpack prefab'; text: 'Turns it into loose objects'),
    (area: 'Object'; name: 'ID'; text: 'The model. The arrows go to the one before and the next'),
    (area: 'Object'; name: 'Draw distance'; text: 'From how far it is seen. 0 uses the one of the export'),
    (area: 'Object'; name: 'Position'; text: 'X, Y, Z. Enter applies it'),
    (area: 'Object'; name: 'Rotation'; text: 'Degrees around X, Y and Z. Enter applies it'),
    (area: 'Object'; name: 'Reset'; text: 'Leaves it straight'),
    (area: 'Object'; name: 'Nudge'; text: 'Small steps, for what is selected'),
    (area: 'Object'; name: 'By camera'; text: 'Left, forward, back and right, as you see it now'),
    (area: 'Object'; name: 'Step'; text: 'How much each press moves or turns'),
    (area: 'Object'; name: 'Move by'; text: 'X, Y, Z to add to where it is'),
    (area: 'Object'; name: 'Apply'; text: 'Moves it that much'),
    (area: 'Path'; name: 'Clear'; text: 'Takes out all the points. What is already made stays'),
    (area: 'Path'; name: 'Add object*'; text: 'Choose a piece in the finder'),
    (area: 'Path'; name: 'Joined'; text: 'One right after another, by the size of each one: for fences'),
    (area: 'Path'; name: 'Distance'; text: 'One every so many meters'),
    (area: 'Path'; name: 'Amount'; text: 'So many in the whole path'),
    (area: 'Path'; name: 'Flat'; text: 'All the pieces on the line'),
    (area: 'Path'; name: 'Stacked'; text: 'More rows on top of the first one: for tall walls'),
    (area: 'Path'; name: 'Rising'; text: 'Each piece higher than the one before: for stairs'),
    (area: 'Path'; name: 'Smooth curve'; text: 'The line goes round the points'),
    (area: 'Path'; name: 'Straight'; text: 'The line has a corner in each point'),
    (area: 'Path'; name: 'Create'; text: 'Places what you see in blue. Enter does the same'),
    (area: 'Path'; name: 'Apply*'; text: 'Changes the path that was made for this one'),
    (area: 'Direction'; name: 'Along the path'; text: 'Turns with the path'),
    (area: 'Direction'; name: 'One direction'; text: 'The same angle for all of them'),
    (area: 'Direction'; name: 'At a point'; text: 'Then click on the map where they have to look'),
    (area: 'Direction'; name: 'Random'; text: 'A different angle for each one'),
    (area: 'Direction'; name: 'Shuffle'; text: 'Other random angles'),
    (area: 'Direction'; name: 'Turn*'; text: 'Degrees to add: 90 to look to one side'),
    (area: 'Direction'; name: 'Angle*'; text: 'Degrees, like the rotation of an object'),
    (area: 'Direction'; name: '-90'; text: 'Turns it a quarter'),
    (area: 'Direction'; name: '+90'; text: 'Turns it a quarter'),
    (area: 'Direction'; name: '-15'; text: 'A bit less'),
    (area: 'Direction'; name: '+15'; text: 'A bit more'),
    (area: 'Brush'; name: 'Add object*'; text: 'Choose what to paint in the finder'),
    (area: ''; name: 'Textures, colors and text'; text:
      'Opens the Texture Finder to change this object, before placing it'),
    (area: ''; name: 'Back to the brush'; text: 'Closes the textures. What you changed is kept'),
    (area: ''; name: 'Back to the path'; text: 'Closes the textures. What you changed is kept'),
    (area: 'Texture Finder'; name: 'Enlarge'; text: 'The chosen texture, bigger'),
    (area: 'Material index'; name: 'Reset'; text: 'Its own texture again, in this index'),
    (area: 'Material index'; name: 'Reset All'; text: 'Its own textures again, in all of them'),
    (area: 'Material index'; name: 'Invisible'; text: 'Hides this part of the object. Press it again to see it'),
    (area: 'Textures and colors'; name: 'Copy'; text: 'Copies all the textures, colors and texts of the object'),
    (area: 'Textures and colors'; name: 'Paste'; text: 'Puts what you copied on the selected objects'),
    (area: 'Color and text'; name: 'No color'; text: 'Leaves the texture as it is'),
    (area: 'Color and text'; name: 'Hex'; text: 'The color, as RRGGBB'),
    (area: 'Color and text'; name: 'Opacity'; text:
      'Less than 100% lets you see through it. Change it with the bar on its left'),
    (area: 'Color and text'; name: 'Image'; text:
      'The size of the picture the text is written in. Bigger is sharper, with smaller letters'),
    (area: 'Color and text'; name: 'Size'; text: 'The size of the letters'),
    (area: 'Camera'; name: 'Copy as SA-MP code'; text:
      'Copies this view as the two lines a script needs to put the camera here'),
    (area: 'Camera'; name: 'Go'; text: 'Takes the camera to those coordinates'),
    (area: 'Camera'; name: 'Go to'; text: 'X, Y, Z. Without Z it uses the height of the ground'),
    (area: 'Camera'; name: 'Reset'; text: 'The speeds as they were at first'),
    (area: 'Camera'; name: 'Character'; text: 'Puts a person under the mouse: click to leave it there'),
    (area: 'Camera'; name: 'Vehicle'; text: 'Puts the vehicle of the right under the mouse: click to leave it there'),
    (area: 'Camera'; name: 'Copy all'; text: 'Copies the coordinates of all of them'),
    (area: 'Axes'; name: 'Use these axes*'; text: 'On, the arrows and the new objects follow this angle. Off, the map'),
    (area: 'Axes'; name: 'Pick it in the view'; text: 'Then click on the edge of something straight: a wall, a curb'),
    (area: 'Axes'; name: 'Same angle as*'; text: 'Takes it from what you have selected'),
    (area: 'Map Settings'; name: 'Next'; text: 'Saves this and goes on to export the map'),
    (area: 'Map Settings'; name: 'Save'; text: 'Saves it with the map'),
    (area: 'Export Map'; name: '.pwn'; text: 'A filterscript, ready to compile'),
    (area: 'Export Map'; name: '.txt'; text: 'Only the lines of the objects, for your own script'),
    (area: 'Export Map'; name: 'CreateObject'; text:
      'The one of SA-MP. It works without plugins, but with fewer objects'),
    (area: 'Export Map'; name: 'CreateDynamicObject'; text: 'For the streamer plugin'),
    (area: 'Export Map'; name: 'CreateDynamicObjectEx'; text:
      'For the streamer plugin, with the distances at which it appears'),
    (area: 'Export Map'; name: 'Draw distance'; text:
      'From how far the objects are seen, if they do not have their own'),
    (area: 'Export Map'; name: 'Variable tag'; text: 'What goes before the name of the variable'),
    (area: 'Export Map'; name: 'Export...'; text: 'Choose where to write the file'),
    (area: 'Pawn Code'; name: 'Export .pwn'; text: 'Opens the window to write the file'),
    (area: 'Pawn Code'; name: 'Rebuild'; text: 'Writes the code again, after changing the map'),
    (area: 'Pawn Code'; name: 'Centered'; text: 'The coordinates counted from the center of the map'),
    (area: ''; name: 'Show colors'; text: 'Paints all the groups in the map with their color'),
    (area: ''; name: 'Ungroup'; text: 'Separates the group. The objects stay'),
    (area: ''; name: 'Go to'; text: 'Takes the camera there'),
    (area: ''; name: 'New group with the selection'; text: 'A group only for what is selected'),
    (area: ''; name: 'Number them in the order selected'; text: 'box becomes box1, box2, box3...'),
    (area: ''; name: 'Static Object'; text:
      'Always loaded by the streamer: for the main objects of the map. Not with CreateObject'),
    (area: 'Car Colors'; name: 'Random'; text: 'Lets the server choose it'),
    (area: ''; name: 'Interior Map'; text: 'It starts high in the sky, for a house or a shop inside'),
    (area: ''; name: '3D view'; text: 'The place as you will see it, instead of from above'));

implementation

end.
