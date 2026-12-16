const assert = require("node:assert/strict");
const { chromium } = require("playwright");

const origin = process.env.POPO_WEB_URL || "http://127.0.0.1:8765/";
const check = (page, condition, args) => page.waitForFunction(condition, args, { timeout: 45000 });
const read = page => page.evaluate(() => window.__M01);

async function openPage(page) {
  await page.goto(origin + "?probe=1", { waitUntil: "domcontentloaded" });
  await check(page, () => window.__M01?.outcome === "ready");
  assert.equal((await read(page)).version, "0.5.0");
}

async function verifyUpgrade(browser, legacy) {
  const context = await browser.newContext({
    viewport:{width:844,height:390}, isMobile:true, hasTouch:true, deviceScaleFactor:1,
  });
  try {
    const page = await context.newPage();
    await page.goto(legacy + "?probe=1", {waitUntil:"domcontentloaded"});
    await check(page, () => window.__M01?.version === "0.4.0" && window.__M01.outcome === "ready");
    const box = await page.locator("canvas").boundingBox();
    const scale = Math.min(box.width / 1152, box.height / 648);
    const tap = (x,y) => page.touchscreen.tap(
      box.x + (box.width - 1152 * scale) / 2 + x * scale,
      box.y + (box.height - 648 * scale) / 2 + y * scale
    );
    await tap(729,43);
    await check(page, () => window.__M01.gear_open);
    await tap(540,299);
    await tap(838,554);
    await check(page, () => window.__M01.gear_worn.weapon === 2);
    await tap(1039,60);
    await tap(824,43);
    await check(page, () => window.__M01.gem_open);
    await tap(235,113);
    await check(page, () => window.__M01.gem_preset === 1);
    await tap(671,345);
    await check(page, () => window.__M01.gems[0].active === "corrosion_spear");
    await tap(1040,59);
    await page.waitForTimeout(2000);
    await openPage(page);
    await check(page, () => window.__M01.owned_gems.length === 20);
    let state = await read(page);
    assert.equal(state.gear_worn.weapon,2);
    assert.equal(state.gem_preset,1);
    assert.equal(state.gems[0].active,"corrosion_spear");
    await page.waitForTimeout(2000);
    await page.reload({waitUntil:"domcontentloaded"});
    await check(page, () => window.__M01?.outcome === "ready");
    state = await read(page);
    assert.equal(state.owned_gems.length,20);
    assert.equal(state.gear_worn.weapon,2);
    assert.equal(state.gems[0].active,"corrosion_spear");
    console.log("M05 actual M04 browser save migrates worn gear, all 20 gems and the edited build");
  } finally {
    await context.close();
  }
}

async function main() {
  const browser = await chromium.launch({
    executablePath: process.env.POPO_CHROMIUM || undefined,
    args: ["--no-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
  });
  try {
    const context = await browser.newContext({
      viewport: { width: 844, height: 390 }, isMobile: true, hasTouch: true, deviceScaleFactor: 1,
    });
    const page = await context.newPage();
    const errors = [];
    page.on("pageerror", error => errors.push(error.message));
    page.on("console", message => {
      if (/SCRIPT ERROR|RuntimeError/.test(message.text())) errors.push(message.text());
    });
    await openPage(page);
    const initial = await read(page);
    assert.equal(initial.loot_icons, 10);
    assert.equal(initial.owned_gems.length, 6);
    const box = await page.locator("canvas").boundingBox();
    const scale = Math.min(box.width / 1152, box.height / 648);
    const tap = (x, y) => page.touchscreen.tap(
      box.x + (box.width - 1152 * scale) / 2 + x * scale,
      box.y + (box.height - 648 * scale) / 2 + y * scale
    );
    await tap(576, 385);
    await tap(729, 43);
    await check(page, () => window.__M01.gear_open);
    if (process.env.POPO_SCREENSHOT) await page.screenshot({path:process.env.POPO_SCREENSHOT});
    await tap(540, 178);
    await check(page, () => window.__M01.gear_selected === 4);
    await tap(1049, 203);
    await check(page, () => window.__M01.gear_items.find(item => item.id === 4).locked === true);
    await tap(1015, 554);
    await tap(1015, 554);
    assert.equal((await read(page)).gear_items.length, 4);
    await tap(1049, 203);
    await tap(959, 204);
    await check(page, () => window.__M01.gear_items.find(item => item.id === 4).favorite === true);
    await tap(1015, 554);
    assert.equal((await read(page)).gear_items.length, 4);
    await tap(959, 204);
    await tap(1015, 554);
    await tap(1015, 554);
    await check(page, () => window.__M01.gear_items.length === 3 && window.__M01.ember_wallet === 1);
    await tap(643, 132);
    await tap(183, 569);
    await tap(540, 601);
    await check(page, () => window.__M01.bag_sort === 1 && window.__M01.bag_filter === 1 && window.__M01.floor_filter === 1);
    await tap(691, 59);
    await check(page, () => window.__M01.bag_tab === 1);
    if (process.env.POPO_SCREENSHOT) {
      await tap(622,178);
      await page.screenshot({path:process.env.POPO_SCREENSHOT.replace(".png","-gems.png")});
    }
    await tap(803, 58);
    await check(page, () => window.__M01.gem_open);
    await tap(675, 341);
    await check(page, () => window.__M01.gem_feedback.includes("解鎖"));
    assert.equal((await read(page)).gems[0].active, "soul_ember");
    await tap(900,60);
    await check(page, () => window.__M01.gear_open && window.__M01.bag_tab === 1);
    await tap(921,60);
    await check(page, () => window.__M01.bag_tab === 3);
    await tap(1039, 60);
    await page.waitForTimeout(2000);
    await page.reload({waitUntil:"domcontentloaded"});
    await check(page, () => window.__M01?.outcome === "ready");
    const restored = await read(page);
    assert.equal(restored.gear_items.length, 3);
    assert.equal(restored.ember_wallet, 1);
    assert.equal(restored.floor_filter, 1);
    assert.deepEqual(errors, []);
    console.log("M05 Web mobile bag, lock/favorite, recycling, rarity/sort, gem collection, build routing, filter and reload passed");
    await context.close();
    if (process.env.POPO_LEGACY_URL) await verifyUpgrade(browser, process.env.POPO_LEGACY_URL);
  } finally {
    await browser.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
