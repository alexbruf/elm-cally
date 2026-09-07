import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

/**
 * Layer 2 scenario: axe scan of `example/` with zero violations (SPEC.md
 * section 6). Covers every section on the page in its default render --
 * date, range, multi, 2-month range, week numbers/outside days, select
 * year/month heading, and RTL Arabic -- since they're all rendered at once
 * on the demo page.
 */

test("example page has no detectable accessibility violations", async ({ page }) => {
  await page.goto("/");
  await page.waitForSelector("#app");

  const results = await new AxeBuilder({ page }).analyze();

  expect(results.violations, JSON.stringify(results.violations, null, 2)).toEqual([]);
});
