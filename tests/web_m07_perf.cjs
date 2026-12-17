const assert=require("node:assert/strict");
const {chromium}=require("playwright");
const median=xs=>{const x=[...xs].sort((a,b)=>a-b);return (x[Math.floor((x.length-1)/2)]+x[Math.floor(x.length/2)])/2};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:["--no-sandbox","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"]});
 try{
 for(let theme=0;theme<3;theme++){
  const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1}),p=await ctx.newPage();
  const errors=[];p.on("pageerror",e=>errors.push(e.message));p.on("console",e=>{if(/SCRIPT ERROR|RuntimeError/.test(e.text()))errors.push(e.text())});
  await p.goto((process.env.POPO_WEB_URL||"http://127.0.0.1:8774/")+"?probe=1",{waitUntil:"domcontentloaded"});
  const wait=(f,a)=>p.waitForFunction(f,a,{timeout:60000}),state=()=>p.evaluate(()=>window.__M01);
  await wait(()=>window.__M01?.outcome==="ready");
  const box=await p.locator("canvas").boundingBox(),s=Math.min(box.width/1152,box.height/648);
  const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
  await tap(377,43);await wait(()=>window.__M01.map_open);
  await tap(925,161+theme*34);await wait(t=>window.__M01.map_theme===t,theme);
  await tap(994,264);await wait(()=>window.__M01.map_difficulty_choice===2);
  await tap(925,449);await wait(()=>window.__M01.dungeon.mode===-4&&window.__M01.enemies>0);
  const until=Date.now()+10000;
  while(Date.now()<until){await tap(974,571);await p.waitForTimeout(1000);}
  await wait(()=>window.__M01.samples.length>=6);
  const st=await state(),samples=st.samples.slice(-6);
  assert.equal(st.quality,true);assert.deepEqual(errors,[]);
  console.log("DUNGEON_PAIR",JSON.stringify({theme,n:st.enemies,total:st.dungeon.total,rooms:st.dungeon.rooms.length,seed:st.dungeon.seed,chunks:st.dungeon.chunks,median:median(samples),samples,draws:st.draws}));
  await ctx.close();
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
