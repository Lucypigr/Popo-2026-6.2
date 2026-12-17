const assert=require("node:assert/strict");
const {chromium}=require("playwright");
(async()=>{
 const b=await chromium.launch({executablePath:process.env.POPO_CHROMIUM,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"]});
 try {
 const context=await b.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 const p=await context.newPage();
 const errors=[];
 p.on("pageerror",e=>errors.push(e.message));
 p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError/.test(e.text())) errors.push(e.text());});
 const check=(f,a,t=45000)=>p.waitForFunction(f,a,{timeout:t});
 await p.goto((process.env.POPO_WEB_URL||"http://127.0.0.1:8765/")+"?probe=1",{waitUntil:"domcontentloaded"});
 await check(()=>window.__M01?.outcome==="ready");
 const box=await p.locator("canvas").boundingBox();
 const scale=Math.min(box.width/1152,box.height/648);
 const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*scale)/2+x*scale,box.y+(box.height-648*scale)/2+y*scale);
 await tap(729,43);
 await check(()=>window.__M01.gear_open);
 await tap(540,299);
 await tap(837,552);
 await check(()=>window.__M01.gear_worn.weapon===2);
 await tap(1039,60);
 // Seed the saved pity counter and a valid rare tier-3 wand in this isolated browser profile.
 // This keeps the first lethal spell outside auto-pickup range; combat, loot, sound and claiming use live controls.
 await p.evaluate(()=>{
  const key="popo-2026-6.2.profile/user://equipment_v2.json";
  const profile=JSON.parse(localStorage.getItem(key));
  profile.pity=16;
  const wand=profile.items.find(x=>x.id===2);
  Object.assign(wand,{rarity:"rare",level:3,unique:"",affixes:[
   {id:"arcane",tier:3,value:15.2},{id:"precise",tier:3,value:0.076},
   {id:"chant",tier:3,value:0.209},{id:"piercing",tier:3,value:0.152}
  ]});
  localStorage.setItem(key,JSON.stringify(profile));
 });
 await p.reload({waitUntil:"domcontentloaded"});
 await check(()=>window.__M01?.outcome==="ready");
 await check(()=>window.__M01.gear_stats.spell_damage>=23);
 await tap(576,385);
 await check(()=>window.__M01.outcome==="");
 await tap(1039,438); // Fire a remote chain before enemies get into pickup distance.
 await tap(951,42); // low, so combat is responsive even on software rendering
 // The prior four-input loop could automatically collect the first drop before
 // inspection. Start at range, then inspect after each individual cast, ensuring the
 // ground-reward path (rather than an already-claimed reward) is exercised.
 let drop=false;
 for(let i=0;i<60&&!drop;i++){
   for(const [x,y] of [[1039,438],[974,571],[963,486],[1050,527]]){
     await tap(x,y);
     await p.waitForTimeout(120);
     const state=await p.evaluate(()=>window.__M01);
     if(state.pending_loot.some(x=>x.kind==="gear"&&["rare","unique"].includes(x.item.rarity))){drop=true;break;}
     assert.notEqual(state.outcome,"dead","expected to kill an enemy before dying");
   }
   if(!drop)await p.waitForTimeout(160);
 }
 assert.ok(drop,"An actual ranged adventure kill must leave a gear item on the ground");
 const s=await p.evaluate(()=>window.__M01);
 if(s.loot_labels && process.env.POPO_FLOOR_SCREENSHOT) await p.screenshot({path:process.env.POPO_FLOOR_SCREENSHOT});
 assert.ok(s.audio.rare_drop>0 || s.audio.unique_drop>0,"Rare drop cue played through Web audio pool");
 const award = s.pending_loot.find(x=>x.kind==="gear"&&["rare","unique"].includes(x.item.rarity));
 assert.ok(award,"The rare item must still be on the ground at reload");
 {
  await p.reload({waitUntil:"domcontentloaded"});
  await check(()=>window.__M01?.outcome==="ready");
  await check((id)=>window.__M01.pending_loot.some(x=>x.id===id),award.id);
  await tap(576,436);
  await check(()=>window.__M01.gear_open&&window.__M01.bag_tab===3);
  const row=await p.evaluate(id=>[...window.__M01.pending_loot].reverse().findIndex(x=>x.id===id),award.id);
  assert.ok(row>=0 && row<6);
  await tap(542,180+row*60);
  await check((id)=>window.__M01.gear_selected===id,award.id);
  await tap(839,554);
  await check((id)=>window.__M01.gear_items.some(x=>x.id===id)&&!window.__M01.pending_loot.some(x=>x.id===id)&&window.__M01.audio.pickup>0,award.id);
  await p.reload({waitUntil:"domcontentloaded"});
  await check(()=>window.__M01?.outcome==="ready");
  const recovered=await p.evaluate(id=>window.__M01.gear_items.filter(x=>x.id===id).length,award.id);
  assert.equal(recovered,1,"A second immediate reload preserves exactly one recovered copy");
  console.log("Two immediate reloads preserve the pending reward and then one claimed item; pickup cue passed");
 }
 assert.deepEqual(errors,[]);
 console.log(JSON.stringify({kills:s.kills,labels:s.loot_labels,rareAudio:s.audio.rare_drop,legendaryAudio:s.audio.unique_drop,pending:!!award,recovered:!!award}));
 } finally {await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
