#!/usr/bin/env node
// Run after every edit to shared/catalog/catalog.json (`pnpm update-catalog`). It:
//   1. gives the catalog a new version (YYYYMMDD##) if its content changed
//   2. regenerates the schedules in shared/schedules/ that the edit affects
//   3. copies the catalog and schedules into the iOS app, with the schedules compressed
// Running it again with no edits changes nothing.

import { existsSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import {
  COMPRESSED_SUFFIX, catalogContentHash, compressSchedule, nextCatalogVersion, readCompressedScheduleFiles,
  readScheduleFiles, scheduleFiles, type CatalogLock,
} from "./catalog-release.js";
import { APP_CATALOG_PATH, APP_SCHEDULES_DIR, CATALOG_LOCK_PATH, CATALOG_PATH, SCHEDULES_DIR } from "./paths.js";
import type { Catalog } from "./types.js";

let text = readFileSync(CATALOG_PATH, "utf-8");
const catalog = JSON.parse(text) as Catalog;
const lock: CatalogLock | null = existsSync(CATALOG_LOCK_PATH)
  ? (JSON.parse(readFileSync(CATALOG_LOCK_PATH, "utf-8")) as CatalogLock)
  : null;

const contentHash = catalogContentHash(catalog);
if (lock?.contentHash === contentHash && lock.version === catalog.version) {
  console.log(`Catalog unchanged, still version ${catalog.version}`);
} else {
  const previous = catalog.version;
  catalog.version = nextCatalogVersion(Math.max(previous, lock?.version ?? 0), new Date());
  // Replace only the number, so the file keeps its formatting. It must be the first key.
  const updated = text.replace(/^(\s*\{\s*"version"\s*:\s*)\d+/, `$1${catalog.version}`);
  if ((JSON.parse(updated) as Catalog).version !== catalog.version) {
    throw new Error('"version" must be the first key in catalog.json');
  }
  text = updated;
}

// Everything is worked out before anything is written, so a bad catalog changes no files.
const currentSchedules = readScheduleFiles(SCHEDULES_DIR);
const schedules = scheduleFiles(catalog, currentSchedules);
const appSchedules = readCompressedScheduleFiles(APP_SCHEDULES_DIR);
const changed = [...schedules].filter(([name, contents]) => currentSchedules.get(name) !== contents);

writeFileSync(CATALOG_PATH, text);
writeFileSync(APP_CATALOG_PATH, text);
writeFileSync(CATALOG_LOCK_PATH, JSON.stringify({ version: catalog.version, contentHash }, null, 2) + "\n");
for (const [name, contents] of schedules) {
  writeFileSync(join(SCHEDULES_DIR, name), contents);
  // Only when the contents differ: another version of zlib can compress the same text to other bytes.
  if (appSchedules.get(name) !== contents) {
    writeFileSync(join(APP_SCHEDULES_DIR, name + COMPRESSED_SUFFIX), compressSchedule(contents));
  }
}
// Schedules for a station and year that no longer has recordings.
for (const name of currentSchedules.keys()) {
  if (!schedules.has(name)) rmSync(join(SCHEDULES_DIR, name));
}
for (const name of appSchedules.keys()) {
  if (!schedules.has(name)) rmSync(join(APP_SCHEDULES_DIR, name + COMPRESSED_SUFFIX));
}
console.log(`Catalog version ${catalog.version}, copied into the iOS app`);
console.log(`${changed.length} of ${schedules.size} schedules changed${changed.map(([name]) => `\n  ${name}`).join("")}`);
