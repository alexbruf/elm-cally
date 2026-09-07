import { test, expect } from "@playwright/test";

/**
 * Layer 2 scenario: tab order. Confirmed against upstream's own test (
 * `calendar-date.test.tsx`, the two-`calendar-month` cases around line 281 /
 * 429 of cally 0.9.2): with `months = 2` there are still only three tab
 * stops before the grid -- previous, next, then a single day -- because the
 * roving `tabindex="0"` is driven by one shared `focused-date`
 * (`useCalendarMonth.ts`: `tabindex: isInMonth && isFocusedDay ? 0 : -1`),
 * so only the one month grid that actually contains the focused date has a
 * tabbable day; the rest of that grid, and every other rendered grid, is
 * `tabindex="-1"` and invisible to `Tab`.
 *
 * Uses the 2-month range picker (`#range2-section`) specifically because it
 * is the section with more than one rendered `calendar-month`, so it is the
 * one that actually exercises "one grid has the tab stop, the other has
 * none" rather than a trivially single-grid picker.
 */

test.beforeEach(async ({ page }) => {
  await page.goto("/");
  await page.waitForSelector("#app");
});

test("previous, next, exactly one day, then Tab leaves the picker", async ({ page }) => {
  const section = page.locator("#range2-section");

  // Exactly one day, across both rendered month grids, holds tabindex="0" --
  // the roving tabindex is per-picker (shared focused date), not per-grid.
  await expect(section.locator('[part~="day"][tabindex="0"]')).toHaveCount(1);

  const prevBtn = page.locator("#range2-previous");
  const nextBtn = page.locator("#range2-next");

  await prevBtn.focus();
  await expect(prevBtn).toBeFocused();

  await page.keyboard.press("Tab");
  await expect(nextBtn).toBeFocused();

  await page.keyboard.press("Tab");
  const rovingDay = section.locator('[part~="day"][tabindex="0"]');
  await expect(rovingDay).toBeFocused();

  // this single day is inside one grid and not the other
  const dayId = await rovingDay.getAttribute("id");
  expect(dayId).toMatch(/^range2-m[01]-\d{4}-\d{2}-\d{2}$/);

  await page.keyboard.press("Tab");
  const stillInsidePicker = await page.evaluate(
    () => document.activeElement?.closest("calendar-range") !== null,
  );
  expect(stillInsidePicker).toBe(false);
});
