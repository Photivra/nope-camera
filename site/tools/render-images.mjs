// Renders the site's raster brand images from the committed SVG and font files (a maintainer
// tool, not part of the build; the outputs are committed in site/assets/):
//   apple-touch-icon.png  180 x 180, the app icon without rounded corners (iOS rounds them)
//   favicon.ico           32 x 32, the app icon (one PNG inside an ICO container)
//   social.png            1200 x 630, the wordmark lockup on black with the home page's promise
//                         ("Unprocessed RAW. One frame per photo.") and the scoped sentence under it
//                         in Inter (docs/design/marketing-1.1.md, 7.1)
// Run from site/ after `npm ci --ignore-scripts`, with Google Chrome installed:
//   node tools/render-images.mjs
// Chrome's screenshots carry no metadata beyond the image itself.
//
// With --manual it instead writes the site's copies of the manual's pictures
// (docs/design/manual-1.1.md, 10.4) from the captures in manual/shots/ (group MP's capture script
// writes them and manual/shots/manifest.json): each picture at its natural width and at twice it,
// as WebP and as a PNG fallback, into site/assets/help/, with site/assets/help/manifest.json
// recording the capture each was made from (scripts/site_manual.py refuses a picture made from
// another capture). The images are drawn on a canvas and encoded by Chrome, so they carry no
// metadata. No AVIF (owner's decision, 2026-11-29; docs/plans/notes-1.1/MS.md).
//   node tools/render-images.mjs --manual
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, unlinkSync, writeFileSync } from "node:fs";
import os from "node:os";
import { fileURLToPath } from "node:url";
import path from "node:path";
import { Launcher } from "chrome-launcher";
import puppeteer from "puppeteer-core";

const site = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const root = path.resolve(site, "..");
const assets = path.join(site, "assets");
const strip = (svg) => svg.replace(/<\?xml[^>]*\?>\s*/, "").replace(/<!--[\s\S]*?-->\s*/g, "");
const icon = strip(readFileSync(path.join(assets, "icon.svg"), "utf8"));
const square = icon.replace(/ rx="225"/, "");
const wordmark = strip(readFileSync(path.join(assets, "wordmark.svg"), "utf8"));
// The home page's promise (site/content/home.json), the social image's headline (docs/design/marketing-1.1.md, 7.1).
const promise = JSON.parse(readFileSync(path.join(site, "content", "home.json"), "utf8")).text.promise.md;
const font = (name) => `url("file://${path.join(assets, "fonts", name)}") format("woff2")`;

const executablePath = process.env.CHROME_PATH || Launcher.getInstallations()[0];
const browser = await puppeteer.launch({ executablePath, headless: true, args: ["--allow-file-access-from-files"] });
const page = await browser.newPage();

if (process.argv.includes("--manual")) {
  await renderManual();
  await browser.close();
  process.exit(0);
}

