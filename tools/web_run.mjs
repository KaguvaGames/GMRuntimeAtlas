// Opens a GameMaker HTML5 build in headless Edge and collects its console (Chrome DevTools protocol, Node 22 or newer).
//   node tools/web_run.mjs <folder of index.html> <output folder> [--query autotest=1] [--until TEXT] [--cpu 4] [--software] [--uncapped] [--timeout 300] [--size 1280x720]
// Counts WebGL draw calls per frame: every "MEASURE: window ..." line gets the count of the window before it.
// POST /save?name=... writes a file to the output folder. Ends with code 0 when the --until text was seen.
import { spawn, execFileSync } from "node:child_process";
import http from "node:http";
import fs from "node:fs";
import path from "node:path";

const [root, out, ...rest] = process.argv.slice(2);
const option = (name, fallback) => { const i = rest.indexOf("--" + name); return i < 0 ? fallback : rest[i + 1]; };
const flag = (name) => rest.includes("--" + name);
const until = option("until", "DONE"), cpu = Number(option("cpu", 1)), timeout = Number(option("timeout", 300)) * 1000;
fs.mkdirSync(out, { recursive: true });
const types = { ".html": "text/html", ".js": "application/javascript", ".png": "image/png", ".jpg": "image/jpeg", ".json": "application/json", ".css": "text/css", ".wasm": "application/wasm" };
const server = http.createServer((req, res) => {
  const url = new URL(req.url, "http://localhost");
  if (req.method === "POST" && url.pathname === "/save") {
    const file = fs.createWriteStream(path.join(out, path.basename(url.searchParams.get("name") || "unnamed")));
    req.pipe(file); file.on("finish", () => { res.writeHead(204); res.end(); }); return;
  }
  const file = path.join(root, decodeURIComponent(url.pathname === "/" ? "/index.html" : url.pathname));
  fs.readFile(file, (error, data) => { res.writeHead(error ? 404 : 200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" }); res.end(error ? "" : data); });
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const port = server.address().port;

const profile = fs.mkdtempSync(path.join(path.resolve(out), "edge_"));      // beside the results, not on the system drive
// the browser we started, with its helper programs: they would keep the profile folder locked
const stop = async () => {
  if (process.platform === "win32") { try { execFileSync("taskkill", ["/T", "/F", "/PID", String(edge.pid)], { stdio: "ignore" }); } catch {} } else edge.kill();
};
const clean = async () => { for (let i = 0; i < 20; i++) { try { fs.rmSync(profile, { recursive: true, force: true }); return; } catch { await sleep(1500); } } };
const args = ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--no-first-run", "--mute-audio", "--window-size=1280,720", "--disable-background-timer-throttling", "--disable-renderer-backgrounding"];
if (flag("software")) args.push("--use-angle=swiftshader", "--enable-unsafe-swiftshader");
if (flag("uncapped")) args.push("--disable-gpu-vsync", "--disable-frame-rate-limit");
const start = () => spawn(process.env.EDGE || "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe", [...args, "about:blank"], { stdio: "ignore" });
let edge = start();
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const lines = [];
const began = Date.now();
const log = (text) => { text = ((Date.now() - began) / 1000).toFixed(1) + "s " + text; lines.push(text); console.log(text); };
const finish = async (code) => {
  fs.writeFileSync(path.join(out, "console.txt"), lines.join("\n") + "\n");
  await stop(); server.close();
  await sleep(1500);
  await clean();
  process.exit(code);
};
// a busy computer can need minutes to start a browser, and sometimes it never answers: three tries of 90 s
async function attach() {
  const end = Date.now() + 90000;
  while (Date.now() < end) {
    await sleep(250);
    try {
      const devtools = fs.readFileSync(path.join(profile, "DevToolsActivePort"), "utf8").split("\n")[0];
      const list = await (await fetch(`http://127.0.0.1:${devtools}/json`, { signal: AbortSignal.timeout(10000) })).json();
      const socket = new WebSocket(list.find((t) => t.type === "page").webSocketDebuggerUrl);
      if (await Promise.race([new Promise((r) => { socket.addEventListener("open", () => r(true)); socket.addEventListener("error", () => r(false)); }), sleep(15000)])) return socket;
      socket.close();
    } catch {}
  }
  return null;
}
let ws = null;
for (let i = 0; i < 3 && !ws; i++) {
  if (i) { log("[the browser did not answer, starting it again]"); await stop(); await sleep(2000); fs.rmSync(path.join(profile, "DevToolsActivePort"), { force: true }); edge = start(); }
  ws = await attach();
}
if (!ws) { log("[no browser]"); await stop(); await sleep(1500); await clean(); process.exit(3); }
let shots = Promise.resolve(), id = 0; const pending = new Map();
function send(method, params = {}) { return new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); setTimeout(r, 15000); }); }
ws.addEventListener("message", async (event) => {
  const message = JSON.parse(event.data);
  if (message.id) { pending.get(message.id)?.(message); pending.delete(message.id); return; }
  if (message.method === "Runtime.exceptionThrown") {
    const details = message.params.exceptionDetails, thrown = details.exception;
    log("[exception] " + (thrown?.description || details.text));
    for (const f of details.stackTrace?.callFrames || []) log("[exception]   at " + f.functionName + " " + f.url.split("/").pop() + ":" + f.lineNumber + ":" + f.columnNumber);
    // GameMaker throws objects of its own: their text is in the fields
    if (thrown?.objectId) for (const p of (await send("Runtime.getProperties", { objectId: thrown.objectId, ownProperties: true }))?.result?.result || [])
      if (["string", "number", "object"].includes(p.value?.type)) log("[exception]   " + p.name + " = " + String(p.value.value ?? p.value.description).slice(0, 1500));
  }
  if (message.method !== "Runtime.consoleAPICalled") return;
  const text = message.params.args.map((a) => a.value ?? a.description ?? "").join(" ").trimEnd();
  log(text);
  const shot = text.match(/SHOT (\w+)/);
  if (shot) shots = shots.then(() => send("Page.captureScreenshot", { format: "png" })).then((r) => { if (r?.result?.data) fs.writeFileSync(path.join(out, shot[1] + ".png"), Buffer.from(r.result.data, "base64")); else log("[no picture] " + shot[1]); });
  if (text.includes(until)) { await shots; await sleep(500); finish(text.includes("FAIL") && !text.includes("fail=0") ? 2 : 0); }
});
await send("Runtime.enable"); await send("Page.enable");
await send("Page.addScriptToEvaluateOnNewDocument", { source: `(() => {
  let draws = 0, last = 0, textures = 0;
  for (const type of [window.WebGLRenderingContext, window.WebGL2RenderingContext]) { if (!type) continue;
    for (const name of ["drawArrays", "drawElements"]) { const old = type.prototype[name]; type.prototype[name] = function () { draws++; return old.apply(this, arguments); }; } }
  const raf = window.requestAnimationFrame;
  const frame = () => { last = draws; draws = 0; window.__draws = last; raf(frame); }; raf(frame);
  const write = console.log; console.log = function (...a) { if (String(a[0]).includes("window ")) a.push("(WebGL draw calls in the last frame: " + last + ", since: " + draws + ")"); write.apply(console, a); };
})()` });
const [width, height] = option("size", "1280x720").split("x").map(Number);
await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: 1, mobile: false });
if (cpu > 1) await send("Emulation.setCPUThrottlingRate", { rate: cpu });
setTimeout(() => { log("[timeout]"); finish(1); }, timeout);
await send("Page.navigate", { url: `http://127.0.0.1:${port}/index.html${option("query") ? "?" + option("query") : ""}` });
