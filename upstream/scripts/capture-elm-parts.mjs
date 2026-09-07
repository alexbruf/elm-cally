#!/usr/bin/env node
// The elm-cally half of the parts-parity snapshot (SPEC.md section 6,
// CLAUDE.md "Parts parity snapshot"). Compiles tests-browser/parity/Main.elm
// (which renders the same seven states as upstream/scripts/capture-parts.mjs
// -- see its STATES -- using elm-cally's real, public API), serves the repo
// root, loads it in Playwright/Chromium, walks each state's picker with the
// SAME walker (upstream/scripts/parts-walker.mjs) that walks real Cally, and
// writes upstream/parts-elm.json in the exact shape of
// upstream/parts-fixture.json so upstream/scripts/check-parts-parity.mjs can
// diff the two directly.

import { spawnSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import path from "node:path";
import { repoRoot, upstreamDir } from "./lib.mjs";
import { startStaticServer } from "../../scripts/serve-static.mjs";
import { walkPicker } from "./parts-walker.mjs";

const PARITY_DIR = path.join(repoRoot, "tests-browser", "parity");
const ENTRY = path.join(PARITY_DIR, "Main.elm");
const BUNDLE = path.join(PARITY_DIR, "main.js");
const PAGE_PATH = "/tests-browser/parity/index.html";
const OUTPUT_PATH = path.join(upstreamDir, "parts-elm.json");

// Keep this in sync with upstream/scripts/capture-parts.mjs's STATES keys --
// check-parts-parity.mjs fails loudly if the two don't match.
const STATE_NAMES = [
  "date-basic",
  "date-disallowed-parts",
  "range-value",
  "range-tentative-hover",
  "multi-value",
  "date-two-months",
  "date-with-selects",
];

function compileElm() {
  console.log(`Compiling ${path.relative(repoRoot, ENTRY)} -> ${path.relative(repoRoot, BUNDLE)}...`);
  const result = spawnSync("bunx", ["elm", "make", ENTRY, "--output", BUNDLE], {
    cwd: repoRoot,
    stdio: "inherit",
  });
  if (result.status !== 0) {
    throw new Error(`elm make failed for ${ENTRY} (exit code ${result.status})`);
  }
}

function ensureChromium() {
  console.log("Ensuring Playwright Chromium is installed (bunx playwright install chromium)...");
  const install = spawnSync("bunx", ["playwright", "install", "chromium"], { stdio: "inherit" });
  if (install.status !== 0) {
    console.warn("`bunx playwright install chromium` failed; trying install-deps too.");
    const deps = spawnSync("bunx", ["playwright", "install-deps", "chromium"], { stdio: "inherit" });
    if (deps.status !== 0) {
      console.warn(
        "`bunx playwright install-deps chromium` also failed. This usually needs sudo/apt " +
          "access this environment may not have. Continuing anyway in case Chromium is already usable."
      );
    }
  }
}

async function main() {
  compileElm();
  ensureChromium();

  let chromium;
  try {
    ({ chromium } = await import("playwright"));
  } catch (err) {
    console.error("Could not load the `playwright` package:", err.message);
    process.exit(1);
  }

  const { server, url } = await startStaticServer(repoRoot, 0);

  let browser;
  try {
    browser = await chromium.launch();
  } catch (err) {
    console.error(
      "Chromium failed to launch in this environment. If this is a missing-system-deps error, " +
        "run `bunx playwright install-deps chromium` (may require sudo) and retry.\n" +
        `Original error: ${err.message}`
    );
    server.close();
    process.exit(1);
  }

  const page = await browser.newPage();
  page.on("pageerror", (err) => console.error("Page error:", err.message));

  const output = { source: "elm-cally", states: {} };

  try {
    await page.goto(`${url}${PAGE_PATH}`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => window.__elmReady === true);

    for (const stateName of STATE_NAMES) {
      console.log(`Capturing state: ${stateName}`);
      output.states[stateName] = await page.evaluate(walkPicker, { pickerId: stateName, mode: "elm" });
    }
  } finally {
    await browser.close();
    server.close();
  }

  writeFileSync(OUTPUT_PATH, JSON.stringify(output, null, 2) + "\n");
  console.log(`Wrote ${OUTPUT_PATH} with ${Object.keys(output.states).length} states.`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
