#!/usr/bin/env node
// Diffs upstream/parts-fixture.json (real Cally, captured by
// capture-parts.mjs) against upstream/parts-elm.json (elm-cally, captured by
// capture-elm-parts.mjs) and prints every per-state, token-level difference.
// Exit code 1 on any unexpected difference; this is the parity gate wired
// into `npm run ci` and .github/workflows/ci.yml.
//
// Two differences are expected and not failures, both explained where they
// are handled below:
//   1. Space-family characters (plain space vs Node ICU's U+2009 thin space)
//      around the en dash in a multi-month range heading -- Chromium's ICU
//      (what captures real Cally) and Node's ICU (what Cally.Locale.enGB is
//      built from, per CLAUDE.md) don't agree on the separator glyph.
//   2. `date-with-selects`' `texts.visibleHeading` -- real Cally's shadow DOM
//      keeps the default heading's `<div aria-hidden>` in the tree (inert,
//      unrendered) even when a custom heading is slotted over it, so it's
//      still there to query. elm-cally has no shadow DOM and truly does not
//      render that div when `Config.heading` is `Just custom`, so there is
//      nothing to find.

import { readFileSync } from "node:fs";
import path from "node:path";
import { upstreamDir } from "./lib.mjs";

const CALLY_PATH = path.join(upstreamDir, "parts-fixture.json");
const ELM_PATH = path.join(upstreamDir, "parts-elm.json");

// Elm renders `<div part="heading">` / `<div part="months">` where real
// Cally renders `<slot part="heading">` / `<slot part="months">` (SPEC.md
// section 6, CLAUDE.md "DOM ids": elm-cally has no shadow DOM, so a slot
// becomes an ordinary wrapper div). Tag is ignored for exactly those two;
// every other tag must match exactly. `key` mirrors positional/ISO-date
// identity, not any DOM id, so ids are never compared at all.
function tagsEquivalent(callyTag, elmTag, part) {
  if (callyTag === elmTag) return true;
  return callyTag === "slot" && elmTag === "div" && (part === "heading" || part === "months");
}

// Node's ICU (Cally.Locale.enGB / enUS) and Chromium's ICU (real Cally,
// captured in Playwright) render a formatRange separator with different
// space-family characters around the en dash; normalise them all to a plain
// space before comparing any text field. See the file header.
const SPACE_FAMILY = /[\u0020\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000]/g;

function normalizeText(value) {
  if (value === null || value === undefined) return value;
  return value.replace(SPACE_FAMILY, " ");
}

function textEqual(a, b) {
  return normalizeText(a) === normalizeText(b);
}

// Fields that are known, explained (see file header) not to round-trip
// through elm-cally's light-DOM-only rendering, keyed by state name.
const KNOWN_TEXT_EXCEPTIONS = {
  "date-with-selects": new Set(["visibleHeading"]),
};

function diffParts(stateName, callyParts, elmParts) {
  const diffs = [];
  const len = Math.max(callyParts.length, elmParts.length);
  for (let i = 0; i < len; i++) {
    const c = callyParts[i];
    const e = elmParts[i];
    if (!c) {
      diffs.push(`  [${i}] extra in elm: ${JSON.stringify(e)}`);
      continue;
    }
    if (!e) {
      diffs.push(`  [${i}] missing in elm (cally had): ${JSON.stringify(c)}`);
      continue;
    }
    const problems = [];
    if (!tagsEquivalent(c.tag, e.tag, c.part)) {
      problems.push(`tag: cally=${c.tag} elm=${e.tag}`);
    }
    if (c.part !== e.part) {
      problems.push(`part: cally=${JSON.stringify(c.part)} elm=${JSON.stringify(e.part)}`);
    }
    if (c.key !== e.key) {
      problems.push(`key: cally=${JSON.stringify(c.key)} elm=${JSON.stringify(e.key)}`);
    }
    if (problems.length > 0) {
      diffs.push(`  [${i}] ${problems.join(", ")}`);
    }
  }
  return diffs;
}

