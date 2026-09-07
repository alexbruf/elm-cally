# elm-cally

Pure-Elm port of [Cally](https://github.com/WickyNilliams/cally) (`alexbruf/elm-cally`). No JS, no ports, no `Intl`, no shadow DOM. `SPEC.md` is the brief; this file is the working contract. Where the two disagree, this file wins and the deviation is listed under "Spec deviations".

## Commands

```sh
bun install                      # root dev tooling (elm-test, elm-review, elm-format, playwright)
cd upstream && npm ci            # pins cally (Dependabot owns this dir; npm, not bun, so the lockfile stays npm-shaped)
node upstream/scripts/fetch-upstream-src.mjs   # clones cally source at the pinned tag into upstream/.cache/cally-<ver>/
bunx elm make src/Cally/Date.elm --output=/dev/null
bunx elm-test
bunx elm-review
bunx elm-format --validate src tests example/src
bunx elm make --docs=docs.json
bun run css:generate                            # cally.css -> src/Cally/Css.elm (COMMITTED, generated)
bun run css:check                               # fails if src/Cally/Css.elm is stale
node upstream/scripts/list-upstream-tests.mjs  # prints every upstream "describe > it" title
node upstream/scripts/generate-ported-tests.mjs  # regenerates upstream/ported-tests.json from tests/
node upstream/scripts/check-coverage.mjs        # fails if any upstream title is unmapped
bun run parts:capture                           # real Cally in Playwright -> upstream/parts-fixture.json + tests/Tests/PartsFixture.elm
bun run parts:capture-elm && bun run parts:check   # elm-cally in Playwright -> upstream/parts-elm.json, then token-level diff
bunx playwright test                            # tests-browser/, builds and serves example/ itself
bun run ci                                      # the whole chain above except playwright test
gh aw compile --strict .github/workflows/cally-bump.md   # regenerate the .lock.yml after editing the .md
```

Use `bun`/`bunx`, never `npm`/`npx`, except inside `upstream/` which is Dependabot's npm project.

## Upstream facts (verified against cally 0.9.2 source, not the spec)

- The npm tarball ships only `dist/`. Source and tests come from the git tag `v<version>` cloned into `upstream/.cache/cally-<version>/` (gitignored). Every script reads from there, never from `node_modules/cally/src`.
- 120 `it` cases in 6 test files. There is no `calendar-heading` component or test upstream. The heading is a `<slot part="heading">` on the base with Intl `formatRange` output.
- No `pagechange` event upstream. `onPageChange` is an elm-cally addition.
- Events upstream: `change`, `focusday` (Date), `rangestart`, `rangeend` (Date), and internal bubbling `selectday`/`focusday`/`hoverday` from month to picker.
- 0.9.1 -> 0.9.2 changed exactly two things in `src/`: `day-N` part uses `getUTCDay()` instead of `getDay()`, and `getWeekNumber` uses UTC setters. Both are "local timezone leaked into date math" bugs. Tests were added in `calendar-month.test.tsx` under `week numbers` and elsewhere.
- Parts that exist upstream (verbatim token order):
  - base: `container`, `header`, `button previous`, `button previous disabled`, `button next`, `button next disabled`, `heading`, `months`
  - month: `heading`, `table`, `col-weeknumber`, `col-1`..`col-7`, `tr head`, `th weeknumber`, `th day day-N`, `tr week`, `td`, day button `button day day-N <selected|outside> <disallowed> <today> <getDayParts> <range-start> <range-end> <range-inner>`
  - selects: `label`, `select`, `option`
- Day part string is built with template literals and is NOT whitespace-normalised upstream: `button day day-3  today ` style double spaces exist. The parity fixture compares `part` after collapsing runs of whitespace and trimming on both sides, so we emit clean single-spaced tokens in the same order.
- Day `aria-label` is Intl `{ month: "long", day: "numeric" }` in the picker locale. en-GB gives `5 January`, en-US gives `January 5`. Tests select days by this label.
- Weekday headers: `<span class="vh">` long name plus `<span aria-hidden="true">` narrow/short name. Month heading is `{ month: "long" }` only (no year). Picker visually-hidden live heading is `{ year: "numeric", month: "long" }` formatRange; the visible default heading is `{ year: "numeric" }` formatRange. Get the exact en-GB/en-US strings from node's ICU (`new Intl.DateTimeFormat("en-GB", {...}).formatRange(a, b)`), do not guess the dash or spacing.
- `today` upstream defaults to local-time now; here it is a required `Config` field.
- Keyboard RTL flip upstream uses `:dir(ltr)` at runtime; here it uses `Locale.dir`.

## Package layout

```
elm.json                       package alexbruf/elm-cally, elm 0.19.1
src/Cally/Date.elm             single-date picker      (element calendar-date)
src/Cally/Range.elm            range picker            (element calendar-range)
src/Cally/Multi.elm            multi-date picker       (element calendar-multi)
src/Cally/Month.elm            month grid              (element calendar-month)
src/Cally/SelectYear.elm       year <select>           (element calendar-select-year)
src/Cally/SelectMonth.elm      month <select>          (element calendar-select-month)
src/Cally/Heading.elm          heading formatter/view  (element calendar-heading, elm-cally only)
src/Cally/Context.elm          Context record the pickers build and children read
src/Cally/Locale.elm           Locale record, enGB, enUS, and the format enums
src/Cally/Internal/Calendar.elm date math
src/Cally/Internal/Page.elm    pagination
src/Cally/Internal/Value.elm   value string parse/format
src/Cally/Internal/Base.elm    shared picker plumbing (base view, focus ids, shared update helpers)
cally.css                      upstream styles.ts translated: :host -> element name, ::part(x) -> [part~="x"]
src/Cally/Css.elm              GENERATED from cally.css by scripts/gen-css-module.mjs. Never hand-edit
scripts/gen-css-module.mjs     cally.css + elm.json version -> src/Cally/Css.elm; --check fails when stale
tests/Tests/*.elm              elm-test, upstream titles verbatim
tests-browser/                 Playwright (Chromium), runs against example/
example/                       demo app, Playwright fixture, served statically
upstream/                      package.json (Dependabot), scripts/, ported-tests.json, parts-fixture.json
docs/migrate-css.md            ::part() -> [part~=] rewrite regex
.github/                       dependabot.yml, workflows/ci.yml, workflows/cally-bump.md (+ .lock.yml)
```

Exposed modules: `Cally.Date`, `Cally.Range`, `Cally.Multi`, `Cally.Month`, `Cally.SelectYear`, `Cally.SelectMonth`, `Cally.Heading`, `Cally.Context`, `Cally.Locale`, `Cally.Css`. `Cally.Internal.*` stay unexposed; tests import them directly.

Dependencies: `elm/core`, `elm/html`, `elm/json`, `elm/browser`, `elm/time`, `justinmimbs/date`. Test: `elm-explorations/test`. Nothing else.

## API contract

All three pickers share this shape. `Date` below is `justinmimbs/date`'s `Date`.

```elm
-- Cally.Locale
type Dir = Ltr | Rtl
type MonthFormat = MonthLong | MonthShort | MonthNarrow | MonthNumeric | MonthTwoDigit
type WeekdayFormat = WeekdayLong | WeekdayShort | WeekdayNarrow
type YearFormat = YearNumeric | YearTwoDigit
type alias HeadingFormat = { year : Maybe YearFormat, month : Maybe MonthFormat }
type alias YearMonth = { year : Int, month : Time.Month }
type alias Locale =
    { dir : Dir
    , firstDayOfWeek : Time.Weekday
    , monthName : MonthFormat -> Time.Month -> String
    , weekdayName : WeekdayFormat -> Time.Weekday -> String
    , dayLabel : Date -> String                                   -- "5 January" / "January 5"
    , yearMonth : HeadingFormat -> YearMonth -> String            -- "January 2026", "2026"
    , yearMonthRange : HeadingFormat -> YearMonth -> YearMonth -> String  -- "January – February 2026"
    , weekLabel : String                                          -- "Week"
    , previousLabel : String                                      -- "Previous"
    , nextLabel : String                                          -- "Next"
    , yearLabel : String                                          -- "Year"
    , monthLabel : String                                         -- "Month"
    }
enGB : Locale   -- Monday first
enUS : Locale   -- Sunday first

-- Cally.Context (transparent record, no opaque types)
type Selection = SelectedDate (Maybe Date) | SelectedRange (Maybe ( Date, Date )) | SelectedMulti (List Date)
type alias Page = { start : YearMonth, end : YearMonth }
type alias Context msg =
    { id : String, selection : Selection, today : Date, locale : Locale
    , min : Maybe Date, max : Maybe Date, firstDayOfWeek : Time.Weekday
    , isDateDisallowed : Date -> Bool, getDayParts : Date -> List String
    , page : Page, focusedDate : Date
    , showOutsideDays : Bool, showWeekNumbers : Bool, formatWeekday : WeekdayFormat
    , onSelectDay : Date -> msg, onFocusDay : Date -> msg, onHoverDay : Date -> msg }

-- Cally.Date (Range and Multi identical except Value and the extra callbacks)
type alias Value = Maybe Date                    -- Range: Maybe ( Date, Date ); Multi: List Date
type Msg                                         -- opaque per module
type alias Model = { focusedDate : Date, page : Page }   -- Range adds tentative : Maybe Date, hovered : Maybe Date
type PageBy = Months | Single
type FocusTarget = Day | Next | Previous
type alias Config msg =
    { id : String                                -- prefix for stable DOM ids used by focus
    , today : Date
    , locale : Locale
    , min : Maybe Date, max : Maybe Date
    , months : Int                               -- default 1
    , pageBy : PageBy                            -- default Months
    , firstDayOfWeek : Time.Weekday              -- default Mon (from locale in defaultConfig)
    , formatWeekday : WeekdayFormat              -- default WeekdayNarrow
    , showOutsideDays : Bool
    , showWeekNumbers : Bool
    , isDateDisallowed : Date -> Bool
    , getDayParts : Date -> List String
    , previous : Html msg                        -- default text "Previous"
    , next : Html msg                            -- default text "Next"
    , heading : Maybe (Context msg -> Html msg)  -- replaces the default heading; gets Context so SelectYear/SelectMonth can live here
    , toMsg : Msg -> msg
    , onChange : Value -> msg
    , onFocusDay : Maybe (Date -> msg)
    , onPageChange : Maybe (( Date, Date ) -> msg)   -- first day of page.start, last day of page.end
    -- Range only:
    , onRangeStart : Maybe (Date -> msg), onRangeEnd : Maybe (Date -> msg)
    }
defaultConfig : { id : String, today : Date, locale : Locale, toMsg : Msg -> msg, onChange : Value -> msg } -> Config msg
init : Config msg -> Value -> Model
focusDate : Config msg -> Date -> Model -> Model          -- the "focused-date" prop; clamps and pages
update : Config msg -> Value -> Msg -> Model -> ( Model, Cmd msg )
view : Config msg -> Value -> Model -> List (Context msg -> Html msg) -> Html msg
focus : Config msg -> Model -> FocusTarget -> Cmd msg    -- Browser.Dom.focus on the stable ids
context : Config msg -> Value -> Model -> Context msg     -- what view passes to children; exposed for tests
previous, next : Msg                                     -- so consumers/tests can drive paging
updateWith : Config msg -> Value -> Msg -> Model -> { model : Model, events : List msg, focus : Maybe FocusTarget }
                                                         -- pure core of update; tests use it, update wraps it in Cmds

-- Cally.Month
view : { offset : Int } -> Context msg -> Html msg

-- Cally.SelectYear / Cally.SelectMonth
view : { maxYears : Int } -> Context msg -> Html msg      -- SelectYear, default 20
view : { formatMonth : MonthFormat } -> Context msg -> Html msg   -- SelectMonth, default MonthLong

-- Cally.Heading
view : HeadingFormat -> Context msg -> Html msg          -- <calendar-heading part="heading">text</calendar-heading>
format : HeadingFormat -> Locale -> Page -> String

-- Cally.Css (GENERATED from cally.css; no hand-edits)
stylesheet : String    -- the full contents of cally.css, byte for byte
version : String       -- the elm.json version it was generated from, e.g. "1.1.0"
```

Consumers write:

```elm
Cally.Date.view config value model
    [ Cally.Month.view { offset = 0 }
    , Cally.Month.view { offset = 1 }
    ]
```

Children are functions of `Context` so they can be placed in any DOM order, which is how upstream's light-DOM slotting works. A plain `Html msg` child is `always someHtml`.

## Shipping the stylesheet (`Cally.Css`, since 1.1.0)

- The Elm registry publishes only `src/`, `elm.json`, `README.md` and `LICENSE`. `cally.css` at the repo root therefore never reaches a consumer through `elm install`, which is why `Cally.Css.stylesheet` exists: the same bytes as an Elm `String`, for a `<style>` node or a build step.
- `cally.css` stays the source of truth. `scripts/gen-css-module.mjs` renders it into `src/Cally/Css.elm`; the module is committed and `bun run css:check` (first step of `bun run ci`, and a CI step of its own) fails when the two drift. Never hand-edit `src/Cally/Css.elm`.
- Escaping into the `"""..."""` literal: every `\` becomes `\\`; a `"` is escaped only when it is the 2nd-or-later quote of a run or the final character, so no raw `""` (hence no `"""`) can occur while `[part~="day"]` stays readable. Decoding is the plain left-to-right inverse (`\\` -> `\`, `\"` -> `"`); elm-daisyui's `tools/gen-cally-css.js` relies on exactly that.
- `Cally.Css.version` comes from `elm.json`, so `elm bump` makes the module stale on purpose: bump first, then `bun run css:generate`, then commit both.

## DOM ids (for focus)

- prev/next buttons: `<id>-previous`, `<id>-next`
- day button: `<id>-m<offset>-<yyyy-mm-dd>`; `Day` focus resolves offset as months between `page.start` and `focusedDate`
- live heading: `<id>-h`; month heading: `<id>-m<offset>-h`; select: `<id>-select-year` / `<id>-select-month` with matching `<label for>`

These ids are additions to upstream markup; the parity fixture ignores ids.

## Behaviour rules (port these exactly, see `upstream/.cache/cally-0.9.2/src`)

- `useCalendarBase.ts` pagination: `createPage` snaps to January when `months == 12`; `step = 1` for `Single` else `months`; focus leaving the page moves by `-step` for diff -1, `+step` for diff == months, else `floor(diff / months) * months`; page change that no longer contains focus shifts focus by the month diff. Previous is disabled when the page contains `min`, next when it contains `max`.
- `focusedDate` is always `clamp (given or value-derived or today) min max`.
- `useCalendarMonth.ts`: keyboard table, `focusDay` clamps to min/max then emits `onFocusDay`; click emits `onSelectDay` unless disallowed, then always `onFocusDay`; mouseover emits `onHoverDay` unless disallowed or disabled. Day button attributes: `part`, `tabindex` (0 iff in-month and focused), `disabled` iff outside min/max, `aria-disabled="true"` iff disallowed, `aria-pressed` iff in-month and selected (attribute present with "true"/"false" like upstream's boolean prop rendering; check the fixture), `aria-current="date"` iff today, `aria-label` from `locale.dayLabel`.
- Range: `range = tentative ? sort(tentative, hovered ?? tentative) : value`; keyboard focus also sets `hovered`; second click sorts, sets value, clears tentative, emits `onRangeEnd` then `onChange`.
- Multi: toggle; append on add, remove by index.
- After any focus-day message the picker returns `focus config model Day` as the Cmd (upstream's `setTimeout(focus)`).
- `Cally.Internal.Value`: `YYYY-MM-DD` strict regex `^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[0-1])$`, range `start/end` (both must parse or the whole thing is `Nothing`), multi whitespace-separated with bad tokens dropped.
- Date arithmetic: `add months`/`add years` clamp the day to the end of the target month (31 Mar + 1 month = 30 Apr). `justinmimbs/date`'s `Date.add` already does this; verify with the ported `temporal.test.ts` cases.
- Week number: ISO 8601, port `getWeekNumber` arithmetic; `justinmimbs/date` has `Date.weekNumber`, use it only if the ported tests pass.

## Test conventions

- Test modules mirror upstream files: `Tests/CalendarTest.elm` + `Tests/ValueTest.elm` (temporal.test.ts), `Tests/MonthTest.elm`, `Tests/DateTest.elm`, `Tests/RangeTest.elm`, `Tests/MultiTest.elm`, `Tests/SelectTest.elm`, `Tests/PartsParityTest.elm`.
- `describe` and `test` strings are the upstream `describe`/`it` titles verbatim, nested identically, so `generate-ported-tests.mjs` can derive `CalendarDate > mouse interaction > <it title>` paths by parsing the Elm source.
- A skipped upstream case is recorded as a comment in the matching module, one per line, exactly: `-- SKIP "<describe > describe > it title>" reason: <reason>` where reason is one of `tests atomico/web-component mechanics` or `tests Intl output not reproduced`. The generator turns these into `{ "skip": "<reason>" }` entries. Never use `Test.skip`.
- `tests/Tests/Helpers.elm` holds the harness: render helpers, `clickDay label`, `keyDown key { shift }`, `stepMsgs` (fold a list of Msgs through `update`), `focusedDateOf`, selectors mirroring `utils/test.ts` (`button[aria-label="..."]`, `[part~="next"]`, `[aria-pressed="true"]`, `[tabindex="0"]`).
- Every `it` in upstream ports unless it genuinely needs atomico or a browser. Browser-only ones go to `tests-browser/` AND get a `SKIP` comment with reason `tests atomico/web-component mechanics`.
- Locale for ported tests is `Locale.enGB` with `today = 2026-01-15` unless the upstream test fixes something else.

## Status (2026-09-07)

- 1.1.0 adds one exposed module, `Cally.Css` (minor bump confirmed by `elm bump`). Not published yet; `elm publish` is the human's call.
- 120/120 upstream titles mapped: 116 ported, 4 skipped (3 `tests Intl output not reproduced` for de/fr locales, 1 pair of `is defined` atomico checks). elm-test 489 cases, Playwright 8 specs, parity 7 states, all green.
- Not done locally: the synthetic 0.9.1 -> 0.9.2 Dependabot bump run of `cally-bump.md` (needs GitHub Actions plus the two Dependabot secrets from SPEC.md section 7). `elm publish` has no dry run; `elm make --docs` passing is the local proxy.
- `cally.css` is byte-faithful to upstream, so it carries upstream's WCAG contrast failure on muted days (`opacity: 0.5`). `example/index.html` overrides that with `#6e6e6e` so the axe scan is clean. Do not "fix" it in `cally.css`.

