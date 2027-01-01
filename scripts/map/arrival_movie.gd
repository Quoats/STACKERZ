class_name ArrivalMovie

## A phone's island arrivals, played as a film: the camera high over the whole island was the most a phone ever had to
## draw at once - with the island's shaders still being built, it stood still again and again and whole woods popped in
## halfway through. So the flight is recorded ahead (tools/record_arrivals.py -> assets/video/arrive_<map>.mp4) and the
## page plays it over the game, on the phone's own video player: it runs smoothly even while the game's busy
## underneath, which draws what the players will see next and gets its shaders built meanwhile.
## Presentation only: the opening's clock, and the skip, are the game's as ever. No film (not loaded in time, or the
## phone won't play it, as in Low Power Mode): the short glide of _update_camera shows instead.

const JS := """(function(){if(window.__szMv)return;
var M=window.__szMv={name:'',url:'',st:0,box:null,ended:0};
var c=document.getElementById('canvas');
if(c&&document.documentElement.requestFullscreen)c.requestFullscreen=function(o){return document.documentElement.requestFullscreen(o);};
function drop(){if(M.url){URL.revokeObjectURL(M.url);M.url='';}}
M.get=function(n){if(M.name===n&&M.st>=1)return;if(M.box)M.end(0);drop();M.name=n;M.st=1;
 fetch('arrive_'+n+'.mp4').then(function(r){if(!r.ok)throw 0;return r.blob();}).then(function(b){if(M.name!==n)return;
 M.url=URL.createObjectURL(new Blob([b],{type:'video/mp4'}));M.st=2;}).catch(function(){if(M.name===n)M.st=-1;});};
M.play=function(o){if(M.st!==2)return;M.st=3;M.ended=0;
 var b=M.box=document.createElement('div'),h=window.innerHeight/o.h;b.id='stz_arrive';
 b.style.cssText='position:fixed;inset:0;z-index:5;overflow:hidden;pointer-events:none;opacity:0;background:#000;transition:opacity .2s';
 var v=document.createElement('video');v.muted=true;v.playsInline=true;v.setAttribute('playsinline','');v.setAttribute('muted','');
 v.disableRemotePlayback=true;v.src=M.url;v.style.cssText='position:absolute;inset:0;width:100%;height:100%;object-fit:cover';b.appendChild(v);
 function put(css){var d=document.createElement('div');d.style.cssText='position:absolute;'+css;return d;}
 [['top:0','-100%'],['bottom:0','100%']].forEach(function(x){var d=put(x[0]+';left:0;right:0;height:13%;background:rgba(0,0,0,.92)');b.appendChild(d);
  d.animate([{transform:'translateY('+x[1]+')'},{transform:'none'}],{duration:350,easing:'ease-out',fill:'both'});});
 var p=put('left:0;bottom:calc(13% + '+38*h+'px);height:'+132*h+'px;width:calc(62% + '+o.inset*h+'px);background:rgba(158,15,26,.9);border-bottom:'+Math.max(4*h,1)+'px solid #ffd140;box-sizing:border-box');
 function word(src,x,y,s){var i=new Image();i.src=src;i.style.cssText='position:absolute;image-rendering:pixelated;left:'+(x+o.inset)*h+'px;top:'+y*h+'px;height:'+12*s*h+'px';p.appendChild(i);return i;}
 word(o.sub,56,14,2);var big=word(o.big,48,44,5);b.appendChild(p);
 p.animate([{transform:'translateX(-100%)'},{transform:'none'}],{duration:300,delay:450,easing:'cubic-bezier(.3,1.4,.5,1)',fill:'both'});
 big.animate([{transform:'none'},{transform:'translateX('+16*h+'px)'}],{duration:4400,delay:450,fill:'both'});
 if(o.skip){var k=new Image();k.src=o.skip;k.style.cssText='position:absolute;image-rendering:pixelated;opacity:.85;right:max(env(safe-area-inset-right),4vw);bottom:calc(13% + '+46*h+'px);height:'+36*h+'px';b.appendChild(k);}
 var bad=function(){if(M.st===3){M.st=-1;gone(b,v);M.box=null;}};
 v.addEventListener('playing',function(){if(M.st===3){M.st=4;b.style.opacity='1';}});
 v.addEventListener('ended',function(){M.ended=1;});v.addEventListener('error',bad);M.v=v;
 document.body.appendChild(b);var q=v.play();if(q&&q.catch)q.catch(bad);setTimeout(bad,1500);setTimeout(function(){if(M.box===b)M.end(400);},25000);};
function gone(b,v){try{v.pause();v.removeAttribute('src');v.load();}catch(e){}b.remove();}
M.end=function(ms){var b=M.box,v=M.v;if(!b)return;M.box=null;M.v=null;M.st=0;M.name='';b.style.transition='opacity '+ms+'ms';b.style.opacity='0';
 setTimeout(function(){gone(b,v);if(!M.box&&M.st===0)drop();},ms+60);};
})();"""

