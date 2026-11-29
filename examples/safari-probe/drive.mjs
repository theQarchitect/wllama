// drive.mjs: open the probe in a Playwright browser and wait for "done" or "fail" in the log.
//   node examples/safari-probe/drive.mjs chrome|webkit "model=...&gpu=999"
// Needs playwright-core (PLAYWRIGHT_DIR points to a node_modules that has it).
import fs from "node:fs";
import { createRequire } from "node:module";
const require = createRequire((process.env.PLAYWRIGHT_DIR || process.cwd()) + "/");
const { chromium, webkit } = require("playwright-core");
const [which = "chrome", query = ""] = process.argv.slice(2);
const LOG = process.env.LOG || "/tmp/probe.log";
const run = `${which}-${Date.now()}`;
// a persistent profile: an ephemeral (incognito-like) one has too little storage quota for a model in OPFS
const dir = `/tmp/probe-profile-${which}`;
const b = which === "webkit" ? await webkit.launchPersistentContext(dir) : await chromium.launchPersistentContext(dir, { channel: "chrome", headless: false, args: ["--enable-unsafe-webgpu"] });
const page = b.pages()[0] || await b.newPage();
await page.goto(`http://localhost:${process.env.PORT || 8090}/?run=${run}&${query}`);
const deadline = Date.now() + Number(process.env.TIMEOUT_MS || 600000);
let lines = [];
while (Date.now() < deadline) {
  await new Promise((r) => setTimeout(r, 2000));
  lines = fs.readFileSync(LOG, "utf8").split("\n").filter(Boolean).map((l) => JSON.parse(l)).filter((l) => l.run === run);
  if (lines.some((l) => l.kind === "done" || l.kind === "fail")) break;
}
for (const l of lines) if (!["debug", "progress"].includes(l.kind)) console.log(l.t, l.kind, typeof l.data === "string" ? l.data.slice(0, 600) : JSON.stringify(l.data));
await b.close();
process.exit(lines.some((l) => l.kind === "done") ? 0 : 1);
