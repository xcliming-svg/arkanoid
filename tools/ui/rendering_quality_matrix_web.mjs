// Chromium local integration QA. Requires installed Node with global WebSocket.
// No package install; only a fresh isolated browser profile and loopback HTTP.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const project = resolve(fileURLToPath(new URL('../..', import.meta.url)));
const [stage,group,resolution] = process.argv.slice(2);
const groups = ['lab','assets','product','tree_input','roles','candidate','applied'];
const sizes = [[853,480],[1024,576],[1280,720],[1920,1080],[2048,1152],[1024,768]];
if (!['before','after','after_retry1'].includes(stage) || !groups.includes(group) || (resolution && !sizes.some(r=>r.join('x')===resolution))) throw Error('Usage: node tools/ui/rendering_quality_matrix_web.mjs before|after lab|assets|product|tree_input|roles [WIDTHxHEIGHT]');
const fixtureTag = process.env.ARKANOID_RQ_FIXTURE_EXPORT ?? 'web_fixture_export';
if (!/^web_fixture_export(?:_retry[1-9][0-9]*)?$/.test(fixtureTag)) throw Error('Invalid QA fixture export tag');
const web = join(project,'build','ui_rendering_quality',stage,'matrix',fixtureTag);
const runTag = process.env.ARKANOID_RQ_RUN_TAG ?? '';
if (runTag && !/^retry[1-9][0-9]*$/.test(runTag)) throw Error('Invalid QA evidence tag');
const qa = join(project,'build','ui_rendering_quality',stage,'matrix','web',group+(resolution?'_'+resolution:'')+(runTag?'_'+runTag:''));
if (existsSync(qa)) throw Error('Existing fixture evidence directory');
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
const browser = candidates.find(existsSync);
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
  await until(()=>evaluate('window.rqReady===true'),45000);
  const cases = [];
  if(group==='applied'){cases.push('lab:applied');for(const bg of ['dark','light'])cases.push('assets:'+bg+':applied');}
  if(group==='candidate'){cases.push('lab:split_candidate');for(const bg of ['dark','light'])cases.push('assets:'+bg+':split_candidate');}
  if(group==='lab')for(const variant of ['baseline','filter_nearest','filter_linear','margin_5','expanded_center','separate_center','align_physical'])cases.push('lab:'+variant);
  if(group==='assets')for(const bg of ['dark','light'])for(const variant of ['baseline','nearest'])cases.push('assets:'+bg+':'+variant);
  if(group==='product'){
    for(let i=0;i<4;i++)cases.push('tree:'+i);
    for(let i=0;i<3;i++)cases.push('battle:'+i);
    for(const mode of ['pause','settings','confirm_menu'])cases.push('overlay:'+mode);
  }
  if(group==='tree_input')for(let i=0;i<4;i++)for(const state of ['hover','pressed','selected','drag'])cases.push('tree_input:'+i+':'+state);
  if(group==='roles'){
    cases.push('roles:all:normal');
    for(const role of ['Phase6Button','Phase6Command','Phase6MenuButton','Phase6Compact','Phase6IconButton','Phase6Buy','Phase6Slot','HSlider','VScrollBar','CheckButton'])for(const state of ['hover','pressed','focus'])cases.push('roles:'+role+':'+state);
    for(const role of ['Phase6Compact','Phase6Slot','CheckButton'])cases.push('roles:'+role+':selected');
  }
  const selectedSizes=resolution?sizes.filter(r=>r.join('x')===resolution):sizes;
  for(const [width,height] of selectedSizes){
    await cdp('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await sleep(250);
    for(const id of cases){
      await evaluate('window.rqResult="";window.rqPrepare('+JSON.stringify(id)+');true');
      const raw=await until(()=>evaluate('window.rqResult||null'),15000);
      const fixture=JSON.parse(raw);
      if(fixture.error||fixture.extra?.error||fixture.case!==id)throw Error('Fixture '+id+' '+raw.slice(0,200));
      const name=width+'x'+height+'_'+id.replaceAll(':','_');
      const {metrics:browserMetrics,bytes}=await capture(name);
      const good=bytes.readUInt32BE(16)===width&&bytes.readUInt32BE(20)===height;
      check(good,'PNG size '+name);
      writeFileSync(join(qa,name+'.metrics.json'),JSON.stringify({...fixture,browser:browserMetrics,capture:name,requested:[width,height],image:[bytes.readUInt32BE(16),bytes.readUInt32BE(20)]},null,2));
      captures++;
      console.log('RQ_WEB_MATRIX_CAPTURE '+name);
      const stateResult = fixture.extra?.state_result;
      if (stateResult === 'PASS' || stateResult === 'FAIL') {
        check(stateResult === 'PASS', 'observed state '+name);
      } else if (stateResult === 'NOT_RUN') {
        statesNotRun.push({capture:name, reason:fixture.extra.state_reason});
        console.log('RQ_WEB_MATRIX_STATE_NOT_RUN '+name+' '+fixture.extra.state_reason);
      }
    }
  }
  check(errors.length===0,'browser errors absent');
} catch(e) {
  failures++;
  console.log('WEB_QA_FAIL '+e.message);
  assertions.push({name:e.message,passed:false});
} finally {
  writeFileSync(join(qa,'console.json'),JSON.stringify({logs,errors,captures,checks,failures,assertions,statesNotRun},null,2));
  for(const err of errors)console.log('WEB_QA_CONSOLE_ERROR '+err);
  if(socket)socket.close();
  if(child)child.kill();
  server.close();
  if(!failures)console.log('RQ_WEB_MATRIX_OK '+group+' captures='+captures+' states_not_run='+statesNotRun.length);
  process.exitCode=failures?1:0;
}
