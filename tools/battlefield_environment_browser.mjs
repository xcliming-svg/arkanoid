// Read-only HTML reference and isolated WebGL QA. No external server or package install.
import { createServer } from 'node:http';
import { spawn, spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, appendFileSync, mkdirSync, statSync, mkdtempSync } from 'node:fs';
import { resolve, join, sep, extname } from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';

const [mode, rootArg, outputArg, controlAction = ''] = process.argv.slice(2);
if (!['html','web','exit-control','probe-only','product-only'].includes(mode) || !rootArg || !outputArg) throw Error('usage: mode root output');
if (typeof WebSocket !== 'function') throw Error('Node with global WebSocket required');
const root = resolve(rootArg), out = resolve(outputArg);
if (out.startsWith(root+sep) || existsSync(out)) throw Error('Output must be a fresh directory outside source');
mkdirSync(out, {recursive:true});
const profile = mkdtempSync(join(out,'profile-'));
const tracePath=join(out,'exit_trace.jsonl');
let traceSequence=0, lastPhase=null;
function trace(event,detail={}){
  appendFileSync(tracePath,JSON.stringify({seq:++traceSequence,utc:new Date().toISOString(),mode,event,...detail})+'\n','utf8');
}
if(controlAction && !((mode==='exit-control'&&controlAction==='pointer')||(mode==='product-only'&&controlAction==='disable-picking')))throw Error('Unknown exit diagnostic action');
trace('browser.start',{root,profile,controlAction});
const browser = [process.env.PROGRAMFILES,process.env['PROGRAMFILES(X86)'],process.env.LOCALAPPDATA]
  .filter(Boolean).flatMap(p=>[join(p,'Microsoft','Edge','Application','msedge.exe'),join(p,'Google','Chrome','Application','chrome.exe')]).find(existsSync);
