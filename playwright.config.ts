import { defineConfig, devices } from "@playwright/test";

/**
 * Layer 2 tests (SPEC.md section 6, "Layer 2: Playwright"): real-browser
 * checks for things elm-test/Test.Html can't see (actual focus, tab order,
 * axe scans), run against the static `example/` app. Chromium only.
 */
export default defineConfig({
  testDir: "tests-browser",
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  reporter: [["list"], ["html", { open: "never" }]],

  use: {
    baseURL: "http://127.0.0.1:4173",
    trace: "on-first-retry",
  },

  projects: [
    {
      name: "chromium",
      use: { ...devices["Desktop Chrome"] },
    },
  ],

  webServer: {
    // Build `example/` (elm make + copy cally.css into example/dist/) before
    // serving it, so `bunx playwright test` is green on its own -- CI and
    // `bun run test:browser` both also run `bun run example:build` first,
    // but this keeps the plain `playwright test` entry point working too.
    command: "bun run example:build && node scripts/serve-static.mjs example 4173",
    // `port` (not `url`) so readiness only requires the TCP port to accept
    // connections, not a 2xx response at `/` -- `example/` may still be a
    // work in progress and serve a 404 there while individual pages exist.
    port: 4173,
    reuseExistingServer: !process.env.CI,
    timeout: 30_000,
  },
});
