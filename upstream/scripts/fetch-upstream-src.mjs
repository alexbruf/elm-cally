#!/usr/bin/env node
// Ensures the pinned cally version's source (from its git tag, not the npm
// tarball, which ships only dist/) is cloned into upstream/.cache/. Prints
// the resulting path.

import { upstreamSrcDir, upstreamVersion } from "./lib.mjs";

const version = upstreamVersion();
const dir = upstreamSrcDir({ version });
console.log(dir);
