const assert = require('node:assert/strict');
const { chromium, devices, webkit } = require('playwright');

const baseURL = process.env.GROUNDWORKS_WEB_URL ?? 'http://127.0.0.1:4173/idle-groundwork-tycoon/';

async function savedGame(page) {
  return page.evaluate(async () => {
    for (const { name } of await indexedDB.databases()) {
      const database = await new Promise((resolve, reject) => {
        const request = indexedDB.open(name);
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(request.error);
      });
      try {
        if (!database.objectStoreNames.contains('FILE_DATA')) continue;
        const entries = await new Promise((resolve, reject) => {
          const request = database.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor();
          request.onsuccess = () => {
            const entry = request.result;
            if (!entry || String(entry.key).endsWith('/groundworks.json')) {
              resolve(entry?.value?.contents);
            } else {
              entry.continue();
            }
          };
          request.onerror = () => reject(request.error);
        });
        if (entries) return JSON.parse(new TextDecoder().decode(entries));
      } finally {
        database.close();
      }
    }
    return null;
  });
}

async function waitForSave(page, predicate) {
  for (let attempt = 0; attempt < 60; attempt++) {
    const save = await savedGame(page);
    if (save && predicate(save)) return save;
    await new Promise(resolve => setTimeout(resolve, 250));
  }
  assert.fail('Expected the game to checkpoint to IndexedDB');
}

async function loadGame(page, reload = false) {
  const startup = page.waitForEvent('console', {
    predicate: message => message.text().includes('Compatibility - Using Device'),
  });
  if (reload) await page.reload();
  else await page.goto(baseURL);
  await startup;
}

async function holdSite(page, context, engine) {
  if (engine === chromium) {
    const session = await context.newCDPSession(page);
    await session.send('Input.dispatchTouchEvent', {
      type: 'touchStart', touchPoints: [{ x: 180, y: 305 }],
    });
    try {
      await waitForSave(page, save => save.tutorial === 2);
      await new Promise(resolve => setTimeout(resolve, 1500));
    } finally {
      await session.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      await session.detach();
    }
  } else {
    // Playwright only exposes a multi-step touch gesture in Chromium.
    // A held mouse press exercises the same repeat timer in WebKit.
    await page.mouse.move(180, 305);
    await page.mouse.down();
    try {
      await waitForSave(page, save => save.tutorial === 2);
      await new Promise(resolve => setTimeout(resolve, 1500));
    } finally {
      await page.mouse.up();
    }
  }
}

async function checkMobile(engine, device) {
  const options = engine === chromium ? {
    executablePath: process.env.GROUNDWORKS_CHROMIUM_PATH,
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
  } : {};
  const browser = await engine.launch(options);
  try {
    const context = await browser.newContext({
      ...devices[device], viewport: { width: 390, height: 844 }, deviceScaleFactor: 1,
    });
    const page = await context.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', message => {
      if (message.type() === 'error' || /SCRIPT ERROR:/.test(message.text())) {
        const source = message.location().url;
        errors.push(source ? `${message.text()} (${source})` : message.text());
      }
    });
    await loadGame(page);
    await waitForSave(page, save => save.tutorial === 0);
    assert.equal(await page.evaluate(() => crossOriginIsolated), false);
    await page.touchscreen.tap(180, 305);
    await waitForSave(page, save => save.tutorial === 1 && save.work === 1);
    await holdSite(page, context, engine);
    await page.touchscreen.tap(331, 495);
    const purchased = await waitForSave(page, save => save.levels.dig === 1);
    await loadGame(page, true);
    await waitForSave(page, save => save.levels.dig === 1 && save.stamp > purchased.stamp);
    await page.touchscreen.tap(180, 305);
    await waitForSave(page, save => save.levels.dig === 1 && (
      save.stage > purchased.stage || save.work > purchased.work
    ));
    for (const [width, height] of [[360, 640], [390, 844], [430, 932]]) {
      await page.setViewportSize({ width, height });
      await page.waitForFunction(({ width, height }) => {
        const box = document.querySelector('#canvas').getBoundingClientRect();
        return Math.abs(box.width - width) < 2 && Math.abs(box.height - height) < 2;
      }, { width, height });
    }
    assert.ok(errors.length === 0, `${engine.name()} reported: ${errors.join(" | ")}`);
    console.log(`${engine.name()}: touch, sustained work, purchase, reload and portrait resize passed`);
  } finally {
    await browser.close();
  }
}

(async () => {
  if (process.argv.includes('--webkit')) {
    await checkMobile(webkit, 'iPhone 13');
  } else {
    await checkMobile(chromium, 'Pixel 7');
  }
})().catch(error => {
  console.error(error.stack);
  console.error(error.message);
  process.exitCode = 1;
});
