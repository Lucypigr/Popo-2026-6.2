const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const fs=require('node:fs');
const path=require('node:path');
const output=process.env.POPO_VIS_DIR||'/tmp/m081/fixed-themes';
fs.mkdirSync(output,{recursive:true});
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.POPO_CHROMIUM||undefined,args:['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 try{
  for(const [version,url] of [['0.8.0',process.env.POPO_BASELINE_URL||'http://127.0.0.1:8775/'],['0.8.1',process.env.POPO_WEB_URL||'http://127.0.0.1:8774/']]){
   const ctx=await browser.newContext({viewport:{width:844,height:390},isMobile:true,hasTouch:true,deviceScaleFactor:1}),p=await ctx.newPage(),errors=[];
   p.on('pageerror',e=>errors.push(e.message));p.on('console',e=>{if(/SCRIPT ERROR|RuntimeError/.test(e.text()))errors.push(e.text())});
   await p.goto(url+'?probe=1',{waitUntil:'domcontentloaded'});
   const wait=(f,a)=>p.waitForFunction(f,a,{timeout:60000});
   await wait(()=>window.__M01?.outcome==='ready');
   assert.equal(await p.evaluate(()=>window.__M01.version),version);
   const box=await p.locator('canvas').boundingBox(),s=Math.min(box.width/1152,box.height/648);
   const tap=(x,y)=>p.touchscreen.tap(box.x+(box.width-1152*s)/2+x*s,box.y+(box.height-648*s)/2+y*s);
   await tap(576,487);await wait(()=>window.__M01.map_open);
   for(let theme=0;theme<3;theme++){
    if(theme>0){await tap(377,43);await wait(()=>window.__M01.map_open);}
    await tap(925,161+theme*34);await wait(t=>window.__M01.map_theme===t,theme);
    await tap(925,299);await p.keyboard.press('Control+A');await p.keyboard.type('7072026');
    await tap(925,396);await wait(t=>window.__M01.dungeon.theme===t&&window.__M01.dungeon.seed===7072026&&window.__M01.dungeon.mode===-3,theme);
    await p.waitForTimeout(700);
    await p.screenshot({path:path.join(output,version+'-start-'+theme+'.png')});
    await tap(377,43);await wait(()=>window.__M01.map_open);await tap(925,449);
    await wait(t=>window.__M01.dungeon.theme===t&&window.__M01.dungeon.seed===7072026&&window.__M01.dungeon.mode===-4&&window.__M01.enemies>0,theme);
    await p.waitForTimeout(900);
    await p.screenshot({path:path.join(output,version+'-battle-'+theme+'.png')});
   }
   assert.deepEqual(errors,[]);console.log(version,'THREE FIXED SEED THEMES screenshot pass');await ctx.close();
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
