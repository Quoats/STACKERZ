// In the browser build's page, on every device (export_beta.py puts it after web_shaders.js: the text that one's list
// is known by is this one's). For each 3D material the engine first builds a version with everything a light can do in
// it - baked lightmaps, area, spot and round lights - and then the one it draws with, with just what's there. The
// first is never drawn with, and it took nine tenths of all the time shaders took to build: about 2.5 s each, 40 or
// so of them on the way into an island, the page standing still for every one. So that one's built without the lights
// (0.1 s): the same names for the engine to look up, and still a picture lit by the sun if it ever were drawn.
// tools/record_shaders.js says if one is ("drawn with").
(function () {
  if (!window.WebGL2RenderingContext) return;
  var OFF = ['LIGHTMAP', 'LIGHT_AREA', 'LIGHT_OMNI', 'LIGHT_SPOT'].map(function (n) { return '#define DISABLE_' + n + '\n'; }).join('');
  var P = WebGL2RenderingContext.prototype, source = P.shaderSource;
  window.__szLean = function (t) {
    var top = t.slice(0, Math.max(0, t.indexOf('precision highp float'))), at = t.indexOf('\n') + 1;
    // (a 3D one, with no word on lightmaps: the engine's own versions always say there are none)
    if (top.indexOf('#define MAX_FORWARD_LIGHTS') < 0 || top.indexOf('#define DISABLE_LIGHTMAP') >= 0 || top.indexOf('#version') !== 0) return t;
    return t.slice(0, at) + OFF + t.slice(at);
  };
  P.shaderSource = function (s, t) { return source.call(this, s, window.__szLean(t)); };
})();
