const assert = require("node:assert/strict");
const { chromium } = require("playwright");

const url = new URL(process.env.POPO_WEB_URL || "http://127.0.0.1:8765/");
url.searchParams.set("probe", "1");
const version = process.env.POPO_WEB_VERSION || "0.5.0";
const wait = (page, predicate, argument, timeout = 25000) =>
  page.waitForFunction(predicate, argument, { timeout });
const state = page => page.evaluate(() => window.__M01);

async function open(browser, viewport, mobile = false) {
  const context = await browser.newContext({
    viewport, isMobile: mobile, hasTouch: mobile, deviceScaleFactor: mobile ? 2 : 1
  });
  const page = await context.newPage();
  const errors = [];
  page.on("pageerror", error => errors.push(error.message));
  page.on("console", entry => {
    if (entry.type() === "error" && /SCRIPT ERROR|RuntimeError/.test(entry.text())) errors.push(entry.text());
  });
  await page.goto(url.href, { waitUntil: "domcontentloaded" });
  await wait(page, () => window.__M01?.outcome === "ready" && document.querySelector("#loading").hidden);
  assert.equal((await state(page)).version, version);
  return { context, page, errors };
}

async function verifyMobile(browser) {
  const { context, page, errors } = await open(browser, { width: 852, height: 393 }, true);
  const canvas = await page.locator("#canvas").boundingBox();
  const scale = Math.min(canvas.width / 1152, canvas.height / 648);
  const point = (x, y, id = 0) => ({
    x: canvas.x + (canvas.width - 1152 * scale) / 2 + x * scale,
    y: canvas.y + (canvas.height - 648 * scale) / 2 + y * scale,
    id
  });
  const tap = async (x, y) => {
    const pos = point(x, y);
    await page.touchscreen.tap(pos.x, pos.y);
  };
  const cdp = await context.newCDPSession(page);
  const touch = (type, ...touchPoints) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints });
  await tap(576, 385);
  await wait(page, () => window.__M01.outcome === "" && window.__M01.enemies === 12);
  assert.equal((await state(page)).touch, true);

  const before = (await state(page)).position;
  const start = point(-56, 562);
  const diagonal = point(6, 518);
  await touch("touchStart", start);
  await touch("touchMove", diagonal);
  await wait(page, ([x, y]) => {
    const { position } = window.__M01;
    return position[0] > x + 0.45 && position[1] < y - 0.28;
  }, before);
  console.log("Mobile floating diagonal world position", before, "->", (await state(page)).position);
  await touch("touchEnd");
  await wait(page, () => window.__M01.movement.every(axis => axis === 0));
  const stopped = await state(page);
  await wait(page, frames => window.__M01.frames > frames + 8, stopped.frames);
  assert.deepEqual((await state(page)).position, stopped.position, "Releasing the touch must stop world movement");

  await tap(1070, 42);
  await tap(884, 138);
  await wait(page, () => window.__M01.mode === 25);
  await tap(1070, 42);
  const origin = point(127, 529);
  const east = point(183, 529);
  const fire = point(974, 571, 1);
  const aimed = point(974, 515, 1);
  await touch("touchStart", origin);
  await touch("touchMove", east);
  await wait(page, () => window.__M01.position[0] > 0.35 && window.__M01.movement[0] > 0.5);
  const moving = (await state(page)).position;
  await touch("touchStart", east, fire);
  await touch("touchMove", east, aimed);
  await touch("touchEnd", aimed);
  await wait(page, x => window.__M01.cooldowns.soul_ember > 0
    && window.__M01.position[0] > x + 0.15 && window.__M01.movement[0] > 0.5, moving[0]);

  const cancelButton = point(963, 486, 2);
  await touch("touchStart", east, cancelButton);
  await wait(page, () => window.__M01.movement[0] > 0.5);
  // Emit the browser cancellation for this touch only, matching an interrupted second finger.
  await page.evaluate(pos => {
    const canvas = document.querySelector("#canvas");
    const changed = new Touch({ identifier: pos.id, target: canvas, clientX: pos.x, clientY: pos.y });
    canvas.dispatchEvent(new TouchEvent("touchcancel", { changedTouches: [changed], bubbles: true, cancelable: true }));
  }, cancelButton);
  await touch("touchEnd", cancelButton);
  const beforeCancel = await state(page);
  await wait(page, frames => window.__M01.frames > frames + 5, beforeCancel.frames);
  assert.ok(!(await state(page)).cooldowns.rime_edge, "Canceling the skill touch must not cast");
  assert.ok((await state(page)).movement[0] > 0.5, "Canceling another touch must not stop the joystick");

  await page.evaluate(() => window.dispatchEvent(new PageTransitionEvent("pagehide", { persisted: true })));
  await wait(page, () => window.__M01.movement.every(axis => axis === 0));
  const background = await state(page);
  await touch("touchMove", point(196, 529));
  await touch("touchEnd");
  await page.evaluate(() => window.dispatchEvent(new PageTransitionEvent("pageshow", { persisted: true })));
  await wait(page, frames => window.__M01.frames > frames + 5, background.frames);
  assert.deepEqual((await state(page)).position, background.position, "A stale touch must not move after pagehide");
  const position = (await state(page)).position;
  await touch("touchStart", point(120, 479));
  await touch("touchMove", point(95, 424));
  await wait(page, ([x, y]) => window.__M01.position[0] < x - 0.3
    && window.__M01.position[1] < y - 0.35, position);
  await touch("touchEnd");
  await page.setViewportSize({ width: 393, height: 852 });
  await wait(page, () => getComputedStyle(document.querySelector("#rotate")).display === "grid");
  await page.setViewportSize({ width: 852, height: 393 });
  await wait(page, () => getComputedStyle(document.querySelector("#rotate")).display === "none");
  assert.deepEqual(errors, []);
  console.log("Mobile release, simultaneous aim/cast, individual cancel, page lifecycle and rotation passed");
  await context.close();
}

