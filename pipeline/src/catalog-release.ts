// What makes up a catalog release: its version number, and the files that go out with it.

import { createHash } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { deflateRawSync, inflateRawSync } from "node:zlib";
import { generateSchedule } from "./scheduler/index.js";
import type { Catalog, Schedule } from "./types.js";

/** The last released version, and the content it was given to. Saved next to catalog.json,
 *  so an edit that didn't get a new version can be spotted. */
export interface CatalogLock {
  version: number;
  contentHash: string;
}

/** Whether a version is YYYYMMDD## with a real date and a count from 01 to 99. */
export function isCatalogVersion(version: number): boolean {
  const m = /^(\d{4})(\d{2})(\d{2})(\d{2})$/.exec(String(version));
  if (!m) return false;
  const [year, month, day, count] = m.slice(1).map(Number) as [number, number, number, number];
  const date = new Date(Date.UTC(year, month - 1, day));
  return date.getUTCMonth() === month - 1 && date.getUTCDate() === day && count >= 1;
}

/** The next version: today's first (YYYYMMDD01), or one more than the current version if that is
 *  already as high. It never goes down, even if the computer's clock or time zone does. */
export function nextCatalogVersion(current: number, today: Date): number {
  const day = today.getFullYear() * 10_000 + (today.getMonth() + 1) * 100 + today.getDate();
  const next = Math.max(day * 100 + 1, current + 1);
  if (!isCatalogVersion(next)) throw new Error(`No catalog version left after ${current} (99 a day).`);
  return next;
}

/** A hash of everything in the catalog but its version. Formatting doesn't affect it. */
export function catalogContentHash(catalog: Catalog): string {
  const { version: _, ...content } = catalog;
  return createHash("sha256").update(JSON.stringify(content)).digest("hex");
}

const PROGRAM_TYPES = new Set(["aircheck", "news", "special_event"]);

/** A schedule as JSON with one line per entry, so people can read it and diffs show what changed. */
export function formatSchedule({ weeks, ...rest }: Schedule): string {
  const fields = (object: object) =>
    Object.entries(object).map(([key, value]) => `${JSON.stringify(key)}: ${JSON.stringify(value)}`);
  const weekTexts = weeks.map(week => {
    const entries = week.map(entry => `      {${fields(entry).join(", ")}}`);
    return `    [\n${entries.join(",\n")}\n    ]`;
  });
  const header = fields(rest).map(field => `  ${field},\n`).join("");
  return `{\n${header}  "weeks": [\n${weekTexts.join(",\n")}\n  ]\n}\n`;
}

/** File name → contents of the schedule for every station and year with material. A schedule that
 *  comes out the same as its `current` file keeps that file, including the version it changed in. */
export function scheduleFiles(catalog: Catalog, current: ReadonlyMap<string, string>): Map<string, string> {
  const pairs = new Map<string, { stationId: string; year: number }>();
  for (const b of catalog.broadcasts) {
    const year = parseInt(b.airDate?.substring(0, 4) ?? "");
    if (!PROGRAM_TYPES.has(b.type) || isNaN(year)) continue;
    for (const stationId of b.stationIds) pairs.set(`${stationId}-${year}.json`, { stationId, year });
  }

  const files = new Map<string, string>();
  for (const [name, pair] of [...pairs].sort(([a], [b]) => (a < b ? -1 : 1))) {
    const schedule = generateSchedule({ catalog, ...pair });
    if (!schedule) continue;
    const currentText = current.get(name);
    if (currentText) {
      // Compared as data, so a change of layout doesn't count.
      const existing = JSON.parse(currentText) as Schedule;
      const { catalogVersion } = existing;
      const unchanged = JSON.stringify({ ...schedule, catalogVersion }) === JSON.stringify(existing);
      if (unchanged) schedule.catalogVersion = catalogVersion;
    }
    files.set(name, formatSchedule(schedule));
  }
  return files;
}

/** The schedule files in a folder, as file name → contents. */
export function readScheduleFiles(dir: string): Map<string, string> {
  const names = readdirSync(dir).filter(name => /-\d{4}\.json$/.test(name)).sort();
  return new Map(names.map(name => [name, readFileSync(join(dir, name), "utf-8")]));
}

/** Added to a schedule's file name in the app, where schedules are compressed: kya-1967.json.deflate. */
export const COMPRESSED_SUFFIX = ".deflate";

/** Raw DEFLATE, which iOS reads as `NSData.CompressionAlgorithm.zlib`. */
export function compressSchedule(contents: string): Buffer {
  return deflateRawSync(contents, { level: 9 });
}

/** The compressed schedule files in a folder, as file name without the suffix → decompressed contents. */
export function readCompressedScheduleFiles(dir: string): Map<string, string> {
  const names = readdirSync(dir).filter(name => name.endsWith(COMPRESSED_SUFFIX)).sort();
  return new Map(names.map(name => [
    name.slice(0, -COMPRESSED_SUFFIX.length),
    inflateRawSync(readFileSync(join(dir, name))).toString("utf-8"),
  ]));
}
