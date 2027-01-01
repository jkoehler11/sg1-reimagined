# How it works

**A very early alpha.** Much of this has only been tried by the tests described below, and not yet played through by a person.

A remake of the cancelled Xbox game *Stargate SG-1: The Alliance* in Godot 4.8. It starts from what the
preservation project `stargate-alliance-decomp` can read out of the December 2005 build.

## Rules

- **The original stays the reference.** How something behaves is looked up in the decompilation project first. Changes to the game are made here, never there.

## Playing

```
./play.sh
```

The main menu is the original's: its map `MainMenu` runs behind it (the gate room, always seen from behind the desks of the control room, the gate, the iris, the people), with its frame,
places of the buttons and music. It offers the crystal cave (waves of Jaffa) and the campaign: the prologue and the tutorial at Stargate Command (`M00`; a setting can skip both) and all 21 missions (`M01A` to `M21D`), whose parts lead into each other.
The gate's water and burst are made anew, and the gate shuts when the map's script asks for it, which the original's code ignored.
E / Y uses things and drives, Space / A held for two seconds skips a scene (a ring shows how long is left), Esc / Start has the settings.

- **From the original:** maps, terrain, sky, models, animations, sounds, speech and subtitles, baked light, the objectives, triggers, doors, Jaffa and scenes
  as the map's own script has them, running speed, camera place, P90 magazine and damage, Jaffa health, staff bolt.
