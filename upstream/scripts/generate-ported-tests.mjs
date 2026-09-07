#!/usr/bin/env node
// Parses tests/Tests/*.elm for nested `describe "..." [ ... ]` / `test "..." <|`
// calls and `-- SKIP "<full path>" reason: <reason>` comments, and writes
// upstream/ported-tests.json mapping upstream "describe > describe > it"
// titles to either `{ "module": "Tests.DateTest" }` (a ported elm-test) or
// `{ "skip": "<reason>" }`.
//
// Handles an empty/missing tests/Tests directory gracefully (no elm test
// files ported yet): writes `{ "_unmatched": [] }`.

import { readFileSync, readdirSync, statSync, existsSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { upstreamSrcDir, repoRoot, upstreamDir } from "./lib.mjs";
import { listUpstreamTitles } from "./upstream-titles.mjs";

const TESTS_DIR = path.join(repoRoot, "tests", "Tests");
const OUTPUT_PATH = path.join(upstreamDir, "ported-tests.json");

function findElmFiles(dir) {
  if (!existsSync(dir)) return [];
  const results = [];
  for (const entry of readdirSync(dir)) {
    if (entry.startsWith(".")) continue;
    const full = path.join(dir, entry);
    const st = statSync(full);
    if (st.isDirectory()) {
      results.push(...findElmFiles(full));
    } else if (entry.endsWith(".elm")) {
      results.push(full);
    }
  }
  return results;
}

function moduleNameOf(source, fallback) {
  const m = source.match(/^\s*module\s+([A-Za-z0-9_.]+)/m);
  return m ? m[1] : fallback;
}

function isWhitespace(c) {
  return c !== undefined && /\s/.test(c);
}

function isIdentChar(c) {
  return c !== undefined && /[A-Za-z0-9_]/.test(c);
}

/**
 * Parses describe/test nesting out of one Elm source file.
 * Returns [{ path: [...describeTitles], title: testTitle }]
 */
function parseElmTests(source) {
  const results = [];
  const stack = []; // { title, closeDepth }
  let depth = 0; // '[' nesting depth
  let pendingDescribe = null;
  let i = 0;
  const n = source.length;

  function readElmString(start) {
    // start points at the opening '"'. Supports triple-quoted """...""" and
    // regular "..." with backslash escapes.
    if (source.slice(start, start + 3) === '"""') {
      const closeIdx = source.indexOf('"""', start + 3);
      const end = closeIdx === -1 ? n : closeIdx + 3;
      const value = source.slice(start + 3, closeIdx === -1 ? n : closeIdx);
      return { value, end };
    }
    let j = start + 1;
    let value = "";
    while (j < n) {
      const c = source[j];
      if (c === "\\") {
        value += source[j + 1];
        j += 2;
        continue;
      }
      if (c === '"') {
        j += 1;
        break;
      }
      value += c;
      j += 1;
    }
    return { value, end: j };
  }

  while (i < n) {
    const c = source[i];

    // line comment, incl. `-- SKIP ...` (handled separately by regex pass)
    if (c === "-" && source[i + 1] === "-") {
      while (i < n && source[i] !== "\n") i += 1;
      continue;
    }

    // block comment {- ... -}
    if (c === "{" && source[i + 1] === "-") {
      let depthC = 1;
      i += 2;
      while (i < n && depthC > 0) {
        if (source[i] === "{" && source[i + 1] === "-") {
          depthC += 1;
          i += 2;
        } else if (source[i] === "-" && source[i + 1] === "}") {
          depthC -= 1;
          i += 2;
        } else {
          i += 1;
        }
      }
      continue;
    }

    if (c === '"') {
      const { end } = readElmString(i);
      i = end;
      continue;
    }

    // char literal 'x' or '\n' -- must not be a stray apostrophe inside an
    // identifier-like token (Elm doesn't allow that, so any standalone `'`
    // not immediately after an identifier char starts a char literal)
    if (c === "'" && !isIdentChar(source[i - 1])) {
      let j = i + 1;
      if (source[j] === "\\") j += 2;
      else j += 1;
      if (source[j] === "'") j += 1;
      i = j;
      continue;
    }

    if (c === "[") {
      if (pendingDescribe !== null) {
        stack.push({ title: pendingDescribe, closeDepth: depth });
        pendingDescribe = null;
      }
      depth += 1;
      i += 1;
      continue;
    }

    if (c === "]") {
      depth -= 1;
      while (stack.length && stack[stack.length - 1].closeDepth === depth) {
        stack.pop();
      }
      i += 1;
      continue;
    }

    if (isIdentChar(c) && !isIdentChar(source[i - 1])) {
      let j = i;
      while (j < n && isIdentChar(source[j])) j += 1;
      const ident = source.slice(i, j);

      if (ident === "describe" || ident === "test") {
        let k = j;
        while (isWhitespace(source[k])) k += 1;
        if (source[k] === '"') {
          const { value: title, end } = readElmString(k);
          if (ident === "test") {
            results.push({ path: stack.map((s) => s.title), title });
          } else {
            // describe: the next '[' (skipping whitespace/newlines) opens
            // its list of children.
            let m = end;
            while (isWhitespace(source[m])) m += 1;
            if (source[m] === "[") {
              pendingDescribe = title;
            }
            // if there's no '[' immediately after (shouldn't happen for
            // well-formed describe calls), just drop it silently rather
            // than mis-nesting everything after it.
          }
          i = end;
          continue;
        }
      }

      i = j;
      continue;
    }

    i += 1;
  }

  return results;
}

const SKIP_RE = /^\s*--\s*SKIP\s+"(.*)"\s+reason:\s*(.+?)\s*$/;

function parseSkipComments(source) {
  const entries = [];
  for (const line of source.split("\n")) {
    const m = line.match(SKIP_RE);
    if (m) {
      entries.push({ path: m[1], reason: m[2] });
    }
  }
  return entries;
}

function main() {
  const upstreamTitles = new Set(listUpstreamTitles(upstreamSrcDir()));

  const elmFiles = findElmFiles(TESTS_DIR).sort();

  const matched = {};
  const unmatched = [];

  for (const file of elmFiles) {
    const source = readFileSync(file, "utf8");
    const relModule = moduleNameOf(source, path.basename(file, ".elm"));

    for (const { path: describePath, title } of parseElmTests(source)) {
      const fullPath = [...describePath, title].join(" > ");
      if (upstreamTitles.has(fullPath)) {
        matched[fullPath] = { module: relModule };
      } else {
        unmatched.push(fullPath);
      }
    }

    for (const { path: fullPath, reason } of parseSkipComments(source)) {
      if (upstreamTitles.has(fullPath)) {
        matched[fullPath] = { skip: reason };
      } else {
        unmatched.push(fullPath);
      }
    }
  }

  const sortedKeys = Object.keys(matched).sort();
  const output = {};
  for (const key of sortedKeys) {
    output[key] = matched[key];
  }
  output._unmatched = unmatched.sort();

  writeFileSync(OUTPUT_PATH, JSON.stringify(output, null, 2) + "\n");
  console.log(
    `Wrote ${OUTPUT_PATH}: ${sortedKeys.length} matched, ${unmatched.length} unmatched Elm test paths.`
  );
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main();
}
