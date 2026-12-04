import {spawn} from 'node:child_process';
import {mkdir, writeFile} from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';

const browserPath = process.argv[2];
if (!browserPath) throw new Error('Chemin du navigateur requis');
const admin=process.argv[3]==='admin';
const port = 9360 + Math.floor(Math.random() * 100);
const profile = path.join(os.tmpdir(), `smartdtm-download-preview-${port}`);
const browser = spawn(browserPath, ['--headless=new','--disable-gpu','--no-first-run',`--remote-debugging-port=${port}`,`--user-data-dir=${profile}`,'about:blank'], {windowsHide:true,stdio:'ignore'});
const sleep = ms => new Promise(resolve => setTimeout(resolve,ms));
const output = path.resolve('backend/tests/artifacts');
await mkdir(output,{recursive:true});
try {
  let target;
  for(let i=0;i<50;i++){
    try {const tabs=await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();target=tabs.find(tab=>tab.type==='page');if(target)break;}catch{}
    await sleep(200);
  }
  if(!target)throw new Error('Navigateur de test indisponible');
  const socket=new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve,reject)=>{socket.addEventListener('open',resolve,{once:true});socket.addEventListener('error',reject,{once:true});});
  let id=0;const pending=new Map();
  socket.addEventListener('message',event=>{const msg=JSON.parse(event.data);if(!msg.id||!pending.has(msg.id))return;const {resolve,reject}=pending.get(msg.id);pending.delete(msg.id);msg.error?reject(new Error(msg.error.message)):resolve(msg.result);});
  const send=(method,params={})=>new Promise((resolve,reject)=>{const key=++id;pending.set(key,{resolve,reject});socket.send(JSON.stringify({id:key,method,params}));});
  await send('Page.enable');await send('Runtime.enable');
  for(const width of [320,360,390,768,1024,1440]){
    await send('Emulation.setDeviceMetricsOverride',{width,height:900,deviceScaleFactor:1,mobile:width<700});
    await send('Page.navigate',{url:admin?'http://127.0.0.1:8190/admin/app-releases':'http://127.0.0.1:8189/telecharger'});
    await sleep(550);
    const response=await send('Runtime.evaluate',{expression:`({viewport:innerWidth,scroll:document.documentElement.scrollWidth,cards:document.querySelectorAll("${admin?'.release-dashboard article':'.downloads-card'}").length,deadLinks:document.querySelectorAll("a[download]").length})`,returnByValue:true});
    if(!response.result||!('value' in response.result))throw new Error('Lecture DOM impossible: '+JSON.stringify(response));
    const metrics=response.result.value;
    console.log(`${width} ${JSON.stringify(metrics)}`);
    if(metrics.scroll>metrics.viewport||metrics.cards!==(admin?4:2)||(!admin&&metrics.deadLinks!==0))throw new Error(`Mise en page ou état vide incorrect à ${width}px`);
    if(width===390||width===1440){const shot=await send('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});await writeFile(path.join(output,`app_${admin?'admin':'downloads'}_${width}.png`),Buffer.from(shot.data,'base64'));}
  }
  socket.close();
}finally{browser.kill();}
