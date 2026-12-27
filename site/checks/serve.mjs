// A static server for the built site on 127.0.0.1, as GitHub Pages serves it: a directory
// address serves its index.html, and an unknown address serves 404.html with status 404.
// Used only by the checks; nothing here is published.
import { createServer } from "node:http";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { readFile, stat } from "node:fs/promises";
import path from "node:path";

const types = {
  ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".woff2": "font/woff2",
  ".png": "image/png", ".svg": "image/svg+xml", ".ico": "image/x-icon", ".xml": "application/xml",
  ".txt": "text/plain; charset=utf-8", ".webmanifest": "application/manifest+json",
  ".avif": "image/avif", ".webp": "image/webp",
};

export async function serve(root) {
  const server = createServer(async (request, response) => {
    const url = new URL(request.url, "http://127.0.0.1");
    let file = path.join(root, decodeURIComponent(url.pathname));
    if (!file.startsWith(root)) { response.writeHead(400).end(); return; }
    try {
      if ((await stat(file)).isDirectory()) file = path.join(file, "index.html");
      const body = await readFile(file);
      response.writeHead(200, { "content-type": types[path.extname(file)] || "application/octet-stream" }).end(body);
    } catch {
      response.writeHead(404, { "content-type": types[".html"] }).end(await readFile(path.join(root, "404.html")));
    }
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  return { origin: `http://127.0.0.1:${server.address().port}`, close: () => server.close() };
}

// Every page of the build, read from the built folder, so every help page is checked as it is
// added (docs/design/manual-1.1.md, 10.3), and an unknown address for the not-found page.
export function builtPages(root) {
  const found = [];
  const walk = (folder, address) => {
    for (const entry of readdirSync(folder, { withFileTypes: true })) {
      if (entry.isDirectory()) walk(path.join(folder, entry.name), `${address}${entry.name}/`);
      else if (entry.name === "index.html") found.push(address);
    }
  };
  walk(root, "/");
  return found.sort().concat(["/no-such-page/"]);
}

// The size in bytes of each page of the build that has an address of its own, for pagesToCheck.
export function pageSizes(root, pages) {
  return new Map(pages.filter((address) => address !== "/no-such-page/")
    .map((address) => [address, statSync(path.join(root, address, "index.html")).size]));
}

// The topic page Lighthouse runs for the help pages: the first task topic with a picture, or the
// first task topic while no picture is captured (help/index.json lists the topics).
export function lighthouseTopic(root) {
  const index = JSON.parse(readFileSync(path.join(root, "help", "index.json"), "utf8"));
  const tasks = index.topics.filter((topic) => topic.kind === "task").map((topic) => `/help/${topic.id}/`);
  const pictured = tasks.find((address) => readFileSync(path.join(root, address, "index.html"), "utf8").includes("<picture>"));
  return pictured || tasks[0];
}
