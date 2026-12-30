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
