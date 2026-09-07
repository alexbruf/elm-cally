#!/usr/bin/env node
// Walks <upstream src>/**/*.test.ts(x), parses describe()/it() nesting, and
// prints one line per `it` case:
//
//   <file basename> :: <describe> > <describe> > <it title>
//
// --json prints [{file, path: [...], title}] instead.
//
// See upstream-titles.mjs for the parser itself.

import { fileURLToPath } from "node:url";
import { upstreamSrcDir } from "./lib.mjs";
import { listUpstreamTests } from "./upstream-titles.mjs";

function main() {
  const srcDir = upstreamSrcDir();
  const results = listUpstreamTests(srcDir);

  if (process.argv.includes("--json")) {
    console.log(JSON.stringify(results, null, 2));
    return;
  }

  for (const { file, path: describePath, title } of results) {
    const parts = [...describePath, title];
    console.log(`${file} :: ${parts.join(" > ")}`);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main();
}
