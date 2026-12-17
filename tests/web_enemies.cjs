const assert = require("node:assert/strict");
const {chromium} = require("playwright");
const url = process.env.POPO_WEB_URL || "http://127.0.0.1:8774/";
const baseline = process.env.POPO_BASELINE_URL;
const wait = (p,f,a) => p.waitForFunction(f,a,{timeout:60000});
const state = p=>p.evaluate(()=>window.__M01);
async function controls(p){
 const box=await p.locator("canvas").boundingBox(),s=Math.min(box.width/1152,box.height/648);
 return (x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
}
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"]});
 const context=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 try{
  let old;
  if(baseline){
   const legacy=await context.newPage();await legacy.goto(baseline+"?probe=1",{waitUntil:"domcontentloaded"});
   await wait(legacy,v=>window.__M01?.version===v&&window.__M01.outcome==="ready",process.env.POPO_BASELINE_VERSION||"0.5.0");
   const tap=await controls(legacy);
   await tap(729,43);await wait(legacy,()=>window.__M01.gear_open);
   await tap(540,299);await tap(838,554);await wait(legacy,()=>window.__M01.gear_worn.weapon===2);
   await tap(1039,60);await tap(824,43);await wait(legacy,()=>window.__M01.gem_open);
   await tap(235,113);await wait(legacy,()=>window.__M01.gem_preset===1);
   await tap(1040,59);
   old=await legacy.evaluate(()=>Object.fromEntries(Object.entries(localStorage).filter(([k])=>k.includes("popo-2026-6.2.profile/"))));
   assert.ok(Object.keys(old).some(k=>k.includes("equipment_v2")));
   await legacy.close();
  }
  const p=await context.newPage(), errors=[];
  p.on("pageerror",e=>errors.push(e.message));p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError|Invalid call/.test(e.text()))errors.push(e.text())});
  if(old) await p.addInitScript(saved=>{if(!sessionStorage.getItem("m06-copied")){for(const [k,v] of Object.entries(saved)) localStorage.setItem(k,v);sessionStorage.setItem("m06-copied","1")}},old);
  await p.goto(url+"?probe=1",{waitUntil:"domcontentloaded"});
  await wait(p,()=>window.__M01?.outcome==="ready");
  let s=await state(p);assert.equal(s.version,process.env.POPO_WEB_VERSION||"0.7.0");assert.equal(s.affix_icons,8);
  if(old){assert.equal(s.gear_worn.weapon,2);assert.equal(s.gem_preset,1);console.log("Previous v2 Web save retained");}
  const tap=await controls(p);
  await tap(1070,42);await tap(1069,317);await tap(979,179);await wait(p,()=>window.__M01.difficulty===2&&window.__M01.outcome==="");
  s=await state(p);assert.equal(new Set(s.monster_types).size,8);assert.ok(s.elite_count>0);
  await tap(1070,42); // close lab if still open
  // Open lab explicitly, then use the existing battle lab entry.
  await tap(1070,42);await tap(980,219);
  await wait(p,()=>!!window.__M01.training?.dps || "enemy_kind" in window.__M01.training);
  await tap(1092,157);await wait(p,()=>window.__M01.training.enemy_kind==="hexdrifter");
  await tap(1092,157);await wait(p,()=>window.__M01.training.enemy_kind==="cryptmaul");
  await tap(1092,157);await wait(p,()=>window.__M01.training.enemy_kind==="bone_archer");
  await tap(976,284);await wait(p,()=>window.__M01.training.enemy_difficulty===1);
  await tap(976,284);await wait(p,()=>window.__M01.training.enemy_difficulty===2);
  await tap(979,201);await wait(p,()=>window.__M01.training.enemy_affix===0);
  await tap(979,243);await wait(p,()=>window.__M01.training.enemy_affix_two===0);
  assert.equal((await state(p)).training.enemy_selected.length,1,"duplicate affix is rejected");
  await tap(979,243);await wait(p,()=>window.__M01.training.enemy_affix_two===1);
  await tap(977,350);await wait(p,()=>window.__M01.training.enemy_live&&window.__M01.monster_types.includes("bone_archer"));
  await wait(p,()=>window.__M01.enemy_ai.archer_warning>0);
  if(process.env.POPO_ENEMY_SCREENSHOT) await p.screenshot({path:process.env.POPO_ENEMY_SCREENSHOT});
  await wait(p,()=>window.__M01.enemy_ai.archer_attack>0);
  s=await state(p);assert.ok(s.elite_count===1);assert.ok(s.training.enemy_selected.length===2);assert.ok(s.audio.enemy_warning>0,"new warning audio pool cue");
  console.log("M06 touchscreen: abyss tier, eight species, two compatible affixes, archer warning and attack",JSON.stringify(s.enemy_ai));
  await tap(1070,42);await tap(978,359);await tap(884,138);
  await wait(p,()=>window.__M01.mode===25&&window.__M01.mixed_stress);
  s=await state(p);assert.equal(new Set(s.monster_types).size,8);assert.ok(s.elite_count>0);
  if(process.env.POPO_MIX_SCREENSHOT) await p.screenshot({path:process.env.POPO_MIX_SCREENSHOT});
  assert.deepEqual(errors,[]);
  console.log("M06 mixed elite touchscreen stress verified", s.elite_count);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
