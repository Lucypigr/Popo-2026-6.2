const assert = require("node:assert/strict");
const { chromium } = require("playwright");
const origin=process.env.POPO_WEB_URL || "http://127.0.0.1:8772/";
const state=p=>p.evaluate(()=>window.__M01);
const check=(p,f,a,t=45000)=>p.waitForFunction(f,a,{timeout:t});
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"]});
 try{
 const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 const p=await ctx.newPage(); const errors=[];
 p.on("pageerror",e=>errors.push(e.message));p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError/.test(e.text()))errors.push(e.text())});
 await p.goto(origin+"?probe=1",{waitUntil:"domcontentloaded"});
 await check(p,()=>window.__M01?.outcome==="ready");
 assert.equal((await state(p)).version,process.env.POPO_WEB_VERSION || "0.5.0");
 assert.equal((await state(p)).gem_icons,20);
 const box=await p.locator("canvas").boundingBox(), scale=Math.min(box.width/1152,box.height/648);
 const tap=async(x,y)=>{await p.touchscreen.tap(box.x+(box.width-1152*scale)/2+x*scale,box.y+(box.height-648*scale)/2+y*scale)};
 await tap(576,385); await check(p,()=>window.__M01.outcome==="");
 await tap(824,42); await check(p,()=>window.__M01.gem_open);
 // Set slots 0..2 for split, pierce, burst. Incompatible entries are visibly inactive.
 await tap(105,490); await check(p,()=>window.__M01.gems[0].supports[0]==="split");
 await tap(292,244); await tap(290,490); await check(p,()=>window.__M01.gems[0].supports[1]==="pierce");
 await tap(480,244); await tap(650,490); await check(p,()=>window.__M01.gems[0].supports[2]==="burst");
 await tap(883,500); await check(p,()=>window.__M01.gems[0].links[2]===false);
 await tap(883,500); await check(p,()=>window.__M01.gems[0].links[2]===true);
 if(process.env.POPO_SCREENSHOT)await p.screenshot({path:process.env.POPO_SCREENSHOT});
 await tap(1040,58);await check(p,()=>!window.__M01.gem_open);
 await tap(1070,42);await tap(968,219);await check(p,()=>window.__M01.training?.dps!==undefined);
 await tap(738,133);await check(p,()=>window.__M01.training.group===true);
 await tap(974,571);await check(p,()=>window.__M01.gem_diagnostics.triggers>=2&&window.__M01.training.total>0);
 console.log("M03 build real Web hit:",(await state(p)).gem_diagnostics);
 if(process.env.POPO_SCREENSHOT)await p.screenshot({path:process.env.POPO_SCREENSHOT.replace(".png","-combat.png")});
 // Actual browser storage reload (same context).
 await p.waitForTimeout(1500);await p.reload({waitUntil:"domcontentloaded"});
 await check(p,()=>window.__M01?.outcome==="ready");
 assert.deepEqual((await state(p)).gems[0].supports,["split","pierce","burst",""]);
 assert.deepEqual(errors,[]);
 console.log("M03 Web gem install, link toggle, casts, group, reload passed");
 if(process.env.POPO_PERF==="1"){
  for(const n of [25,50,100]){
   for(const high of [false,true]){
    await tap(824,42);await check(p,()=>window.__M01.gem_open);
    // Preset 1 has the linked build; preset 2 is the unmodified control.
    const preset=high?0:1;
    await tap(105+130*preset,115);await check(p,i=>window.__M01.gem_preset===i,preset);
    await tap(1040,58);await check(p,()=>!window.__M01.gem_open);
    await tap(1070,42);await tap(({25:884,50:975,100:1070})[n],138);
    await check(p,([mode])=>window.__M01.mode===mode&&window.__M01.samples.length===0,[n]);
    await p.waitForTimeout(800);
    const end=Date.now()+11500;
    while(Date.now()<end){await tap(974,571);await p.waitForTimeout(1000);}
    const st=await state(p);const values=st.samples.slice(-6).sort((a,b)=>a-b);
    console.log("PERF",JSON.stringify({n,high,samples:values,median:values.length? (values[Math.floor((values.length-1)/2)]+values[Math.floor(values.length/2)])/2:null,draws:st.draws,diagnostics:st.gem_diagnostics}));
   }
  }
 }
 await ctx.close();
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
