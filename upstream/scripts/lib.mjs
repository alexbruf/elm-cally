// Shared helpers for upstream/scripts/*.mjs.
//
// Everything here resolves paths relative to this file so the scripts work
// regardless of the current working directory they are invoked from.

import { existsSync, readFileSync, mkdirSync } from "node:fs";
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
export const upstreamDir = path.resolve(__dirname, "..");
export const repoRoot = path.resolve(upstreamDir, "..");

/**
 * The pinned cally version.
 *
 * Reads it from upstream/node_modules/cally/package.json first (the real
 * installed package, which is what CI has after `npm ci`), falling back to
 * the devDependency pin in upstream/package.json when node_modules isn't
 * populated yet.
 */
export function upstreamVersion() {
  const installedPkgPath = path.join(upstreamDir, "node_modules", "cally", "package.json");
  if (existsSync(installedPkgPath)) {
    const pkg = JSON.parse(readFileSync(installedPkgPath, "utf8"));
    if (pkg.version) return pkg.version;
  }

  const upstreamPkgPath = path.join(upstreamDir, "package.json");
  const upstreamPkg = JSON.parse(readFileSync(upstreamPkgPath, "utf8"));
  const fallback = upstreamPkg.devDependencies && upstreamPkg.devDependencies.cally;
  if (!fallback) {
    throw new Error(
      "Could not determine the cally version from node_modules/cally/package.json or upstream/package.json devDependencies.cally"
    );
  }
  // devDependencies pins are usually exact ("0.9.2"), but strip any leading
  // semver range operator just in case (^, ~, >=, etc).
  return fallback.replace(/^[\^~>=<\s]+/, "");
}

/**
 * Ensures upstream/.cache/cally-<version>/ exists, cloning the tagged
 * source from GitHub (shallow, single branch) if it's missing. Returns the
 * absolute path to that directory.
 */
export function upstreamSrcDir({ version } = {}) {
  const ver = version || upstreamVersion();
  const cacheRoot = path.join(upstreamDir, ".cache");
  const dest = path.join(cacheRoot, `cally-${ver}`);

  if (existsSync(dest)) {
    return dest;
  }

  mkdirSync(cacheRoot, { recursive: true });

  const result = spawnSync(
    "git",
    ["clone", "--depth", "1", "--branch", `v${ver}`, "https://github.com/WickyNilliams/cally", dest],
    { stdio: "inherit" }
  );

  if (result.status !== 0) {
    throw new Error(`git clone of cally v${ver} failed (exit code ${result.status})`);
  }

  return dest;
}