- **Movement:** the original's clips, each played as fast as its own feet go (`gaits.gd` measures them), one step running on into the next. Hips turn
  to the way somebody goes, feet stay put while the body turns, stand on slopes and are held while they bear weight (`body.gd`).
  A standing foot has one fixed place (`spot`); a swinging one comes to rest where the clip will put it down (`comes_down`), so it does not slide when it
  lands. The way of the steps (`askew`) changes as slowly as the poses do when another clip starts. `keep_hinges`: a knee opens to straight, not further;
  on the ground it goes with its foot, in the air a bent one folds the way the clip bends it (the clip's word alone turned knees at every landing, and
  the feet slid). The hips sink as soon as a
  planted leg is stretched past its soft reach, and a swinging foot aims inside that reach (`bend`). In the air the original's jump clips play,
  drawing the legs up and then holding them tucked, and the feet reach for the ground only on the way down. Stairs (up to
  `LEDGE`, 0.27 m) are taken at full pace and the body is seen to rise evenly. A higher step is one of its own: the lead foot goes
  onto the ledge first - it stands a sole's height over the top - and the body rises over it in a quarter of a second while the other foot comes up
  beside it (`stepup`), and he goes on as fast as he came. Nothing of the climb is read as slope: the uneven-ground easing starts clean on the ledge.
  When a clip or a foot changes state, a joint never jumps: it goes on as it moved and gets the difference within a tenth of a second
  (`soothe`, what other games call inertialization). Both hands go where the weapon itself says they go (`grip_of` gives them in the weapon's frame);
  a full run carries it in both hands (`carry_run`, `clasp_on`), a shot taken in the carry kicks the weapon rather than the arms, and the weapon stays
  shouldered while the sights are up and for 0.35 s (`SETTLE`) after the last round. The left hand is closed round a staff wherever along it the clip has it;
  the staff is cut every 2 cm to know how thick it is there and where its middle lies (`girth`, `shaft_at`), and the right hand turns until the shaft lies across it (`square_hand`);
  the right one keeps the fingers it aims with whatever the legs do (`firm_grip`; `TRIGGERS` for the index finger on a Zat), and `HOLDS` puts Daniel's left hand where the others have it on the P90;
  a staff is aimed up with the arms, not the back, and slopes and stairs ahead are no walls to it (`in_the_way`). Whoever has no steps of their own to
  the side or back (empty hands, a staff) borrows the P90's legs and keeps their arms. Nobody walks leaning back (`straighten`). Empty hands have nothing
  to raise: the left trigger only zooms then. In first person each weapon has hands of its own (`view.gd`).
- **The prologue before the tutorial** (`prologue.gd`, `figure.gd`): the original recorded an opening (`Speech/prologue_Final`, scenes 2, 8 and 9 of 11) that no map plays: Anubis takes another world, his First Prime has doubts, and SG-1 comes home under fire with O'Neill hurt, which is why the tutorial begins in the infirmary. The voices, the throne room (from `M20D`), the gate room, and the people are the original's; staging and cameras are ours, and so is space (`space.gd`): Anubis's mothership and the Ha'taks are built plate by plate after the show (`tools/fleet.py`), the Death Glider and the Al'kesh after the show too (`tools/craft.py`; without its files the original's fly), planet, moon and nebula are painted (`tools/planet.py`). The same space lies outside the windows of Thor's ship in mission 1 (`looks.gd`: `outside`) and round Jacob's at the end of mission 4 (`flight.gd`), there with the Earth, which is made from the photo of Apollo 17. Its music is the score the disc has for mission 20, Anubis's stronghold, which no map of the original plays; engines, fly-bys, explosions and the hall are the disc's sounds. Space or A skips one part at a time.
- **Mission 1, Replicator Attack** (`M01A`, `creature.gd`): the original names this mission but has no map for it. On its disc are single pieces of the ship, the Replicators, their queen, sounds and music; the ship's pictures are missing. The rooms, fights, objectives and surfaces are a design of our own (`tools/thors_ship.py`, `tools/asgard_rooms.py`, `tools/shipskin.py`), and the sounds and music are the disc's. It comes between the tutorial and Thor's message. The ship is built and lit as the show does it: black floors like mirrors, dark red walls in fine flutes with thin tubes of light, arches of metal tiles, domes with ribs. Each room is there for something: the hall with the platform of the beam, the stasis chamber with its pod under a blue window, the core in the west (a shaft with a column of golden light and discs round it), the hold in the east with cargo in rows, a gallery of glass, the engine room with four generators, where the queen has her nest, and the bridge with its throne and its great round window: some 900 m of way and 240 Replicators. What a staff or a Zat fires does nothing to them (`creature.gd`, `bolt.gd`), only bullets and blasts do, so in every mission with Replicators all four begin with a P90 (`replicators_here` in `main.gd`); so far this is the only one. These have new bodies of black blocks that hook into each other, and their queen a shell of steel plates after a picture of the show's (`tools/replicators.py`), on the disc's own bones and with its moves. A dead one falls apart into the very blocks it is built from, the queen as well (`rubble.gd`).
- **Mission 5, Reetou Infiltration** (`M05A`, `creature.gd`): made in the same way from the disc's pieces of the base, with rooms and objectives of our own. Reetou cannot be seen; O'Neill's torch shows them within 20 m, and only then a shot counts. A talk of our own (`INTRUDERS`, only read) leads there from mission 4.
- **Missions 4, 7, 10 and 12 to 21** (56 parts, `M04A` to `M21D`): the original's own maps, scripts, voices and music (`tools/exports.py`). `kinds.gd` says who belongs to which class of the original and with what
  weapon and moves; `devices.gd` holds what only these missions have (turrets, ships, panels to hack, writing to decipher, puzzles of buttons, force fields, explosives, card readers, the gate's dialling device, the Haaken's pods),
  `flyer.gd` gliders, Al'kesh and drones (the first two are drawn as `tools/craft.py` built them after the show, here and in the prologue), `turret.gd` staff cannons and M60s, `breakable.gd` what can be shot to pieces. `mission.gd` lets some zones answer only to one of the team, a car or one kind of shot, as the original does.
  The player is always O'Neill. Where the disc gives a mission to Teal'c, Carter or Jackson (`mission.hero()`), what waits for that one waits for him, and when a script moves its own player the two change places.
  Ships, gate dialling devices and cars that the original draws as animated figures are drawn as such (`main.animated()`), and a force field closes the walkway under it until it is off (`main.close_paths()`).
- **Missions 3, 6, 8, 9 and 11** (`M03A`, `M06A`, `M08A`, `M09A`, `M11A`): the disc has no maps for them. They are set in the world of the show, an Asgard ship, the Alpha Site, a besieged city, a camp of Jaffa and a Ha'tak,
  but story, rooms, fights and goals are of our own design (`tools/newmissions.py`, `tools/kit_list.py`); the pieces, people, sounds and music are the disc's. The Asgard surfaces are those drawn for mission 1.
  Mission 3, The Silent Ship (`tools/silent_ship.py`), is built with the same kit as Thor's ship in mission 1 (`tools/asgard_rooms.py`): bending corridors with windows onto a planet, a hall where the crew sleeps in pods of copper, a crossing with the ship drawn in light over its table, a generator over a shaft, an archive in tiers round a column of crystal, a gallery of glass and a bridge with a throne before a great round window (`tools/shipyard.py` makes such shapes, `tools/shipskin.py` the surfaces). From its windows one sees the ship from outside. The consoles there and in mission 1 are the show's (`tools/asgard_console.py`): a dark stand, a sheet of bronze that sweeps up to two points, and stones that shine where they are in use. The letters the show has on them are left out. Its lights come on when the generator runs. The talk before it, in which Thor asks for help, is written by us and only read (`WRITTEN` in `talk_scenes.gd`): nobody recorded it. After it SG-1 goes through the gate (`DEPART`, the last part of `briefing.gd`).
