#!/usr/bin/env node
// shoot.mjs BASE_URL [PATH…] [--fail-api] [--storage state.json] [--out DIR]
// Full-page screenshots at 375/768/1440 px using the PROJECT's playwright install.
import { createRequire } from "node:module";
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";

const args = process.argv.slice(2);
const flag = (n) => { const i = args.indexOf(n); if (i < 0) return null; const v = args[i + 1]; args.splice(i, 2); return v; };
const failApi = args.includes("--fail-api"); if (failApi) args.splice(args.indexOf("--fail-api"), 1);
const storage = flag("--storage");
const stamp = new Date().toISOString().replace(/[:.]/g, "-");
const out = resolve(flag("--out") ?? join(".voidforge", "ux", stamp));
const [base, ...pathsIn] = args;
if (!base) { console.error("usage: shoot.mjs BASE_URL [PATH…] [--fail-api] [--storage FILE] [--out DIR]"); process.exit(2); }
const paths = pathsIn.length ? pathsIn : ["/"];

let chromium;
try { ({ chromium } = createRequire(join(process.cwd(), "noop.js"))("playwright")); }
catch { console.error("playwright not found in this project. Install: npm i -D playwright && npx playwright install chromium"); process.exit(2); }

const widths = [[375, 812, "mobile"], [768, 1024, "tablet"], [1440, 900, "desktop"]];
mkdirSync(out, { recursive: true });
const browser = await chromium.launch();
const runs = failApi ? [false, true] : [false];
for (const forced of runs) {
  for (const [w, h, label] of widths) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h }, ...(storage ? { storageState: storage } : {}) });
    const page = await ctx.newPage();
    const problems = [];
    page.on("console", (m) => { if (m.type() === "error") problems.push(`console: ${m.text().slice(0, 200)}`); });
    page.on("requestfailed", (r) => problems.push(`failed: ${r.url()} ${r.failure()?.errorText ?? ""}`));
    page.on("response", (r) => { if (r.status() >= 500 && !forced) problems.push(`HTTP ${r.status()}: ${r.url()}`); });
    if (forced) await page.route(/\/api\//, (route) => route.fulfill({ status: 500, contentType: "application/json", body: '{"error":"forced by voidforge ux"}' }));
    for (const p of paths) {
      const name = `${(p.replace(/[^a-z0-9]+/gi, "_").replace(/^_|_$/g, "") || "root")}-${label}${forced ? "-api500" : ""}.png`;
      const file = join(out, name);
      try {
        await page.goto(new URL(p, base).toString(), { waitUntil: "networkidle", timeout: 30000 });
        await page.screenshot({ path: file, fullPage: true });
        console.log(`shot  ${file}`);
      } catch (e) { console.log(`error ${p} @${label}: ${String(e.message).split("\n")[0]}`); }
    }
    for (const pr of [...new Set(problems)].slice(0, 30)) console.log(`  ${label}${forced ? " (api500)" : ""} ${pr}`);
    await ctx.close();
  }
}
await browser.close();
console.log(`\nRead every PNG in ${out}`);
