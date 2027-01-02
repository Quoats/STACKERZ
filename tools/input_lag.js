'use strict'; // node tools/input_lag.js RATE - URL: presses Space for tests/input_lag.tscn.
// silent headless Chrome: opens each bench page in turn, CPU slowed down `rate` times, prints BENCH lines
const { spawn, spawnSync } = require('child_process'); const fs=require('fs'),os=require('os'),path=require('path');
const CHROME='C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe'; const rate=+process.argv[2], prof=process.argv[3]; const urls=process.argv.slice(4);
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'stackerz_wb_'));
const c=spawn(CHROME,['--headless=new','--mute-audio','--remote-debugging-port=0','--user-data-dir='+dir,'--no-first-run','--no-default-browser-check','--disable-background-timer-throttling','--disable-renderer-backgrounding','--use-angle=d3d11','--enable-gpu','--ignore-gpu-blocklist','--window-size=1920,1080','about:blank'],{stdio:'ignore'});
function quit(k){spawnSync('taskkill',['/PID',String(c.pid),'/T','/F']);setTimeout(()=>{try{fs.rmSync(dir,{recursive:true,force:true})}catch(e){}process.exit(k)},800);}
setTimeout(()=>{console.log('TIME UP');quit(1)},560000);
(async()=>{let port=0;for(let i=0;i<100&&!port;i++){try{port=+fs.readFileSync(path.join(dir,'DevToolsActivePort'),'utf8').split('\n')[0]}catch(e){}if(!port)await new Promise(r=>setTimeout(r,100))}
const pg=(await(await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find(p=>p.type==='page');const ws=new WebSocket(pg.webSocketDebuggerUrl);await new Promise(r=>ws.addEventListener('open',r));
let id=0;const w=new Map();const send=(m,p={})=>new Promise(r=>{w.set(++id,r);ws.send(JSON.stringify({id,method:m,params:p}))});
ws.addEventListener('message',e=>{const m=JSON.parse(e.data);if(m.id&&w.has(m.id)){w.get(m.id)(m.result);w.delete(m.id);return}
if(m.method==='Runtime.consoleAPICalled'){const t=m.params.args.map(a=>a.value??'').join(' ');if(/BENCH|SCRIPT ERROR|SHADER/.test(t))console.log(t)}});
await send('Runtime.enable');await send('Page.enable');await send('Emulation.setDeviceMetricsOverride',{width:1920,height:1080,deviceScaleFactor:1,mobile:false});await send('Emulation.setFocusEmulationEnabled',{enabled:true});
for(const u of urls){console.log('PAGE',u);await send('Page.navigate',{url:u});await new Promise(r=>setTimeout(r,500));await send('Emulation.setCPUThrottlingRate',{rate});
const val=async e=>(await send('Runtime.evaluate',{expression:e})).result.value;const nap=m=>new Promise(r=>setTimeout(r,m));const key=t=>send('Input.dispatchKeyEvent',{type:t,key:' ',code:'Space',windowsVirtualKeyCode:32,nativeVirtualKeyCode:32,text:t==='keyDown'?' ':undefined});
let go=true;(async()=>{while(go){if(await val('!!window.__press')){await key('keyDown');await nap(90);await key('keyUp');await nap(880+Math.random()*60)}else await nap(200)}})();
for(let i=0;i<1600;i++){const r=await send('Runtime.evaluate',{expression:'!!window.__bench&&window.__bench!=="running"'});if(r.result.value&&i>6)break;await new Promise(r=>setTimeout(r,250))}go=false}
quit(0)})();
