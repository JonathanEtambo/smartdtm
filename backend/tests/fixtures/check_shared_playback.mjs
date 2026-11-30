import {spawn} from 'node:child_process';
import {mkdir, writeFile} from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';

const executable = process.argv[2];
if (!executable) throw new Error('Browser executable required');
const port = 9300 + Math.floor(Math.random() * 200);
const profile = path.join(os.tmpdir(), `smartdtm-share-cdp-${port}`);
const browser = spawn(executable, [
  '--headless=new', '--disable-gpu', '--no-first-run',
  '--autoplay-policy=no-user-gesture-required',
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank',
], {windowsHide: true, stdio: 'ignore'});
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
const output = path.resolve('backend/tests/artifacts');
await mkdir(output, {recursive: true});

try {
  let target;
  for (let attempt = 0; attempt < 50; attempt++) {
    try {
      const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
      target = tabs.find(tab => tab.type === 'page');
      if (target) break;
    } catch { /* browser starting */ }
    await sleep(200);
  }
  if (!target) throw new Error('Browser debugging endpoint unavailable');
  const socket = new WebSocket(target.webSocketDebuggerUrl);
  const pending = new Map();
  let id = 1;
  await new Promise((resolve, reject) => {
    socket.addEventListener('open', resolve, {once: true});
    socket.addEventListener('error', reject, {once: true});
  });
  socket.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    if (!pending.has(message.id)) return;
    const {resolve, reject} = pending.get(message.id);
    pending.delete(message.id);
    message.error ? reject(new Error(message.error.message)) : resolve(message.result);
  });
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const next = id++;
    pending.set(next, {resolve, reject});
    socket.send(JSON.stringify({id: next, method, params}));
  });
  const evaluate = async expression => (await send('Runtime.evaluate', {
    expression, returnByValue: true, awaitPromise: true,
  })).result.value;
  await send('Page.enable');
  await send('Runtime.enable');
  for (const width of [390, 1440]) {
    await send('Emulation.setDeviceMetricsOverride', {
      width, height: width === 390 ? 844 : 900,
      deviceScaleFactor: 1, mobile: width === 390,
    });
    await send('Page.navigate', {
      url: `http://127.0.0.1:8182/v/${'a'.repeat(48)}`,
    });
    await sleep(1400);
    const page = await evaluate(`({width:innerWidth,scrollWidth:document.documentElement.scrollWidth,
      source:document.querySelector('video')?.currentSrc,
      download:!!document.querySelector('#download-video'),
      playEnabled:!document.querySelector('#play-video')?.disabled,
      error:document.querySelector('#auth-error')?.textContent})`);
    const readyScreenshot = await send('Page.captureScreenshot', {format: 'png'});
    await writeFile(path.join(output, `shared_video_ready_${width}.png`),
      Buffer.from(readyScreenshot.data, 'base64'));
    await evaluate(`document.querySelector('#play-video').click()`);
    await sleep(1400);
    const media = await evaluate(`({time:document.querySelector('video').currentTime,
      duration:document.querySelector('video').duration,
      paused:document.querySelector('video').paused,
      replayHidden:document.querySelector('#replay-video').hidden,
      mediaError:document.querySelector('video').error?.message ?? null})`);
    console.log(`${width}px ${JSON.stringify({page, media})}`);
    if (page.scrollWidth > page.width || page.download || !page.playEnabled ||
        media.time <= 0 || media.paused || !media.replayHidden || media.mediaError)
      throw new Error('Playback check failed');
    const screenshot = await send('Page.captureScreenshot', {format: 'png'});
    await writeFile(path.join(output, `shared_video_local_${width}.png`),
      Buffer.from(screenshot.data, 'base64'));
  }
  socket.close();
} finally {
  browser.kill();
}
