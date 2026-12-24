// In the browser build's page (export_beta.py puts it there). A browser builds a shader the first time the engine asks
// about it, and the page stands still while it does: about 5 s in one go while the engine starts, seconds at a time on
// the way into an island - long enough for Chrome's "Page unresponsive - wait?". So a worker builds them, in the
// background (KHR_parallel_shader_compile), from the list tools/record_shaders.js wrote, and the engine then gets each
// one from the browser's cache:
//  - the ones the engine starts with, while the game downloads (the engine waits for those: __szShaders);
//  - the first of the ones the picked island draws, a few at a time, while the title or lobby's up (__szIdle);
//  - the ones an island or level draws, while its loading screen waits, the page answering all along (Loading.gd:
//    __szWant, then __szLeft till it's 0, then __szMore before each few more things come into view).
// In batches: Chrome keeps about the last 300 built and an island asks for more than that, so all of them at once left
// none of the first ones when the engine came for them. And never while the engine's busy or a game's on: the engine's
// own work waits behind whatever's being built (starting it took 9 s instead of 4).
// Computers with a Chromium browser only: others don't share built shaders between two canvases, and a phone has no
// memory to spare.
(function () {
  // Ground pound is Ctrl and the wheel is the camera's zoom: together they'd zoom the whole page, and the browser
  // keeps that for every visit.
  addEventListener('wheel', function (e) { if (e.ctrlKey) e.preventDefault(); }, { passive: false, capture: true });

  var MOST_WAIT = 25000;  // the engine starts by then whatever's left
  var BATCH = 120, KEPT = 240;  // (built since: still in the browser's cache, to be safe)
  var go, worker = null, stops = null, ids = null;
  var ready = new Map(), used = new Set(), built = 0;  // number -> how many were built before it; the engine has it
  var cur = [], at = 0, waiting = new Set(), missed = false;
  window.__szShaders = new Promise(function (r) { go = r; });
  window.__szWant = function (name) { cur = stops && stops[name] || []; at = 0; if (!worker) return 0; fill(8); return 1; };
  window.__szLeft = function () { return worker ? waiting.size : 0; };
  window.__szMore = function () {  // (the engine's come to one that's not built: the next batch)
    if (!worker) return 0;
    if (!waiting.size && missed) fill(8);
    return waiting.size;
  };
  window.__szIdle = function (name) {  // ('': stop)
    if (!worker) return;
    cur = stops && stops[name] || [];
    at = 0;
    fill(4);
    waiting.clear();
  };
  function has(i) { return used.has(i) || ready.has(i) && built - ready.get(i) < KEPT; }
  function fill(most) {
    // (the next ones from where the engine's got to, less what's still kept of those: never further on, they'd push
    // out the ones it's about to ask for)
    var list = cur.slice(at).filter(function (i) { return !used.has(i); }).slice(0, BATCH).filter(function (i) { return !has(i); });
    missed = false;
    waiting = new Set(list);
    worker.postMessage({ build: list, most: most });
    return list.length;
  }
  function hash(a, b) {  // (of both parts, whichever's first)
    var n = 0;
    [a, b].forEach(function (t) { for (var h = 5381, i = 0; i < t.length; i++) h = Math.imul(h, 33) ^ t.charCodeAt(i); n = n + h | 0; });
    return n;
  }

  var phone = /Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent) || (window.matchMedia && matchMedia('(pointer: coarse)').matches);
  if (phone || !window.chrome || !window.OffscreenCanvas || /[?&]noshaders/.test(location.search)) { go(); return; }
  setTimeout(go, MOST_WAIT);

  // Which ones the engine has asked for itself: known by their text.
  function watch() {
    var P = WebGL2RenderingContext.prototype, text = new WeakMap(), parts = new WeakMap();
    var source = P.shaderSource, attach = P.attachShader, link = P.linkProgram;
    P.shaderSource = function (s, t) { text.set(s, t); return source.call(this, s, t); };
    P.attachShader = function (p, s) { if (!parts.has(p)) parts.set(p, []); parts.get(p).push(text.get(s) || ''); return attach.call(this, p, s); };
    P.linkProgram = function (p) {
      var t = parts.get(p), i = ids && t && t.length === 2 ? ids.get(hash(t[0], t[1])) : undefined;
      if (i !== undefined) { var k = cur.indexOf(i); if (!has(i) && k >= 0) { missed = true; at = k; } used.add(i); }
      return link.call(this, p);
    };
  }

  function build(hash) {  // (the worker's whole code)
    var d = null, gl, par, queue = [], most = 0, live = [], timer = 0;
    onmessage = function (e) {
      if (e.data.url) {
        fetch(e.data.url).then(function (r) { return r.json(); }).then(start).catch(function () { postMessage({ off: 1 }); });
        return;
      }
      queue = e.data.build.filter(function (i) { return !live.some(function (l) { return l[1] === i; }); });
      most = e.data.most;
      if (!timer) step();
    };
    function start(got) {
      d = got;
      gl = new OffscreenCanvas(4, 4).getContext('webgl2', d.ctx);
      par = gl && gl.getExtension('KHR_parallel_shader_compile');
      if (!par) { postMessage({ off: 1 }); return; }
      d.ext.forEach(function (e) { gl.getExtension(e); });  // (the same as the engine's: part of what a built one's kept under)
      for (var i = 0; i < d.boot; i++) queue.push(i);
      most = 8;
      step();
      postMessage({ boot: d.boot, stops: d.stops, ids: d.progs.map(function (x, i) { return [hash(text(x[0]), text(x[1])), i]; }) });
    }
    function text(n) { return n.map(function (i) { return d.lines[i]; }).join('\n'); }
    function make(i) {
      var x = d.progs[i], p = gl.createProgram();
      [[x[0], gl.VERTEX_SHADER], [x[1], gl.FRAGMENT_SHADER]].forEach(function (s) {
        var h = gl.createShader(s[1]);
        gl.shaderSource(h, text(s[0]));
        gl.compileShader(h);
        gl.attachShader(p, h);
        gl.deleteShader(h);
      });
      x[2].forEach(function (a) { gl.bindAttribLocation(p, a[0], a[1]); });
      if (x[3]) gl.transformFeedbackVaryings(p, x[3][0], x[3][1]);
      gl.linkProgram(p);
      live.push([p, i]);
    }
    function step() {
      timer = 0;
      if (gl.isContextLost()) { postMessage({ off: 1 }); return; }
      live = live.filter(function (l) {
        if (!gl.getProgramParameter(l[0], par.COMPLETION_STATUS_KHR)) return true;
        gl.getProgramParameter(l[0], gl.LINK_STATUS);  // (asked for: it's kept from here on)
        gl.deleteProgram(l[0]);
        postMessage({ in: l[1] });
        return false;
      });
      while (live.length < most && queue.length) make(queue.shift());
      if (live.length) timer = setTimeout(step, 8);
    }
  }

  function off() { worker = null; waiting.clear(); go(); }
  var boot = -1, booted = 0, from = performance.now();
  try {
    worker = new Worker(URL.createObjectURL(new Blob([hash + ';(' + build + ')(hash)'], { type: 'text/javascript' })));
  } catch (e) { go(); return; }
  watch();
  worker.onerror = off;
  worker.onmessage = function (e) {
    var m = e.data;
    if (m.off) { off(); return; }
    if (m.stops) { stops = m.stops; ids = new Map(m.ids); boot = m.boot; }
    if (m.in !== undefined) { ready.set(m.in, built++); waiting.delete(m.in); booted++; }
    if (boot >= 0 && booted >= boot) {
      boot = -1;
      go();
      if (/[?&]hitch/.test(location.search)) console.log('BOOT shaders: the start\'s ' + booted + ' built in ' + Math.round(performance.now() - from) + ' ms');
    }
  };
  worker.postMessage({ url: new URL('web_shaders.json', location.href).href });
})();
