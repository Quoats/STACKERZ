// In the browser build's page, on every device (export_beta.py puts it after web_shaders.js: the text that one's list
// is known by is this one's). For each 3D material the engine first builds a version with everything a light can do in
// it - baked lightmaps, area, spot and round lights - and then the one it draws with, with just what's there (at the
// least, "no lightmaps": the game has none). The first is never drawn with, and it took nine tenths of all the time
// shaders took to build, the page standing still for every one. So next to nothing is built in its place: the engine
// looks its names up, finds none, and never asks again. (Were one ever drawn with, that thing wouldn't show:
// tools/record_shaders.js says if one is, in every island and level - "drawn with" - and with --phone as a phone.)
(function () {
  if (!window.WebGL2RenderingContext) return;
  var VERTEX = '#version 300 es\nvoid main() { gl_Position = vec4(2.0, 2.0, 2.0, 1.0); }';
  var FRAGMENT = '#version 300 es\nprecision mediump float;\nout vec4 c;\nvoid main() { c = vec4(0.0); }';
  var P = WebGL2RenderingContext.prototype, source = P.shaderSource;
  window.__szLean = function (t) {
    var top = t.slice(0, Math.max(0, t.indexOf('precision highp float')));
    // (a 3D one, with no word on lightmaps: the engine's own versions always say there are none)
    if (top.indexOf('#define MAX_FORWARD_LIGHTS') < 0 || top.indexOf('#define DISABLE_LIGHTMAP') >= 0 || top.indexOf('#version') !== 0) return t;
    return t.indexOf('gl_Position') >= 0 && t.indexOf('frag_color') < 0 ? VERTEX : FRAGMENT;
  };
  P.shaderSource = function (s, t) { return source.call(this, s, window.__szLean(t)); };
})();

// "Is this picture ready to be drawn on?" - asked by the engine every frame, of the same picture, and each time the page
// stands still till the graphics chip has caught up with everything sent so far. The answer is kept instead, till
// something about that picture changes.
(function () {
  if (!window.WebGL2RenderingContext) return;
  var P = WebGL2RenderingContext.prototype, all = new WeakMap(), COMPLETE = 36053;
  function of(gl) { var s = all.get(gl); if (!s) all.set(gl, s = { draw: null, read: null, age: 0, known: new WeakMap() }); return s; }
  function entry(s, fb) { var e = s.known.get(fb); if (!e) s.known.set(fb, e = { at: {}, ok: -1 }); return e; }
  function wrap(name, f) { var was = P[name]; P[name] = function () { f(of(this), arguments); return was.apply(this, arguments); }; }
  wrap('bindFramebuffer', function (s, a) { if (a[0] !== 36008) s.draw = a[1]; if (a[0] !== 36009) s.read = a[1]; });
  // (what it's drawn onto: the same thing put in the same place again changes nothing)
  function attach(s, a, thing, rest) {
    var fb = a[0] === 36008 ? s.read : s.draw;
    if (!fb) return;
    var e = entry(s, fb), was = e.at[a[1]];
    if (was && was[0] === thing && was[1] === rest) return;
    e.at[a[1]] = [thing, rest]; e.ok = -1;
  }
  wrap('framebufferTexture2D', function (s, a) { attach(s, a, a[3], a[2] + '/' + a[4]); });
  wrap('framebufferTextureLayer', function (s, a) { attach(s, a, a[2], a[3] + '/' + a[4]); });
  wrap('framebufferRenderbuffer', function (s, a) { attach(s, a, a[3], 'rb'); });
  // (a picture made again, another size or gone: every answer is asked for afresh)
  wrap('texImage2D', function (s, a) { if (a.length < 9 || a[8] === null || a[8] === undefined) s.age++; });
  ['texImage3D', 'texStorage2D', 'texStorage3D', 'renderbufferStorage', 'renderbufferStorageMultisample', 'deleteTexture',
    'deleteRenderbuffer', 'deleteFramebuffer'].forEach(function (n) { wrap(n, function (s) { s.age++; }); });
  var check = P.checkFramebufferStatus;
  P.checkFramebufferStatus = function (t) {
    var s = of(this), fb = t === 36008 ? s.read : s.draw;
    if (!fb) return check.call(this, t);
    var e = entry(s, fb);
    if (e.ok === s.age) return COMPLETE;
    var r = check.call(this, t);
    e.ok = r === COMPLETE ? s.age : -1;
    return r;
  };
})();

