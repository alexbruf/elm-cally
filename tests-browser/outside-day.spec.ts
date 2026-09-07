import { test, expect } from "@playwright/test";

/**
 * Layer 2 scenario: "moves focus to the selected date when clicking outside
 * of the month" (upstream `calendar-date.test.tsx`). Uses `#weeknum-section`
 * (`showOutsideDays = True`), the only section that renders outside days.
 */

test.beforeEach(async ({ page }) => {
  await page.goto("/");
  await page.waitForSelector("#app");
});

test("clicking an outside day pages the grid and moves focus onto it", async ({ page }) => {
  const section = page.locator("#weeknum-section");
  const monthHeading = page.locator("#weeknum-m0-h");

  const outsideDay = section.locator('[part~="day"][part~="outside"]').first();
  await expect(outsideDay).toBeVisible();

  const label = await outsideDay.getAttribute("aria-label");
  expect(label).not.toBeNull();
  const headingBefore = await monthHeading.innerText();

  await outsideDay.click();

  // the grid paged to the month that day belongs to. The model update (and
  // the `Browser.Dom.focus` command it queues) happens on the next render
  // after the click, so this has to poll rather than read once.
  await expect(monthHeading).not.toHaveText(headingBefore);

  // and real DOM focus followed it there
  await expect
    .poll(() => page.evaluate(() => document.activeElement?.getAttribute("aria-label")))
    .toBe(label);

  const focusedPart = await page.evaluate(() => document.activeElement?.getAttribute("part"));
  expect(focusedPart).not.toContain("outside");
  expect(focusedPart).toContain("selected");

  const focusedTabindex = await page.evaluate(() => document.activeElement?.getAttribute("tabindex"));
  expect(focusedTabindex).toBe("0");
});
