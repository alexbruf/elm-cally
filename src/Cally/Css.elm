module Cally.Css exposing (stylesheet, version)

{-| The package's stylesheet, as a string.

The Elm package registry only distributes `src/`, `elm.json`, `README.md` and
`LICENSE`, so `cally.css` from the repository root cannot reach you through
`elm install`. This module carries the same bytes, so the default look is
available to anything that can put CSS on a page:

    import Cally.Css
    import Html exposing (Html, node, text)

    styles : Html msg
    styles =
        node "style" [] [ text Cally.Css.stylesheet ]

Or write it out at build time, from `elm-review`, a codegen step or a scratch
`Platform.worker` that prints it, and serve it as a real `.css` file.

The stylesheet is plain light-DOM CSS: it targets the element names the pickers
render (`calendar-date`, `calendar-month`, ...) and their `part` attributes,
so it is global and only needs to appear on the page once.

@docs stylesheet, version

-}


{-| The full contents of the package's `cally.css`, byte for byte.

GENERATED from `cally.css` by `scripts/gen-css-module.mjs`. Do not hand-edit
this module; run `bun run css:generate`.

-}
stylesheet : String
stylesheet =
    """/*
 * elm-cally styles: a translation of upstream Cally's shadow-DOM styles
 * (src/utils/styles.ts, src/calendar-base/calendar-base.tsx,
 * src/calendar-month/calendar-month.tsx and
 * src/calendar-year-month/calendar-year-month-base.tsx from cally 0.9.2)
 * into plain light-DOM CSS.
 *
 * Translation rules:
 *   :host                  -> the element name(s) that use this stylesheet
 *   :host::part(x)         -> <element> [part~="x"]
 *   ::part(a b)             -> [part~="a"][part~="b"]
 *   scoped element selectors (table, th, button, .num, .vh) become
 *     descendant selectors of the element name, since there is no shadow
 *     root here to scope them for us.
 *
 * Declaration order and values are kept byte-identical to upstream.
 */

/* === calendar-base (applies to calendar-date, calendar-range, calendar-multi) === */
/* utils/styles.ts: reset */
calendar-date *,
calendar-date *::before,
calendar-date *::after,
calendar-range *,
calendar-range *::before,
calendar-range *::after,
calendar-multi *,
calendar-multi *::before,
calendar-multi *::after {
  box-sizing: border-box;
}

calendar-date button,
calendar-range button,
calendar-multi button {
  padding: 0;
  touch-action: manipulation;
  cursor: pointer;
  user-select: none;
}

/* utils/styles.ts: vh */
calendar-date .vh,
calendar-range .vh,
calendar-multi .vh {
  position: absolute;
  transform: scale(0);
}

/* calendar-base.tsx: styles */
calendar-date,
calendar-range,
calendar-multi {
  display: block;
  inline-size: fit-content;
}

calendar-date [part~="container"],
calendar-range [part~="container"],
calendar-multi [part~="container"] {
  display: flex;
  flex-direction: column;
  gap: 1em;
}

calendar-date [part~="header"],
calendar-range [part~="header"],
calendar-multi [part~="header"] {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

calendar-date [part~="heading"],
calendar-range [part~="heading"],
calendar-multi [part~="heading"] {
  font-weight: bold;
  font-size: 1.25em;
}

calendar-date [part~="button"],
calendar-range [part~="button"],
calendar-multi [part~="button"] {
  display: flex;
  align-items: center;
  justify-content: center;
}

calendar-date [part~="button"][part~="disabled"],
calendar-range [part~="button"][part~="disabled"],
calendar-multi [part~="button"][part~="disabled"] {
  cursor: default;
  opacity: 0.5;
}

/* === calendar-month === */
/* utils/styles.ts: reset */
calendar-month *,
calendar-month *::before,
calendar-month *::after {
  box-sizing: border-box;
}

calendar-month button {
  padding: 0;
  touch-action: manipulation;
  cursor: pointer;
  user-select: none;
}

/* utils/styles.ts: vh */
calendar-month .vh {
  position: absolute;
  transform: scale(0);
}

/* calendar-month.tsx: styles */
calendar-month {
  --color-accent: black;
  --color-text-on-accent: white;

  display: flex;
  flex-direction: column;
  gap: 0.25rem;
  text-align: center;
  inline-size: fit-content;
}

calendar-month table {
  border-collapse: collapse;
  font-size: 0.875rem;
}

calendar-month th {
  inline-size: 2.25rem;
  block-size: 2.25rem;
}

calendar-month td {
  padding-inline: 0;
}

calendar-month .num {
  font-variant-numeric: tabular-nums;
}

calendar-month button {
  color: inherit;
  font-size: inherit;
  background: transparent;
  border: 0;
  block-size: 2.25rem;
  inline-size: 2.25rem;
}

calendar-month button:hover:where(:not(:disabled, [aria-disabled])) {
  background: #0000000d;
}

calendar-month button:is([aria-pressed="true"], :focus-visible) {
  background: var(--color-accent);
  color: var(--color-text-on-accent);
}

calendar-month button:focus-visible {
  outline: 1px solid var(--color-text-on-accent);
  outline-offset: -2px;
}

calendar-month button:disabled,
calendar-month [part~="outside"],
calendar-month [part~="disallowed"] {
  cursor: default;
  opacity: 0.5;
}

/* === calendar-year-month-base (applies to calendar-select-year, calendar-select-month) === */
/* utils/styles.ts: reset */
calendar-select-year *,
calendar-select-year *::before,
calendar-select-year *::after,
calendar-select-month *,
calendar-select-month *::before,
calendar-select-month *::after {
  box-sizing: border-box;
}

calendar-select-year button,
calendar-select-month button {
  padding: 0;
  touch-action: manipulation;
  cursor: pointer;
  user-select: none;
}

/* utils/styles.ts: vh */
calendar-select-year .vh,
calendar-select-month .vh {
  position: absolute;
  transform: scale(0);
}
"""


{-| The package version these styles were generated from, e.g. `"1.1.0"`.

Useful as a cache key when the stylesheet is written to a file by a build step.

-}
version : String
version =
    "1.1.0"