static var _on := false       # started here, and not over yet
static var _asked := ""
static var _js := false


## Phones only: a computer flies over the island itself.
static func wanted() -> bool:
	return Session.phone_web() and not Session.skip_intros


## A brand-new save, about to see World 1 for the first time. Online, the host's save (a guest's own may be new or not:
## the opening holds everyone still, so it plays on every machine or on none).
static func first_look() -> bool:
	return not Session.seen_maps.has("opening") and Session.progress().is_empty() and Session.map_path == "res://maps/world_1.json"


static func _run(code: String) -> Variant:
	if not _js:
		_js = true
		JavaScriptBridge.eval(JS, true)
	return JavaScriptBridge.eval(code, true)


## The film of the island at `path`, fetched ahead (once; nothing happens off a phone).
static func fetch(path: String) -> void:
	if wanted() and path.begins_with("res://maps/"):
		_asked = path.get_file().get_basename()
		_run("__szMv.get('%s')" % _asked)


## 1 on its way, 2 here, 3 starting, 4 playing, -1 no film, 0 nothing asked for.
static func state() -> int:
	var v: Variant = _run("__szMv.st")
	return int(v) if v != null else 0


static func ready_for(path: String) -> bool:
	return wanted() and _asked == path.get_file().get_basename() and state() == 2


## Starts the film for `path`, its banner as the HUD's (Hud.boss_intro). False: there's none to play.
static func play(path: String, banner: Array, view: Vector2) -> bool:
	if not ready_for(path):
		return false
	_on = true
	var o := {"h": view.y, "inset": Session.safe_insets().x, "big": _word(str(banner[0]), Color.WHITE),
		"sub": _word(str(banner[1]).to_upper(), Color(1.0, 0.85, 0.6)), "skip": _word("TAP: SKIP", Color.WHITE) if TouchPad.active() else ""}
	_run("__szMv.play(%s)" % JSON.stringify(o))
	return true


static func on() -> bool:
	return _on


## Once a frame while it's on: over when the opening is, or when it has run out and everything's in view beneath it.
static func step(opening: bool, all_shown: bool) -> void:
	if not _on:
		return
	var st := state()
	if st < 3:  # (it never got going)
		_on = false
	elif st == 4 and (not opening or (all_shown and int(_run("__szMv.ended")) == 1)):
		stop(400)
	elif not opening:
		stop(0)


static func stop(ms := 0) -> void:
	if _on:
		_on = false
		_run("__szMv.end(%d)" % ms)


## `text` in the HUD's own pixel font, as a picture the page can show: "data:image/png...".
static func _word(text: String, ink: Color) -> String:
	var img := picture(text, ink)
	return "" if img == null else "data:image/png;base64," + Marshalls.raw_to_base64(img.save_png_to_buffer())


static func picture(text: String, ink: Color) -> Image:
	var font := Hud.toast_font() as FontFile
	if font == null or text == "":
		return null
	var size := Vector2i(12, 0)
	var page := font.get_texture_image(0, size, 0)
	if page == null:
		return null
	page = page.duplicate() as Image
	page.convert(Image.FORMAT_RGBA8)
	var up := font.get_cache_ascent(0, 12)
	var out := Image.create_empty(maxi(text.length() * 14, 1), 12, false, Image.FORMAT_RGBA8)
	var x := 1.0
	for i in text.length():
		var g := font.get_glyph_index(12, text.unicode_at(i), 0)
		var uv := font.get_glyph_uv_rect(0, size, g)
		var off := font.get_glyph_offset(0, size, g)
		out.blend_rect(page, Rect2i(uv), Vector2i(roundi(x + off.x), roundi(up + off.y)))
		x += font.get_glyph_advance(0, 12, g).x
	out = out.get_region(Rect2i(0, 0, clampi(ceili(x) + 1, 1, out.get_width()), 12))
	for py in out.get_height():
		for px in out.get_width():
			var c := out.get_pixel(px, py)
			if c.a > 0.0:
				out.set_pixel(px, py, c * ink)
	return out
