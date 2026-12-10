// Run with Node: node addons/logic_bricks/documentation/tools/check_intent_search.cjs
const fs = require('fs');
const vm = require('vm');
const path = require('path');
const assert = require('assert/strict');
const root = path.resolve(__dirname, '..');
const context = {window:{}};
vm.runInNewContext(fs.readFileSync(path.join(root,'assets/js/search-index.js'),'utf8'),context);
vm.runInNewContext(fs.readFileSync(path.join(root,'assets/js/intent-search.js'),'utf8'),context);
const index = context.window.LOGIC_BRICKS_SEARCH_INDEX;
const suggest = q => context.window.LOGIC_BRICKS_INTENT.getSuggestions(q,index,6);
const cases = [
 ['run','Modify Variable'],['running','Modify Variable'],['sprint','Modify Variable'],['crouch','Modify Variable'],
 ...['run','running','sprint','crouch','crouching','walk','idle','jump','landing','roll','dodge','dash','slide','crawl','climb','swim','attack','reload','equip','death','hurt','dance'].map(query=>[query,'Animation']),
 ['2d run','Sprite Animation'],['2d crouch','Sprite Animation'],['2d run','Modify Variable'],

 ['die','Edit Object'],['death','Edit Object'],['dead','Edit Object'],['dying','Edit Object'],['enemy dies','Edit Object'],['enemy death','Edit Object'],['player dies','Edit Object'],['player death','Edit Object'],['kill enemy','Edit Object'],
 ['shoot','Edit Object'],['shooting','Edit Object'],['projectile','Edit Object'],['fire a bullet','Edit Object'],['spawn an arrow','Edit Object'],['enemy shoots player','Edit Object'],
 ['attach to surface','Surface Attachment'],['attach','Surface Attachment'],['detach','Surface Attachment'],['stick arrow in wall','Surface Attachment'],['walk on walls','Surface Attachment'],['balance on railing','Surface Attachment'],
 ['equip weapon','Parent'],['reparent','Parent'],['add to group','Group'],['preload scene','Preload'],['explosion','Particles'],['flashlight','Inspector Properties'],['fog','Inspector Properties'],['split screen','Split Screen'],
 ['random chance','Random Chance'],['random number','Random'],['footsteps','Movement Detected'],['action finished','Action Active'],['freeze rigid body','Physics'],['spin rigid body','Torque'],['soft body impulse','Soft Body Point Impulse'],
 ['ui keyboard menu','Focus'],['ui slider','Slider'],['ui scroll','Scroll'],['ui switch tab','Tab'],['ui popup','Popup'],['ui window','Window'],
 ['muffle','Audio FX'],['underwater sound','Audio FX'],['cave echo','Audio FX'],['radio voice','Audio FX'],['reverb','Audio FX'],['enemy chases player','Steering'],['moving platform','Path Follow'],['collect keys for a locked door','Compare Variable'],['mouse look','Mouse']
];
for(const [query,expected] of cases){const results=suggest(query); assert(results.some(i=>i.title===expected),`${query}: missing ${expected}; got ${results.map(i=>i.title)}`);}
assert(suggest('shoot').findIndex(i=>i.title==='Edit Object') < 3, 'Edit Object must be prominent for shoot');
assert.equal(suggest('attach to surface')[0].title,'Surface Attachment');
assert.equal(suggest('stick arrow in wall')[0].title,'Surface Attachment');
assert(suggest('collision').some(i=>i.title==='Collision' && i.label==='3D Triggers'));
assert(suggest('mouse look').some(i=>i.title==='Mouse' && i.label==='3D Actions'));
for(const query of ['first person','first-person','first person camera','first person controls','fps','fps camera','fps controls']) {
 const first=suggest(query)[0];
 assert(first && first.title==='Mouse' && first.label==='3D Actions', `First-person camera motion must recommend the Mouse action first: ${query}`);
}

assert(suggest('mouse click').some(i=>i.title==='Mouse' && i.label==='3D Triggers'));
for(const query of ['2d attach to surface','2d projectile','3d shoot','ui slider']){
 const domain = query.split(' ')[0].toUpperCase();
 assert(suggest(query).every(i=>i.label.startsWith(domain)),`Domain leak for ${query}`);
}
assert.equal(suggest('').length,0);
const bricks = index.filter(i=>/(Actions|Triggers|Gates)$/.test(i.label));
let missingExamples=[];
let exactLookups=0;
for(const item of bricks){
 const query=`${item.title} ${item.label.split(' ')[0]}`;
 // Audio names contain a dimension of their own; do not turn those into a
 // contradictory domain query such as "2D Audio 3D".
 if(!/^[23]D Audio$/.test(item.title)) {
  assert(suggest(query).some(i=>i.url===item.url),`Exact brick lookup missed ${query}: ${suggest(query).map(i=>i.title)}`);
  exactLookups+=1;
 }
 const [page,id] = item.url.split('#');
 const html = fs.readFileSync(path.join(root,page),'utf8');
 assert(html.includes(`id="${id}"`),`Missing target ${item.url}`);
 const start=html.indexOf(`id="${id}"`);
 const next=html.indexOf('<section class="brick ',start);
 const section=html.slice(start,next<0?undefined:next);
 if(!/Example\s+chain/i.test(section)) missingExamples.push(item.url);
}
assert.equal(missingExamples.length,0,`Missing example chains: ${missingExamples}`);

