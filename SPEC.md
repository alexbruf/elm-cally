# Agent brief: `elm-cally`, a pure-Elm port of Cally

Source verified against `WickyNilliams/cally` `main` at `0.9.2` (2026-02-05). Re-verify against the version pinned in `upstream/package.json` when you start.

## 1. Goal

Port Cally (calendar components, ~1,500 lines of TSX, one dependency) to a pure Elm package. No web components, no shadow DOM, no ports, no JS. Cally's test suite is the specification: every upstream `it` case is either ported or explicitly skipped with a reason, and that mapping is enforced in CI.

Upstream stays pinned as a devDependency purely so Dependabot bumps trigger an agent that ports new tests and features.

## 2. Repo layout

```
elm-cally/
  elm.json                          package: alexbruf/elm-cally
  src/
    Cally/Date.elm                  single-date picker
    Cally/Range.elm                 range picker
    Cally/Multi.elm                 multi-date picker
    Cally/Month.elm                 one month grid (shared by the three)
    Cally/Heading.elm               heading formatter
    Cally/SelectYear.elm
    Cally/SelectMonth.elm
    Cally/Locale.elm                Locale record + enGB, enUS
    Cally/Internal/Calendar.elm     date math (startOfWeek, viewOfMonth, weekNumber, clamp)
    Cally/Internal/Page.elm         pagination logic
    Cally/Internal/Value.elm        value string parse/format (for form fields)
  tests/                            elm-test
  tests-browser/                    Playwright, small
  example/                          demo app, also the Playwright fixture
  upstream/
    package.json                    pins `cally` (Dependabot target); nothing else
    ported-tests.json               upstream test title -> Elm test or skip reason
    scripts/list-upstream-tests.mjs extracts `describe`/`it` titles from node_modules/cally/src
    scripts/check-coverage.mjs      fails if any upstream title is unmapped
  .github/
    dependabot.yml
    workflows/ci.yml
    workflows/cally-bump.md         gh-aw agentic workflow
```

Dependencies: `elm/core`, `elm/html`, `elm/json`, `elm/browser` (for `Browser.Dom.focus`), `elm/time`, `justinmimbs/date`. Dev: `elm-test`, `elm-review` (`jfmengels` standard config), `elm-explorations/test`.

## 3. Behaviour to port (verified from source)

### Shared picker options (Cally `calendar-base` props)

| Cally | Elm `Config` field | Notes |
|---|---|---|
| `value` | owned by the consumer, passed in | `Maybe Date`, `Maybe (Date, Date)`, `List Date` |
| `min`, `max` | `Maybe Date` | `focusedDate` is clamped; days outside are `disabled`; prev/next buttons disable when the page contains min/max (`usePagination`) |
| `today` | `Date` | required, consumer gets it from `Time.now` + `Time.here` (Cally uses local timezone, not UTC) |
| `focused-date` | in `Model` | defaults to value (range: start, multi: first), else `today`; clamped to min/max |
| `locale` | `Locale` | see section 5 |
| `months` | `Int`, default 1 | |
| `first-day-of-week` | `Time.Weekday`, default Mon | |
| `page-by` | `PageBy = Months \| Single`, default `Months` | |
| `format-weekday` | `Narrow \| Short`, default `Narrow` | |
| `show-outside-days` | `Bool` | outside days never render as selected |
| `show-week-numbers` | `Bool` | ISO week number, port `getWeekNumber` from `utils/date.ts` |
| `is-date-disallowed` | `Date -> Bool` | click on a disallowed day focuses but does not select; `aria-disabled="true"` |
| `get-day-parts` | `Date -> List String` | extra `part` tokens on the day button |
| `tentative` (range) | in `Model` | first click of a range |
| slots `previous`, `next`, `heading` | `Config` fields of type `Html msg` with defaults "Previous", "Next", heading | |

### Pagination (`useCalendarBase.ts`, port exactly)