- **Thor's call for help** (`sos.gd`): the original's tutorial ends in the elevator, with O'Neill called to the gate room. What happens there is recorded (`Speech/tutorial_Final/tut_01_u`, `Speech/prologue_Final/Tutorial_01`) and played by no map: an airman reports that Replicators attack Thor's ship, O'Neill calls Carter and Daniel, and Dr. Fraiser forbids him to go. Here it leads into mission 1; the staging, the cameras and the Asgard's beam that takes them away are ours. O'Neill's last answer is missing from the recordings.
- **Mission 4** (`M04A`, `M04B`, `guide.gd`): the original names four aims in half an hour and leaves the rest to the player. Here each stretch has an aim that stays on the screen, the Jaffa who have to fall are marked in red, and the Humvee that is to be protected in green. The map's own script goes on unchanged.
- **Jacob's ship** (`TELTAK`, `flight.gd`): the original plays this talk in the dark. Here the ship is seen in the storm, it takes off, the days go by outside in hyperspace, General Hammond appears on a screen, and it comes to Earth. The ship and the lines are the disc's.
- **The gate room before mission 2** (`briefing.gd`, `thor.gd`): the original goes straight from the tutorial to another planet, because mission 1 was cut and its message from Thor is never heard. Its recordings are on the disc (`Speech/M01int_Final`, `Speech/M02brief_Final`), used by no map, so here they are played where the tutorial leads: Thor's message, the plan an hour later, and the way through the gate. The staging and the cameras are ours. Lines about things that happened in the cut mission are left out. Space or A skips one of the three parts at a time.
- **Loading screen** (`loading.gd`): the gate is dialled as far as a map is read, and its water forms when the map is there. Threads read files, pictures and people
  meanwhile (`main.fetch`), so it moves; `main.step` gives it a frame between the rest. Its music is one of six quiet pieces of the original
  (`content/menu/loading*`, from `tools/export_menu.py`), never the same twice in a row; sound effects are off while it is up. Choose a Part has an entry that shows it without loading.
  Tests: `SG1_LOADING=1` (or `pictures`) with any map, `SG1_TITLE=M02A SG1_SAMPLE=1` for the entry in the list, `SG1_TUNE=loading3` for one of the pieces.
- **Transport rings** (`rings.gd`), after stills and clips of the series: five ribbed rings shoot out one after the other, light climbs through the gaps, blazes, and leaves whoever came standing there.
  Where the map has a ring platform they rise out of it, elsewhere they fall from above; in the original they always fall in mission 2. To look at them: `SG1_MAP=M02B SG1_RINGS=1 ./play.sh`. Tests: the same with `run-test.sh`, `above` or `time` for 1 (`rings_test.gd`).
- **Captions:** who speaks, with a picture, a colour and bars that move with the voice; two lines at a time, four sizes (`screen.gd`, `SG1_WORDS=1` shows them all).
- **Faces:** mouths, brows and head nods of some 600 lines from the original's lip-sync files (`tools/export_faces.py`, `face.gd`); a line without curves
  moves the jaw as loud as it is. Blinking, glances and who looks at whom are mine. Every head has 23 shapes for this: mouths, brows, lids, strain in a fight.
- **Music, from the original:** bars that follow each other without a gap (`music.gd`), calm or fight as the map's script asks (no score has pieces for the third mood, "tense": who asks for it hears the calm ones); `tools/export_music.py`
  writes them (326 MB for mission 2). The crystal cave has none in the original either.
