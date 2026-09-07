import { test, expect, type Page } from "@playwright/test";

/**
 * Layer 2 scenarios 1, 2 and 3 from SPEC.md section 6 / tests-browser/README.md:
 * real DOM focus after keyboard navigation, after `focus { target }`, and
 * that clicking next/previous does not steal focus away from the button.
 *
 * `Test.Html.Event` (Layer 1) can assert the `Msg` a `keydown` produces, but
 * it cannot assert that `document.activeElement` actually moved -- that
 * needs a real browser, which is what these do.
 */

async function goto(page: Page): Promise<void> {
  await page.goto("/");
  await page.waitForSelector("#app");
}

test.beforeEach(async ({ page }) => {
  await goto(page);
});

test.describe("keyboard focus lands on the new day button", () => {
  test("ArrowRight, ArrowDown and PageDown each move real DOM focus", async ({ page }) => {
    const section = page.locator("#single-section");
    const startDay = section.locator('[part~="day"][tabindex="0"]');
    await startDay.focus();
    await expect(startDay).toBeFocused();

    const startLabel = await startDay.getAttribute("aria-label");
    expect(startLabel).not.toBeNull();

    const activeLabel = () => page.evaluate(() => document.activeElement?.getAttribute("aria-label"));

    await page.keyboard.press("ArrowRight");
    // the day that now holds tabindex="0" is the one the browser actually
    // focused; the model update (and the `Browser.Dom.focus` command) lands
    // on the render after the keypress, so this has to poll rather than
    // read once.
    await expect(section.locator('[part~="day"][tabindex="0"]')).toBeFocused();
    await expect.poll(activeLabel).not.toBe(startLabel);
    const afterRight = await activeLabel();

    await page.keyboard.press("ArrowDown");
    await expect(section.locator('[part~="day"][tabindex="0"]')).toBeFocused();
    await expect.poll(activeLabel).not.toBe(afterRight);
    const afterDown = await activeLabel();

    await page.keyboard.press("PageDown");
    await expect(section.locator('[part~="day"][tabindex="0"]')).toBeFocused();
    await expect.poll(activeLabel).not.toBe(afterDown);
  });
});

test.describe("clicking a section's focus buttons", () => {
  test("focus { target = Day } lands on the roving day button", async ({ page }) => {
    const section = page.locator("#single-section");
    await section.getByRole("button", { name: "Focus day" }).click();
    await expect(section.locator('[part~="day"][tabindex="0"]')).toBeFocused();
  });

  test("focus { target = Next } lands on the next button", async ({ page }) => {
    const section = page.locator("#single-section");
    await section.getByRole("button", { name: "Focus next" }).click();
    await expect(page.locator("#single-next")).toBeFocused();
  });

  test("focus { target = Previous } lands on the previous button", async ({ page }) => {
    const section = page.locator("#single-section");
    await section.getByRole("button", { name: "Focus previous" }).click();
    await expect(page.locator("#single-previous")).toBeFocused();
  });
});

test.describe("focus management around paging", () => {
  test("doesn't shift focus when interacting with next/prev buttons", async ({ page }) => {
    const nextBtn = page.locator("#single-next");
    await nextBtn.click();
    await expect(nextBtn).toBeFocused();

    const prevBtn = page.locator("#single-previous");
    await prevBtn.click();
    await expect(prevBtn).toBeFocused();

    // and again, from a keyboard activation rather than a pointer click
    await nextBtn.focus();
    await page.keyboard.press("Enter");
    await expect(nextBtn).toBeFocused();
  });
});
