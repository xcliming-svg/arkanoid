// Standalone local rendered-load driver. No QA clicks, no software-GPU
// forcing, no production export changes. Each case has a fresh browser page.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';

const web=resolve(process.argv[2] ?? 'build/legion/web-load-export');
const out=resolve(process.argv[3] ?? 'build/legion/web-load-results');
const counts=process.argv[4] && process.argv[4]!=='all' ? [Number(process.argv[4])] : [500,750,1000,1500];
const frames=Number(process.argv[5] ?? '120');
if (!existsSync(join(web,'index.html')) || !counts.every(n=>[500,750,1000,1500].includes(n)) || !Number.isInteger(frames) || frames<60 || frames>3600) throw Error('Invalid isolated Web build or load arguments');
if (typeof WebSocket!=='function') throw Error('Node global WebSocket required');
mkdirSync(out,{recursive:true});
const profile=mkdtempSync(join(out,'browser-profile-'));
const browser=process.env.ARKANOID_BROWSER || [process.env.PROGRAMFILES,process.env['PROGRAMFILES(X86)'],process.env.LOCALAPPDATA].filter(Boolean).flatMap(p=>[join(p,'Google','Chrome','Application','chrome.exe'),join(p,'Microsoft','Edge','Application','msedge.exe')]).find(existsSync);
if (!browser || !existsSync(browser)) throw Error('Installed Chromium browser required');
const mime={'.html':'text/html; charset=utf-8','.js':'application/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png'};
const server=createServer((req,res)=>{
  try {
    const route=decodeURIComponent(new URL(req.url,'http://127.0.0.1').pathname);
    const file=resolve(web,'.'+(route==='/'?'/index.html':route));
    if(!file.startsWith(web+sep)||!statSync(file).isFile()) throw Error('not found');
    res.writeHead(200,{'Content-Type':mime[extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
    res.end(readFileSync(file));
  }catch{res.writeHead(404);res.end();}
});
let child,socket,sequence=0;
const waiting=new Map();
let logs=[],errors=[];
function cdp(method,params={}){
  const id=++sequence;
  return new Promise((resolve,reject)=>{
    const timer=setTimeout(()=>{waiting.delete(id);reject(Error('CDP timeout '+method));},15000);
    waiting.set(id,{resolve,reject,timer});
    socket.send(JSON.stringify({id,method,params}));
  });
}
async function evaluate(expression){
  const r=await cdp('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});
  if(r.exceptionDetails) throw Error(JSON.stringify(r.exceptionDetails));
  return r.result.value;
}
async function until(fn,ms){
  const deadline=Date.now()+ms;
  while(Date.now()<deadline){
    const value=await fn();
    if(value)return value;
    await sleep(200);
  }
  throw Error('Timed out');
}
function distribution(samples){
  if(!samples.length)return null;
  const v=[...samples].sort((a,b)=>a-b);
  const mean=v.reduce((a,b)=>a+b,0)/v.length;
  return {samples:v.length,mean,p50:v[Math.ceil(v.length*.5)-1],p95:v[Math.ceil(v.length*.95)-1],p99:v[Math.ceil(v.length*.99)-1],max:v.at(-1),fps:1000/mean};
}
const rafScript=`(()=>{window.__legionLoadSampling=false;window.__legionLoadResult=null;window.__legionRaf=[];window.__legionHeap=[];let last=null;function frame(t){if(window.__legionLoadSampling){if(last!==null)window.__legionRaf.push(t-last);last=t;if(performance.memory)window.__legionHeap.push(performance.memory.usedJSHeapSize);}else{last=null;}requestAnimationFrame(frame);}requestAnimationFrame(frame);})();`;
const results=[];
try{
  await new Promise((ok,bad)=>{server.once('error',bad);server.listen(0,'127.0.0.1',ok);});
  const origin='http://127.0.0.1:'+server.address().port;
  // Visible browser window: do not silently measure headless/SwiftShader.
  child=spawn(browser,['--no-first-run','--no-default-browser-check','--disable-background-networking','--remote-debugging-port=0','--remote-debugging-address=127.0.0.1','--user-data-dir='+profile,'--window-size=1100,700','about:blank'],{stdio:'ignore',windowsHide:false});
  child.on('error',e=>errors.push(String(e)));
  const port=await until(()=>{const f=join(profile,'DevToolsActivePort');return existsSync(f)&&Number(readFileSync(f,'utf8').split(/\r?\n/)[0]);},30000);
  const target=await until(async()=>{try{return(await(await fetch('http://127.0.0.1:'+port+'/json/list')).json()).find(x=>x.type==='page');}catch{return null;}},30000);
  socket=new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((ok,bad)=>{socket.addEventListener('open',ok,{once:true});socket.addEventListener('error',bad,{once:true});});
  socket.addEventListener('message',e=>{
    const m=JSON.parse(e.data);
    if(m.id){const p=waiting.get(m.id);if(p){clearTimeout(p.timer);waiting.delete(m.id);if(m.error)p.reject(Error(JSON.stringify(m.error)));else p.resolve(m.result);}}
    if(m.method==='Runtime.consoleAPICalled'){
      const line=m.params.args.map(a=>a.value??a.description??'').join(' ');
      logs.push(line);
      if(m.params.type==='error'||/SCRIPT ERROR:|^ERROR:|LEGION_WEB_LOAD_FAIL/.test(line))errors.push(line);
    }
    if(m.method==='Runtime.exceptionThrown')errors.push(JSON.stringify(m.params.exceptionDetails));
    if(m.method==='Log.entryAdded'&&m.params.entry.level==='error')errors.push(m.params.entry.text);
  });
  await cdp('Runtime.enable');await cdp('Page.enable');await cdp('Log.enable');await cdp('Performance.enable');
  const version=await cdp('Browser.getVersion');
  await cdp('Page.addScriptToEvaluateOnNewDocument',{source:rafScript});
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  for(const count of counts){
    logs=[];errors=[];
    try{
      await cdp('Page.navigate',{url:origin+'/?count='+count+'&frames='+frames});
      await cdp('Page.bringToFront');
      const result=await until(async()=>{
        if(errors.length)throw Error(errors[0]);
        try{const r=await evaluate('window.__legionLoadResult || null');return r?.requested_active===count?r:null;}catch{return null;}
      },Math.max(180000,frames*1500));
      const browserData=await evaluate(`({raf:window.__legionRaf,heap:window.__legionHeap,visibility:document.visibilityState,canvas:[document.querySelector('canvas')?.width,document.querySelector('canvas')?.height],devicePixelRatio,hardwareConcurrency:navigator.hardwareConcurrency,userAgent:navigator.userAgent})`);
      const cdpMetrics=await cdp('Performance.getMetrics');
      const raf=distribution(browserData.raf);
      const presented=browserData.visibility==='visible'&&!!raf&&raf.samples>=frames-2;
      const row={...result,browser:version.product,browser_metadata:{...browserData,raf:undefined,heap:undefined},browser_raf_ms:raf,browser_raf_raw_ms:browserData.raf,browser_js_heap_peak_bytes:browserData.heap.length?browserData.heap.reduce((a,b)=>Math.max(a,b),0):null,cdp_metrics:cdpMetrics.metrics,browser_presented:presented,measurement_valid:result.fixture_valid&&presented&&!errors.length,web_60fps_met:result.target_60fps_met&&presented&&raf.p95<=16.67&&raf.p99<=16.67,console_errors:errors};
      results.push(row);
      writeFileSync(join(out,'load-web-'+count+'.json'),JSON.stringify(row,null,2));
      const {raw_frames,browser_raf_raw_ms,cdp_metrics,...compact}=row;
      console.log('LEGION_WEB_LOAD '+JSON.stringify(compact));
    }catch(e){
      results.push({requested_active:count,measurement_valid:false,error:String(e),console_errors:[...errors]});
      console.error('LEGION_WEB_LOAD_CASE_FAIL '+count+' '+String(e));
    }finally{writeFileSync(join(out,'load-web-'+count+'.console.json'),JSON.stringify({logs,errors},null,2));}
  }
}catch(e){console.error('LEGION_WEB_LOAD_FAIL '+String(e));}
finally{
  writeFileSync(join(out,'summary.json'),JSON.stringify({cases:results,requested:counts,frames},null,2));
  if(socket)socket.close();
  if(child)child.kill();
  server.close();
  const ok=results.length===counts.length&&results.every(r=>r.measurement_valid);
  if(ok)console.log('ARKANOID_LEGION_WEB_LOAD_OK');
  process.exitCode=ok?0:1;
}
