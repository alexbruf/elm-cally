# tests-browser

Layer 2 of the test port (SPEC.md section 6): Playwright specs that check
things `elm-test`/`Test.Html` genuinely cannot see, because they need a
real browser -- actual DOM focus, tab order, and computed accessibility
state. Everything else lives in `tests/` (Layer 1).

Runs against the static `example/` app (see `playwright.config.ts` at the
repo root: `webServer` serves `example/` with `scripts/serve-static.mjs`).
Chromium only, in CI and locally.

```sh
bunx playwright test
```

The scenarios below are covered by `focus.spec.ts` (1 and 3), `tab-order.spec.ts`
(2), `outside-day.spec.ts` (4) and `axe.spec.ts` (5).

## The five Layer 2 scenarios

1. **Focus actually lands on the day after arrow keys and after
   `focus { target = Day | Next | Previous }`.** `Test.Html.Event` can
   simulate a `keydown` and assert the `Msg` it produces, but it can't
   assert that the browser's `document.activeElement` moved -- that needs
   a real `page.keyboard.press(...)` and `page.locator(...).evaluate(el =>
   el === document.activeElement)` (or `toBeFocused()`), including after
   `Cmd`s issued via `Browser.Dom.focus` on the stable ids from `Config.id`.

2. **Tab order: previous, next, exactly one day, then out.** Pressing `Tab`
   repeatedly from the previous button lands on the roving `tabindex="0"`
   day exactly once, not once per day cell and, per upstream's own
   `calendar-date.test.tsx` two-month tests, not once per rendered
   `calendar-month` either -- the roving tabindex is driven by one shared
   `focused-date` (`useCalendarMonth.ts`), so with `months = 2` only the one
   grid that contains the focused date has a tabbable day; the other grid's
   days are all `tabindex="-1"` and invisible to `Tab`. `Test.Html` has no
   concept of the browser's actual tab sequence, so this needs a real
   browser to see either way.

3. **"doesn't shift focus when interacting with next/prev buttons"** --
   clicking previous/next must not move focus off the button that was
   clicked (upstream `calendar-date.test.tsx`, focus management describe).
   Needs real focus tracking across a real click.

4. **"moves focus to the selected date when clicking outside of the
   month"** -- clicking an outside day (when `show-outside-days` is on)
   pages the grid and must move real DOM focus onto that day once it
   re-renders in the new page.

5. **axe scan of `example/` with zero violations** -- an accessibility
   audit (`@axe-core/playwright`) of the rendered example app across its
   date/range/multi/2-month/select/RTL states, asserting no violations.
