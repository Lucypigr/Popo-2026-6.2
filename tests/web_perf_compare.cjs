const assert=require("node:assert/strict");
const {chromium}=require("playwright");
const origins={m02:process.env.POPO_BASELINE_URL||"http://127.0.0.1:8775/",m03:process.env.POPO_WEB_URL||"http://127.0.0.1:8774/"};
const versions={baseline:process.env.POPO_BASELINE_VERSION||"0.2.0",candidate:process.env.POPO_WEB_VERSION||"0.3.0"};
const median=xs=>{const x=[...xs].sort((a,b)=>a-b);return (x[Math.floor((x.length-1)/2)]+x[Math.floor(x.length/2)])/2};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"]});
 try {
 for(const n of (process.env.POPO_PERF_COUNTS||"25,50,100").split(",").map(Number)){
  // Compare adjacent runs on the same host. A distinct context ensures empty baseline saves.
  for(const mode of (process.env.POPO_PERF_MODES?process.env.POPO_PERF_MODES.split(","):process.env.POPO_PERF_MIXED==="1"?["m02","m03","mixed"]:process.env.POPO_PERF_LINKED==="0"?["m02","m03"]:["m02","m03","linked"])){
   const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1});
   const p=await ctx.newPage(), errors=[];
   p.on("pageerror",e=>errors.push(e.message));p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError/.test(e.text()))errors.push(e.text())});
   await p.goto(origins[mode==="m02"?"m02":"m03"]+"?probe=1",{waitUntil:"domcontentloaded"});
   const wait=(f,a)=>p.waitForFunction(f,a,{timeout:60000});
   await wait(()=>window.__M01?.outcome==="ready");
   assert.equal(await p.evaluate(()=>window.__M01.version),mode==="m02"?versions.baseline:versions.candidate);
   const box=await p.locator("canvas").boundingBox(),s=Math.min(box.width/1152,box.height/648);
   const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
   if(process.env.POPO_PERF_QUALITY==="low"){await tap(950,43);await wait(()=>window.__M01.quality===false);}
   if(mode==="linked"){
    await tap(824,42);await wait(()=>window.__M01.gem_open);
    await tap(105,490);await wait(()=>window.__M01.gems[0].supports[0]==="split");
    await tap(292,244);await tap(290,490);await wait(()=>window.__M01.gems[0].supports[1]==="pierce");
    await tap(480,244);await tap(650,490);await wait(()=>window.__M01.gems[0].supports[2]==="burst");
    await tap(1040,58);await wait(()=>!window.__M01.gem_open);
   }
   await tap(1070,42);if(mode==="mixed") await tap(980,359);await tap(({25:884,50:975,100:1070})[n],138);await wait(num=>window.__M01.mode===num&&window.__M01.outcome==="",n);
   const until=Date.now()+10000;
   while(Date.now()<until){await tap(974,571);await p.waitForTimeout(1000);}
   await wait(()=>window.__M01.samples.length>=6);
   const st=await p.evaluate(()=>window.__M01);
   const samples=st.samples.slice(-6);
   assert.deepEqual(errors,[]);
   if(process.env.POPO_PERF_QUALITY==="low" && mode==="m03")assert.ok(Math.abs(st.render_scale-(n>=50?0.70:n>=25?0.78:0.86))<0.001);
   console.log("PAIR",JSON.stringify({n,mode,render_scale:st.render_scale??null,median:median(samples),samples,draws:st.draws,events:st.events,gem:st.gem_diagnostics}));
   await ctx.close();
  }
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