function diffTexts(stateName, callyTexts, elmTexts) {
  const diffs = [];
  const exceptions = KNOWN_TEXT_EXCEPTIONS[stateName] || new Set();

  for (const field of ["visibleHeading", "liveHeading"]) {
    if (exceptions.has(field)) continue;
    if (!textEqual(callyTexts[field], elmTexts[field])) {
      diffs.push(
        `  texts.${field}: cally=${JSON.stringify(callyTexts[field])} elm=${JSON.stringify(elmTexts[field])}`
      );
    }
  }

  const callyMonths = callyTexts.months || [];
  const elmMonths = elmTexts.months || [];
  const monthLen = Math.max(callyMonths.length, elmMonths.length);
  for (let m = 0; m < monthLen; m++) {
    const cm = callyMonths[m];
    const em = elmMonths[m];
    if (!cm || !em) {
      diffs.push(`  texts.months[${m}]: cally=${JSON.stringify(cm)} elm=${JSON.stringify(em)}`);
      continue;
    }
    if (!textEqual(cm.heading, em.heading)) {
      diffs.push(
        `  texts.months[${m}].heading: cally=${JSON.stringify(cm.heading)} elm=${JSON.stringify(em.heading)}`
      );
    }

    const hLen = Math.max(cm.headers.length, em.headers.length);
    for (let h = 0; h < hLen; h++) {
      const ch = cm.headers[h];
      const eh = em.headers[h];
      if (!ch || !eh || ch.key !== eh.key || !textEqual(ch.visible, eh.visible) || !textEqual(ch.hidden, eh.hidden)) {
        diffs.push(`  texts.months[${m}].headers[${h}]: cally=${JSON.stringify(ch)} elm=${JSON.stringify(eh)}`);
      }
    }

    const dLen = Math.max(cm.days.length, em.days.length);
    for (let d = 0; d < dLen; d++) {
      const cd = cm.days[d];
      const ed = em.days[d];
      if (!cd || !ed || cd.key !== ed.key || !textEqual(cd.ariaLabel, ed.ariaLabel)) {
        diffs.push(`  texts.months[${m}].days[${d}]: cally=${JSON.stringify(cd)} elm=${JSON.stringify(ed)}`);
      }
    }
  }

  return diffs;
}

function main() {
  let cally;
  let elm;
  try {
    cally = JSON.parse(readFileSync(CALLY_PATH, "utf8"));
  } catch (err) {
    console.error(`Could not read ${CALLY_PATH}: ${err.message}`);
    console.error("Run `bun run parts:capture` first.");
    process.exit(1);
  }
  try {
    elm = JSON.parse(readFileSync(ELM_PATH, "utf8"));
  } catch (err) {
    console.error(`Could not read ${ELM_PATH}: ${err.message}`);
    console.error("Run `bun run parts:capture-elm` first.");
    process.exit(1);
  }

  const callyStates = Object.keys(cally.states);
  const elmStates = Object.keys(elm.states);
  const callySet = new Set(callyStates);
  const elmSet = new Set(elmStates);

  let ok = true;
  const missingInElm = callyStates.filter((s) => !elmSet.has(s));
  const extraInElm = elmStates.filter((s) => !callySet.has(s));
  if (missingInElm.length > 0 || extraInElm.length > 0) {
    ok = false;
    if (missingInElm.length > 0) console.error(`States missing from parts-elm.json: ${missingInElm.join(", ")}`);
    if (extraInElm.length > 0) console.error(`States extra in parts-elm.json: ${extraInElm.join(", ")}`);
  }

  for (const stateName of callyStates) {
    if (!elmSet.has(stateName)) continue;

    const callyState = cally.states[stateName];
    const elmState = elm.states[stateName];

    const partDiffs = diffParts(stateName, callyState.parts, elmState.parts);
    const textDiffs = diffTexts(stateName, callyState.texts, elmState.texts);

    if (partDiffs.length > 0 || textDiffs.length > 0) {
      ok = false;
      console.error(`\n${stateName}:`);
      if (partDiffs.length > 0) {
        console.error(" parts:");
        for (const d of partDiffs) console.error(d);
      }
      if (textDiffs.length > 0) {
        console.error(" texts:");
        for (const d of textDiffs) console.error(d);
      }
    }
  }

  if (!ok) {
    console.error(
      "\nParts parity check FAILED. Fix src/ so its markup matches upstream/parts-fixture.json " +
        "(real Cally), then re-run `bun run parts:capture-elm && node upstream/scripts/check-parts-parity.mjs`."
    );
    process.exit(1);
  }

  console.log(`Parts parity OK across ${callyStates.length} states.`);
}

main();