// Death, hazards, and other mechanics must lead to the trigger that causes them.
const intent = context.window.LOGIC_BRICKS_INTENT;
const ranked = (query, title, within) => {
 const results = suggest(query);
 const position = results.findIndex(i=>i.title===title);
 assert(position >= 0 && position < within, `${query}: expected ${title} in the top ${within}; got ${results.map(i=>i.title)}`);
};
for(const query of ['death','die','player death','enemy dies','enemy kill player','lava','spikes','fall off map','fall into pit','jump pad','finish line']) ranked(query,'Collision',3);
ranked('timer runs out','Timer',2); ranked('stopwatch','Timer',2); ranked('underwater','Audio FX',6); ranked('enemy drops loot','Random Chance',3);
ranked('invincibility after hit','State',2); ranked('dash','Modify Variable',6); ranked('turret','Rotate Towards',3); ranked('pause menu','Game',3);
ranked('respawn after death','Teleport',4); ranked('wall jump','Surface Check',3); ranked('ladder','State',3); ranked('cutscene','Animation',2);
for(const [query, title] of [['timer runs out','Position'],['timer runs out','Animation'],['racing game','Game'],['platformer','Game'],['invincibility after hit','Raycast Hit'],['death','Input']]){
 assert(!suggest(query).some(i=>i.title===title), `${query}: ${title} should not be suggested`);
}
for(const query of ['pong','breakout','flappy bird']) assert(suggest(query).every(i=>i.label.startsWith('2D')), `${query} is a 2D genre`);
for(const query of ['lava','turret','ladder','car','stealth sneak past','cutscene','crosshair','finish line','stopwatch','grenade','underwater','endless runner','tower defense']) assert(suggest(query).length, `${query}: no suggestions`);

// Every brick name used in the curated data must exist, or the suggestion silently disappears.
const titles = new Set(index.filter(i=>/(Actions|Triggers|Gates)$/.test(i.label)).map(i=>i.title));
const curated = [...intent.data.intents, ...intent.data.mechanics].flatMap(entry=>entry.suggestions).concat(intent.data.recipes.flatMap(recipe=>recipe.extra));
const unknown = new Set(curated.flatMap(([names])=>names).map(name=>typeof name==='string'?name:name.title).filter(name=>!titles.has(name)));
assert.equal(unknown.size,0,`Curated suggestions name bricks that do not exist: ${[...unknown]}`);

// Node setups: only for mechanics that need one, in the right dimension.
const setupCases = [
 ['player death','hurtbox_player','3D'],['enemy kill player','hurtbox_player','3D'],['enemy dies','hurtbox_enemy','3D'],['lava','hurtbox_player','3D'],['2d lava','hurtbox_player','2D'],
 ['fall off map','kill_zone','3D'],['collect coin','pickup','3D'],['2d coin','pickup','2D'],['enemy chases player','enemy_chase','3D'],['shoot bullet','projectile','3D'],
 ['moving platform','moving_platform','3D'],['locked door','locked_door','3D'],['checkpoint','checkpoint','3D'],['respawn after death','checkpoint','3D'],['jump pad','jump_pad','3D'],
 ['sword attack','melee','3D'],['third person camera','third_person','3D'],['health bar','health_bar','UI'],['pause menu','pause_menu','UI'],['2d pause menu','pause_menu','UI']
];
for(const [query,id,domain] of setupCases){
 const setup = intent.getSetup(query);
 assert(setup && setup.id===id && setup.domain===domain, `${query}: expected setup ${id} (${domain}); got ${setup && setup.id} (${setup && setup.domain})`);
}
for(const query of ['variable','music','random number','run','camera','score display','input','2d shoot bullet','ui moving platform']) assert.equal(intent.getSetup(query),null,`${query} should not show a node setup`);
for(const [key,variants] of Object.entries(intent.data.setups)) for(const [domain,variant] of Object.entries(variants)){
 assert(variant.title && variant.trees.length && variant.notes.length, `Setup ${key} ${domain} is incomplete`);
 variant.trees.forEach(tree=>tree.forEach(line=>assert(Array.isArray(line)&&line.length===2,`Setup ${key} ${domain} has a malformed line`)));
}
for(const query of ['minimap','drag and drop','online multiplayer','volume slider']) assert(intent.getNoBrickFor(query), `${query}: expected a "no brick" note`);
for(const query of ['player death','coin','music']) assert.equal(intent.getNoBrickFor(query),null,`${query}: unexpected "no brick" note`);
console.log(`Passed ${setupCases.length} node-setup checks and the curated brick-name check.`);
console.log(`Passed ${cases.length} gameplay queries, typed links, domain checks, ${exactLookups} exact brick lookups, and ${bricks.length} brick reference/example-chain checks.`);

// Check local documentation links/assets and duplicate IDs without dependencies.
const pages=fs.readdirSync(root).filter(file=>file.endsWith('.html'));
const pageIds=new Map(pages.map(file=>{
 const html=fs.readFileSync(path.join(root,file),'utf8');
 const ids=[...html.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1]);
 assert.equal(new Set(ids).size,ids.length,'Duplicate IDs in '+file);
 return [file,new Set(ids)];
}));
for(const file of pages){
 const html=fs.readFileSync(path.join(root,file),'utf8');
 for(const match of html.matchAll(/\b(?:href|src)="([^"]+)"/g)){
  const url=match[1];
  if(/^(?:[a-z]+:|\/\/)/i.test(url))continue;
  const [target,fragment]=url.split('#');
  const pathname=decodeURIComponent(target.split('?')[0]||file);
  assert(fs.existsSync(path.join(root,pathname)),'Missing local target '+file+': '+url);
  if(fragment&&pageIds.has(pathname))assert(pageIds.get(pathname).has(fragment),'Missing anchor '+file+': '+url);
 }
}
console.log('Validated local links/assets and IDs across '+pages.length+' HTML pages.');




