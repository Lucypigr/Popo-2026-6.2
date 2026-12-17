const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const url=process.env.POPO_WEB_URL||'http://127.0.0.1:8774/';
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 try{
 const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1}),p=await ctx.newPage(),errors=[];
 p.on('pageerror',e=>errors.push(e.message));p.on('console',e=>{if(/SCRIPT ERROR|RuntimeError|Invalid call/.test(e.text()))errors.push(e.text())});
 await p.goto(url+'?probe=1',{waitUntil:'domcontentloaded'});
 const state=()=>p.evaluate(()=>window.__M01), wait=(f,a)=>p.waitForFunction(f,a,{timeout:90000});
 await wait(()=>window.__M01?.outcome==='ready');
 assert.equal((await state()).version,process.env.POPO_WEB_VERSION||'0.8.0');assert.equal((await state()).gem_icons,70);
 const box=await p.locator('canvas').boundingBox(),s=Math.min(box.width/1152,box.height/648);
 const xy=(x,y)=>[box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s];
 const tap=(x,y)=>p.touchscreen.tap(...xy(x,y));
 await tap(576,385);await wait(()=>window.__M01.outcome==='');
 const official=await state();
 await tap(1070,42);await tap(968,219);await wait(()=>window.__M01.gem_trial===true); console.log('Trial opened');
 await tap(824,42);await wait(()=>window.__M01.gem_open);
 await tap(743,60);await wait(()=>window.__M01.gems[0].supports[0]==='split'); console.log('Fixture applied');
 await tap(230,115);await wait(()=>window.__M01.gem_preset===1); console.log('Preset selected');
 // Search uses a genuine LineEdit, then a normal touch-install from results.
 await tap(380,174);
 await tap(520,115);await p.keyboard.type('ash_archer');
 await p.waitForTimeout(300);await tap(130,342);
 await wait(()=>window.__M01.gems[1].active==='ash_archer'); console.log('Search result applied');
 await tap(520,115);await p.keyboard.press('Control+a');await p.keyboard.press('Backspace');
 await tap(135,174);
 // Three active pages retain old 8 items per page. Page 3 starts static_domain.
 await tap(710,299);await tap(710,299);await tap(132,397);
 // index 20 crystal armor (page 3 index 4); verify and then choose minion from page.
 await tap(313,397);await wait(()=>window.__M01.gems[0].active==='bone_servant');
 // Support page 3 includes legion at index 30 (position index 6).
 await tap(711,443);await tap(711,443);await tap(471,536);
 await wait(()=>window.__M01.gems[0].supports[0]==='legion');
 if(process.env.POPO_SCREENSHOT)await p.screenshot({path:process.env.POPO_SCREENSHOT});
 await tap(1040,58);await wait(()=>!window.__M01.gem_open);
 await tap(974,571);await wait(()=>window.__M01.deployments.minion>=2);
 await wait(()=>window.__M01.training.total>0);
 if(process.env.POPO_SCREENSHOT)await p.screenshot({path:process.env.POPO_SCREENSHOT.replace('.png','-summon.png')});
 let trial=await state();assert.deepEqual(trial.owned_gems,official.owned_gems);
 console.log('M08 summon',JSON.stringify({deployments:trial.deployments,diagnostics:trial.gem_diagnostics,total:trial.training.total}));
 if(process.env.POPO_PERF==='1'){
  for(const n of [25,50,100]){
   // The lab menu remains open after restarting in stress mode.
   if(n===25)await tap(1070,42);await tap(({25:884,50:975,100:1070})[n],138);await wait(i=>window.__M01.mode===i,n);
   const end=Date.now()+12000;
   while(Date.now()<end){await tap(974,571);await tap(963,486);await p.waitForTimeout(1100);}
   await wait(()=>window.__M01.samples.length>=6);
   const st=await state();const x=st.samples.slice(-6).sort((a,b)=>a-b);
   console.log('M08 DEPLOY PERF',JSON.stringify({n,median:(x[2]+x[3])/2,samples:x,draws:st.draws,deployed:st.deployments}));
  }
 }
 await p.reload({waitUntil:'domcontentloaded'});await wait(()=>window.__M01?.outcome==='ready');
 const restored=await state();assert.deepEqual(restored.gems,official.gems);assert.deepEqual(restored.owned_gems,official.owned_gems);
 assert.deepEqual(errors,[]); console.log('M08 Web trial, summon, no official unlock/save passed');
 await ctx.close();
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