## Gotchas the generators care about

- `generate-ported-tests.mjs` needs `describe "title"` followed by `[` with only whitespace between; elm-format moves a comment placed there to exactly the spot that breaks parsing. Put `-- SKIP` lines between list items.
- Two documented parity exceptions live in `check-parts-parity.mjs` and `PartsParityTest.elm`: the custom-heading state has no inert default heading text in light DOM, and Chromium's ICU uses plain spaces around the range en dash where node's ICU (which `Locale.enGB` copies) uses U+2009 thin spaces.
- gh-aw's `CTR-006` rejects `${{ }}` inside `run:`; put expressions in `env:` and reference the shell variable.

## Decisions on SPEC.md section 10 (taken 2026-09-07)

- `Cally.Month` is public and stays the only way to place month grids: picker `view` takes children of type `Context msg -> Html msg`, so consumers wrap grids in any DOM they like. This is what makes the upstream "allows arbitrary DOM structure" tests (ported in DateTest, RangeTest, MultiTest) pass. Do not add an auto-rendering `months` mode; two ways to render grids would double the parity surface.
- No `elm-ui` variant. The theming contract is the `part` attribute and `cally.css`; an elm-ui view could not carry it. Consumers who use elm-ui embed the `Html` with `Element.html`.
- Package name is `alexbruf/elm-cally` because the GitHub repo is `alexbruf/elm-cally` and Elm requires the two to match for `elm publish`. The spec's `viewengine/elm-cally` needs a `viewengine` GitHub org that does not exist.
- Synthetic bump proof runs on branch `synthetic/cally-0.9.1` (pinned 0.9.1, two week-number tests removed) via a second, temporary `target-branch` entry in `.github/dependabot.yml`. `main` stays at 0.9.2 with all 120 titles.

## Spec deviations

- 120 upstream cases in 6 files, not 133 in 7. `calendar-heading.test.tsx` does not exist; `Cally.Heading` exists as a formatter and is not rendered by the pickers by default, so parity holds.
- `heading` config is `Maybe (Context msg -> Html msg)`, not `Maybe (Html msg)`, so selects can be slotted there.
- `onFocusDay`, `onPageChange`, `onRangeStart`, `onRangeEnd` are `Maybe`.
- `Locale` gains `firstDayOfWeek`, `previousLabel`, `nextLabel`, `yearLabel`, `monthLabel`.
- Upstream source is fetched by tag into `upstream/.cache/`, not read from `node_modules`.
- `.github/workflows/cally-bump.md` is committed here directly (the human gate in the spec).
- The 0.9.2 fix is to the `day-N` part, not `col-N`.

## Style

- elm-format everything. elm-review with `jfmengels` standard config must be clean.
- No `Debug`. No `Html.Attributes.attribute "part"` sprinkled ad hoc: build parts with a `parts : List String -> Attribute msg` helper that drops empty tokens and keeps order.
- Every exposed function has a doc comment; `elm make --docs=docs.json` must succeed.
- Keep files small; mirror upstream file boundaries.
