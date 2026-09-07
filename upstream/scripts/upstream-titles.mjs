// Shared describe/it parser for upstream cally test files, used by
// list-upstream-tests.mjs, generate-ported-tests.mjs and check-coverage.mjs
// so all three agree on exactly what the upstream test titles are.

import { readFileSync, readdirSync, statSync } from "node:fs";
import path from "node:path";

export function findUpstreamTestFiles(dir) {
  const results = [];
  for (const entry of readdirSync(dir)) {
    if (entry === "node_modules" || entry.startsWith(".")) continue;
    const full = path.join(dir, entry);
    const st = statSync(full);
    if (st.isDirectory()) {
      results.push(...findUpstreamTestFiles(full));
    } else if (/\.test\.tsx?$/.test(entry)) {
      results.push(full);
    }
  }
  return results;
}

function isIdentChar(c) {
  return c !== undefined && /[A-Za-z0-9_$]/.test(c);
}

function isWhitespace(c) {
  return c !== undefined && /\s/.test(c);
}

/**
 * Parses describe()/it() nesting out of a single file's source text.
 * Returns [{ path: [...describeTitles], title: itTitle }]
 *
 * A small hand-rolled tokenizer, not a real TS parser: tracks brace depth
 * and string/template literals so titles containing punctuation don't
 * confuse it. Relies on every describe/it call being of the shape
 * `describe("title", () => { ... })` / `it("title", async () => { ... })`
 * with a plain string literal as the first argument -- verified against
 * cally 0.9.2's test suite (no it.each, no template-literal titles).
 */
export function parseUpstreamTests(source) {
  const results = [];
  const stack = []; // { title, closeDepth }
  let depth = 0;
  let pendingDescribe = null;
  let i = 0;
  const n = source.length;

  function readStringLiteral(start) {
    const quote = source[start];
    let j = start + 1;
    let value = "";
    while (j < n) {
      const c = source[j];
      if (c === "\\") {
        value += source[j + 1];
        j += 2;
        continue;
      }
      if (c === quote) {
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

    if (c === "/" && source[i + 1] === "/") {
      while (i < n && source[i] !== "\n") i += 1;
      continue;
    }

    if (c === "/" && source[i + 1] === "*") {
      i += 2;
      while (i < n && !(source[i] === "*" && source[i + 1] === "/")) i += 1;
      i += 2;
      continue;
    }

    if (c === '"' || c === "'" || c === "`") {
      const { end } = readStringLiteral(i);
      i = end;
      continue;
    }

    if (c === "{") {
      if (pendingDescribe !== null) {
        stack.push({ title: pendingDescribe, closeDepth: depth });
        pendingDescribe = null;
      }
      depth += 1;
      i += 1;
      continue;
    }

    if (c === "}") {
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

      if (ident === "describe" || ident === "it") {
        let k = j;
        while (isWhitespace(source[k])) k += 1;
        if (source[k] === "(") {
          k += 1;
          while (isWhitespace(source[k])) k += 1;
          const quoteChar = source[k];
          if (quoteChar === '"' || quoteChar === "'" || quoteChar === "`") {
            const { value: title, end } = readStringLiteral(k);
            if (ident === "it") {
              results.push({ path: stack.map((s) => s.title), title });
            } else {
              pendingDescribe = title;
            }
            i = end;
            continue;
          }
        }
      }

      i = j;
      continue;
    }

    i += 1;
  }

  return results;
}

/** Returns [{ file: basename, path: [...], title }] for every `it` under srcDir. */
export function listUpstreamTests(srcDir) {
  const files = findUpstreamTestFiles(srcDir).sort();
  const all = [];
  for (const file of files) {
    const source = readFileSync(file, "utf8");
    const basename = path.basename(file);
    for (const t of parseUpstreamTests(source)) {
      all.push({ file: basename, path: t.path, title: t.title });
    }
  }
  return all;
}

/** Returns the flat "describe > describe > it title" strings for every upstream test. */
export function listUpstreamTitles(srcDir) {
  return listUpstreamTests(srcDir).map(({ path: p, title }) => [...p, title].join(" > "));
}
