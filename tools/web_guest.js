'use strict';
// The browser build as an online guest, for the crossplay tests (tools/net_crossplay.py): a hidden
// (headless) Chrome opens URL, optionally dressed as a phone (an Android user agent, touch, a phone's
// screen) and slowed down like one (DevTools' CPU throttling), and writes the page's console - the
// game's prints - to LOG, one line each. Runs until killed or SECONDS pass.
//
//   node tools/web_guest.js URL LOG [CPU_RATE=1] [phone=1|0] [SECONDS=1800]
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const CHROME = process.env.CHROME || 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const [url, logPath] = [process.argv[2], process.argv[3]];
const RATE = +(process.argv[4] || 1);
const PHONE = (process.argv[5] || '1') === '1';
const SECONDS = +(process.argv[6] || 1800);

const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'stackerz_webguest_'));
const log = fs.createWriteStream(logPath);
const t0 = Date.now();
const say = (s) => log.write(`[${((Date.now() - t0) / 1000).toFixed(1)}] ${s}\n`);

const chrome = spawn(CHROME, ['--headless=new', '--mute-audio', '--remote-debugging-port=0', '--user-data-dir=' + profile,
  '--no-first-run', '--no-default-browser-check', '--disable-background-timer-throttling',
  '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--use-angle=d3d11', '--enable-gpu',
  '--ignore-gpu-blocklist', '--window-size=1280,720', 'about:blank'], { stdio: 'ignore' });

function quit(code) {
  try {  // (the whole tree: Chrome's helper processes too)
    if (process.platform === 'win32') require('child_process').spawnSync('taskkill', ['/PID', String(chrome.pid), '/T', '/F']);
    else chrome.kill();
  } catch (e) { /* gone */ }
  setTimeout(() => { try { fs.rmSync(profile, { recursive: true, force: true }); } catch (e) { /* busy */ } process.exit(code); }, 1500);
}
process.on('SIGTERM', () => quit(0));
process.on('SIGINT', () => quit(0));
setTimeout(() => { say('web_guest: time is up'); quit(0); }, SECONDS * 1000);

async function main() {
  let port = 0;
  for (let i = 0; i < 100 && !port; i++) {
    try { port = +fs.readFileSync(path.join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]; } catch (e) { /* not yet */ }
    if (!port) await new Promise((r) => setTimeout(r, 100));
  }
  const pages = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const ws = new WebSocket(pages.find((p) => p.type === 'page').webSocketDebuggerUrl);
  await new Promise((r) => ws.addEventListener('open', r));
  let id = 0;
  const waiting = new Map();
  const send = (method, params = {}) => new Promise((r) => { waiting.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });
  ws.addEventListener('message', (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && waiting.has(m.id)) { waiting.get(m.id)(m.result); waiting.delete(m.id); return; }
    if (m.method === 'Runtime.consoleAPICalled') {
      say(m.params.args.map((a) => a.value !== undefined ? a.value : a.description || '').join(' '));
    } else if (m.method === 'Runtime.exceptionThrown') {
      say('EXCEPTION ' + JSON.stringify(m.params.exceptionDetails.text));
    }
  });
  ws.addEventListener('close', () => quit(0));
  await send('Runtime.enable');
  if (PHONE) {
    await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36' });
    await send('Emulation.setDeviceMetricsOverride', { width: 915, height: 412, deviceScaleFactor: 2.625, mobile: true });
    await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  }
  if (RATE > 1) await send('Emulation.setCPUThrottlingRate', { rate: RATE });
  say(`web_guest: ${PHONE ? 'phone' : 'desktop'}, cpu x${RATE}: ${url}`);
  await send('Page.navigate', { url });
}

main().catch((e) => { say('web_guest failed: ' + e); quit(1); });
