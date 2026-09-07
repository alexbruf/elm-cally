#!/usr/bin/env node
// Renders real Cally (from upstream/node_modules/cally) in Playwright/Chromium
// for a fixed set of states (SPEC.md section 6, "Parts parity snapshot"),
// walks each picker's shadow root in document order -- descending into
// <slot> assigned elements and nested shadow roots (calendar-month,
// calendar-select-year, calendar-select-month are light-DOM children with
// their own shadow roots) -- and records every element with a `part`
// attribute as { tag, part, key }, plus a parallel `texts` structure.
//
// Writes upstream/parts-fixture.json.

import { spawnSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import path from "node:path";
import { upstreamDir, upstreamVersion } from "./lib.mjs";
import { startStaticServer } from "../../scripts/serve-static.mjs";
import { walkPicker } from "./parts-walker.mjs";

const OUTPUT_PATH = path.join(upstreamDir, "parts-fixture.json");
const PARTS_PAGE = "/scripts/parts-page.html";

// ---------------------------------------------------------------------------
// State definitions (SPEC.md section 6 table, CLAUDE.md state names).
// All states: locale="en-GB", today="2026-01-15", first-day-of-week=1.
// `viewMonths` maps each rendered <calendar-month offset=N> to the
// year/month it displays -- computed by hand from the state's value/
// focused-date and `months`/pageBy, so the day-key deriver doesn't have to
// re-implement pagination math in the browser.
// ---------------------------------------------------------------------------

const STATES = {
  "date-basic": {
    html: () => `
      <calendar-date id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        value="2026-01-10" min="2026-01-05" max="2026-02-20" show-outside-days show-week-numbers>
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-date>`,
  },
  "date-disallowed-parts": {
    html: () => `
      <calendar-date id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        focused-date="2026-01-15">
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-date>`,
    setup: async (page) => {
      await page.evaluate(() => {
        const picker = document.getElementById("picker");
        picker.isDateDisallowed = (date) => date.getUTCDay() === 0 || date.getUTCDay() === 6;
        picker.getDayParts = (date) =>
          date.toISOString().slice(0, 10) === "2026-01-01" ? "holiday" : "";
      });
      await page.waitForTimeout(200);
    },
  },
  "range-value": {
    html: () => `
      <calendar-range id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        value="2026-01-08/2026-01-12">
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-range>`,
  },
  "range-tentative-hover": {
    html: () => `
      <calendar-range id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1">
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-range>`,
    setup: async (page) => {
      await page.evaluate(() => {
        const picker = document.getElementById("picker");
        const month = picker.querySelector("calendar-month");
        const shadow = month.shadowRoot;
        const dayButton = (label) =>
          [...shadow.querySelectorAll("button")].find((b) => b.getAttribute("aria-label") === label);
        dayButton("20 January").click();
      });
      await page.waitForTimeout(200);
      await page.evaluate(() => {
        const picker = document.getElementById("picker");
        const month = picker.querySelector("calendar-month");
        const shadow = month.shadowRoot;
        const dayButton = (label) =>
          [...shadow.querySelectorAll("button")].find((b) => b.getAttribute("aria-label") === label);
        dayButton("24 January").dispatchEvent(new MouseEvent("mouseover", { bubbles: true }));
      });
      await page.waitForTimeout(200);
    },
  },
  "multi-value": {
    html: () => `
      <calendar-multi id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        value="2026-01-03 2026-01-09">
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-multi>`,
  },
  "date-two-months": {
    html: () => `
      <calendar-date id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        months="2" value="2026-01-31">
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
        <calendar-month offset="1" data-view-year="2026" data-view-month="2"></calendar-month>
      </calendar-date>`,
  },
  "date-with-selects": {
    html: () => `
      <calendar-date id="picker" locale="en-GB" today="2026-01-15" first-day-of-week="1"
        focused-date="2026-01-15">
        <calendar-select-year slot="heading"></calendar-select-year>
        <calendar-select-month slot="heading"></calendar-select-month>
        <calendar-month data-view-year="2026" data-view-month="1"></calendar-month>
      </calendar-date>`,
  },
};

// ---------------------------------------------------------------------------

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

async function captureState(page, stateName, def) {
  await page.evaluate((html) => {
    document.getElementById("root").innerHTML = html;
  }, def.html());

  // let atomico upgrade the custom elements and render.
  await page.waitForTimeout(300);

  if (def.setup) {
    await def.setup(page);
  }

  const result = await page.evaluate(walkPicker, { pickerId: "picker", mode: "cally" });

  return result;
}

async function main() {
  ensureChromium();

  let chromium;
  try {
    ({ chromium } = await import("playwright"));
  } catch (err) {
    console.error("Could not load the `playwright` package:", err.message);
    process.exit(1);
  }

  const version = upstreamVersion();
  const { server, url } = await startStaticServer(upstreamDir, 0);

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

  const output = { cally: version, states: {} };

  try {
    await page.goto(`${url}${PARTS_PAGE}`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => window.__callyReady === true);

    for (const [stateName, def] of Object.entries(STATES)) {
      console.log(`Capturing state: ${stateName}`);
      output.states[stateName] = await captureState(page, stateName, def);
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
