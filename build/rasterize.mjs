// rasterize.mjs:  render SVG files as PNG or JPEG images, with a headless
// Chromium-family browser (Chrome, Edge) driven over the DevTools protocol.
// No packages needed:  Node 22 or later (global fetch and WebSocket).
//
// Usage:
//   node build/rasterize.mjs <browser> <outdir> <png|jpeg> <px-per-unit> <file.svg | @listfile> ...
//
// <px-per-unit>:  pixels per SVG user unit.  The formula SVGs set their
// text at 10 units, so 3 gives text 30 pixels high, sharp on e-ink screens
// of about 250 ppi even when the reading system scales the image down.
// Images are drawn on white (e-ink readers, and JPEG, have no transparency).
//
// Revisions:
//   2026-12-07 : fork : made this script

import { spawn } from 'node:child_process';
import { readFileSync, writeFileSync, mkdtempSync, rmSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, basename } from 'node:path';
import { pathToFileURL } from 'node:url';

const [browser, outdir, format, pxArg, ...args] = process.argv.slice(2);
if (!browser || !outdir || !['png', 'jpeg'].includes(format) || !(Number(pxArg) > 0)) {
  console.error('usage: rasterize.mjs <browser> <outdir> <png|jpeg> <px-per-unit> <svg|@list>...');
  process.exit(2);
}
const pxPerUnit = Number(pxArg);
const files = args.flatMap(a => a.startsWith('@')
  ? readFileSync(a.slice(1), 'utf8').split(/\r?\n/).map(s => s.trim()).filter(Boolean)
  : [a]);
mkdirSync(outdir, { recursive: true });

// The root element's width, height and viewBox.  The formula SVGs are
// drawn at a fixed number of px per user unit (their width and height
// attributes); we render at the size of the viewBox times pxPerUnit.
function svgSize(text) {
  const root = /<(?:svg:)?svg\b[^>]*>/.exec(text)?.[0] ?? '';
  const attr = n => new RegExp(`\\s${n}="([^"]*)"`).exec(root)?.[1];
  const w = parseFloat(attr('width')), h = parseFloat(attr('height'));
  const vb = (attr('viewBox') ?? '').split(/[\s,]+/).map(Number);
  return { w, h, vbw: vb.length === 4 ? vb[2] : w, vbh: vb.length === 4 ? vb[3] : h };
}

const profile = mkdtempSync(join(tmpdir(), 'rasterize-'));
const port = 9300 + Math.floor(Math.random() * 600);
const proc = spawn(browser, ['--headless=new', '--disable-gpu', '--hide-scrollbars',
  '--allow-file-access-from-files', `--remote-debugging-port=${port}`,
  `--user-data-dir=${profile}`, 'about:blank'], { stdio: 'ignore' });

async function browserWsUrl() {
  for (let i = 0; i < 150; i++) {
    try {
      const r = await fetch(`http://127.0.0.1:${port}/json/version`);
      return (await r.json()).webSocketDebuggerUrl;
    } catch { await new Promise(r => setTimeout(r, 200)); }
  }
  throw new Error('the browser did not start (no DevTools endpoint)');
}

const ws = new WebSocket(await browserWsUrl());
await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
let nextId = 1;
const pending = new Map();
const waiters = [];
ws.onmessage = ev => {
  const msg = JSON.parse(ev.data);
  if (msg.id && pending.has(msg.id)) {
    const { res, rej, method } = pending.get(msg.id);
    pending.delete(msg.id);
    msg.error ? rej(new Error(`${method}: ${msg.error.message}`)) : res(msg.result);
  } else if (msg.method) {
    for (const w of waiters.splice(0)) w(msg);
  }
};
function send(method, params = {}, sessionId) {
  const id = nextId++;
  ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
  return new Promise((res, rej) => pending.set(id, { res, rej, method }));
}
function nextEvent(name, sessionId) {
  return new Promise(res => {
    const check = msg => (msg.method === name && msg.sessionId === sessionId)
      ? res(msg) : waiters.push(check);
    waiters.push(check);
  });
}

let failures = 0;
try {
  const { targetId } = await send('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await send('Target.attachToTarget', { targetId, flatten: true });
  await send('Page.enable', {}, sessionId);
  await send('Emulation.setDefaultBackgroundColorOverride',
             { color: { r: 255, g: 255, b: 255, a: 1 } }, sessionId);

  for (const file of files) {
    try {
      const { w, h, vbw, vbh } = svgSize(readFileSync(file, 'utf8'));
      if (!(w > 0 && h > 0)) throw new Error('no width/height on the svg element');
      // Show the document at its own size (CSS px), scaled so that one
      // user unit of the viewBox becomes pxPerUnit device pixels.
      const scale = pxPerUnit * Math.min(vbw / w, vbh / h);
      const width = Math.ceil(w), height = Math.ceil(h);
      await send('Emulation.setDeviceMetricsOverride',
                 { width, height, deviceScaleFactor: scale, mobile: false }, sessionId);
      const loaded = nextEvent('Page.loadEventFired', sessionId);
      await send('Page.navigate', { url: pathToFileURL(file).href }, sessionId);
      await loaded;
      const shot = await send('Page.captureScreenshot', {
        format, ...(format === 'jpeg' ? { quality: 92 } : {}),
        clip: { x: 0, y: 0, width, height, scale: 1 } }, sessionId);
      const ext = format === 'jpeg' ? '.jpg' : '.png';
      writeFileSync(join(outdir, basename(file).replace(/\.svg$/i, '') + ext),
                    Buffer.from(shot.data, 'base64'));
    } catch (e) {
      failures++;
      console.error(`${file}: ${e.message}`);
    }
  }
} finally {
  try { await send('Browser.close'); } catch { /* already gone */ }
  ws.close();
  proc.kill();
  await new Promise(r => setTimeout(r, 500));
  try { rmSync(profile, { recursive: true, force: true }); } catch { /* still locked */ }
}
console.log(`rasterized ${files.length - failures} of ${files.length} files as ${format}`);
process.exit(failures ? 1 : 0);
