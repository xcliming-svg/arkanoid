// Chromium local integration QA. Requires installed Node with global WebSocket.
// No package install; only a fresh isolated browser profile and loopback HTTP.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const project = resolve(fileURLToPath(new URL('../..', import.meta.url)));
const [webArg, qaArg] = process.argv.slice(2);
if (!webArg || !qaArg) throw Error('Usage: node tools/ui/battlefield_web.mjs <isolated-export-directory> <evidence-directory>');
const web = resolve(webArg);
const qa = resolve(qaArg);
const sizes = [[1024,576],[1280,720],[1365,768],[1920,1080],[1280,800],[853,480]];
const seasons = ['spring','summer','autumn','winter'];
if (existsSync(qa)) throw Error('Existing evidence directory');
mkdirSync(qa,{recursive:true});
const profile=join(qa,'profile');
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
const browser = [process.env.BATTLEFIELD_BROWSER, ...candidates].filter(Boolean).find(existsSync);
let child, socket, checks = 0, failures = 0, sequence = 0;
const pending = new Map(), logs = [], errors = [], assertions = [], statesNotRun = [];
let captures = 0;
function check(value, name) {
  checks++;
  assertions.push({ name, passed: !!value });
  if (!value) failures++;
  console.log((value ? 'WEB_QA_PASS ' : 'WEB_QA_FAIL ') + name);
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
  await sleep(60);
  const result = await cdp('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  const bytes = Buffer.from(result.data, 'base64');
  writeFileSync(join(qa, name + '.png'), bytes);
  const metrics = await evaluate(`(() => { const c=document.getElementById('canvas'); if (!c) throw Error('canvas missing'); const r=c.getBoundingClientRect(); const gl=c.getContext('webgl2'); if(!gl)throw Error('WebGL2 context missing'); return {gl_subpixel_bits:gl.getParameter(gl.SUBPIXEL_BITS),canvas_backing:[c.width,c.height],canvas_css:[r.x,r.y,r.width,r.height],device_pixel_ratio:devicePixelRatio,inner:[innerWidth,innerHeight],outer:[outerWidth,outerHeight],screen:[screen.width,screen.height],visual_viewport:visualViewport ? [visualViewport.width,visualViewport.height,visualViewport.scale] : null}; })()`);
  return {metrics:{...metrics,capture:name,png:[bytes.readUInt32BE(16),bytes.readUInt32BE(20)]},bytes};
}
try {
  if (typeof WebSocket !== 'function') throw new Error('Installed Node does not provide global WebSocket');
  if (!browser) throw new Error('No installed Edge/Chrome in standard locations');
  console.log('WEB_QA_BROWSER ' + browser);
  await new Promise((ok,bad) => { server.once('error',bad); server.listen(0,'127.0.0.1',ok); });
  const origin = 'http://127.0.0.1:' + server.address().port;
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
  await until(()=>evaluate('window.bfReady===true'),45000);
  // Observe the DOM coordinates actually dispatched by Chromium. This listener
  // is read-only and neither stops nor synthesizes production input.
  await evaluate("window.addEventListener('mousedown',e=>{window.bfDomMouse=[e.clientX,e.clientY]},{capture:true});true");
  async function request(id, mode) {
    await evaluate('window.bfResult="";window.bfRequest('+JSON.stringify(id)+','+JSON.stringify(mode)+');true');
    const result = JSON.parse(await until(()=>evaluate('window.bfResult||null'),15000));
    if (!result.ok || result.id !== id) throw Error('Invalid battlefield fixture '+JSON.stringify(result));
    return result;
  }
  async function mapPoint(p) {
    const [left,top,cssW,cssH,w,h]=await evaluate("(()=>{const c=document.getElementById('canvas'),r=c.getBoundingClientRect();return [r.x,r.y,r.width,r.height,c.width,c.height]})()");
    // Independently fit the logical 1024x576 canvas into the integer backing
    // pixels. On 853x480 this gives 853x479, not a fractional 479.8125px.
    const dw=Math.min(w,Math.floor(h*1024/576)), dh=Math.min(h,Math.floor(w*576/1024));
    const ox=(w-dw)/2, oy=(h-dh)/2;
    const sx=dw/1024, sy=dh/576;
    const x=Math.round(left+(ox+p[0]*sx)*cssW/w), y=Math.round(top+(oy+p[1]*sy)*cssH/h);
    return {x,y,logicalFromDom:dom=>[( (dom[0]-left)*w/cssW-ox)/sx,((dom[1]-top)*h/cssH-oy)/sy],scale:[sx,sy],rect:[ox,oy,dw,dh]};
  }
  async function click(p) {
    const m=await mapPoint(p),{x,y}=m;
    await evaluate('window.bfDomMouse=null;true');
    await cdp('Input.dispatchMouseEvent',{type:'mouseMoved',x,y});
    await cdp('Input.dispatchMouseEvent',{type:'mousePressed',x,y,button:'left',buttons:1,clickCount:1});
    await sleep(60);
    await cdp('Input.dispatchMouseEvent',{type:'mouseReleased',x,y,button:'left',buttons:0,clickCount:1});
    await sleep(80);
    const dom=await evaluate('window.bfDomMouse');
    return {dom,logical:dom?m.logicalFromDom(dom):null,requested:[x,y],scale:m.scale,rect:m.rect};
  }
  async function key(key,code,vk) {
    const args={key,code,windowsVirtualKeyCode:vk,nativeVirtualKeyCode:vk};
    await cdp('Input.dispatchKeyEvent',{type:'rawKeyDown',...args});
    await sleep(70);
    await cdp('Input.dispatchKeyEvent',{type:'keyUp',...args});
    await sleep(120);
  }
  async function touch(p) {
    const {x,y}=await mapPoint(p);
    await cdp('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:1}]});
    await sleep(60);
    await cdp('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    await sleep(100);
  }
  async function hits(){return await evaluate('window.bfHits');}
  async function record(name,fixture,width,height) {
    const {metrics,bytes}=await capture(name);
    check(bytes.readUInt32BE(16)===width&&bytes.readUInt32BE(20)===height,'PNG size '+name);
    writeFileSync(join(qa,name+'.json'),JSON.stringify({...fixture,browser:metrics},null,2));
    captures++;
  }
  for (const [width,height] of sizes) {
    await cdp('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await sleep(250);
    for (const id of seasons) {
      const name=width+'x'+height+'_'+id;
      const geometry=await request(id,'geometry');
      await record(name+'_geometry',geometry,width,height);
      const hud=await request(id,'hud');
      const clickEvidence=await click(hud.target);
      check(await hits()===1,'world mouse once '+name);
      const p=JSON.parse(await evaluate('window.bfLast'));
      const expected=clickEvidence.logical?.map((v,i)=>(v-hud.display[i])/hud.zoom[i]);
      // The one physical pixel tolerance is unchanged. Compare against the
      // observed DOM input, and separately require it to reach the intended
      // target within that same physical pixel. No geometry error is forgiven.
      check(Array.isArray(clickEvidence.dom)&&clickEvidence.dom.every((v,i)=>v===clickEvidence.requested[i]),'DOM delivered integer pointer '+name);
      check(!!expected&&p.every((v,i)=>Math.abs(v-expected[i])*clickEvidence.scale[i]*hud.zoom[i]<=1),'actual mouse mapping '+name);
      check(p.every((v,i)=>Math.abs(v-hud.expected[i])*clickEvidence.scale[i]*hud.zoom[i]<=1),'intended target within one physical pixel '+name);
      await click(hud.blocked);
      await click([hud.hp[0]+hud.hp[2]/2,hud.hp[1]+hud.hp[3]/2]);
      await click(hud.buy);
      const afterBuy=await request(id,'inspect');
      check(await hits()===1&&afterBuy.state.bonus===hud.state.bonus+1&&afterBuy.state.coins===hud.state.coins-hud.state.price,'HUD isolation and exact purchase '+name);
      await key('1','Digit1',49);
      const afterKey=await request(id,'inspect');
      check(afterKey.state.coins===afterBuy.state.coins&&afterKey.state.bonus===afterBuy.state.bonus&&JSON.stringify(afterKey.state.cooldowns)===JSON.stringify(afterBuy.state.cooldowns),'numeric cast without adapter '+name);
      await key('Escape','Escape',27);
      const paused=await request(id,'inspect');
      check(paused.state.modal&&paused.state.focus==='modal'&&!paused.state.interactive&&!paused.state.can_process,'actual pause and modal focus '+name);
      await click([100,200]);
      check(await hits()===1,'paused world input rejected '+name);
      await key('Escape','Escape',27);
      const resumed=await request(id,'inspect');
      check(!resumed.state.modal&&resumed.state.focus==='battle'&&resumed.state.interactive&&resumed.state.can_process,'actual resume and restored focus '+name);
      await touch(hud.target);
      check(await hits()===2,'touch without duplicate '+name);
      if (id==='winter'||id==='autumn') {
        // Use an actual representable pixel inside even the <1px autumn
        // inset instead of rounding a fractional coordinate onto the field.
        await click([0,200]);
        check(await hits()===2,'internal inset rejected '+name);
      }
      if(width===1280&&height===800){
        await cdp('Input.dispatchMouseEvent',{type:'mousePressed',x:640,y:20,button:'left',buttons:1,clickCount:1});
        await cdp('Input.dispatchMouseEvent',{type:'mouseReleased',x:640,y:20,button:'left',buttons:0,clickCount:1});
        await sleep(80);
        check(await hits()===2,'external letterbox rejected '+name);
      }
      const hpStates=[];
      for (const ratio of [0,1,25,50,99,100]) {
        const hpResult=await request(id,'hp:'+ratio);
        check(hpResult.state.hp===ratio&&hpResult.state.max_hp===100,'HP '+ratio+'% '+name);
        hpStates.push({ratio,displayed:hpResult.state.hp,maximum:hpResult.state.max_hp});
        // Representative actual Web glyph and bar captures at empty, low and full.
        if ([0,25,100].includes(ratio)) {
          const cap=await capture(name+'_hp_'+ratio);
          check(cap.bytes.readUInt32BE(16)===width&&cap.bytes.readUInt32BE(20)===height,'HP PNG '+ratio+'% '+name);
          hpStates.at(-1).capture=cap.metrics.capture+'.png';
        }
      }
      const recovered=await request(id,'hp:recovery');
      check(recovered.state.hp===150&&recovered.state.max_hp===200,'HP max change and invalid preservation '+name);
      await record(name+'_hud',{...recovered,hits:await hits(),last:p,clickEvidence,expectedFromDom:expected,hpStates,afterBuy:afterBuy.state,paused:paused.state,resumed:resumed.state},width,height);
    }
  }
  check(captures===48,'complete 24 case x 2 capture matrix');
  check(errors.length===0,'browser errors absent');
} catch(e) {
  failures++;
  console.log('BATTLEFIELD_WEB_FAIL '+e.message);
  assertions.push({name:e.message,passed:false});
} finally {
  writeFileSync(join(qa,'console.json'),JSON.stringify({logs,errors,captures,checks,failures,assertions},null,2));
  for(const err of errors)console.log('BATTLEFIELD_WEB_CONSOLE_ERROR '+err);
  if(socket)socket.close();
  if(child)child.kill();
  server.close();
  if(!failures)console.log('ARKANOID_BATTLEFIELD_WEB_OK captures='+captures);
  process.exitCode=failures?1:0;
}
