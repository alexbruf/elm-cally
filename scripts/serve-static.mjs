#!/usr/bin/env node
// Minimal static file server, no dependencies. Used as the Playwright
// webServer for tests-browser/ (serving example/) and by
// upstream/scripts/capture-parts.mjs (serving upstream/ so it can import
// /node_modules/cally/dist/cally.js).
//
// CLI usage:
//   node scripts/serve-static.mjs <dir> [port]
//
// Programmatic usage:
//   import { startStaticServer } from "./serve-static.mjs";
//   const { server, port, url } = await startStaticServer("example", 0);
//   ...
//   await new Promise((resolve) => server.close(resolve));

import http from "node:http";
import { createReadStream, existsSync, statSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".map": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
};

function contentTypeFor(filePath) {
  return MIME_TYPES[path.extname(filePath).toLowerCase()] || "application/octet-stream";
}

/**
 * Starts a static file server rooted at `rootDir`.
 * `port` 0 (default) picks a free port.
 * Returns { server, port, url }.
 */
export function startStaticServer(rootDir, port = 0) {
  const root = path.resolve(rootDir);

  const server = http.createServer((req, res) => {
    try {
      const urlPath = decodeURIComponent(new URL(req.url, "http://localhost").pathname);
      let filePath = path.join(root, urlPath);

      // Prevent path traversal outside root.
      if (!filePath.startsWith(root)) {
        res.writeHead(403);
        res.end("Forbidden");
        return;
      }

      if (existsSync(filePath) && statSync(filePath).isDirectory()) {
        filePath = path.join(filePath, "index.html");
      }

      if (!existsSync(filePath)) {
        res.writeHead(404, { "Content-Type": "text/plain" });
        res.end("Not found: " + urlPath);
        return;
      }

      res.writeHead(200, { "Content-Type": contentTypeFor(filePath) });
      createReadStream(filePath).pipe(res);
    } catch (err) {
      res.writeHead(500, { "Content-Type": "text/plain" });
      res.end(String(err));
    }
  });

  return new Promise((resolve, reject) => {
    server.on("error", reject);
    server.listen(port, "127.0.0.1", () => {
      const actualPort = server.address().port;
      resolve({ server, port: actualPort, url: `http://127.0.0.1:${actualPort}` });
    });
  });
}

async function main() {
  const [dirArg, portArg] = process.argv.slice(2);
  if (!dirArg) {
    console.error("Usage: node scripts/serve-static.mjs <dir> [port]");
    process.exit(1);
  }
  const { port, url } = await startStaticServer(dirArg, portArg ? Number(portArg) : 0);
  console.log(`Serving ${path.resolve(dirArg)} at ${url} (port ${port})`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main();
}
