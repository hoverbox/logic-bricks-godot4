# Logic Bricks changelog

After updating, close any add-on scripts open in the Script editor and restart
the project (or use Project > Tools > Reload Logic Bricks). Then update the
generated code: the editor offers **Update All Scripts** the first time it
starts with a new version, and it is also in **Options**. **Options > Find
Outdated Scripts** lists the scripts that still need it.

## Unreleased - Brick packs

- **New action: Joystick Look** (Actions > Motion). The controller version of
  Mouse Look: turns objects with the right or left stick (or four Input Map
  actions), with the same targets, invert, limits and rotation axis options.
  Speed is in degrees per second, with a deadzone and response curve. Put it
  on the same Always trigger as Mouse Look to support mouse and controller.
- **New action: Melee Hitbox** (Actions > Physics, 3D and 2D). A sword
  swing, punch or bite in one brick: turns a hitbox Area3D/Area2D on for
  Active Time, shows an optional node (the sword mesh) while it is on, and
  sends Signal Name with a Value (such as damage) to everything it touches in
  Hit Group, once per swing. This node is the sender, so Knockback (Signal
  Sender) pushes enemies away from the attacker. Replaces the old recipe of
  Collision (Enable Monitoring) + Visibility + Timer + a second script with a
  Collision trigger on the sword.
- **Compare Variable: Just Became True.** Fires only on the frame the
  comparison turns true (health drops to 0), instead of every frame while it
  is true. Use it for things that should happen once, such as dropping loot.
- **Smooth Follow Camera: Room Group.** A Zelda/Metroid-style room camera.
  Put an Area3D with a box shape over each room's floor in a group; the camera
  follows the player but never shows past the edges of the room the player
  is in, and slides to the next room when the player walks in. Rooms smaller
  than the view are centred. Runs through `runtime/camera_rooms.gd`.
- **Dialog: Send Signal At Start.** Sent when a conversation starts, so the
  player can be switched to a Talking state (and back with Send Signal At
  End) and can't walk away mid-conversation.
