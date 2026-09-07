#!/usr/bin/env node
// Fails (exit 1) if any upstream describe/it title is not present in
// upstream/ported-tests.json as either a ported Elm test or an allowed
// skip. Also fails if ported-tests.json has keys that are not upstream
// titles (except "_unmatched", which is only a warning -- it usually means
// an Elm describe/test title typo).

import { readFileSync, existsSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { upstreamSrcDir, upstreamDir } from "./lib.mjs";
import { listUpstreamTitles } from "./upstream-titles.mjs";

const PORTED_TESTS_PATH = path.join(upstreamDir, "ported-tests.json");

const ALLOWED_SKIP_REASONS = new Set([
  "tests atomico/web-component mechanics",
  "tests Intl output not reproduced",
]);

function main() {
  const upstreamTitles = listUpstreamTitles(upstreamSrcDir());
  const upstreamTitleSet = new Set(upstreamTitles);

  let ported = {};
  if (existsSync(PORTED_TESTS_PATH)) {
    ported = JSON.parse(readFileSync(PORTED_TESTS_PATH, "utf8"));
  }

  const unmatchedWarning = Array.isArray(ported._unmatched) ? ported._unmatched : [];

  const portedKeys = Object.keys(ported).filter((k) => k !== "_unmatched");

  let failed = false;

  // 1. every upstream title must be present, either as a ported module or
  //    an allowed skip.
  const missing = [];
  const badSkip = [];
  for (const title of upstreamTitles) {
    const entry = ported[title];
    if (entry === undefined) {
      missing.push(title);
      continue;
    }
    if (entry.skip !== undefined && !ALLOWED_SKIP_REASONS.has(entry.skip)) {
      badSkip.push({ title, reason: entry.skip });
    }
  }

  if (missing.length > 0) {
    failed = true;
    console.error(`\n${missing.length} upstream test(s) not present in ported-tests.json:\n`);
    for (const title of missing) {
      console.error(`  - ${title}`);
    }
  }

  if (badSkip.length > 0) {
    failed = true;
    console.error(`\n${badSkip.length} skip(s) with a disallowed reason:\n`);
    for (const { title, reason } of badSkip) {
      console.error(`  - ${title}\n      reason: "${reason}"`);
    }
    console.error(`\nAllowed skip reasons: ${[...ALLOWED_SKIP_REASONS].map((r) => `"${r}"`).join(", ")}`);
  }

  // 2. ported-tests.json must not have keys that aren't upstream titles.
  const bogus = portedKeys.filter((k) => !upstreamTitleSet.has(k));
  if (bogus.length > 0) {
    failed = true;
    console.error(`\n${bogus.length} key(s) in ported-tests.json are not upstream titles:\n`);
    for (const key of bogus) {
      console.error(`  - ${key}`);
    }
  }

  if (unmatchedWarning.length > 0) {
    console.warn(
      `\nWarning: ${unmatchedWarning.length} Elm test path(s) matched no upstream title (typo?):\n`
    );
    for (const key of unmatchedWarning) {
      console.warn(`  - ${key}`);
    }
  }

  if (failed) {
    console.error(
      `\ncoverage:check FAILED. ${upstreamTitles.length} upstream tests, ${portedKeys.length} mapped, ${missing.length} missing, ${badSkip.length} bad skip reason(s), ${bogus.length} bogus key(s).`
    );
    process.exit(1);
  }

  console.log(
    `coverage:check OK. ${upstreamTitles.length} upstream tests, ${portedKeys.length} mapped (${
      portedKeys.filter((k) => ported[k].skip === undefined).length
    } ported, ${portedKeys.filter((k) => ported[k].skip !== undefined).length} skipped).`
  );
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main();
}
