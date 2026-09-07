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
    - "bun run *"
    - "bunx *"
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
    env:
      BASE_REF: ${{ github.base_ref }}
    run: |
      npm ci
      cd upstream && npm ci && cd ..
      node upstream/scripts/fetch-upstream-src.mjs
      # Old version for diffing: read it from the base branch's lockfile
      OLD=$(git show "origin/${BASE_REF}:upstream/package-lock.json" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).packages["node_modules/cally"].version))')
      mkdir -p /tmp/gh-aw/agent/cally-old && cd /tmp/gh-aw/agent/cally-old && npm init -y >/dev/null && npm install "cally@${OLD}" --no-audit --no-fund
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

Dependabot bumped `cally` from `${{ env.CALLY_OLD }}` to `${{ env.CALLY_NEW }}` in PR #${{ github.event.pull_request.number }}. The old package is installed at `/tmp/gh-aw/agent/cally-old/node_modules/cally`, the new one at `upstream/node_modules/cally`.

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
