// server.mjs: serves this repo cross-origin isolated (threads need it), GGUFs from MODELS_DIR at /models/<name> with
// Range support, and takes the probe page's log lines at POST /log (appended to LOG, one JSON line each), so a
// browser that can't be automated (Safari without remote automation, a phone) still reports what happened.
//   MODELS_DIR=~/models PORT=8090 LOG=/tmp/probe.log node examples/safari-probe/server.mjs
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const MODELS = path.resolve(process.env.MODELS_DIR || path.join(process.env.HOME, "models"));
const PORT = Number(process.env.PORT || 8090);
const LOG = process.env.LOG || "/tmp/probe.log";
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".mjs": "text/javascript", ".wasm": "application/wasm", ".json": "application/json", ".css": "text/css" };
const iso = { "cross-origin-opener-policy": "same-origin", "cross-origin-embedder-policy": "require-corp", "cross-origin-resource-policy": "same-origin", "cache-control": "no-store" };
// resolve inside a base directory only (no ../ escapes)
const inside = (base, rel) => { const p = path.resolve(base, "." + path.posix.normalize("/" + rel)); return p.startsWith(base + path.sep) ? p : null; };
function sendFile(req, res, file) {
  let st;
  try { st = fs.statSync(file); } catch { res.writeHead(404, iso).end("not found"); return; }
  if (!st.isFile()) { res.writeHead(404, iso).end("not found"); return; }
  const type = TYPES[path.extname(file)] || "application/octet-stream";
  const m = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range || "");
  if (m) {
    const start = m[1] ? Number(m[1]) : Math.max(0, st.size - Number(m[2]));
    const end = m[1] && m[2] ? Math.min(Number(m[2]), st.size - 1) : st.size - 1;
    if (start > end || start >= st.size) { res.writeHead(416, { ...iso, "content-range": `bytes */${st.size}` }).end(); return; }
    res.writeHead(206, { ...iso, "content-type": type, "accept-ranges": "bytes", "content-length": end - start + 1, "content-range": `bytes ${start}-${end}/${st.size}` });
    if (req.method === "HEAD") return res.end();
    fs.createReadStream(file, { start, end }).pipe(res);
    return;
  }
  res.writeHead(200, { ...iso, "content-type": type, "accept-ranges": "bytes", "content-length": st.size });
  if (req.method === "HEAD") return res.end();
  fs.createReadStream(file).pipe(res);
}
http.createServer((req, res) => {
  const url = new URL(req.url, "http://x");
  if (req.method === "POST" && url.pathname === "/log") {
    let body = "";
    req.on("data", (c) => { body += c; if (body.length > 1e6) req.destroy(); });
    req.on("end", () => { fs.appendFileSync(LOG, body.trim() + "\n"); res.writeHead(204, iso).end(); });
    return;
  }
  if (url.pathname.startsWith("/models/")) {
    const f = inside(MODELS, decodeURIComponent(url.pathname.slice("/models/".length)));
    return f ? sendFile(req, res, f) : res.writeHead(403, iso).end();
  }
  const f = inside(ROOT, decodeURIComponent(url.pathname === "/" ? "/examples/safari-probe/index.html" : url.pathname));
  return f ? sendFile(req, res, f) : res.writeHead(403, iso).end();
}).listen(PORT, "0.0.0.0", () => console.log(`probe on http://localhost:${PORT}  models ${MODELS}  log ${LOG}`));