- Page = `{ start : YearMonth, end : YearMonth }`, `end = start + (months - 1)`.
- If `months == 12` and `pageBy /= Single`, page start snaps to January.
- `step` is 1 for `Single`, else `months`.
- When focused date leaves the page: diff of -1 moves by `-step`, diff of `months` moves by `+step`, anything else moves by `floor(diff / months) * months`.
- When the page changes and no longer contains the focused date, focused date shifts by the same month diff.
- `pagechange` fires on prev/next and on keyboard crossing the boundary; not on initial render; reports `start` = first day of page start and `end` = last day of page end.

### Keyboard (`useCalendarMonth.ts`)

ArrowRight/Left ±1 day (flipped when `Locale.dir == Rtl`), ArrowDown/Up ±7, PageUp/PageDown ±1 month, Shift+PageUp/PageDown ±1 year, Home/End start/end of week per `firstDayOfWeek`. Result is clamped to min/max, then focused. Focus moves the page if needed.

### Selection semantics

- Date: click sets value, emits `Changed`.
- Range: first click sets `tentative` and emits `RangeStart`; hover shows the provisional range; second click sorts the pair, sets value, clears tentative, emits `RangeEnd` then `Changed`.
- Multi: click toggles membership; value stays in the order Cally produces (append; removal by index).

### Markup, parts, and theming

Theming must work the way it does with the JS library. Elm cannot render into a shadow root, so this is achieved by keeping everything else identical:

- Render the same element names with `Html.node`: `calendar-date`, `calendar-range`, `calendar-multi`, `calendar-month`, `calendar-heading`, `calendar-select-year`, `calendar-select-month`. They are plain unknown elements to the browser; no `customElements.define`.
- Port the shadow DOM structure to light DOM one-to-one and set the `part` attribute with Cally's exact values on every element: `container`, `header`, `button previous|next|disabled`, `heading`, `months`, `table`, `tr head|week`, `th day day-N weeknumber`, `col-N col-weeknumber`, `td`, `button day day-N selected outside disallowed today range-start range-end range-inner` plus `getDayParts` output, and `select` on the year/month selects. Same token order as upstream so snapshot diffs are readable.
- Keep the same CSS custom properties with the same defaults: `--color-accent: black`, `--color-text-on-accent: white`.
- Ship `cally.css`, a translation of `styles.ts` where `:host` becomes the element name and `[part~="x"]` replaces `::part(x)`. Consumers who used Cally's built-in look get the same look by including it.
- Slots become config fields (`previous`, `next`, `heading`); the rendered wrapper keeps `part="heading"` etc. so slot styling carries over.

Consumer migration rule to put in the README: `calendar-date::part(day selected)` becomes `calendar-date [part~="day"][part~="selected"]`. The `~=` attribute selector matches space-separated tokens exactly like `::part()`, so this is a mechanical rewrite and nothing else in a stylesheet changes. Add a `docs/migrate-css.md` with a regex that does it.

Keep the same `aria-*` attributes: group `aria-labelledby`, visually hidden live heading, `aria-pressed`, `aria-current="date"`, `aria-disabled`, `aria-label` per day (locale `dayLabel`), roving `tabindex` (0 on the focused in-month day, -1 elsewhere), `scope` on headers.

### Focus management

`focus()` with `target = Day | Next | Previous` becomes `Cally.Date.focus : Config msg -> Model -> Cmd msg` using `Browser.Dom.focus` on stable ids derived from a `Config.id : String`. After keyboard navigation the picker must refocus the new day (Cally does `setTimeout(focus)`); return that `Cmd` from `update`.

### SelectYear / SelectMonth / Heading

- `SelectYear`: `maxYears` (default 20) options centred on the focused year, clamped to min/max years; change moves focused date by year diff.
- `SelectMonth`: 12 months in locale long names, clamped to min/max within the focused year; change moves by month diff.
- `Heading`: `year : Maybe (Numeric | TwoDigit)`, `month : Maybe (Numeric | TwoDigit | Long | Short | Narrow)`; renders a single year-month or a range via the locale (section 5).

## 4. Elm architecture

Mechanical TEA, no opaque magic:

