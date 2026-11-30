import {spawn} from 'node:child_process';
import {writeFile, mkdir} from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';

const browserPath = process.argv[2];
const outputDir = path.resolve('backend/tests/artifacts');
if (!browserPath) throw new Error('Browser executable required');
await mkdir(outputDir, {recursive: true});
const port = 9227 + Math.floor(Math.random() * 200);
const profile = path.join(os.tmpdir(), `smartdtm-landing-cdp-${port}`);
const browser = spawn(browserPath, [
  '--headless=new', '--disable-gpu', '--no-first-run',
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank',
], {windowsHide: true, stdio: 'ignore'});
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

try {
  let target;
  for (let attempt = 0; attempt < 50; attempt++) {
    try {
      const response = await fetch(`http://127.0.0.1:${port}/json/list`);
      const tabs = await response.json();
      target = tabs.find(tab => tab.type === 'page');
      if (target) break;
    } catch { /* browser starting */ }
    await sleep(200);
  }
  if (!target) throw new Error('Browser debugging endpoint unavailable');
  const socket = new WebSocket(target.webSocketDebuggerUrl);
  const pending = new Map();
  let nextId = 1;
  await new Promise((resolve, reject) => {
    socket.addEventListener('open', resolve, {once: true});
    socket.addEventListener('error', reject, {once: true});
  });
  socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    if (!message.id || !pending.has(message.id)) return;
    const {resolve, reject} = pending.get(message.id);
    pending.delete(message.id);
    message.error ? reject(new Error(message.error.message)) : resolve(message.result);
  });
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = nextId++;
    pending.set(id, {resolve, reject});
    socket.send(JSON.stringify({id, method, params}));
  });
  const evaluate = async expression => {
    const result = await send('Runtime.evaluate', {expression, returnByValue: true});
    return result.result.value;
  };
  await send('Page.enable');
  await send('Runtime.enable');
  const exceptions = [];
  socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    if (message.method === 'Runtime.exceptionThrown') exceptions.push(message.params.exceptionDetails.text);
  });
  const widths = [320, 360, 390, 430, 768, 1024, 1280, 1440, 1920];
  for (const width of widths) {
    const height = width < 700 ? 844 : 900;
    await send('Emulation.setDeviceMetricsOverride', {
      width, height, deviceScaleFactor: 1, mobile: width < 700,
    });
    await send('Page.navigate', {url: 'http://127.0.0.1:8181/'});
    await sleep(1400);
    const metrics = await evaluate(`({width:innerWidth,scrollWidth:document.documentElement.scrollWidth,
      header:document.querySelector('.site-header')?.getBoundingClientRect().width,
      menu:document.querySelector('.menu-toggle')?.getAttribute('aria-expanded')})`);
    console.log(`${width}px ${JSON.stringify(metrics)}`);
    if ([320, 390, 768, 1440].includes(width)) {
      const image = await send('Page.captureScreenshot', {format: 'png', captureBeyondViewport: false});
      await writeFile(path.join(outputDir, `landing_emulated_${width}.png`), Buffer.from(image.data, 'base64'));
    }
    if (width === 390) {
      const opened = await evaluate(`(document.querySelector('.menu-toggle').click(),
        document.querySelector('.menu-toggle').getAttribute('aria-expanded'))`);
      const closed = await evaluate(`(document.querySelector('#site-navigation a[href="#eglise"]').click(),
        document.querySelector('.menu-toggle').getAttribute('aria-expanded'))`);
      console.log(`mobile menu opened=${opened} closed=${closed}`);
      await evaluate("document.querySelector('#contact').scrollIntoView({behavior:'instant'})");
      await sleep(450);
      const contactMobile = await send('Page.captureScreenshot', {format: 'png', captureBeyondViewport: false});
      await writeFile(path.join(outputDir, 'landing_contact_social_390.png'),
        Buffer.from(contactMobile.data, 'base64'));
    }
  }
  await send('Emulation.setDeviceMetricsOverride', {width: 1440, height: 900, deviceScaleFactor: 1, mobile: false});
  await send('Page.navigate', {url: 'http://127.0.0.1:8181/?fixture=populated'});
  await sleep(1400);
  const before = await evaluate(`document.querySelector('[data-slide].is-active')?.dataset.slide`);
  const after = await evaluate(`(document.querySelector('[data-next]').click(), document.querySelector('[data-slide].is-active')?.dataset.slide)`);
  const swipe = await evaluate(`(() => { const el = document.querySelector('[data-carousel]');
    el.dispatchEvent(new PointerEvent('pointerdown', {bubbles:true,pointerType:'touch',clientX:250}));
    el.dispatchEvent(new PointerEvent('pointerup', {bubbles:true,pointerType:'touch',clientX:100}));
    return document.querySelector('[data-slide].is-active')?.dataset.slide; })()`);
  console.log(`carousel before=${before} next=${after} swipe=${swipe}`);
  const layout = await send('Page.getLayoutMetrics');
  const size = layout.cssContentSize;
  for (let y = 0; y < size.height; y += 650) {
    await evaluate(`window.scrollTo({top:${y},behavior:'instant'})`);
    await sleep(120);
  }
  await evaluate("window.scrollTo({top:0,behavior:'instant'})");
  await sleep(1000);
  console.log(`revealed=${await evaluate("document.querySelectorAll('[data-reveal].visible').length")}/${await evaluate("document.querySelectorAll('[data-reveal]').length")}`);
  const full = await send('Page.captureScreenshot', {format: 'png', captureBeyondViewport: true,
    clip: {x: 0, y: 0, width: 1440, height: size.height, scale: 1}});
  await writeFile(path.join(outputDir, 'landing_full_fixture_1440.png'), Buffer.from(full.data, 'base64'));
  await evaluate("document.querySelector('#contact').scrollIntoView({behavior:'instant'})");
  await sleep(450);
  const contact = await send('Page.captureScreenshot', {format: 'png', captureBeyondViewport: false});
  await writeFile(path.join(outputDir, 'landing_contact_social_1440.png'), Buffer.from(contact.data, 'base64'));
  console.log(`page exceptions=${JSON.stringify(exceptions)}`);
  socket.close();
} finally {
  browser.kill();
}
