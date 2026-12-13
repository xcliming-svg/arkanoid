// Chromium local integration QA. Requires installed Node with global WebSocket.
// No package install; only a fresh isolated browser profile and loopback HTTP.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const project = resolve(fileURLToPath(new URL('..', import.meta.url)));
// Explicit baseline and V5 local QA builds may override the usual export root.
const webTag = process.env.ARKANOID_UI_WEB_BUILD ?? 'web';
const renderingTag = ['ui_rendering_quality/before/export','ui_rendering_quality/after/export','ui_rendering_quality/after_retry1/export'].includes(webTag);
if (!renderingTag && !['web','web_guiassets_before','web_guiassets_after','web_v5'].includes(webTag)) throw Error('Invalid Web QA build tag');
const web = join(project, 'build', webTag);
const qaParent = renderingTag ? resolve(web, '..', 'web') : join(project, 'build');
if (renderingTag) mkdirSync(qaParent, { recursive: true });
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
  await sleep(350);
  const result = await cdp('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  const bytes = Buffer.from(result.data, 'base64');
  writeFileSync(join(qa, name + '.png'), bytes);
  if (renderingTag) {
    const metrics = await evaluate(`(() => { const c=document.getElementById('canvas'); if (!c) throw Error('canvas missing'); const r=c.getBoundingClientRect(); return {canvas_backing:[c.width,c.height],canvas_css:[r.x,r.y,r.width,r.height],device_pixel_ratio:devicePixelRatio,inner:[innerWidth,innerHeight],outer:[outerWidth,outerHeight],screen:[screen.width,screen.height],visual_viewport:visualViewport ? [visualViewport.width,visualViewport.height,visualViewport.scale] : null}; })()`);
    writeFileSync(join(qa, name + '.metrics.json'), JSON.stringify({...metrics,capture:name,png:[bytes.readUInt32BE(16),bytes.readUInt32BE(20)],logical:[1024,576]},null,2));
  }
  console.log('WEB_QA_CAPTURE ' + name);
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
async function tap(x,y) {
  await cdp('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:0,radiusX:3,radiusY:3}]});
  await sleep(70);
  await cdp('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
  await sleep(350);
}
async function tapRect(r) { await tap(Math.round(r[0]+r[2]*0.5),Math.round(r[1]+r[3]*0.5)); }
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
  for (const k of ['small_battle_buy','small_battle_coin','small_battle_tree','small_tree_attack','small_tree_done','small_tree_detail','small_tree_detail_close']) {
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
// The live world, timer, balls and monster positions change every physics tick.
// Compare the Battle-specific stable coin and empty purchase control regions,
// not whole PNGs of a moving world. Continue/reload v1 is checked separately.
async function battleHudSignature(g) {
  const map = await canvasMapper();
  return [await region(map(g.battle_coin)), await region(map(g.battle_buy))];
}
function sameHud(a,b) { return a.length === b.length && a.every((value,i) => value === b[i]); }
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
const progress = () => stored('progress_v1.json');
const settingsFile = () => stored('settings_v1.json');
const readyCount = () => logs.filter(line => line.includes('ARKANOID_SETUP_READY')).length;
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
  await until(() => readyCount() >= 1, 30000);
  await until(() => evaluate("!document.getElementById('status')"));
  check(logs.some(line => line.includes('ARKANOID_UI_FONT_READY ko')), 'Bundled Korean Fusion Pixel font loaded');
  check(await evaluate("document.activeElement?.id === 'canvas'"), 'Canvas focused on startup');
  check(await evaluate("typeof GODOT_THREADS_ENABLED !== 'undefined' && GODOT_THREADS_ENABLED === false && !crossOriginIsolated"), 'single thread without isolation headers');
  const title = await capture('web_title');
  await key('Enter');
  const menu = await capture('web_menu_empty');
  check(!title.equals(menu), 'keyboard start changes rendered screen');
  await key('Enter');
  const battle = await capture('web_battle');
  check(!menu.equals(battle), 'new game changes rendered screen');
  const before = await until(async () => { const data = await progress(); return data?.schema_version === 1 && data?.session_id && data?.resume_point_id === 'battle' && data; }, 15000);
  check(!!before, 'initial checkpoint persisted to IndexedDB');
  await key('Escape');
  const pause = await capture('web_pause');
  check(!battle.equals(pause), 'ESC changes rendered screen');
  const geometry = loadGeometry();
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
  const battleHud = await battleHudSignature(geometry);
  const fieldBefore = await region([64,80,700,300]);
  const fieldAfter = await region([64,80,700,300]);
  check(fieldBefore !== fieldAfter, 'live battle field changes while active');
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
  check(!continued.equals(menu) && sameHud(await battleHudSignature(geometry),battleHud), 'Continue restores Battle-specific stable HUD');
  await key('Escape');
  await capture('web_exit_disabled_before');
  // Compare stable UI regions, excluding the previously focused Resume button.
  // Clicking disabled controls may release focus without executing their action.
  const [exitX,exitY,exitW,exitH] = geometry.pause_exit;
  const clip = { x: exitX, y: exitY, width: exitW, height: exitH, scale: 1 };
  const beforeExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  await clickRect(geometry.pause_exit);
  await capture('web_exit_disabled_after');
  const afterExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  check(beforeExit === afterExit && await evaluate("!document.getElementById('status')"), 'Web Exit disabled and page remains open');
  await key('Escape');
  const resumedAfterExit = await capture('web_resume_after_exit');
  check(!resumedAfterExit.equals(pause) && sameHud(await battleHudSignature(geometry),battleHud), 'ESC still resumes Battle HUD after disabled Exit click');
  // Phase 6 product navigation: the focused battle action opens the tree;
  // the tree's default action returns to the same session without changing v1.
  await key('Enter');
  const tree = await capture('web_phase6_tree');
  check(!tree.equals(battle), 'Phase 6 Battle to Tree rendered transition');
  await key('Enter');
  const returned = await capture('web_phase6_return');
  check(!returned.equals(tree) && sameHud(await battleHudSignature(geometry),battleHud), 'Phase 6 Tree to Battle returns to prior stable HUD');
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
  // Exercise the real production controls, not a debug fixture or injected model.
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await capture('web_functional_battle_empty');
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
  const coinBeforePurchase = await region(geometry.battle_coin);
  await key('1','Digit1',49);
  check((await region(geometry.battle_coin)) === coinBeforePurchase, 'numeric cast key does not buy upgrades');
  await clickRect(geometry.battle_buy);
  await capture('web_functional_purchase');
  check((await region(geometry.battle_coin)) !== coinBeforePurchase, 'purchase changes rendered coin region');
  check(JSON.stringify(await progress()) === JSON.stringify(before), 'Web functional commands preserve v1 checkpoint');
  // Actual Chromium touch input in mobile emulation, not mouse clicks
  // at a smaller desktop viewport. Still not a physical mobile device.
  await cdp('Emulation.setDeviceMetricsOverride',{width:853,height:480,deviceScaleFactor:1,mobile:true});
  await cdp('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:1});
  check(await evaluate("navigator.maxTouchPoints >= 1"),'mobile touch emulation active');
  const smallArmed = await capture('web_small_battle_equipped');
  const mapSmall = await canvasMapper();
  check(smallArmed.readUInt32BE(16) === 853 && smallArmed.readUInt32BE(20) === 480, 'small equipped Battle PNG size');
  const smallCoin = mapSmall(geometry.small_battle_coin);
  const beforeSmallPurchase = await region(smallCoin);
  await tapRect(mapSmall(geometry.small_battle_buy));
  const smallPurchased = await capture('web_small_battle_purchase');
  const afterSmallPurchase = await region(smallCoin);
  check(afterSmallPurchase !== beforeSmallPurchase, 'small viewport actual purchase changes coin region');
  await tapRect(mapSmall(geometry.small_battle_buy));
  check((await region(smallCoin)) === afterSmallPurchase, 'small viewport maximum purchase preserves coin region');
  await tapRect(mapSmall(geometry.small_battle_tree));
  const smallTree = await capture('web_small_tree');
  check(!smallTree.equals(smallPurchased), 'small viewport actual Battle to Tree');
  const detailRegion = mapSmall(geometry.small_tree_detail);
  const beforeSmallDetail = await region(detailRegion);
  await tapRect(mapSmall(geometry.small_tree_attack));
  await capture('web_small_tree_detail');
  check((await region(detailRegion)) !== beforeSmallDetail, 'small viewport actual node opens detail');
  await tapRect(mapSmall(geometry.small_tree_detail_close));
  await tapRect(mapSmall(geometry.small_tree_done));
  const smallReturned = await capture('web_small_return');
  check((await region(smallCoin)) === afterSmallPurchase && !smallReturned.equals(smallTree), 'small viewport Tree to Battle preserves purchased coin region');
  await cdp('Emulation.setTouchEmulationEnabled',{enabled:false});
  await cdp('Emulation.setDeviceMetricsOverride',{width:1024,height:576,deviceScaleFactor:1,mobile:false});
  await capture('web_standard_restored');
  check(JSON.stringify(await progress()) === JSON.stringify(before), 'small viewport interactions preserve v1 checkpoint');
  const requireArt = existsSync(join(project, 'assets', 'legion', 'spritesheet.png'));
  if (requireArt) {
    check(logs.some(line => line.includes('ARKANOID_LEGION_ART_READY res://assets/legion/spritesheet.png')) && !logs.some(line => line.includes('ARKANOID_LEGION_ART_FALLBACK')), 'export with original atlas loads real monster art');
  } else {
    check(logs.some(line => line.includes('ARKANOID_LEGION_ART_FALLBACK')), 'asset-free checkout uses explicit fallback');
  }
  check(!errors.length, 'browser console and runtime errors absent');
} catch (e) {
  failures++;
  assertions.push({ name: 'runner exception: ' + e.message, passed: false });
  console.log('WEB_QA_FAIL ' + e.message);
  if (socket?.readyState === 1) { try { await capture('web_failure'); } catch {} }
} finally {
  writeFileSync(join(qa,'console.json'),JSON.stringify({logs,errors,checks,failures,assertions},null,2));
  for (const error of errors) console.log('WEB_QA_CONSOLE_ERROR ' + error);
  if (socket) socket.close();
  if (child) child.kill();
  server.close();
  console.log('ARKANOID_WEB_QA_CHECKS '+checks+' failed='+failures);
  if (!failures) console.log('ARKANOID_WEB_QA_OK');
  process.exitCode = failures ? 1 : 0;
}