```elm
type alias Config msg =
    { id : String, today : Date, locale : Locale, min : Maybe Date, max : Maybe Date
    , months : Int, pageBy : PageBy, firstDayOfWeek : Time.Weekday
    , formatWeekday : WeekdayFormat, showOutsideDays : Bool, showWeekNumbers : Bool
    , isDateDisallowed : Date -> Bool, getDayParts : Date -> List String
    , previous : Html msg, next : Html msg, heading : Maybe (Html msg)
    , toMsg : Msg -> msg, onChange : Value -> msg, onFocusDay : Date -> msg
    , onPageChange : ( Date, Date ) -> msg }

init   : Config msg -> Value -> Model
update : Config msg -> Value -> Msg -> Model -> ( Model, Cmd msg )
view   : Config msg -> Value -> Model -> List (Html msg) -> Html msg   -- children are Month.view calls
```

`Value` is the consumer's; `Model` holds only `focusedDate`, `page`, `tentative`, `hovered`. Range and multi emit via `onChange`; range additionally takes `onRangeStart`/`onRangeEnd`. Optional callbacks are `Maybe`. `Month.view` takes `{ offset : Int }` and reads everything else from a context record the parent builds, mirroring `CalendarContext`.

`Cally.Internal.Value` provides the string formats (`YYYY-MM-DD`, `start/end`, whitespace-separated) so consumers can round-trip to `<input type=hidden>`; port `useDateProp`/`useDateRangeProp`/`useDateMultiProp` parsing including lenient handling of bad input.

## 5. Locale

Elm has no `Intl`. `Cally.Locale` is a record the consumer can build; ship `enGB` (Monday first) and `enUS` (Sunday first):

```elm
type alias Locale =
    { dir : Dir
    , monthName : MonthFormat -> Month -> String
    , weekdayName : WeekdayFormat -> Weekday -> String   -- long, short, narrow
    , dayLabel : Date -> String                          -- aria-label, Cally uses { month: long, day: numeric }
    , yearMonth : HeadingFormat -> YearMonth -> String
    , yearMonthRange : HeadingFormat -> YearMonth -> YearMonth -> String  -- "December 2023 – January 2024"
    , weekLabel : String                                 -- "Week", visually hidden
    }
```

Upstream tests use `en-GB` throughout; port them against `Locale.enGB`. Do not add a JS `Intl` port.

## 6. Test port

Upstream: 133 `it` cases in 7 files, Vitest browser mode. Ours: two layers.

### Layer 1: elm-test with `Test.Html.Query` and `Test.Html.Event` (target: 120+ cases)

Because we own the view, almost every upstream case ports without a browser: render `view`, simulate `click`/`keydown`/`mouseover` with `Test.Html.Event`, feed the resulting `Msg` through `update`, assert on the next render and on emitted callbacks. Use the same selectors upstream uses: day buttons by `aria-label`, `[part~="next"]`, `[part~="previous"]`, `[aria-pressed=true]`, `[tabindex="0"]`.

Port map (upstream file -> Elm test module):

| Upstream | Cases | Elm | Notes |
|---|---|---|---|
| `utils/temporal.test.ts` | 18 | `Tests/Internal/CalendarTest.elm`, `ValueTest.elm` | PlainDate arithmetic maps to `justinmimbs/date`; port only cases that exercise our parse/format and week math |
| `calendar-month.test.tsx` | 39 | `Tests/MonthTest.elm` | grid shape, outside days, week numbers, keyboard, RTL flip, ARIA, day parts |
| `calendar-date.test.tsx` | 41 | `Tests/DateTest.elm` | mouse, keyboard, min/max, pageBy, months, pagechange, focused date, today, localization, focus targets |
| `calendar-range.test.tsx` | 12 | `Tests/RangeTest.elm` | tentative, hover preview, reverse order, events |
| `calendar-multi.test.tsx` | 6 | `Tests/MultiTest.elm` | toggle, ordering |
| `calendar-select-year-month.test.tsx` | 12 | `Tests/SelectTest.elm` | options, clamping, change |
| `calendar-heading.test.tsx` | 5 | `Tests/HeadingTest.elm` | against `Locale.enGB` |