async function verifyDesktop(browser) {
  const { context, page, errors } = await open(browser, { width: 864, height: 486 });
  const click = (x, y) => page.mouse.click(x * 0.75, y * 0.75);
  await click(576, 385);
  await wait(page, () => window.__M01.outcome === "");
  await page.keyboard.press("Tab");
  await page.keyboard.press("1");
  await wait(page, () => window.__M01.mode === 25);
  for (const [key, axis, sign] of [["d", 0, 1], ["a", 0, -1], ["s", 1, 1], ["w", 1, -1]]) {
    const position = (await state(page)).position;
    await page.keyboard.down(key);
    await wait(page, ([coordinate, direction, previous]) =>
      (window.__M01.position[coordinate] - previous) * direction > 0.40, [axis, sign, position[axis]]);
    await page.keyboard.up(key);
    await wait(page, () => window.__M01.movement.every(value => value === 0));
  }

  await click(884, 138);
  await wait(page, () => window.__M01.position[0] === 0 && window.__M01.position[1] === 0);
  await page.keyboard.down("w");
  await wait(page, () => window.__M01.position[1] < -3.5);
  const nearColumn = await state(page);
  await wait(page, frames => window.__M01.frames > frames + 16, nearColumn.frames);
  const z = (await state(page)).position[1];
  assert.ok(z > -4.02 && z < -3.55, "The center column should stop the player");
  await page.keyboard.up("w");

  await page.mouse.move(570, 245);
  await page.keyboard.press("q");
  await wait(page, () => window.__M01.cooldowns.soul_ember > 0 && window.__M01.facing[0] > 0.5);
  await page.keyboard.press("e");
  await page.keyboard.press("r");
  await wait(page, () => window.__M01.cooldowns.rime_edge > 0 && window.__M01.cooldowns.vault_thunder > 0);
  await page.mouse.click(570, 245);
  await wait(page, () => window.__M01.cooldowns.ash_strike > 0);

  await click(968, 180);
  await wait(page, () => window.__M01.mode === 0);
  await wait(page, () => window.__M01.outcome === "dead", null, 60000);
  await click(576, 385);
  await wait(page, () => window.__M01.outcome === "" && window.__M01.health === 160);
  const restarted = (await state(page)).position;
  await page.keyboard.down("d");
  await wait(page, x => window.__M01.position[0] > x + 0.4, restarted[0]);
  await page.keyboard.up("d");
  assert.deepEqual(errors, []);
  console.log("Desktop WASD, world collision, mouse aim, all attacks, death and retry passed");
  await context.close();
}

(async () => {
  const browser = await chromium.launch({
    executablePath: process.env.POPO_CHROMIUM || undefined,
    args: ["--no-sandbox", "--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader"]
  });
  try {
    await verifyMobile(browser);
    await verifyDesktop(browser);
  } finally {
    await browser.close();
  }
})().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
