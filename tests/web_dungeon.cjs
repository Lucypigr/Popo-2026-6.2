const assert=require("node:assert/strict");
const {chromium}=require("playwright");
const url=process.env.POPO_WEB_URL||"http://127.0.0.1:8774/";
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"]});
 try{
 const context=await browser.newContext({viewport:{width:852,height:393},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 const p=await context.newPage(),errors=[];
 p.on("pageerror",e=>errors.push(e.message));p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError|Invalid call/.test(e.text()))errors.push(e.text())});
 await p.goto(url+"?probe=1",{waitUntil:"domcontentloaded"});
 const wait=(f,a,t=90000)=>p.waitForFunction(f,a,{timeout:t}), state=()=>p.evaluate(()=>window.__M01);
 await wait(()=>window.__M01?.outcome==="ready");
 assert.equal((await state()).version,process.env.POPO_WEB_VERSION||"0.7.0");
 const box=await p.locator("canvas").boundingBox(),s=Math.min(box.width/1152,box.height/648);
 const point=(x,y,id=0)=>({x:box.x+(box.width-1152*s)/2+x*s,y:box.y+(box.height-648*s)/2+y*s,id});
 const tap=(x,y)=>{const q=point(x,y);return p.touchscreen.tap(q.x,q.y)};
 const cdp=await context.newCDPSession(p);
 const touch=(type,...touchPoints)=>cdp.send("Input.dispatchTouchEvent",{type,touchPoints});
 await tap(576,487);await wait(()=>window.__M01.map_open);
 await tap(925,343);await wait(()=>window.__M01.dungeon.mode===-2);
 let initial=await state();
 assert.equal(initial.enemies,0);assert.equal(initial.dungeon.visited,1);assert.ok(initial.dungeon.total>=60&&initial.dungeon.total<=90);
 await tap(377,43);await wait(()=>window.__M01.map_open);
 if(process.env.POPO_MAP_SCREENSHOT)await p.screenshot({path:process.env.POPO_MAP_SCREENSHOT});
 const before=await state();
 await p.keyboard.press("KeyQ");await p.waitForTimeout(600);
 assert.deepEqual((await state()).cooldowns,before.cooldowns,"Map pauses combat input");
 await tap(925,396);await wait(()=>window.__M01.dungeon.mode===-3);
 let fixed=await state();assert.equal(fixed.dungeon.seed,initial.dungeon.seed);
 assert.deepEqual(fixed.dungeon.rooms.map(x=>[x.cell,x.type]),initial.dungeon.rooms.map(x=>[x.cell,x.type]));
 // Use a real touch drag through a corridor. Adjacent room centers are 22.5 world units.
 const edge=fixed.dungeon.links.find(e=>e.includes(0)),other=edge[0]===0?edge[1]:edge[0];
 const target=fixed.dungeon.rooms[other].cell,from=fixed.dungeon.rooms[0].cell;
 const dx=target[0]-from[0],dy=target[1]-from[1];
 await tap(952,43); // low quality for software-rendered walking fixture
 await touch("touchStart",point(127,529));await touch("touchMove",point(127+dx*56,529+dy*56));
 await wait(i=>window.__M01.dungeon.rooms[i].visited,other);
 await touch("touchEnd");await wait(()=>window.__M01.movement.every(x=>x===0));
 let arrived=await state();assert.ok(arrived.dungeon.visited>=2);
 if(arrived.enemies>0){await tap(974,571);await wait(()=>window.__M01.cooldowns.soul_ember>0);}
 if(process.env.POPO_EXPLORE_SCREENSHOT)await p.screenshot({path:process.env.POPO_EXPLORE_SCREENSHOT});
 assert.deepEqual(arrived.pending_loot,initial.pending_loot);
 for(let theme=1;theme<=2;theme++){
  await tap(377,43);await wait(()=>window.__M01.map_open);
  await tap(925,161+theme*34);await wait(t=>window.__M01.map_theme===t,theme);
  await tap(854+70*theme,264);await wait(t=>window.__M01.map_difficulty_choice===t,theme);
  await tap(925,396);
  try{await wait(t=>window.__M01.dungeon.theme===t&&window.__M01.difficulty===t&&window.__M01.dungeon.mode===-3,theme);}
  catch(e){const f=await state();console.error("theme selection state",JSON.stringify({theme:f.dungeon.theme,difficulty:f.difficulty,mode:f.dungeon.mode,map_theme:f.map_theme,map_open:f.map_open,choice:f.map_difficulty_choice,errors})); throw e;}
  assert.equal((await state()).enemies,0);
  if(process.env.POPO_THEME_SCREENSHOT)await p.screenshot({path:process.env.POPO_THEME_SCREENSHOT.replace(".png",theme+".png")});
 }
 await tap(377,43);await wait(()=>window.__M01.map_open);
 await tap(925,299);await p.keyboard.press("Control+A");await p.keyboard.type("7072026");
 await tap(925,449);await wait(()=>window.__M01.dungeon.mode===-4&&window.__M01.enemies>0);
 await wait(()=>window.__M01.samples.length>=6);
 const perf=await state();assert.equal(perf.dungeon.seed,7072026,"Typed Seed used by benchmark");
 console.log("DUNGEON_WEB",JSON.stringify({seed:perf.dungeon.seed,rooms:perf.dungeon.rooms.length,total:perf.dungeon.total,active:perf.enemies,chunks:perf.dungeon.chunks,samples:perf.samples,draws:perf.draws}));
 await tap(1070,42);await tap(884,138);await wait(()=>window.__M01.mode===25&&Object.keys(window.__M01.dungeon).length===0);
 assert.deepEqual(errors,[]);
 console.log("M07 mobile Web: procedural start, fixed seed, modal, corridor traversal, three themes/difficulties, benchmark, classic pressure entry");
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
