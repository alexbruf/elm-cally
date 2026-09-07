#!/usr/bin/env node
// Generates src/Cally/Css.elm from cally.css.
//
// Why this exists: the Elm package registry only distributes `src/`,
// `elm.json`, `README.md` and `LICENSE`. `cally.css` sits at the repository
// root, so `elm install alexbruf/elm-cally` gives a consumer the Elm code but
// not the stylesheet. `Cally.Css.stylesheet` carries the same bytes inside the
// package, so a consumer can drop it into a `<style>` node at runtime or pull
// it out at build time.
//
// The generated module is COMMITTED. This script is authoritative: never
// hand-edit `src/Cally/Css.elm`, regenerate it.
//
// CLI usage:
//   node scripts/gen-css-module.mjs           # write src/Cally/Css.elm
//   node scripts/gen-css-module.mjs --check   # exit 1 if the committed file
//                                             # differs from the regenerated one
//
// ## Escaping into an Elm triple-quoted string
//
// Elm's `"""..."""` literal still honours backslash escapes, and it ends at
// the first unescaped `"""`. So exactly two things need escaping:
//
//   \  ->  \\        every backslash, always
//   "  ->  \"        only where a raw run of quotes could grow to `"""`, i.e.
//                    the 2nd and later quote of any run, plus a quote at the
//                    very end of the content (which would abut the closing
//                    delimiter)
//
// That keeps `[part~="day"]` readable (its quotes are isolated) while making
// the encoding total: after escaping, two raw `"` never sit next to each
// other, so `"""` cannot occur inside the literal. Decoding is the plain
// left-to-right inverse: `\\` -> `\`, `\"` -> `"` (see elm-daisyui's
// tools/gen-cally-css.js, which parses this module back into CSS).

import { readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const repoRoot = path.dirname(path.dirname(fileURLToPath(import.meta.url)));

const CSS_PATH = path.join(repoRoot, "cally.css");
const ELM_JSON_PATH = path.join(repoRoot, "elm.json");
const OUT_PATH = path.join(repoRoot, "src", "Cally", "Css.elm");

/** CSS text -> the body of an Elm `"""..."""` literal. */
export function escapeElmMultiline(css) {
  const withBackslashes = css.replace(/\\/g, "\\\\");

  let out = "";
  let previousWasRawQuote = false;
  for (let i = 0; i < withBackslashes.length; i++) {
    const ch = withBackslashes[i];
    if (ch !== '"') {
      out += ch;
      previousWasRawQuote = false;
      continue;
    }
    const isLast = i === withBackslashes.length - 1;
    if (previousWasRawQuote || isLast) {
      out += '\\"';
      previousWasRawQuote = false;
    } else {
      out += '"';
      previousWasRawQuote = true;
    }
  }
  return out;
}

function render(css, version) {
  const body = escapeElmMultiline(css);
  return `module Cally.Css exposing (stylesheet, version)

{-| The package's stylesheet, as a string.

The Elm package registry only distributes \`src/\`, \`elm.json\`, \`README.md\` and
\`LICENSE\`, so \`cally.css\` from the repository root cannot reach you through
\`elm install\`. This module carries the same bytes, so the default look is
available to anything that can put CSS on a page:

    import Cally.Css
    import Html exposing (Html, node, text)

    styles : Html msg
    styles =
        node "style" [] [ text Cally.Css.stylesheet ]

Or write it out at build time, from \`elm-review\`, a codegen step or a scratch
\`Platform.worker\` that prints it, and serve it as a real \`.css\` file.

The stylesheet is plain light-DOM CSS: it targets the element names the pickers
render (\`calendar-date\`, \`calendar-month\`, ...) and their \`part\` attributes,
so it is global and only needs to appear on the page once.

@docs stylesheet, version

-}


{-| The full contents of the package's \`cally.css\`, byte for byte.

GENERATED from \`cally.css\` by \`scripts/gen-css-module.mjs\`. Do not hand-edit
this module; run \`bun run css:generate\`.

-}
stylesheet : String
stylesheet =
    """${body}"""


{-| The package version these styles were generated from, e.g. \`"${version}"\`.

Useful as a cache key when the stylesheet is written to a file by a build step.

-}
version : String
version =
    "${version}"
`;
}

function main() {
  const css = readFileSync(CSS_PATH, "utf8");
  const { version } = JSON.parse(readFileSync(ELM_JSON_PATH, "utf8"));
  const generated = render(css, version);

  const check = process.argv.includes("--check");
  if (check) {
    let committed = null;
    try {
      committed = readFileSync(OUT_PATH, "utf8");
    } catch {
      committed = null;
    }
    if (committed !== generated) {
      console.error(
        "[gen-css-module] src/Cally/Css.elm is stale.\n" +
          "  It must be regenerated from cally.css + elm.json's version:\n" +
          "    bun run css:generate\n" +
          "  (then commit the result).",
      );
      process.exit(1);
    }
    console.log("[gen-css-module] src/Cally/Css.elm is up to date");
    return;
  }

  writeFileSync(OUT_PATH, generated);
  console.log(`[gen-css-module] wrote ${path.relative(repoRoot, OUT_PATH)} (version ${version})`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main();
}
