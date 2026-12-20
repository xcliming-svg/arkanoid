// Browser acceptance for the actual exported Godot viewer.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { readFileSync, existsSync, mkdirSync, mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { join, resolve, extname, sep } from 'node:path';
import { tmpdir } from 'node:os';
import { setTimeout as sleep } from 'node:timers/promises';

const [rootArg, outArg, version, mode = 'live', stageArg = '1', diagnosticArg = ''] = process.argv.slice(2);
const diagnostic = diagnosticArg === '--diagnostic-600s';
if (diagnosticArg && !diagnostic) throw Error('Invalid diagnostic option');
const acceptanceTimeout = diagnostic ? 600000 : 120000;
const stage = Number(stageArg);
if(!Number.isInteger(stage)||stage<1||stage>16||!['normal','replay','live'].includes(mode)) throw Error('Invalid stage or mode');
if (!rootArg || !outArg || !version) throw Error('Usage: root output version');
const root = resolve(rootArg), out = resolve(outArg);
mkdirSync(out, {recursive:true});
const winPaths=[process.env.PROGRAMFILES,process.env['PROGRAMFILES(X86)'],process.env.LOCALAPPDATA].filter(Boolean);
const browser=[...winPaths.flatMap(p=>[join(p,'Microsoft','Edge','Application','msedge.exe'),join(p,'Google','Chrome','Application','chrome.exe')]),'/usr/bin/google-chrome','/usr/bin/google-chrome-stable','/usr/bin/chromium'].find(existsSync);
if (!browser || typeof WebSocket !== 'function') throw Error('Chrome and Node WebSocket required');
const mime = {'.html':'text/html; charset=utf-8','.js':'application/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png','.svg':'image/svg+xml','.json':'application/json'};
const profile = mkdtempSync(join(tmpdir(),'monster-guide-'));
const server = createServer((req,res)=>{
  try {
    const path = decodeURIComponent(new URL(req.url,'http://localhost').pathname);
    const file = resolve(root,'.'+(path==='/'?'/index.html':path));
    if (!file.startsWith(root+sep)) throw Error('invalid path');
    res.writeHead(200,{'Content-Type':mime[extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
    res.end(readFileSync(file));
  } catch { res.writeHead(404); res.end(); }
});
let child, socket;
const pending = new Map(), errors = [];
let seq = 0;
async function until(fn,timeout=90000) {
  const deadline=Date.now()+timeout;
  while(Date.now()<deadline){ const v=await fn(); if(v) return v; await sleep(100); }
  throw Error('Browser acceptance timeout');
}
function cdp(method,params={}){
  return new Promise((ok,bad)=>{
    const id=++seq;
    const timer=setTimeout(()=>{pending.delete(id);bad(Error('CDP timeout '+method));},15000);
    pending.set(id,{ok,bad,timer});socket.send(JSON.stringify({id,method,params}));
  });
}
async function evaluate(expression){
  const r=await cdp('Runtime.evaluate',{expression,returnByValue:true});
  if(r.exceptionDetails) throw Error(JSON.stringify(r.exceptionDetails));
  return r.result.value;
}
try {
  await new Promise(ok=>server.listen(0,'127.0.0.1',ok));
  child=spawn(browser,['--headless=new','--no-sandbox','--disable-dev-shm-usage','--no-first-run','--use-angle=swiftshader','--enable-unsafe-swiftshader','--remote-debugging-port=0','--user-data-dir='+profile,'--window-size=1024,576','about:blank'],{stdio:'ignore'});
  const port=await until(()=>{const p=join(profile,'DevToolsActivePort');return existsSync(p)&&Number(readFileSync(p,'utf8').split(/\r?\n/)[0]);},15000);
  const page=await until(async()=>{try{return (await(await fetch('http://127.0.0.1:'+port+'/json/list')).json()).find(x=>x.type==='page');}catch{return false;}},15000);
  socket=new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((ok,bad)=>{socket.addEventListener('open',ok,{once:true});socket.addEventListener('error',bad,{once:true});});
  socket.addEventListener('message',e=>{
    const m=JSON.parse(e.data);
    if(m.id&&pending.has(m.id)){const p=pending.get(m.id);pending.delete(m.id);clearTimeout(p.timer);m.error?p.bad(Error(JSON.stringify(m.error))):p.ok(m.result);}
    if(m.method==='Runtime.exceptionThrown')errors.push(JSON.stringify(m.params.exceptionDetails));
    if(m.method==='Runtime.consoleAPICalled'){
      const line=m.params.args.map(a=>a.value??a.description??'').join(' ');
      if(/SCRIPT ERROR:|^ERROR:/.test(line))errors.push(line);
    }
  });
  await cdp('Page.enable'); await cdp('Runtime.enable');
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await cdp('Page.addScriptToEvaluateOnNewDocument',{source:'window.monsterGuideStage='+stage+';'+(mode==='normal'?'window.monsterGuideObserve=true;':'window.monsterGuideQA=true;window.monsterGuideReplayQA='+String(mode==='replay')+';')});
  await cdp('Page.navigate',{url:'http://127.0.0.1:'+server.address().port+'/index.html'});
  let before=null, last=null;
  const started=Date.now();
  let report;
  try { report=await until(async()=>{
    if(errors.length)throw Error(errors.join('\n'));
    const raw=await evaluate('window.monsterGuideReport || ""');
    if(!raw)return false;
    const r=JSON.parse(raw);
    last=r;
    if(r.build!==version)throw Error('Wrong build '+r.build);
    if(r.stage!==stage)throw Error('Wrong recorded/rendered stage '+r.stage);
    if(process.env.ARKANOID_V3_EXPECTED_HASH && r.candidate_sha256!==process.env.ARKANOID_V3_EXPECTED_HASH)throw Error('Wrong candidate hash '+r.candidate_sha256);
    if(mode==='normal') {
      if(r.mode!=='replay' || r.speed!==1 || r.render_fps!==30 || r.shadows!==false)throw Error('Wrong default settings '+raw);
      return r.tick>=120 && r.active>0 && r.rendered.length===r.active ? r:false;
    }
    if(r.mode!==mode || r.speed!==32 || r.render_fps!==15 || r.shadows!==false)throw Error('Wrong performance settings '+raw);
    if(r.exits===0 && r.rendered.length) before=r;
    if(r.exits>0 && (r.still_rendered!==0 || !r.contact || (mode==='live' && r.exits!==r.departed) || r.hits!==r.exits))throw Error('Wall exit mismatch '+raw);
    return before&&r.exits>=1&&r.entered>=2&&r.active===r.rendered.length&&r.width===1024&&r.height===576&&before.rendered.some(id=>!r.rendered.includes(id))?r:false;
  },acceptanceTimeout); } catch (error) {
    writeFileSync(join(out,'timeout-or-error.json'),JSON.stringify({before,last,errors,diagnostic,elapsed_ms:Date.now()-started,error:String(error)},null,2));
    throw error;
  }
  await sleep(300);
  const shot=await cdp('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});
  writeFileSync(join(out,'after-exit.png'),Buffer.from(shot.data,'base64'));
  writeFileSync(join(out,'report.json'),JSON.stringify({before,after:report,errors},null,2));
  console.log(diagnostic ? 'ARKANOID_MONSTER_GUIDE_BROWSER_DIAGNOSTIC_MEASURED' : 'ARKANOID_MONSTER_GUIDE_BROWSER_OK',JSON.stringify({...report,elapsed_ms:Date.now()-started,acceptance_timeout_ms:acceptanceTimeout}));
} finally {
  socket?.close();
  if(child&&child.exitCode===null){
    const closed = new Promise(ok=>child.once('close',ok));
    child.kill();
    await Promise.race([closed,sleep(5000)]);
  }
  server.close();
  // The isolated profile may still be held by Chrome utility processes on Windows.
  rmSync(profile,{recursive:true,force:true,maxRetries:20,retryDelay:500});
}
