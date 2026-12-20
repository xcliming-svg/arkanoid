// Chromium local integration QA. Requires installed Node with global WebSocket.
// No package install; only a fresh isolated browser profile and loopback HTTP.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const project = resolve(fileURLToPath(new URL('..', import.meta.url)));
// Explicit baseline and V5 local QA builds may override the usual export root.
const webTag = process.env.ARKANOID_UI_WEB_BUILD ?? 'web';
const dropProbe=process.env.ARKANOID_DROP_PROBE ?? '';
if(dropProbe&&!['deployed','restored'].includes(dropProbe))throw Error('Invalid drop probe mode');
const renderingTag = ['ui_rendering_quality/before/export','ui_rendering_quality/after/export','ui_rendering_quality/after_retry1/export'].includes(webTag);
const combatTag = /^combat_rework\/\d{8}_\d{6}_\d{3}\/web$/.test(webTag);
const campaignTag = /^combat_rework\/\d{8}_\d{6}_\d{3}\/campaign_web$/.test(webTag);
if (!renderingTag && !combatTag && !campaignTag && !['web','web_guiassets_before','web_guiassets_after','web_v5'].includes(webTag)) throw Error('Invalid Web QA build tag');
const web = join(project, 'build', webTag);
const dropQaDir = process.env.ARKANOID_DROP_QA_DIR;
const allowedDropDir = dropQaDir && /^\d{8}_\d{6}_\d{3}$/.test(resolve(dropQaDir).split(sep).pop()) && resolve(dropQaDir).startsWith(join(project,'build','combat_rework')+sep);
if (dropQaDir && !allowedDropDir) throw Error('Invalid drop QA output path');
const qaParent = allowedDropDir ? resolve(dropQaDir) : (renderingTag ? resolve(web, '..', 'web') : join(project, 'build'));
if (renderingTag || allowedDropDir) mkdirSync(qaParent, { recursive: true });
const qa = mkdtempSync(join(qaParent, 'web_qa_'));
const profile = join(qa, 'profile');
const geometryPath = process.env.ARKANOID_UI_GEOMETRY;
// Never silently reuse a measurement from an older product revision.
mkdirSync(profile);
console.log('WEB_QA_DIR ' + qa);
const mime = { '.html': 'text/html; charset=utf-8', '.js': 'application/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' };
const server = createServer((req, res) => {
  try {
    const route = decodeURIComponent(new URL(req.url, 'http://127.0.0.1').pathname);
    const file = resolve(web, '.' + (route === '/' ? '/index.html' : route));
    if (!file.startsWith(web + sep) || !statSync(file).isFile()) throw new Error('not found');
    res.writeHead(200, { 'Content-Type': mime[extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    res.end(readFileSync(file));
  } catch { res.writeHead(404); res.end(); }
});
const paths = [process.env.PROGRAMFILES, process.env['PROGRAMFILES(X86)'], process.env.LOCALAPPDATA].filter(Boolean);
const candidates = paths.flatMap(p => [join(p, 'Microsoft', 'Edge', 'Application', 'msedge.exe'), join(p, 'Google', 'Chrome', 'Application', 'chrome.exe')]);
const browser = candidates.find(existsSync);
let child, socket, checks = 0, failures = 0, sequence = 0;
const pending = new Map(), logs = [], errors = [], assertions = [];
// Persist progress at each assertion/capture, even when the host stops the runner.
function checkpoint(last, finished=false) {
  writeFileSync(join(qa,'qa_progress.json'),JSON.stringify({last,finished,checks,failures,assertions,errors},null,2));
}
function check(value, name) {
  checks++;
  assertions.push({ name, passed: !!value });
  if (!value) failures++;
  console.log((value ? 'WEB_QA_PASS ' : 'WEB_QA_FAIL ') + name);
  checkpoint(name);
}
async function until(fn, ms = 15000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try { const result = await fn(); if (result) return result; } catch {}
    await sleep(150);
  }
  throw new Error('Timed out waiting for condition');
}
function cdp(method, params = {}) {
  const id = ++sequence;
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => { pending.delete(id); reject(new Error('CDP timeout ' + method)); }, 10000);
    pending.set(id, { resolve, reject, timer });
    socket.send(JSON.stringify({ id, method, params }));
  });
}
async function evaluate(expression) {
  const result = await cdp('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
  if (result.exceptionDetails) throw new Error('evaluate exception: ' + JSON.stringify(result.exceptionDetails));
  return result.result.value;
}
async function capture(name) {
  await sleep(350);
  const result = await cdp('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  const bytes = Buffer.from(result.data, 'base64');
  writeFileSync(join(qa, name + '.png'), bytes);
  if (renderingTag) {
    const metrics = await evaluate(`(() => { const c=document.getElementById('canvas'); if (!c) throw Error('canvas missing'); const r=c.getBoundingClientRect(); return {canvas_backing:[c.width,c.height],canvas_css:[r.x,r.y,r.width,r.height],device_pixel_ratio:devicePixelRatio,inner:[innerWidth,innerHeight],outer:[outerWidth,outerHeight],screen:[screen.width,screen.height],visual_viewport:visualViewport ? [visualViewport.width,visualViewport.height,visualViewport.scale] : null}; })()`);
    writeFileSync(join(qa, name + '.metrics.json'), JSON.stringify({...metrics,capture:name,png:[bytes.readUInt32BE(16),bytes.readUInt32BE(20)],logical:[1024,576]},null,2));
  }
  console.log('WEB_QA_CAPTURE ' + name);
  checkpoint(name);
  return bytes;
}
async function key(key, code = key, vk = { Enter: 13, Escape: 27, Tab: 9, ArrowDown: 40, ArrowUp: 38 }[key]) {
  const args = { key, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk };
  await cdp('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...args });
  await sleep(70);
  await cdp('Input.dispatchKeyEvent', { type: 'keyUp', ...args });
  await sleep(300);
}
async function click(x, y) {
  await cdp('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
  await cdp('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', buttons: 1, clickCount: 1 });
  await sleep(70);
  await cdp('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', buttons: 0, clickCount: 1 });
  await sleep(350);
}
function loadGeometry() {
  if (!geometryPath) throw Error('Set ARKANOID_UI_GEOMETRY to the current passing native assertions.json');
  const report = JSON.parse(readFileSync(geometryPath, 'utf8'));
  const g = report.web_geometry;
  if (report.failed !== 0 || !g || JSON.stringify(g.viewport) !== '[1024,576]') throw Error('Run passing native product QA at 1024x576 first');
  for (const k of ['pause_settings','pause_exit','bgm_volume','sfx_mute','settings_apply','tree_attack','tree_coin','tree_slot0','tree_done','tree_unlock','tree_crit','tree_crit_unlock','tree_equip','battle_buy','battle_coin','tree_growth','tree_all','tree_refund','tree_rate_growth']) {
    const r = g[k];
    if (!Array.isArray(r) || r.length !== 4 || !r.every(Number.isFinite) || r[0] < 0 || r[1] < 0 || r[2] <= 0 || r[3] <= 0 || r[0] + r[2] > 1024 || r[1] + r[3] > 576) throw Error('Invalid native UI geometry: '+k);
  }
  if (JSON.stringify(g.small_viewport) !== '[853,480]') throw Error('Current native report lacks small viewport measurement');
  for (const k of ['small_battle_buy','small_battle_coin','small_battle_tree','small_tree_attack','small_tree_done','small_tree_detail']) {
    const r = g[k];
    if (!Array.isArray(r) || r.length !== 4 || !r.every(Number.isFinite) || r[0] < 0 || r[1] < 0 || r[2] <= 0 || r[3] <= 0 || r[0] + r[2] > 1024 || r[1] + r[3] > 576) throw Error('Invalid small native geometry: '+k);
  }
  console.log('WEB_QA_NATIVE_GEOMETRY ' + resolve(geometryPath) + ' passed=' + report.passed);
  logs.push('WEB_QA_NATIVE_GEOMETRY passed=' + report.passed);
  return g;
}
// The product retains the 1024x576 logical viewport and keep aspect policy.
async function canvasMapper() {
  const r = await evaluate("(()=>{const r=document.getElementById('canvas').getBoundingClientRect();return [r.x,r.y,r.width,r.height]})()");
  if (!r || r[2] <= 0 || r[3] <= 0) throw Error('Missing Web canvas bounds');
  const scale = Math.min(r[2]/1024,r[3]/576);
  const x = r[0]+(r[2]-1024*scale)/2, y = r[1]+(r[3]-576*scale)/2;
  return ([left,top,width,height]) => [x+left*scale,y+top*scale,width*scale,height*scale];
}
async function clickRect(r, rx=0.5, ry=0.5) { await click(Math.round(r[0]+r[2]*rx), Math.round(r[1]+r[3]*ry)); }
async function region(r) {
  await sleep(350);
  const x = Math.floor(r[0]), y = Math.floor(r[1]);
  const clip = {x,y,width:Math.ceil(r[0]+r[2])-x,height:Math.ceil(r[1]+r[3])-y,scale:1};
  return (await cdp('Page.captureScreenshot',{format:'png',clip})).data;
}
// Read digits from actual rendered HUD pixels using the current Native
// product font reference. Unknown or ambiguous shapes fail the test.
async function digitGlyphs(png, crop=null) {
  return evaluate(`(async () => {
    const img=new Image();
    img.src='data:image/png;base64,'+${JSON.stringify(png)};
    await img.decode();
    const r=${JSON.stringify(crop)} || [0,0,img.width,img.height];
    const c=document.createElement('canvas'); c.width=Math.ceil(r[2]); c.height=Math.ceil(r[3]);
    const ctx=c.getContext('2d',{willReadFrequently:true});
    ctx.drawImage(img,r[0],r[1],r[2],r[3],0,0,c.width,c.height);
    const w=c.width,h=c.height,d=ctx.getImageData(0,0,w,h).data;
    const mask=Array.from({length:h},(_,y)=>Array.from({length:w},(_,x)=>{
      const i=4*(y*w+x), R=d[i],G=d[i+1],B=d[i+2];
      return R>=140 && G>=100 && R>B+35 && G>B+20 ? 1 : 0;
    }));
    const occupied=x=>mask.some(row=>row[x]);
    const glyphs=[];
    for(let x=0;x<w;){
      if(!occupied(x)){x++;continue;}
      const left=x; while(x<w&&occupied(x))x++;
      const block=mask.map(row=>row.slice(left,x).join(''));
      while(block.length&&!block[0].includes('1'))block.shift();
      while(block.length&&!block.at(-1).includes('1'))block.pop();
      glyphs.push(block.join('/'));
    }
    return glyphs;
  })()`);
}
async function digitReference(name) {
  const glyphs=await digitGlyphs(readFileSync(join(dirname(geometryPath),name)).toString('base64'));
  if(glyphs.length!==10 || new Set(glyphs).size!==10) throw Error('Invalid Native HUD digit reference '+name+' '+JSON.stringify(glyphs));
  return glyphs;
}
async function coinValue(rect,reference,fullFrame=null) {
  const glyphs=await digitGlyphs(fullFrame ? fullFrame.toString('base64') : await region(rect),fullFrame ? rect : null);
  const digits=glyphs.map(g=>reference.indexOf(g));
  if(!digits.length||digits.some(n=>n<0)) throw Error('Unrecognized rendered coin digits '+JSON.stringify(glyphs));
  return Number(digits.join(''));
}
// Inspect only the isolated origin's persisted Godot save files.
async function stored(fileName) {
  return evaluate(`(async () => {
    const suffix = '/' + ${JSON.stringify(fileName)};
    for (const info of await indexedDB.databases()) {
      if (!info.name) continue;
      const db = await new Promise((ok, bad) => { const r = indexedDB.open(info.name); r.onsuccess = () => ok(r.result); r.onerror = () => bad(r.error); });
      try {
        for (const store of Array.from(db.objectStoreNames)) {
          const result = await new Promise((ok,bad) => {
            const r = db.transaction(store,'readonly').objectStore(store).openCursor();
            r.onerror = () => bad(r.error);
            r.onsuccess = () => {
              const c = r.result;
              if (!c) return ok(null);
              if (String(c.key).endsWith(suffix) && c.value?.contents) {
                try { return ok(JSON.parse(new TextDecoder().decode(c.value.contents))); } catch {}
              }
              c.continue();
            };
          });
          if (result) return result;
        }
      } finally { db.close(); }
    }
    return null;
  })()`);
}
// Explicit isolated compatibility fixture: restore a valid existing V1
// checkpoint with funds, rather than granting starting money in release code.
// The fresh zero-balance gameplay tests run before this fixture.
async function seedExistingCheckpoint(data) {
  return evaluate(`(async()=>{
    const value=${JSON.stringify(data)};
    for(const info of await indexedDB.databases()){
      if(!info.name)continue;
      const db=await new Promise((ok,bad)=>{const q=indexedDB.open(info.name);q.onsuccess=()=>ok(q.result);q.onerror=()=>bad(q.error);});
      try{
        for(const store of Array.from(db.objectStoreNames)){
          const found=await new Promise((ok,bad)=>{
            const tx=db.transaction(store,'readwrite');let updated=false;
            tx.oncomplete=()=>ok(updated);tx.onerror=()=>bad(tx.error);tx.onabort=()=>bad(tx.error);
            const q=tx.objectStore(store).openCursor();
            q.onsuccess=()=>{const c=q.result;if(!c)return;
              if(String(c.key).endsWith('/progress_v1.json')&&c.value?.contents){
                const entry={...c.value,contents:new TextEncoder().encode(JSON.stringify(value))};
                c.update(entry);updated=true;return;
              }
              c.continue();
            };
          });
          if(found)return true;
        }
      }finally{db.close();}
    }
    return false;
  })()`);
}
// Targeted release smoke: inspect falling sprites in actual browser pixels,
// not only the balance HUD. Use an isolated profile and normal gameplay.
async function visibleDrops(frame) {
  const references=Object.fromEntries(['coin','heart'].map(kind=>[kind,readFileSync(join(project,'local','drop_economy',kind+'.png')).toString('base64')]));
  return evaluate(`(async()=>{
    const refs=${JSON.stringify(references)};
    const decode=async base64=>{
      const img=new Image();img.src='data:image/png;base64,'+base64;await img.decode();
      const c=document.createElement('canvas');c.width=img.width;c.height=img.height;
      const ctx=c.getContext('2d',{willReadFrequently:true});ctx.drawImage(img,0,0);
      return {w:c.width,h:c.height,d:ctx.getImageData(0,0,c.width,c.height).data};
    };
    const f=await decode(${JSON.stringify(frame.toString('base64'))});
    if(f.w!==1024||f.h!==576)throw Error('Unexpected probe viewport');
    const results={coin:[],heart:[],fallback_coin:[],fallback_heart:[]};
    const near=(i,r,g,b)=>Math.abs(f.d[i]-r)<=8&&Math.abs(f.d[i+1]-g)<=8&&Math.abs(f.d[i+2]-b)<=8;
    for(const kind of ['coin','heart']){
      const t=await decode(refs[kind]);
      const opaque=[];
      for(let y=0;y<t.h;y++)for(let x=0;x<t.w;x++){
        const i=4*(y*t.w+x);
        if(t.d[i+3]>=250)opaque.push({x,y,r:t.d[i],g:t.d[i+1],b:t.d[i+2]});
      }
      const score=p=>Math.max(p.r,p.g,p.b)-Math.min(p.r,p.g,p.b)+Math.max(p.r,p.g,p.b)*0.25;
      const anchor=opaque.reduce((a,b)=>score(a)>score(b)?a:b);
      const expected=Math.ceil(opaque.length*0.9);
      const fallback=kind==='coin'?[250,210,70]:[220,60,70];
      for(let y=10;y<470-t.h;y++)for(let x=0;x<=f.w-t.w;x++){
        const i=4*((y+anchor.y)*f.w+x+anchor.x);
        if(near(i,anchor.r,anchor.g,anchor.b)){
          let matches=0;
          for(const p of opaque)if(near(4*((y+p.y)*f.w+x+p.x),p.r,p.g,p.b))matches++;
          if(matches>=expected&&results[kind].length<64)results[kind].push([x,y]);
        }
        // Old release used a flat rectangle when the private sprite was absent.
        const j=4*(y*f.w+x);
        if(results['fallback_'+kind].length<64&&near(j,...fallback)&&
           (x===0||!near(j-4,...fallback))&&!near(j-f.w*4,...fallback)){
          let n=0;for(let dy=0;dy<t.h;dy++)for(let dx=0;dx<t.w;dx++)if(near(4*((y+dy)*f.w+x+dx),...fallback))n++;
          if(n>=Math.ceil(t.w*t.h*0.8))results['fallback_'+kind].push([x,y]);
        }
      }
    }
    return results;
  })()`);
}
async function runDropProbe(firstFrame,balance) {
  const start=Date.now(), observed={coin:0,heart:0,fallback_coin:0,fallback_heart:0};
  let paid=await balance(firstFrame), samples=0;
  const duration=process.env.ARKANOID_DROP_PROBE_SESSION?75000:(dropProbe==='deployed'?90000:180000);
  const previous={};
  const evidence={};
  const motion={coin:false,heart:false,fallback_coin:false,fallback_heart:false};
  const writeReport=()=>writeFileSync(join(qa,'drop_probe.json'),JSON.stringify({mode:dropProbe,elapsed_ms:Date.now()-start,samples,observed,motion,evidence,paid,errors},null,2));
  while(Date.now()-start<duration){
    const shot=await cdp('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});
    const frame=Buffer.from(shot.data,'base64');
    const captured=Date.now();
    const detections=await visibleDrops(frame);
    for(const [kind,points] of Object.entries(detections)){
      if(points.length){
        if(!observed[kind])writeFileSync(join(qa,'actual_'+kind+'_first.png'),frame);
        observed[kind]+=points.length;
        // Compare consecutive screenshots within one token lifetime. The old
        // fixed 180px limit was smaller than a real half-second fall. Bound
        // vertical displacement by elapsed wall time and the 480px field.
        const prior=previous[kind];
        if(!motion[kind]&&prior&&prior.points.length===1&&points.length===1){
          const dt=captured-prior.captured;
          const a=prior.points[0], b=points[0];
          const dx=Math.abs(a[0]-b[0]),dy=b[1]-a[1];
          if(dt>0&&dt<=1250&&dx<=14&&dy>2&&dy<=Math.min(470,dt*2.2+8)){
            motion[kind]=true;
            evidence[kind]={dt_ms:dt,from:a,to:b};
            writeFileSync(join(qa,'actual_'+kind+'_falling_start.png'),prior.frame);
            writeFileSync(join(qa,'actual_'+kind+'_falling.png'),frame);
          }
        }
      }
      previous[kind]={points,captured,frame:points.length?frame:null};
    }
    if(samples++%5===0)paid=await balance(frame);
    writeReport();
    if(paid>0&&motion.coin&&motion.heart)break;
    if(dropProbe==='deployed'&&paid>0&&motion.fallback_coin&&motion.fallback_heart)break;
    if(errors.length)break;
    await sleep(80);
  }
  await capture('actual_drop_probe_end');
  writeReport();
  check(paid>0,'actual fresh Web combat collected coin');
  check(motion.coin,'approved coin sprite observed falling in release pixels');
  check(motion.heart,'approved heart sprite observed falling in release pixels');
  check(!observed.fallback_coin&&!observed.fallback_heart,'no flat fallback drop rectangles');
  check(!errors.length,'browser console and runtime errors absent');
  // No heart sighting is evidence of missing coverage, not proof of no spawn:
  // the ordinary-enemy heart probability is only 5%.
  console.log('DROP_PROBE_REPORT '+JSON.stringify({samples,observed,motion,evidence,paid}));
}

const progress = () => stored('progress_v1.json');
const settingsFile = () => stored('settings_v1.json');
const readyCount = () => logs.filter(line => line.includes('ARKANOID_SETUP_READY')).length;
try {
  if (typeof WebSocket !== 'function') throw new Error('Installed Node does not provide global WebSocket');
  if (!browser) throw new Error('No installed Edge/Chrome in standard locations');
  console.log('WEB_QA_BROWSER ' + browser);
  let origin;
  if(dropProbe==='deployed')origin='https://xcliming-svg.github.io/arkanoid';
  else {
    await new Promise((ok,bad) => { server.once('error',bad); server.listen(0,'127.0.0.1',ok); });
    origin = 'http://127.0.0.1:' + server.address().port;
  }
  child = spawn(browser, ['--headless=new','--no-first-run','--no-default-browser-check','--disable-background-networking','--use-angle=swiftshader','--enable-unsafe-swiftshader','--remote-debugging-port=0','--remote-debugging-address=127.0.0.1','--user-data-dir='+profile,'--window-size=1024,576','about:blank'], { stdio: 'ignore', windowsHide: true });
  child.on('error', e => errors.push(String(e)));
  const port = await until(() => { const path = join(profile,'DevToolsActivePort'); return existsSync(path) && Number(readFileSync(path,'utf8').split(/\r?\n/)[0]); });
  const target = await until(async () => (await (await fetch('http://127.0.0.1:'+port+'/json/list')).json()).find(x => x.type === 'page'));
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((ok,bad) => { socket.addEventListener('open',ok,{once:true}); socket.addEventListener('error',bad,{once:true}); });
  socket.addEventListener('message', e => {
    const m = JSON.parse(e.data);
    if (m.id) {
      const p = pending.get(m.id);
      if (p) { clearTimeout(p.timer); pending.delete(m.id); if (m.error) p.reject(new Error(JSON.stringify(m.error))); else p.resolve(m.result); }
    }
    if (m.method === 'Runtime.consoleAPICalled') {
      const line = m.params.args.map(a => a.value ?? a.description ?? '').join(' ');
      logs.push(line);
      if (m.params.type === 'error' || /SCRIPT ERROR:|^ERROR:|instances were leaked/i.test(line)) errors.push(line);
    }
    if (m.method === 'Runtime.exceptionThrown') errors.push(JSON.stringify(m.params.exceptionDetails));
    if (m.method === 'Log.entryAdded' && m.params.entry.level === 'error') errors.push(m.params.entry.text);
  });
  const browserVersion = await cdp('Browser.getVersion');
  console.log('WEB_QA_BROWSER_VERSION ' + browserVersion.product);
  logs.push('WEB_QA_BROWSER_VERSION ' + browserVersion.product);
  await cdp('Runtime.enable');
  await cdp('Page.enable');
  await cdp('Log.enable');
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await cdp('Page.navigate',{url:origin+'/'});
  await until(() => readyCount() >= 1, 30000);
  await until(() => evaluate("!document.getElementById('status')"));
  check(logs.some(line => line.includes('ARKANOID_UI_FONT_READY ko')), 'Bundled Korean Fusion Pixel font loaded');
  check(await evaluate("document.activeElement?.id === 'canvas'"), 'Canvas focused on startup');
  check(await evaluate("typeof GODOT_THREADS_ENABLED !== 'undefined' && GODOT_THREADS_ENABLED === false && !crossOriginIsolated"), 'single thread without isolation headers');
  if (process.env.ARKANOID_V3_PRODUCT_WEB==='1') {
    const hash=process.env.ARKANOID_V3_EXPECTED_HASH;
    check(/^[a-f0-9]{64}$/.test(hash)&&logs.some(line=>line.includes('ARKANOID_V3_CANDIDATE_READY '+hash)), 'explicit candidate hash loaded by exported normal main');
    const title=await capture('v3_web_title');
    await key('Enter');
    const menu=await capture('v3_web_menu');
    check(!title.equals(menu),'normal keyboard title to menu');
    await key('Enter');
    const battle=await capture('v3_web_battle');
    check(!menu.equals(battle),'normal keyboard new game to battle');
    const candidateFile='v3_candidate_'+hash+'_progress_v1.json';
    const saved=await until(async()=>{const x=await stored(candidateFile);return x?.session_id&&x?.resume_point_id==='battle'&&x;},30000);
    check(!!saved,'candidate-specific IndexedDB checkpoint');
    check(!(await stored('progress_v1.json')),'normal V2 progress not overwritten');
    await key('Escape');
    const paused=await capture('v3_web_pause');
    check(!battle.equals(paused),'normal keyboard pause');
    await key('Escape');
    await capture('v3_web_resumed');
    const oldReady=readyCount();
    await cdp('Page.reload',{ignoreCache:true});
    await until(()=>readyCount()>oldReady,30000);
    await until(()=>evaluate("!document.getElementById('status')"));
    await key('Enter');await key('Tab');await key('Enter');
    await capture('v3_web_continue');
    check((await stored(candidateFile))?.session_id===saved.session_id,'candidate checkpoint persists through browser reload');
    check(!errors.length,'normal V3 Web console clean');
  } else if (campaignTag) {
    let previous=null;
    async function campaignCapture(name) {
      await until(()=>logs.some(line=>line.includes('CAMPAIGN_WEB_CAPTURE '+name)),60000);
      await until(()=>evaluate("window.arkanoidQaState==="+JSON.stringify(name)),10000);
      const png=await capture(name);
      check(await evaluate("window.arkanoidQaState==="+JSON.stringify(name)), 'live scene held for '+name);
      check(png.readUInt32BE(16)===1024 && png.readUInt32BE(20)===576, 'actual campaign Web capture '+name);
      if(previous)check(!png.equals(previous),'distinct scene '+name);
      previous=png;
      await evaluate("window.arkanoidQaNext="+JSON.stringify(name));
      await until(()=>logs.some(line=>line.includes('CAMPAIGN_WEB_ACK '+name)),10000);
    }
    for (const stage of ['01','08','09','16']) {
      for (const state of ['normal','boss','warning','shot']) await campaignCapture(state+'_'+stage);
      const extras=stage==='01'?['clock_60min']:stage==='16'?['defeat_16','retry_16']:[];
      for(const name of extras) await campaignCapture(name);
    }
    await campaignCapture('final_result');
    await until(()=>logs.some(line=>line.includes('ARKANOID_CAMPAIGN_WEB_OK') || line.includes('CAMPAIGN_WEB_CHECKS')),60000);
    check(logs.some(line=>line.includes('ARKANOID_CAMPAIGN_WEB_OK')) && !logs.some(line=>line.includes('CAMPAIGN_WEB_FAIL')), 'production campaign lifecycle checks');
    check(!errors.length,'campaign Web console clean');
  } else {
  const title = await capture('web_title');
  await key('Enter');
  const menu = await capture('web_menu_empty');
  check(!title.equals(menu), 'keyboard start changes rendered screen');
  await key('Enter');
  const battle = await capture('web_battle');
  check(!menu.equals(battle), 'new game changes rendered screen');
  const geometry = loadGeometry();
  // Moving enemies, balls and the clock make whole-frame identity invalid.
  // Retain the exact static HUD comparison on independent controls.
  const digits=await digitReference('web_coin_digits.png');
  const smallDigits=await digitReference('web_coin_digits_small.png');
  const balance = (frame=null) => coinValue(geometry.battle_coin,digits,frame);
  const initialBattleCoin=await balance(battle);
  check(initialBattleCoin===0,'new Web campaign starts at zero coins');
  if(dropProbe){
    let probeFrame=battle;
    const probeSession=process.env.ARKANOID_DROP_PROBE_SESSION;
    if(probeSession){
      if(!/^drop_browser_fixture_[0-9]+$/.test(probeSession))throw Error('Invalid isolated drop probe session');
      const saved=await until(async()=>{const s=await progress();return s?.schema_version===1&&s?.resume_point_id==='battle'&&s;});
      await key('Escape');
      const checkpoint={...saved,session_id:probeSession,growth:{...saved.growth,campaign_version:1,campaign_stage:1,campaign_coins:0}};
      if(!await seedExistingCheckpoint(checkpoint))throw Error('Could not write isolated drop probe checkpoint');
      const priorReady=readyCount();
      await cdp('Page.reload',{ignoreCache:true});
      await until(()=>readyCount()>priorReady,30000);
      await until(()=>evaluate("!document.getElementById('status')"));
      await key('Enter');await key('Tab');await key('Enter');
      probeFrame=await capture('drop_probe_zero_checkpoint');
      check((await progress())?.session_id===probeSession&&await balance(probeFrame)===0,'isolated deterministic ST01 checkpoint restores zero coins');
    }
    await runDropProbe(probeFrame,balance);
  }else{
  const initialBuy=await region(geometry.battle_buy);
  const sameBuy=async()=>await region(geometry.battle_buy)===initialBuy;
  let before = await until(async () => { const data = await progress(); return data?.schema_version === 1 && data?.session_id && data?.resume_point_id === 'battle' && data; }, 15000);
  check(!!before, 'initial checkpoint persisted to IndexedDB');
  await key('Escape');
  const pause = await capture('web_pause');
  check(!battle.equals(pause), 'ESC changes rendered screen');
  await clickRect(geometry.pause_settings);
  const settings = await capture('web_settings');
  check(!pause.equals(settings), 'mouse settings changes rendered screen');
  // Use the current product's measured logical controls; browser behavior is verified independently.
  await clickRect(geometry.bgm_volume,0.25);
  await clickRect(geometry.sfx_mute);
  await capture('web_settings_changed');
  await clickRect(geometry.settings_apply);
  const savedSettings = await until(async () => { const value = await settingsFile(); return value?.buses?.BGM?.volume < 1 && value?.buses?.SFX?.muted === true && value; });
  check(!!savedSettings, 'Web volume and mute apply and persist');
  check((await progress())?.session_id === before.session_id, 'settings do not overwrite progress');
  await capture('web_pause_return');
  await key('Escape');
  await capture('web_resume');
  const oldReady = readyCount();
  await cdp('Page.reload',{ignoreCache:true});
  await until(() => readyCount() > oldReady,30000);
  await until(() => evaluate("!document.getElementById('status')"));
  check((await progress())?.session_id === before.session_id, 'same-origin reload preserves session ID');
  const restoredSettings = await settingsFile();
  check(restoredSettings?.buses?.BGM?.volume === savedSettings.buses.BGM.volume && restoredSettings?.buses?.SFX?.muted === true, 'same-origin reload preserves volume and mute');
  await key('Enter');
  await capture('web_menu_saved');
  await key('Tab');
  await key('Enter');
  const continued = await capture('web_continue');
  check(await balance(continued)===0 && await sameBuy(), 'Continue restores zero checkpoint and static purchase HUD');
  await key('Escape');
  await capture('web_exit_disabled_before');
  // Compare stable UI regions, excluding the previously focused Resume button.
  // Clicking disabled controls may release focus without executing their action.
  const [exitX,exitY,exitW,exitH] = geometry.pause_exit;
  const clip = { x: exitX, y: exitY, width: exitW, height: exitH, scale: 1 };
  const beforeExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  const pausedCoinBeforeExit=await region(geometry.battle_coin);
  await clickRect(geometry.pause_exit);
  await capture('web_exit_disabled_after');
  const afterExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  check(beforeExit === afterExit && await evaluate("!document.getElementById('status')"), 'Web Exit disabled and page remains open');
  check(await region(geometry.battle_coin)===pausedCoinBeforeExit,'disabled Exit preserves paused coin HUD');
  await key('Escape');
  const resumedAfterExit = await capture('web_resume_after_exit');
  const resumedCoins=await balance(resumedAfterExit);
  check(resumedCoins>=initialBattleCoin && await sameBuy() && !resumedAfterExit.equals(pause), 'ESC resumes battle with no purchase debit; legitimate income allowed');
  // Phase 6 product navigation: the focused battle action opens the tree;
  // the tree's default action returns to the same session without changing v1.
  await key('Enter');
  const tree = await capture('web_phase6_tree');
  check(!tree.equals(battle), 'Phase 6 Battle to Tree rendered transition');
  await key('Enter');
  const returned = await capture('web_phase6_return');
  const returnedCoins=await balance(returned);
  check(returnedCoins>=resumedCoins && await sameBuy() && !returned.equals(tree), 'Phase 6 Tree to Battle preserves balance except actual income and static purchase HUD');
  check(JSON.stringify(await progress()) === JSON.stringify(before), 'Phase 6 UI navigation preserves stored v1');
  for (const [width,height] of [[1280,720],[1920,1080],[2048,1152],[853,480],[1024,768]]) {
    await cdp('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    const label = width+'x'+height;
    const resizedBattle = await capture('web_phase6_battle_'+label);
    check(resizedBattle.readUInt32BE(16) === width && resizedBattle.readUInt32BE(20) === height, 'Battle PNG size '+label);
    await key('Enter');
    const resizedTree = await capture('web_phase6_tree_'+label);
    check(resizedTree.readUInt32BE(16) === width && resizedTree.readUInt32BE(20) === height, 'Tree PNG size '+label);
    check(!resizedTree.equals(resizedBattle), 'Battle to Tree changes rendered screen '+label);
    const map = await canvasMapper();
    await clickRect(map(geometry.tree_all));
    const allTree = await capture('web_phase6_all_'+label);
    check(!allTree.equals(resizedTree), 'All graph actually rendered '+label);
    await clickRect(map(geometry.tree_growth));
    const growthTree = await capture('web_phase6_growth_'+label);
    check(!growthTree.equals(allTree), 'Growth graph actually restored '+label);
    await clickRect(map(geometry.tree_done));
  }
  // Fresh zero-start run above is independent of the explicit funded V1
  // compatibility fixture below. Real production input performs all purchases.
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  const freshIncome=await balance();
  check(freshIncome>0,'fresh zero-coin campaign earned real combat income');
  await key('Escape');
  const checkpoint={...before,growth:{...before.growth,campaign_version:1,campaign_stage:1,campaign_coins:300}};
  check(await seedExistingCheckpoint(checkpoint),'isolated existing V1 funded checkpoint written');
  const fixtureReady=readyCount();
  await cdp('Page.reload',{ignoreCache:true});
  await until(()=>readyCount()>fixtureReady,30000);
  await until(()=>evaluate("!document.getElementById('status')"));
  await key('Enter');
  await key('Tab');
  await key('Enter');
  const funded=await capture('web_functional_battle_empty');
  check(await balance(funded)===300,'existing V1 balance restored without reset');
  before=await progress();
  check(before?.growth?.campaign_coins===300,'funded fixture is persisted V1 checkpoint');
  await key('Enter');
  const functionalTree = await capture('web_functional_tree_initial');
  check(!functionalTree.equals(battle), 'functional Tree visible at baseline size');
  await clickRect(geometry.tree_attack);
  const detail = await capture('web_functional_detail');
  check(!detail.equals(functionalTree), 'actual node click displays detail');
  const coinBeforeUnlock = await region(geometry.tree_coin);
  await clickRect(geometry.tree_unlock);
  await capture('web_functional_unlocked');
  check((await region(geometry.tree_coin)) !== coinBeforeUnlock, 'unlock changes rendered coin region');
  await key('Escape');
  const firstUnlock = await capture('web_functional_first_unlock');
  check(!firstUnlock.equals(functionalTree), 'first unlock renders new nodes without detail');
  const readyRate = await region(geometry.tree_rate_growth);
  await clickRect(geometry.tree_attack);
  await clickRect(geometry.tree_refund);
  await key('Escape');
  await capture('web_functional_refund_locked');
  check((await region(geometry.tree_coin)) === coinBeforeUnlock, 'refund restores initial rendered coin region');
  check((await region(geometry.tree_rate_growth)) !== readyRate, 'discovered rate remains and changes to locked appearance');
  await clickRect(geometry.tree_attack);
  await clickRect(geometry.tree_unlock);
  await capture('web_functional_repurchased');
  await key('Escape');
  await clickRect(geometry.tree_crit);
  const coinBeforeCrit = await region(geometry.tree_coin);
  await clickRect(geometry.tree_crit_unlock);
  check((await region(geometry.tree_coin)) !== coinBeforeCrit, 'active skill purchase changes coin region');
  const slotBefore = await region(geometry.tree_slot0);
  await clickRect(geometry.tree_equip);
  await capture('web_functional_equipped');
  check((await region(geometry.tree_slot0)) !== slotBefore, 'equip changes rendered slot region');
  await key('Escape');
  await clickRect(geometry.tree_done);
  const armedBattle = await capture('web_functional_battle_equipped');
  check(!armedBattle.equals(battle), 'equipped skill changes rendered Battle HUD');
  const coinBeforeCast = await balance();
  const buyBeforeCast = await region(geometry.battle_buy);
  await key('1','Digit1',49);
  const coinAfterCast=await balance();
  check(coinAfterCast>=coinBeforeCast && await region(geometry.battle_buy)===buyBeforeCast, 'numeric cast key does not debit coins or change upgrade price');
  const coinBeforePurchase=await balance();
  await clickRect(geometry.battle_buy);
  const purchased=await capture('web_functional_purchase');
  check(await balance(purchased)<coinBeforePurchase && await region(geometry.battle_buy)!==buyBeforeCast, 'purchase debits rendered balance and changes upgrade price');
  check(JSON.stringify(await progress()) === JSON.stringify(before), 'Web functional commands preserve v1 checkpoint');
  // Repeat actual product interaction under the responsive small-screen profile.
  await cdp('Emulation.setDeviceMetricsOverride',{width:853,height:480,deviceScaleFactor:1,mobile:false});
  const smallArmed = await capture('web_small_battle_equipped');
  const mapSmall = await canvasMapper();
  check(smallArmed.readUInt32BE(16) === 853 && smallArmed.readUInt32BE(20) === 480, 'small equipped Battle PNG size');
  const smallCoin = mapSmall(geometry.small_battle_coin);
  const smallBalance=()=>coinValue(smallCoin,smallDigits);
  const smallBuy=mapSmall(geometry.small_battle_buy);
  const beforeSmallPurchase=await smallBalance();
  const smallPriceBefore=await region(smallBuy);
  await clickRect(smallBuy);
  const smallPurchased = await capture('web_small_battle_purchase');
  const afterSmallPurchase=await smallBalance();
  const smallPriceAfter=await region(smallBuy);
  check(afterSmallPurchase<beforeSmallPurchase && smallPriceAfter!==smallPriceBefore, 'small viewport actual purchase debits coins and changes upgrade price');
  await clickRect(smallBuy);
  const afterSmallMax=await smallBalance();
  check(afterSmallMax>=afterSmallPurchase && await region(smallBuy)===smallPriceAfter, 'small viewport maximum purchase cannot debit coins');
  await clickRect(mapSmall(geometry.small_battle_tree));
  const smallTree = await capture('web_small_tree');
  check(!smallTree.equals(smallPurchased), 'small viewport actual Battle to Tree');
  const detailRegion = mapSmall(geometry.small_tree_detail);
  const beforeSmallDetail = await region(detailRegion);
  await clickRect(mapSmall(geometry.small_tree_attack));
  await capture('web_small_tree_detail');
  check((await region(detailRegion)) !== beforeSmallDetail, 'small viewport actual node opens detail');
  await key('Escape');
  await clickRect(mapSmall(geometry.small_tree_done));
  const smallReturned = await capture('web_small_return');
  check(await smallBalance()>=afterSmallMax && await region(smallBuy)===smallPriceAfter && !smallReturned.equals(smallTree), 'small viewport Tree to Battle preserves upgrades and cannot debit coins');
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await capture('web_standard_restored');
  check(JSON.stringify(await progress()) === JSON.stringify(before), 'small viewport interactions preserve v1 checkpoint');
  if (allowedDropDir) {
    // The release build is exercised through normal input only. Observe
    // income without purchases, and capture a continuous sample of real play.
    const dropStart = await balance();
    const stableBuy = await region(geometry.battle_buy);
    await capture('web_drop_income_before');
    let changed = false;
    const deadline = Date.now()+90000;
    let sample = 0;
    while (Date.now() < deadline && !changed) {
      const frame = await cdp('Page.captureScreenshot',{format:'png'});
      const bytes = Buffer.from(frame.data,'base64');
      writeFileSync(join(qa,'web_drop_frame_'+String(sample++).padStart(4,'0')+'.png'),bytes);
      changed = (await balance()) > dropStart;
      await sleep(100);
    }
    check(changed && (await region(geometry.battle_buy)) === stableBuy,'actual Web combat earns coin without purchases');
    await capture('web_drop_income_after');
    await key('Escape');
    const pausedBefore = await region(geometry.battle_coin);
    await sleep(1250);
    check((await region(geometry.battle_coin)) === pausedBefore,'pause freezes Web coin HUD');
    await capture('web_drop_paused');
    await key('Escape');
  }
  check(!errors.length, 'browser console and runtime errors absent');
  }
  }
} catch (e) {
  failures++;
  assertions.push({ name: 'runner exception: ' + e.message, passed: false });
  console.log('WEB_QA_FAIL ' + e.message);
  if (socket?.readyState === 1) { try { await capture('web_failure'); } catch {} }
} finally {
  writeFileSync(join(qa,'console.json'),JSON.stringify({logs,errors,checks,failures,assertions},null,2));
  checkpoint('finished',true);
  for (const error of errors) console.log('WEB_QA_CONSOLE_ERROR ' + error);
  if (socket) socket.close();
  if (child) child.kill();
  if(server.listening)server.close();
  console.log('ARKANOID_WEB_QA_CHECKS '+checks+' failed='+failures);
  if (!failures) console.log('ARKANOID_WEB_QA_OK');
  process.exitCode = failures ? 1 : 0;
}
