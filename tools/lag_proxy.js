'use strict';
// A bad connection on one PC, for the online tests: a TCP proxy that holds every chunk of bytes,
// in both directions, for LAG ms plus up to JITTER ms more (random), and never reorders them (a
// WebSocket is TCP: a late chunk holds up everything behind it, exactly as on a real phone link).
// Spikes: now and then (SPIKE_EVERY ms on average) one chunk waits SPIKE ms more - a phone's radio
// waking up, a Wi-Fi scan.
//
//   node tools/lag_proxy.js LISTEN_PORT TARGET_PORT [LAG_MS] [JITTER_MS] [SPIKE_MS] [SPIKE_EVERY_MS]
//
// e.g. relay on 47130, the slow machine connects to ws://127.0.0.1:47131/relay:
//   node tools/lag_proxy.js 47131 47130 60 40 250 4000
const net = require('net');

const [listen, target] = [+process.argv[2], +process.argv[3]];
const LAG = +(process.argv[4] || 60);
const JITTER = +(process.argv[5] || 30);
const SPIKE = +(process.argv[6] || 0);
const SPIKE_EVERY = +(process.argv[7] || 0);

function pipe(from, to) {
  const queue = [];  // [when, bytes], in order: one timer drains it, so nothing ever overtakes
  let last = 0;
  let timer = null;
  let closed = false;
  const drain = () => {
    timer = null;
    const now = Date.now();
    while (queue.length && queue[0][0] <= now) {
      const [, buf] = queue.shift();
      if (!to.destroyed) to.write(buf);
    }
    if (queue.length) timer = setTimeout(drain, Math.max(1, queue[0][0] - now));
    else if (closed) to.destroy();
  };
  from.on('data', (buf) => {
    let at = Date.now() + LAG + Math.random() * JITTER;
    if (SPIKE > 0 && SPIKE_EVERY > 0 && Math.random() < 16 / SPIKE_EVERY) at += SPIKE;
    at = Math.max(at, last);
    last = at;
    queue.push([at, buf]);
    if (!timer) timer = setTimeout(drain, Math.max(1, queue[0][0] - Date.now()));
  });
  from.on('close', () => { closed = true; if (!timer) to.destroy(); });
  from.on('error', () => {});
  to.on('error', () => {});
}

net.createServer((client) => {
  const up = net.connect(target, '127.0.0.1');
  client.setNoDelay(true);
  up.setNoDelay(true);
  pipe(client, up);
  pipe(up, client);
}).listen(listen, '127.0.0.1', () => console.log(`lag proxy ${listen} -> ${target}: ${LAG} ms + ${JITTER} jitter, spikes ${SPIKE} ms`));