### Parts parity snapshot (Layer 1, wrapper-only)

Theming parity is enforced by a snapshot, not assumed. `capture-parts.mjs` renders real Cally from `upstream/node_modules/cally` in Playwright, in a fixed set of states, walks each shadow root in document order, and writes `upstream/parts-fixture.json`: for every element a tuple of tag, `part` value, and a stable key (day ISO date for day buttons, column index for headers). Nothing else is captured; full-DOM snapshots are too noisy.

States, all with `locale="en-GB"`, `today="2026-01-15"`, `first-day-of-week=1`:

| Element | State |
|---|---|
| `calendar-date` | value `2026-01-10`, min `2026-01-05`, max `2026-02-20`, `show-outside-days`, `show-week-numbers` |
| `calendar-date` | `isDateDisallowed` = weekends, `getDayParts` = `"holiday"` on `2026-01-01` |
| `calendar-range` | value `2026-01-08/2026-01-12` |
| `calendar-range` | tentative `2026-01-20`, hover `2026-01-24` |
| `calendar-multi` | value `2026-01-03 2026-01-09` |
| `calendar-date` with `months=2`, one `calendar-month offset=1` | value `2026-01-31` |
| `calendar-select-year`, `calendar-select-month` inside `calendar-date` | focused `2026-01-15` |

The Elm test renders the same states with `view`, walks the light DOM in the same order, and asserts the tuple list is equal to the fixture. Token order inside a `part` value must match too; sort neither side.

The fixture is regenerated by the bump agent on every Cally version change, so a diff in `parts-fixture.json` is the readable signal of what the upstream markup changed.

Keep upstream test titles verbatim as the Elm `test` descriptions; `ported-tests.json` maps title to module and is generated from the Elm test tree, not by hand.

### Layer 2: Playwright, real browser only where elm-test cannot see

- focus actually lands on the day after arrow keys and after `focus { target = Day | Next | Previous }`
- tab order: one tab stop per month grid, buttons before it
- `doesn't shift focus when interacting with next/prev buttons`
- `moves focus to the selected date when clicking outside of the month`
- axe scan of `example/` with zero violations

Chromium only in CI.

### Coverage contract

`check-coverage.mjs` lists every upstream `describe > it` title and fails CI unless it is present in `ported-tests.json` as either a ported Elm test or `{ "skip": "<reason>" }`. Valid skip reasons: "tests atomico/web-component mechanics", "tests Intl output not reproduced". Anything else is a failure. This file is the sync signal for the agent.

## 7. CI/CD

### `dependabot.yml`

npm, directory `/upstream`, weekly, `cally` only.

### `ci.yml`

`elm make`, `elm-test`, `elm-review`, `elm make --docs=docs.json`, `check-coverage.mjs`, Playwright on `example/`.

### `cally-bump.md` (gh-aw, Copilot engine)

Full file in Appendix A; you commit it to `.github/workflows/cally-bump.md` yourself, since the agent cannot write under `.github/`. Verified against the gh-aw reference docs on 2026-09-06:

