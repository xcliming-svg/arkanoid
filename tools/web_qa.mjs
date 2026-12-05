// Chromium local integration QA. Requires installed Node with global WebSocket.
// No package install; only a fresh isolated browser profile and loopback HTTP.
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { resolve, join, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

const project = resolve(fileURLToPath(new URL('..', import.meta.url)));
const web = join(project, 'build', 'web');
const qa = mkdtempSync(join(project, 'build', 'web_qa_'));
const profile = join(qa, 'profile');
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
const pending = new Map(), logs = [], errors = [];
function check(value, name) {
  checks++;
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
  await click(512, 288);
  const settings = await capture('web_settings');
  check(!pause.equals(settings), 'mouse settings changes rendered screen');
  // Fusion 10px layout at 1024x576: BGM slider and SFX mute switch.
  await click(458, 254);
  await click(620, 303);
  await capture('web_settings_changed');
  await click(512, 350);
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
  check(continued.equals(battle), 'Continue returns to the same rendered battle screen');
  await key('Escape');
  await capture('web_exit_disabled_before');
  // Compare stable UI regions, excluding the previously focused Resume button.
  // Clicking disabled controls may release focus without executing their action.
  const clip = { x: 321, y: 310, width: 382, height: 128, scale: 1 };
  const beforeExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  await click(512, 397);
  await capture('web_exit_disabled_after');
  const afterExit = (await cdp('Page.captureScreenshot', {format:'png', clip})).data;
  check(beforeExit === afterExit && await evaluate("!document.getElementById('status')"), 'Web Exit disabled and page remains open');
  await key('Escape');
  const resumedAfterExit = await capture('web_resume_after_exit');
  check(resumedAfterExit.equals(battle), 'ESC still resumes battle after disabled Exit click');
  check(!errors.length, 'browser console and runtime errors absent');
} catch (e) {
  failures++;
  console.log('WEB_QA_FAIL ' + e.message);
  if (socket?.readyState === 1) { try { await capture('web_failure'); } catch {} }
} finally {
  writeFileSync(join(qa,'console.json'),JSON.stringify({logs,errors},null,2));
  for (const error of errors) console.log('WEB_QA_CONSOLE_ERROR ' + error);
  if (socket) socket.close();
  if (child) child.kill();
  server.close();
  console.log('ARKANOID_WEB_QA_CHECKS '+checks+' failed='+failures);
  if (!failures) console.log('ARKANOID_WEB_QA_OK');
  process.exitCode = failures ? 1 : 0;
}
