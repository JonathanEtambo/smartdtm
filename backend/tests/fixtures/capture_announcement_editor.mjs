import {spawn} from 'node:child_process';
import {readFile, writeFile} from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';

const browserPath = process.argv[2];
if (!browserPath) throw new Error('Browser executable required');
const fixture = path.resolve('backend/tests/artifacts/announcement_editor_fixture.html');
await readFile(fixture);
const port = 9400 + Math.floor(Math.random() * 200);
const browser = spawn(browserPath, [
  '--headless=new', '--disable-gpu', '--no-first-run', '--allow-file-access-from-files',
  `--remote-debugging-port=${port}`,
  `--user-data-dir=${path.join(os.tmpdir(), `smartdtm-announcement-${port}`)}`,
  'about:blank',
], {windowsHide: true, stdio: 'ignore'});
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
try {
  let target;
  for (let attempt = 0; attempt < 50; attempt++) {
    try {
      const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
      target = tabs.find(tab => tab.type === 'page');
      if (target) break;
    } catch { /* Browser starting. */ }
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
    if (!pending.has(message.id)) return;
    const {resolve, reject} = pending.get(message.id);
    pending.delete(message.id);
    message.error ? reject(new Error(message.error.message)) : resolve(message.result);
  });
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    const id = nextId++;
    pending.set(id, {resolve, reject});
    socket.send(JSON.stringify({id, method, params}));
  });
  const evaluate = async expression => (await send('Runtime.evaluate', {
    expression, returnByValue: true,
  })).result.value;
  await send('Page.enable');
  await send('Runtime.enable');
  for (const width of [390, 1440]) {
    await send('Emulation.setDeviceMetricsOverride', {
      width, height: 900, deviceScaleFactor: 1, mobile: width === 390,
    });
    await send('Page.navigate', {url: `file:///${fixture.replaceAll('\\', '/')}`});
    await sleep(1200);
    const metrics = await evaluate(`({width:innerWidth,scrollWidth:document.documentElement.scrollWidth,
      groups:document.querySelectorAll('.announcement-group').length,
      form:!!document.querySelector('form[action^="/admin/client/announcements"]')})`);
    console.log(`${width}px ${JSON.stringify(metrics)}`);
    if (metrics.scrollWidth > metrics.width || metrics.groups !== 3 || !metrics.form)
      throw new Error('Announcement layout check failed');
    const shot = await send('Page.captureScreenshot', {format: 'png'});
    await writeFile(path.resolve(`backend/tests/artifacts/announcement_editor_${width}.png`),
      Buffer.from(shot.data, 'base64'));
  }
  socket.close();
} finally {
  browser.kill();
}