- Trigger: `pull_request` with `paths: [upstream/package.json, upstream/package-lock.json]`, `bots: ["dependabot[bot]"]`, plus `if: github.actor == 'dependabot[bot]'`. gh-aw also has the shorthand `on: dependabot pull request`; the long form is used so `paths:` can be set.
- Toolchain: `runtimes.node: 22`, `pre-agent-steps` runs `npm ci` and installs the old `cally` version to `/tmp/cally-old` for diffing. `network.allowed` must include `node`, `github` and `package.elm-lang.org`; `defaults` alone blocks registries.
- Writes go through `safe-outputs.create-pull-request` with `base-branch: "${{ github.head_ref }}"` so the PR stacks on the Dependabot branch. gh-aw documents `base-branch` as defaulting to `github.base_ref || github.ref_name`; an expression there is the documented interim path (gh-aw issue #26908). Test it on the synthetic bump in section 8 before trusting it. Fallback if it does not resolve: `push-to-pull-request-branch`, which always targets the triggering PR's head and needs no base configuration.
- gh-aw protected files: `package.json`, `package-lock.json`, `CHANGELOG.md`, `README.md`, `AGENTS.md` and `.github/` are refused by default. The workflow sets `protected-files: blocked` and `excluded-files` for the two upstream manifest files so the agent cannot touch Dependabot's change.
- `draft: true` is a policy the agent cannot override; the stacked PR opens as a draft.

Secrets, and this is the part that bites: workflows triggered by `dependabot[bot]` on `pull_request` get a read-only `GITHUB_TOKEN` and read secrets from the Dependabot secrets store, not Actions secrets (GitHub docs, "Dependabot on GitHub Actions"). So both of these go under Settings > Secrets > Dependabot, not Actions:

- `COPILOT_GITHUB_TOKEN`: fine-grained PAT from a Copilot-licensed user with the Copilot Requests permission. gh-aw rejects `gho_` OAuth tokens here.
- `GH_AW_GITHUB_TOKEN`: fine-grained PAT with `contents: write` and `pull-requests: write` on the repo, so the `safe_outputs` job can push the branch and open the PR. gh-aw picks this name up automatically as the safe-outputs token fallback.

Compile with `gh aw compile --strict` and commit the generated `.lock.yml` next to the `.md`.

Human gate: stacked draft PR needs review; the Dependabot PR merges after it.

## 8. Definition of done

- All seven components exist with the API in section 4; every option in section 3 implemented.
- `ported-tests.json` covers all 133 upstream titles with at most the two allowed skip reasons.
- Layer 1 (including the parts parity snapshot) and Layer 2 green; `elm-review` clean; docs build; `elm publish` dry run passes; MIT license with Cally attribution.
- `example/` shows date, range, multi, 2-month range, week numbers, select year/month, RTL with a sample Arabic `Locale`.
- `cally-bump.md` proven on a synthetic 0.9.1 -> 0.9.2 bump: agent must detect the timezone week-number fix and the `col-N` part numbering fix and add regression tests.

## 9. Decisions already made (do not reopen)

- Full pure-Elm port; no JS, no ports, no `Intl`.
- Consumer owns the value; `Model` owns focus, page, tentative, hover.
- Locale as a record; ship `enGB` and `enUS` only.
- Same element names and verbatim `part` attribute values as upstream; `cally.css` ships the upstream look with `::part(x)` rewritten to `[part~="x"]`.
- Upstream tests are the sync contract, enforced by `check-coverage.mjs`.
- Dependabot PR as trigger, Copilot engine for gh-aw.
- `justinmimbs/date` for dates.

## 10. Flag back, do not decide

- Whether to expose `Month` as a standalone component for custom layouts (upstream test "allows arbitrary DOM structure") or keep it internal to the three pickers.
- Whether to add an `elm-ui` view variant later.

## Appendix A: `.github/workflows/cally-bump.md`

````markdown
---
name: Cally bump port
description: Port upstream Cally test and behaviour changes into elm-cally when Dependabot bumps the pinned cally version.
on:
  pull_request:
    types: [opened, synchronize, reopened]
    paths:
      - upstream/package.json
      - upstream/package-lock.json
  bots: ["dependabot[bot]"]
  reaction: eyes
if: github.actor == 'dependabot[bot]'

engine: copilot
strict: true
timeout-minutes: 45

permissions:
  contents: read
  pull-requests: read

runtimes:
  node:
    version: "22"

network:
  allowed:
    - defaults
    - node
    - github
    - package.elm-lang.org

tools:
  github:
    mode: gh-proxy
    toolsets: [default]
  edit:
  bash:
    - "npm ci"
    - "npm run *"
    - "npx elm *"
    - "npx elm-test *"
    - "npx elm-review *"
    - "npx elm-format *"
    - "npx playwright *"
    - "node upstream/scripts/*"
    - "git diff *"
    - "git log *"
    - "diff *"
    - "cat *"
    - "ls *"
    - "find *"
    - "grep *"

pre-agent-steps:
  - name: Install toolchain and both cally versions
    run: |
      npm ci
      cd upstream && npm ci && cd ..
      # Old version for diffing: read it from the base branch's lockfile
      OLD=$(git show origin/${{ github.base_ref }}:upstream/package-lock.json | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).packages["node_modules/cally"].version))')
      mkdir -p /tmp/cally-old && cd /tmp/cally-old && npm init -y >/dev/null && npm install "cally@${OLD}" --no-audit --no-fund
      echo "CALLY_OLD=${OLD}" >> "$GITHUB_ENV"
      echo "CALLY_NEW=$(node -p 'require("./upstream/node_modules/cally/package.json").version')" >> "$GITHUB_ENV"

