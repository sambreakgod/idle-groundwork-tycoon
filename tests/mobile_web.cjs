const assert = require('node:assert/strict');
const { chromium, devices, webkit } = require('playwright');

// Godot's Compatibility renderer can emit this redundant blit diagnostic
// in Linux WebKit. Assert the actual rendered canvas separately.
// https://github.com/godotengine/godot/issues/122816
const webkitSelfBlit = /^WebGL: INVALID_OPERATION: glBlitFramebuffer: Read and write color attachments cannot be the same image\.( \(No more validation messages will be reported\))?$/;

const baseURL = process.env.GROUNDWORKS_WEB_URL ?? 'http://127.0.0.1:4173/idle-groundwork-tycoon/';

async function savedGame(page, overrides = null) {
  return page.evaluate(async overrides => {
    for (const { name } of await indexedDB.databases()) {
      const database = await new Promise((resolve, reject) => {
        const request = indexedDB.open(name);
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(request.error);
      });
      try {
        if (!database.objectStoreNames.contains('FILE_DATA')) continue;
        const tx = database.transaction('FILE_DATA', overrides ? 'readwrite' : 'readonly');
        let save = null;
        await new Promise((resolve, reject) => {
          const request = tx.objectStore('FILE_DATA').openCursor();
          tx.oncomplete = resolve;
          tx.onerror = () => reject(tx.error);
          tx.onabort = () => reject(tx.error);
          request.onsuccess = () => {
            const entry = request.result;
            if (!entry) return;
            if (!String(entry.key).endsWith('/groundworks.json')) {
              entry.continue();
              return;
            }
            save = JSON.parse(new TextDecoder().decode(entry.value.contents));
            if (overrides) {
              Object.assign(save, overrides);
              const contents = new TextEncoder().encode(JSON.stringify(save));
              entry.update({ ...entry.value, contents });
            }
          };
        });
        if (save) return save;
      } finally {
        database.close();
      }
    }
    return null;
  }, overrides);
}

