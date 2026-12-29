// Reads [[language, code], …] as JSON and writes each sample's HTML, in order, as JSON. Run by
// scripts/build-site.py, once for the whole site.
import { text } from "node:stream/consumers";
import { colorCode } from "./code-colors.mjs";

const samples = JSON.parse(await text(process.stdin));
process.stdout.write(JSON.stringify(samples.map(([language, code]) => colorCode(language, code))));
