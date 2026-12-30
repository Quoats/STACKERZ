'use strict';
// Writes down every shader the browser build uses, for its page to build ahead of time (tools/web_shaders.js):
//   python tools/web_bench.py --scene=res://tests/shader_tour.tscn
//   node tools/record_shaders.js            (a few minutes; headless, muted Chrome) -> tools/web_shaders.json
// Run it again when shaders or materials change (export_beta.py says when): one that's missing or out of date only
// means that shader's built the old way, in the middle of loading.
const { spawn, spawnSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path'), http = require('http');
const ROOT = path.dirname(__dirname), WEB = path.join(ROOT, '..', 'dist', 'web_bench'), OUT = path.join(__dirname, 'web_shaders.json');
const CHROME = process.env.CHROME || 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const SETS = 4, LIMIT = 540000;
const PHONE = process.argv.includes('--phone');  // (as a phone, nothing written: just that none of the light stand-ins is drawn with)

// In the page, before anything else: each different program linked, with all that decides what's built.
function hook() {
  const P = WebGL2RenderingContext.prototype, src = new WeakMap(), type = new WeakMap(), progs = new WeakMap(), seen = new Map();
  window.__rec = []; window.__ext = [];
  const of = p => { if (!progs.has(p)) progs.set(p, { v: '', f: '', a: [], t: null }); return progs.get(p); };
  const before = (n, f) => { const o = P[n]; P[n] = function (...a) { f.apply(this, a); return o.apply(this, a); }; };
  const make = P.createShader;
  P.createShader = function (t) { const s = make.call(this, t); type.set(s, t); return s; };
  before('shaderSource', (s, t) => src.set(s, t));
  before('attachShader', (p, s) => { of(p)[type.get(s) === 0x8B31 ? 'v' : 'f'] = src.get(s) || ''; });
  before('bindAttribLocation', (p, i, n) => of(p).a.push([i, n]));
  before('transformFeedbackVaryings', (p, v, m) => { of(p).t = [Array.from(v), m]; });
  before('getExtension', n => { if (!window.__ext.includes(n)) window.__ext.push(n); });
  const at = new WeakMap(); let last = '', now = null;
  before('linkProgram', p => { const k = JSON.stringify(of(p)); if (!seen.has(k)) { seen.set(k, window.__rec.length); window.__rec.push(k); } at.set(p, seen.get(k)); });
  window.__uses = {};  // (which ones each island and level draws with: its loading screen waits for those)
  // (a light stand-in - tools/web_lean.js - must never be drawn with: the ones that are, and where)
  window.__drawn = {}; window.__draws = 0; window.__with = 0; window.__stood = 0; let using = null;
  const lean = new WeakSet(), stood = new WeakSet();
  before('shaderSource', function (s, t) { if (window.__leanText === t) lean.add(s); });
  before('attachShader', (p, s) => { if (lean.has(s) && !stood.has(p)) { stood.add(p); window.__stood++; } });
  before('useProgram', p => { using = p; });
  for (const n of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced', 'drawRangeElements'])
    before(n, () => { window.__draws++; if (using && at.has(using)) window.__with++; if (using && stood.has(using)) window.__drawn[at.get(using)] = window.__stop || 'start'; });
  before('useProgram', p => { if (!p || !window.__stop) return;
    if (last !== window.__stop) { last = window.__stop; now = window.__uses[last] = window.__uses[last] || {}; } now[at.get(p)] = 1; });
  const get = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (t, o) { if (t === 'webgl2' && o) window.__ctx = JSON.stringify(o); return get.call(this, t, o); };
}

// (as the published page does, and which text came out changed)
const LEAN = fs.readFileSync(path.join(__dirname, 'web_lean.js'), 'utf8') + `
(() => { const f = window.__szLean; window.__szLean = t => { const u = f(t); window.__leanText = u !== t ? u : null; return u; }; })();`;

const sleep = ms => new Promise(r => setTimeout(r, ms));
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json' };
const server = http.createServer((q, r) => {
  const f = path.join(WEB, path.normalize(decodeURIComponent(q.url.split('?')[0])).replace(/^[\\/]+/, '') || 'index.html');
  if (!f.startsWith(WEB) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
  r.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(r);
});

async function tour(set, port) {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'stackerz_shaders_'));
  const chrome = spawn(CHROME, ['--headless=new', '--mute-audio', '--remote-debugging-port=0', '--user-data-dir=' + profile, '--no-first-run',
    '--no-default-browser-check', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--use-angle=d3d11',
    '--enable-gpu', '--ignore-gpu-blocklist', '--window-size=1280,720', 'about:blank'], { stdio: 'ignore' });
  try {
    let dev = 0;
    for (let i = 0; i < 100 && !dev; i++) { try { dev = +fs.readFileSync(path.join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]; } catch (e) {} if (!dev) await sleep(100); }
    const pages = await (await fetch(`http://127.0.0.1:${dev}/json/list`)).json();
    const ws = new WebSocket(pages.find(p => p.type === 'page').webSocketDebuggerUrl);
    await new Promise(r => ws.addEventListener('open', r));
    let id = 0; const wait = new Map();
    const send = (method, params = {}) => new Promise(r => { wait.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });
    let done = false;
    ws.addEventListener('message', e => {
      const m = JSON.parse(e.data);
      if (m.id && wait.has(m.id)) { wait.get(m.id)(m.result); wait.delete(m.id); }
      if (m.method === 'Runtime.consoleAPICalled') {
        const s = m.params.args.map(a => a.value ?? a.description ?? '').join(' ');
        if (/^TOUR|SCRIPT ERROR/.test(s)) console.log(set, s.slice(0, 200));
        if (s.startsWith('TOUR done')) done = true;
      }
    });
    await send('Runtime.enable'); await send('Page.enable');
    await send('Page.addScriptToEvaluateOnNewDocument', { source: '(' + hook + ')();\n' + LEAN });
    if (PHONE) {
      await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36' });
      await send('Emulation.setDeviceMetricsOverride', { width: 915, height: 412, deviceScaleFactor: 2.625, mobile: true });
      await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    }
    await send('Page.navigate', { url: `http://127.0.0.1:${port}/index.html?set=${set}` });
    await send('Emulation.setFocusEmulationEnabled', { enabled: true });
    const from = Date.now();
    while (!done && Date.now() - from < LIMIT) await sleep(500);
    const r = await send('Runtime.evaluate', { returnByValue: true, expression: '[window.__ctx, JSON.stringify(window.__ext), "[" + window.__rec.join(",") + "]", window.__early || 0, JSON.stringify(window.__uses), JSON.stringify(window.__drawn), window.__draws, window.__with, window.__stood]' });
    const [ctx, ext, progs, early, uses, drawn, draws, known, stood] = r.result.value;
    console.log(`${set}: ${draws} draws (${known} with a known shader), ${stood} light stand-ins made, drawn with: ${drawn}`);
    return { done, ctx: JSON.parse(ctx), ext: JSON.parse(ext), progs: JSON.parse(progs), early, uses: JSON.parse(uses) };
  } finally {
    spawnSync('taskkill', ['/PID', String(chrome.pid), '/T', '/F']);
  }
}

(async () => {
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  const port = server.address().port, got = [];
  for (let i = 0; i < SETS; i += 2) got.push(...await Promise.all([i, i + 1].map(s => tour(s, port))));
  server.close();
  if (PHONE) { console.log(got.every(g => g.done) ? 'phone tours done' : 'NOT every phone tour finished'); process.exit(got.every(g => g.done) ? 0 : 1); }
  const where = new Map(), lines = new Map(), progs = [], seen = new Set();
  const pack = t => t.split('\n').map(l => { if (!lines.has(l)) lines.set(l, lines.size); return lines.get(l); });
  const first = new Set(got.flatMap(g => g.progs.slice(0, g.early).map(p => JSON.stringify(p))));  // (the engine's start, the title, the lobby)
  const all = [...first, ...got.flatMap(g => g.progs.map(p => JSON.stringify(p)))];
  for (const k of all) { if (seen.has(k)) continue; seen.add(k); const p = JSON.parse(k); where.set(k, progs.length); progs.push([pack(p.v), pack(p.f), p.a, p.t]); }
  const stops = {};
  for (const g of got) for (const s in g.uses) stops[s] = Object.keys(g.uses[s]).map(i => where.get(JSON.stringify(g.progs[i])));  // (in the order the engine asks for them)
  if (!got.every(g => g.done)) { console.log('not every tour finished: nothing written'); process.exit(1); }
  fs.writeFileSync(OUT, JSON.stringify({ ctx: got[0].ctx, ext: got[0].ext, boot: first.size, stops, lines: [...lines.keys()], progs }));
  fs.writeFileSync(OUT + '.print', spawnSync('python', [path.join(__dirname, 'export_beta.py'), '--shader-print']).stdout.toString().trim() + '\n');
  console.log(`${progs.length} shaders (${first.size} at the start) -> ${OUT}, ${Math.round(fs.statSync(OUT).size / 1024)} KB`);
  process.exit(0);
})();
