const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const fs=require('node:fs');
const path=require('node:path');
const output=process.env.POPO_VIS_DIR||'build/pilot-evidence';
fs.mkdirSync(output,{recursive:true});
(async()=>{
 const browser=await chromium.launch({args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 try{
  for(const [mode,url] of [['base',process.env.POPO_BASELINE_URL],['candidate',process.env.POPO_WEB_URL]]){
   const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1,recordVideo:{dir:path.join(output,mode),size:{width:844,height:390}}});
   const p=await ctx.newPage(),errors=[];
   p.on('pageerror',e=>errors.push(e.message)); p.on('console',e=>{if(/SCRIPT ERROR|RuntimeError|^ERROR:/.test(e.text()))errors.push(e.text())});
   const start=Date.now(); await p.goto(url+'?probe=1',{waitUntil:'domcontentloaded'});
   const wait=(f,a)=>p.waitForFunction(f,a,{timeout:90000});
   const state=()=>p.evaluate(()=>window.__M01);
   await wait(()=>window.__M01?.outcome==='ready');
   const loadMs=Date.now()-start;
   const box=await p.locator('canvas').boundingBox(),s=Math.min(box.width/1152,box.height/648);
   const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
   await tap(576,385); await wait(()=>window.__M01.outcome==='');
   await tap(1070,42); await tap(968,219); await wait(()=>window.__M01.gem_trial===true);
   await tap(740,135);await wait(()=>window.__M01.training.group===true);
   const selected=new Set(['soul_ember','vault_thunder','corrosion_spear','frost_nova','edge_thrust']);
   const observed=[];
   for(let i=0;i<30&&observed.length<5;i++){
    const st=await state(),id=st.training.visual_id;
    if(selected.has(id)){
     const before=st.events.cast||0;await tap(535,206);await wait(n=>(window.__M01.events.cast||0)>n,before);
     for(let f=0;f<4;f++){await p.screenshot({path:path.join(output,mode+'-'+id+'-'+f+'.png')});await p.waitForTimeout(70);}
     observed.push(id);
    }
    if(i<29&&observed.length<5){await tap(658,206);await wait(n=>window.__M01.training.visual_index===n,i+1);}
   }
   console.log('PILOT',JSON.stringify({mode,loadMs,observed,errors}));
   assert.equal(observed.length,5);assert.deepEqual(errors,[]);await ctx.close();
  }
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