async function waitForSave(page, predicate, attempts = 220) {
  for (let attempt = 0; attempt < attempts; attempt++) {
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
  await Promise.all([startup, reload ? page.reload() : page.goto(baseURL)]);
}

async function holdSite(page, context, engine) {
  if (engine === chromium) {
    const session = await context.newCDPSession(page);
    await session.send('Input.dispatchTouchEvent', {
      type: 'touchStart', touchPoints: [{ x: 180, y: 305 }],
    });
    try {
      await waitForSave(page, save => save.tutorial === 2 && save.balance >= 23 && save.work >= 1);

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
      await waitForSave(page, save => save.tutorial === 2 && save.balance >= 23 && save.work >= 1);

    } finally {
      await page.mouse.up();
    }
  }
}

async function countWorksiteColour(page, colour, region) {
  const screenshot = (await page.screenshot()).toString('base64');
  return page.evaluate(async ({ screenshot, colour, region }) => {
    const image = new Image();
    image.src = `data:image/png;base64,${screenshot}`;
    await image.decode();
    const canvas = document.createElement('canvas');
    canvas.width = image.naturalWidth;
    canvas.height = image.naturalHeight;
    const context = canvas.getContext('2d');
    context.drawImage(image, 0, 0);
    const pixels = context.getImageData(...region).data;
    let count = 0;
    for (let index = 0; index < pixels.length; index += 4) {
      if (colour.every((value, channel) => Math.abs(value - pixels[index + channel]) < 4)) count++;
    }
    return count;
  }, { screenshot, colour, region });
}

async function checkDrainageInstallation(page, seedPage) {
  for (const house of [0, 1]) {
    for (const [stage, colour] of [[1, [255,116,31]], [2, [225,219,196]]]) {
      await page.goto(seedPage);
      await savedGame(page, { site: 2, house, stage, work: 0.9999999, stage_workload: 1, tutorial: 6, reduced_motion: true });
      await loadGame(page);
      await waitForSave(page, save => save.site === 2 && save.house === house && save.stage === stage);
      // Enter the live plot through the roof on both sides of the road.
      // The pixel assertions below depend on reaching the right close-up.
      await page.touchscreen.tap(...(house === 0 ? [88,220] : [288,277]));
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      // Isolate the last connection where the new pipe or chamber appears.
      const region = house === 0 ? [191, 500, 28, 29] : [177, 522, 28, 30];
      const before = await countWorksiteColour(page, colour, region);
      await page.touchscreen.tap(180, 305);
      await waitForSave(page, save => save.site === 2 && save.house === house && save.stage === stage + 1);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const after = await countWorksiteColour(page, colour, region);
      assert.ok(after > before + 6, `House ${house + 1} should draw an installed ${stage === 1 ? 'pipe section' : 'chamber'} (${before} → ${after} pixels)`);
    }
  }
}

async function checkPatioInstallation(page, seedPage) {
  for (const house of [0, 1]) {
    const pavingColour = house === 0 ? [228,180,132] : [188,134,151];
    for (const [stage, colour] of [[2, [230,197,154]], [3, [184,175,161]], [5, pavingColour]]) {
      await page.goto(seedPage);
      await savedGame(page, { site: 3, house, stage, work: 0.99999999, stage_workload: 1, tutorial: 6, reduced_motion: true });
      await loadGame(page);
      await waitForSave(page, save => save.site === 3 && save.house === house && save.stage === stage);
      await page.touchscreen.tap(341, 70); // Close-up
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      await page.touchscreen.tap(180, 305);
      await waitForSave(page, save => save.site === 3 && save.house === house && save.stage === stage + 1);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      const visible = await countWorksiteColour(page, colour, [32, 430, 325, 210]);
      assert.ok(visible > 16, `Patio ${house + 1} should render the completed ${['edging','sub-base','slabs'][[2,3,5].indexOf(stage)]}`);
    }
  }
}

async function checkExtensionConstruction(page, seedPage) {
  for (const house of [0, 1]) {
    for (const [stage, colour] of [[3,[171,183,177]], [4,[188,181,165]], [7,[201,198,181]]]) {
      await page.goto(seedPage);
      await savedGame(page, { site: 4, house, stage, work: 0.99999999, stage_workload: 1, tutorial: 6, reduced_motion: true });
      await loadGame(page);
      await waitForSave(page, save => save.site === 4 && save.house === house && save.stage === stage);
      await page.touchscreen.tap(341, 70);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      await page.touchscreen.tap(180, 305);
      await waitForSave(page, save => save.site === 4 && save.house === house && save.stage === stage + 1);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      assert.ok(await countWorksiteColour(page, colour, [32, 435, 325, 210]) > 16,
        `Extension ${house + 1} should render completed construction stage ${stage + 1}`);
    }
    await page.goto(seedPage);
    await savedGame(page, { site: 4, house, stage: 8, work: 0.93, stage_workload: 1 });
    await loadGame(page);
    await waitForSave(page, save => save.site === 4 && save.house === house && save.stage === 8);
    await page.touchscreen.tap(341,70);
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    const roof = house === 0 ? [72,92,115] : [41,108,112];
    assert.ok(await countWorksiteColour(page, roof, [32, 425, 325, 175]) > 16,
      `Extension ${house + 1} should render the roof being fitted`);
  }
}

async function checkEstateSignoffs(page, seedPage, signoffs) {
  for (const { site, house, stage, stageBonus, bonus } of signoffs) {
    await page.goto(seedPage);
    // Start in the final few units and use real touch to trigger sign-off.
    await savedGame(page, { site, house, stage, work: 0.99999999, stage_workload: 1, balance: 100 });
    await loadGame(page);
    await waitForSave(page, save => save.site === site && save.house === house && save.stage === stage && save.balance === 100);
    await page.touchscreen.tap(180, 305);
    const checkpoint = await waitForSave(page, save => save.site === site && save.house === house + 1 && save.stage === 0);
    assert.equal(checkpoint.done, false);
    assert.equal(checkpoint.bonus, 0);
    assert.equal(checkpoint.balance, 101 + stageBonus + bonus);
  }
  await loadGame(page, true);
  const latestSite = signoffs.at(-1).site;
  await waitForSave(page, save => save.site === latestSite && save.house === 2 && save.stage === 0);
}

async function checkPreviousEstates(page, context, engine, seedPage) {
  assert.equal(await page.evaluate(() => crossOriginIsolated), false);
  const image = (await page.screenshot()).toString('base64');
  const siteIsVisible = await page.evaluate(async encoded => {
    const image = new Image();
    image.src = `data:image/png;base64,${encoded}`;
    await image.decode();
    const copy = document.createElement('canvas');
    copy.width = image.naturalWidth;
    copy.height = image.naturalHeight;
    const context = copy.getContext('2d');
    context.drawImage(image, 0, 0);
    // Sample the top half of the estate below the HUD.
    const pixels = context.getImageData(15, 150, 360, 255).data;
    let lawn = 0;
    let brick = 0;
    for (let i = 0; i < pixels.length; i += 4) {
      const [r, g, b] = pixels.subarray(i, i + 3);
      if (g > 115 && g > r * 1.12 && g > b * 1.3) lawn++;
      if (r > 140 && r > g * 1.25 && g > b) brick++;
    }
    // Each lot should contain a roof and building, including the houses in
    // the cached layer. Sample away from the street and the numbered tags.
    const roofs = [[88,220],[288,277],[90,378],[288,431],[84,536],[288,594]];
    const allHousesVisible = roofs.every(([x,y]) => {
      const pixels = context.getImageData(x-25,y-20,50,40).data;
      let building = 0;
      for (let i = 0; i < pixels.length; i += 4) {
        const [r,g,b] = pixels.subarray(i,i+3);
        if (g < 135 && b > g*0.7 && (r >= g*1.15 || b > r*0.68)) building++;
      }
      return building > 150;
    });
    return lawn > 3000 && brick > 300 && allHousesVisible;
  }, image);
  assert.ok(siteIsVisible, 'The lawn and all six estate houses should render');
  // The green Active job button is exclusive to viewing an inactive property.
  // Enter via house 4, leave via Estate, then work on the road. The first
  // checkpoint must still be £1, with no tap credited to either camera action.
  await page.touchscreen.tap(288, 431);
  let returnButton = 0;
  for (let frame = 0; frame < 12 && returnButton < 100; frame++) {
    returnButton = await countWorksiteColour(page, [113,228,157], [250,695,135,90]);
  }
  assert.ok(returnButton >= 100, 'Inactive house close-up should offer Active job');
  await page.touchscreen.tap(341, 70);
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  await page.touchscreen.tap(180, 305);
  await waitForSave(page, save => save.tutorial === 1 && save.balance === 1 && Math.abs(save.work - 0.11) < 1e-8);
  await page.touchscreen.tap(180, 305);
  await page.touchscreen.tap(180, 305);
  await waitForSave(page, save => save.balance === 3 && Math.abs(save.work - 0.33) < 1e-8);
  // The headless suite checks the full pacing curve. Seed a near-affordable
  // balance in this isolated browser context to exercise the real hold and
  // purchase paths without making the browser test grind for two minutes.
  await page.goto(seedPage);
  assert.equal((await savedGame(page, { balance: 22.3 })).balance, 22.3);
  await loadGame(page);
  await holdSite(page, context, engine);
  await page.touchscreen.tap(118, 817); // Upgrades tab
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  await page.touchscreen.tap(329, 191); // Buy the shovel
  const purchased = await waitForSave(page, save => save.levels.dig === 1 && save.house === 0);
  await loadGame(page, true);
  await waitForSave(page, save => save.levels.dig === 1 && save.stamp > purchased.stamp);
  await page.touchscreen.tap(180, 305);
  await waitForSave(page, save => save.levels.dig === 1 && (
    save.stage > purchased.stage || save.work > purchased.work
  ) && Math.abs(save.balance - purchased.balance - 1) < 1e-8);
  await checkDrainageInstallation(page, seedPage);
  await checkPatioInstallation(page, seedPage);
  await checkEstateSignoffs(page, seedPage, [
    { site: 0, house: 0, stage: 3, stageBonus: 39, bonus: 15 },
    { site: 0, house: 1, stage: 3, stageBonus: 39, bonus: 18 },
    { site: 1, house: 0, stage: 4, stageBonus: 72, bonus: 40 },
    { site: 1, house: 1, stage: 4, stageBonus: 72, bonus: 55 },
    { site: 2, house: 0, stage: 4, stageBonus: 210, bonus: 150 },
    { site: 2, house: 1, stage: 4, stageBonus: 210, bonus: 175 },
    { site: 3, house: 0, stage: 6, stageBonus: 336, bonus: 260 },
    { site: 3, house: 1, stage: 6, stageBonus: 336, bonus: 320 },
  ]);
  for (const [width, height] of [[360, 640], [390, 844], [430, 932]]) {
    await page.setViewportSize({ width, height });
    await page.waitForFunction(({ width, height }) => {
      const box = document.querySelector('#canvas').getBoundingClientRect();
      return Math.abs(box.width - width) < 2 && Math.abs(box.height - height) < 2;
    }, { width, height });
  }
}

async function checkHouseExtensions(page, context, engine, seedPage) {
  await checkExtensionConstruction(page, seedPage);
  await checkEstateSignoffs(page, seedPage, [
    { site: 4, house: 0, stage: 8, stageBonus: 684, bonus: 520 },
    { site: 4, house: 1, stage: 8, stageBonus: 684, bonus: 610 },
  ]);
}

async function checkCarPark(page, context, engine, seedPage) {
  for (const house of [0, 1]) {
    for (const [stage, colour] of [[1,[189,179,160]], [3,[72,79,85]]]) {
      await page.goto(seedPage);
      await savedGame(page, { site: 5, house, stage, work: 0.99999999, stage_workload: 1, tutorial: 6, reduced_motion: true });
      await loadGame(page);
      await waitForSave(page, save => save.site === 5 && save.house === house && save.stage === stage);
      await page.touchscreen.tap(341, 70); // Close-up
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      await page.touchscreen.tap(180, 305);
      await waitForSave(page, save => save.site === 5 && save.house === house && save.stage === stage + 1);
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
      assert.ok(await countWorksiteColour(page, colour, [34,429,320,205]) > 14,
        `Zone ${house + 1} should render the completed ${stage === 1 ? 'aggregate' : 'tarmac'}`);
    }
  }
  await checkEstateSignoffs(page, seedPage, [
    { site: 5, house: 0, stage: 4, stageBonus: 690, bonus: 380 },
    { site: 5, house: 1, stage: 4, stageBonus: 690, bonus: 760 },
  ]);
  const marked = await countWorksiteColour(page, [255,241,204], [60,181,240,255]);
  assert.ok(marked > 8, 'The signed-off bays should retain painted lines after reload');
}

async function checkMobile(engine, device, scenario, retry = true) {
  const options = engine === chromium ? {
    executablePath: process.env.GROUNDWORKS_CHROMIUM_PATH,
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
  } : {};
  const browser = await engine.launch(options);
  let started = false;
  try {
    const context = await browser.newContext({
      ...devices[device], viewport: { width: 390, height: 844 }, deviceScaleFactor: 1,
    });
    const page = await context.newPage();
    const errors = [];
    let sawWebkitSelfBlit = false;
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', message => {
      if (engine === webkit && webkitSelfBlit.test(message.text())) {
        sawWebkitSelfBlit = true;
      } else if (message.type() === 'error' || /SCRIPT ERROR:/.test(message.text())) {
        const source = message.location().url;
        errors.push(source ? `${message.text()} (${source})` : message.text());
      }
    });
    await loadGame(page);
    started = true;
    await waitForSave(page, save => save.tutorial === 0);
    const seedPage = new URL('/__groundworks_test__', baseURL).href;
    await page.route(seedPage, route => route.fulfill({ contentType: 'text/html', body: '' }));
    await scenario(page, context, engine, seedPage);
    assert.ok(errors.length === 0, `${engine.name()} reported: ${[...new Set(errors)].join(' | ')}`);
    if (sawWebkitSelfBlit) {
      console.warn('Linux WebKit reported the known Godot framebuffer self-blit diagnostic.');
    }
    console.log(`${engine.name()}: ${scenario.name} passed`);
  } catch (error) {
    if (started || engine !== webkit || !retry || !error.message.includes('Page crashed')) throw error;
    console.warn('WebKit crashed during startup. Retrying once with a fresh browser.');
  } finally {
    await browser.close();
  }
  if (!started) await checkMobile(engine, device, scenario, false);
}

(async () => {
  const useWebKit = process.argv.includes('--webkit');
  const engine = useWebKit ? webkit : chromium;
  const device = useWebKit ? 'iPhone 13' : 'Pixel 7';
  await checkMobile(engine, device, checkPreviousEstates);
  await checkMobile(engine, device, checkHouseExtensions);
  await checkMobile(engine, device, checkCarPark);
})().catch(error => {
  console.error(error.stack);
  console.error(error.message);
  process.exitCode = 1;
});