- **Not from the original:** how Jaffa and squad decide in a fight, the rate of fire, what pickups give, how the vehicles drive and what their guns do (the team fires them; while O'Neill holds the trigger they follow his eyes), the screen display, the
  terrain's brightness. The mission was written for Teal'c as the player; here it is O'Neill.

**Graphics.** Pictures are enlarged four times by an AI upscaler (Real-ESRGAN), and every surface has a bump map: the game's own where there is one,
else made from the picture, which is a guess. On top of the baked light there are lamps with shadows, a torch, contact shadows, bounced light,
reflections, fog, glow and anti-aliasing. The shapes are the original's, made finer: edges of buildings, vehicles and weapons are rounded and worn (`tools/edges.py`), rocks and people are
rounder. All twelve people have new heads (`tools/newhead.py`): a hundred scanned heads of the ICT FaceKit, mixed until eyes, nose, mouth and chin lie where
`tools/shape.py` wants them and the rest follows the sculpture of the original, with real lips, teeth and lids; skin from a scan, in the colour of each
person (`tools/newskin.py`); hair that grows from a hairline in some nine thousand locks (`tools/groom.py`). [CREDITS.md](CREDITS.md) says where the scans come from.
Armour, vests and boots are painted anew along the lines of the original, traced by hand: steel with rolled edges, scales and mail (`tools/plate.py`); bound flaps, webbing, laces, leather (`tools/kit.py`). Any shape of screen works: a wider one shows more at the sides.
Esc has the settings (window or full screen, resolution up to 4K, upscaling, dynamic resolution, textures up to 4K); they are kept. Measured on a Radeon RX 6600
at 2560x1440 without dynamic resolution (26 December 2026): 14 to 21 ms a frame on High in parts 1 and 2, 24 to 26 ms on Ultra in a fight with twelve Jaffa. All
hair and faces together are 1 ms of that: beyond 4.5 m and for shadows the hair is a lighter mesh. 3840x2160 has not been measured since the new ground.

**Photo mode** (`photo.gd`): P, the back button of a controller, or the pause menu. The game stands still, the camera flies free (20 m, not through walls);
focus, filters, borders, up to 4K. Pictures go to the `Alliance Reimagined` folder in your pictures folder. `SG1_PHOTO=1` tests it.

**Mini-map** (`minimap.gd`): the ground one can walk on, squad green, alerted enemies red, vehicles yellow, the objective as a diamond. M / RB shows more of it.

**Health** (`team.gd`): bottom right, O'Neill's own and the squad stacked above it, each with picture, name and bar. The original's border round them is a setting (Game, "Frames around the team"). `SG1_MOVES=1 SG1_ONLY=hud SG1_FRAMES=both` takes every second picture without it.

**A lost mission** (`lost.gd`): when O'Neill or one of his team dies, the mission has failed, as in the original: from the last checkpoint, this part again, or the main menu. The team stands more than he does and heals out of a fight, and a medkit also helps whoever is near (`tools/medkit.py` makes the kit). The tutorial and the survival map have no such end. `SG1_OVER=player` (or `carter`, `tealc` ...) tests it (`over_test.gd`).

**Bosses** (`boss.gd`): name and health at the top of the screen, under the compass, as long as one of them fights and is near; what the last hits took stays pale for a moment. The Replicator queen, the Haaken Leader, the First Prime, Graham Coulder, Jaffa captains, Super Soldiers and the Al'kesh have it (`boss` in `kinds.gd`), two at once at most. `SG1_MAP=M01A SG1_BOSS=QueenComes` wounds the one that event brings and compares the bar with the health (`boss_test.gd`).

**Orders** (`main.gd`, `pawn.gd`): G / LB fires at a target, T (or G / LB held) sends the team into cover (only whom O'Neill looks at, if anybody) and calls it back. An F or C beside the name shows the order. Cover is one of the map's own places (`CoverInfo`) or whatever near them stands between them and the enemy; beyond 25 m from O'Neill they come along. `SG1_MOVES=1 SG1_ONLY=orders` tests it with the real keys.

**Tests of a mission's own script:** `SG1_SAYS=m02_22_i_oneill,...` plays these talks of the map with what is said around them (`SG1_SAYS=-` only listens), `SG1_CALLS=1` lets in those whose death calls others and tells who came. `SG1_RIDE=guns` (on `M02A` or `M02D`) puts Jaffa round the vehicle and tells what its guns do, `SG1_RIDE=seats` photographs who sits in it (`riders.gd`), `SG1_RIDE=out` gets out while it still moves and tells what each picture costs then.

**Tests that walk:** `SG1_ROUTE=1` (`route_test.gd`) goes through a part as a player has to, `SG1_FROM` only its way out; `SG1_PAST="Objective;x,y,z"` puts the walker behind a place where only the test gets stuck (the ruin in part 2). `SG1_HILLS=spots.json` (`hills_test.gd`) takes pictures and frame times at given places; `SG1_PERF=1` measures, with `SG1_FIGHT=1` a fight.

After the pictures changed: `prototype/pack-pictures.sh`, which packs them for the graphics card.

**The content** (textures, models, maps, sounds, speech and music) is on the branch `textures`, in Git LFS. `content/` is a repository of its own on that branch, so that
the other folders of the project can share it. Not in it is what the tools fetch or pack again: see `content/.gitignore`. After changing something: `git -C content add . && git -C content commit && git -C content push`.

To make the content anew, from your own copy of the 2005 game:

```
.venv/bin/python tools/build.py --game GAME_DIR --estimate       # how long each level of textures takes on this computer, and how much disk it needs
.venv/bin/python tools/build.py --game GAME_DIR --level high     # quick, high or full; the same again goes on where it stopped
.venv/bin/python tools/build.py --missions 7,12                  # only these beside the start (prologue, tutorial, missions 1, 2 and 5, Crystal Cave), or these as well
.venv/bin/python tools/build.py --list                           # what would run now
```

`build.py` is the order in which the tools run, with what each needs; the tools explain themselves at their heads. It writes down a fingerprint of every finished step in
`content/build.json` and only runs what a change of a tool or a level asks for. Logs are in `content/build/`. When all is packed it removes the source pictures of the maps (`--keep` leaves them).
The game itself builds nothing. For a mission that is not there it closes and opens the setup (`prototype/setup.gd`), which told it where it is (`SG1_OPENER`).
What the tools read of the decompilation project is in `decomp/`.

**The setup that players download** is in `installer/`: a window in Rust, Tauri and Vue 3 that takes the archive of 2005 (.7z or .zip) or a folder, puts the code, engine and tools in place, and runs `build.py`.
The shortcuts open it too, with Play first, so it keeps a copy of itself in the game's folder (`payload.rs`, `keep`). To play, it turns into the game.
Uninstall (`remove.rs`) takes away by name what the setup and the build put there, and leaves everything else in the folder; a new file at the top of the game's folder has to be added to its list.
`installer/build.sh ./package.sh 0.2.0 out` makes the AppImage, the .deb and the .exe in a container (Docker). `installer/build.sh npm run build` and then any web server on `installer/dist` shows the screens in a browser,
where `src/pretend.ts` answers for the tools: `?at=folders`, `quality`, `build`, `failed`, `done`, `ready` or `remove`. `installer/build.sh cargo test --manifest-path src-tauri/Cargo.toml` runs its tests.
Its pictures are taken in the game by `installer/shots.sh`.

**RecompLauncher** reads `installer/recomplauncher.json`, which lies in the AppImage and in the `windows-x64.zip` (`package.sh` puts it there). With it the launcher asks for the copy of 2005, starts the setup without its window
(`--prepare`, `installer/src-tauri/src/launcher.rs`) and then the game (`--play`). All of it stays in the launcher's folder for the game, also settings and progress (`SG1_SAVES`). The file has to fit
their [schema](https://recomplauncher.com/schema/recomplauncher.json). A folder built with the window has a file of its own (`tools/package.py`), so it can be added to the launcher under Settings, Bring Your Games.

How the heads differ from each other is in `assets/likeness.npz` and `assets/measures.json`: numbers that `tools/likeness.py` read off pictures. Files of the same names in `content/` go before them.
The captions of what the original recorded without a text are made on your own computer: `tools/hear.py` loads a speech recogniser and listens to the recordings. Names can come out wrong;
`content/words.json`, `{recording: words}`, corrects them.
The pictures beside the captions and those of the gate for the loading screen are taken by the game itself at its first start, when they are missing (`own_pictures.gd`); `SG1_OWN=1 SG1_TITLE=M00` tests that.
`prototype/icons.sh` takes the first ones anew, and `SG1_MAP=MainMenu SG1_GATE_PICTURES=1 prototype/run-test.sh DIR` those of the gate. `SG1_IRIS=1 SG1_TITLE=M00` films the iris of the menu.

The second needs `realesrgan-ncnn-vulkan` in `engine/upscaler` and takes a few minutes. It keeps pictures that are there. `--processor 8` does the same without the graphics card (`pip install ncnn`, about four
minutes for a 1024 x 1024 picture), `--plain` only enlarges and leaves a list of what to redo.

It needs the Godot binary in `engine/` and the exported files in `content/`. Sounds are the WAV files of `sound-export.py`, turned into plain PCM with
FFmpeg. `prototype/run-test.sh DIR` plays by itself off the screen and leaves pictures.

## Exporting a map

```
.venv/bin/python tools/export_level.py --decomp ~/sg1/wt-lineage --dump GAME_DIR --map DM-Subterranean --out content
```

writes `content/DM-Subterranean/`. `tools/export_character.py` does the same for a model with chosen animations.

| file | what |
|---|---|
| `level.gltf`, `level.bin`, `textures/` | the placed meshes, the movers and the map's own walls, with their base textures |
| `actors.json` | every actor with its class, place and properties: lights, triggers, starts, pickups, script actions |

One unit of the game is one Unreal unit (a centimetre); glTF has metres, so the numbers there are a hundredth.

`tools/preview.py` draws pictures of an exported map from its player starts, to check it without Unreal (`.venv/bin/python`, needs numpy and Pillow).

## Scanned surfaces and plants

Once, after the export (about 140 MB, needs the internet):

```sh
.venv/bin/python tools/fetch_free.py      # scans from Poly Haven (polyhaven.com), CC0: free for any use
prototype/bake-free.sh           # packs them for the graphics card
.venv/bin/python tools/trees.py  # palms, their leaves and the tall trees of the hills: content/palms.glb, palm_leaf.png, free/canopy.glb
.venv/bin/python tools/ground.py M02A M02B M02C M02D    # hills worn by rain, and what grows on them (woods.json); the walking net follows by itself
```

For textures at 4K, once more in 4096 (plants with small leaves in 2048; several hundred MB):

```sh
.venv/bin/python tools/fetch_free.py --fine && prototype/pack-pictures.sh
```

`tools/ground.py` leaves everything that can be reached on foot or by car almost as it was, so that the missions play the same.

After it, `.venv/bin/python tools/rocks.py M02A M02B M02C M02D`: `tools/boulders.py` breaks the big stones into layers, blocks and cracks (`rocks.glb`). The game still
walks on the original's shape, so within reach what is seen stays within 11 cm of it.

`prototype/scans.gd` says which scan goes on which of the original's pictures (`RULES`); `prototype/plants.gd` grows the grass, the plants and the
trees on the hills. Without the scans the game runs as before, with the enlarged pictures only. How much grows depends on the graphics level.

## Testing

`prototype/check.sh` parses every script. `prototype/run-test.sh DIR` plays by itself off the screen and leaves pictures; `SG1_MAP` chooses the map.
On the mission maps the tester jumps from trigger to trigger (`SG1_ORDER`), it does not walk the way. `SG1_FIGHT`, `SG1_DIE`, `SG1_LOOK`, `SG1_TITLE` test one thing each.

## State (2027-01-01)

- All four parts of mission 2 complete every objective in the scripted run and lead to the next.
- All 21 missions are there. Not every one has been played from start to end by a person.
- A whole build on Windows has not been run to its end yet.
- At 2560x1440 on High, without dynamic resolution, on a Radeon RX 6600 (`SG1_PERF=1`, mean of all views): `M02A` 14.7 ms a frame, `M02B` 16.0 ms, about 1.5 GB of its memory.
- All pictures of a map at 4096 need up to 5.6 GB, too much for a card with 8 GB beside a desktop: the tutorial went from 17 to 144 ms a frame. So a map reads them at 1024 or 2048 and then, still behind the loading screen, `Looks.sharpen` raises those that gain most while the card has room (`Pictures.room`, `KEEP` MB stay free). The log says how many got which size.
- A few places cannot be walked to by the squad's path finding (`prototype/islands.gd` lists them).
- Controllers are mostly tested with made-up events (`SG1_PAD=1`).

### Checking how people walk

`SG1_GYM=player,carter,jaffa` (with the test runner) sends people round a stage with a floor, a ramp and stairs, and prints for every pace how far
a standing foot slips, whether soles sink into the ground, and whether a joint jumps. `SG1_FILM=1` keeps every picture, `SG1_TRACE=1` lists each jump.

`SG1_KEYS="crouch,forward crouch"` runs only those keys of the player on the stage. `SG1_FIRES=Emitter47,Emitter52` with a map takes close pictures of
its fires. The fires themselves (`prototype/fire.gd`) are worked out in a shader, no pictures: one stands wherever the map has a `GEN_fire_*` effect.
O'Neill walks at 2.2 m/s and runs (6 m/s) while Shift is held, or from a press on the left stick until he stops. In tests he runs by himself and walks with the action `walk`.
The player creeps at 2 m/s; the original's 3 m/s is twice what its own steps cover.

### Checking bodies, people and clipping

With the test runner: `SG1_FALLS=1` shoots people in several ways, films the falls and prints how the joints bent; `SG1_PEOPLE=1` (or names, also `queen`, `replicator` and `reetou`, from every side and in each move; `SG1_TALK=1` adds an open mouth, a round one and shut eyes)
photographs everybody in a plain room; `SG1_PORTRAITS=1` does it on the map; `SG1_CLIP=1` walks about and counts what goes through what;
`SG1_MAP=M11A SG1_DOORS=1` tries to squeeze past every closed door of a map (`door_test.gd`) and says where that works. In the disc's own maps it also names things that move but are no doors, and doors that stand open from the start.

`SG1_TITLE=1 SG1_MISSIONS=3,8` shows the menu as if only these missions were built beside the start (`chosen.gd`). `SG1_MAP=M07A SG1_CLOSE=5` closes the game five seconds after the map is there (`close_test.gd`) and names what nothing would free; `SG1_NEXT=M02A,M02B` goes through these maps first
and says how much memory each takes. `SG1_EARLY=1` closes the window while the map is still read.

`SG1_MAP=M01A SG1_SWARM=1` (or `M05A`) sets O'Neill before the creatures of mission 1 or 5 and lets him aim and fire (`swarm_test.gd`): who falls, and what it costs the team; with `SG1_ONLY=bolts` on `M01A` what a staff, a Zat and a bullet each do to a Replicator, with `SG1_ONLY=queen` how long the queen stands his fire;
`SG1_MAP=PROLOGUE` plays the scenes with Anubis and `SG1_MAP=HOMECOMING` SG-1's return (the variables of the next one hold there too, and `SG1_LATE=3` takes one more picture of each shot three seconds later, `SG1_LATE=3,5` two, `SG1_SHIPS=1` instead photographs every ship and the planet from near and says what each view costs (`ships_test.gd`; `SG1_SHIPS=flagship,world` only those), and `SG1_HOLD=key` or `pad` holds the real key to skip: too short first, then long enough; `SG1_HAND=oneill` films his right hand from three sides);
`SG1_RECORD=1` keeps what is to be heard in such a scene as `voice.wav`, `effects.wav` and `music.wav`. `SG1_MAP=SOS` plays the scene between the tutorial and mission 1; `SG1_MAP=DEPART` the way through the gate before mission 3; `SG1_MAP=BRIEFING` plays the gate room scene (`tools/briefing.py --parts` cuts one line out of a longer recording; `SG1_SKIPS=1,2` skips those parts, `SG1_LINE=5` begins each talk at that line, `SG1_CHAIN=1` goes on into mission 2);
`SG1_MAP=` `VISIONS`, `SHIFU`, `AWAKE`, `TELTAK`, `INTRUDERS`, `SIGHT`, `FORKHEB`, `KHEB`, `JONAS`, `AUTOPILOT`, `ANOTHER`, `MESSAGE`, `CAUTION`, `TARTARUS`, `AMULET`, `FINALE`, `FAREWELL` and `CODA` play the talks between the missions and the end (`talks.gd`, who stands where is in `talk_scenes.gd`; what Daniel sees in `VISIONS` is `vision.gd`, O'Neill's apple `apple.gd`), with the same variables, and `SG1_FROM=12` begins each part at that line;
`SG1_TUTOR=1` on `M00` plays the tutorial (`SG1_BRIG=1` also shoots the wrong people, `SG1_EARLY=1` opens the first door unasked and is away behind the menu at the range, `SG1_TUTOR=look` only looks and measures);
`SG1_PLAIN=1` shows the people without `content/people`. `SG1_DEMO=start` (or an actor's name) with `SG1_LONG=seconds` plays by itself, for films.

### Moving, seeing, hitting, driving

Weapons (`arsenal.gd`): O'Neill starts with the P90 and a pistol; the staff, the Zat and the SPAS-12 are picked up, one of each kind, from the dead or from the
map's own places. They stay from part to part of a mission, and each new mission begins with the P90 and the pistol again. D-pad left and right (Z and X, 1 to 5) go through them. Pistol and shotgun damage and the staff's charge are my own numbers.
The Zat (`tools/zat.py` makes it from the original's first-person model, animation `fold`) opens to be used and closes when it is only carried. As in the
original its first hit stuns for 60 s (`pawn.zapped`) and a second one kills; any weapon can kill a stunned man, whose limbs (`limb.gd`) take the shots.
A wave counts as beaten when everybody left lies stunned. A hit on a dead body makes it vanish (`pawn.vanish`); its weapon stays.
The menu's gate dials for `gate.DIAL` seconds; its script waits `LONGER` than the original's so that it opens after the last chevron. Start tests through `prototype/guard.sh`, which keeps them away from virtual machines and low memory. Tests: `SG1_ARMS=1` tries every weapon, `SG1_BOXES=10|11` measures feet and knees at the cave's chests, `SG1_SHOW=1` is for films.

Out of a fight the body turns to where it runs and the camera is free; with the weapon up it faces the aim, goes slower (4.2 m/s, zoomed 3) and the hips
turn with the steps. V or the right stick changes to his own eyes: the same body, without head and cap. `main.stuff_at(hit)` says what was hit (stone,
metal, earth, wood, glass, cloth), `effects.impact` shows and sounds it. Trap: a CPUParticles3D emits from the place it has when it joins the tree, so set
`position` before `add_child`. `car.gd` turns and steers bones called `Wheel_*`; `way_out` finds room for a person beside the vehicle.
`screen.gd` draws everything on the screen; Tab or D-pad down shows the objective again.

Who only stands: `SG1_SWAY=oneill:none,grey:p90` (`sway_test.gd`) says how many millimetres hips, head and hands move; `SG1_SWAY=watch` measures everybody in a scene such as `BRIEFING`, and `SG1_ROCK=1` leaves the original's rocking in, to compare.

Every character with every weapon: `SG1_SWEEP=player:none,player:staff,jaffa:staff` (`sweep_test.gd`), with `SG1_NEAR=1` for the hands or `SG1_NEAR=all` for a photo strip of each pose; `SG1_SWEEP=film:spas12` films a shot and loading.
Test: `SG1_MOVES=1 SG1_ONLY=run,aim,shots,close,first,hud,car,out,show` with a mission map; every picture is kept as `g*.jpg`.

## Sound, jumping, aiming and the gate

- **Jaffa voices:** the original recorded a light, a medium and a heavy one (`lija_`, `meja_`, `heja_` in `jaffasounds`). Heavy and medium Jaffa keep theirs; light ones, who are nearly all in
  mission 2, get any of the three, which the original does not do. `main.cry` plays every cry of a voice before one comes again, and `main.shout` lets one call for all who see somebody at the same moment.
- **Loudness:** `export_sounds.py` measures every recording into `content/loudness.json`; `main.evened` brings them all to one level, and `say(name, at, volume, ...)`
  is against that. Trap: an `AudioStreamPlayer3D` plays whatever is nearer than `unit_size` at up to `max_db` (+3), however low its volume is; `say` sets `max_db`.
  Buses: Voice, Effects (steps back while somebody speaks), Music; a limiter on the whole.
- **Voices:** a line waits behind the pause menu, and a trigger entered during a scene fires after it. `main.bark` is the team's battle chatter.
- **Vehicles:** `car.hum` runs the original's engine loops, one for each gear.
- **Jumps:** `body.in_the_air`, `air_foot` and the spring `dip`: no clip, the legs are placed. The fall is faster than the original's (17 m/s2 for 9.5) and the
  jump 1.1 m high; an edge up to 0.5 m above the feet is climbed in the air, so nothing got out of reach.
- **Aim:** `body.level_barrel` turns the chest until the barrel points at `aim_at`; the player's is what the crosshair hits.
- **Tests:** `SG1_MOVES=1 SG1_ONLY=jump,line` (heights; degrees the barrel is off), `SG1_TITLE=MAP SG1_MENU=1` (the menu's movement),
  `SG1_TITLE=MAP SG1_GATE=front|side` (the gate opens and shuts).

- The music steps back while someone speaks (a compressor on the Music bus that listens to Voice). `SG1_STEMS=38` keeps each bus as a file after 38 seconds.
- Before a gap that the normal jump would fall into, `leap()` in `player.gd` makes the original's longer jump. `SG1_MOVES=1 SG1_ONLY=gaps` compares both on a map.
- The team keeps out of the line between the camera and the player, and whoever is still in it fades; tests print `piece view`.
- The burst follows stills of the series: a blunt column half as wide as the gate, grey-blue creased water, no whirl behind the gate (that is the film's). Before it `dial()` in `gate.gd` turns the ring and clamps and lights seven chevrons, with the original's lit texture and sounds; the menu starts it so that it ends as the map's script opens the gate. `SG1_GATE=side` films it from beside the ramp.
- Behind the menu, two scenes with ships of the prologue (`menu_ships.gd`, 75 seconds each) come between the places in the gate room, in an order of chance; `SG1_SKIES=1 SG1_TITLE=M00` photographs them (`2` only the second, `3` one picture of each, and what comes after).
- The menu shows five places in the gate room (`VIEWS` in `title.gd`), the original's own, turned to the gate; it holds still while the gate dials and bursts, and a setting keeps it in the control room.