if (!browser) throw Error('Installed Chrome or Edge not found');
const mime = {'.html':'text/html; charset=utf-8','.js':'application/javascript','.wasm':'application/wasm','.pck':'application/octet-stream','.png':'image/png','.svg':'image/svg+xml','.css':'text/css','.json':'application/json','.woff2':'font/woff2','.ogg':'audio/ogg','.wav':'audio/wav'};
const server = createServer((req,res)=>{
  try {
    const route = decodeURIComponent(new URL(req.url,'http://127.0.0.1').pathname);
    if (route === '/favicon.ico' && !existsSync(join(root,'favicon.ico'))) { res.writeHead(204);res.end();return; }
    const file=resolve(root,'.'+(route==='/'?'/index.html':route));
    if (!file.startsWith(root+sep) || !statSync(file).isFile()) throw Error('not found');
    res.writeHead(200,{'Content-Type':mime[extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
    if(mode!=='html'&&route==='/index.html'){
      // Observe real Godot exit, not just the QA result published before quit.
      // Only the isolated QA HTTP response is instrumented; never edit exports.
      const html=readFileSync(file,'utf8');
      const anchor='const engine = new Engine(GODOT_CONFIG);';
      if(!html.includes(anchor))throw Error('Godot exit callback hook missing');
      res.end(html.replace(anchor,'window.__arkanoidExitTraceMode='+JSON.stringify(mode)+';window.__arkanoidExitTraceDisablePicking='+JSON.stringify(controlAction==='disable-picking')+';\nGODOT_CONFIG.onExit = code => { window.__arkanoidEngineExit = code; console.log("ENV_EXIT_BROWSER_CALLBACK "+code); };\n'+anchor));
    }else res.end(readFileSync(file));
  } catch {res.writeHead(404);res.end();}
});
const layers=['final','ground','ground_stones','cast','contact','castle','band'];
const seasons=['spring','summer','autumn','winter'], pillars=[5,2,8,3,6];
const dimensions={spring:[1024,576,480,569],summer:[1280,720,608,711],autumn:[1536,866,736,855],winter:[2048,1158,992,1144]};
const expected=new Set(seasons.flatMap(s=>pillars.flatMap(p=>['on','off'].flatMap(st=>layers.map(l=>s+'-'+p+'-'+st+'-view-'+l)))));
let socket, child, sequence=0;
const pending=new Map(), captures=new Set(), logs=[], errors=[];
const productCaptures=new Set(), productActions=[];
let productResult=null, engineExit=null;
async function until(fn,ms=30000) {
  const end=Date.now()+ms;
  while(Date.now()<end){const v=await fn();if(v)return v;await sleep(50);}
  throw Error('condition timeout');
}
function cdp(method,params={}) {
  return new Promise((ok,bad)=>{
    const id=++sequence;
    const timer=setTimeout(()=>{pending.delete(id);bad(Error('CDP timeout '+method));},20000);
    pending.set(id,{ok,bad,timer});
    socket.send(JSON.stringify({id,method,params}));
  });
}
async function evaluate(expression){
  const r=await cdp('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});
  if(r.exceptionDetails)throw Error('Browser expression: '+JSON.stringify(r.exceptionDetails));
  return r.result.value;
}
function save(key,buffer) {
  if(captures.has(key)||!buffer.length||buffer.readUInt32BE(0)!==0x89504e47)throw Error('bad/duplicate capture '+key);
  const width=buffer.readUInt32BE(16),height=buffer.readUInt32BE(20);
  if(key.includes('-view-')&&(width!==1024||height!==576))throw Error('view size '+key+' '+width+'x'+height);
  writeFileSync(join(out,key+'.png'),buffer);
  captures.add(key);
}
async function screen(key){
  await sleep(65);
  const r=await cdp('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});
  save(key,Buffer.from(r.data,'base64'));
}
try {
  await new Promise((ok,bad)=>{server.once('error',bad);server.listen(0,'127.0.0.1',ok);});
  const origin='http://127.0.0.1:'+server.address().port;
  child=spawn(browser,['--headless=new','--no-first-run','--no-default-browser-check','--disable-background-networking','--use-angle=swiftshader','--enable-unsafe-swiftshader','--remote-debugging-port=0','--remote-debugging-address=127.0.0.1','--user-data-dir='+profile,'--window-size=1024,576','about:blank'],{stdio:'ignore',windowsHide:true});
  child.on('error',e=>{errors.push(String(e));trace('browser.process_error',{message:String(e)});});
  child.on('exit',(code,signal)=>trace('browser.process_exit',{code,signal}));
  trace('browser.spawn',{pid:child.pid,executable:browser});
  const port=await until(()=>{const p=join(profile,'DevToolsActivePort');return existsSync(p)&&Number(readFileSync(p,'utf8').split(/\r?\n/)[0]);});
  const page=await until(async()=>{try{return(await(await fetch('http://127.0.0.1:'+port+'/json/list')).json()).find(x=>x.type==='page');}catch{return false;}});
  socket=new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((ok,bad)=>{socket.addEventListener('open',ok,{once:true});socket.addEventListener('error',bad,{once:true});});
  socket.addEventListener('message',e=>{
    const m=JSON.parse(e.data);
    if(m.id&&pending.has(m.id)){
      const p=pending.get(m.id);pending.delete(m.id);clearTimeout(p.timer);
      if(m.error)p.bad(Error(JSON.stringify(m.error)));else p.ok(m.result);
    }
    if(m.method==='Runtime.consoleAPICalled'){
      const line=m.params.args.map(a=>a.value??a.description??'').join(' ');
      logs.push(line);
      const isError=m.params.type==='error'||/SCRIPT ERROR:|^ERROR:|instances were leaked/.test(line);
      if(isError)errors.push(line);
      if(line.startsWith('ENV_EXIT_TRACE ')){
        try{
          const entry=JSON.parse(line.slice('ENV_EXIT_TRACE '.length));
          lastPhase=entry.phase;
          trace('godot.phase',{entry,cdp_timestamp:m.params.timestamp});
        }catch(e){trace('godot.trace_parse_error',{line,message:String(e)});errors.push('Invalid Godot exit trace JSON');}
      }else trace('browser.console',{level:m.params.type,line,cdp_timestamp:m.params.timestamp,lastPhase,isError,stack:m.params.stackTrace??null});
    }
    if(m.method==='Runtime.exceptionThrown'){
      errors.push(JSON.stringify(m.params.exceptionDetails));
      trace('browser.exception',{detail:m.params.exceptionDetails,lastPhase});
    }
    if(m.method==='Log.entryAdded'){
      const entry=m.params.entry;
      if(entry.level==='error')errors.push(entry.text);
      trace('browser.log_entry',{entry,lastPhase});
    }
    if(m.method==='Inspector.targetCrashed'){errors.push('Browser target crashed');trace('browser.target_crashed',{lastPhase});}
  });
  await cdp('Page.enable');await cdp('Runtime.enable');await cdp('Log.enable');
  try {await cdp('Inspector.enable');} catch(e){trace('browser.inspector_unavailable',{message:String(e)});}
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await cdp('Page.navigate',{url:origin+'/index.html'});
  if(mode==='exit-control'){
    // Independent product startup/exit control for the same Web template.
    // A captured failure is diagnostic evidence, never a product exit pass.
    await until(()=>logs.some(line=>line.includes('ARKANOID_SETUP_READY')),90000);
    if(controlAction==='pointer'){
      trace('browser.control_pointer_begin',{x:512,y:288});
      await cdp('Input.dispatchMouseEvent',{type:'mouseMoved',x:512,y:288});
      await cdp('Input.dispatchMouseEvent',{type:'mousePressed',x:512,y:288,button:'left',clickCount:1});
      await cdp('Input.dispatchMouseEvent',{type:'mouseReleased',x:512,y:288,button:'left',clickCount:1});
      trace('browser.control_pointer_complete');
    }
    await sleep(1000);
    trace('browser.request_quit',{lastPhase,captures:captures.size,productCaptures:productCaptures.size});
    await evaluate('engine.requestQuit(); true');
    trace('browser.request_quit_returned',{lastPhase});
    engineExit=await until(async()=>{
      const code=await evaluate('typeof window.__arkanoidEngineExit==="number"?window.__arkanoidEngineExit:null');
      return code===null?false:{code};
    },90000);
    await sleep(500);
    trace('browser.engine_exit',{engineExit,errors:[...errors],lastPhase});
    console.log('ARKANOID_ENVIRONMENT_EXIT_CONTROL_CAPTURED code='+engineExit.code+' errors='+errors.length);
  } else if(mode==='html'){
    await until(async()=>{try{return await evaluate('window.castleProgressionTest?.ready() || false');}catch{return false;}},90000);
    await evaluate("(()=>{let style=document.createElement('style');style.textContent='#wrap > :not(#stage) { visibility:hidden!important }';document.head.appendChild(style);paused=true;return true;})()");
    for(const season of seasons){
      const geometry=await evaluate("(()=>{const v=document.getElementById('floorStyle');v.value="+JSON.stringify(season)+";v.dispatchEvent(new Event('change'));paused=true;return [v.value,W,H,WALL_TOP,WALL_BOTTOM];})()");
      if(JSON.stringify(geometry)!==JSON.stringify([season,...dimensions[season]]))throw Error('reference geometry '+season+' '+geometry);
      for(const pillar of pillars){
        const selected=await evaluate("(()=>{roof.value='"+pillar+"';roof.dispatchEvent(new Event('change'));paused=true;rebuildShadows([]);return Number(roof.value);})()");
        if(selected!==pillar)throw Error('reference pillar not applied');
        for(const stone of ['on','off']){
          for(const layer of layers){
            const key=season+'-'+pillar+'-'+stone;
            const result=await evaluate("(()=>{const scenery=document.getElementById('sceneryStyle');scenery.value="+JSON.stringify(layer==='ground'?'off':stone)+";rebuildGround();if(scenery.value!=="+JSON.stringify(layer==='ground'?'off':stone)+")throw Error('stone setting');const layer="+JSON.stringify(layer)+";ctx.clearRect(0,0,W,H);ctx.fillStyle='#0c0e14';ctx.fillRect(0,0,W,H);if(['final','ground','ground_stones'].includes(layer))ctx.drawImage(bg,0,0);if(['final','cast'].includes(layer)){const sc=castMask.getContext('2d');sc.clearRect(0,0,W,H);sc.drawImage(staticCast,0,0);compositeMask(sc,castMask,LIGHT.castAlpha);}if(['final','contact'].includes(layer)){const cc=contactMask.getContext('2d');cc.clearRect(0,0,W,H);cc.drawImage(staticContact,0,0);compositeMask(cc,contactMask,LIGHT.contactAlpha);}if(layer==='final')ctx.drawImage(castle,0,0);if(layer==='castle')ctx.drawImage(castle,0,0,W,WALL_BOTTOM,0,0,W,WALL_BOTTOM);if(layer==='band'){ctx.fillStyle='#3b3e44';ctx.fillRect(0,WALL_BOTTOM,W,H-WALL_BOTTOM);}return c.toDataURL();})()");
            save(key+'-world-'+layer,Buffer.from(result.split(',')[1],'base64'));
            await screen(key+'-view-'+layer);
          }
        }
      }
    }
    if(captures.size!==expected.size*2)throw Error('incomplete HTML set');
  } else {
    if(mode!=='product-only'){
    for(let i=0;i<expected.size;i++){
      const key=await until(async()=>{
        const data=await evaluate("({key:window.__arkanoidEnvFrame||'',error:window.__arkanoidEnvironmentError||''})");
        if(data.error)throw Error(data.error);
        return data.key&&!captures.has(data.key)?data.key:false;
      },90000);
      if(!expected.has(key))throw Error('unexpected web state '+key);
      await screen(key);
      await evaluate('window.__arkanoidEnvAck='+JSON.stringify(key));
    }
    await until(()=>evaluate('window.__arkanoidEnvironmentDone===true'),90000);
    if(captures.size!==expected.size)throw Error('incomplete Web set');
    if(errors.length)throw Error('Environment capture console errors: '+errors.join('; '));
    trace('browser.probe_complete',{captures:captures.size,lastPhase});
    if(mode==='web')console.log('ARKANOID_ENVIRONMENT_WEB_CAPTURES_OK captures='+captures.size);
    }
    let matrixOK=true;
    if(mode!=='probe-only'){
    const product=join(out,'product');
    mkdirSync(product);
    const sizes=[[1024,576],[1365,768],[1280,800],[853,480]];
    const productExpected=new Set([1,5,9,13].flatMap(stage=>sizes.map(([w,h])=>'s'+String(stage).padStart(2,'0')+'-'+w+'x'+h)));
    const seen=new Set();
    for (;;) {
      const data=await until(async()=>{
        const state=await evaluate("({request:window.__arkanoidProductRequest||null,result:window.__arkanoidProductResult||null,error:window.__arkanoidEnvironmentError||''})");
        if(state.error)throw Error(state.error);
        return state.result||(state.request&&!seen.has(state.request.id))?state:false;
      },90000);
      if(data.result){productResult=data.result;break;}
      const request=data.request;
      seen.add(request.id);
      if(!sizes.some(([w,h])=>w===request.width&&h===request.height))throw Error('Unexpected product extent');
      if(request.action==='resize'){
        await cdp('Emulation.setDeviceMetricsOverride',{width:request.width,height:request.height,deviceScaleFactor:1,mobile:false});
        await sleep(250);
      } else if(request.action==='mouse'){
        await cdp('Input.dispatchMouseEvent',{type:'mousePressed',x:request.x,y:request.y,button:'left',clickCount:1});
        await cdp('Input.dispatchMouseEvent',{type:'mouseReleased',x:request.x,y:request.y,button:'left',clickCount:1});
      } else if(request.action==='touch'){
        await cdp('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:request.x,y:request.y}]});
        await cdp('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
      } else if(request.action==='capture'){
        if(!productExpected.has(request.key)||productCaptures.has(request.key))throw Error('Unexpected/duplicate product key');
        await sleep(65);
        const r=await cdp('Page.captureScreenshot',{format:'png',captureBeyondViewport:false});
        const buffer=Buffer.from(r.data,'base64');
        if(buffer.readUInt32BE(16)!==request.width||buffer.readUInt32BE(20)!==request.height)throw Error('Product capture dimensions');
        writeFileSync(join(product,request.key+'.png'),buffer);
        productCaptures.add(request.key);
      } else throw Error('Unknown product action '+request.action);
      productActions.push(request);
      trace('browser.product_action',{request,lastPhase});
      await evaluate('window.__arkanoidProductAck='+JSON.stringify(request.id));
    }
    matrixOK=productResult.failures===0&&productCaptures.size===productExpected.size;
    trace('browser.matrix_complete',{productResult,captures:productCaptures.size,lastPhase});
    }
    // Same real Engine.requestQuit API exercised by both startup controls.
    // Wait for the QA coroutine to return, including on a failed matrix.
    await sleep(1000);
    trace('browser.request_quit',{lastPhase,captures:captures.size,productCaptures:productCaptures.size});
    await evaluate('engine.requestQuit(); true');
    trace('browser.request_quit_returned',{lastPhase});
    engineExit=await until(async()=>{
      const code=await evaluate('typeof window.__arkanoidEngineExit==="number"?window.__arkanoidEngineExit:null');
      return code===null?false:{code};
    },90000);
    await sleep(500); // Drain console events produced by the real engine exit.
    trace('browser.engine_exit',{engineExit,errors:[...errors],lastPhase});
    if(!matrixOK)throw Error('Product matrix failed or incomplete: '+JSON.stringify({result:productResult,captures:productCaptures.size,expected:16,engineExit,errors}));
    if(engineExit.code!==0||errors.length)throw Error('Product engine exit failed: '+JSON.stringify({engineExit,errors}));
    if(mode==='web')console.log('ARKANOID_ENVIRONMENT_PRODUCT_WEB_OK captures='+productCaptures.size+' checks='+productResult.checks+' exit='+engineExit.code);
    else console.log('ARKANOID_ENVIRONMENT_EXIT_ISOLATION_OK mode='+mode+' exit='+engineExit.code);
  }
  if(mode!=='exit-control'){
    if(errors.length)throw Error('Browser console errors: '+errors.join('; '));
    if(mode==='html'||mode==='web')console.log('ARKANOID_ENVIRONMENT_'+(mode==='html'?'REFERENCE_HTML':'WEB_PROBE')+'_OK captures='+captures.size);
  }
} catch(e){
  errors.push(String(e));trace('browser.failure',{message:String(e),lastPhase,stack:e.stack??null});console.error('ENVIRONMENT_BROWSER_FAIL '+e.message);process.exitCode=1;
} finally {
  trace('browser.finally',{engineExit,lastPhase,errors:[...errors]});
  writeFileSync(join(out,'console.json'),JSON.stringify({mode,controlAction,captures:[...captures],productCaptures:[...productCaptures],productActions,productResult,engineExit,logs,errors,browser,lastPhase,tracePath,traceSequence},null,2));
  if(socket)socket.close();
  if(child?.pid)spawnSync('taskkill.exe',['/PID',String(child.pid),'/T','/F'],{stdio:'ignore',windowsHide:true});
  if(server.listening)server.close();
}
