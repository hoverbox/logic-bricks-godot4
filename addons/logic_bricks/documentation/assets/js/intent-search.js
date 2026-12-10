(() => {
  "use strict";

  const STOP_WORDS = new Set([
    "a","an","and","are","as","at","be","build","can","could","do","for","from","get","he","her","him","how","i","if","in","into","is","it","make","me","my","of","on","or","our","she","something","that","the","their","them","then","they","thing","this","to","us","use","want","we","when","with","would","you","your"
  ]);

  const INTENTS = [
    { id:"input", terms:["input","keyboard","keyboard key","button press","press","controller","gamepad","controls","click"], suggestions:[
      [["Input"],"Detect a player input action such as move, jump, interact, or attack."] ] },
    { id:"mouse_input", terms:["mouse","mouse click","mouse button","cursor","wheel","hover","click"], suggestions:[
      [[{title:"Mouse",kind:"Triggers"}],"Detect mouse buttons, movement, wheel input, or hovering."] ] },
    { id:"move", terms:["move","movement","walk","run","sprint","strafe","drive","fly","travel","go","locomotion","speed","velocity","movement control"], suggestions:[
      [["Position 2D","Position"],"Move the controlled object."],
      [["Character 2D Physics","Character Physics"],"Apply character movement and physics each frame."],
      [["Input"],"Detect the player's movement controls."] ] },
    { id:"character", terms:["character","player","enemy","npc","non player character","monster","creature","hero","avatar","opponent","bad guy","boss","character controller","characterbody","character body"], suggestions:[
      [["Character Physics"],"Apply 3D character movement and physics each frame."],
      [["Character 2D Physics"],"Apply 2D character movement and physics each frame."],
      [["Character Jump"],"Add jumping behavior to a 3D character."],
      [["Character Jump 2D"],"Add jumping behavior to a 2D character."] ] },
    { id:"jump", terms:["jump","hop","leap","double jump","platformer"], suggestions:[
      [["Character Jump 2D","Character Jump"],"Apply a jump to a character."],
      [["Surface Check"],"Check whether the character is on the floor before jumping."],
      [["Input"],"Detect the jump action."] ] },
    { id:"collision", terms:["collision","collide","touch","hit","overlap","contact","bump","trigger","trigger area","trigger zone","enter area","walk into","run into"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect when objects touch or enter a collision area."],
      [["Surface Check"],"Check floor, wall, or ceiling contact for a character."] ] },
    { id:"near", terms:["near","nearby","close","close to","distance","range","within range","approach","radius","proximity","get close","comes close"], suggestions:[
      [["Proximity 2D","Proximity"],"Detect when a target is within a chosen distance or angle."],
      [["Raycast Hit 2D","Raycast Hit"],"Check whether something is directly detectable along a ray."] ] },
    { id:"see", terms:["see","sight","line of sight","vision","detect","detect player","sense","notice","spot","find player","visible to enemy","can see","look for"], suggestions:[
      [["Raycast Hit 2D","Raycast Hit"],"Test line of sight or whether an object is in front of something."],
      [["Proximity 2D","Proximity"],"Limit detection to a nearby distance or viewing angle."] ] },
    { id:"chase", terms:["chase","follow","follow player","pursue","hunt","track player","come after","go after","run after","enemy follow"], suggestions:[
      [["Proximity 2D","Proximity"],"Decide when the target is close enough to react to."],
      [["Steering"],"Move an enemy toward a target or pathfind toward it."],
      [["Rotate Towards"],"Turn an enemy so it faces the target."],
      [["Raycast Hit 2D","Raycast Hit"],"Optionally require clear line of sight before chasing."] ] },
    { id:"patrol", terms:["patrol","waypoint","route","path","guard route","walk between"], suggestions:[
      [["Path Follow"],"Move through a sequence of waypoints."],
      [["Steering"],"Move toward a current patrol target."],
      [["Delay"],"Pause at a waypoint before continuing."] ] },
    { id:"rotate", terms:["rotate","turn","face","aim","look at","point toward","track target"], suggestions:[
      [["Rotate Towards"],"Rotate an object so it faces a target."],
      [["Look At Input"],"Rotate from player look input."],
      [["Look At Movement"],"Face in the direction the object is moving."] ] },
    { id:"variable", terms:["variable","value","score","health","lives","ammo","counter","number","boolean","flag","state value"], suggestions:[
      [["Compare Variable","Variable"],"Check a stored value before allowing logic to continue."],
      [["Modify Variable"],"Increase, decrease, assign, or otherwise change a stored value."],
      [["Get Variable"],"Read a value from another source for later logic."] ] },
    { id:"inventory", terms:["inventory","array","list","collection","items","item list","has item","contains item","backpack","equipment","storage","remember collected"], suggestions:[
      [[{title:"Inventory",kind:"Actions"}],"Add, remove and stack items in an inventory, and show it in a grid of slots."],
      [[{title:"Inventory",kind:"Triggers"}],"Check whether the inventory has an item, has room, is full or empty, or a slot was clicked."],
      [["Compare Variable","Variable"],"Check whether an Array contains an item or whether it is empty."],
      [["Modify Variable"],"Add, remove, clear, or edit items in an Array."],
      [["Get Variable"],"Read a stored inventory or Array value when needed elsewhere."] ] },
    { id:"pickup", terms:["pickup","pick up","collect","collecting","coin","gem","key","loot","grab","obtain","get item","collectible","powerup","power up","bonus item"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect when the player reaches the collectible."],
      [["Modify Variable"],"Add the collected item or increase a score/count."],
      [[{title:"Inventory",kind:"Actions"}],"Put the collected item into the inventory (Add Item)."],
      [["Edit Object"],"Remove or otherwise change the collected object."],
      [["Visibility"],"Hide a collected object if you do not want to remove it."] ] },
    { id:"door", terms:["door","locked","unlock","key door","gate","open door","close door","locked door","doorway"], suggestions:[
      [["Compare Variable","Variable"],"Check whether the required key or condition exists."],
      [[{title:"Inventory",kind:"Triggers"}],"Check that the key is in the inventory (Has Item)."],
      [["Animation"],"Play an opening or closing animation."],
      [["Inspector Properties"],"Change a door property when it unlocks or opens."],
      [[{title:"Collision",kind:"Actions"}],"Enable or disable collision on a 3D door or barrier."] ] },
    { id:"timer", terms:["timer","time","delay","wait","seconds","countdown","after a while","cooldown","interval","every few","every second","pause before"], suggestions:[
      [["Delay"],"Wait before firing logic, or repeat logic at an interval."] ] },
    { id:"random", terms:["random","chance","probability","sometimes","randomly","loot chance","random behavior"], suggestions:[
      [["Random Chance"],"Activate logic based on a random chance."],
      [["Delay"],"Control how often a random check happens."] ] },
    { id:"message", terms:["signal","message","tell another","notify","communicate","broadcast","event message"], suggestions:[
      [["Signal Send","Signal Receive"],"Send or receive a named signal between logic chains or nodes."] ] },
    { id:"interaction", terms:["interact","interaction","use","activate","press to use","press e","talk to","talk with","open chest","use object","activate switch","switch","lever"], suggestions:[
      [["Interact"],"3D: on the object, fire when the player is close, facing it, and presses the action; shows a prompt."],
      [["Input"],"Detect the player's interact/use action."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect when the player is close enough or touching the interactive object."],
      [["Signal Send"],"Tell another node or logic chain that the interaction happened."],
      [["Inspector Properties"],"Change the target object's state or properties after interaction."] ] },
    { id:"projectile", terms:["shoot","shooting","projectile","bullet","arrow","gun","fire weapon","shoot weapon","rocket","missile","fireball"], suggestions:[
      [["Edit Object"],"Choose Add Object to spawn a projectile scene at a muzzle, with initial velocity and an optional lifespan."],
      [["Object Pool"],"Use pooled projectiles when the same objects need to be spawned repeatedly."] ] },
    { id:"combat", terms:["attack","combat","fight","hit enemy","damage","hurt","shoot","shooting","fire weapon","weapon","gun","sword","melee","bullet","projectile"], suggestions:[
      [["Input"],"Detect an attack, fire, or action input from the player."],
      [["Raycast Hit 2D","Raycast Hit"],"Detect a target for hitscan attacks, aiming, or line-of-sight hits."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect projectile, melee, or contact hits."],
      [["Modify Variable"],"Change health, ammo, damage counters, or other combat values."] ] },
    { id:"health", terms:["health","hp","hit points","life","lives","heart","hearts","damage","damaged","hurt","take damage","lose health","heal","healing","restore health","health bar","dead","death","die"], suggestions:[
      [["Modify Variable"],"Increase or decrease a health or lives variable."],
      [["Compare Variable","Variable"],"Check health thresholds such as zero, low health, or maximum health."],
      [["Progress Bar"],"Display health as a changing bar in the interface."],
      [["Text"],"Display health, lives, or other status values as text."] ] },
    { id:"object", terms:["object","thing","item","entity","actor","prop","node","scene object"], suggestions:[
      [["Inspector Properties"],"Change a property on an object or node."],
      [["Set Transform"],"Change an object's position, rotation, or scale."],
      [["Visibility"],"Show or hide an object."],
      [["Edit Object"],"Create, remove, or otherwise edit a scene object."] ] },
    { id:"state_logic", terms:["state","mode","phase","status","on off","enabled disabled","only once","one time","do once","every frame","always"], suggestions:[
      [["State"],"Change or manage which logic state is active."],
      [["Always"],"Run logic continuously while the brick is enabled."],
      [["Delay"],"Fire once after a wait; set Duration to 0 so it is active for a single frame."] ] },
    { id:"animation", terms:["animation","animate","play animation","idle","walk animation","attack animation","sprite animation"], suggestions:[
      [["Animation"],"Play, stop, or control an AnimationPlayer animation."],
      [["Sprite Animation"],"Control AnimatedSprite2D animations."],
      [["Animation State"],"Change or control animation states."],
      [["Animation Tree"],"Read AnimationTree state or parameter conditions."] ] },
    { id:"audio", terms:["sound","audio","sfx","sound effect","noise","play sound","footstep"], suggestions:[
      [["2D Audio","3D Audio"],"Play a sound effect in the scene."],
      [["Music"],"Control longer music tracks separately from sound effects."] ] },
    { id:"audio_fx", terms:["audio fx","audio effect","sound fx","muffle","muffled","underwater sound","reverb","echo","cave echo","radio voice","walkie talkie","phone voice","distortion","distorted","pitch shift","slow motion sound","chorus","phaser","sound filter","low pass","pause menu muffle"], suggestions:[
      [["Audio FX"],"Add muffle, reverb, echo, radio, distortion, pitch shift, chorus, or phaser to a named sound."],
      [["2D Audio","3D Audio","Music"],"Give the sound a Sound Name so Audio FX can change it."] ] },
    { id:"music", terms:["music","song","track","background music","crossfade"], suggestions:[
      [["Music"],"Play, stop, pause, resume, select, or crossfade music tracks."] ] },
    { id:"camera", terms:["camera","follow camera","camera follow","camera follows player","zoom","third person","first person","view","screen view","switch camera"], suggestions:[
      [["Smooth Follow Camera","3rd Person Camera"],"Make a camera follow a target."],
      [["Camera Zoom"],"Change camera zoom or field of view."],
      [["Set Camera"],"Switch which camera is active."] ] },
    { id:"scene", terms:["scene","level","map","room","stage","change level","next level","restart level","load scene","menu scene","next scene","change scene"], suggestions:[
      [["Scene"],"Change, add, restart, or otherwise control scenes."],
      [["Game"],"Restart, pause, exit, or control the running game."] ] },
    { id:"spawn", terms:["spawn","create","create object","create enemy","instantiate","generate","make enemy","make object","appear","projectile","bullet","fire bullet","spawn point"], suggestions:[
      [["Edit Object"],"Choose Add Object to spawn a scene at a spawn point; set initial velocity for a projectile."],
      [["Object Pool"],"Spawn reusable objects efficiently, especially repeated enemies or projectiles."],
      [["Delay"],"Control the time between repeated spawns."] ] },
    { id:"remove", terms:["delete","destroy","remove","remove object","despawn","disappear","kill","kill object","erase","get rid of"], suggestions:[
      [["Edit Object"],"Remove or otherwise edit an object in the scene."],
      [["Visibility"],"Hide an object when it should disappear without deleting it."] ] },
    { id:"lock_on", terms:["lock on","lock-on","lockon","z target","z-target","z targeting","target enemy","strafe","circle strafe","focus enemy","aim at enemy"], suggestions:[
      [[{title:"Lock-On",kind:"Actions"}],"Lock on to the nearest enemy, switch targets, or let go; the mesh turns to face the target."],
      [[{title:"Lock-On",kind:"Triggers"}],"React to locking on or losing the target."],
      [["Look At Input"],"Faces the movement direction, and pauses while locked on so the player strafes."] ] },
    { id:"knockback", terms:["knockback","knock back","push back","pushed back","bounce back","recoil","get hit","hit reaction","stagger"], suggestions:[
      [["Knockback 2D","Knockback"],"Push this object away from whatever hit it, slowing to a stop."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the hit; Knockback can push away from the Last Collided Object."] ] },
    { id:"interact_object", terms:["interact","talk","talk to","npc","open chest","read sign","pull lever","press e","prompt","use object"], suggestions:[
      [["Interact"],"Fire when the player is close, facing this object, and presses the action; shows a prompt."],
      [["Dialog"],"Show a conversation after the player talks to an NPC."],
      [["Remember"],"Mark the chest as opened so it stays open."] ] },
    { id:"stay_done", terms:["stay open","stays open","stay defeated","stays defeated","remember","persistent","persist","already opened","already collected","boss defeated","world state","flag"], suggestions:[
      [["Remember"],"Mark this object or a named flag as done; it stays done after leaving the scene."],
      [["Remembered"],"Show the result when the scene loads again (chest starts open)."],
      [["Save / Load"],"Global Variables scope saves remembered objects and flags."] ] },
    { id:"room_door", terms:["room","next room","dungeon","door to scene","change room","entry point","spawn at door","arrive at door","scene transition","level transition"], suggestions:[
      [["Scene"],"Set Scene with an Entry Point names where the player arrives."],
      [["Teleport 2D","Teleport"],"Scene Entry Point mode moves the player to that marker when the room loads."] ] },
    { id:"damage_enemy", terms:["damage enemy","hit enemy","sword","attack enemy","deal damage","damage amount","hurt enemy"], suggestions:[
      [["Signal Send"],"Send hit to the Last Collided Object with the damage as the value."],
      [["Signal Receive"],"Store Value In damage_taken, then lower health."],
      [["Modify Variable"],"Subtract the damage from health."] ] },
    { id:"teleport", terms:["teleport","portal","respawn","respawn point","checkpoint","warp","spawn location","return to checkpoint","return to spawn"], suggestions:[
      [["Teleport 2D","Teleport"],"Instantly move an object to coordinates or a target node."],
      [["Save / Load"],"Store and restore progress or a saved position when appropriate."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect reaching a portal or checkpoint area."] ] },
    { id:"save", terms:["save","load","save game","load game","checkpoint data","persistence","remember progress"], suggestions:[
      [["Save / Load"],"Save and restore node transforms and variables, or the whole game with the Global Variables scope."],
      [["Modify Variable"],"Store values that should be included in saved game state."] ] },
    { id:"physics", terms:["physics","gravity","fall","falling","ground","floor","wall","ceiling","platform","slope","push","force","impulse","knockback","velocity","rigidbody","rigid body"], suggestions:[
      [["Gravity"],"Apply or control gravity behavior."],
      [["Force"],"Apply a continuing physical force."],
      [["Impulse 2D","Impulse"],"Apply a one-time physical impulse such as knockback."],
      [["Linear Velocity 2D","Linear Velocity"],"Set or change linear velocity directly."] ] },
    { id:"ui", terms:["ui","hud","interface","menu","label","text","health bar","health meter","progress bar","score display","score text","slider","popup","window","tab"], suggestions:[
      [["Text"],"Change text shown in the interface."],
      [["Progress Bar"],"Display a changing value such as health or progress."],
      [[{title:"Button",kind:"Triggers"}],"React to UI button interaction."],
      [["Popup"],"Show or control a popup interface element."],
      [["Visibility"],"Show or hide interface elements."] ] },
    { id:"damage_feedback", terms:["damage","hurt","take damage","hit feedback","damage flash","impact feedback"], suggestions:[
      [["Modify Variable"],"Decrease health for damage, increase it for healing, or change lives."],
      [["Compare Variable","Variable"],"Check for conditions such as health reaching zero."],
      [["Progress Bar"],"Display health visually in the UI."],
      [["Object Flash"],"Give visual feedback when an object takes damage."],
      [["Hit Stop"],"Add impact feedback to a successful hit."] ] },
    { id:"score", terms:["score","points","high score","counter","coins count","kill count"], suggestions:[
      [["Modify Variable"],"Increase or decrease a score or counter."],
      [["Compare Variable","Variable"],"Check when a score reaches a goal."],
      [["Text"],"Display the current score in the UI."] ] },
    { id:"pause", terms:["pause","pause menu","resume","unpause"], suggestions:[
      [["Game"],"Pause or resume the game."],
      [["Visibility"],"Show or hide a pause-menu interface."],
      [["Input"],"Detect the pause action."] ] },
    { id:"visual", terms:["flash","shake","feedback","impact","screen shake","camera shake","rumble","vibrate","hit effect"], suggestions:[
      [["Screen Shake","Object Shake"],"Add shake feedback to impacts or dramatic events."],
      [["Screen Flash","Object Flash"],"Flash the screen or an object for feedback."],
      [["Rumble"],"Trigger controller vibration."],
      [["Hit Stop"],"Briefly slow or freeze time on an impact."] ] },
    { id:"visibility", terms:["show","hide","visible","invisible","toggle visibility","appear","disappear"], suggestions:[
      [["Visibility"],"Show, hide, or toggle a node's visibility."],
      [["Color / Transparency"],"Change color or transparency for a 2D/UI node."] ] },
    { id:"property", terms:["property","change property","set property","color","scale","size","position value"], suggestions:[
      [["Inspector Properties"],"Set supported properties on another node."],
      [["Set Transform"],"Set position, rotation, or scale values."],
      [["Tween"],"Change a property smoothly over time."] ] }
  ];

  // Curated beginner game-mechanic phrases. These are intentionally kept in
  // one data block so new classroom-language misses can be added without
  // scattering special cases through the ranking code. Phrase matches receive
  // a stronger boost than individual vocabulary words because the combination
  // carries more meaning (for example, "moving platform" is more specific than
  // either "moving" or "platform" by itself).
  const COMMON_MECHANICS = [
    { id:"movement_modes", phrases:["run","running","sprint","sprinting","crouch","crouching","duck","sneak","sneaking","crawl","crawling","walk","walking","change speed","movement speed"], suggestions:[
      [["Modify Variable"],"Change a speed variable or a movement flag for walking, running, sprinting, or crouching; use that variable in the movement brick."],
      [["Animation","Sprite Animation"],"Play the matching movement or crouch animation."],
      [["Input"],"Detect the run, sprint, crouch, or walk action."],
      [["Position 2D","Position"],"Use the movement speed variable to control movement."] ] },
    { id:"character_animation", phrases:["run","running","sprint","sprinting","crouch","crouching","duck","sneak","sneaking","walk","walking","idle","jump","jumping","land","landing","fall","falling","roll","rolling","dodge","dodging","dash","dashing","slide","sliding","crawl","crawling","climb","climbing","swim","swimming","attack","attacking","melee","reload","reloading","equip","unequip","die","dies","death","dying","hurt","hit reaction","emote","dance"], suggestions:[
      [["Animation","Sprite Animation"],"Play an AnimationPlayer animation for this action, or a sprite animation in 2D."],
      [["Animation State"],"Use an AnimationTree state for character animations and transitions when the character has an AnimationTree."] ] },

    { id:"surface_attachment", phrases:["attach","detach","climb wall","attach to surface","surface attachment","stick to surface","stick to wall","stick arrow in wall","arrow sticks","arrow hits wall","sticky projectile","magnetic boots","wall walking","walk on walls","walk on ceiling","cling to wall","attach to moving platform","ride moving surface","detach from surface","push off wall"], suggestions:[
      [["Surface Attachment"],"Attach a RigidBody or CharacterBody to a touching physics surface. Choose Detach to release it; Follow Surface makes it ride a moving surface."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect contact before attaching; an object must be physically touching the surface."],
      [["Surface Check"],"For characters, check floor, wall, or ceiling contact before attaching."] ] },
    { id:"balance_rail", phrases:["balance on rail","balance on railing","walk on railing","balance beam","tightrope","rail balance"], suggestions:[
      [["Surface Attachment"],"On a 3D character, enable Allow Movement and Balance Assist, then choose a Path3D along the rail's center."],
      [["Character Physics"],"Keep the character's physics chain running while movement follows the attached surface."] ] },
    { id:"parent_object", phrases:["parent","reparent","attach weapon","equip weapon","hold weapon","carry object","pick up object","attach to hand","attach to bone","drop held object","unparent","detach child"], suggestions:[
      [["Parent"],"Change an object's parent to carry or equip it, or detach it from its parent. This changes hierarchy; use Surface Attachment for physical contact."],
      [["Set Transform"],"Adjust the held object's position, rotation, or scale after parenting."] ] },
    { id:"object_groups", phrases:["group","tag enemy","tag objects","team","enemy team","friendly fire","filter by group","add to group","remove from group"], suggestions:[
      [["Group"],"Add, remove, or change a node's group membership for teams and detection filters."],
      [["Proximity 2D","Proximity"],"Filter nearby targets by group."] ] },
    { id:"preload_assets", phrases:["preload","preload scene","loading lag","spawn lag","first spawn stutter","warm up resources"], suggestions:[
      [["Preload"],"Load scenes and resources before gameplay needs them to reduce first-use loading delays."],
      [["Object Pool"],"Reuse repeatedly spawned objects instead of creating a fresh instance every time."] ] },
    { id:"particles_effect", phrases:["particles","explosion","smoke","sparks","muzzle flash","dust trail","fire effect"], suggestions:[
      [["Particles"],"Start or stop a particle effect for an explosion, smoke, sparks, or a muzzle flash."],
      [["2D Audio","3D Audio"],"Play a sound alongside the effect."] ] },
    { id:"light", phrases:["light","flashlight","torch","dim light","light color"], suggestions:[
      [["Inspector Properties"],"Change a 3D light's energy, color, or visibility."] ] },
    { id:"environment", phrases:["day night cycle","fog","ambient light","sky color","world environment"], suggestions:[
      [["Inspector Properties"],"Change environment settings such as fog, background, and ambient lighting."] ] },
    { id:"split_screen", phrases:["split screen","splitscreen","local multiplayer","two player camera","couch co op"], suggestions:[
      [["Split Screen"],"Create multiple local player views with separate cameras."] ] },
    { id:"random_value", phrases:["random number","random value","randomize variable","random integer","random float","random position"], suggestions:[
      [["Random"],"Generate a random value and store it in a variable."],
      [["Delay"],"Control how often a new value is generated."] ] },
    { id:"chance_trigger", phrases:["random chance","probability","chance to drop","random loot","sometimes activate"], suggestions:[
      [["Random Chance"],"Use a probability check to decide whether the chain fires."],
      [["Delay"],"Control how often the chance is tested."] ] },
    { id:"action_state", phrases:["action finished","action completed","action active","action is running","wait for action","actuator active"], suggestions:[
      [["Action Active"],"Check the state of a named action instance on this node."] ] },
    { id:"movement_detected", phrases:["movement detected","when moving","when stopped","footsteps","footstep sound","detect movement"], suggestions:[
      [["Movement Detected"],"Detect movement direction and speed, including when an object starts or stops moving."],
      [["2D Audio","3D Audio"],"Play movement or footstep sounds when the movement trigger fires."] ] },
    { id:"rigid_body_state", phrases:["freeze rigid body","unfreeze rigid body","freeze physics","stop physics","rigid body mode","make object bounce","bounciness"], suggestions:[
      [["Physics"],"Change supported rigid-body physics settings."],
      [["Inspector Properties"],"Set an exposed physics property on a chosen node."] ] },
    { id:"physics_spin", phrases:["torque","spin rigid body","spin physics object","angular force"], suggestions:[
      [["Torque"],"Apply rotational force to a 3D rigid body."],
      [["Always"],"Keep the torque chain active for a continuous rotational force."] ] },
    { id:"soft_body", phrases:["soft body","softbody","deform mesh","push soft body","soft body impulse"], suggestions:[
      [["Soft Body Point Force"],"Apply a continuing force to a selected SoftBody3D point."],
      [["Soft Body Point Impulse"],"Apply a one-time impulse to a selected SoftBody3D point."] ] },
    { id:"ui_focus", phrases:["focus","keyboard menu","controller menu","selected button","focus button","menu navigation"], suggestions:[
      [["Focus"],"Move keyboard or controller focus to a UI Control."],
      [[{title:"Button",kind:"Triggers"}],"Detect a button being pressed, hovered, or focused."] ] },
    { id:"ui_slider", phrases:["slider","volume slider"], suggestions:[
      [["Slider"],"Set or adjust a Slider's value."] ] },
    { id:"ui_scroll", phrases:["scroll","scroll panel"], suggestions:[
      [["Scroll"],"Set a ScrollContainer's horizontal or vertical scroll position."] ] },
    { id:"ui_tab", phrases:["tab","switch tab"], suggestions:[
      [["Tab"],"Choose the active tab."] ] },
    { id:"ui_popup", phrases:["popup"], suggestions:[
      [["Popup"],"Show, hide, or toggle a popup dialog."] ] },
    { id:"ui_window", phrases:["window","show window","hide window"], suggestions:[
      [["Window"],"Show, hide, or control a Window node."] ] },
    { id:"transform_size", phrases:["scale object","resize object","grow object","shrink object","squash and stretch"], suggestions:[
      [["Set Transform"],"Change a node's position, rotation, or scale."],
      [["Scale 2D"],"Change a 2D object's scale, with an optional tween."] ] },
    { id:"moving_platform", setup:"moving_platform", phrases:["moving platform","platform moves","platform move","move platform","back and forth platform","platform back and forth","platform between points","platform between waypoints","elevator","lift platform","moving elevator"], suggestions:[
      [["Path Follow"],"Move the platform repeatedly through a sequence of points or along a Path3D curve."],
      [["Tween"],"Smoothly animate a platform property or transform when a waypoint path is not needed."],
      [["Always"],"Keep continuous platform movement logic active when the behavior should run all the time."] ] },
    { id:"enemy_patrol", phrases:["enemy patrol","monster patrol","npc patrol","guard patrol","patrol between points","patrol between waypoints","walk between points","walk between waypoints","follow patrol route"], suggestions:[
      [["Path Follow"],"Move an enemy or NPC through a predefined patrol route."],
      [["Delay"],"Pause at patrol points before continuing."],
      [["Rotate Towards"],"Turn the patrolling character toward its next target when needed."] ] },
    { id:"rotating_platform", phrases:["rotating platform","spinning platform","platform rotates","platform spins","spin object","rotating object"], suggestions:[
      [["Set Transform"],"Change rotation values on a platform or object."],
      [["Tween"],"Animate rotation smoothly over time."],
      [["Always"],"Keep a continuously rotating object updating."] ] },
    { id:"falling_platform", phrases:["falling platform","platform falls","drop platform","platform drops","breakaway platform"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player reaches or stands on the platform."],
      [["Delay"],"Wait briefly before the platform falls."],
      [["Set Transform"],"Move the platform downward after it is triggered."] ] },
    { id:"disappearing_platform", phrases:["disappearing platform","platform disappears","vanishing platform","platform vanishes","temporary platform"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player reaches the platform."],
      [["Delay"],"Control how long the platform remains before disappearing or returning."],
      [["Visibility"],"Show or hide the platform."],
      [["Inspector Properties"],"Change a platform property such as collision state when it disappears."] ] },
    { id:"jump_pad", setup:"jump_pad", blocks:["character_animation"], phrases:["jump pad","bounce pad","spring pad","launch pad","bounce player","launch player"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"On the player: detect the pad (in a jump_pad group) touching the player's Feet Area."],
      [["Character Jump"],"On the player: launch upward. Turn on Ignore Jump Limit so the pad works even mid-air."],
      [["Character Physics"],"Keep the player's gravity chain running; its Gravity Strength must match Character Jump's."] ] },
    { id:"locked_door", setup:"locked_door", phrases:["locked door","key opens door","open door with key","door needs key","unlock door","key door","key card","keycard","key card door"], suggestions:[
      [["Compare Variable","Variable"],"Check whether the player has the required key or condition."],
      [[{title:"Inventory",kind:"Triggers"}],"If keys go in the inventory, check it with Has Item Key."],
      [["Animation"],"Play the door opening animation after it unlocks."],
      [["Inspector Properties"],"Change the door's state or collision-related properties after unlocking."] ] },
    { id:"switch_door", phrases:["switch opens door","button opens door","lever opens door","pressure plate opens door","floor switch","pressure plate","door switch"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect a player or object activating a pressure plate or trigger."],
      [["Input"],"Detect an interact action for a button, switch, or lever."],
      [["Signal Send"],"Tell the door that the switch or plate was activated."],
      [["Animation"],"Play the door opening or closing animation."] ] },
    { id:"interact_prompt", phrases:["press e to interact","press button to interact","interact with object","use object","activate object","talk to npc","talk to character"], suggestions:[
      [["Interact"],"3D: put it on the object; it fires when the player is close, facing it, and presses the action, and shows a prompt."],
      [["Input"],"Detect the player's interact/use action."],
      [["Proximity"],"Check that the player is close enough to interact."],
      [["Signal Send"],"Notify the target object that the interaction happened."] ] },
    { id:"pickup_item", setup:"pickup", phrases:["pick up item","pickup item","collect item","collect coin","collect gem","pick up key","pickup key","health pickup","ammo pickup","power up","powerup","coin","coins","gem","gems","collectible","collectibles","pick up coin","pickup coin","collect coins"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player reaches the collectible."],
      [["Modify Variable"],"Record the item, health, ammo, score, or inventory change."],
      [[{title:"Inventory",kind:"Actions"}],"Add the item to the inventory, where it stacks and shows in the inventory grid."],
      [["Visibility"],"Hide the collected object after pickup."],
      [["Edit Object"],"Remove or otherwise change the collected object when appropriate."] ] },
    { id:"unique_pickup", phrases:["only collect once","dont collect twice","don't collect twice","prevent duplicate item","no duplicate item","add item once","unique inventory item"], suggestions:[
      [["Compare Variable","Variable"],"Check that the Array does not already contain the item."],
      [["Modify Variable"],"Add the item only after the comparison succeeds."] ] },
    { id:"checkpoint", setup:"checkpoint", phrases:["checkpoint","save point","respawn point","return to checkpoint","go back to checkpoint","respawn at checkpoint"], suggestions:[
      [["Get Transform"],"Read and remember a checkpoint position or transform."],
      [["Set Transform"],"Move the player back to the saved checkpoint transform."],
      [["Modify Variable"],"Store checkpoint state or which checkpoint is active."],
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player reaches a checkpoint."] ] },
    { id:"teleporter", phrases:["teleporter","teleport","portal","warp","warp point","move player instantly","teleport player"], suggestions:[
      [["Teleport"],"Instantly move the player or object to a destination node or coordinates."],
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player enters a teleporter or portal."],
      [["Signal Send"],"Trigger teleport behavior on another object or logic chain when useful."] ] },
    { id:"next_level", phrases:["next level","change level","change scene","load level","go to next scene","restart level","restart scene","return to menu","main menu"], suggestions:[
      [["Scene"],"Change, reload, or manage the current scene for level and menu transitions."],
      [[{title:"Collision",kind:"Triggers"}],"Detect a level exit or goal trigger when the transition is world-based."],
      [["Input"],"Detect a button/action that starts the scene change."] ] },
    { id:"shoot_projectile", setup:"projectile", phrases:["shoot bullet","fire bullet","shoot projectile","fire projectile","shoot weapon","fire weapon","gun shoots","spawn bullet","spawn projectile"], suggestions:[
      [["Edit Object"],"Choose Add Object, select the projectile scene and muzzle spawn point, then set initial velocity and lifespan."],
      [["Input"],"Detect the fire action when the player controls the weapon."],
      [["Object Pool"],"Spawn and reuse bullets or projectiles efficiently."],
      [[{title:"Collision",kind:"Triggers"}],"Detect projectile impacts."],
      [["Modify Variable"],"Track ammo, health, or damage values when needed."] ] },
    { id:"enemy_shoots", phrases:["enemy shoots player","enemy fires at player","turret shoots player","enemy projectile","enemy gun"], suggestions:[
      [["Edit Object"],"Spawn the projectile scene from the enemy's muzzle using Add Object and initial velocity."],
      [["Proximity"],"Decide when the player is close enough for the enemy to attack."],
      [["Raycast Hit"],"Optionally check line of sight before firing."],
      [["Rotate Towards"],"Aim the enemy toward the player."],
      [["Object Pool"],"Spawn reusable enemy projectiles efficiently."] ] },
    { id:"take_damage", setup:"hurtbox", phrases:["take damage","lose health","hurt player","damage player","player hurt","player takes damage","damage enemy","enemy takes damage","player gets hurt"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect contact, projectile, or hazard hits."],
      [["Modify Variable"],"Decrease the target's health value."],
      [["Compare Variable","Variable"],"Check for zero health or other damage thresholds."] ] },
    { id:"health_bar", setup:"health_bar", phrases:["health bar","hp bar","life bar","show health","display health"], suggestions:[
      [["Progress Bar"],"Display health as a changing bar in the UI."],
      [["Get Variable"],"Read the gameplay health value for display logic."],
      [["Modify Variable"],"Maintain the health value that the display represents."] ] },
    { id:"score_display", phrases:["score display","show score","display score","score text","points display","points on screen"], suggestions:[
      [["Text"],"Display the current score or points in the UI."],
      [["Get Variable"],"Read the gameplay score value for display logic."],
      [["Modify Variable"],"Increase, decrease, or assign the score value."] ] },
    { id:"countdown", phrases:["countdown","countdown timer","time limit","wait seconds","after a few seconds","every few seconds","repeat every","cooldown"], suggestions:[
      [["Delay"],"Wait for a duration or repeat logic at an interval."],
      [["Modify Variable"],"Store a visible countdown value when the game needs one."],
      [["Text"],"Display a countdown or remaining time in the UI."] ] },
    { id:"enemy_chase", setup:"enemy_chase", phrases:["enemy chase","chase player","chase the player","enemy chase player","enemy chases player","monster chase player","npc follows player","enemy follows player","bad guy follows player","enemy comes after player"], suggestions:[
      [["Proximity"],"Decide when the player is close enough for the enemy to react."],
      [["Steering"],"Move or pathfind the enemy toward the player."],
      [["Rotate Towards"],"Keep the enemy facing its target."],
      [["Raycast Hit"],"Optionally require clear line of sight before chasing."] ] },
    { id:"camera_follow", phrases:["camera follows player","follow camera","camera follow","third person camera","3rd person camera","camera tracks player"], suggestions:[
      [["Smooth Follow Camera"],"Have the camera smoothly follow a target."],
      [["3rd Person Camera"],"Use a third-person camera setup around the player."],
      [["Set Camera"],"Choose or switch the active camera when needed."] ] },
    { id:"third_person", setup:"third_person", phrases:["third person camera","3rd person camera","third person game","third person controller","orbit camera","camera orbits player","over the shoulder camera","over shoulder camera"], suggestions:[
      [["3rd Person Camera"],"Orbit the camera around the player with the mouse or right stick."],
      [["Look At Input"],"Turn on Camera Relative so the character faces the way it moves."],
      [["Position"],"Turn on Camera Relative so movement follows the camera's direction."] ] },
    { id:"camera_walls", phrases:["camera goes through walls","camera clips through wall","camera inside wall","camera collision","camera wall collision","avoid walls","camera avoid walls","camera stops at walls","camera zooms in","camera behind pillar","spring arm"], suggestions:[
      [["3rd Person Camera"],"Turn on Avoid Walls; Narrow Obstacle Width lets the camera look past pillars and posts."] ] },
    { id:"first_person", phrases:["first person","first person controls","fps","fps controls","fps look","fps camera"], suggestions:[
      [[{title:"Mouse",kind:"Actions"}],"Use Mouse Look mode for first-person camera motion. Set X Target for yaw and Y Target for the camera or pitch pivot."] ] },
    { id:"mouse_look", phrases:["mouse look","look around with mouse","look around with the mouse","turn camera with mouse","first person look","first person camera","fps camera","aim with mouse"], suggestions:[
      [[{title:"Mouse",kind:"Actions"}],"Use Mouse Look mode to turn the player or camera with the mouse."],
      [["3rd Person Camera"],"Orbit a third-person camera around the player with the mouse or right stick."] ] },
    { id:"camera_smooth", phrases:["camera stutter","camera stutters","camera jitter","camera jittery","jittery camera","choppy camera","camera not smooth","mouse look jitter"], suggestions:[
      [["3rd Person Camera"],"Keep Smooth Physics Motion on; Apply Code turns on physics interpolation."],
      [[{title:"Mouse",kind:"Actions"}],"Keep Enable Physics Interpolation on for Mouse Look."] ] },
    { id:"hazard", setup:"hurtbox", phrases:["lava","spikes","spike","spike trap","acid","poison pool","saw blade","trap","hazard","electric fence","spikes hurt player","lava hurts player","hazard damages player","damage zone","kill zone","death zone","instant death"], suggestions:[
      [[{title:"Collision",kind:"Triggers"}],"Detect when the player enters or touches the hazard."],
      [["Modify Variable"],"Reduce health or lives when the hazard is triggered."],
      [["Compare Variable","Variable"],"Check whether damage caused a death or fail condition."] ] },
    { id:"spawn_waves", phrases:["spawn enemies","enemy spawner","spawn enemy","enemy wave","wave of enemies","spawn every few seconds","respawn enemy"], suggestions:[
      [["Object Pool"],"Create and reuse enemies efficiently when many may be spawned."],
      [["Delay"],"Control spawn timing or intervals."],
      [["Edit Object"],"Use Add Object to spawn an enemy scene at a chosen spawn point."],
      [["Random Chance"],"Optionally decide whether a scheduled spawn occurs."] ] },
    { id:"win_condition", phrases:["win condition","player wins","beat level","complete level","finish level","all enemies defeated","collect all"], suggestions:[
      [["Compare Variable","Variable"],"Check whether the required score, count, state, or objective has been reached."],
      [["Scene"],"Move to a results screen, next level, or other scene after winning."],
      [["Signal Send"],"Notify other logic that the win condition has been met."] ] },
    { id:"death_cleanup", setup:"hurtbox", blocks:["character_animation"], phrases:["die","dies","dying","death","dead","enemy dies","enemy death","player dies","player death","kill enemy","remove defeated enemy"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect what causes the death: a hazard, enemy, or projectile touching the character's Hurtbox Area."],
      [["Edit Object"],"Choose End Object to remove this defeated object. End Delay can leave time for a death animation before removal."],
      [["Compare Variable","Variable"],"Check whether health or lives have reached zero before triggering death logic."],
      [["Animation"],"Play a death animation before removing the object when needed."] ] },
    { id:"game_over", phrases:["game over","lose condition","player loses","out of lives","zero health","player dies","player death"], suggestions:[
      [["Compare Variable","Variable"],"Check for zero health, zero lives, or another failure condition."],
      [["Scene"],"Reload the level or switch to a game-over scene."],
      [["Animation"],"Play a death or failure animation before the transition when needed."] ] }
    ,
    // --- Hazards, death, and damage -------------------------------------
    { id:"player_killed", setup:"hurtbox", hideBricks:["Raycast Hit","Raycast Hit 2D"], phrases:["enemy kill player","enemy kills player","enemy killed player","player killed","killed by enemy","enemy touches player","touch enemy","touching enemy","hit by enemy","player gets hit","player get hit",], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the enemy or its attack touching the player's Hurtbox Area. Filter by the enemy's group."],
      [["Modify Variable"],"Lower the player's health or lives."],
      [["Compare Variable","Variable"],"In a second chain, check whether health has reached zero."],
      [["Scene"],"Reload the level, or use Teleport to send the player back to a checkpoint."],
      [["Hit Stop"],"Add a short freeze so the hit feels strong."] ] },
    { id:"fall_out", setup:"kill_zone", phrases:["fall off map","fall off the map","fall off level","fall off the level","fall off the edge","fall off edge","fall off platform","fall into pit","fall in pit","fall in a pit","bottomless pit","pit","out of bounds","fall out of world","fall out of the world","fall forever","falling forever","fell off"], blocks:["physics","character_animation"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the player's Hurtbox entering a large KillZone Area under the level. Turn on Detect Areas."],
      [["Teleport 2D","Teleport"],"Send the player back to the start or the last checkpoint."],
      [["Scene"],"Or reload the whole level."],
      [["Modify Variable"],"Take away a life when the player falls."] ] },
    { id:"invincibility", hideBricks:["Raycast Hit","Raycast Hit 2D"], phrases:["invincibility","invincible","invulnerable","i frames","iframes","invincibility frames","immune after hit","temporary invincibility","after getting hit","after being hit","mercy invincibility"], suggestions:[
      [["State"],"Switch to a Hurt state where the damage chain doesn't run, then switch back."],
      [["Status Effect"],"Apply Invincible for a few seconds: Slow Down and Stunned can't be applied meanwhile."],
      [["Delay"],"Or decide how long the invincibility lasts with a Delay."],
      [["Object Flash"],"Blink the character so the player can see it is invincible."],
      [["Modify Variable"],"Or keep an is_invincible flag and check it in the damage chain."] ] },
    { id:"knockback", hideBricks:["Raycast Hit","Raycast Hit 2D"], phrases:["knockback","knock back","knocked back","pushed back","push back when hit","bounce back when hit"], blocks:["physics"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the hit that causes the knockback."],
      [["Character Jump 2D","Character Jump"],"For characters, a small jump with Ignore Jump Limit on gives an upward knockback pop."],
      [["Impulse 2D","Impulse"],"For RigidBody objects, push them away from the hit."],
      [["Hit Stop"],"Freeze for a moment before the knockback to sell the impact."] ] },
    { id:"melee_attack", setup:"melee", phrases:["melee","melee attack","sword","sword attack","swing sword","sword swing","punch","kick attack","hitbox","hit box","attack hitbox","axe attack","bite attack"], suggestions:[
      [["Melee Hitbox"],"One brick for the swing: turns the hitbox Area on for a moment and sends hit (with the damage) to everything it touches."],
      [["Input"],"Detect the attack button (Just Pressed)."],
      [["Animation","Sprite Animation"],"Play the swing animation from the same gate."],
      [[{title:"Signal Receive",kind:"Triggers"}],"On the enemy: receive hit and store the damage."],
      [["Knockback 2D","Knockback"],"Push the enemy away from the attacker (Away From: Signal Sender)."],
      [["Hit Stop"],"Freeze briefly when the hit lands."] ] },
    { id:"rope_line", phrases:["rope","swing","swing on rope","rope swing","vine","grapple","grappling hook","hookshot","hook shot","chain","laser","laser beam","beam","tether","leash","draw line","draw a line","line between","bungee","wrecking ball","tetherball"], suggestions:[
      [["Line Between"],"Stretch a line between two points every frame. Tick Constrain for a rope this node can swing from."],
      [["Edit Object"],"Fire the hook; Line Between's To: Last Spawned Object draws the chain to it."],
      [["State"],"Switch to a Swinging state; leaving it lets go of the rope."] ] },
    { id:"boomerang", phrases:["boomerang","throw and return","comes back","return to player","recall","call back"], suggestions:[
      [["Edit Object"],"Add Object with Projectile and Return To Thrower on."],
      [["Modify Variable"],"Set the Return When True variable to call it back on a button press."] ] },
    { id:"carry_throw", phrases:["pick up","pickup and throw","carry","carry object","throw object","throw pot","hold object","lift","drop object"], suggestions:[
      [["Parent"],"On the object: Set Parent to a HoldPoint with Snap To Parent and Hold Still; Remove Parent with a Throw Velocity."],
      [[{title:"Interact",kind:"Triggers"}],"Pick it up when the player presses interact next to it."],
      [["State"],"A Held state for the throw/drop chain."] ] },
    { id:"rts_select", phrases:["rts","strategy game","select units","unit selection","box select","drag select","selection box","select all units","command units","move selected units"], suggestions:[
      [["Select"],"Click or drag a box to select units (on one node, with Always)."],
      [[{title:"Group",kind:"Triggers"}],"On each unit: In Group selected → Highlight."],
      [["Mouse"],"Move To Mouse Click with Selected Units Only sends selected units where you click."] ] },
    { id:"platformer_feel", phrases:["coyote time","coyote","jump buffer","buffered jump","variable jump","short hop","hold to jump higher","tap jump"], suggestions:[
      [["Character Jump 2D","Character Jump"],"Turn on Coyote Time, Jump Buffer or Variable Jump."] ] },
    { id:"room_camera", phrases:["room camera","zelda camera","metroid camera","camera rooms","camera per room","keep camera in room"], suggestions:[
      [["Smooth Follow Camera"],"Set Room Group: Area3D boxes over each room keep the view inside the room the player is in."] ] },
    { id:"once_when_true", phrases:["only once","fire once","happen once","when health reaches zero","just became true","drop loot"], suggestions:[
      [[{title:"Compare Variable",kind:"Triggers"}],"Turn on Just Became True so it fires only on the frame the comparison turns true."] ] },
    { id:"status_effects", phrases:["speed boost","speed up","slow down","slowed","freeze spell","frozen","stun","stunned","power up effect","temporary boost","mushroom boost","status effect"], suggestions:[
      [["Status Effect"],"Speed Up, Slow Down, Stunned or Invincible for a while; Character and Vehicle Physics react by themselves."],
      [[{title:"Status Effect",kind:"Triggers"}],"React when an effect starts, ends or while it lasts."] ] },
    { id:"race_position", phrases:["race position","place in race","1st place","first place","leaderboard","ranking","rank players","who is winning","scoreboard place"], suggestions:[
      [["Rank"],"This node's place in a group by checkpoint progress or a score variable: 1, 1st, of 8."],
      [[{title:"Checkpoint",kind:"Triggers"}],"Every racer needs one for Checkpoint Progress ranking."] ] },
    { id:"enemy_attacks", setup:"hurtbox", phrases:["enemy attacks player","enemy attack player","enemy attack","enemy hits player","enemy damages player","enemy hurts player","monster attacks player"], suggestions:[
      [["Proximity 2D","Proximity"],"Start the attack when the player is close enough."],
      [["Animation","Sprite Animation"],"Play the enemy's attack animation."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"On the player: detect the enemy's attack touching its Hurtbox."],
      [["Modify Variable"],"Lower the player's health."],
      [["Delay"],"Add a cooldown between attacks."] ] },
    { id:"loot_drop", phrases:["enemy drops loot","drop loot","drops loot","loot drop","drops item","drop item","drop an item","drop coin","drops coin","item drop","drop on death"], suggestions:[
      [["Random Chance"],"Roll whether this enemy drops something."],
      [["Edit Object"],"Use Add Object to spawn the item scene where the enemy is, before it is removed."],
      [["Compare Variable","Variable"],"Only drop when the enemy's health reaches zero."],
      [["Edit Object"],"Then use End Object (with a short End Delay) to remove the enemy."] ] },
    { id:"turret", phrases:["turret","sentry","sentry gun","cannon","auto turret","tower shoots","turret shoots"], suggestions:[
      [["Proximity"],"Notice targets in range (filter by group, for example player or enemy)."],
      [["Rotate Towards"],"Aim the turret at the nearest target in that group."],
      [["Delay"],"Fire on a repeating interval instead of every frame."],
      [["Edit Object"],"Spawn a projectile from a Muzzle point with Add Object."],
      [["Raycast Hit"],"Optionally only fire when there is a clear line of sight."] ] },
    { id:"explosion_damage", phrases:["grenade","bomb","explosion damage","explode","exploding","blast radius","area damage","explosive barrel","landmine","mine explodes"], suggestions:[
      [["Delay"],"Count down the fuse."],
      [["Particles"],"Play the explosion effect."],
      [["Proximity"],"Find everything in the blast radius by group."],
      [["Signal Send"],"Tell the objects in range that they were hit, so their own chains can take damage."],
      [["Screen Shake"],"Shake the camera for impact."],
      [["Edit Object"],"Remove the bomb with End Object after it explodes."] ] },

    // --- Movement ---------------------------------------------------------
    { id:"dash", phrases:["dash","dashing","air dash","quick dodge","burst of speed","speed boost","speed burst","sprint burst"], suggestions:[
      [["Input"],"Detect the dash button."],
      [["Modify Variable"],"Raise the speed variable your movement brick uses."],
      [["Delay"],"Set the speed back after a short time and add a cooldown."],
      [["Position 2D","Position"],"Move with the speed variable so the dash takes effect."] ] },
    { id:"wall_jump", phrases:["wall jump","wall jumping","jump off wall","jump off the wall","wall slide","wall sliding"], suggestions:[
      [["Surface Check"],"Check that the character is touching a wall."],
      [["Character Jump 2D","Character Jump"],"Jump off the wall. Reset Jump Count when touching the wall, or turn on Ignore Jump Limit."],
      [["Input"],"Detect the jump button."] ] },
    { id:"ladder", phrases:["ladder","climb ladder","climbing ladder","climb a ladder","climb up","climb vine","vine"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the player inside the ladder's Area."],
      [["State"],"Switch to a Climbing state where the normal gravity chain doesn't run."],
      [["Position 2D","Position"],"Move up and down with the climb input while in that state."],
      [["Input"],"Detect up/down and jump to leave the ladder."] ] },
    { id:"swim", phrases:["swim","swimming","underwater","under water","water zone","in water","enter water","dive","diving"], suggestions:[
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the player entering and leaving the water Area."],
      [["State"],"Switch to a Swimming state with its own movement chain."],
      [["Character 2D Physics","Character Physics"],"Use lower gravity and fall speed in the Swimming state."],
      [["Audio FX"],"Muffle sounds while underwater, then remove the effect when leaving."] ] },
    { id:"push_box", phrases:["push box","pushable box","push crate","pushable crate","push block","push object","push a box","move box"], suggestions:[
      [["Physics"],"Make the box a RigidBody and tune its mass so the player can push it."],
      [["Impulse 2D","Impulse"],"Or push it with an impulse when the player touches it."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the box landing on a pressure plate."] ] },
    { id:"car", phrases:["car","drive car","drive a car","vehicle","kart","go kart","truck","racing game","race car"], hideBricks:["Game"], suggestions:[
      [["Vehicle Physics"],"3D: kart driving with gas, brake, steering, grip, drifting and mini-turbos (use with Always)."],
      [["Input"],"Detect accelerate, brake, and steering actions."],
      [["Position 2D","Position"],"Move forward along the car's facing for a simple arcade car."],
      [["Rotation 2D","Rotation"],"Turn the car with the steering input."],
      [["Character 2D Physics","Character Physics"],"Keep gravity and ground contact on a CharacterBody car."] ] },
    { id:"weather", phrases:["rain","snow","weather","snowing","raining","storm"], suggestions:[
      [["Particles"],"Start or stop a particle system for rain or snow."],
      [["Inspector Properties"],"Darken the sky or add fog through the WorldEnvironment."],
      [["2D Audio"],"Play a looping rain or wind sound."] ] },

    // --- Game flow --------------------------------------------------------
    { id:"time_limit", phrases:["timer runs out","time runs out","timer run out","time run out","out of time","time is up","times up","race the clock","beat the clock","time limit"], blocks:["move","movement_modes","character_animation"], suggestions:[
      [["Timer"],"Start Countdown with a time limit; Store Time In keeps a variable for the HUD."],
      [[{title:"Timer",kind:"Triggers"}],"Finished fires once when the countdown reaches 0."],
      [["Delay"],"Or count down once per second with Repeat on."],
      [["Scene"],"Reload the level or go to a game-over scene when time is up."],
      [["Text"],"Show the remaining time on the HUD."] ] },
    { id:"stopwatch", phrases:["stopwatch","speedrun timer","count up timer","elapsed time","how long it took","track time","lap time","level timer"], suggestions:[
      [["Timer"],"Start Stopwatch counts up; Lap records lap times and the best lap."],
      [["Delay"],"Or tick once per second with Repeat on."],
      [["Text"],"Show the time on the HUD."],
      [["Save / Load"],"Save a best time between play sessions."] ] },
    { id:"start_countdown", phrases:["countdown 3 2 1","3 2 1 go","ready set go","start countdown","race countdown"], suggestions:[
      [["Timer"],"Start Countdown 3 once when the scene starts."],
      [[{title:"Timer",kind:"Triggers"}],"Each Second shows 3, 2, 1; Finished says GO and lets the players move."],
      [["Text"],"Show 3, 2, 1, Go on screen."],
      [["State"],"Switch from a Waiting state to a Playing state so controls only work after Go."] ] },
    { id:"lives_respawn", setup:"checkpoint", blocks:["character_animation"], phrases:["respawn","respawn after death","respawn player","lose a life","lose life","extra life","1 up","one up","lives counter","out of lives"], suggestions:[
      [["Modify Variable"],"Subtract a life and reset health."],
      [["Teleport 2D","Teleport"],"Move the player back to the spawn point or last checkpoint."],
      [["Compare Variable","Variable"],"Check for zero lives to trigger game over."],
      [["Scene"],"Reload the level or show a game-over scene when lives run out."] ] },
    { id:"finish_line", phrases:["finish line","goal line","reach the goal","reach goal","end of level","level exit","goal flag","lap","laps","race lap","count laps","cross the line"], suggestions:[
      [[{title:"Checkpoint",kind:"Triggers"}],"3D races: checkpoints in order count laps, finish, wrong way and best laps."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the player crossing the finish Area."],
      [["Modify Variable"],"Count laps or mark the level as finished."],
      [["Compare Variable","Variable"],"Check whether enough laps are done."],
      [["Scene"],"Load the next level or a results screen."] ] },
    { id:"pause_menu", setup:"pause_menu", phrases:["pause menu","pause game","pause the game","pause screen","resume game","escape menu","pause"], suggestions:[
      [["Game"],"Pause, Unpause, or Toggle Pause the game."],
      [["Input"],"Detect the pause action (for example Escape)."],
      [["Visibility"],"Show and hide the pause panel."],
      [[{title:"Button",kind:"Triggers"}],"Detect Resume and Quit button presses."],
      [["Audio FX"],"Optionally muffle the music while paused."] ] },
    { id:"cutscene", phrases:["cutscene","cut scene","cinematic","intro scene","story scene","camera fly through"], suggestions:[
      [["Animation"],"Animate the camera and characters with an AnimationPlayer."],
      [["Set Camera"],"Switch to the cutscene camera and back."],
      [["State"],"Use a Cutscene state so player controls don't run."],
      [["Signal Send"],"Tell other objects when the cutscene ends."] ] },

    // --- UI and meta ------------------------------------------------------
    { id:"crosshair", phrases:["crosshair","reticle","aim dot","aiming reticle"], suggestions:[
      [["Visibility"],"Show the crosshair only while aiming. The crosshair itself is a TextureRect centered on a CanvasLayer."],
      [[{title:"Mouse",kind:"Actions"}],"Hide and capture the cursor so the crosshair replaces it."] ] },
    { id:"dialogue", phrases:["dialogue","dialog","dialog box","dialogue box","conversation","speech bubble","text box","npc dialogue","npc talk","talk to npc","branching dialogue","dialogue choices","dialog choices","player responses","cutscene text","sign text"], suggestions:[
      [["Dialog"],"Play the conversation one line at a time, with optional player responses that branch."],
      [["Input"],"Advance to the next line with a Just Pressed key."],
      [[{title:"Button",kind:"Triggers"}],"Advance with the dialog box's Next button (on a UI node)."],
      [["Proximity 2D","Proximity"],"Only allow talking when the player is close."],
      [["Signal Receive"],"React when the conversation ends (Send Signal At End)."] ] },
    { id:"shop", phrases:["shop","buy item","vendor","merchant","purchase","spend coins","buy upgrade"], suggestions:[
      [[{title:"Button",kind:"Triggers"}],"Detect the Buy button press."],
      [[{title:"Inventory",kind:"Triggers"}],"Check the inventory holds enough coins (Has Item, Amount)."],
      [[{title:"Inventory",kind:"Actions"}],"Remove the coins and add the bought item."],
      [["Compare Variable","Variable"],"Check the player has enough coins."],
      [["Modify Variable"],"Take the coins and give the item or upgrade."],
      [["Text"],"Update the coin count on screen."] ] },
    { id:"inventory_screen", phrases:["inventory screen","inventory grid","inventory ui","inventory menu","show inventory","item grid","item slots","hotbar","drag items","drag and drop items","stack items","item stacks","use item","drink potion","use potion","item count","how many items"], suggestions:[
      [[{title:"Inventory",kind:"Actions"}],"Show In Grid keeps a grid of slots showing the inventory, with drag-and-drop; Use Clicked Slot uses the clicked item."],
      [[{title:"Inventory",kind:"Triggers"}],"Slot Clicked reacts to a click on an item; Has Item with Store Count gives how many there are."],
      [["Visibility"],"Open and close the inventory screen with a key."],
      [["Text"],"Show an item count on screen."] ] },

    // --- Genre starters ---------------------------------------------------
    { id:"genre_platformer", phrases:["platformer","platform game","platformer game","mario game","side scroller","sidescroller"], hideBricks:["Game"], suggestions:[
      [["Character 2D Physics","Character Physics"],"Gravity and floor detection for the player."],
      [["Position 2D","Position"],"Move left and right with Character Velocity."],
      [["Character Jump 2D","Character Jump"],"Jumping, including double jump."],
      [["Input"],"Detect move and jump actions."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Coins, hazards, and the level goal."],
      [["Smooth Follow Camera"],"Keep the camera on the player."] ] },
    { id:"genre_top_down_shooter", phrases:["top down shooter","topdown shooter","twin stick shooter","top down game","top down"], hideBricks:["Game"], suggestions:[
      [["Position"],"Move the player with Character Velocity."],
      [[{title:"Mouse",kind:"Actions"}],"Aim toward the mouse cursor."],
      [["Input"],"Detect move and fire actions."],
      [["Edit Object"],"Spawn bullets from a Muzzle point with Add Object."],
      [["Steering"],"Make enemies chase the player."],
      [[{title:"Collision",kind:"Triggers"}],"Detect bullets hitting enemies and enemies hitting the player."] ] },
    { id:"genre_endless_runner", phrases:["endless runner","infinite runner","runner game","temple run","subway surfers"], hideBricks:["Game"], blocks:["move","movement_modes","character_animation"], suggestions:[
      [["Position 2D","Position"],"Keep the player moving forward at a constant speed."],
      [["Character Jump 2D","Character Jump"],"Jump over obstacles."],
      [["Object Pool"],"Spawn and reuse obstacles ahead of the player (3D)."],
      [["Delay"],"Spawn a new obstacle every few seconds."],
      [[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"End the run when the player hits an obstacle."],
      [["Modify Variable"],"Increase the distance score."] ] },
    { id:"genre_pong", domain:"2D", phrases:["pong","paddle game","paddle and ball"], hideBricks:["Game"], suggestions:[
      [["Position 2D"],"Move each paddle up and down with Input."],
      [["Linear Velocity 2D"],"Launch the ball (a RigidBody2D with no gravity and full bounce)."],
      [[{title:"Collision 2D",kind:"Triggers"}],"Detect the ball entering a goal Area behind each paddle."],
      [["Modify Variable"],"Add a point to the scoring player."],
      [["Teleport 2D"],"Put the ball back in the middle after a point."],
      [["Text"],"Show both scores."] ] },
    { id:"genre_breakout", domain:"2D", phrases:["breakout","brick breaker","arkanoid","break bricks"], hideBricks:["Game"], suggestions:[
      [["Position 2D"],"Move the paddle left and right."],
      [["Linear Velocity 2D"],"Launch the ball (a RigidBody2D with no gravity and full bounce)."],
      [[{title:"Collision 2D",kind:"Triggers"}],"Detect the ball hitting a brick or falling past the paddle."],
      [["Visibility"],"Hide a brick when it is hit (self, Hide)."],
      [["Teleport 2D"],"Move the hit brick far off-screen so the ball stops bouncing off it. 2D has no End Object action yet."],
      [["Modify Variable"],"Count score and remaining bricks."] ] },
    { id:"genre_flappy", domain:"2D", phrases:["flappy bird","flappy","flap","tap to fly"], hideBricks:["Game"], suggestions:[
      [["Input"],"Detect the flap button."],
      [["Character Jump 2D"],"Flap upward. Turn on Ignore Jump Limit so the bird can flap in mid-air."],
      [["Character 2D Physics"],"Gravity pulls the bird down between flaps."],
      [["Path Follow"],"Scroll the pipes past the bird."],
      [[{title:"Collision 2D",kind:"Triggers"}],"Game over when the bird hits a pipe."],
      [["Modify Variable"],"Add a point for each pipe passed."] ] },
    { id:"genre_tower_defense", phrases:["tower defense","tower defence","td game"], hideBricks:["Game"], suggestions:[
      [["Path Follow"],"Walk enemies along the path."],
      [["Proximity"],"Let towers notice enemies in range."],
      [["Rotate Towards"],"Aim towers at the nearest enemy."],
      [["Edit Object"],"Fire projectiles from the tower."],
      [["Modify Variable"],"Track money and base health."],
      [["Delay"],"Space out each enemy wave."] ] }
  ];

  // Suggested node setups. Only mechanics with a `setup` key show one, so
  // single-word vocabulary ("variable", "music") never gets a node tree.
  // Each tree line is [node text, note]; the note is aligned in a second
  // column when rendered. Every setup was checked against what its bricks
  // require (for example the Collision trigger needs its Area3D to be the
  // node itself or a direct child of the node holding the Logic Bricks).
  // A setup without a "2D" variant is not shown for 2D searches.
  const NODE_SETUPS = {
    hurtbox_player: {
      "3D": { title:"Player that can be hurt", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Hurtbox (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D","a little bigger than the body's shape"]],
        [["Spikes (StaticBody3D)","add to the group \"hazard\""],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]]
      ], notes:[
        "Set the Collision trigger's Filter to Group and type hazard (or enemy). With Any, the Hurtbox also touches the player's own body and fires straight away.",
        "Damage chain: Collision (Hurtbox, group hazard) → Modify Variable (health − 1).",
        "Death chain: Compare Variable (health ≤ 0) → Scene (Reload), or Teleport back to a checkpoint.",
        "If the hazard is an Area3D instead of a body, turn on Detect Areas in the Collision trigger."
      ] },
      "2D": { title:"Player that can be hurt", trees:[
        [["Player (CharacterBody2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["├─ Sprite2D",""],["└─ Hurtbox (Area2D)","type Hurtbox as the Collision 2D Area Node Name"],["   └─ CollisionShape2D","a little bigger than the body's shape"]],
        [["Spikes (StaticBody2D)","add to the group \"hazard\""],["├─ CollisionShape2D",""],["└─ Sprite2D",""]]
      ], notes:[
        "Set the Collision 2D trigger's Filter to Group and type hazard (or enemy). With Any, the Hurtbox also touches the player's own body and fires straight away.",
        "Damage chain: Collision 2D (Hurtbox, group hazard) → Modify Variable (health − 1).",
        "Death chain: Compare Variable (health ≤ 0) → Scene (Reload), or Teleport 2D back to a checkpoint.",
        "If the hazard is an Area2D instead of a body, turn on Detect Areas."
      ] }
    },
    hurtbox_enemy: {
      "3D": { title:"Enemy that can be hurt", trees:[
        [["Enemy (CharacterBody3D)","Logic Bricks go here; add to the group \"enemy\""],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Hurtbox (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D",""]],
        [["Bullet or SwordHitbox","add to the group \"player_attack\""]]
      ], notes:[
        "Set the Collision trigger's Filter to Group and type player_attack, so the enemy ignores its own body and other enemies.",
        "Turn on Detect Areas if the attack is an Area3D (like a sword hitbox).",
        "Damage chain: Collision (Hurtbox, group player_attack) → Modify Variable (health − 1) → Object Flash.",
        "Death chain: Compare Variable (health ≤ 0) → Animation (death) → Edit Object (End Object, End Delay for the animation)."
      ] },
      "2D": { title:"Enemy that can be hurt", trees:[
        [["Enemy (CharacterBody2D)","Logic Bricks go here; add to the group \"enemy\""],["├─ CollisionShape2D",""],["├─ Sprite2D",""],["└─ Hurtbox (Area2D)","type Hurtbox as the Collision 2D Area Node Name"],["   └─ CollisionShape2D",""]],
        [["Sword hitbox or bullet","add to the group \"player_attack\""]]
      ], notes:[
        "Set the Collision 2D trigger's Filter to Group and type player_attack, so the enemy ignores its own body and other enemies.",
        "Damage chain: Collision 2D (Hurtbox, group player_attack) → Modify Variable (health − 1) → Object Flash.",
        "Death chain: Compare Variable (health ≤ 0) → Sprite Animation (death) → Visibility (self, Hide) → State (a Dead state with no chains).",
        "2D has no End Object action yet. The body still collides while hidden, so also move it away with Teleport 2D (Coordinates far off-screen)."
      ] }
    },
    kill_zone: {
      "3D": { title:"Kill zone under the level", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Hurtbox (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D",""]],
        [["KillZone (Area3D)","add to the group \"hazard\""],["└─ CollisionShape3D","a wide, flat box below the whole level"]]
      ], notes:[
        "Collision trigger: Area Hurtbox, Detect Areas on, Filter Group hazard.",
        "Chain: Collision → Teleport (to a SpawnPoint Marker3D or checkpoint) → Modify Variable (lives − 1).",
        "Make the KillZone much wider than the level so the player can't fall past its edges."
      ] },
      "2D": { title:"Kill zone under the level", trees:[
        [["Player (CharacterBody2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["├─ Sprite2D",""],["└─ Hurtbox (Area2D)","type Hurtbox as the Area Node Name"],["   └─ CollisionShape2D",""]],
        [["KillZone (Area2D)","add to the group \"hazard\""],["└─ CollisionShape2D","a long rectangle below the whole level"]]
      ], notes:[
        "Collision 2D trigger: Area Node Name Hurtbox, Detect Areas on, Filter Group hazard.",
        "Chain: Collision 2D → Teleport 2D (to a SpawnPoint Marker2D) → Modify Variable (lives − 1)."
      ] }
    },
    pickup: {
      "3D": { title:"Collectible", trees:[
        [["Coin (Area3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]],
        [["Player (CharacterBody3D)","add to the group \"player\""]]
      ], notes:[
        "Logic Bricks on an Area3D use it automatically, so the Collision trigger needs no Area choice.",
        "Chain: Collision (Filter Group player) → Modify Variable (coins + 1) → Edit Object (End Object).",
        "Make coins a global variable so the HUD and doors can read it."
      ] },
      "2D": { title:"Collectible", trees:[
        [["Coin (Area2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["└─ Sprite2D",""]],
        [["Player (CharacterBody2D)","add to the group \"player\""]]
      ], notes:[
        "Logic Bricks on an Area2D use it automatically: leave Area Node Name blank.",
        "Chain: Collision 2D (Filter Group player) → Modify Variable (coins + 1) → Visibility (self, Hide) → State (a Collected state with no chains), so it can't be collected twice.",
        "2D has no End Object action yet, so the coin is hidden and switched off instead of removed.",
        "Make coins a global variable so the HUD can read it."
      ] }
    },
    enemy_chase: {
      "3D": { title:"Enemy that chases the player", trees:[
        [["Enemy (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ NavigationAgent3D","optional: walk around walls"]],
        [["Player (CharacterBody3D)","add to the group \"player\""]],
        [["NavigationRegion3D","optional: bake a navmesh over the floor"]]
      ], notes:[
        "Chase chain: Proximity (group player, Distance 10) → Steering (Seek, Target Mode Group, player).",
        "Add an Always → Character Physics chain so the enemy has gravity and actually moves.",
        "To steer around walls, use Steering's Path Follow behavior. It needs the NavigationAgent3D and a baked NavigationRegion3D."
      ] },
      "2D": { title:"Enemy that chases the player", trees:[
        [["Enemy (CharacterBody2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["└─ Sprite2D",""]],
        [["Player (CharacterBody2D)","add to the group \"player\""]]
      ], notes:[
        "Chase chain: Proximity 2D (group player) → Steering (Seek toward the player group).",
        "Add an Always → Character 2D Physics chain for gravity in a side-view game."
      ] }
    },
    projectile: {
      "3D": { title:"Shooting projectiles", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Muzzle (Marker3D)","choose as Edit Object's Spawn Point"]],
        [["Bullet (RigidBody3D)","its own scene, bullet.tscn; group \"player_attack\""],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]]
      ], notes:[
        "Chain: Input (fire) → Edit Object (Add Object, bullet.tscn, Spawn Point Muzzle, Velocity Z −20, Local Velocity on, Lifespan 3).",
        "Godot's forward is −Z, so a negative Z velocity with Local Velocity on fires the way the Muzzle faces.",
        "Set the Bullet's Gravity Scale to 0 for straight shots.",
        "Enemies detect the bullet with their own Hurtbox (Filter Group player_attack)."
      ] }
    },
    moving_platform: {
      "3D": { title:"Moving platform", trees:[
        [["Platform (AnimatableBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]]
      ], notes:[
        "Chain: Always → Path Follow (Loop Mode Ping Pong). Add waypoints with + and drag them in the viewport.",
        "AnimatableBody3D carries a CharacterBody3D standing on it.",
        "Character Jump's Inherit Platform Velocity keeps the platform's speed when the player jumps off."
      ] },
      "2D": { title:"Moving platform", trees:[
        [["Platform (AnimatableBody2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["└─ Sprite2D",""]]
      ], notes:[
        "Chain: Always → Path Follow (Loop Mode Ping Pong). Add waypoints and drag them in the viewport.",
        "AnimatableBody2D carries a CharacterBody2D standing on it."
      ] }
    },
    locked_door: {
      "3D": { title:"Door that needs a key", trees:[
        [["Door (AnimatableBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["├─ AnimationPlayer","an \"open\" animation that moves the door"],["└─ DoorZone (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D","bigger than the doorway"]],
        [["Key (Area3D)","Logic Bricks go here too"],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]]
      ], notes:[
        "Key chain: Collision (Filter Group player) → Modify Variable (has_key = true) → Edit Object (End Object).",
        "Door chain: Collision (DoorZone, group player) and Compare Variable (has_key == true) into one Gate → Animation (open).",
        "Make has_key a global variable so both the key and the door can see it.",
        "Add the Player to the group \"player\"."
      ] }
    },
    checkpoint: {
      "3D": { title:"Checkpoints and respawning", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Hurtbox (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D",""]],
        [["Checkpoint (Area3D)","add to the group \"checkpoint\""],["├─ CollisionShape3D",""],["└─ MeshInstance3D","optional flag"]]
      ], notes:[
        "Both chains go on the player, so the saved position is stored where Teleport can read it.",
        "Checkpoint chain: Collision (Hurtbox, Detect Areas on, Filter Group checkpoint) → Get Transform (Target Mode Group, checkpoint; Position Variable respawn_point). Group mode picks the closest checkpoint, which is the one just touched.",
        "Respawn chain: Compare Variable (health ≤ 0) → Teleport (Vector Variable respawn_point) → Modify Variable (health back to full).",
        "Put a Checkpoint where the player starts, so respawn_point has a value from the beginning."
      ] }
    },
    jump_pad: {
      "3D": { title:"Jump pad", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ Feet (Area3D)","choose as the Collision trigger's Area"],["   └─ CollisionShape3D","small, at the bottom of the player"]],
        [["JumpPad (StaticBody3D)","add to the group \"jump_pad\""],["├─ CollisionShape3D",""],["└─ MeshInstance3D",""]]
      ], notes:[
        "The launch logic lives on the player, because Character Jump moves the character it is on.",
        "Chain: Collision (Feet, Filter Group jump_pad) → Character Jump (Jump Height 8, Ignore Jump Limit on).",
        "Keep the player's Always → Character Physics chain for gravity. Character Jump's Gravity Strength must match it."
      ] }
    },
    melee: {
      "3D": { title:"Melee hitbox", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ Body (MeshInstance3D)","the mesh that turns"],["│  └─ SwordHitbox (Area3D)","Monitoring off; Melee Hitbox turns it on"],["│     └─ CollisionShape3D",""],["└─ AnimationPlayer","an \"attack\" animation"]],
        [["Enemy (CharacterBody3D)","Logic Bricks go here, group enemies"],["└─ CollisionShape3D",""]]
      ], notes:[
        "Player chain: Input (attack, Just Pressed) → Melee Hitbox (Hitbox Node SwordHitbox, Hit Group enemies, Signal hit, Value 1) + Animation (attack).",
        "Enemy chain: Signal Receive (hit, Store Value In damage_taken) → Modify Variable (health, Adjust By -damage_taken) + Knockback (Away From: Signal Sender).",
        "Active Time is how long the hitbox is on, and also the shortest time between swings."
      ] },
      "2D": { title:"Melee hitbox", trees:[
        [["Player (CharacterBody2D)","Logic Bricks go here"],["├─ CollisionShape2D",""],["├─ AnimatedSprite2D",""],["└─ SwordHitbox (Area2D)","Monitoring off; Melee Hitbox turns it on"],["   └─ CollisionShape2D",""]],
        [["Enemy (CharacterBody2D)","Logic Bricks go here, group enemies"]]
      ], notes:[
        "Player chain: Input (attack, Just Pressed) → Melee Hitbox (Hitbox Node SwordHitbox, Hit Group enemies, Signal hit, Value 1).",
        "Enemy chain: Signal Receive (hit) → Modify Variable (health − 1) + Knockback 2D."
      ] }
    },
    third_person: {
      "3D": { title:"Third-person camera", trees:[
        [["Player (CharacterBody3D)","Logic Bricks go here"],["├─ CollisionShape3D",""],["├─ MeshInstance3D",""],["└─ CameraPivot (Node3D)","at head or shoulder height"],["   └─ Camera3D","behind and above the pivot"]]
      ], notes:[
        "Chain: Always → 3rd Person Camera (Camera Camera3D, Pivot CameraPivot).",
        "Turn on Camera Relative in Position and Look At Input so the player moves the way the camera faces.",
        "Turn on Avoid Walls so the camera doesn't go through walls."
      ] }
    },
    health_bar: {
      "UI": { title:"Health bar", trees:[
        [["HUD (CanvasLayer)",""],["└─ HealthBar (ProgressBar)","Logic Bricks go here (UI graph)"]],
        [["Player (CharacterBody3D or 2D)","has the health variable"]]
      ], notes:[
        "HealthBar chain: Always → Get Variable (from Player, health) → Progress Bar (HealthBar, Value = the variable you stored).",
        "Set the ProgressBar's Max Value to the player's starting health.",
        "If health is a global variable, Progress Bar can use it directly without Get Variable."
      ] }
    },
    pause_menu: {
      "UI": { title:"Pause menu", trees:[
        [["PauseMenu (CanvasLayer)","Logic Bricks go here; Process Mode: Always"],["└─ PausePanel (Panel)","start hidden (Visible off)"],["   ├─ ResumeButton (Button)",""],["   └─ QuitButton (Button)",""]]
      ], notes:[
        "Pausing stops every node whose Process Mode is Inherit or Pausable, including its Logic Bricks. Setting PauseMenu to Always keeps the menu working while the game is paused.",
        "A CanvasLayer isn't a Control, so its Logic Bricks menu includes the Game action. A Control node's UI menu doesn't.",
        "Pause chain: Input (pause) → Game (Toggle Pause) → Visibility (PausePanel, Toggle).",
        "Resume chain: Button (Target ResumeButton) → Game (Unpause) → Visibility (PausePanel, Hide).",
        "Optional: Audio FX (Add Muffle to the music's Sound Name) while paused."
      ] }
    }
  };

  // Requests the addon has no brick for. A short honest answer beats an empty
  // result, which looks like the search is broken.
  const NO_BRICK_FOR = [
    { phrases:["minimap","mini map","radar map"], message:"There's no minimap brick. A common approach needs no logic at all: a second Camera3D looking straight down, inside a SubViewport shown on the HUD." },
    { phrases:["drag and drop","drag item","drag items","drag inventory"], message:"There's no general drag-and-drop brick. Inventory items are the exception: the Inventory action's Show In Grid lets players drag items between slots and between inventories. Dragging anything else still needs a small GDScript." },
    { phrases:["online multiplayer","multiplayer online","network multiplayer","lan multiplayer","play with friends online"], message:"Online multiplayer isn't supported. For two players on one screen, see Split Screen." },
    { phrases:["procedural generation","random level","generate level","procedural level","random map"], message:"There's no level generator brick. Random and Edit Object (Add Object) can place a few random objects, but full level generation needs GDScript." },
    { phrases:["volume slider","volume setting","change volume","master volume","music volume","sound volume","mute sound","mute music"], message:"There's no brick yet that sets an audio bus volume, so a working volume slider still needs a line of GDScript. The Slider and Button bricks can build the menu itself." }
  ];

  const RECIPE_BOOSTS = [
    { all:["inventory","door"], extra:[[["Compare Variable","Variable"],"Check the inventory for the required item before opening the door."],[["Animation"],"Play the door opening animation after the condition succeeds."]] },
    { any:["shoot","gun","weapon","fire","projectile","bullet","arrow"], extra:[[["Edit Object"],"Spawn a projectile with Add Object, a muzzle spawn point, and initial velocity."],[["Input"],"Detect the fire action."],[["Object Pool"],"Spawn reusable bullets or projectiles efficiently."],[["Raycast Hit 2D","Raycast Hit"],"Use a ray for hitscan weapons or aiming checks."]] },
    { any:["enemy","monster","npc","bad guy"], all:["chase"], extra:[[["Steering"],"Move or pathfind toward the player."],[["Rotate Towards"],"Keep the enemy facing its target."]] },
    { any:["collect","pickup","coin","gem","key"], extra:[[[{title:"Collision 2D",kind:"Triggers"},{title:"Collision",kind:"Triggers"}],"Detect the collection event."],[["Modify Variable"],"Record the item or update a score/count."]] }
    ,{ any:["enemy","monster","npc","boss","bad guy"], extra:[[["Character Physics"],"Use character physics for a moving 3D enemy or NPC."],[["Proximity 2D","Proximity"],"Detect when the player is near enough for the enemy to react."]] }
    ,{ any:["health","hp","heart","hearts"], extra:[[["Modify Variable"],"Store and change the character's health value."],[["Progress Bar"],"Show the current health value visually in the HUD."]] }
    ,{ any:["interact","activate","use"], extra:[[["Input"],"Detect the player's interaction action."],[["Signal Send"],"Notify another object that the interaction happened."]] }
  ];

  // Correctly spelled vocabulary must not become a fuzzy match for a different
  // mechanic (for example, "attach" must not turn into "attack").
  const KNOWN_WORDS = new Set([
    ...INTENTS.flatMap((intent) => intent.terms),
    ...COMMON_MECHANICS.flatMap((mechanic) => mechanic.phrases)
  ].flatMap(tokens));

  function basicStem(word) {
    if (word.length > 5 && word.endsWith("ing")) return word.slice(0, -3);
    if (word.length > 4 && word.endsWith("ied")) return `${word.slice(0, -3)}y`;
    if (word.length > 4 && word.endsWith("ed")) return word.slice(0, -2);
    if (word.length > 4 && word.endsWith("es")) return word.slice(0, -2);
    if (word.length > 3 && word.endsWith("s") && !word.endsWith("ss") && !word.endsWith("us") && !word.endsWith("is")) return word.slice(0, -1);
    return word;
  }

  function normalize(text) {
    return String(text || "")
      .toLowerCase()
      .replace(/[^a-z0-9+/#]+/g, " ")
      .replace(/\s+/g, " ")
      .trim();
  }

  function tokens(text) {
    return normalize(text).split(" ").filter(Boolean).map(basicStem);
  }

  function levenshtein(a, b) {
    if (a === b) return 0;
    if (!a.length) return b.length;
    if (!b.length) return a.length;
    const row = Array.from({ length: b.length + 1 }, (_, i) => i);
    for (let i = 1; i <= a.length; i += 1) {
      let previous = row[0]; row[0] = i;
      for (let j = 1; j <= b.length; j += 1) {
        const saved = row[j];
        row[j] = Math.min(row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] === b[j - 1] ? 0 : 1));
        previous = saved;
      }
    }
    return row[b.length];
  }

  function termMatches(query, queryTokens, term) {
    const normalizedTerm = normalize(term);
    if (!normalizedTerm) return false;
    if (` ${query} `.includes(` ${normalizedTerm} `)) return true;
    if (normalizedTerm.includes(" ")) {
      const phraseWords = normalizedTerm.split(" ").map(basicStem).filter((word) => word.length >= 4);
      if (!phraseWords.length) return false;
      return phraseWords.every((word) => queryTokens.some((token) => {
        if (token === word) return true;
        if (KNOWN_WORDS.has(token) || token.length < 5 || word.length < 5) return false;
        const limit = Math.max(token.length, word.length) >= 8 ? 2 : 1;
        return levenshtein(token, word) <= limit;
      }));
    }
    const stem = basicStem(normalizedTerm);
    return queryTokens.some((token) => {
      if (token === stem) return true;
      if (token.length >= 4 && stem.length >= 4 && (token.startsWith(stem) || stem.startsWith(token)) && Math.abs(token.length - stem.length) <= 2) return true;
      if (KNOWN_WORDS.has(token) || token.length < 5 || stem.length < 5) return false;
      const limit = Math.max(token.length, stem.length) >= 8 ? 2 : 1;
      return levenshtein(token, stem) <= limit;
    });
  }

  function mechanicPhraseMatches(query, queryTokens, phrase) {
    const normalizedPhrase = normalize(phrase);
    if (!normalizedPhrase) return false;
    if (` ${query} `.includes(` ${normalizedPhrase} `)) return true;

    // Mechanic phrases are intentionally stricter than the broad vocabulary
    // matcher. Keep short but meaningful words such as "npc", "gun", "key",
    // and "win" so a phrase cannot accidentally collapse to just "player".
    const phraseTokens = tokens(normalizedPhrase).filter((word) => !STOP_WORDS.has(word) && word.length >= 2);
    if (!phraseTokens.length) return false;
    return phraseTokens.every((word) => queryTokens.some((token) => {
      if (token === word) return true;
      if (KNOWN_WORDS.has(token) || token.length < 5 || word.length < 5) return false;
      const limit = Math.max(token.length, word.length) >= 8 ? 2 : 1;
      return levenshtein(token, word) <= limit;
    }));
  }

  function detectDomain(query) {
    if (/\b(2d|sprite|node2d|characterbody2d)\b/.test(query)) return "2D";
    if (/\b(ui|hud|interface|control node|controlnode)\b/.test(query)) return "UI";
    if (/\b(3d|node3d|characterbody3d)\b/.test(query)) return "3D";
    return "";
  }

  function itemMatchesDomain(item, domain) {
    if (!domain) return true;
    return item.label.toUpperCase().includes(domain);
  }

  function defaultDomainPriority(item) {
    const label = String(item.label || "").toUpperCase();
    // Logic Bricks began as a 3D tool, so dimension-neutral searches prefer
    // the 3D documentation copy. Explicit 2D/3D/UI queries still override
    // this completely through detectDomain() + itemMatchesDomain().
    if (label.includes("3D")) return 3;
    if (label.includes("2D")) return 2;
    if (label.includes("UI")) return 1;
    return 0;
  }

  // Suggestions are bricks only. The search index also holds pages and help
  // topics (Interface, Troubleshooting, ...); those stay in the regular search.
  function isBrickItem(item) {
    return /(Actions|Triggers|Gates)$/.test(String(item.label || ""));
  }

  function pickIndexItem(index, names, domain) {
    let available = names.flatMap((name, nameOrder) => index
      .filter((item) => isBrickItem(item) && item.title === (typeof name === "string" ? name : name.title)
        && (typeof name === "string" || !name.kind || item.label.endsWith(name.kind)))
      .map((item) => ({ item, nameOrder })));
    if (!available.length) return null;

    // An explicit 2D/3D/UI query is a hard constraint. Never recommend a
    // brick from a different domain just because its wording scored well.
    if (domain) {
      available = available.filter(({ item }) => itemMatchesDomain(item, domain));
      if (!available.length) return null;
    }

    available.sort((a, b) => {
      if (!domain) {
        const domainDifference = defaultDomainPriority(b.item) - defaultDomainPriority(a.item);
        if (domainDifference) return domainDifference;
      }
      if (a.nameOrder !== b.nameOrder) return a.nameOrder - b.nameOrder;
      return a.item.label.localeCompare(b.item.label);
    });
    return available[0].item;
  }

  function getSuggestions(queryText, index, limit = 6) {
    const query = normalize(queryText);
    if (!query) return [];
    const queryTokens = tokens(query).filter((word) => !STOP_WORDS.has(word));
    const domain = detectDomain(query);

    // A role word by itself describes a kind of character, not a complete behavior.
    // Keep these searches focused; additional action words (chase, shoot, health, etc.)
    // activate the richer intent combinations below.
    const roleWords = new Set(["character","player","enemy","npc","monster","creature","hero","avatar","opponent","boss"]);
    const roleNoise = new Set(["2d","3d"]);
    const meaningfulRoleTokens = queryTokens.filter((word) => !roleNoise.has(word));
    if (meaningfulRoleTokens.length === 1 && roleWords.has(meaningfulRoleTokens[0])) {
      const roleSuggestions = [
        [["Character Physics"],"Apply 3D character movement and physics each frame."],
        [["Character 2D Physics"],"Apply 2D character movement and physics each frame."],
        [["Character Jump"],"Add jumping behavior to a 3D character."],
        [["Character Jump 2D"],"Add jumping behavior to a 2D character."]
      ];
      return roleSuggestions
        .map(([names, reason]) => ({ item: pickIndexItem(index, names, domain), reason }))
        .filter(({ item }) => Boolean(item))
        .sort((a, b) => domain ? 0 : defaultDomainPriority(b.item) - defaultDomainPriority(a.item))
        .slice(0, limit)
        .map(({ item, reason }) => ({ title:item.title, label:item.label, url:item.url, reason, score:20 }));
    }

    const scored = new Map();
    const activated = [];

    const add = (names, reason, points, concept, domainOverride) => {
      const item = pickIndexItem(index, names, domainOverride === undefined ? domain : domainOverride);
      if (!item) return;
      const key = `${item.title}|${item.url}`;
      const current = scored.get(key) || { item, score:0, reasons:[], concepts:new Set() };
      current.score += points;
      if (reason && !current.reasons.includes(reason)) current.reasons.push(reason);
      if (concept) current.concepts.add(concept);
      scored.set(key, current);
    };

    // Recognize common mechanic phrases before general vocabulary. These
    // deliberately receive a large boost so a phrase such as "moving platform"
    // can outrank generic matches for words like "move" or "platform".
    // A specific mechanic can switch off broader matches that only fired on
    // one of its words ("timer runs out" is not about running), and hide a
    // brick whose title happens to be one of its words ("racing game" is not
    // about the Game brick).
    const matchedMechanics = COMMON_MECHANICS
      .map((mechanic) => ({ mechanic, phrases: mechanic.phrases.filter((phrase) => mechanicPhraseMatches(query, queryTokens, phrase)) }))
      .filter(({ phrases }) => phrases.length);
    const blocked = new Set(matchedMechanics.flatMap(({ mechanic }) => mechanic.blocks || []));
    const hiddenTitles = new Set(matchedMechanics.flatMap(({ mechanic }) => mechanic.hideBricks || []));

    matchedMechanics.forEach(({ mechanic, phrases }) => {
      if (blocked.has(mechanic.id)) return;
      const boost = 32 + Math.min(10, phrases.length * 2);
      // Some genres only make sense in one dimension (Pong is 2D). An
      // explicit 2D/3D/UI word in the query still wins.
      const mechanicDomain = domain || mechanic.domain || "";
      mechanic.suggestions.forEach(([names, reason], rank) => add(names, reason, boost - (rank * 2), `mechanic:${mechanic.id}`, mechanicDomain));
    });

    INTENTS.forEach((intent) => {
      if (blocked.has(intent.id)) return;
      if (intent.id === "chase" && /\bcamera\b/.test(query)) return;
      const hits = intent.terms.filter((term) => termMatches(query, queryTokens, term));
      if (!hits.length) return;
      activated.push(intent.id);
      const boost = 9 + Math.min(6, hits.length * 2);
      intent.suggestions.forEach(([names, reason], rank) => add(names, reason, boost - rank, intent.id));
    });

    RECIPE_BOOSTS.forEach((recipe) => {
      const anyOk = !recipe.any || recipe.any.some((term) => termMatches(query, queryTokens, term));
      const allOk = !recipe.all || recipe.all.every((term) => activated.includes(term) || termMatches(query, queryTokens, term));
      if (anyOk && allOk) recipe.extra.forEach(([names, reason], rank) => add(names, reason, 12 - rank, "recipe"));
    });

    // Documentation text provides broad coverage for concepts not yet in the curated vocabulary.
    const hasCuratedMatches = scored.size > 0;
    index.filter((item) => isBrickItem(item) && itemMatchesDomain(item, domain)).forEach((item) => {
      const title = normalize(item.title);
      const titleTokens = tokens(title).filter((token) => !STOP_WORDS.has(token) && !["2d","3d"].includes(token));
      const haystack = normalize(`${item.title} ${item.label} ${item.description || ""}`);
      const documentedTokens = new Set(tokens(haystack));
      let score = 0;
      queryTokens.forEach((token) => {
        if (token.length < 3) return;
        if (titleTokens.includes(token)) score += 5;
        else if (documentedTokens.has(token)) score += 1.25;
      });
      const directTitleMatch = queryTokens.some((token) => token.length >= 3 && titleTokens.includes(token));
      const wholeTitleMatch = titleTokens.length > 0 && titleTokens.every((token) => queryTokens.includes(token));
      // A named brick must stay discoverable even when broader intents already matched.
      // Evaluate descriptive fallback for the full index, not just its first three entries.
      if (score >= 2.5 && (directTitleMatch || !hasCuratedMatches)) {
        const key = `${item.title}|${item.url}`;
        const current = scored.get(key) || { item, score:0, reasons:[], concepts:new Set() };
        current.score += Math.min(10, score) + (wholeTitleMatch ? 45 : directTitleMatch ? 18 : 0);
        // For dimension-neutral searches, use 3D as the default tie-breaker
        // without preventing a substantially stronger 2D result from appearing.
        if (!domain && defaultDomainPriority(item) === 3) current.score += 1.5;
        if (!current.reasons.length) current.reasons.push("Its documented capabilities match part of what you described.");
        scored.set(key, current);
      }
    });

    // Prefer a compact set of different bricks instead of repeated domain copies.
    const seenTitles = new Set();
    return [...scored.values()]
      .filter((entry) => !hiddenTitles.has(entry.item.title))
      .sort((a, b) => b.score - a.score || b.concepts.size - a.concepts.size || a.item.title.localeCompare(b.item.title))
      .filter((entry) => {
        const identity = `${entry.item.title}|${entry.item.label.split(" ").at(-1)}`;
        if (seenTitles.has(identity)) return false;
        seenTitles.add(identity);
        return true;
      })
      .slice(0, limit)
      .map((entry) => ({
        title: entry.item.title,
        label: entry.item.label,
        url: entry.item.url,
        reason: entry.reasons[0] || "This brick may help with the behavior you described.",
        score: entry.score
      }));
  }

  // The node setup for the most specific mechanic in the query, or null.
  // Only mechanics with a `setup` key qualify, so general words never get one.
  function getSetup(queryText) {
    const query = normalize(queryText);
    if (!query) return null;
    const queryTokens = tokens(query).filter((word) => !STOP_WORDS.has(word));
    const domain = detectDomain(query);
    let best = null;
    let bestLength = 0;
    COMMON_MECHANICS.forEach((mechanic) => {
      if (!mechanic.setup) return;
      const hits = mechanic.phrases.filter((phrase) => mechanicPhraseMatches(query, queryTokens, phrase));
      if (!hits.length) return;
      const length = Math.max(...hits.map((phrase) => normalize(phrase).length));
      if (length > bestLength) { best = mechanic; bestLength = length; }
    });
    if (!best) return null;

    let key = best.setup;
    if (key === "hurtbox") {
      // "enemy kills player" is about the player; "enemy dies" is about the enemy.
      const aboutEnemy = /\b(enemy|enemies|monster|monsters|boss|npc|bad guy)\b/.test(query);
      key = (/\bplayer\b/.test(query) || !aboutEnemy) ? "hurtbox_player" : "hurtbox_enemy";
    }
    const variants = NODE_SETUPS[key];
    if (!variants) return null;
    const wanted = domain === "2D" ? "2D" : domain === "UI" ? "UI" : "3D";
    // UI setups (HUD, menus) work the same in 2D and 3D games.
    const variantDomain = variants[wanted] ? wanted : (variants.UI ? "UI" : null);
    if (!variantDomain) return null;
    const variant = variants[variantDomain];
    return { id:key, domain:variantDomain, title:variant.title, trees:variant.trees, notes:variant.notes };
  }

  // An honest note for requests no brick covers, or null.
  function getNoBrickFor(queryText) {
    const query = normalize(queryText);
    if (!query) return null;
    const queryTokens = tokens(query).filter((word) => !STOP_WORDS.has(word));
    const entry = NO_BRICK_FOR.find((item) => item.phrases.some((phrase) => mechanicPhraseMatches(query, queryTokens, phrase)));
    return entry ? entry.message : null;
  }

  window.LOGIC_BRICKS_INTENT = {
    getSuggestions, getSetup, getNoBrickFor, normalize,
    // Read-only views for tools/check_intent_search.cjs.
    data: { intents: INTENTS, mechanics: COMMON_MECHANICS, recipes: RECIPE_BOOSTS, setups: NODE_SETUPS }
  };
})();