// A phone's canvas: only what the finished picture needs. The engine draws into a picture of its own and copies it over
// at the end of a frame, but asked for a canvas that also has a depth buffer (never used) and is kept from frame to
// frame - which on a phone's graphics chip means another copy of the whole screen, every frame.
(function () {
  var phone = /Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent) || (window.matchMedia && matchMedia('(pointer: coarse)').matches);
  if (!phone) return;
  var get = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (kind, o) {
    if (kind === 'webgl2' && o && o.renderViaOffscreenBackBuffer) {
      o = Object.assign({}, o, { depth: false, stencil: false, antialias: false, preserveDrawingBuffer: false, powerPreference: 'high-performance' });
    }
    return get.call(this, kind, o);
  };
})();

// ...and the colours over the whole picture (scripts/core/color_grade.gd: a fifth more of them) put in as that finished
// picture is copied over, for a phone. As a layer of the game's own it was a copy of the whole screen and a second
// drawing of all of it, each frame: two fifths of everything a phone's graphics chip did on an island.
// __szGrade(saturation, see_through): 1 when it's done here (the game then leaves its layer out).
(function () {
  if (!window.WebGL2RenderingContext) return;
  var phone = /Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent) || (window.matchMedia && matchMedia('(pointer: coarse)').matches);
  if (!phone) return;
  var P = WebGL2RenderingContext.prototype, sat = 0, see = 0, main = null, bad = false;
  var on = {}, unit = 33984, view = [0, 0, 0, 0], mask = [true, true, true, true], target = null, from = null;  // (what the
  // engine last set, kept here: asking the graphics chip for it waits till it has caught up with the whole frame)
  function watch(name, f) {
    var was = P[name];
    P[name] = function (a, b, c, d) { if (this === main) f(a, b, c, d); return was.apply(this, arguments); };
    return was;
  }
  var enable = watch('enable', function (cap) { on[cap] = true; });
  var disable = watch('disable', function (cap) { on[cap] = false; });
  var active = watch('activeTexture', function (u) { unit = u; });
  var viewport = watch('viewport', function (x, y, w, h) { view = [x, y, w, h]; });
  var colorMask = watch('colorMask', function (r, g, b, a) { mask = [r, g, b, a]; });
  watch('bindFramebuffer', function (t, f) { if (t !== 36008) target = f; if (t !== 36009) from = f; });
  var get = P.getParameter;
  P.getParameter = function (p) { return this === main && p === 3089 ? !!on[3089] : get.call(this, p); };
  // "Has the graphics chip finished with this buffer?": asked ten times a frame, and on an iPhone each answer comes from
  // another program, after everything sent before it. A buffer last used AGE frames ago is finished with (the page is
  // never let further ahead than that), so the frames are counted here and nobody's asked. (Were it ever not quite
  // finished, the driver waits, as for any buffer written to while in use: never a wrong picture.)
  var frame = 0, AGE = 3, fence = P.fenceSync, gone = P.deleteSync, ask = P.getSyncParameter, wait = P.clientWaitSync;
  P.fenceSync = function () { return this === main ? { sz: frame } : fence.apply(this, arguments); };
  P.deleteSync = function (s) { if (!s || s.sz === undefined) gone.call(this, s); };
  P.getSyncParameter = function (s, p) {
    if (!s || s.sz === undefined) return ask.call(this, s, p);
    return p === 37140 ? (frame - s.sz >= AGE ? 37145 : 37144) : ask.call(this, null, p);
  };
  P.clientWaitSync = function (s) { if (!s || s.sz === undefined) return wait.apply(this, arguments); this.finish(); return 37146; };
  var context = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (kind, o) {
    var gl = context.apply(this, arguments);
    if (gl && kind === 'webgl2' && this.id === 'canvas' && o && o.renderViaOffscreenBackBuffer && gl !== main) {
      main = gl; on = {}; pictures = new WeakMap(); prog = null; bad = false;
    }
    return gl;
  };
  var prog = null, vao = null, uSat = null, uSee = null, pictures = new WeakMap();
  function ready(gl) {
    if (prog || bad) return !bad;
    var make = function (t, s) { var h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); return h; };
    prog = gl.createProgram();
    gl.attachShader(prog, make(gl.VERTEX_SHADER, '#version 300 es\nvoid main() { gl_Position = vec4(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0, 0.0, 1.0); }'));
    gl.attachShader(prog, make(gl.FRAGMENT_SHADER, '#version 300 es\nprecision mediump float;\nuniform sampler2D pic;\nuniform float sat;\nuniform float see;\nout vec4 o;\n'
      + 'void main() { vec4 s = texelFetch(pic, ivec2(gl_FragCoord.xy), 0); float g = dot(s.rgb, vec3(0.299, 0.587, 0.114));\n'
      + 'o = vec4(clamp(mix(vec3(g), s.rgb, sat), 0.0, 1.0), mix(1.0, s.a, see)); }'));
    gl.linkProgram(prog);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) { bad = true; return false; }
    uSat = gl.getUniformLocation(prog, 'sat'); uSee = gl.getUniformLocation(prog, 'see'); vao = gl.createVertexArray();
    return true;
  }
  var blit = P.blitFramebuffer;
  P.blitFramebuffer = function () {
    if (this === main && target === null) frame++;  // (the finished picture goes over: a frame's done)
    if (this !== main || target !== null || from === null || !sat || !ready(this)) return blit.apply(this, arguments);
    var gl = this, pic = pictures.get(from);
    if (!pic) {
      pic = gl.getFramebufferAttachmentParameter(gl.READ_FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.FRAMEBUFFER_ATTACHMENT_OBJECT_NAME);
      if (!(pic instanceof WebGLTexture)) return blit.apply(this, arguments);
      pictures.set(from, pic);
    }
    var caps = [3042, 2884, 2929, 2960, 3089].filter(function (c) { return on[c]; });  // blend, cull, depth, stencil, scissor
    var wasProg = get.call(gl, gl.CURRENT_PROGRAM), wasVao = get.call(gl, gl.VERTEX_ARRAY_BINDING);
    if (unit !== 33984) active.call(gl, 33984);
    var wasTex = get.call(gl, gl.TEXTURE_BINDING_2D), wasSampler = get.call(gl, gl.SAMPLER_BINDING);
    caps.forEach(function (c) { disable.call(gl, c); });
    colorMask.call(gl, true, true, true, true);
    viewport.call(gl, 0, 0, gl.canvas.width, gl.canvas.height);
    if (wasSampler) gl.bindSampler(0, null);
    gl.useProgram(prog);
    gl.uniform1f(uSat, sat); gl.uniform1f(uSee, see);
    gl.bindTexture(gl.TEXTURE_2D, pic);
    gl.bindVertexArray(vao);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    gl.bindVertexArray(wasVao);
    gl.bindTexture(gl.TEXTURE_2D, wasTex);
    if (wasSampler) gl.bindSampler(0, wasSampler);
    if (unit !== 33984) active.call(gl, unit);
    gl.useProgram(wasProg);
    viewport.apply(gl, view);
    colorMask.apply(gl, mask);
    caps.forEach(function (c) { enable.call(gl, c); });
  };
  window.__szGrade = function (s, t) { if (!main || bad) return 0; sat = s; see = t; return 1; };
})();