// The manual's pictures. A capture's pixels per CSS pixel, by the device of manual/shots.json:
// the iPhone Simulator draws at 3x and the watch Simulator at 2x (an assumption until group MP's
// first captures confirm it; the natural width is the capture's width divided by this).
async function renderManual() {
  const sha256 = (data) => createHash("sha256").update(data).digest("hex");
  const scale = { iphone: 3, watch: 2 };
  const shots = JSON.parse(readFileSync(path.join(root, "manual", "shots.json"), "utf8")).shots;
  const manifestPath = path.join(root, "manual", "shots", "manifest.json");
  const captured = existsSync(manifestPath) ? JSON.parse(readFileSync(manifestPath, "utf8")).shots || {} : {};
  const out = path.join(assets, "help");
  mkdirSync(out, { recursive: true });
  const record = { shots: {} };
  const written = new Set(["manifest.json"]);
  for (const [name, entry] of Object.entries(captured)) {
    const source = readFileSync(path.join(root, "manual", "shots", `${name}.png`));
    if (sha256(source) !== entry.png) throw new Error(`manual/shots/${name}.png is not the file manual/shots/manifest.json records`);
    const factor = scale[shots[name]?.device];
    if (!factor) throw new Error(`manual/shots.json: ${name} has no device this tool knows`);
    await page.goto("about:blank");
    const encoded = await page.evaluate(async (dataUrl, factor) => {
      const image = new Image();
      image.src = dataUrl;
      await image.decode();
      const natural = Math.round(image.naturalWidth / factor);
      const files = [];
      for (const width of [natural, natural * 2]) {
        const w = Math.min(width, image.naturalWidth);
        const h = Math.round(image.naturalHeight * w / image.naturalWidth);
        const canvas = document.createElement("canvas");
        canvas.width = w; canvas.height = h;
        const context = canvas.getContext("2d");
        context.imageSmoothingQuality = "high";
        context.drawImage(image, 0, 0, w, h);
        // WebP fits the 45 KB a picture may be (scripts/site_checks.py, help_picture) by quality,
        // never by width: 0.9 first, then 0.05 lower down to 0.5. A photo behind the controls
        // (Q, the focus lock) needs it; flat screens stay at 0.9.
        let quality = 0.9, webp = canvas.toDataURL("image/webp", quality);
        while (webp.length * 3 / 4 > 45 * 1024 && quality > 0.5 + 1e-9) {
          quality -= 0.05;
          webp = canvas.toDataURL("image/webp", quality);
        }
        files.push({ width: w, type: "image/webp", data: webp });
        files.push({ width: w, type: "image/png", data: canvas.toDataURL("image/png") });
      }
      return { natural, height: Math.round(image.naturalHeight * natural / image.naturalWidth), files };
    }, `data:image/png;base64,${source.toString("base64")}`, factor);
    const files = {};
    for (const file of encoded.files) {
      const kind = file.type.split("/")[1];
      if (!file.data.startsWith(`data:${file.type};`)) throw new Error(`Chrome didn't encode ${kind} for ${name}`);
      const data = Buffer.from(file.data.split(",")[1], "base64");
      const fileName = `${name}-${file.width}.${kind}`;
      writeFileSync(path.join(out, fileName), data);
      written.add(fileName);
      files[fileName] = { type: kind, width: file.width, sha256: sha256(data) };
    }
    record.shots[name] = { source: entry.png, width: encoded.natural, height: encoded.height, files };
  }
  for (const file of readdirSync(out)) if (!written.has(file)) unlinkSync(path.join(out, file));
  writeFileSync(path.join(out, "manifest.json"), JSON.stringify(record, null, 2) + "\n");
  console.log(`wrote ${Object.keys(record.shots).length} pictures of the manual to site/assets/help/`);
}

const tmp = mkdtempSync(path.join(os.tmpdir(), "nope-site-images-"));
async function shot(html, width, height, transparent = false) {
  await page.setViewport({ width, height, deviceScaleFactor: 1 });
  const file = path.join(tmp, "page.html");
  writeFileSync(file, `<!doctype html><html><head><style>
    @font-face{font-family:Inter;font-weight:400;src:${font("inter-400.woff2")}}
    @font-face{font-family:Inter;font-weight:600 700;src:${font("inter-600-700.woff2")}}
    html,body{margin:0;width:${width}px;height:${height}px;overflow:hidden;background:${transparent ? "transparent" : "#000"}}
    svg.fill{display:block;width:${width}px;height:${height}px}
  </style></head><body>${html}</body></html>`);
  await page.goto(`file://${file}`, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  return page.screenshot({ type: "png", omitBackground: transparent });
}

const fill = (svg) => svg.replace("<svg ", '<svg class="fill" ');
writeFileSync(path.join(assets, "apple-touch-icon.png"), await shot(fill(square), 180, 180));

const favicon = await shot(fill(icon), 32, 32, true);
// An ICO file with one 32 x 32 PNG image (the ICONDIR header, one ICONDIRENTRY, the PNG).
const header = Buffer.alloc(22);
header.writeUInt16LE(0, 0); header.writeUInt16LE(1, 2); header.writeUInt16LE(1, 4);
header.writeUInt8(32, 6); header.writeUInt8(32, 7); header.writeUInt8(0, 8); header.writeUInt8(0, 9);
header.writeUInt16LE(1, 10); header.writeUInt16LE(32, 12);
header.writeUInt32LE(favicon.length, 14); header.writeUInt32LE(22, 18);
writeFileSync(path.join(site, "assets", "favicon.ico"), Buffer.concat([header, favicon]));

const social = `<div style="box-sizing:border-box;width:1200px;height:630px;padding:84px 96px;color:#F2F2F7;font-family:Inter">
  <div style="width:${(2.4709 * 150).toFixed(1)}px">${wordmark.replace("<svg ", '<svg style="display:block;width:100%;height:auto" ')}</div>
  <div style="margin-top:22px;font-weight:600;font-size:40px;letter-spacing:-0.01em">Photivra Nope Camera</div>
  <div style="margin-top:56px;font-weight:600;font-size:40px;letter-spacing:-0.01em">${promise}</div>
  <div style="margin-top:20px;font-weight:400;font-size:30px;line-height:1.4;color:#AEAEB2;max-width:980px">With as little processing as the camera allows.</div>
</div>`;
writeFileSync(path.join(assets, "social.png"), await shot(social, 1200, 630));
await browser.close();
rmSync(tmp, { recursive: true, force: true });
console.log("wrote apple-touch-icon.png, favicon.ico and social.png");
