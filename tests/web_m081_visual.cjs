const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const fs=require('node:fs');
const path=require('node:path');
const output=process.env.POPO_VIS_DIR||'/tmp/m081/visual';
fs.mkdirSync(output,{recursive:true});
const origins={base:process.env.POPO_BASELINE_URL||'http://127.0.0.1:8775/',candidate:process.env.POPO_WEB_URL||'http://127.0.0.1:8774/'};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 try{
 for(const mode of ['base','candidate']){
  const context=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
  const p=await context.newPage();const errors=[];
  p.on('pageerror',e=>errors.push(e.message));p.on('console',e=>{if(/SCRIPT ERROR|RuntimeError|^ERROR:/.test(e.text()))errors.push(e.text())});
  const cdp=await context.newCDPSession(p);await cdp.send('Performance.enable');
  const begin=Date.now();await p.goto(origins[mode]+'?probe=1',{waitUntil:'domcontentloaded'});
  const wait=(f,a)=>p.waitForFunction(f,a,{timeout:60000});
  const state=()=>p.evaluate(()=>window.__M01);
  await wait(()=>window.__M01?.outcome==='ready');
  const initial=await state();assert.equal(initial.version,mode==='base'?'0.8.0':'0.8.1');
  const loadMs=Date.now()-begin;const loadMetrics=await cdp.send('Performance.getMetrics');
  const box=await p.locator('canvas').boundingBox(),s=Math.min(box.width/1152,box.height/648);
  const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
  const shot=(name)=>p.screenshot({path:path.join(output,mode+'-'+name+'.png')});
  await tap(576,385);await wait(()=>window.__M01.outcome==='');
  await p.waitForTimeout(750);await shot('classic');
  await tap(1070,42);await tap(968,219);await wait(()=>window.__M01.gem_trial===true);
  // Select beast from list, identical in both versions.
  for(let i=0;i<5;i++)await tap(1091,156);
  await wait(()=>window.__M01.training.enemy_kind==='grave_beast');await tap(974,351);
  await wait(()=>window.__M01.training.enemy_live&&window.__M01.monster_types.includes('grave_beast'));await p.waitForTimeout(1900);await shot('beast');
  // Default three skills; shoot same target in both versions.
  await tap(974,571);await p.waitForTimeout(300);await shot('fire');
  await tap(963,486);await p.waitForTimeout(300);await shot('frost');
  if(mode==='candidate'){
   // Inspect every imported enemy in actual simulation, not an asset viewer.
   for(let i=0;i<8;i++){
    await tap(974,351);await wait(()=>window.__M01.training.enemy_live);
    const selected=(await state()).training.enemy_kind;
    await wait(id=>window.__M01.monster_types.includes(id),selected);
    await p.waitForTimeout(1700);await shot('enemy-'+selected);await tap(1091,156);
   }
   await tap(1070,42);await tap(968,219);await wait(()=>window.__M01.gem_trial===true&&!window.__M01.training.enemy_live);
   // Select a group of practice targets and preview every active gem.
   await tap(740,135);
   await wait(()=>window.__M01.training.group===true);
   const ids=new Set();
   for(let i=0;i<30;i++){
    const st=await state(),id=st.training.visual_id;assert.equal(st.training.visual_index,i);ids.add(id);
    const before=st.events.cast||0;await tap(535,206);
    await wait(n=>(window.__M01.events.cast||0)>n,before);
    await p.waitForTimeout(250);await shot(String(i+1).padStart(2,'0')+'-'+id);
    if(i<29){if(i%5===4){await tap(740,135);await wait(()=>!window.__M01.training.group);await tap(740,135);await wait(()=>window.__M01.training.group);}await tap(658,206);await wait(n=>window.__M01.training.visual_index===n,i+1);}
   }
   assert.equal(ids.size,30);console.log('VISUAL all 30 actual casts',ids.size);
   // Low quality retains textured visuals.
   await tap(950,43);await wait(()=>window.__M01.quality===false);await tap(535,206);await shot('low');
  }
  const metrics=await cdp.send('Performance.getMetrics');
  console.log('VISUAL',JSON.stringify({mode,load_ms:loadMs,ready_js_heap_used:loadMetrics.metrics.find(m=>m.name==='JSHeapUsedSize')?.value,js_heap_used:metrics.metrics.find(m=>m.name==='JSHeapUsedSize')?.value,js_heap_total:metrics.metrics.find(m=>m.name==='JSHeapTotalSize')?.value,errors}));
  assert.deepEqual(errors,[]);await context.close();
 }
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