- **Edit Object projectiles fly the way the Spawn Point faces.** Put the
  spawn point on the part that turns (the character's mesh) and arrows go
  where the character looks. Before, they always flew along the forward axis
  of the node with the bricks, which never turns in a Look At Input setup.
- **Projectiles hit what they bump into.** Touching the collision shape of
  something in Hit Group is a hit, whatever its height. Before, only the
  distance between origins counted, so an arrow flying at chest height could
  pass through an enemy whose origin is at its feet.
- **Edit Object projectiles: Return To Thrower** (boomerang). The
  projectile flies back to the node that threw it and disappears when caught.
  It never hits the thrower, hits each thing once per throw, follows a moving
  thrower and flies back over walls so it can't get stuck.
  - **Return When True** (optional bool variable): it comes back as soon as
    the variable is true (throw, then press a button that sets it). While
    waiting, hits don't turn it back, a straight-flying one stops at a wall
    and waits, and a physics one keeps bouncing and rolling. The variable is
    set to false on each throw and on the catch.
  - Without a variable it comes back on its first hit or at a wall.
  - **Return After Distance** (off by default) + Return Distance: also turn
    back by itself at that distance.
  - **Return Speed**: how fast it flies home.
  - Works for physics objects too (Speed 0 and a Velocity, e.g. a thrown
    RigidBody3D): physics moves it out, and when it's called back its physics
    freezes and it flies home. Also recalls dropped objects (traps, turrets).
- **Parent (3D): carrying.** Put the Parent action on the apple, pot or box
  itself. Set Parent has **Snap To Parent** (sit exactly on a HoldPoint,
  facing its way) and **Hold Still** (physics and collisions off while
  held, so it rides along and doesn't push the player). Remove Parent has a
  **Throw Velocity** (X/Y/Z relative to the way the holder faces, -Z is
  forward; 0 = just drop) and turns physics and collisions back on. Example:
  Interact -> Parent (Set Parent: HoldPoint, Snap, Hold Still) + State Held;
  in Held: Input -> Parent (Remove Parent, Throw 0, 3, -6) + State back.
  Runs through `runtime/carry.gd`.
- **New action: Line Between** (Actions > Object, 3D and 2D). Keeps a line
  you made stretched between two points every frame: a hookshot chain, rope,
  laser beam, tether or leash. Use it with Always. 3D: a thin CylinderMesh or
  BoxMesh MeshInstance3D is moved to the middle, pointed from From to To and
  stretched to the distance (its thickness stays as you made it; Length Axis
  says which way the mesh is long). 2D: a Line2D gets its two points, or a
  Sprite2D is moved, turned and stretched along X. **To** can be a node by
  name, this node's **Lock-On Target**, or the **Last Spawned Object**. Hide
  When Missing hides the line while an end is gone. Runs through
  `runtime/line_between.gd`.
- **Line Between: Constrain (rope).** Tick Constrain and the line is a real
  rope: this node can't go farther than its length from the To end, and swings
  from it while off the ground (movement input pushes the swing). Length When
  Attached or a Fixed Length (a number or variable, to reel in); Rope (slack
  when closer) or Rod (always that long); Stiffness (lower = bungee); Swing
  Control; and Sag, which lets a slack rope droop (3D copies your mesh into
  bending segments, 2D bends a Line2D). Let go mid-swing and the character
  keeps its speed until it lands.
- **Character Jump: Coyote Time, Jump Buffer and Variable Jump** (3D and 2D).
  Jump a moment after walking off a ledge, jump on landing when pressed just
  before it, and hold the button for a full jump or tap it for a short hop.
- **Edit Object > Add Object remembers what it spawned** (for Line Between's
  Last Spawned Object, e.g. a chain from the hand to the hookshot tip).
- Fixed: a **Timer trigger** in a state-specific chain fired again on
  entering its state for an event it had already handled (its "last seen"
  counter was reset on state entry). Example: a Pulled state that should last
  until a 0.35 s countdown finishes ended after one frame on every use after
  the first.
- **States: a state's chains start the frame after it is entered** (as in
  UPBGE). The press that switched states is no longer used again by the new
  state's chains, so one button can toggle: pick up / throw, open / close,
  sit / stand. Before, the second state ran in the same frame and undid the
  first (and its own state change back was refused). Press Apply Code (or
  Update All Scripts) to get this in existing scripts. Chains in a new state
  now start one frame later than before.
- **End Object stops the node's logic at once.** Its chains no longer run
  again while it waits a physics frame to be removed (a defeated enemy could
  drop several items).
- **Brick packs.** Another addon can add bricks to the Add menu. A pack is its
  own addon folder with a `logic_bricks_pack.cfg` manifest; while its plugin
  is enabled, its bricks appear next to the core ones (the pack picks each
  brick's category). Enabling or disabling a pack shows on the next
  right-click, no restart. See the Hello Pack example
  (`addons/logic_bricks_hello/`).
- Pack bricks are saved as `<pack id>:<Class>` (for example
  `hello:SayHelloActuator`), so two packs can both have a "Grab" brick and a
  pack can never replace a core brick. Core bricks save exactly as before.
- Pack runtime helpers are reached through the new `runtime/packs.gd` instead
  of `preload()`, so a game whose pack is missing still loads: only the
  chains that use the pack print one error and do nothing.
- Pack API version 1 (`BrickRegistry.PACK_API_VERSION`). A pack written for
  another version still loads, with a warning.
- **Missing packs are safe.** A brick whose pack is not installed or not
  enabled shows greyed out as "Missing: Grab", with its wires and settings
  kept (saving writes them back unchanged). It offers **Enable <pack>** when
  the pack is installed but switched off, or a **Get <pack>** link. Enable
  the pack and the real brick comes back with its settings.
- Apply Code skips a chain that uses a missing pack brick (the rest of the
  script is generated as usual) and leaves a `# Missing pack: ...` comment
  where it was. The brick shows a warning saying the chain is skipped.
- **Find Outdated Scripts** lists scripts that use a missing pack, with where
  to get it. Once the pack is enabled again, those scripts are listed for
  updating (Update All Scripts brings their chains back).
- Fixed: a state-specific chain whose generated code keeps a value containing
  `:` (a path or a dictionary) in a member variable reset it to broken code
  on state change.
- **Pack badge.** Bricks from a pack show a small label in their title bar
  (the pack's name, or the short `tag` from its manifest). Hover it to see
  the pack and its author. Menus look the same as for core bricks.
- **Options > Installed Packs** lists every pack in `res://addons/`, enabled
  or not, with its author, number of bricks and status: Enabled, Disabled
  (with an **Enable** button), written for another pack API version, missing
  a required addon or project setting, or "enabled but not connected" (a
  broken `plugin.gd`). It also lists packs that bricks in the open scene use
  but that are not installed, with where to get them. **Scan for Packs**
  looks again after you copy a pack in.
- **Pack requirements.** A pack's manifest can list addons and project
  settings it needs (`[requires]`). When one is missing, the Output panel
  says so once, Installed Packs shows it, and the pack's bricks show a
  warning after Apply Code. The bricks still load.
- **Help pages for pack bricks.** View Documentation opens the pack's own
  page for a brick, or, when it has none, a page made from the brick's
  description and tooltips.
- **Custom fields in packs.** A pack can give a setting its own field (for
  example a list of presets) with a widget script that extends
  `core/brick_widget.gd`. If the widget can't be loaded, the normal field is
  shown instead.
- **Pack tests in the release check.** `run_release_check.gd` also runs the
  tests of every enabled pack and reports them under the pack's name
  (`only=packs` runs just those).
- **Documentation:** new pages "Brick Packs" (installing packs, and writing
  one from the Hello Pack) and "Brick Pack API" (everything packs can rely
  on). The Hello Pack now also has a widget and a test as examples.
- Docs site: long file paths in text wrap on phones instead of widening the
  page.
- **Documentation updated** for the new bricks and options: new
  sections for Line Between, Melee Hitbox, Select, Vehicle Physics, Rank,
  Status Effect (action and trigger), Timer (action and trigger) and the
  Checkpoint and Group triggers, so every brick in the menus has a reference
  section; new
  options on Character Jump, Compare Variable, Smooth Follow Camera, Dialog,
  Edit Object (placement, projectiles, boomerang), Parent (carrying),
  Character Physics, Mouse (RTS orders), Input and the Mouse trigger. The
  Adventure Games guide has a new "Hookshot, boomerang and carrying" section,
  and the docs search knows rope, hookshot, boomerang, carry, RTS, coyote
  time, status effects and race positions, and suggests the Timer, Vehicle
  Physics and Checkpoint bricks for countdowns, cars and laps.

## 3.16.0 - One way to find nodes

- **Every brick finds the nodes it names the same way.** A name is looked for
  in this node and its own children first, then outwards through the rest of
  the same object (its parent, the parent's other children...), then the
  level. So two copies of an enemy, door or menu each act on their OWN
  "Mesh", "Hud" or "OK" button. Before, each brick had its own search; about
  20 of them could act on another copy's child, and some searched the whole
  level first. Paths (`Body/Mesh`, `../Door`), `%UniqueName` and `Self` work
  in every node field. The rule lives in one file, `runtime/targets.gd`.
- **Node fields store a path when a name would be ambiguous.** Dragging a node
  into a field, or choosing it with ▾, stores its name when the name alone
  finds it, and otherwise the path to it. A typed name that matches several
  nodes in the scene, none of them this node's own child, turns orange; the
  tooltip says which one the game will use.
- **Update All Scripts.** The first time the editor starts with a new Logic
  Bricks version, it lists the scripts made by the older version and offers
  to regenerate them all, like pressing Apply Code on each node. Your own code
  outside the Logic Bricks section is kept. Scripts whose generated code was
  edited by hand are skipped and listed: press Apply Code on those, which
  keeps the edits. Also in **Options > Update All Scripts**.
- **Release check.** The behaviour tests and settings sweep now ship in
  `tests/` with one command that runs everything and reports only new
  failures; see `tests/README.md`.
- These searched the whole level first and could pick another copy's node:
  Inspector Properties, Transforms, Get Transform, Get Variable, Save/Load,
  Parent, Rotate Towards, Move Towards targets, Mouse targets and hover,
  Add Object spawn points, Teleport destinations, the camera bricks (Set
  Camera, Camera Zoom, Smooth Follow, Screen Shake), the Timer trigger's owner
  and the inventory grid. Fixed by the shared lookup.
- Object Shake (3D) can now shake nodes outside its own children, like the 2D
  version.

## 3.15.0 - Opponents and items

- **Path Follow: Drive Vehicle Physics (Path3D).** An AI driver: instead of
  moving the node, it steers and presses Vehicle Physics' gas along the line
  (look-ahead steering, Lane Offset, Corner Slowdown, Speed Variation, optional
  Rubber-Banding by checkpoint progress), so AI vehicles drive by the same
  rules as the player. Path Node can name one line shared by every AI.
- **Edit Object > Add Object: Placement and Projectile.** Placement: Spawn
  Point, In Front or Behind. Projectile: Speed, Aim (Forward, Lock-On Target,
  Nearest In Group), Homing, Bounces, Follow Ground, and on a hit it sends Hit
  Signal to what it touched (End On Hit). Bullets, fireballs, thrown items,
  dropped traps.
- **Inventory: Give Random Item.** A weighted table (Chance, plus If / to
  ranges compared with an Odds Variable such as level, luck or race place),
  Only If Empty. Loot chests, enemy drops, item boxes.
- **3D Audio: Pitch From Variable.** For engine sounds.
- **Vehicle Physics: drift sparks** in a colour for each charge level.
- **Screen Shake: Boost preset.**

## 3.14.0 - Checkpoints, timers and ranking

- **New trigger: Checkpoint (3D, Triggers > Detection).** Checkpoints are the
  children of one node, in order (the first is the start/finish line): Passed,
  Lap Complete, Finished (after Laps), Wrong Way, New Best Lap and New Record.
  Stores the checkpoint number, lap, lap time, best lap, total time and record.
  Race tracks, time trials, rings, parkour courses.
- **New action + trigger: Timer (Actions > Game, Triggers > Timing).**
  Countdowns and stopwatches, started by any trigger: Start Countdown, Start
  Stopwatch, Pause, Resume, Stop, Add Time, Lap. The trigger reacts to Each
  Second, Finished, Running, Started, Lap and New Best Lap.
- **New action: Rank (Actions > Logic).** This node's place in a group by
  checkpoint progress or by any number variable: 1, "1st", "of 8".
- **Teleport: Last Checkpoint.** Back on the last checkpoint passed, facing
  along the course.
- **Text (3D and 2D): Format.** Time (01:23.456), Ordinal (1st) or Whole Number.
- **Save / Load: Best Times scope.** Every checkpoint course's best lap and
  total time.

## 3.13.0 - Driving and status effects

- **New action: Vehicle Physics (3D, Actions > Physics).** A kart you can
  drive: Can Drive, max speed, acceleration, brake/reverse, turn rate, grip,
  gravity and Align To Ground. Only the Facing Node (the mesh) tilts, leans and
  spins, the way Lock-On only turns the mesh. Drifting with a hop, charge levels
  1 to 3 and a mini-turbo. Speed, drifting and charge can be stored in
  variables. Runs through runtime/kart.gd (LBKart).
- **New action + trigger: Status Effect (Actions > Game Feel, Triggers >
  Logic).** Speed Up, Slow Down, Stunned and Invincible, each with a duration
  and strength. A new effect refreshes (or replaces) the old one. The trigger
  reports Active, Started and Ended.
- **Character Physics: Can Move, and it reacts to Status Effects** (Speed Up,
  Slow Down, Stunned). Press Apply Code on characters after updating.
- **Surface Check: Floor Group, Speed Multiplier and Grip Multiplier.** Vehicle
  Physics drives slower on grass and slides on dirt.
- **Cameras: Speed FOV and Look Behind** on Smooth Follow Camera and 3rd
  Person Camera.
- New manual page: **Building a Racing Game** (documentation/racing-games.html),
  built from these general bricks.

### Menu reorganization

- **Triggers menu now has submenus (3D and 2D).** Always stays at the top;
  everything else is grouped:
  - **Detection**: Collision, Proximity, Raycast Hit, Surface Check, Lock-On, Checkpoint
  - **Input**: Input, Mouse, Interact
  - **Logic**: Compare Variable, Signal Receive, Group, Remembered, Action Active, Status Effect
  - **Movement**: Movement Detected, Arrived, Animation Tree
  - **Player Systems**: Inventory
  - **Timing**: Delay, Random Chance, Timer
  UI nodes keep a flat Triggers menu. Search still finds every trigger by name.
- **New Actions submenu: Player Systems.** Dialog and Inventory moved into it
  (they used to have one submenu each). The Inventory trigger is under
  Triggers > Player Systems to match.
- Saved scenes are not affected: only where the bricks appear in the menu changed.

## 3.12.0 - Point and click

- **Mouse > Move To Mouse Click, rebuilt for point-and-click games (3D).**
  - **Use NavMesh**: walk around walls and furniture on the level's baked
    NavigationRegion3D. A NavigationAgent3D is added to the walker if it
    doesn't have one. Without a baked navmesh it walks in a straight line and
    prints a warning.
  - **Ignore UI** (on by default): clicking a button, panel, inventory slot
    or dialog box no longer makes the character walk. An invisible
    layout node covering most of the screen (the root Control of most UI
    scenes) doesn't count as UI.
    Also added to the 2D Move To Mouse Click.
  - **Walk To Markers**: clicking an object that has a Marker3D child called
    WalkTo walks to the marker instead of the clicked spot. Put it where the
    character should stand.
  - **Face On Arrival** (+ Facing Node, Forward Axis): on arrival, turn to face
    the clicked object, or the way the WalkTo marker points.
  - A new click replaces the walk; getting stuck against something for a
    second ends it.
- **New trigger: Arrived (3D).** Fires once when a Move To Mouse Click walk
  ends. On the clicked object (a door): Walker = Player, Arrived Here. Also
  Arrived At (an object by name), Arrived Anywhere, Walking Here and Is
  Walking, and it can store the clicked object's name in a String variable.
  An interrupted or stuck walk doesn't count.
- **New action: Cursor.** Set Default (an image, or a built-in shape such as
  Pointing Hand), While Active (e.g. a hand while hovering a hotspot; goes
  back by itself), Held Item (the item's icon from the item list, e.g. after
  Inventory > Use Clicked Slot), Clear Held Item, Reset. Held item beats
  hover, hover beats the default. Big pictures are shrunk to Size. Works in
  2D, 3D and UI graphs.
- **New action: Highlight (3D).** Outline, Glow, Outline + Glow or Tint, with
  color, width (pixels on screen), strength and Pulse. While Active turns off
  by itself when the chain stops, so Mouse (Hover Object) -> Highlight lights
  up the hotspot under the mouse. The object's own materials aren't changed.
- **Mouse trigger: Ignore UI** (2D/3D, Button and Hover modes, on by default):
  a click or hover over UI doesn't count.
- **Mouse trigger > Hover Object (3D)** now finds Area3D hotspots, and big
  invisible areas (camera zones, triggers) no longer hide the objects behind
  them.
- Picture fields in bricks show the picture: click to choose, drag one in from
  the FileSystem dock, right-click to clear.
- Field names show "UI" and "NavMesh" instead of "Ui" and "Navmesh".

## 3.11.3

- **Fix: Apply Code could change bricks nobody edited.** Before regenerating,
  Apply Code reads back edits made by hand in the generated script. It
  re-read every brick, and a few code readers got untouched code wrong: Always
  turned off, Collision's Invert turned on, Detect Areas turned on, Text
  switched from Static to Variable, Compare Variable switched to Not Equal. A
  character could then start moving by itself. Now each brick's generated
  code is fingerprinted on Apply, and only bricks whose own code changed are
  read back. Those readers are fixed too, and "5" and "5.000" count as the
  same number.
- Scripts last applied with an older version start a new fingerprint on their
  next Apply instead of reading anything back.
- Teleport's Forward Axis is stored correctly when picked from the dropdown.

## 3.11.2

- **Teleport: Facing Node and Forward Axis** (Target Node and Scene Entry Point
  modes). After teleporting, that mesh turns to face the way the target faces
  (the marker's -Z, Godot's forward), so rotate the entry marker to point into
  the room. Only the mesh turns, like Look At Input and Lock-On, so the movement
  keys keep working the same way. Use it instead of Copy Rotation for players.
- World State Demo: the player now arrives facing into the cave and away from it
  when coming back out.

## 3.11.1

- **Lock-On turns only the mesh.** Facing Node is the mesh that turns toward
  the target (the same node Look At Input turns). The physics body is never
  turned, so WASD keeps moving the same way while you strafe. Left blank,
  nothing turns and Apply Code shows a reminder to set it.
- **Lock-On: Forward Axis**, with the same choices as Look At Input, so both
  agree on which way the mesh faces. Interact's Facing Axis uses the same
  choices too.
- **Look At Input: Pause While Locked On** (on by default). While the character
  has a Lock-On target, Look At Input stops turning the mesh, so moving no longer
  fights the Lock-On action. It turns again when the lock ends.

## 3.11.0

Combat and targeting for action-adventure games.

- **Signal Send: Send To and Value.** Send to Everyone, a Group, a Node Name,
  the **Last Collided Object** (what this node's Collision trigger last
  touched; if that was a child such as a hitbox, the nearest parent with a
  Signal Receive trigger gets it), the **Lock-On Target**, or **Reply To
  Sender**. **Value** sends a number, true/false, a variable's value (type its
  name) or "text in quotes". Signal Send actions saved with a group still send
  to that group.
- **Signal Receive: Store Value In.** Puts the received value into a variable,
  converted to that variable's type (so `2` goes into an int as 2). The sender
  is remembered for Reply To Sender.
- **Knockback (new action, 3D and 2D).** Pushes this object away from the Last
  Collided Object, the Signal Sender, the nearest node in a group, a named node,
  backward, or a direction. It slows to a stop over Duration, slides along walls,
  and works on top of Character Physics and movement actions. Lift adds a hop.
  RigidBodies get one impulse.
- **Lock-On (new action) and Lock-On (new trigger).** Toggle, Lock Nearest
  (enemies in front first), Next Target, Release. While locked, the Facing Node
  turns to the target and an optional marker floats over it; the lock lets go
  when the target is removed or goes past Release Distance. The trigger checks
  Is Locked On, Not Locked On, Just Locked On or Lost Target.
- **Rotate Towards: Lock-On Target** mode.
- **Camera lock-on framing.** 3rd Person Camera: Lock-On Framing swings the
  camera behind the player to face the target. Smooth Follow Camera: Frame
  Lock-On Target aims halfway between the player and the target.
- **Interact (new trigger).** Put it on a chest, NPC, sign or lever. Fires when
  the player is in range, facing it, and presses the action. When several are in
  reach only the closest one the player faces fires, and only its Prompt node
  (for example a Label3D "E: Open") is shown.
- The Collision trigger now remembers what it touched (used by Last Collided
  Object).
- Runtime code: `runtime/signals.gd`, `runtime/knockback.gd`,
  `runtime/lock_on.gd`, `runtime/interact.gd`.

## 3.10.0

Tools for games with many rooms and scenes, such as a Zelda-like adventure.

- **Scene: Entry Point.** Set Scene can name a node in the new scene where the
  player arrives, for example a Marker3D called `FromCave`. Put the marker a
  step inside the room, not on the door that leads back. Restart keeps the
  last entry point, so the player respawns at the room's entrance.
- **Teleport: Scene Entry Point mode** (3D and 2D). Put it on the player with
  Always. When the scene starts, the player moves to the entry point once and
  then can walk away. If the scene was started without an entry point (for
  example with Run Current Scene), the player stays where it was placed.
  Copy Rotation makes the player face the way the marker faces.
- **Teleport: Move Camera.** Moves a separate camera (such as a Smooth Follow
  camera) by the same distance, so it doesn't fly across the level. On for new
  Teleport actions, off for ones saved before this version.
- **Remember (new action)** and **Remembered (new trigger).** Remember marks
  this object, or a named flag such as `boss_defeated`, as done. Remembered
  fires when the scene loads again (or as soon as another object sets the
  flag), so an opened chest starts open and a defeated boss stays gone.
  Forget and Forget Everything (for a New Game button) clear them.
- **Save / Load: Global Variables scope** (3D and 2D). Saves every variable in
  the Globals tab, everything marked with Remember, the current scene and the
  last entry point to `user://saves/<slot>_progress.json`. Loading restores
  them and, with Go To Saved Scene, returns to the saved scene: a whole Save
  Game / Continue in one action. Numbers, Vector3s and inventories load back
  with their exact types.
- Rule of thumb for students: anything that must survive a scene change (hearts,
  rupees, inventory, equipped item) belongs in a global variable.
- The world-state code lives in `addons/logic_bricks/runtime/world_state.gd`;
  Apply Code adds one line per brick, for example
  `LBWorld.set_entry_point(get_tree(), "FromCave")`.

## 3.9.0

- **Dialog (new action).** Plays a conversation one line at a time. Each line
  picks the dialog box that shows it (for example `NPCDialog` or
  `PlayerDialog`), the speaker, the text and an optional portrait. Every time the
  action runs, the next line shows, so trigger it with Button (Just Pressed) on
  `NextButton` or Input Map (Just Pressed).
  - Made for UI Builder's Dialogue Box template: inside a box it fills
    `DialogueText`, `SpeakerName` and `Portrait` (names are matched by how they
    start, so `DialogueText2` works too). A hidden box is shown automatically.
    A portrait shows inside the template's Portrait frame (a PortraitImage is
    added inside it), or replaces the image if the Portrait is an image.
  - Options: Typewriter (running the action while a line types finishes it),
    Hide Other Boxes, and When It Ends: hide the boxes, start over next time,
    send a signal, set a bool variable to true.
  - **Player responses:** tick *Player responses* on a line and add answers.
    Each answer says which line comes next (a line number, or end), so
    conversations can branch. The answers appear as buttons in the box you
    pick (for example PlayerDialog), in place of its text. In the line's own
    box they come up on the press after the line, replacing its text.
    The player picks with the number keys, Up/Down and Enter, the mouse, or the
    action's own trigger (which picks the highlighted answer).
  - **Then:** a line can say which line comes after it (or end), so a branch
    can rejoin the conversation or finish it. Line numbers in Then and in
    answers follow along when lines are moved or removed.
  - Fill in a line's Box by typing the box's name or Ctrl-dragging the dialog
    box scene from the Scene dock. Renaming the box in the scene updates the lines.
  - Works on 2D, 3D and UI nodes (for example on the NPC itself).
  - The dialog code lives in `addons/logic_bricks/runtime/dialog.gd`; Apply Code
    adds one line per brick: `LBDialog.next_line(self, ...)`.
- Brick fields can now hold a list of lines with several fields each (used by
  the Dialog action), with buttons to add, move and remove lines.
- **Inventory items are added right in the Inventory action.** Under *Items
  (shared by every Inventory brick)*, press + to add an item and give it a name,
  a picture, a stack size and a description. They're saved in
  `res://item_list.tres` (made for you with the first item), so every Inventory
  action and trigger uses the same items. No more Create New > Resource step.
  - Pictures: click the square to choose one, drag a PNG onto it from the
    FileSystem dock, or right-click to remove it.
  - Drag an item list file onto Item List to use a different one.
  - The Grid field takes a Ctrl-drag of the grid from the Scene dock.
- Single file fields (such as a scene, an item list or a dialog portrait) now
  accepts a file dragged from the FileSystem dock.

## 3.8.0

- **Inventory (new action and trigger).** An inventory is an Array variable
  (make it global so pickups, the player and the UI share one). Each slot keeps
  its place: `{}` when empty, `{"item": "Coin", "count": 3}` when not.
  - **Inventory action:** Add Item (stacks, then fills empty slots), Remove Item,
    Show In Grid, Use Clicked Slot, Move Slot, Clear.
  - **Show In Grid** (with an Always trigger) keeps a grid of slot buttons showing
    the inventory: icons, counts and tooltips (name and description). Players can
    drag items between slots, and between two grids (a chest and the player).
    UI Builder's Inventory Grid works as-is.
  - **Inventory trigger:** Has Item (and can store the count in a variable),
    Has Room For, Is Full, Is Empty, Slot Clicked (stores the slot and item),
    Changed.
  - Items are listed once in an **LBItemList** resource (FileSystem > Create New >
    Resource > LBItemList, saved as `res://item_list.tres`): name, icon, how many
    fit in one slot, description. The Item fields have a dropdown of these
    items and warn about typos.
  - The inventory code lives in `addons/logic_bricks/runtime/inventory.gd`;
    Apply Code adds one readable line per brick, e.g.
    `LBInventory.add(inventory, "Coin", 1, 20, "res://item_list.tres")`.
- **Save / Load** now saves Array variables too (such as an inventory).
- Bricks that find nodes by name also accept `%Name`, the way UI Builder writes names.
- Selecting a CanvasLayer explains that Logic Bricks go on the Control inside it
  (the Root node in UI Builder scenes).

## 3.7.9

- Show the installed addon version beside the right-click hint in the bottom toolbar.
- Remove the Environment submenu and the Light and World Environment actions;
  use Inspector Properties instead.

## 3.7.7

- **3rd Person Camera:** the camera's code moved out of the student's script
  into `addons/logic_bricks/runtime/third_person_camera.gd`. Apply Code now adds
  about 8 lines (create the camera, set the settings you changed, call
  `update()` every frame) instead of 145 (290 with Avoid Walls). The camera
  behaves exactly as before: old and new were run side by side through orbit,
  pitch limits, invert, exported sensitivity, walls, pillars and a variable
  distance, and matched on every frame. Press Apply Code on nodes that use it.

## 3.7.6

- **Every number field takes variables and math.** The number spinners are now
  text boxes like the other number fields: type a number, a variable name, or
  math such as `speed * 2`, with the same variable suggestions. This covers all
  376 number fields (Proximity Distance, Light Energy, Sound Volume, Teleport,
  Set Transforms, Random ranges, camera settings, ...). The value is worked out
  each time the brick runs, so changing the variable during the game changes
  the brick. Plain numbers are still kept within each field's range, and
  generate exactly the same code as before.
- **Math stays one value** wherever the brick uses it. Before, `speed + 1` could be read as
  `x * speed + 1` (Camera Zoom, Color / Transparency, Progress Bar and World
  Environment transition speeds, Force/Torque limits), and Camera Zoom's Zoom
  or a Force limit with math did not compile.
- **Edit Object (Add Object):** Velocity X/Y/Z accept math; before, anything
  other than a number or a single variable name became 0.
- **Object Pool:** Spawn Amount with a variable or math spawns that many each
  time it fires. Before, a variable spawned one object per frame and counted
  the variable down to 0, and math did not compile.
- **Modify Variable:** Remove At Index / Set Item At Index accept a variable or
  math for Index (before, only a whole number).
- **3rd Person Camera:** turning off Release Mouse on Escape no longer
  produces code that does not compile.
- **Random Chance (Range mode)** is described as what it is: a dice roll. It
  picks a whole number from Min to Max and fires every time; turn on Store
  Value to use the number. (It already fired every time, because it checked
  whether the roll was between Min and Max, which it always is; that check is
  gone.) The docs show a loot table built from one shared roll plus Compare
  Variable triggers.
- **3rd Person Camera:** with Export Sensitivity on, a sensitivity set to a
  variable is not exported (the variable sets it); a configuration warning says so.
- New tests: `test_numeric_expressions.gd` checks all 376 number fields (and
  fails if a new one is added without a test), including runtime checks that a
  variable changed during the game is followed; `test_number_fields_ui.gd`
  checks the editor's number boxes.

## 3.7.5

- **Readable chain names:** generated functions are named after what the chain
  does, such as `_logic_brick_proximity_then_modify_variable`, instead of
  `_logic_brick_and_12`. A name typed on the Controller brick is used as-is
  (`_logic_brick_open_the_door`); a name typed on a trigger or action replaces
  that brick's title. View Code still jumps to the right function.
- **Field names match the code:** Signal Send/Receive **Signal** is now
  **Signal Name** (`signal_name` in code, which also replaces `subject` in the
  generated handlers), and the Physics trigger's landing field is stored as
  `minimum_landing_speed`. Saved scenes are updated automatically.
- **Proximity Store Object** now stores the nearest object in range, as its
  tooltip says (it used to store the first one in the group).
- **Proximity 2D:** a cone (Angle under 360) now works; before, it produced a
  script with an error. The +Z/-Z axis choices, which mean nothing in 2D, were
  removed.
- **Particles** start/stop actions now run (the generated code used to end up
  inside a comment).
- **Node lookup caching** no longer changes text inside strings or comments.
- **Sync Bricks from Script** keeps backslashes in strings (such as
  `C:\new\test`) and keeps nested arrays as arrays.

## 3.7.4

- **3rd Person Camera:** Narrow Obstacle Width now works with any collider,
  including one mesh collider for a whole room with its pillars (such as the
  space kit rooms). The camera checks whether it can see around an obstacle
  to the left and right instead of measuring the collider's size.
- **Documentation:** every brick section rebuilt from the add-on (options,
  menu paths, descriptions, guidance, screenshots); sections added for
  Particles, Group, Surface Attachment, Physics, Soft Body Point Force/Impulse
  and the shared bricks in the UI menu. View Documentation now opens the right
  section for every brick.
- **Check Interval** on Proximity (3D and 2D) and on Mouse's hover modes:
  check every N seconds instead of every frame, keeping the last result in
  between. Defaults to 0 (every frame), so existing scripts don't change.
- **Physics (3D action):** the Soft Body fields are hidden unless a Soft Body
  action is chosen.
- **Tooltips:** Camera Zoom, World Environment, Teleport and Smooth Follow
  Camera no longer mention Inspector slots; Random Chance tooltips no longer
  show a literal `\n`.

## 3.7.3

- **3rd Person Camera:** new **Narrow Obstacle Width** (Avoid Walls). Pillars,
  posts and trees narrower than this no longer pull the camera in toward the
  player. The camera never comes to rest inside one.

## 3.7.2

- **3rd Person Camera:** **Rotate Character**, **Align Mode**, **Turn Speed**
  and **Move Actions** were removed. For third-person movement, use Position
  with Camera Relative plus Look At Input with Camera Relative.
- **3rd Person Camera:** new **Probe Radius** (a small sphere instead of a
  thin line, so fences and railings no longer make the camera pop in and out)
  and **Return Smoothing** (ease back out when the view clears).

## 3.7.0 and 3.7.1

- **3rd Person Camera:** new **Avoid Walls** group: Camera Distance,
  Collision Mask (layer numbers or names), Collision Margin.
- **3rd Person Camera:** new **Smooth Physics Motion**; mouse orbit input was
  reworked to remove jitter.
- **Mouse (Mouse Look):** smoother turning. Each physics tick uses only the
  mouse motion from its own slice of time.
- **Physics interpolation** is now turned on in Project Settings by Apply
  Code instead of at runtime. This fixes scenery being drawn at the world
  origin in some scenes.
- **Save / Load:** the Target field is split into **Target Node Name**
  (Target Node scope) and **Target Group** (Group scope, with a group picker).
  Older graphs keep working.
- **Graph backup:** Apply Code stores a compressed copy of the graph in the
  generated script. Options > Sync Bricks from Script restores a lost graph
  exactly. Turn off with Project Settings > Logic Bricks > Backup.
- **Version stamp:** generated code records the add-on version. A notice next
  to Apply Code and **Options > Find Outdated Scripts** show code from other
  versions.
- **Renaming nodes** updates bricks that refer to them, including bricks in
  scenes that instance the renamed scene (applied when those scenes open).
- **Project > Tools > Reload Logic Bricks**, plus an automatic reload when the
  add-on is replaced while the editor is open.
- Node lookups in generated code are cached (much less work per frame).
- Fields that only matter for certain choices now show and hide based on
  the brick's own rules.
- Automated tests: `tests/run_all_tests_in_editor.gd` (File > Run) or
  `tests/run_all_tests.gd` from a terminal.
