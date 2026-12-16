const assert = require("node:assert/strict");
const { chromium } = require("playwright");

const origin = process.env.POPO_WEB_URL || "http://127.0.0.1:8765/";
const version = process.env.POPO_WEB_VERSION || "0.4.0";
const read = page => page.evaluate(() => window.__M01);
const check = (page, condition, args) => page.waitForFunction(condition, args, { timeout: 45000 });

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
    await page.goto(origin + "?probe=1", { waitUntil: "domcontentloaded" });
    await check(page, () => window.__M01?.outcome === "ready");
    assert.equal((await read(page)).version, version);
    const box = await page.locator("canvas").boundingBox();
    const scale = Math.min(box.width / 1152, box.height / 648);
    const tap = (x, y) => page.touchscreen.tap(
      box.x + (box.width - 1152 * scale) / 2 + x * scale,
      box.y + (box.height - 648 * scale) / 2 + y * scale
    );

    await tap(576, 385);
    await tap(1070, 42);
    await tap(968, 219);
    await check(page, () => window.__M01?.training?.dps !== undefined);
    await tap(974, 571);
    await check(page, () => (window.__M01.training.types.fire || 0) >= 45);
    const baseline = (await read(page)).training.types.fire;

    await tap(729, 43);
    await check(page, () => window.__M01.gear_open);
    await tap(540, 299);
    await check(page, () => window.__M01.gear_selected === 2);
    assert.ok((await read(page)).gear_preview.some(([key, value]) => key === "spell_damage" && value === 8));
    await tap(838, 554);
    await check(page, () => window.__M01.gear_worn.weapon === 2 && window.__M01.gear_stats.mana === 111);
    await tap(540, 359);
    await check(page, () => window.__M01.gear_selected === 1);
    assert.ok((await read(page)).gear_preview.some(([key, value]) => key === "spell_damage" && value === -8));
    if (process.env.POPO_SCREENSHOT) await page.screenshot({ path: process.env.POPO_SCREENSHOT });
    await tap(1040, 59);
    await check(page, () => !window.__M01.gear_open);
    await tap(92, 292);
    await tap(195, 292);
    await tap(301, 335);
    await check(page, () => window.__M01.training.total === 0);
    await tap(974, 571);
    await check(page, before => (window.__M01.training.types.fire || 0) > before, baseline);
    const equippedDamage = (await read(page)).training.types.fire;

    await tap(729, 43);
    await check(page, () => window.__M01.gear_open);
    await tap(540, 299);
    await tap(838, 554);
    await check(page, () => !window.__M01.gear_worn.weapon && window.__M01.gear_stats.spell_damage === 0);
    await tap(838, 554);
    await check(page, () => window.__M01.gear_worn.weapon === 2);
    await tap(1040, 59);
    await page.waitForTimeout(1800);
    await page.reload({ waitUntil: "domcontentloaded" });
    await check(page, () => window.__M01?.outcome === "ready");
    const restored = await read(page);
    assert.equal(restored.gear_worn.weapon, 2);
    assert.equal(restored.gear_stats.spell_damage, 8);
    assert.equal(restored.gear_stats.mana, 111);
    assert.equal(restored.gear_items.length, 4);
    assert.equal(restored.gems.length, 3);
    assert.deepEqual(errors, []);
    console.log(JSON.stringify({ baseline, equippedDamage, checked: "touch equip, comparison, actual fire damage, unequip, IndexedDB reload, M03 presets" }));
  } finally {
    await browser.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