safe-outputs:
  add-comment:
    max: 1
  create-pull-request:
    title-prefix: "[cally port] "
    labels: [upstream-sync]
    draft: true
    base-branch: "${{ github.head_ref }}"
    fallback-as-issue: false
    protected-files: blocked
    excluded-files:
      - "upstream/package.json"
      - "upstream/package-lock.json"
---

# Port upstream Cally changes

Dependabot bumped `cally` from `${{ env.CALLY_OLD }}` to `${{ env.CALLY_NEW }}` in PR #${{ github.event.pull_request.number }}. The old package is installed at `/tmp/cally-old/node_modules/cally`, the new one at `upstream/node_modules/cally`.

Read `AGENTS.md` and `docs/agent-brief.md` first. They define the port rules, the test layers, and the coverage contract.

## Steps, in order

1. Diff upstream between the two versions:
   - `CHANGELOG.md` entries between the two versions
   - `src/**/*.test.tsx` and `src/utils/*.test.ts`
   - `src/**/*.ts` and `src/**/*.tsx`
2. Run `node upstream/scripts/list-upstream-tests.mjs` and `node upstream/scripts/check-coverage.mjs`.
3. If there are no unmapped upstream test titles and the changelog has no entries under Added, Changed, or Fixed for the new version: post one comment on the Dependabot PR saying "No behaviour change in cally ${{ env.CALLY_OLD }} -> ${{ env.CALLY_NEW }}; nothing to port." and stop.
4. For each new or changed upstream test: port it into the matching Elm test module (section 6 of the brief) keeping the upstream title verbatim. Run `npx elm-test` and confirm the new test fails before implementing.
5. Implement in `src/` until green. For each changelog Fixed entry with no upstream test, write a regression test from the changelog wording first, then fix.
6. For upstream tests that were removed: mark them in `upstream/ported-tests.json` as `{ "skip": "removed upstream in ${{ env.CALLY_NEW }}" }`.
7. Regenerate `upstream/ported-tests.json` (`npm run coverage:generate`) and `upstream/parts-fixture.json` (`node upstream/scripts/capture-parts.mjs`). If the fixture changed, update the Elm view until the parts parity test passes; list every changed token in the PR body. Then run the full suite: `npx elm make`, `npx elm-test`, `npx elm-review`, `npx elm make --docs=docs.json`, `node upstream/scripts/check-coverage.mjs`, `npx playwright test`.
8. Run `npx elm bump` and commit the `elm.json` version change. Major if any exposed type or function changed, otherwise what `elm bump` decides.
9. Create one pull request. Title: `cally ${{ env.CALLY_OLD }} -> ${{ env.CALLY_NEW }}: port`. Body: a table with one row per upstream change (changelog entry or test title) and the Elm test that now covers it, followed by the exact commands you ran and their results.

## Rules

- Never edit `upstream/package.json` or `upstream/package-lock.json`. Those are Dependabot's.
- Never touch `.github/`, `README.md`, or `CHANGELOG.md`.
- Do not add JS, ports, or a dependency on `Intl`. The port stays pure Elm.
- Do not skip an upstream test with any reason other than the two allowed in the brief.
- If a change cannot be ported without breaking the public API in a way the brief does not anticipate, stop after step 3, post a comment describing the conflict, and do not open a PR.
````
