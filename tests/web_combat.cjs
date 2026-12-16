const assert = require("node:assert/strict");
const { chromium } = require("playwright");

const origin = process.env.POPO_WEB_URL || "http://127.0.0.1:8772/";
const check = (p, f, arg, timeout = 24000) => p.waitForFunction(f, arg, { timeout });
const state = p => p.evaluate(() => window.__M01);

(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.POPO_CHROMIUM || undefined,
    args: ["--no-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--disable-dev-shm-usage"]
  });
  try {
    const page = await browser.newPage({ viewport: { width: 844, height: 390 }, isMobile: true, hasTouch: true, deviceScaleFactor: 1 });
    const errors = [];
    page.on("pageerror", e => errors.push(e.message));
    page.on("console", e => {
      if (e.type() === "error" && /SCRIPT ERROR|RuntimeError/.test(e.text())) errors.push(e.text());
    });
    await page.addInitScript(() => {
      window.telemetry = { peak: 0, connecting: 0 };
      const baseConnect = AudioNode.prototype.connect;
      AudioNode.prototype.connect = function (destination, ...rest) {
        const result = baseConnect.call(this, destination, ...rest);
        if (destination instanceof AudioDestinationNode) {
          const analyzer = this.context.createAnalyser();
          analyzer.fftSize = 512;
          baseConnect.call(this, analyzer);
          const frame = new Float32Array(512);
          window.telemetry.connecting++;
          function sample() {
            analyzer.getFloatTimeDomainData(frame);
            for (const volume of frame) window.telemetry.peak = Math.max(window.telemetry.peak, Math.abs(volume));
            requestAnimationFrame(sample);
          }
          requestAnimationFrame(sample);
        }
        return result;
      };
    });
    await page.goto(origin + "?probe=1", { waitUntil: "domcontentloaded" });
    await check(page, () => window.__M01?.outcome === "ready" && document.querySelector("#loading").hidden);
    assert.equal((await state(page)).version, process.env.POPO_WEB_VERSION || "0.5.0");
    const box = await page.locator("canvas").boundingBox();
    const scale = Math.min(box.width / 1152, box.height / 648);
    const tap = async (x, y) => page.touchscreen.tap(box.x + (box.width - 1152 * scale) / 2 + x * scale,
      box.y + (box.height - 648 * scale) / 2 + y * scale);
    await tap(576, 385);
    await check(page, () => window.__M01.outcome === "" && window.__M01.enemies === 12);
    await tap(1070, 42);
    await tap(978, 219);
    await check(page, () => window.__M01.training.target === "角色" && window.__M01.enemies === 1);
    assert.equal((await state(page)).icons, 11);
    await tap(974, 571);
    await check(page, () => window.__M01.training.total >= 45 && window.__M01.training.ailments.burn === 1
       && (window.__M01.audio.cast ?? 0) > 0 && (window.__M01.audio.hit ?? 0) > 0);
    await check(page, () => window.telemetry.peak > 0.001);
    const base = await state(page);
    console.log("Lab fire damage, active burn, 11 loaded icons and decoded speaker signal",
      JSON.stringify({ damage: base.training.total, dps: base.training.dps, audio: base.audio, signal: await page.evaluate(() => window.telemetry) }));
    for (let i = 0; i < 4; i++) await tap(340, 166);
    await check(page, () => window.__M01.training.attribute === "暴擊率");
    for (let i = 0; i < 4; i++) await tap(330, 205);
    await check(page, () => window.__M01.training.value === 1);
    const visualCount = (await state(page)).particles;
    await tap(963, 486);
    try {
      await check(page, before => window.__M01.training.ailments.chill === 1 && (window.__M01.events.critical ?? 0) > 0
        && (window.__M01.audio.critical ?? 0) > 0 && window.__M01.particles > before, visualCount);
    } catch (error) {
      console.error("Frost verification", await state(page), errors);
      throw error;
    }
    await tap(1039, 438);
    await check(page, () => window.__M01.training.ailments.shock === 1);
    await tap(334, 245);
    await check(page, () => window.__M01.training.ailments.poison > 0);
    await tap(212, 292);
    await check(page, () => Object.keys(window.__M01.cooldowns).length === 0);
    await tap(85, 292);
    await check(page, () => window.__M01.mana === 100 && window.__M01.health === 160);
    if (process.env.POPO_M02_SCREENSHOT) await page.screenshot({path: process.env.POPO_M02_SCREENSHOT});
    for (let i = 0; i < 8; i++) await tap(340, 166);
    await check(page, () => window.__M01.training.attribute === "格擋率");
    for (let i = 0; i < 5; i++) await tap(330, 205);
    await check(page, () => window.__M01.training.value === 0.75);
    for (let i = 0; i < 8; i++) {
      const frame = (await state(page)).frames;
      await tap(310, 292);
      await check(page, n => window.__M01.frames > n + 3, frame);
      if ((await state(page)).audio.block) break;
    }
    const final = await state(page);
    assert.ok(final.events.block && final.audio.block, "Actual shield block needs to emit and play");
    console.log("Frost/critical, shock, poison, mana refill, cooldown reset and block cue", JSON.stringify(final.audio));
    await tap(307, 369);
    await check(page, () => window.__M01.enemies === 12 && Object.keys(window.__M01.training).length === 0);
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
